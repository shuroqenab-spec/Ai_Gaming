# Navigation flow

Status: UI navigation only.
Scope: how screens open, close, and which events they emit. This document does not define networking, world simulation, or NPC model calls.

Screens use the Ashlar components in `docs/ui-design-system.md`. Loading, confirmation, connection error, and disconnection are overlays. They are not extra destinations in the game build.

## Rules

- Back returns one step and keeps form text.
- Cancel on a loading overlay returns to the screen that started the task.
- A confirmation dialog is the only way to quit the application, leave a session, or discard unsaved settings.
- Escape on Gameplay opens Pause. Escape on NPC Chat closes the chat. Escape on Pause resumes. Escape on a dialog activates its cancel action.
- Settings returns to the screen that opened it: Main Menu, Lobby, or Pause.
- While Loading is visible, the screen under it ignores input.
- A connection failure stays on the form that failed. A drop during Gameplay, Pause, NPC Chat, or Game Over closes those overlays and shows Disconnected.
- Local Play has no connection path. A failed local load uses the error dialog and returns to the Main Menu.

## Screen flow

```mermaid
flowchart TD
  mainMenu["Main Menu"]
  multiplayerMenu["Multiplayer Menu"]
  hostGame["Host Game"]
  joinGame["Join Game"]
  lobby["Lobby"]
  gameplay["Gameplay"]
  pauseMenu["Pause Menu"]
  settings["Settings"]
  gameOver["Game Over"]
  npcChat["NPC Chat"]

  loading["Loading overlay"]
  confirmQuit["Confirm quit"]
  confirmLeave["Confirm leave"]
  confirmDiscard["Confirm discard settings"]
  confirmMain["Confirm return to main menu"]
  connectError["Connection error"]
  disconnected["Disconnected"]
  appExit["Application exit"]

  mainMenu -->|"Play"| loading
  mainMenu -->|"Multiplayer"| multiplayerMenu
  mainMenu -->|"Settings"| settings
  mainMenu -->|"Exit"| confirmQuit
  confirmQuit -->|"Quit"| appExit
  confirmQuit -->|"Cancel"| mainMenu

  multiplayerMenu -->|"Host"| hostGame
  multiplayerMenu -->|"Join"| joinGame
  multiplayerMenu -->|"Back"| mainMenu

  hostGame -->|"Host"| loading
  hostGame -->|"Back"| multiplayerMenu
  joinGame -->|"Join"| loading
  joinGame -->|"Back"| multiplayerMenu

  loading -->|"Host ready"| lobby
  loading -->|"Join ready"| lobby
  loading -->|"World ready"| gameplay
  loading -->|"Left lobby"| multiplayerMenu
  loading -->|"Left match"| mainMenu
  loading -->|"Cancel host"| hostGame
  loading -->|"Cancel join"| joinGame
  loading -->|"Cancel local play"| mainMenu
  loading -->|"Connect failed"| connectError

  connectError -->|"Dismiss"| hostGame
  connectError -->|"Dismiss"| joinGame

  lobby -->|"Start"| loading
  lobby -->|"Settings"| settings
  lobby -->|"Leave"| confirmLeave
  confirmLeave -->|"Leave"| loading
  confirmLeave -->|"Stay"| lobby

  gameplay -->|"Escape"| pauseMenu
  gameplay -->|"Interact with NPC"| npcChat
  gameplay -->|"Player died"| gameOver
  pauseMenu -->|"Resume"| gameplay
  pauseMenu -->|"Settings"| settings
  pauseMenu -->|"Leave session"| confirmLeave
  npcChat -->|"Close"| gameplay
  gameOver -->|"Respawn"| gameplay
  gameOver -->|"Main menu"| confirmMain
  confirmMain -->|"Leave"| loading
  confirmMain -->|"Stay"| gameOver

  settings -->|"Back, clean, from menu"| mainMenu
  settings -->|"Back, clean, from lobby"| lobby
  settings -->|"Back, clean, from pause"| pauseMenu
  settings -->|"Back, dirty"| confirmDiscard
  confirmDiscard -->|"Keep editing"| settings
  confirmDiscard -->|"Discard, opened from menu"| mainMenu
  confirmDiscard -->|"Discard, opened from lobby"| lobby
  confirmDiscard -->|"Discard, opened from pause"| pauseMenu

  gameplay -->|"Connection lost"| disconnected
  pauseMenu -->|"Connection lost"| disconnected
  npcChat -->|"Connection lost"| disconnected
  gameOver -->|"Connection lost"| disconnected
  lobby -->|"Host closed or dropped"| disconnected
  disconnected -->|"Try again"| loading
  disconnected -->|"Multiplayer menu"| multiplayerMenu
  disconnected -->|"Main menu"| mainMenu
```

## Overlay priority

When two overlays could show, the higher row wins. The lower one closes.

| Order | Overlay | Input underneath |
| --- | --- | --- |
| 1 | Confirm quit, on the Main Menu only | Main Menu is inert |
| 2 | Disconnected | Session UI closes |
| 3 | Connection error | The failed form stays mounted |
| 4 | Confirm leave, confirm discard, confirm main menu | The caller stays mounted |
| 5 | Loading | The caller stays mounted and ignores input |
| 6 | NPC Chat or Pause or Game Over | One of these three, never stacked |

## Screens

### Main Menu

| Action | Result | Event |
| --- | --- | --- |
| Play | Loading, “Loading world”, cancel returns here | `play_local_requested` |
| Multiplayer | Multiplayer Menu | `navigate_requested(multiplayer_menu)` |
| Settings | Settings, return target `main_menu` | `settings_opened(main_menu)` |
| Exit | Confirm quit | `confirm_opened(quit_application)` |

Confirm quit copy: title “Quit the game?”, body “You will leave the application.”, confirm “Quit”, cancel “Cancel”. **Quit** emits `quit_confirmed`. **Cancel** emits `confirm_cancelled` and stays here. This is the only application-exit confirmation.

### Multiplayer Menu

| Action | Result | Event |
| --- | --- | --- |
| Host | Host Game | `navigate_requested(host_game)` |
| Join | Join Game | `navigate_requested(join_game)` |
| Back | Main Menu | `navigate_requested(main_menu)` |

Escape performs Back. This screen does not open a confirmation.

### Host Game

Fields: world name, max players, port. Empty world name keeps **Host** disabled. Inline hint, no dialog.

| Action | Result | Event |
| --- | --- | --- |
| Host | Loading, “Starting host”, cancel returns here with fields kept | `host_requested(world_name, max_players, port)` |
| Back | Multiplayer Menu, fields kept for this visit | `navigate_requested(multiplayer_menu)` |

Success emits `session_ready(role=host)` and opens the Lobby. Failure opens Connection error and stays on this form after dismiss.

### Join Game

Fields: address, port, join code. Empty address keeps **Join** disabled.

| Action | Result | Event |
| --- | --- | --- |
| Join | Loading, “Connecting”, cancel returns here with fields kept | `join_requested(address, port, code)` |
| Back | Multiplayer Menu, fields kept | `navigate_requested(multiplayer_menu)` |

Success emits `session_ready(role=client)` and opens the Lobby. Failure opens Connection error.

### Lobby

The host sees **Start**. Other players see **Start** disabled. **Ready** is a toggle and does not change screens.

| Action | Result | Event |
| --- | --- | --- |
| Ready | Stays here | `ready_toggled(ready)` |
| Start | Loading, “Loading world”, cancel returns here | `match_start_requested` |
| Settings | Settings, return target `lobby` | `settings_opened(lobby)` |
| Leave | Confirm leave | `confirm_opened(leave_lobby)` |

Confirm leave copy: “Leave the lobby?”, confirm “Leave”, cancel “Stay”. **Leave** shows Loading, “Leaving”, then the Multiplayer Menu and emits `leave_session_requested`. The host leaving causes every other client to receive `connection_lost(reason=host_closed)`.

A guest who drops is removed from the list. The lobby stays open. Event in: `player_list_updated`.

### Gameplay

The HUD has no Back control.

| Action | Result | Event |
| --- | --- | --- |
| Escape | Pause Menu | `pause_opened` |
| Interact on an NPC | NPC Chat | `dialogue_opened(npc_id)` |
| Death notice | Game Over | `local_player_died(cause)` received |
| Connection lost | Disconnected | `connection_lost(reason)` received |

Local play never emits `connection_lost`.

### Pause Menu

| Action | Result | Event |
| --- | --- | --- |
| Resume, or Escape | Gameplay | `resume_requested` |
| Settings | Settings, return target `pause` | `settings_opened(pause)` |
| Leave session | Confirm leave | `confirm_opened(leave_session)` |

Confirm leave copy: “Leave this session?”, confirm “Leave”, cancel “Stay”. **Leave** shows Loading, “Leaving”, then the Main Menu. **Stay** returns to Pause. Pause does not quit the application.

### Settings

| Action | Result | Event |
| --- | --- | --- |
| Apply | Stays here, form becomes clean | `settings_apply_requested(values)` |
| Back, clean | Caller: Main Menu, Lobby, or Pause | `settings_closed` |
| Back, dirty, or Escape while dirty | Confirm discard | `confirm_opened(discard_settings)` |
| Reset tab | Confirm discard for that tab only, then stay here | `confirm_opened(reset_tab)` |

Confirm discard copy: “Discard unsaved settings?”, confirm “Discard”, cancel “Keep editing”. **Discard** emits `settings_discarded` and opens the caller. **Keep editing** emits `confirm_cancelled`.

### Game Over

| Action | Result | Event |
| --- | --- | --- |
| Respawn | Gameplay | `respawn_requested` |
| Main menu | Confirm return | `confirm_opened(return_to_menu)` |

Confirm copy: “Return to the main menu?”, confirm “Leave”, cancel “Stay”. **Leave** uses the same leaving loader as Pause, then the Main Menu. **Stay** returns to Game Over. Respawn does not open a dialog.

### NPC Chat

| Action | Result | Event |
| --- | --- | --- |
| Send | Stays here | `dialogue_submitted(text)` |
| Close, or Escape | Gameplay | `dialogue_closed` |
| Reply, typing, or reply error | Stays here | `dialogue_line_received` or `dialogue_failed` received |

A reply failure shows retry inside the chat. It does not open Connection error. Connection loss closes the chat and opens Disconnected.

## Loading

Loading is a blocking overlay with a caption, a bar, and **Cancel** when the task can be abandoned.

| Task | Caption | Cancel returns to | Success opens |
| --- | --- | --- | --- |
| Local play | Loading world | Main Menu | Gameplay |
| Host | Starting host | Host Game | Lobby |
| Join | Connecting | Join Game | Lobby |
| Match start | Loading world | Lobby | Gameplay |
| Leave session | Leaving | Hidden. Leave already confirmed | Main Menu or Multiplayer Menu |
| Try again | Connecting | Disconnected dialog | Gameplay if the session still exists, otherwise Lobby |

Events out: `loading_cancel_requested`. Events in: `loading_progress(ratio, message)`, `loading_succeeded(next)`, `loading_failed(reason)`. Cancel during Leave is absent, because leave was already confirmed.

## Connection error

Shown when host or join fails before the Lobby. The form remains underneath.

| Reason | Title | Body |
| --- | --- | --- |
| `unreachable` | Could not connect | The address did not answer. |
| `timeout` | Timed out | The host took too long to answer. |
| `full` | Server full | This lobby is not accepting players. |
| `rejected` | Join refused | The host refused this join. |
| `invalid` | Check the fields | The address or code could not be used. |

**Back** emits `connection_error_dismissed` and reveals the Host Game or Join Game form that started the attempt. There is no second confirmation.

A failed local load uses the same dialog shell with title “Could not start” and **Back** to the Main Menu. That path is a load error, not a connection error.

## Disconnection

Used after a session exists: Lobby, Gameplay, Pause, NPC Chat, or Game Over.

The overlay closes Pause, NPC Chat, and Game Over. Title: “Connection lost”. Body depends on the reason.

| Reason | Body | Primary | Secondary |
| --- | --- | --- | --- |
| `timeout` | The session stopped answering. | Try again | Multiplayer menu |
| `host_closed` | The host closed the lobby. | Multiplayer menu | Main menu |
| `kicked` | The host removed you. | Multiplayer menu | Main menu |

**Try again** emits `reconnect_requested`, shows Loading, “Connecting”, and on success emits `reconnect_succeeded` and restores Gameplay. On failure, Loading closes and this dialog stays, with the body “Still unable to reach the session.” **Multiplayer menu** emits `leave_session_requested` and opens the Multiplayer Menu. **Main menu** emits the same leave event and opens the Main Menu.

Lobby plus `host_closed` uses this dialog immediately. A single guest leaving the lobby does not.

## Event list

UI emits these. Another role fulfills them later.

| Event | When |
| --- | --- |
| `navigate_requested(screen)` | A direct screen change with no loader |
| `play_local_requested` | Play on the Main Menu |
| `host_requested(world_name, max_players, port)` | Host submitted |
| `join_requested(address, port, code)` | Join submitted |
| `ready_toggled(ready)` | Lobby ready control |
| `match_start_requested` | Host starts the match |
| `leave_session_requested` | Leave confirmed, or Disconnected leave chosen |
| `pause_opened` | Escape in Gameplay |
| `resume_requested` | Resume |
| `settings_opened(return_to)` | Settings entered |
| `settings_apply_requested(values)` | Apply |
| `settings_closed` | Clean back |
| `settings_discarded` | Discard confirmed |
| `dialogue_opened(npc_id)` | NPC interact |
| `dialogue_submitted(text)` | Send |
| `dialogue_closed` | Chat closed |
| `respawn_requested` | Respawn |
| `quit_confirmed` | Quit confirmed |
| `loading_cancel_requested` | Cancel on Loading |
| `reconnect_requested` | Try again |
| `connection_error_dismissed` | Error dialog back |
| `confirm_opened(action_id)` | Any confirmation shown |
| `confirm_cancelled` | Confirmation cancel |

UI receives these and only changes screens. It does not decide why they happened.

| Event | UI result |
| --- | --- |
| `loading_progress(ratio, message)` | Updates the loader |
| `loading_succeeded(next)` | Closes the loader and opens `next` |
| `loading_failed(reason)` | Closes the loader and opens Connection error or the local-load error |
| `session_ready(role)` | Opens the Lobby |
| `player_list_updated` | Refreshes the Lobby |
| `local_player_died(cause)` | Opens Game Over |
| `connection_lost(reason)` | Opens Disconnected |
| `reconnect_succeeded` | Closes Disconnected and returns to Gameplay |
| `dialogue_line_received` | Appends a line in NPC Chat |
| `dialogue_failed` | Shows retry inside NPC Chat |
