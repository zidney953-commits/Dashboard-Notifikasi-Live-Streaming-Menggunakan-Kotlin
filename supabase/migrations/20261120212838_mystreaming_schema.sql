-- =====================================================================
-- MyStreaming: jadwal/riwayat live, penonton aktif, dan notifikasi
-- =====================================================================

create table public.live_sessions (
  id            uuid primary key default gen_random_uuid(),
  title         text not null check (char_length(title) between 3 and 100),
  description   text not null default '' check (char_length(description) <= 500),
  category      text not null default 'Umum' check (char_length(category) between 1 and 40),
  status        text not null default 'scheduled' check (status in ('scheduled', 'live', 'ended')),
  scheduled_at  timestamptz,
  started_at    timestamptz,
  ended_at      timestamptz,
  peak_viewers  integer not null default 0 check (peak_viewers >= 0),
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);

-- Hanya boleh ada satu live yang sedang berlangsung.
create unique index live_sessions_one_live on public.live_sessions ((status)) where status = 'live';
create index live_sessions_created_at on public.live_sessions (created_at desc);

create table public.live_viewers (
  session_id uuid not null references public.live_sessions(id) on delete cascade,
  client_id  text not null check (char_length(client_id) between 1 and 64),
  last_seen  timestamptz not null default now(),
  primary key (session_id, client_id)
);

create table public.notifications (
  id          uuid primary key default gen_random_uuid(),
  title       text not null check (char_length(title) between 1 and 120),
  message     text not null check (char_length(message) between 1 and 500),
  type        text not null default 'info' check (type in ('live', 'schedule', 'info')),
  is_read     boolean not null default false,
  session_id  uuid references public.live_sessions(id) on delete set null,
  created_at  timestamptz not null default now()
);
create index notifications_created_at on public.notifications (created_at desc);

-- ---------------------------------------------------------------------
-- Trigger: waktu otomatis (updated_at, started_at, ended_at)
-- ---------------------------------------------------------------------
create or replace function public.live_sessions_set_times()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  new.updated_at := now();
  if new.status = 'live' and (tg_op = 'INSERT' or old.status is distinct from 'live') then
    new.started_at := now();
    new.ended_at := null;
    new.peak_viewers := 0;
  end if;
  if new.status = 'ended' and (tg_op = 'INSERT' or old.status is distinct from 'ended') then
    new.ended_at := now();
  end if;
  return new;
end;
$$;

create trigger live_sessions_set_times
before insert or update on public.live_sessions
for each row execute function public.live_sessions_set_times();

-- ---------------------------------------------------------------------
-- Trigger: notifikasi otomatis saat jadwal dibuat, live dimulai/berakhir
-- ---------------------------------------------------------------------
create or replace function public.live_sessions_notify()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if tg_op = 'INSERT' and new.status = 'scheduled' then
    insert into notifications (title, message, type, session_id)
    values ('Jadwal live baru',
            '"' || new.title || '" dijadwalkan'
              || coalesce(' pada ' || to_char(new.scheduled_at at time zone 'Asia/Jakarta', 'DD/MM/YYYY HH24:MI') || ' WIB', '')
              || '.',
            'schedule', new.id);
  end if;
  if new.status = 'live' and (tg_op = 'INSERT' or old.status is distinct from 'live') then
    insert into notifications (title, message, type, session_id)
    values ('Live dimulai', '"' || new.title || '" sedang berlangsung sekarang.', 'live', new.id);
  end if;
  if tg_op = 'UPDATE' and new.status = 'ended' and old.status = 'live' then
    insert into notifications (title, message, type, session_id)
    values ('Live berakhir',
            '"' || new.title || '" telah selesai (durasi '
              || to_char(new.ended_at - new.started_at, 'HH24:MI:SS') || ').',
            'info', new.id);
  end if;
  return new;
end;
$$;

create trigger live_sessions_notify
after insert or update on public.live_sessions
for each row execute function public.live_sessions_notify();

-- ---------------------------------------------------------------------
-- RPC: status live + hitung penonton aktif (dipanggil tiap 1 detik)
-- ---------------------------------------------------------------------
create or replace function public.live_status(p_client text default null)
returns json
language plpgsql
security definer
set search_path = public
as $$
declare
  s live_sessions;
  v integer;
begin
  select * into s from live_sessions where status = 'live' limit 1;
  if s.id is null then
    return json_build_object('is_live', false, 'viewers', 0, 'server_time', now());
  end if;

  if p_client is not null and char_length(p_client) between 1 and 64 then
    insert into live_viewers (session_id, client_id, last_seen)
    values (s.id, p_client, now())
    on conflict (session_id, client_id) do update set last_seen = excluded.last_seen;
  end if;

  select count(*) into v
  from live_viewers
  where session_id = s.id and last_seen > now() - interval '6 seconds';

  if v > s.peak_viewers then
    update live_sessions set peak_viewers = v where id = s.id;
    s.peak_viewers := v;
  end if;

  return json_build_object('is_live', true, 'session', row_to_json(s),
                           'viewers', v, 'server_time', now());
end;
$$;

-- ---------------------------------------------------------------------
-- Keamanan (RLS). Prototipe tanpa login: aplikasi memakai kunci publik.
-- ---------------------------------------------------------------------
alter table public.live_sessions enable row level security;
alter table public.live_viewers  enable row level security;
alter table public.notifications enable row level security;

create policy "baca jadwal live"   on public.live_sessions for select to anon, authenticated using (true);
create policy "tambah jadwal live" on public.live_sessions for insert to anon, authenticated with check (true);
create policy "ubah jadwal live"   on public.live_sessions for update to anon, authenticated using (true) with check (true);
create policy "hapus jadwal live"  on public.live_sessions for delete to anon, authenticated using (status <> 'live');

create policy "baca notifikasi"  on public.notifications for select to anon, authenticated using (true);
create policy "ubah notifikasi"  on public.notifications for update to anon, authenticated using (true) with check (true);
create policy "hapus notifikasi" on public.notifications for delete to anon, authenticated using (true);
-- live_viewers tidak punya policy: hanya diakses lewat fungsi live_status().

revoke all on function public.live_status(text) from public;
grant execute on function public.live_status(text) to anon, authenticated;
revoke all on function public.live_sessions_notify() from public, anon, authenticated;
