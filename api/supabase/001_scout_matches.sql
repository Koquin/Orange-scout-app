create table if not exists public.scout_matches (
    id text primary key check (id ~ '^[a-f0-9]{32}$'),
    played_on date not null,
    mode text not null check (mode in ('1x1', '3x3', '5x5')),
    score_one integer not null check (score_one >= 0),
    score_two integer not null check (score_two >= 0),
    city text,
    players jsonb not null check (jsonb_typeof(players) = 'array'),
    received_at timestamptz not null default now()
);

alter table public.scout_matches enable row level security;
revoke all on public.scout_matches from anon, authenticated;
grant select, insert on public.scout_matches to service_role;
