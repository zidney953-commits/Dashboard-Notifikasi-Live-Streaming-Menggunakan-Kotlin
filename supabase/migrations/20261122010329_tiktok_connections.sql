create table if not exists public.tiktok_connections (
  device_id text primary key,
  open_id text,
  display_name text not null default 'Pengguna TikTok',
  avatar_url text,
  access_token text not null,
  access_expires_at timestamptz not null,
  refresh_token text,
  refresh_expires_at timestamptz,
  scope text,
  connected_at timestamptz not null default now()
);
create table if not exists public.tiktok_oauth_states (
  state text primary key,
  device_id text not null,
  return_url text,
  created_at timestamptz not null default now()
);
-- Hanya Edge Function (service role) yang boleh membaca/menulis token.
alter table public.tiktok_connections enable row level security;
alter table public.tiktok_oauth_states enable row level security;
revoke all on public.tiktok_connections from anon, authenticated;
revoke all on public.tiktok_oauth_states from anon, authenticated;
