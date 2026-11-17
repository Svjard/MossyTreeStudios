begin;

alter table public.mission_lobbies add column if not exists setup jsonb;

create or replace function public.mission_board_setup(chosen_role text default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
    player uuid := auth.uid();
    lobby public.mission_lobbies%rowtype;
    roles text[] := array['Pilot', 'Gunner', 'Engineer', 'Navigator'];
    suits text[] := array['♥', '♦', '♣', '♠'];
    available_roles text[];
    own_role text;
    armada jsonb;
    supply jsonb;
    crew jsonb;
    board jsonb;
    view_crew jsonb;
    viewer_seat integer;
    hand_limit integer;
    card_index integer := 0;
begin
    if player is null then
        raise exception 'Sign in to view a mission' using errcode = '42501';
    end if;
    perform pg_catalog.pg_advisory_xact_lock(61437, 1);

    select l.* into lobby
    from public.mission_lobbies l
    join public.mission_lobby_members m on m.lobby_id = l.id
    where m.player_id = player and m.left_at is null and l.ready_at is not null;
    if lobby.id is null then
        return jsonb_build_object('status', 'unavailable');
    end if;

    board := lobby.setup;
    if board is null then
        if exists (select 1 from public.mission_lobby_members
                   where lobby_id = lobby.id and left_at is not null) then
            return jsonb_build_object('status', 'crew_left');
        end if;
        select specialist into own_role from public.mission_lobby_members
        where lobby_id = lobby.id and player_id = player;
        select array(select role from unnest(roles) as r(role)
                     where not exists (select 1 from public.mission_lobby_members
                                       where lobby_id = lobby.id and specialist = r.role))
        into available_roles;

        if chosen_role is not null and own_role is null and chosen_role = any(available_roles) then
            update public.mission_lobby_members set specialist = chosen_role
            where lobby_id = lobby.id and player_id = player;
            own_role := chosen_role;
            available_roles := array_remove(available_roles, chosen_role);
        end if;

        if exists (select 1 from public.mission_lobby_members
                   where lobby_id = lobby.id and specialist is null) then
            return jsonb_build_object('status', 'choosing_roles', 'own_role', own_role,
                                      'available_roles', available_roles);
        end if;

        hand_limit := (array[8, 7, 6, 5])[lobby.total_players];
        select jsonb_agg(jsonb_build_object('rank', rank, 'suit', suit) order by tier, random())
        into armada
        from unnest(array['J', 'Q', 'K']) with ordinality as ranks(rank, tier)
        cross join unnest(suits) as suit_options(suit);

        select jsonb_agg(data.card order by random()) into supply
        from (
            select jsonb_build_object('rank', rank, 'suit', suit) as card
            from unnest(array['2','3','4','5','6','7','8','9','10','A']) as ranks(rank)
            cross join unnest(suits) as suit_options(suit)
            union all
            select jsonb_build_object('rank', 'EMP', 'suit', '', 'copy', copy)
            from generate_series(1, (array[0, 1, 2, 2])[lobby.total_players]) as emps(copy)
        ) as data;

        select jsonb_agg(jsonb_build_object(
            'player_id', player_id, 'callsign', callsign, 'role', specialist, 'hand', '[]'::jsonb
        ) order by is_host desc, joined_at, player_id) into crew
        from public.mission_lobby_members where lobby_id = lobby.id;

        for bot in 1..lobby.ai_players loop
            crew := crew || jsonb_build_array(jsonb_build_object(
                'callsign', 'AI ' || bot, 'role', available_roles[bot], 'hand', '[]'::jsonb
            ));
        end loop;

        for round_index in 1..hand_limit loop
            for seat in 0..(lobby.total_players - 1) loop
                crew := jsonb_set(crew, array[seat::text, 'hand'],
                    (crew->seat->'hand') || jsonb_build_array(supply->card_index));
                card_index := card_index + 1;
            end loop;
        end loop;

        board := jsonb_build_object(
            'current_ship', armada->0,
            'sensor_ship', armada->1,
            'armada', (armada - 0) - 0,
            'supply', (select jsonb_agg(card order by idx) from jsonb_array_elements(supply)
                       with ordinality as pile(card, idx) where idx > card_index),
            'scrap', '[]'::jsonb,
            'reserve', '[]'::jsonb,
            'crew', crew,
            'hand_limit', hand_limit,
            'starting_seat', floor(random() * lobby.total_players)::integer
        );
        update public.mission_lobbies set setup = board where id = lobby.id;
    end if;

    select (ordinality - 1)::integer into viewer_seat
    from jsonb_array_elements(board->'crew') with ordinality as seats(member, ordinality)
    where member->>'player_id' = player::text;
    if viewer_seat is null then
        return jsonb_build_object('status', 'unavailable');
    end if;

    select jsonb_agg(
        (member - 'player_id' - 'hand') || jsonb_build_object('hand_count', jsonb_array_length(member->'hand'))
        || case when ordinality - 1 = viewer_seat then jsonb_build_object('hand', member->'hand') else '{}'::jsonb end
        order by ordinality
    ) into view_crew
    from jsonb_array_elements(board->'crew') with ordinality as seats(member, ordinality);

    return jsonb_build_object('status', 'board_ready', 'board',
        (board - 'armada' - 'supply' - 'crew') || jsonb_build_object(
            'armada_count', jsonb_array_length(board->'armada'),
            'supply_count', jsonb_array_length(board->'supply'),
            'crew', view_crew,
            'viewer_seat', viewer_seat
        )
    );
end;
$$;

revoke all on function public.mission_board_setup(text) from public, anon, authenticated;
grant execute on function public.mission_board_setup(text) to authenticated;

commit;
