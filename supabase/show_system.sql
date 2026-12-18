-- =====================================================================
-- OSHI48HUB · Sistem SHOW: login wajib, token redeem / unlock, chat live,
-- replay, dan admin. Jalankan SEKALI di Supabase > SQL Editor.
-- Aman dijalankan ulang (idempotent).
-- Asumsi: tabel `oshi_profiles (id uuid, username text)` sudah ada
-- (dipakai layar profil/daftar yang sudah ada di aplikasi).
-- =====================================================================

-- ---------- Helper ----------
-- Pengguna sungguhan = sudah login dan BUKAN akun tamu (anonim).
create or replace function public._is_member() returns boolean
language sql stable as $$
  select auth.uid() is not null
     and coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) = false;
$$;

create table if not exists public.admins (
  user_id    uuid primary key references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);
alter table public.admins enable row level security;  -- tanpa policy: tidak bisa dibaca klien

create or replace function public.oshi_is_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.admins where user_id = auth.uid());
$$;

-- ---------- Pengaturan & katalog show ----------
create table if not exists public.show_settings (
  id             int primary key default 1 check (id = 1),
  default_access text not null default 'token' check (default_access in ('free','token')),
  default_cost   int  not null default 1 check (default_cost >= 0)
);
insert into public.show_settings (id) values (1) on conflict do nothing;

-- Baris katalog hanya MENIMPA data dari API (per slug). Show tanpa baris
-- mengikuti show_settings (default).
create table if not exists public.show_catalog (
  slug           text primary key check (char_length(slug) between 1 and 200),
  title          text,
  poster_url     text,
  starts_at      timestamptz,
  status         text check (status in ('upcoming','live','ended')), -- null = otomatis
  access         text check (access in ('free','token')),            -- null = ikut default
  token_cost     int  check (token_cost >= 0),                       -- null = ikut default
  replay_enabled boolean not null default true,
  chat_enabled   boolean not null default true,
  hidden         boolean not null default false,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now()
);

-- ---------- Token, kode, transaksi ----------
create table if not exists public.token_codes (
  code       text primary key,
  tokens     int  not null default 0 check (tokens >= 0),
  slug       text,                       -- bila diisi: kode langsung membuka show itu
  max_uses   int  not null default 1 check (max_uses >= 1),
  used_count int  not null default 0,
  expires_at timestamptz,
  active     boolean not null default true,
  note       text,
  created_by uuid,
  created_at timestamptz not null default now()
);

create table if not exists public.token_wallets (
  user_id    uuid primary key references auth.users(id) on delete cascade,
  balance    int  not null default 0 check (balance >= 0),
  updated_at timestamptz not null default now()
);

-- Data transaksi (yang wajib disimpan lewat akun login).
create table if not exists public.token_transactions (
  id            bigserial primary key,
  user_id       uuid not null references auth.users(id) on delete cascade,
  kind          text not null check (kind in ('redeem','unlock','grant')),
  amount        int  not null,           -- + masuk, - keluar
  balance_after int  not null default 0,
  ref           text,                    -- kode atau slug show
  note          text,
  created_at    timestamptz not null default now()
);
create index if not exists token_tx_user_idx on public.token_transactions (user_id, id desc);

create table if not exists public.show_unlocks (
  user_id    uuid not null references auth.users(id) on delete cascade,
  slug       text not null,
  cost       int  not null default 0,
  created_at timestamptz not null default now(),
  primary key (user_id, slug)
);

create table if not exists public.token_redemptions (
  code       text not null,
  user_id    uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (code, user_id)
);

-- Percobaan kode salah (batasi tebak-tebak kode).
create table if not exists public.redeem_failures (
  id         bigserial primary key,
  user_id    uuid not null,
  created_at timestamptz not null default now()
);
create index if not exists redeem_fail_idx on public.redeem_failures (user_id, created_at desc);

-- ---------- Chat ----------
create table if not exists public.show_chat (
  id         bigserial primary key,
  slug       text not null,
  user_id    uuid not null default auth.uid() references auth.users(id) on delete cascade,
  username   text not null default 'user',
  message    text not null check (char_length(message) between 1 and 300),
  created_at timestamptz not null default now()
);
create index if not exists show_chat_slug_idx on public.show_chat (slug, id desc);

create table if not exists public.chat_mutes (
  user_id    uuid primary key references auth.users(id) on delete cascade,
  until      timestamptz not null,
  by_admin   uuid,
  created_at timestamptz not null default now()
);

-- ---------- Fungsi pendukung RLS ----------
create or replace function public.has_unlock(p_slug text) returns boolean
language sql stable security definer set search_path = public as $$
  select public.oshi_is_admin()
      or exists (select 1 from public.show_unlocks u
                 where u.user_id = auth.uid() and u.slug = p_slug);
$$;

create or replace function public.is_muted() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.chat_mutes m
                 where m.user_id = auth.uid() and m.until > now());
$$;

-- Isi username dari profil (bukan dari klien, supaya tidak bisa dipalsukan)
-- dan batasi kecepatan kirim.
create or replace function public.show_chat_before_insert() returns trigger
language plpgsql security definer set search_path = public as $$
declare u text; last_at timestamptz;
begin
  select p.username into u from public.oshi_profiles p where p.id = new.user_id;
  new.username   := coalesce(nullif(u, ''), 'user' || substr(new.user_id::text, 1, 4));
  new.message    := btrim(new.message);
  new.created_at := now();
  select max(c.created_at) into last_at from public.show_chat c
   where c.user_id = new.user_id and c.slug = new.slug;
  if last_at is not null and last_at > now() - interval '1 second' then
    raise exception 'RATE_LIMIT';
  end if;
  return new;
end $$;
drop trigger if exists show_chat_bi on public.show_chat;
create trigger show_chat_bi before insert on public.show_chat
  for each row execute function public.show_chat_before_insert();

-- ---------- RLS ----------
alter table public.show_settings      enable row level security;
alter table public.show_catalog       enable row level security;
alter table public.token_codes        enable row level security;
alter table public.token_wallets      enable row level security;
alter table public.token_transactions enable row level security;
alter table public.show_unlocks       enable row level security;
alter table public.token_redemptions  enable row level security;
alter table public.redeem_failures    enable row level security;
alter table public.show_chat          enable row level security;
alter table public.chat_mutes         enable row level security;

-- Pengaturan & katalog: semua pengguna boleh baca, admin boleh ubah.
drop policy if exists show_settings_read  on public.show_settings;
drop policy if exists show_settings_admin on public.show_settings;
create policy show_settings_read  on public.show_settings for select to authenticated using (true);
create policy show_settings_admin on public.show_settings for all    to authenticated
  using (public.oshi_is_admin()) with check (public.oshi_is_admin());

drop policy if exists show_catalog_read  on public.show_catalog;
drop policy if exists show_catalog_admin on public.show_catalog;
create policy show_catalog_read  on public.show_catalog for select to authenticated using (true);
create policy show_catalog_admin on public.show_catalog for all    to authenticated
  using (public.oshi_is_admin()) with check (public.oshi_is_admin());

-- Kode token: hanya admin.
drop policy if exists token_codes_admin on public.token_codes;
create policy token_codes_admin on public.token_codes for all to authenticated
  using (public.oshi_is_admin()) with check (public.oshi_is_admin());

-- Saldo, transaksi, unlock: pengguna hanya BACA miliknya; semua penulisan lewat fungsi.
drop policy if exists wallets_read on public.token_wallets;
create policy wallets_read on public.token_wallets for select to authenticated
  using (user_id = auth.uid() or public.oshi_is_admin());

drop policy if exists tx_read on public.token_transactions;
create policy tx_read on public.token_transactions for select to authenticated
  using (user_id = auth.uid() or public.oshi_is_admin());

drop policy if exists unlocks_read on public.show_unlocks;
create policy unlocks_read on public.show_unlocks for select to authenticated
  using (user_id = auth.uid() or public.oshi_is_admin());

drop policy if exists redemptions_admin on public.token_redemptions;
create policy redemptions_admin on public.token_redemptions for select to authenticated
  using (public.oshi_is_admin());

-- Chat: hanya yang sudah unlock (atau admin) yang boleh baca & kirim.
drop policy if exists chat_read   on public.show_chat;
drop policy if exists chat_insert on public.show_chat;
drop policy if exists chat_delete on public.show_chat;
create policy chat_read on public.show_chat for select to authenticated
  using (public.has_unlock(slug));
create policy chat_insert on public.show_chat for insert to authenticated
  with check (
    user_id = auth.uid()
    and public._is_member()
    and public.has_unlock(slug)
    and not public.is_muted()
    and coalesce((select c.chat_enabled from public.show_catalog c where c.slug = show_chat.slug), true)
  );
create policy chat_delete on public.show_chat for delete to authenticated
  using (public.oshi_is_admin());

drop policy if exists mutes_admin on public.chat_mutes;
create policy mutes_admin on public.chat_mutes for all to authenticated
  using (public.oshi_is_admin()) with check (public.oshi_is_admin());

-- ---------- Redeem kode token ----------
create or replace function public.oshi_redeem_token(p_code text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_uid  uuid := auth.uid();
  c      public.token_codes;
  v_bal  int;
  v_code text := upper(btrim(coalesce(p_code, '')));
begin
  if not public._is_member() then
    return jsonb_build_object('ok', false, 'error', 'LOGIN_REQUIRED');
  end if;

  if (select count(*) from public.redeem_failures
       where user_id = v_uid and created_at > now() - interval '10 minutes') >= 5 then
    return jsonb_build_object('ok', false, 'error', 'TOO_MANY_ATTEMPTS');
  end if;

  select * into c from public.token_codes where code = v_code for update;
  if not found or not c.active
     or (c.expires_at is not null and c.expires_at < now())
     or c.used_count >= c.max_uses then
    insert into public.redeem_failures (user_id) values (v_uid);
    return jsonb_build_object('ok', false, 'error', 'INVALID_CODE');
  end if;

  if exists (select 1 from public.token_redemptions where code = c.code and user_id = v_uid) then
    return jsonb_build_object('ok', false, 'error', 'ALREADY_USED');
  end if;

  insert into public.token_redemptions (code, user_id) values (c.code, v_uid);
  update public.token_codes set used_count = used_count + 1 where code = c.code;

  if c.slug is not null then
    -- Kode khusus satu show: langsung membuka show itu.
    insert into public.show_unlocks (user_id, slug, cost) values (v_uid, c.slug, 0)
      on conflict do nothing;
    select coalesce((select balance from public.token_wallets where user_id = v_uid), 0) into v_bal;
    insert into public.token_transactions (user_id, kind, amount, balance_after, ref, note)
      values (v_uid, 'redeem', 0, v_bal, c.code, 'unlock ' || c.slug);
    return jsonb_build_object('ok', true, 'balance', v_bal, 'tokens', 0, 'slug', c.slug);
  end if;

  insert into public.token_wallets (user_id, balance) values (v_uid, c.tokens)
    on conflict (user_id) do update
      set balance = public.token_wallets.balance + excluded.balance, updated_at = now()
    returning balance into v_bal;
  insert into public.token_transactions (user_id, kind, amount, balance_after, ref)
    values (v_uid, 'redeem', c.tokens, v_bal, c.code);
  return jsonb_build_object('ok', true, 'balance', v_bal, 'tokens', c.tokens);
end $$;

-- ---------- Unlock show ----------
-- Show gratis: terbuka otomatis setelah login. Show berbayar: potong token.
create or replace function public.oshi_unlock_show(p_slug text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_uid  uuid := auth.uid();
  cat    public.show_catalog;
  st     public.show_settings;
  v_mode text;
  v_cost int;
  v_bal  int;
begin
  if not public._is_member() then
    return jsonb_build_object('ok', false, 'error', 'LOGIN_REQUIRED');
  end if;
  if p_slug is null or char_length(btrim(p_slug)) = 0 or char_length(p_slug) > 200 then
    return jsonb_build_object('ok', false, 'error', 'INVALID_SHOW');
  end if;

  select coalesce((select balance from public.token_wallets where user_id = v_uid), 0) into v_bal;

  if exists (select 1 from public.show_unlocks where user_id = v_uid and slug = p_slug) then
    return jsonb_build_object('ok', true, 'already', true, 'balance', v_bal);
  end if;

  select * into cat from public.show_catalog where slug = p_slug;
  select * into st  from public.show_settings where id = 1;
  v_mode := coalesce(cat.access, st.default_access, 'token');
  v_cost := coalesce(cat.token_cost, st.default_cost, 1);

  if v_mode = 'free' or v_cost = 0 then
    insert into public.show_unlocks (user_id, slug, cost) values (v_uid, p_slug, 0)
      on conflict do nothing;
    insert into public.token_transactions (user_id, kind, amount, balance_after, ref, note)
      values (v_uid, 'unlock', 0, v_bal, p_slug, 'gratis');
    return jsonb_build_object('ok', true, 'balance', v_bal, 'cost', 0);
  end if;

  select balance into v_bal from public.token_wallets where user_id = v_uid for update;
  v_bal := coalesce(v_bal, 0);
  if v_bal < v_cost then
    return jsonb_build_object('ok', false, 'error', 'INSUFFICIENT_TOKENS',
                              'balance', v_bal, 'cost', v_cost);
  end if;

  update public.token_wallets set balance = balance - v_cost, updated_at = now()
   where user_id = v_uid returning balance into v_bal;
  insert into public.show_unlocks (user_id, slug, cost) values (v_uid, p_slug, v_cost);
  insert into public.token_transactions (user_id, kind, amount, balance_after, ref)
    values (v_uid, 'unlock', -v_cost, v_bal, p_slug);
  return jsonb_build_object('ok', true, 'balance', v_bal, 'cost', v_cost);
end $$;

-- ---------- Fungsi admin ----------
create or replace function public.admin_create_code(
  p_tokens int, p_max_uses int, p_days int, p_slug text, p_note text
) returns text
language plpgsql security definer set search_path = public as $$
declare v_code text; v_slug text := nullif(btrim(coalesce(p_slug, '')), '');
begin
  if not public.oshi_is_admin() then raise exception 'FORBIDDEN'; end if;
  if coalesce(p_max_uses, 0) < 1 or coalesce(p_tokens, 0) < 0
     or (v_slug is null and coalesce(p_tokens, 0) < 1) then
    raise exception 'INVALID';
  end if;
  loop
    v_code := upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 12));
    exit when not exists (select 1 from public.token_codes where code = v_code);
  end loop;
  insert into public.token_codes (code, tokens, slug, max_uses, expires_at, note, created_by)
  values (v_code, coalesce(p_tokens, 0), v_slug, p_max_uses,
          case when coalesce(p_days, 0) > 0 then now() + make_interval(days => p_days) end,
          p_note, auth.uid());
  return v_code;
end $$;

create or replace function public.admin_grant_tokens(p_username text, p_amount int, p_note text)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_uid uuid; v_bal int;
begin
  if not public.oshi_is_admin() then raise exception 'FORBIDDEN'; end if;
  if coalesce(p_amount, 0) = 0 then
    return jsonb_build_object('ok', false, 'error', 'INVALID');
  end if;
  select id into v_uid from public.oshi_profiles
   where lower(username) = lower(btrim(coalesce(p_username, ''))) limit 1;
  if v_uid is null then
    return jsonb_build_object('ok', false, 'error', 'USER_NOT_FOUND');
  end if;
  insert into public.token_wallets (user_id, balance) values (v_uid, greatest(p_amount, 0))
    on conflict (user_id) do update
      set balance = greatest(public.token_wallets.balance + p_amount, 0), updated_at = now()
    returning balance into v_bal;
  insert into public.token_transactions (user_id, kind, amount, balance_after, note)
    values (v_uid, 'grant', p_amount, v_bal, p_note);
  return jsonb_build_object('ok', true, 'balance', v_bal);
end $$;

create or replace function public.admin_mute(p_user uuid, p_minutes int) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.oshi_is_admin() then raise exception 'FORBIDDEN'; end if;
  insert into public.chat_mutes (user_id, until, by_admin)
    values (p_user, now() + make_interval(mins => greatest(p_minutes, 1)), auth.uid())
  on conflict (user_id) do update set until = excluded.until, by_admin = excluded.by_admin;
end $$;

create or replace function public.admin_transactions(p_limit int default 100)
returns table (id bigint, user_id uuid, username text, kind text, amount int,
               balance_after int, ref text, note text, created_at timestamptz)
language plpgsql security definer set search_path = public as $$
begin
  if not public.oshi_is_admin() then raise exception 'FORBIDDEN'; end if;
  return query
    select t.id, t.user_id, coalesce(p.username, left(t.user_id::text, 8)),
           t.kind, t.amount, t.balance_after, t.ref, t.note, t.created_at
      from public.token_transactions t
      left join public.oshi_profiles p on p.id = t.user_id
     order by t.id desc
     limit least(greatest(p_limit, 1), 500);
end $$;

-- ---------- Realtime untuk chat ----------
do $$ begin
  alter publication supabase_realtime add table public.show_chat;
exception when duplicate_object then null;
          when undefined_object then null;
end $$;

-- ---------- Jadikan diri sendiri admin (ganti email, jalankan sekali) ----------
-- insert into public.admins (user_id)
--   select id from auth.users where email = 'EMAIL_KAMU@contoh.com'
--   on conflict do nothing;
