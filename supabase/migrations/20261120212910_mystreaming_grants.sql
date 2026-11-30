grant usage on schema public to anon, authenticated;
grant select, insert, update, delete on public.live_sessions to anon, authenticated;
grant select, update, delete on public.notifications to anon, authenticated;
-- live_viewers sengaja tidak diberi akses langsung (hanya lewat live_status()).
