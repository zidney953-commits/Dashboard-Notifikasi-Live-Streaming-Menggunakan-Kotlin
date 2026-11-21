const express = require('express');
const cors = require('cors');
const crypto = require('crypto');
const fs = require('fs');
const path = require('path');
require('dotenv').config();

const app = express();
const PORT = process.env.PORT || 3000;

const TIKTOK_AUTH_URL = 'https://www.tiktok.com/v2/auth/authorize/';
const TIKTOK_TOKEN_URL = 'https://open.tiktokapis.com/v2/oauth/token/';
const TIKTOK_REVOKE_URL = 'https://open.tiktokapis.com/v2/oauth/revoke/';
const TIKTOK_USER_URL =
  'https://open.tiktokapis.com/v2/user/info/?fields=open_id,union_id,avatar_url,avatar_url_100,display_name';

app.use(cors());
app.use(express.json());

// Halaman statis: Ketentuan Layanan & Kebijakan Privasi.
const PUBLIC_DIR = path.join(__dirname, 'public');
app.use(express.static(PUBLIC_DIR));
app.get('/terms', (req, res) => res.sendFile(path.join(PUBLIC_DIR, 'terms.html')));
app.get('/privacy', (req, res) => res.sendFile(path.join(PUBLIC_DIR, 'privacy.html')));

// ---------------------------------------------------------------------------
// Penyimpanan sesi TikTok (prototipe: satu akun, disimpan di file lokal).
// File ini TIDAK ikut ke Git (lihat .gitignore).
// ---------------------------------------------------------------------------
const DATA_DIR = path.join(__dirname, 'data');
const SESSION_FILE = path.join(DATA_DIR, 'tiktok-session.json');

function loadSession() {
  try {
    return JSON.parse(fs.readFileSync(SESSION_FILE, 'utf8'));
  } catch {
    return null;
  }
}

function saveSession(session) {
  fs.mkdirSync(DATA_DIR, { recursive: true });
  fs.writeFileSync(SESSION_FILE, JSON.stringify(session, null, 2));
}

function clearSession() {
  try {
    fs.unlinkSync(SESSION_FILE);
  } catch {
    // Sudah tidak ada.
  }
}

let session = loadSession();

// ---------------------------------------------------------------------------
// State OAuth (anti-CSRF), berlaku 10 menit dan hanya sekali pakai.
// ---------------------------------------------------------------------------
const oauthStates = new Map();
const STATE_MAX_AGE = 10 * 60 * 1000;

setInterval(() => {
  const now = Date.now();
  for (const [state, info] of oauthStates.entries()) {
    if (now - info.createdAt > STATE_MAX_AGE) oauthStates.delete(state);
  }
}, 60 * 1000).unref();

/** Hanya izinkan alamat lokal / jaringan rumah (localhost, 10.x, 192.168.x, 172.16–31.x). */
function isPrivateHttpUrl(value) {
  try {
    const url = new URL(value);
    if (url.protocol !== 'http:' && url.protocol !== 'https:') return false;
    const host = url.hostname;
    if (host === 'localhost' || host === '127.0.0.1' || host === '10.0.2.2') return true;
    if (/^10\.\d+\.\d+\.\d+$/.test(host)) return true;
    if (/^192\.168\.\d+\.\d+$/.test(host)) return true;
    const m = host.match(/^172\.(\d+)\.\d+\.\d+$/);
    return Boolean(m && Number(m[1]) >= 16 && Number(m[1]) <= 31);
  } catch {
    return false;
  }
}

function originOf(value) {
  const url = new URL(value);
  return url.origin;
}

function config() {
  return {
    clientKey: process.env.TIKTOK_CLIENT_KEY,
    clientSecret: process.env.TIKTOK_CLIENT_SECRET,
    redirectUri: process.env.TIKTOK_REDIRECT_URI
  };
}

// ---------------------------------------------------------------------------
// Pemanggil API TikTok
// ---------------------------------------------------------------------------
async function postForm(url, fields) {
  const res = await fetch(url, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/x-www-form-urlencoded',
      'Cache-Control': 'no-cache'
    },
    body: new URLSearchParams(fields)
  });
  const data = await res.json().catch(() => ({}));
  return { ok: res.ok, data };
}

async function exchangeCode(code) {
  const { clientKey, clientSecret, redirectUri } = config();
  const { ok, data } = await postForm(TIKTOK_TOKEN_URL, {
    client_key: clientKey,
    client_secret: clientSecret,
    code,
    grant_type: 'authorization_code',
    redirect_uri: redirectUri
  });
  if (!ok || !data.access_token) {
    throw new Error(data.error_description || data.error || 'Gagal menukar kode login.');
  }
  return data;
}

async function refreshTokens(refreshToken) {
  const { clientKey, clientSecret } = config();
  const { ok, data } = await postForm(TIKTOK_TOKEN_URL, {
    client_key: clientKey,
    client_secret: clientSecret,
    grant_type: 'refresh_token',
    refresh_token: refreshToken
  });
  if (!ok || !data.access_token) {
    throw new Error(data.error_description || data.error || 'Gagal memperbarui token.');
  }
  return data;
}

async function fetchUser(accessToken) {
  const res = await fetch(TIKTOK_USER_URL, {
    headers: { Authorization: `Bearer ${accessToken}` }
  });
  const body = await res.json().catch(() => ({}));
  if (!res.ok || (body.error && body.error.code && body.error.code !== 'ok')) {
    throw new Error((body.error && body.error.message) || 'Gagal mengambil profil TikTok.');
  }
  return body.data && body.data.user ? body.data.user : {};
}

function sessionFromTokens(tokens, user) {
  const now = Date.now();
  return {
    openId: tokens.open_id || user.open_id,
    accessToken: tokens.access_token,
    accessExpiresAt: now + (tokens.expires_in || 0) * 1000,
    refreshToken: tokens.refresh_token,
    refreshExpiresAt: now + (tokens.refresh_expires_in || 0) * 1000,
    scope: tokens.scope,
    user: {
      openId: user.open_id || tokens.open_id,
      displayName: user.display_name || 'Pengguna TikTok',
      avatarUrl: user.avatar_url_100 || user.avatar_url || null
    },
    connectedAt: new Date(now).toISOString()
  };
}

/** Pastikan access token masih berlaku; perbarui otomatis jika sudah kedaluwarsa. */
async function ensureFreshSession() {
  if (!session) return null;
  const margin = 60 * 1000;
  if (Date.now() < session.accessExpiresAt - margin) return session;

  if (!session.refreshToken || Date.now() > session.refreshExpiresAt) {
    session = null;
    clearSession();
    return null;
  }

  const tokens = await refreshTokens(session.refreshToken);
  const user = await fetchUser(tokens.access_token).catch(() => ({}));
  session = {
    ...sessionFromTokens(tokens, user),
    user: user.display_name ? sessionFromTokens(tokens, user).user : session.user,
    connectedAt: session.connectedAt
  };
  saveSession(session);
  return session;
}

function publicStatus() {
  if (!session) {
    return { connected: false, message: 'TikTok belum terhubung.' };
  }
  return {
    connected: true,
    message: 'Akun TikTok terhubung.',
    user: {
      displayName: session.user.displayName,
      openId: session.user.openId,
      hasAvatar: Boolean(session.user.avatarUrl)
    },
    connectedAt: session.connectedAt
  };
}

// ---------------------------------------------------------------------------
// Halaman hasil login (ditampilkan di browser setelah login TikTok)
// ---------------------------------------------------------------------------
function escapeHtml(text) {
  return String(text).replace(/[&<>"']/g, (c) => ({
    '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;'
  })[c]);
}

function resultPage(res, { ok, title, message, returnUrl }) {
  const back = returnUrl
    ? `<a class="btn" href="${escapeHtml(returnUrl)}">Kembali ke MyStreaming</a>
       <script>setTimeout(function(){ location.replace(${JSON.stringify(returnUrl)}); }, 1800);</script>`
    : '<p class="hint">Silakan kembali ke aplikasi MyStreaming. Halaman ini boleh ditutup.</p>';
  res.status(ok ? 200 : 400).send(`<!DOCTYPE html>
<html lang="id"><head><meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${escapeHtml(title)} – MyStreaming</title>
<link rel="icon" href="/icon.png"><link rel="stylesheet" href="/legal.css">
<style>
  .box{text-align:center;padding:56px 20px}
  .box img{width:84px;height:84px;border-radius:22px;box-shadow:0 14px 32px rgba(37,99,235,.25)}
  .badge{display:inline-flex;width:56px;height:56px;border-radius:50%;align-items:center;justify-content:center;
    font-size:28px;color:#fff;margin-top:20px;background:${ok ? 'linear-gradient(135deg,#2563eb,#7c3aed)' : '#ef4444'}}
  .box h1{font-size:24px;margin:16px 0 8px}
  .btn{display:inline-block;margin-top:20px;padding:12px 22px;border-radius:14px;color:#fff;text-decoration:none;
    background:linear-gradient(90deg,#2563eb,#7c3aed)}
  .hint{margin-top:16px}
</style></head>
<body><main class="wrap box" style="margin-top:48px">
  <img src="/icon.png" alt="MyStreaming">
  <div class="badge">${ok ? '✓' : '!'}</div>
  <h1>${escapeHtml(title)}</h1>
  <p>${escapeHtml(message)}</p>
  ${back}
</main></body></html>`);
}

// ---------------------------------------------------------------------------
// Status LIVE milik kita (sumber data dashboard).
// TikTok tidak menyediakan API publik untuk status LIVE, jadi live dimulai &
// diakhiri dari aplikasi MyStreaming, lalu semua perangkat membaca status ini.
// ---------------------------------------------------------------------------
const LIVE_FILE = path.join(DATA_DIR, 'live.json');
const VIEWER_TIMEOUT = 6 * 1000; // perangkat dianggap menonton jika aktif < 6 dtk

function loadLive() {
  try {
    return JSON.parse(fs.readFileSync(LIVE_FILE, 'utf8'));
  } catch {
    return null;
  }
}

function saveLive(value) {
  fs.mkdirSync(DATA_DIR, { recursive: true });
  if (value) fs.writeFileSync(LIVE_FILE, JSON.stringify(value, null, 2));
  else {
    try { fs.unlinkSync(LIVE_FILE); } catch { /* sudah tidak ada */ }
  }
}

let live = loadLive(); // { id, title, description, startedAt, peakViewers }
const viewers = new Map(); // clientId -> lastSeen (ms)

function activeViewers() {
  const now = Date.now();
  let count = 0;
  for (const [id, seen] of viewers.entries()) {
    if (now - seen > VIEWER_TIMEOUT) viewers.delete(id);
    else count++;
  }
  return count;
}

function liveSnapshot() {
  const now = Date.now();
  const count = live ? activeViewers() : 0;
  if (live && count > (live.peakViewers || 0)) {
    live.peakViewers = count;
    saveLive(live);
  }
  return {
    isLive: Boolean(live),
    id: live ? live.id : null,
    title: live ? live.title : null,
    description: live ? live.description : null,
    channel: session ? session.user.displayName : 'MyStreaming',
    startedAt: live ? live.startedAt : null,
    elapsedMs: live ? now - Date.parse(live.startedAt) : 0,
    viewers: count,
    peakViewers: live ? live.peakViewers || 0 : 0,
    serverTime: new Date(now).toISOString()
  };
}

// ---------------------------------------------------------------------------
// Rute
// ---------------------------------------------------------------------------

// Status live (dipanggil berkala oleh aplikasi; ?client=<id> dihitung penonton).
app.get('/api/live', (req, res) => {
  const client = typeof req.query.client === 'string' ? req.query.client.slice(0, 64) : '';
  if (live && client) viewers.set(client, Date.now());
  res.set('Cache-Control', 'no-store');
  res.json(liveSnapshot());
});

// Mulai live.
app.post('/api/live/start', (req, res) => {
  const title = String((req.body && req.body.title) || '').trim().slice(0, 100);
  const description = String((req.body && req.body.description) || '').trim().slice(0, 500);
  if (!title) {
    return res.status(400).json({ success: false, message: 'Judul live wajib diisi.' });
  }
  if (live) {
    return res.status(409).json({ success: false, message: 'Live sedang berlangsung.' });
  }
  viewers.clear();
  live = {
    id: 'LIVE-' + crypto.randomBytes(3).toString('hex').toUpperCase(),
    title,
    description,
    startedAt: new Date().toISOString(),
    peakViewers: 0
  };
  saveLive(live);
  console.log(`LIVE dimulai: ${title}`);
  res.json({ success: true, live: liveSnapshot() });
});

// Akhiri live.
app.post('/api/live/stop', (req, res) => {
  if (!live) return res.json({ success: true, live: liveSnapshot() });
  console.log(`LIVE berakhir: ${live.title}`);
  live = null;
  viewers.clear();
  saveLive(null);
  res.json({ success: true, live: liveSnapshot() });
});
app.get('/', (req, res) => {
  res.json({ success: true, message: 'Backend Dashboard Streaming berjalan!' });
});

// Status koneksi TikTok (dipanggil aplikasi).
app.get('/api/tiktok/status', async (req, res) => {
  try {
    await ensureFreshSession();
  } catch (err) {
    console.warn('Gagal memperbarui token:', err.message);
  }
  res.json(publicStatus());
});

// Foto profil TikTok (diteruskan lewat backend agar bisa tampil di versi web).
app.get('/api/tiktok/avatar', async (req, res) => {
  if (!session || !session.user.avatarUrl) return res.status(404).end();
  try {
    const upstream = await fetch(session.user.avatarUrl);
    if (!upstream.ok) return res.status(502).end();
    res.set('Content-Type', upstream.headers.get('content-type') || 'image/jpeg');
    res.set('Cache-Control', 'private, max-age=300');
    res.send(Buffer.from(await upstream.arrayBuffer()));
  } catch {
    res.status(502).end();
  }
});

// Memulai login TikTok.
//   ?backend=<alamat backend yang dipakai aplikasi>  (agar callback tahu tujuan)
//   ?return=<alamat aplikasi web untuk kembali>       (opsional, versi web)
app.get('/api/tiktok/login', (req, res) => {
  const { clientKey, clientSecret, redirectUri } = config();

  if (!clientKey || !clientSecret || !redirectUri) {
    return res.status(503).json({
      success: false,
      message: 'Login TikTok belum dikonfigurasi. Periksa Client Key, Client Secret, dan Redirect URI di file .env.'
    });
  }

  let callbackUrl;
  try {
    callbackUrl = new URL(redirectUri);
  } catch {
    return res.status(500).json({ success: false, message: 'Redirect URI tidak valid.' });
  }
  if (callbackUrl.protocol !== 'https:' && callbackUrl.hostname !== 'localhost') {
    return res.status(500).json({ success: false, message: 'Redirect URI harus menggunakan HTTPS.' });
  }

  const backendBase = isPrivateHttpUrl(req.query.backend)
    ? originOf(req.query.backend)
    : `http://localhost:${PORT}`;
  const returnUrl = isPrivateHttpUrl(req.query.return) ? String(req.query.return) : null;

  // State = acak + alamat backend (base64url), dibaca oleh callback.html.
  const random = crypto.randomBytes(24).toString('hex');
  const state = `${random}.${Buffer.from(backendBase).toString('base64url')}`;
  oauthStates.set(state, { createdAt: Date.now(), returnUrl });

  const params = new URLSearchParams({
    client_key: clientKey,
    response_type: 'code',
    scope: 'user.info.basic',
    redirect_uri: redirectUri,
    state
  });

  res.json({
    success: true,
    loginUrl: `${TIKTOK_AUTH_URL}?${params.toString()}`,
    message: 'URL login TikTok berhasil disiapkan.'
  });
});

// Callback OAuth TikTok (diteruskan dari callback.html di GitHub Pages).
app.get('/api/tiktok/callback', async (req, res) => {
  const { code, state, error, error_description } = req.query;
  const info = state ? oauthStates.get(state) : null;
  const returnUrl = info ? info.returnUrl : null;

  if (error) {
    if (state) oauthStates.delete(state);
    return resultPage(res, {
      ok: false,
      title: 'Login dibatalkan',
      message: `TikTok mengembalikan pesan: ${error_description || error}`,
      returnUrl
    });
  }

  if (!code || !state || !info || Date.now() - info.createdAt > STATE_MAX_AGE) {
    if (state) oauthStates.delete(state);
    return resultPage(res, {
      ok: false,
      title: 'Sesi login tidak valid',
      message: 'Sesi login sudah kedaluwarsa atau tidak dikenali. Silakan ulangi dari aplikasi.',
      returnUrl
    });
  }

  oauthStates.delete(state); // sekali pakai

  try {
    const tokens = await exchangeCode(String(code));
    const user = await fetchUser(tokens.access_token);
    session = sessionFromTokens(tokens, user);
    saveSession(session);
    console.log(`TikTok terhubung: ${session.user.displayName}`);
    return resultPage(res, {
      ok: true,
      title: 'Akun TikTok terhubung',
      message: `Halo, ${session.user.displayName}! Akun kamu sudah terhubung ke MyStreaming.`,
      returnUrl
    });
  } catch (err) {
    console.error('Login TikTok gagal:', err.message);
    return resultPage(res, {
      ok: false,
      title: 'Gagal menghubungkan',
      message: err.message,
      returnUrl
    });
  }
});

// Memutus koneksi TikTok.
app.post('/api/tiktok/logout', async (req, res) => {
  const { clientKey, clientSecret } = config();
  if (session && session.accessToken) {
    await postForm(TIKTOK_REVOKE_URL, {
      client_key: clientKey,
      client_secret: clientSecret,
      token: session.accessToken
    }).catch(() => {});
  }
  session = null;
  clearSession();
  res.json({ success: true, connected: false, message: 'Koneksi TikTok diputus.' });
});

app.listen(PORT, '0.0.0.0', () => {
  console.log(`Backend berjalan di http://localhost:${PORT}`);
});
