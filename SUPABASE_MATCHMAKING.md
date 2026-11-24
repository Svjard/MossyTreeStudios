## Online Matchmaking via Supabase

Online missions use Supabase Auth and PostgreSQL RPCs. The Godot client does not
read or write matchmaking tables directly. It calls two server-side functions:
`mission_matchmaking` for lobby membership and `mission_board_setup` for role
selection and the initial deal.

### Client and Database Architecture

- `scripts/lobby_client.gd` is the `LobbyClient` autoload. It reads `supabase.cfg`,
  creates an anonymous Auth session, refreshes it as needed, and sends HTTPS
  POST requests to `/rest/v1/rpc/...`. The refresh token is saved in Godot's
  `user://last_hegemon_online_session.cfg`; the publishable key is sent as the
  `apikey` header and the signed-in user's access token as the bearer token.
- `scripts/mission_lobby.gd` drives the create/search screen. It checks the
  lobby every four seconds, displays the crew and selected roles, and lets a
  player cancel or leave. A new game with more than one human enters this flow;
  a solo human mission with AI crew uses the local save flow.
- `public.mission_lobbies` stores mission settings and readiness. Its member
  rows in `public.mission_lobby_members` store the player ID, call sign,
  specialist, host flag, join time, and heartbeat. The database enforces one
  active seat per player. RLS is enabled and direct table access is revoked;
  authenticated clients are granted access to the two RPCs described here.
- `mission_matchmaking` validates mission settings (2–4 total seats, with at
  least two humans) and serializes matchmaking with a PostgreSQL advisory
  transaction lock. Searches take the oldest waiting
  lobby with a free human seat. A host can create or cancel a lobby; guests can
  join or leave. Waiting members check in during polling. A waiting lobby is
  cleaned up after its host has been inactive for 60 seconds, and stale guests
  release their seats after the same timeout.
- When all human seats are filled, `mission_board_setup` lets each human claim
  one available specialist role. After everyone has a role, it creates and
  persists one randomized opening board and card deal in the lobby. Every client
  receives that same opening state, but only its own hand; other players' cards
  are represented by hand counts. AI crew are added to the same deal.

### Current multiplayer scope

Supabase currently handles anonymous identity, lobby creation and search, crew
roles, departure/timeout cleanup, and a shared initial board setup. The game does
not yet synchronize card plays, turns, or board changes between players, and
there is no online chat. The online board is therefore a shared starting deal,
not yet a fully networked co-op match. Local solo missions with AI remain
available without Supabase.
