begin;

create table if not exists public.mission_lobbies (
    id uuid primary key default gen_random_uuid(),
    created_at timestamptz not null default now(),
    total_players integer not null check (total_players between 2 and 4),
    ai_players integer not null check (ai_players between 0 and total_players - 2),
    difficulty text not null check (difficulty in ('Cadet', 'Veteran', 'Admiral')),
    ready_at timestamptz
);

create table if not exists public.mission_lobby_members (
    lobby_id uuid not null references public.mission_lobbies on delete cascade,
    player_id uuid not null,
    callsign text not null,
    specialist text,
    is_host boolean not null default false,
    joined_at timestamptz not null default now(),
    last_seen timestamptz not null default now(),
    left_at timestamptz,
    primary key (lobby_id, player_id)
);

create unique index if not exists mission_one_active_seat
    on public.mission_lobby_members (player_id) where left_at is null;
create index if not exists mission_waiting_order
    on public.mission_lobbies (created_at, id) where ready_at is null;

alter table public.mission_lobbies enable row level security;
alter table public.mission_lobby_members enable row level security;
revoke all on public.mission_lobbies, public.mission_lobby_members from public, anon, authenticated;

create or replace function public.mission_matchmaking(
    action text,
    mission_config jsonb default '{}'::jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
    player uuid := auth.uid();
    current_time_utc timestamptz;
    lobby public.mission_lobbies%rowtype;
    host boolean;
    seats integer;
    roster jsonb;
    total integer;
    bots integer;
    callsign_text text;
    difficulty_text text;
    specialist_text text;
begin
    if player is null then
        raise exception 'Sign in to find a mission' using errcode = '42501';
    end if;
    if action is null or action not in ('create', 'search', 'status', 'leave') then
        raise exception 'Invalid matchmaking action' using errcode = '22023';
    end if;

    -- Serialize the short matchmaking transaction so capacity and FIFO order
    -- remain correct when multiple clients search at the same time.
    perform pg_catalog.pg_advisory_xact_lock(61437, 1);
    current_time_utc := clock_timestamp();

    delete from public.mission_lobbies l
    where l.ready_at is null and exists (
        select 1 from public.mission_lobby_members m
        where m.lobby_id = l.id and m.is_host
          and m.last_seen < current_time_utc - interval '60 seconds'
    );
    delete from public.mission_lobby_members m
    using public.mission_lobbies l
    where m.lobby_id = l.id and l.ready_at is null and not m.is_host
      and m.last_seen < current_time_utc - interval '60 seconds';

    select l.* into lobby
    from public.mission_lobbies l
    join public.mission_lobby_members m on m.lobby_id = l.id
    where m.player_id = player and m.left_at is null;

    if action = 'leave' then
        if lobby.id is not null then
            select m.is_host into host from public.mission_lobby_members m
            where m.lobby_id = lobby.id and m.player_id = player;
            if lobby.ready_at is not null then
                update public.mission_lobby_members m set left_at = current_time_utc
                where m.lobby_id = lobby.id and m.player_id = player;
            elsif host then
                delete from public.mission_lobbies where id = lobby.id;
            else
                delete from public.mission_lobby_members m
                where m.lobby_id = lobby.id and m.player_id = player;
            end if;
        end if;
        return jsonb_build_object('status', 'left');
    end if;

    if lobby.id is null and action = 'create' then
        total := (mission_config->>'total_players')::integer;
        bots := (mission_config->>'ai_players')::integer;
        callsign_text := btrim(mission_config->>'callsign');
        difficulty_text := mission_config->>'difficulty';
        specialist_text := mission_config->>'specialist';
        if total is null or total not between 2 and 4
           or bots is null or bots not between 0 and total - 2
           or callsign_text is null or char_length(callsign_text) not between 1 and 32
           or difficulty_text is null or difficulty_text not in ('Cadet', 'Veteran', 'Admiral')
           or specialist_text is null or specialist_text not in ('Pilot', 'Gunner', 'Engineer', 'Navigator') then
            raise exception 'Invalid mission configuration' using errcode = '22023';
        end if;

        insert into public.mission_lobbies (created_at, total_players, ai_players, difficulty)
        values (current_time_utc, total, bots, difficulty_text) returning * into lobby;
        insert into public.mission_lobby_members (lobby_id, player_id, callsign, specialist, is_host, joined_at, last_seen)
        values (lobby.id, player, callsign_text, specialist_text, true, current_time_utc, current_time_utc);
    elsif lobby.id is null and action = 'search' then
        select l.* into lobby
        from public.mission_lobbies l
        where l.ready_at is null and (
            select count(*) from public.mission_lobby_members m where m.lobby_id = l.id
        ) < l.total_players - l.ai_players
        order by l.created_at, l.id
        limit 1;

        if lobby.id is not null then
            insert into public.mission_lobby_members (lobby_id, player_id, callsign, joined_at, last_seen)
            values (lobby.id, player, 'Crew-' || left(player::text, 5), current_time_utc, current_time_utc);
        end if;
    end if;

    if lobby.id is null then
        return jsonb_build_object('status', 'searching');
    end if;

    update public.mission_lobby_members m set last_seen = current_time_utc
    where m.lobby_id = lobby.id and m.player_id = player;
    select count(*), jsonb_agg(jsonb_build_object(
        'callsign', m.callsign, 'specialist', m.specialist, 'host', m.is_host
    ) order by m.joined_at, m.player_id)
    into seats, roster
    from public.mission_lobby_members m where m.lobby_id = lobby.id;

    if lobby.ready_at is null and seats = lobby.total_players - lobby.ai_players then
        update public.mission_lobbies set ready_at = current_time_utc
        where id = lobby.id returning * into lobby;
    end if;

    return jsonb_build_object(
        'id', lobby.id,
        'status', case when lobby.ready_at is null then 'waiting' else 'ready' end,
        'difficulty', lobby.difficulty,
        'ai_players', lobby.ai_players,
        'human_target', lobby.total_players - lobby.ai_players,
        'human_joined', seats,
        'is_host', (select m.is_host from public.mission_lobby_members m
                    where m.lobby_id = lobby.id and m.player_id = player),
        'crew', roster
    );
end;
$$;

revoke all on function public.mission_matchmaking(text, jsonb) from public, anon, authenticated;
grant execute on function public.mission_matchmaking(text, jsonb) to authenticated;

commit;
