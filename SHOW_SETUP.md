# Setup fitur Show (token, chat, replay, admin)

1. Supabase > SQL Editor: jalankan `supabase/show_system.sql` (aman diulang).
2. Jadikan akunmu admin (ganti email), jalankan sekali:
   insert into public.admins (user_id) select id from auth.users where email = 'EMAIL_KAMU' on conflict do nothing;
   (Fungsi aplikasi memakai awalan oshi_: oshi_is_admin, oshi_redeem_token, oshi_unlock_show,
   supaya tidak bentrok dengan fungsi is_admin/redeem_token/unlock_show milik website di project yang sama.)
3. Supabase > Database > Replication: pastikan tabel `show_chat` aktif untuk Realtime
   (skrip sudah mencoba menambahkannya).
4. Build seperti biasa dengan --dart-define SUPABASE_URL dan SUPABASE_ANON_KEY.
5. Login admin di app > tab Show > ikon perisai (atau Profil > Menu admin).

Alur: Show gratis = terbuka otomatis setelah login. Show token = konfirmasi potong token,
atau tukar kode di menu Token. Kode bisa berisi token atau langsung membuka satu show.
Default gratis/token diatur admin (semua show) dan bisa ditimpa per show.

Catatan: gerbang unlock ada di aplikasi + RLS database (chat & transaksi aman di server).
URL video GOLD tetap diambil dari API JKT48Connect oleh klien, jadi pengguna yang
memodifikasi app masih bisa memutar video tanpa unlock. Untuk proteksi penuh, buat
Edge Function yang mengecek `show_unlocks` lalu menyediakan stream.

## Edge Function jkc-proxy (API JKT48Connect)

Berita, member, jadwal, dan live diambil lewat Edge Function `jkc-proxy` supaya API key
tidak ada di aplikasi/GitHub.

    supabase login
    supabase link --project-ref PROJECT_REF_KAMU
    supabase secrets set JKC_API_KEY=ISI_API_KEY_KAMU
    supabase functions deploy jkc-proxy

Opsional: `supabase secrets set JKC_BASE_URL=https://host-api-kamu` kalau host API berbeda.
Aktifkan juga Authentication > Sign In / Providers > Allow anonymous sign-ins (akun tamu).
