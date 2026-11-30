alter table public.live_sessions
  add column if not exists notify_enabled boolean not null default true,
  add column if not exists sound_enabled boolean not null default true,
  add column if not exists reminder_sent boolean not null default false;

alter table public.notifications
  add column if not exists play_sound boolean not null default false;

-- Jadwal lama yang sudah lewat tidak perlu diingatkan lagi.
update public.live_sessions set reminder_sent = true
where scheduled_at is null or scheduled_at <= now() or status <> 'scheduled';

-- Jadwal diubah → pengingat dikirim ulang pada waktu yang baru.
create or replace function public.live_sessions_set_times()
returns trigger language plpgsql set search_path to 'public' as $$
begin
  new.updated_at := now();
  if tg_op = 'UPDATE' and new.scheduled_at is distinct from old.scheduled_at then
    new.reminder_sent := coalesce(new.scheduled_at <= now(), true);
  end if;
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

-- Membuat notifikasi pengingat untuk jadwal yang waktunya sudah tiba.
create or replace function public.send_due_reminders()
returns integer language plpgsql security definer set search_path to 'public' as $$
declare
  s record;
  n integer := 0;
begin
  for s in
    update live_sessions set reminder_sent = true
    where status = 'scheduled' and not reminder_sent
      and scheduled_at is not null and scheduled_at <= now()
    returning id, title, scheduled_at, notify_enabled, sound_enabled
  loop
    if s.notify_enabled then
      insert into notifications (title, message, type, session_id, play_sound)
      values ('Waktunya live!',
              '"' || s.title || '" dijadwalkan pukul '
                || to_char(s.scheduled_at at time zone 'Asia/Jakarta', 'HH24:MI') || ' WIB. Ayo mulai live sekarang.',
              'reminder', s.id, s.sound_enabled);
      n := n + 1;
    end if;
  end loop;
  return n;
end;
$$;
revoke all on function public.send_due_reminders() from public;
grant execute on function public.send_due_reminders() to anon, authenticated, service_role;

create extension if not exists pg_cron;
select cron.schedule('mystreaming-reminders', '* * * * *', 'select public.send_due_reminders()');
