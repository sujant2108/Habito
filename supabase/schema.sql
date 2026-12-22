-- =====================================================================
-- Habit Buddy - Supabase schema
-- Run this ONCE in: Supabase Dashboard -> SQL Editor -> New query -> Run
-- Run it BEFORE creating any user accounts in the app.
-- =====================================================================

-- ---------- TABLES ----------
create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username text unique not null,
  name text not null default 'Friend',
  avatar text not null default '🧸',
  goal text not null default 'Drink more water',
  created_at timestamptz not null default now()
);

-- Private details (phone, age) are NOT visible to other users
create table public.profile_private (
  id uuid primary key references public.profiles(id) on delete cascade,
  phone text,
  age int check (age is null or age between 5 and 110)
);

create table public.habits (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  title text not null,
  subtitle text not null default '',
  icon text not null default '✅',
  created_at timestamptz not null default now()
);

create table public.habit_logs (
  id uuid primary key default gen_random_uuid(),
  habit_id uuid not null references public.habits(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  day date not null,
  created_at timestamptz not null default now(),
  unique (habit_id, day)
);

create table public.daily_stats (
  user_id uuid not null references public.profiles(id) on delete cascade,
  day date not null,
  water int not null default 0 check (water between 0 and 20),
  sleep_hours numeric(4,1) not null default 0 check (sleep_hours between 0 and 24),
  workout_hours numeric(4,1) not null default 0 check (workout_hours between 0 and 24),
  exercise_type text not null default 'Bike',
  exercise_km numeric(6,1) not null default 0 check (exercise_km >= 0),
  steps int not null default 0 check (steps >= 0),
  heart_rate int not null default 0 check (heart_rate >= 0),
  primary key (user_id, day)
);

create table public.devices (
  user_id uuid not null references public.profiles(id) on delete cascade,
  name text not null,
  connected boolean not null default false,
  primary key (user_id, name)
);

create table public.challenges (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  icon text not null default '🏆',
  description text not null default '',
  goal_points int not null default 300,
  ends_on date not null,
  created_at timestamptz not null default now()
);

create table public.challenge_members (
  challenge_id uuid not null references public.challenges(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  points int not null default 0,
  last_log_at timestamptz,
  joined_at timestamptz not null default now(),
  primary key (challenge_id, user_id)
);

create table public.challenge_logs (
  id bigint generated always as identity primary key,
  challenge_id uuid not null references public.challenges(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  points int not null,
  verified boolean not null default false,
  created_at timestamptz not null default now()
);

create table public.friendships (
  requester uuid not null references public.profiles(id) on delete cascade,
  addressee uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (requester, addressee),
  check (requester <> addressee)
);

create table public.messages (
  id bigint generated always as identity primary key,
  sender uuid not null references public.profiles(id) on delete cascade,
  receiver uuid not null references public.profiles(id) on delete cascade,
  body text not null check (char_length(body) between 1 and 1000),
  created_at timestamptz not null default now()
);

create table public.reports (
  id bigint generated always as identity primary key,
  reporter uuid not null references public.profiles(id) on delete cascade,
  challenge_id uuid references public.challenges(id) on delete set null,
  reported_user uuid not null references public.profiles(id) on delete cascade,
  reason text not null default '',
  created_at timestamptz not null default now()
);

create index on public.habit_logs (user_id, day);
create index on public.messages (sender, receiver, created_at);
create index on public.challenge_members (challenge_id, points desc);

-- ---------- NEW USER SETUP ----------
-- When someone signs up: create profile, default habits and band list
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
declare nm text; uname text;
begin
  nm := coalesce(nullif(trim(new.raw_user_meta_data->>'name'), ''), split_part(new.email, '@', 1));
  uname := lower(regexp_replace(nm, '[^a-zA-Z0-9]', '', 'g'));
  if uname = '' then uname := 'buddy'; end if;
  uname := uname || floor(1000 + random() * 9000)::int::text;

  insert into public.profiles (id, username, name) values (new.id, uname, nm);
  insert into public.profile_private (id) values (new.id);

  insert into public.habits (user_id, title, subtitle, icon) values
    (new.id, 'Drink Water',    'Every 30 minutes', '💧'),
    (new.id, 'Workout',        'For 30 minutes',   '🏋️'),
    (new.id, 'Write Journal',  'End of the day',   '📓'),
    (new.id, 'Read 10 pages',  'Before bed',       '📖'),
    (new.id, 'Meditate',       'For 5 minutes',    '🧘'),
    (new.id, 'Sleep early',    'Before 11 PM',     '🌙');

  insert into public.devices (user_id, name)
  select new.id, d from unnest(array['Mi Smart Band','Fitbit','Apple Watch','Noise ColorFit']) as d;
  return new;
end $$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------- ROW LEVEL SECURITY ----------
alter table public.profiles           enable row level security;
alter table public.profile_private    enable row level security;
alter table public.habits             enable row level security;
alter table public.habit_logs         enable row level security;
alter table public.daily_stats        enable row level security;
alter table public.devices            enable row level security;
alter table public.challenges         enable row level security;
alter table public.challenge_members  enable row level security;
alter table public.challenge_logs     enable row level security;
alter table public.friendships        enable row level security;
alter table public.messages           enable row level security;
alter table public.reports            enable row level security;

create policy "profiles readable by signed-in users" on public.profiles
  for select to authenticated using (true);
create policy "update own profile" on public.profiles
  for update to authenticated using (id = auth.uid()) with check (id = auth.uid());

create policy "own private profile" on public.profile_private
  for all to authenticated using (id = auth.uid()) with check (id = auth.uid());

create policy "own habits" on public.habits
  for all to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());

create policy "read own habit logs" on public.habit_logs
  for select to authenticated using (user_id = auth.uid());
create policy "delete own habit logs" on public.habit_logs
  for delete to authenticated using (user_id = auth.uid());
create policy "add own habit logs (today +-1 day, own habit)" on public.habit_logs
  for insert to authenticated with check (
    user_id = auth.uid()
    and day between current_date - 1 and current_date + 1
    and exists (select 1 from public.habits h where h.id = habit_id and h.user_id = auth.uid())
  );

create policy "own daily stats" on public.daily_stats
  for all to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());

create policy "own devices" on public.devices
  for all to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());

create policy "challenges readable" on public.challenges
  for select to authenticated using (true);

create policy "members readable" on public.challenge_members
  for select to authenticated using (true);
-- Users can only join with 0 points. Points can ONLY change through log_challenge().
create policy "join challenge with zero points" on public.challenge_members
  for insert to authenticated with check (user_id = auth.uid() and points = 0 and last_log_at is null);
create policy "leave challenge" on public.challenge_members
  for delete to authenticated using (user_id = auth.uid());

create policy "read own challenge logs" on public.challenge_logs
  for select to authenticated using (user_id = auth.uid());

create policy "see own friendships" on public.friendships
  for select to authenticated using (requester = auth.uid() or addressee = auth.uid());
create policy "remove own friendships" on public.friendships
  for delete to authenticated using (requester = auth.uid() or addressee = auth.uid());

create policy "read own messages" on public.messages
  for select to authenticated using (sender = auth.uid() or receiver = auth.uid());
create policy "send messages to friends only" on public.messages
  for insert to authenticated with check (
    sender = auth.uid()
    and exists (
      select 1 from public.friendships f
      where (f.requester = sender and f.addressee = receiver)
         or (f.requester = receiver and f.addressee = sender)
    )
  );

create policy "file reports" on public.reports
  for insert to authenticated with check (reporter = auth.uid());

-- ---------- FUNCTIONS (called from the app) ----------

-- Add a friend by username
create or replace function public.add_friend(p_username text)
returns void language plpgsql security definer set search_path = public as $$
declare fid uuid;
begin
  if auth.uid() is null then raise exception 'Not signed in'; end if;
  select id into fid from public.profiles where lower(username) = lower(trim(p_username));
  if fid is null then raise exception 'No user with that username'; end if;
  if fid = auth.uid() then raise exception 'You cannot add yourself'; end if;
  if exists (select 1 from public.friendships
             where (requester = auth.uid() and addressee = fid)
                or (requester = fid and addressee = auth.uid())) then
    raise exception 'Already friends';
  end if;
  insert into public.friendships (requester, addressee) values (auth.uid(), fid);
end $$;

create or replace function public.my_friends()
returns table (id uuid, name text, username text, avatar text)
language sql security definer stable set search_path = public as $$
  select p.id, p.name, p.username, p.avatar
  from public.profiles p
  where p.id in (
    select addressee from public.friendships where requester = auth.uid()
    union
    select requester from public.friendships where addressee = auth.uid()
  )
  order by p.name
$$;

-- All challenges with member count, my status and top-5 leaderboard
create or replace function public.challenges_overview()
returns jsonb language sql security definer stable set search_path = public as $$
  select coalesce(jsonb_agg(x.j order by x.created_at), '[]'::jsonb)
  from (
    select c.created_at, jsonb_build_object(
      'id', c.id, 'title', c.title, 'icon', c.icon, 'description', c.description,
      'goal', c.goal_points, 'ends_on', c.ends_on,
      'members', (select count(*) from public.challenge_members m where m.challenge_id = c.id),
      'joined', exists (select 1 from public.challenge_members m
                        where m.challenge_id = c.id and m.user_id = auth.uid()),
      'my_points', coalesce((select m.points from public.challenge_members m
                             where m.challenge_id = c.id and m.user_id = auth.uid()), 0),
      'board', coalesce((
        select jsonb_agg(jsonb_build_object(
                 'user_id', t.user_id, 'name', t.name, 'avatar', t.avatar, 'points', t.points)
               order by t.points desc)
        from (
          select m.user_id, p.name, p.avatar, m.points
          from public.challenge_members m
          join public.profiles p on p.id = m.user_id
          where m.challenge_id = c.id
          order by m.points desc limit 5
        ) t), '[]'::jsonb)
    ) as j
    from public.challenges c
  ) x
$$;

-- ANTI-CHEAT: the only way to earn challenge points.
--  * 30-minute cooldown between logs (server clock)
--  * max 30 points per challenge per day
--  * self-reported log = 10 pts, band-verified log = 20 pts
--    (verified only counts if the user really has a connected band)
create or replace function public.log_challenge(p_challenge uuid, p_verified boolean default false)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  uid uuid := auth.uid();
  m public.challenge_members;
  ch public.challenges;
  today_pts int;
  pts int;
  is_verified boolean;
  mins_left int;
begin
  if uid is null then raise exception 'Not signed in'; end if;

  select * into ch from public.challenges where id = p_challenge;
  if not found then raise exception 'Challenge not found'; end if;
  if ch.ends_on < current_date then
    return jsonb_build_object('ok', false, 'message', 'This challenge has ended');
  end if;

  select * into m from public.challenge_members
   where challenge_id = p_challenge and user_id = uid;
  if not found then raise exception 'Join the challenge first'; end if;

  if m.last_log_at is not null and now() - m.last_log_at < interval '30 minutes' then
    mins_left := ceil(extract(epoch from (interval '30 minutes' - (now() - m.last_log_at))) / 60)::int;
    return jsonb_build_object('ok', false,
      'message', 'Cooldown: try again in ' || mins_left::text || ' min');
  end if;

  select coalesce(sum(points), 0) into today_pts
    from public.challenge_logs
   where challenge_id = p_challenge and user_id = uid
     and (created_at at time zone 'UTC')::date = (now() at time zone 'UTC')::date;

  is_verified := coalesce(p_verified, false)
    and exists (select 1 from public.devices d where d.user_id = uid and d.connected);
  pts := case when is_verified then 20 else 10 end;

  if today_pts + pts > 30 then
    return jsonb_build_object('ok', false, 'message', 'Daily cap of 30 points reached');
  end if;

  insert into public.challenge_logs (challenge_id, user_id, points, verified)
  values (p_challenge, uid, pts, is_verified);

  update public.challenge_members
     set points = points + pts, last_log_at = now()
   where challenge_id = p_challenge and user_id = uid;

  return jsonb_build_object('ok', true,
    'message', '+' || pts::text || ' points' || case when is_verified then ' (verified)' else '' end,
    'points', pts);
end $$;

-- ---------- REALTIME (live chat) ----------
do $$ begin
  alter publication supabase_realtime add table public.messages;
exception when duplicate_object then null;
end $$;

-- ---------- SAMPLE CHALLENGES ----------
insert into public.challenges (title, icon, description, goal_points, ends_on) values
  ('30-Day Water Streak', '💧', 'Drink enough water every day', 300, current_date + 30),
  ('10K Steps Club',      '👟', 'Hit your step goal daily',     200, current_date + 14),
  ('Sleep Before 11',     '🌙', 'Build a healthy sleep routine', 250, current_date + 20);
