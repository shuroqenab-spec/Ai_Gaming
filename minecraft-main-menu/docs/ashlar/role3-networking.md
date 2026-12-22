# Role 3: Multiplayer and backend

## Chosen mode

Ashlar uses real-time, cooperative 2D multiplayer over Godot's ENet transport. One player hosts and owns the authoritative game state. Other players connect directly to the host. This is a LAN/direct-IP model; it does not depend on a matchmaking service or external backend.

The host creates the server on UDP port 27015 by default. The Host form lets the host choose another UDP port and a player limit from 2 to 16. The Join form accepts an address and port. On one computer, use `127.0.0.1` as the joining address. For internet play, the host must allow/forward the selected UDP port; there is no relay or account service.

## Architecture

- `scripts/MultiplayerManager.gd` is an autoload session coordinator. It owns the ENet peer, session lifecycle, player IDs, lobby names/readiness, host seed, retries, and disconnect/error events.
- The world adds a `MultiplayerSpawner` for remote players. The scene's original Player node represents peer 1; spawned peers use stable `Player_<peer_id>` node names.
- Every player gets a `MultiplayerSynchronizer` at runtime. The host is the authority for position, velocity, animation, and health.
- Remote clients send movement input to the host. The host validates the sender ID and simulates movement; clients display the replicated result.
- Mining and placement requests go to the host. It validates the sender, range, block type, support, player overlap, and shared inventory before applying and broadcasting changes.
- When a peer joins, the host sends a serialized block list, shared inventory, and world seed. Later block/inventory updates are reliable RPCs. The host sends a shared seed for consistent procedural generation when that is added by the world role.
- ENet peer-connected/disconnected, failed connection, and host-loss events update the lobby, remove remote players, or show the UI's connection error/disconnected screens.
- The lobby uses real peer IDs, names, player limits, and ready states. No fake lobby rows are used.

## Local two-instance check

1. Open `minecraft-main-menu/project.godot` in Godot 4.7 or newer and run it.
2. In the first instance, choose **Multiplayer → Host a World**, keep port `27015`, then host.
3. Run a second copy of the same project. Choose **Multiplayer → Join a World**, enter `127.0.0.1` and `27015`, then join.
4. Confirm both lobby screens show the two connected peers. Mark both players ready, then start from the host.
5. In gameplay, focus each instance in turn and move with A/D (or the configured movement keys). Both windows should show the replicated players. Mine or place a block in one instance and confirm it changes in the other.
6. Close the guest window and confirm the host lobby removes that peer. Closing the host should show the guest's disconnected screen.

For a repeatable headless check, open two terminals in the project and run the Godot console executable with:

`--headless --path "." --script res://tools/network_smoke_runner.gd -- host`

in the first terminal, then replace `host` with `client` in the second. The client joins loopback, waits for the host to start the world, sends movement input, requests a nearby block mine, and exits with `CLIENT_TEST_PASS` only when replicated movement and the block delta arrive. The host runner exits after 12 seconds. The script is a local smoke check; it is not a CI test suite.

The checked-in Windows executable is an exported snapshot. Run the Godot project to use the updated scripts.

## Limits and integration notes

This implementation selects ENet real-time play, so the asynchronous leaderboard/ghost API option is out of scope. The host rejects new joins after gameplay starts. It is a cooperative prototype, not a cheat-resistant public server: movement is host simulated, block actions are host validated, but there is no encryption, account system, anti-cheat, reconnect token, or NAT traversal. The optional join-code field is not yet enforced. Internet play requires network setup on the host.

The base terrain is currently authored in the project, so the transmitted seed is session metadata ready for the terrain-generation role. The actual lobby/world content remains the existing 2D game and is not converted to 3D in this networking change.

