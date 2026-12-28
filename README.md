# Blockforge Online (Group 10) - 2D Minecraft-style multiplayer game in Godot 4

Mine, craft, build and survive in a procedurally generated 2D world with friends, and ask **Golem**,
an LLM-powered guide, for help. Everything (tiles, UI, sound, music) is generated in code, so there are no
external assets to download.

## Quick start
1. Install **Godot 4.4+ (standard build, not .NET)**. Open this folder as a project (Compatibility renderer is preconfigured).
2. Press **F5**. Choose *New World (Singleplayer)*.
3. **Multiplayer test on one PC:** `Debug > Customize Run Instances... > Enable Multiple Instances (2)`, press F5.
   Instance 1: *Host Multiplayer Game*. Instance 2: *Join Game* with `127.0.0.1`. Host presses *Start Game*.
   Over LAN: share the IP shown in the lobby (UDP port 24565, allow it in the firewall).

## Controls
| Action | Key |
|---|---|
| Move / jump / swim | A D / Space (W) |
| Mine / place | Hold Left Click / Right Click |
| Hotbar | 1-9 or mouse wheel (Ctrl+wheel = zoom) |
| Inventory + crafting / close | E / Esc |
| Team chat / Ask AI Golem | Enter / T |
| Voice to Golem (bonus) | hold V |
| Players list / Pause / Debug | Tab / Esc / F3 |

### Inventory, crafting and items (Minecraft-style)
* **36-slot inventory** (9-slot hotbar + 27 backpack), **stack limit 64**, tools don't stack and have **durability** (wood 60, stone 132, iron 251, diamond 1562).
* **Cursor model like Minecraft:** left click picks up / places / swaps / merges, right click takes half or places one, shift+click quick-moves, trash slot deletes. All clicks are validated by the host.
* **Tools:** pickaxe, axe, shovel, sword in wood / stone / iron / diamond. The held tool decides what you can mine (ore tiers need a matching pickaxe), how fast (axe for wood, shovel for dirt/sand), and sword damage vs zombies.
* **Crafting:** hand recipes (planks, sticks, crafting table, torches) in the inventory; ~30 more at a **Crafting Table** (needs one within 5 blocks): tools, furnace, chest, ladders, stone bricks, storage blocks.
* **Furnace** (right click): smelts iron/gold ore, sand -> glass, cobblestone -> stone, wood -> charcoal using fuel (coal, charcoal, wood, planks, sticks). **Chest** (right click): 27 shared slots, synced between all players.
* **Torches** really light up caves and the night; **ladders** can be climbed with W/S.
* Right click a crafting table / chest / furnace to use it; items are picked up automatically and the game refuses actions when your inventory is full.

Progression: wood -> planks -> sticks -> crafting table -> wooden pickaxe -> stone -> furnace -> iron -> iron tools -> gold & diamond.
Dangers: lava deep underground, fall damage, and **zombies at night** (they spawn near players, hop over obstacles, swim, and burn in daylight). Hold left click on a zombie to fight it - better pickaxes hit harder. Death shows the Game Over screen with Respawn.

## How each role's requirements are covered
**Role 1 - UI/UX** (`scripts/ui/`, `scripts/world/TileFactory.gd`)
Screen flow: main menu -> lobby -> HUD -> pause -> game over -> settings (`Main.gd` state machine with fade transitions).
Art direction: palette in `Constants.gd`, `Theme` resource built in `UITheme.gd`, anchors/containers for any window size
(`canvas_items` stretch, `expand` aspect). Tile art: procedural pixel-art atlas + **TileSet** with tile size 16 and
**custom data layers** (`name`, `hardness`, `solid`, `min_tier`). Feedback: Tween pops/fades/toasts, break particles,
screen shake, hurt flash, day/night sky. Sound + music are synthesized in `Sfx.gd`.

**Role 2 - GDScript** (`scripts/autoload/`, `scripts/world/`)
Core verb = mine/place blocks. `Grid.gd` is the **data grid source of truth** (the `TileMapLayer` is only a view);
deterministic seeded terrain (caves, ores, lakes, lava, trees). Autoloads: `Constants`, `Save`, `Sfx`, `Grid`, `Net`, `AIService`.
Input map actions use the `p1_` prefix (registered in `Constants.gd`). Save/load with `FileAccess` (world) and `ConfigFile`
(settings). Game-over/restart loop, pickaxe tiers, crafting, inventory. `Main.gd` integrates everything.

**Role 3 - Multiplayer** (`Net.gd`, `Player.gd`, `Game.gd`)
Real-time, **server-authoritative** over `ENetMultiplayerPeer`. Host/join/lobby, player ids, disconnect handling (peer leave,
host loss -> back to menu), late joining. Clients only *request* (`req_break`, `req_place`, `req_craft`); the host validates reach,
tool tier, inventory and overlap, then broadcasts `apply_block`. Players use `MultiplayerSpawner` + `MultiplayerSynchronizer`
(visibility is gated until each peer has loaded). World = **shared random seed** + replicated edit log (no full-map transfer).
Singleplayer runs through the same code via `OfflineMultiplayerPeer`.

**Role 4 - AI** (`AIService.gd`, `backend/proxy.py`, `ChatPanel.gd`)
In-game text chatbot (T) with persona prompt + **structured JSON output** (`{"say","select"}` - Golem can auto-select a block in your
hotbar) and live game context (depth, time, inventory, tool, health). Three backends with automatic fallback:
local **NobodyWho** GGUF model -> HTTP proxy (`HTTPRequest`, 15 s timeout) -> offline rule-based persona.
**No API keys in the client**: they live only in the proxy's environment. Cost control: response cache, 160 token cap (proxy clamps to 200),
6-message history, min interval, 15 requests/minute cap, 30 s back-off when the proxy is down.
Bonus voice: text-to-speech via `DisplayServer.tts_speak` (Settings) and push-to-talk speech-to-text (V -> proxy `/stt`).

## Role 1 "Ashlar" UI art (merged from `minecraft-main-menu`)
Parts of the teammate's Ashlar project are used here (everything has a fallback, so the game still runs without them):
* `scripts/ui/PixelBackdrop.gd` - Ashlar pixel-art sky/mountains/ground, now the background of the main menu and lobby.
* `assets/theme/ashlar_theme.tres` - Ashlar Theme layered over the Blockforge theme (`UITheme.make_ashlar()`); menu buttons use
  `AshlarPrimary/Secondary/Danger/GhostButton`.
* `assets/sounds/` - Ashlar mine/place/jump/land/footstep sounds, loaded by `Sfx.gd` over the synthesized ones.
* `assets/icons`, `assets/tiles` (SVG atlases + world TileSet) and `docs/ashlar/` (design system, navigation flow, networking notes) are kept for reference / future UI work.
Not merged on purpose: Ashlar's `ui_app.gd` screen flow, `MultiplayerManager.gd` and demo world, because Blockforge already has its own `Main.gd`, `Net.gd` and `Game.gd`.

## Free local AI and voice (Windows x64)

The local setup uses Qwen through llama.cpp for chat, Vosk for English speech recognition, and the Windows system voice for spoken replies. No API key or paid service is needed. The models run on the CPU. Initial downloads are about 1.2 GB.

From the project folder, run the following once if the models are not already installed.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\backend\setup_local.ps1
```

Install Python 3 with the `python` command available before running setup. Once setup finishes, open the project in Godot and press F5. With Backend set to Auto or HTTP proxy and Proxy URL set to `http://127.0.0.1:8787`, the game starts the local services automatically and stops the processes it started when it exits. The first response can take time while the model loads.

For manual operation, start the services in a terminal instead.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\backend\start_local.ps1
```

In Godot, open Settings and enable spoken replies and hold-V voice input. Press T to type, or hold V while speaking English and release it to send. Windows microphone access for desktop apps must be enabled. Restart Godot after changing project audio settings.

The manual launcher starts a local model server and the Python proxy. Close it with Ctrl+C to stop both. If port 8787 is already in use, stop the older proxy first. Alternatively use `-ProxyPort 8788` and set the same port in Godot. Models and the Python environment are excluded from Git. For Windows exports, place the external `backend` folder beside the game executable and run setup there on the target machine. Python virtual environments are machine-specific.

## Tests
```bash
godot --headless --path . res://tests/suite.tscn                # 50+ checks: inventory logic, crafting, tools, furnace, chests, saving, combat
# real rendering + REAL mouse/keyboard events (needs a display, e.g. xvfb-run); saves screenshots
xvfb-run -a godot --path . --rendering-driver opengl3 res://tests/shots.tscn -- /tmp/shots
godot --headless --path . -s res://tests/swim.gd                 # leave a lake over a bank
GODOT=/path/to/godot tests/run_net_test.sh                      # host + client processes over real ENet
```

## Export
Project > Export > add Windows Desktop (or Linux/macOS), export once early. Note: ENet multiplayer needs a desktop export
(Web builds cannot use ENet; they would need `WebSocketMultiplayerPeer`).

## Git workflow (suggested)
Protected `main`, one branch per role (`ui`, `gameplay`, `network`, `ai`), pull requests, no models in Git.

### NobodyWho local text chat

Install Git LFS before cloning. Run `git lfs pull` in the repository to retrieve the NobodyWho native libraries. Open the root project.godot with Godot 4.7.x (standard). Put the Qwen GGUF at backend/models/qwen2.5-1.5b-instruct-q4_k_m.gguf, or select another compatible GGUF in Settings > GGUF path. The model is intentionally excluded from Git. Select NobodyWho (local GGUF) or Auto for text chat. Voice recognition still requires the separate Vosk/local proxy setup described above. Native macOS libraries are included; macOS runtime testing is still needed.
