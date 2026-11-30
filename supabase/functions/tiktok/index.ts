// MyStreaming – login TikTok (Login Kit) di Supabase Edge Function.
//
// Menggantikan backend Node.js di laptop. Client Secret disimpan sebagai
// Secret Supabase (TIKTOK_CLIENT_KEY, TIKTOK_CLIENT_SECRET), tidak pernah
// ada di aplikasi. Token disimpan di tabel tiktok_connections (RLS aktif,
// hanya bisa diakses service role).
//
// Rute (semua di bawah /functions/v1/tiktok):
//   GET  /status?device=ID         status koneksi perangkat
//   GET  /login?device=ID&return=  URL login TikTok
//   GET  /callback?code&state      Redirect URI TikTok (terdaftar di portal TikTok)
//   GET  /done?tiktok=ok|error     halaman hasil login
//   GET  /avatar?device=ID         foto profil (proxy, agar tampil di web)
//   POST /logout?device=ID         memutus koneksi
import { createClient } from "npm:@supabase/supabase-js@2";

const AUTH_URL = "https://www.tiktok.com/v2/auth/authorize/";
const TOKEN_URL = "https://open.tiktokapis.com/v2/oauth/token/";
const REVOKE_URL = "https://open.tiktokapis.com/v2/oauth/revoke/";
const USER_URL =
  "https://open.tiktokapis.com/v2/user/info/?fields=open_id,avatar_url,avatar_url_100,display_name";
// Harus sama persis dengan Redirect URI di portal TikTok for Developers.
const SELF_URL = "https://rhtcctdwyjqamuhvsezb.supabase.co/functions/v1/tiktok";
const REDIRECT_URI = Deno.env.get("TIKTOK_REDIRECT_URI") ?? `${SELF_URL}/callback`;
const STATE_MAX_AGE_MS = 10 * 60 * 1000;

const db = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  { auth: { persistSession: false } },
);

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });

const redirect = (to: string) =>
  new Response(null, { status: 302, headers: { ...cors, Location: to } });

function keys() {
  return {
    clientKey: Deno.env.get("TIKTOK_CLIENT_KEY") ?? "",
    clientSecret: Deno.env.get("TIKTOK_CLIENT_SECRET") ?? "",
  };
}

const validDevice = (d: string | null): d is string =>
  !!d && /^[A-Za-z0-9_-]{16,64}$/.test(d);

// Alamat kembali (versi web) hanya boleh ke localhost / jaringan lokal / github.io.
function safeReturn(raw: string | null): string | null {
  if (!raw) return null;
  try {
    const u = new URL(raw);
    if (u.protocol !== "http:" && u.protocol !== "https:") return null;
    const h = u.hostname;
    if (
      h === "localhost" || h === "127.0.0.1" || h.endsWith(".github.io") ||
      /^10\.\d+\.\d+\.\d+$/.test(h) || /^192\.168\.\d+\.\d+$/.test(h)
    ) return u.toString();
  } catch (_) { /* abaikan */ }
  return null;
}

function b64url(text: string) {
  return btoa(text).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

async function postForm(url: string, fields: Record<string, string>) {
  const res = await fetch(url, {
    method: "POST",
    headers: {
      "Content-Type": "application/x-www-form-urlencoded",
      "Cache-Control": "no-cache",
    },
    body: new URLSearchParams(fields),
  });
  const data = await res.json().catch(() => ({}));
  return { ok: res.ok, data };
}

async function fetchUser(accessToken: string) {
  const res = await fetch(USER_URL, {
    headers: { Authorization: `Bearer ${accessToken}` },
  });
  const body = await res.json().catch(() => ({}));
  if (!res.ok || (body.error?.code && body.error.code !== "ok")) {
    throw new Error(body.error?.message ?? "Gagal mengambil profil TikTok.");
  }
  return body.data?.user ?? {};
}

function rowFromTokens(device: string, t: any, user: any) {
  const now = Date.now();
  return {
    device_id: device,
    open_id: t.open_id ?? user.open_id ?? null,
    display_name: user.display_name || "Pengguna TikTok",
    avatar_url: user.avatar_url_100 || user.avatar_url || null,
    access_token: t.access_token,
    access_expires_at: new Date(now + (t.expires_in ?? 0) * 1000).toISOString(),
    refresh_token: t.refresh_token ?? null,
    refresh_expires_at: t.refresh_expires_in
      ? new Date(now + t.refresh_expires_in * 1000).toISOString()
      : null,
    scope: t.scope ?? null,
    connected_at: new Date(now).toISOString(),
  };
}

// Perbarui access token otomatis bila sudah kedaluwarsa.
async function freshRow(device: string) {
  const { data: row } = await db.from("tiktok_connections").select("*")
    .eq("device_id", device).maybeSingle();
  if (!row) return null;
  if (new Date(row.access_expires_at).getTime() - 60_000 > Date.now()) return row;
  if (!row.refresh_token) return row;
  const { clientKey, clientSecret } = keys();
  const { ok, data } = await postForm(TOKEN_URL, {
    client_key: clientKey,
    client_secret: clientSecret,
    grant_type: "refresh_token",
    refresh_token: row.refresh_token,
  });
  if (!ok || !data.access_token) return row;
  const now = Date.now();
  const update = {
    access_token: data.access_token,
    access_expires_at: new Date(now + (data.expires_in ?? 0) * 1000).toISOString(),
    refresh_token: data.refresh_token ?? row.refresh_token,
  };
  await db.from("tiktok_connections").update(update).eq("device_id", device);
  return { ...row, ...update };
}

function result(returnUrl: string | null, ok: boolean, message: string) {
  const target = new URL(returnUrl ?? `${SELF_URL}/done`);
  target.searchParams.set("tiktok", ok ? "ok" : "error");
  target.searchParams.set("msg", message);
  return redirect(target.toString());
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });

  const url = new URL(req.url);
  const route = url.pathname.replace(/\/+$/, "").split("/").pop();
  const device = url.searchParams.get("device");

  try {
    if (route === "status") {
      if (!validDevice(device)) return json({ message: "Perangkat tidak valid." }, 400);
      const row = await freshRow(device);
      if (!row) return json({ connected: false, configured: !!keys().clientSecret });
      return json({
        connected: true,
        connectedAt: row.connected_at,
        user: {
          displayName: row.display_name,
          openId: row.open_id,
          hasAvatar: !!row.avatar_url,
        },
      });
    }

    if (route === "login") {
      if (!validDevice(device)) return json({ message: "Perangkat tidak valid." }, 400);
      const { clientKey, clientSecret } = keys();
      if (!clientKey || !clientSecret) {
        return json({
          message:
            "Login TikTok belum dikonfigurasi. Isi Secret TIKTOK_CLIENT_KEY dan " +
            "TIKTOK_CLIENT_SECRET di Supabase.",
        }, 503);
      }
      // Bersihkan state lama, lalu buat state baru (sekali pakai).
      await db.from("tiktok_oauth_states").delete()
        .lt("created_at", new Date(Date.now() - STATE_MAX_AGE_MS).toISOString());
      const random = crypto.randomUUID().replace(/-/g, "");
      // Bagian setelah titik = alamat fungsi ini (kompatibel dengan callback.html lama).
      const state = `${random}.${b64url(SELF_URL)}`;
      await db.from("tiktok_oauth_states").insert({
        state,
        device_id: device,
        return_url: safeReturn(url.searchParams.get("return")),
      });
      const params = new URLSearchParams({
        client_key: clientKey,
        response_type: "code",
        scope: "user.info.basic",
        redirect_uri: REDIRECT_URI,
        state,
        // Selalu tampilkan halaman persetujuan/akun, jangan otomatis lolos.
        disable_auto_auth: "1",
      });
      return json({ loginUrl: `${AUTH_URL}?${params}` });
    }

    if (route === "callback") {
      const state = url.searchParams.get("state");
      const { data: info } = state
        ? await db.from("tiktok_oauth_states").select("*").eq("state", state).maybeSingle()
        : { data: null };
      if (state) await db.from("tiktok_oauth_states").delete().eq("state", state);
      const returnUrl = info?.return_url ?? null;

      const err = url.searchParams.get("error");
      if (err) {
        return result(returnUrl, false,
          `Login dibatalkan: ${url.searchParams.get("error_description") ?? err}`);
      }
      const code = url.searchParams.get("code");
      if (!code || !info ||
          Date.now() - new Date(info.created_at).getTime() > STATE_MAX_AGE_MS) {
        return result(returnUrl, false,
          "Sesi login kedaluwarsa atau tidak dikenali. Ulangi dari aplikasi.");
      }

      const { clientKey, clientSecret } = keys();
      const { ok, data } = await postForm(TOKEN_URL, {
        client_key: clientKey,
        client_secret: clientSecret,
        code,
        grant_type: "authorization_code",
        redirect_uri: REDIRECT_URI,
      });
      if (!ok || !data.access_token) {
        return result(returnUrl, false,
          data.error_description ?? data.error ?? "Gagal menukar kode login.");
      }
      const user = await fetchUser(data.access_token);
      const row = rowFromTokens(info.device_id, data, user);
      await db.from("tiktok_connections").upsert(row);
      return result(returnUrl, true,
        `Halo, ${row.display_name}! Akun TikTok sudah terhubung ke MyStreaming.`);
    }

    if (route === "done") {
      const ok = url.searchParams.get("tiktok") === "ok";
      const msg = url.searchParams.get("msg") ?? "";
      const text = [
        ok ? "BERHASIL - Akun TikTok terhubung." : "GAGAL menghubungkan TikTok.",
        msg,
        ok
          ? "Silakan tutup halaman ini dan kembali ke aplikasi MyStreaming."
          : "Silakan tutup halaman ini dan ulangi dari aplikasi MyStreaming.",
      ].join("\n\n");
      return new Response(text, {
        headers: { ...cors, "Content-Type": "text/plain; charset=utf-8" },
      });
    }

    if (route === "avatar") {
      if (!validDevice(device)) return new Response(null, { status: 400, headers: cors });
      const { data: row } = await db.from("tiktok_connections").select("avatar_url")
        .eq("device_id", device).maybeSingle();
      if (!row?.avatar_url) return new Response(null, { status: 404, headers: cors });
      const upstream = await fetch(row.avatar_url);
      if (!upstream.ok) return new Response(null, { status: 502, headers: cors });
      return new Response(upstream.body, {
        headers: {
          ...cors,
          "Content-Type": upstream.headers.get("content-type") ?? "image/jpeg",
          "Cache-Control": "private, max-age=300",
        },
      });
    }

    if (route === "logout" && req.method === "POST") {
      if (!validDevice(device)) return json({ message: "Perangkat tidak valid." }, 400);
      const { data: row } = await db.from("tiktok_connections").select("access_token")
        .eq("device_id", device).maybeSingle();
      if (row?.access_token) {
        const { clientKey, clientSecret } = keys();
        await postForm(REVOKE_URL, {
          client_key: clientKey,
          client_secret: clientSecret,
          token: row.access_token,
        }).catch(() => {});
      }
      await db.from("tiktok_connections").delete().eq("device_id", device);
      return json({ connected: false, message: "Koneksi TikTok diputus." });
    }

    return json({ message: "Rute tidak ditemukan." }, 404);
  } catch (e) {
    console.error("tiktok function error:", e);
    if (route === "callback") {
      return result(null, false, (e as Error).message ?? "Terjadi kesalahan.");
    }
    return json({ message: "Terjadi kesalahan di server." }, 500);
  }
});
