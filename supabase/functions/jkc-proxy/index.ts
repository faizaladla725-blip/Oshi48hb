// Proxy ke API JKT48Connect. API key disimpan di Supabase Secrets (bukan di aplikasi / GitHub).
// Dipanggil aplikasi lewat: functions.invoke('jkc-proxy', queryParameters: {path: '/api/news', ...})
//
// Secrets:
//   JKC_API_KEY   (wajib)  API key JKT48Connect kamu
//   JKC_BASE_URL  (opsional) default https://v2.jkt48connect.com

const BASE = (Deno.env.get("JKC_BASE_URL") ?? "https://v2.jkt48connect.com").replace(/\/+$/, "");
const KEY = Deno.env.get("JKC_API_KEY") ?? "";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (!KEY) return json({ error: "JKC_API_KEY belum diisi di Supabase Secrets" }, 500);

  const incoming = new URL(req.url);
  const path = incoming.searchParams.get("path") ?? "";
  // Hanya path /api/... yang diizinkan, tanpa ".." supaya proxy tidak bisa disalahgunakan.
  if (!/^\/api\/[A-Za-z0-9_\-./%]*$/.test(path) || path.includes("..")) {
    return json({ error: "path tidak valid" }, 400);
  }

  const target = new URL(BASE + path);
  for (const [k, v] of incoming.searchParams) {
    if (k !== "path" && k !== "api_key") target.searchParams.set(k, v);
  }
  target.searchParams.set("api_key", KEY);

  try {
    const r = await fetch(target, {
      headers: { "x-api-key": KEY, "User-Agent": "OSHI48HUB" },
      signal: AbortSignal.timeout(15000),
    });
    return new Response(await r.text(), {
      status: r.status,
      headers: {
        ...cors,
        "Content-Type": r.headers.get("content-type") ?? "application/json",
        "Cache-Control": "public, max-age=30",
      },
    });
  } catch (e) {
    return json({ error: "gagal menghubungi JKT48Connect", detail: String(e) }, 502);
  }
});

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });
}
