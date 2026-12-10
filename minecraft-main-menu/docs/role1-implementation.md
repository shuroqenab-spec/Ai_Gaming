# Role 1 implementation and integration

The standalone project turns the approved Ashlar design system and navigation flow into Godot UI. All user-facing screens are `Control` nodes under `scenes/main.tscn`; `scripts/ui_app.gd` creates them with responsive anchors and containers. The UI consumes game events and emits requests; it does not create world rules or perform network calls.

## Preview and integration modes

`ui_demo_mode` on the `AshlarUI` root defaults to `true`. It animates a short loading state and sends the UI to the next screen so the menus can be reviewed independently. This is a screen-flow preview only.

Set `ui_demo_mode` to `false` when other roles integrate their systems. The UI then waits on callbacks while exposing these signals:

| Signal | Payload / purpose |
| --- | --- |
| `play_local_requested` | Player selected Solo Play |
| `host_requested(settings)` | World name, player limit, and port |
| `join_requested(settings)` | Address, port, and optional code |
| `match_start_requested` | Lobby host requested the world load |
| `ready_toggled(is_ready)` | Local lobby readiness changed |
| `leave_session_requested` | User confirmed a session exit |
| `retry_connection_requested` | User asked the network layer to reconnect |
| `respawn_requested` | User selected Respawn on Game Over |
| `dialogue_opened(npc_id)` | User opened an NPC conversation |
| `npc_message_requested(npc_id, message)` | User sent a chat line to the NPC layer |
| `settings_apply_requested(values)` | User applied their settings |
| `ui_event(event_name, payload)` | General navigation and cancel events |

The game roles return results by calling `report_host_ready`, `report_join_ready`, `report_world_ready`, `report_connection_failed`, `report_connection_lost`, `report_player_died`, or `report_npc_response` on `AshlarUI`. These entry points keep UI state separate from multiplayer and world logic.

## Theme, typography, and asset replacement

`assets/theme/ashlar_theme.tres` contains the named primary, secondary, danger, and ghost button styles, shared panel and field treatments, slider colors, and keyboard focus state. The current Theme uses Godot's bundled fallback font so the project runs without external dependencies. The design system selects IBM Plex Sans for interface text and Silkscreen for the title; put licensed font files in `assets/fonts/` and assign them in `tools/generate_ui_resources.gd` to replace the fallback.

`assets/icons/ashlar_icons.svg` and `assets/tiles/ashlar_blocks.svg` are editable vector placeholders at a 16px grid. Swap artwork in the existing cells to preserve atlas coordinates. Run `tools/generate_ui_resources.gd` from Godot to rebuild the Theme and TileSet after changing the atlas. The TileSet's `block_id`, `biome`, and `is_solid` custom layers provide metadata for the lobby map and inventory presentation.

## Audio and motion direction

The selected audio profile is a soft, non-licensed synthesizer bed with a restrained 680Hz UI tick. Both are generated from PCM in GDScript, so no copyrighted Minecraft sounds or music are bundled. The master-volume and mute controls affect runtime playback. Reduced Motion keeps state-color feedback and stops button tint tweens.

Buttons use an 80ms tween on hover, theme focus rings, and pressed-state materials. The loading bar animates over the demo transition interval. Screen layout recomputes between the menu, lobby, and settings breakpoints when the viewport changes size.
