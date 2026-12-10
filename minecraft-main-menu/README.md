# Ashlar — Minecraft-style UI project

Standalone Godot 4 project for Role 1 of the Group 10 Minecraft-style voxel game. It implements the UI and the integration events described in `docs/navigation-flow.md`; it does not contain a voxel simulator, multiplayer transport, or NPC model.

## Run

1. Open this folder in Godot 4.7 or newer.
2. Import the project if the Project Manager asks.
3. Run `scenes/main.tscn` (F6) or press **Run Project**.

The project opens on the Ashlar main menu. **Play Solo** opens the gameplay HUD preview. **Multiplayer** contains host/join forms; in the standalone preview those flow into a sample lobby. Toggle `ui_demo_mode` off on the `AshlarUI` root to let the other game roles drive the completion/error events themselves.

## Role 1 implementation

- Screen flow: main menu, multiplayer menu, host/join, lobby, gameplay HUD, pause, settings, game over, NPC chat, loading, confirmations, connection error, and disconnected states.
- Art direction: Ashlar token palette, block-landscape backdrop, pixel block atlas, 16px SVG interface icons, and the approved font replacement pipeline.
- Godot UI: responsive `Control` scenes assembled with anchors, `CenterContainer`, `PanelContainer`, `VBoxContainer`, and `HBoxContainer`; `assets/theme/ashlar_theme.tres` is the shared Theme resource.
- Motion and audio: 80ms hover/focus feedback, animated loading progress, a generated soft UI click, and a looped low forest-synth ambience. Reduced Motion and sound controls are in Settings.
- Tile art: `assets/tiles/ashlar_blocks.svg` is the 16×16 block atlas. `assets/tiles/ashlar_world_tileset.tres` defines eight terrains and the `block_id`, `biome`, and `is_solid` custom data layers. The lobby's top-down world overview uses this TileSet; the actual 3D world belongs to the world-building role.

See `docs/role1-implementation.md` for screen events and the backend integration surface.
