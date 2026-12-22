# Ashlar UI design system

Status: approved for every game screen.
Source: Ashlar visual identity.
Scope: reusable components only. This document does not add Godot scenes.

Screens reference **token names** and the components below. A screen does not invent a new color, radius, or control height.

## Foundation

### Color tokens

| Token | Hex | Role |
| --- | --- | --- |
| `color.primary` | `#2C6B3A` | Main action fill |
| `color.primary.hover` | `#347445` | Main action hover |
| `color.primary.pressed` | `#245C32` | Main action pressed |
| `color.primary.edge` | `#6FA56A` | Top edge of the primary button |
| `color.text.onPrimary` | `#F4F7F2` | Label on green |
| `color.secondary` | `#343C38` | Stone button and solid icon button |
| `color.secondary.hover` | `#3E4843` | Stone hover |
| `color.secondary.pressed` | `#2A312D` | Stone pressed |
| `color.text.onSecondary` | `#F2F4F0` | Label on stone and primary text |
| `color.accent` | `#C4A15A` | Selection, progress, slider value |
| `color.accent.text` | `#E2D2A0` | Links, keycaps, selected labels, focus ring |
| `color.danger` | `#8E3A3A` | Destructive fill and offline status |
| `color.danger.hover` | `#9C4545` | Destructive hover |
| `color.danger.pressed` | `#762F2F` | Destructive pressed |
| `color.danger.edge` | `#C47A7A` | Top edge of the danger button |
| `color.text.onDanger` | `#F8F3F3` | Label on red |
| `color.danger.text` | `#E7B8B8` | Danger hint on a dark panel |
| `color.success` | `#6F9A62` | Success bar and online status |
| `color.info` | `#7FA8BE` | Connecting status and info icons |
| `color.bg.scrim` | `#0709089E` | 62% modal dimmer |
| `color.bg.canvas` | `#101412` | Page behind panels |
| `color.bg.panel` | `#1C2320` | Windows |
| `color.bg.raised` | `#26302B` | Ghost hover, list hover |
| `color.bg.inset` | `#141917` | Fields, tracks, empty slots |
| `color.bg.hud` | `#101412C7` | 78% HUD chip |
| `color.bg.tooltip` | `#1A211E` | Tooltips |
| `color.bg.dialogue` | `#242018` | NPC panel only |
| `color.bg.selected` | `#2A3324` | Selected slot, row, or card |
| `color.bg.disabled` | `#243028` | Disabled fills |
| `color.border` | `#3A443C` | 1px panel, field, and slot stroke |
| `color.border.strong` | `#0C100E` | 1px button outline |
| `color.border.lip` | `#0A0C0B` | Hard bottom lip |
| `color.border.light` | `#4E5A54` | Top edge and field hover |
| `color.text.secondary` | `#B7C0B8` | Subtitles and supporting copy |
| `color.text.tertiary` | `#8B978F` | Placeholders and hints |
| `color.text.disabled` | `#667068` | Disabled labels and icons |
| `color.icon` | `#E7ECE8` | Default icon |
| `color.icon.muted` | `#8B978F` | Inactive icon |

Material colors (`block.grass.top` `#5F8F46`, `block.dirt` `#8A6241`, `block.stone` `#8E908C`, `block.oak` `#B58958`, `block.log` `#6B4E32`, `block.leaves` `#3F6B40`, `block.sand` `#C2B48A`, `block.outline` `#1A1E1B`) belong to item sprites. They are never button fills.

### Space, type, and shape

The space scale is **4, 8, 12, 16, 24, 32, 40**. Interactive controls are **40px** tall on the hit axis. Radius is **0** on slots and sprites, **2px** on every other control. Depth is a 1px stroke plus a hard lip. Blurred shadows are outside the system.

| Role | Face | Size / line | Weight | Color |
| --- | --- | --- | --- | --- |
| Screen title | IBM Plex Sans | 18 / 24 | Semibold | `color.text.onSecondary` |
| Section | IBM Plex Sans | 16 / 22 | Semibold | `color.text.onSecondary` |
| Body | IBM Plex Sans | 16 / 22 | Regular | `color.text.onSecondary` |
| Control label | IBM Plex Sans | 14 / 18 | Semibold | On the control fill |
| Value | IBM Plex Sans | 14 / 18 | Medium, tabular | `color.text.onSecondary` |
| Caption | IBM Plex Sans | 13 / 18 | Regular | `color.text.secondary` |
| Hint | IBM Plex Sans | 13 / 18 | Regular | `color.text.tertiary` |

Silkscreen 28 / 32, tracking `0.04em`, is the game title on the main menu only. Component labels use IBM Plex Sans.

### Shared interaction

| Rule | Value |
| --- | --- |
| Hover | 80ms. Fill or border steps to the hover token. Buttons move up 1px. |
| Press | 40ms. Fill steps to the pressed token. Buttons move down 1px and the lip collapses to a 1px edge. |
| Focus | Keyboard focus draws a **2px `color.accent.text` ring, 2px outside** the control. Pointer hover does not remove the ring. |
| Inset focus | Fields and the dropdown use a **2px `color.accent` border** in place of the 1px stroke, with the same outer ring. |
| Disabled | Fill `color.bg.disabled`, label and icon `color.text.disabled`. Hover, press, and motion do not run. |
| Reduced motion | Color changes remain. Translate, lip collapse, and looped motion stop. |
| Contrast | Label on its fill, and body text on `color.bg.panel`, meet 4.5:1. Disabled text is exempt. |

One primary button per view. Brass means “current.” Green means “go.” Red means “destroy or leave.”

## Components

### Primary button

The single forward action: Play, Host, Apply, Respawn, Send.

**Anatomy.** Label, centered. Optional 16px leading icon in `color.text.onPrimary`, with 8px between icon and label.

**Dimensions.** Height 40. Padding 0 × 16. Gap to the next button 8. Minimum width 96. In a vertical menu stack, width is 100% of the panel content and at least 220. Radius 2. Border box includes a 1px `color.border.strong` outline, a top edge `color.primary.edge`, and a 2px bottom lip `color.border.lip`.

**Type.** 14px semibold IBM Plex Sans, `color.text.onPrimary`.

| State | Fill | Label | Edge and lip | Motion |
| --- | --- | --- | --- | --- |
| Default | `#2C6B3A` | `#F4F7F2` | Top `#6FA56A`, lip 2px `#0A0C0B` | Rest |
| Hover | `#347445` | `#F4F7F2` | Unchanged | Up 1px, 80ms |
| Pressed | `#245C32` | `#F4F7F2` | Lip collapses to 1px `#0C100E` | Down 1px, 40ms |
| Disabled | `#243028` | `#667068` | Top `#3A443C`, lip 2px stays, no motion | None |
| Focus | Unchanged fill | Unchanged | 2px ring `#E2D2A0`, 2px outside | Ring is instant |
| Selected | Unused | — | This button is an action, not a toggle | — |

### Secondary button

Every other solid action: Settings, Cancel, Back, title-screen leave.

**Anatomy and dimensions.** Same box, padding, type size, radius, and lip as the primary button. The label uses `color.text.onSecondary`. A leading icon uses `color.icon`.

| State | Fill | Label | Edge and lip | Motion |
| --- | --- | --- | --- | --- |
| Default | `#343C38` | `#F2F4F0` | Top `#4E5A54`, lip 2px `#0A0C0B` | Rest |
| Hover | `#3E4843` | `#F2F4F0` | Unchanged | Up 1px, 80ms |
| Pressed | `#2A312D` | `#F2F4F0` | Lip collapses to 1px `#0C100E` | Down 1px, 40ms |
| Disabled | `#243028` | `#667068` | Top `#3A443C` | None |
| Focus | Unchanged fill | Unchanged | 2px ring `#E2D2A0`, 2px outside | Instant |
| Selected | Unused | — | Choice selection uses the panel, row, or slot | — |

### Icon button

A 16px icon with a 40×40 hit target: close, reveal password, copy code, trash.

**Anatomy.** Centered 16px icon. Ghost is the default on panel headers. Solid is the stone treatment, used when the control sits on the world or on `color.bg.canvas`.

**Dimensions.** 40 × 40. Radius 2. Icon optical padding 12. Solid uses the secondary button border and lip. Ghost has no lip until hover.

| State | Ghost fill | Ghost icon | Solid fill | Solid icon |
| --- | --- | --- | --- | --- |
| Default | Transparent | `#8B978F` | `#343C38` | `#E7ECE8` |
| Hover | `#26302B` | `#E7ECE8` | `#3E4843` | `#E7ECE8` |
| Pressed | `#1C2320` | `#F2F4F0` | `#2A312D` | `#F2F4F0` |
| Disabled | Transparent | `#667068` | `#243028` | `#667068` |
| Focus | Unchanged | Unchanged | Unchanged | 2px ring `#E2D2A0`, 2px outside |
| Selected | `#2A3324` | `#E2D2A0` | `#2A3324` | `#E2D2A0` and 2px border `#C4A15A` |

Selected is the latched tool: a held chat toggle, an open password reveal, or a pressed-in toolbar. Hover on a selected ghost keeps the brass icon and uses fill `#26302B`. Press moves the solid button down 1px. Ghost press does not translate.

### Text input

A single-line field: world name, address, dialogue line.

**Anatomy.** Inset well, text, optional placeholder. A caption sits 4px below in 13px `color.text.tertiary`. An error caption uses `color.danger.text`.

**Dimensions.** Height 40. Padding 0 × 12. Radius 2. Width fills the parent, minimum 160. Border 1px `color.border`. Fill `color.bg.inset`.

**Type.** 16px regular, `color.text.onSecondary`. Placeholder 16px regular, `color.text.tertiary`. Caret is a 1px `#E2D2A0` bar.

| State | Fill | Border | Text |
| --- | --- | --- | --- |
| Default | `#141917` | 1px `#3A443C` | `#F2F4F0` |
| Hover | `#141917` | 1px `#4E5A54` | `#F2F4F0` |
| Pressed | `#141917` | 2px `#C4A15A` | Caret visible |
| Disabled | `#101412` | 1px `#2A312D` | `#667068` |
| Focus | `#141917` | 2px `#C4A15A` plus outer ring `#E2D2A0` | `#F2F4F0` |
| Selected | `#141917` | Focus border | Highlight `#C4A15A59` behind selected characters |

Error replaces the border with 2px `#8E3A3A` in default, hover, and focus. The outer focus ring stays `#E2D2A0` so keyboard focus remains distinct from the error color. Press and hover do not move the field.

### Password input

The text input plus a reveal control. Used for private session codes when a code must be hidden.

**Anatomy.** Same well as the text input. Padding-right is 40. The reveal control is an icon button aligned to the right edge, 40 × 40, ghost, icon “show” at rest and “hide” when revealed.

**Dimensions.** Identical to the text input. The reveal icon is 16px.

Field states match the text input, including error and text selection. The reveal control uses the icon-button ghost states. Its selected state is the revealed password: icon `#E2D2A0`. Disabled locks the reveal control and shows the masked value. The mask character is a 6px square `#B7C0B8`, gap 4, vertically centered.

### Toggle switch

An on/off setting: mute, vsync, reduced motion, ready.

**Anatomy.** A 40 × 40 hit box. Inside it, a 36 × 20 track, radius 2, and a 14 × 14 thumb, radius 0. The label sits 8px to the right of the hit box, 16px regular `color.text.onSecondary`.

**Dimensions.** Track inset is centered in the hit box. Thumb margin inside the track is 3px. Travel is 16px.

| State | Track | Thumb | Label |
| --- | --- | --- | --- |
| Default off | `#141917`, 1px `#3A443C` | `#B7C0B8` at the left | `#F2F4F0` |
| Hover off | Border `#4E5A54` | `#E7ECE8` | `#F2F4F0` |
| Pressed off | `#101412` | `#F2F4F0`, down 1px | `#F2F4F0` |
| Selected (on) | `#2C6B3A`, 1px `#0C100E` | `#F4F7F2` at the right | `#F2F4F0` |
| Hover on | `#347445` | `#F4F7F2` | `#F2F4F0` |
| Pressed on | `#245C32` | Down 1px | `#F2F4F0` |
| Disabled | `#243028`, 1px `#2A312D` | `#667068` | `#667068` |
| Focus | Unchanged | Unchanged | 2px ring `#E2D2A0` around the 40 × 40 hit box |

The thumb moves in 80ms. Reduced motion snaps the thumb. The label is part of the hit target.

### Slider

A numeric setting: volume, UI scale, render distance.

**Anatomy.** Optional caption 13px `color.text.secondary`, 4px above the track. Track and thumb. Value 14px tabular `color.text.onSecondary`, 8px right of the track.

**Dimensions.** Hit height 40. Track 8px tall, radius 0, vertically centered, minimum length 160, otherwise fluid. Thumb 16 × 16, radius 0, centered on the value. Border on the track is 1px `color.border`.

| State | Track | Filled portion | Thumb |
| --- | --- | --- | --- |
| Default | `#141917` | `#2C6B3A` | `#F2F4F0`, 1px `#0C100E` |
| Hover | `#141917` | `#347445` | `#E2D2A0` |
| Pressed | `#141917` | `#245C32` | `#C4A15A`, down 1px |
| Disabled | `#243028` | `#3A443C` | `#667068` |
| Focus | Unchanged | Unchanged | 2px ring `#E2D2A0` around the thumb |
| Selected | Unused | The fill length is the value | — |

Keyboard left and right step by one unit. Home and end jump to the ends. The value text updates during the drag.

### Dropdown

A single choice: window mode, difficulty, block category.

**Anatomy.** Closed control matches the text input. A 16px chevron in `color.icon.muted` sits 12px from the right. The open list is a panel, 4px below the field, width equal to the field, radius 2, padding 4, max height 240, then scroll.

**Row.** Height 40. Padding 0 × 12. Label 16px regular.

| State | Closed control | List row |
| --- | --- | --- |
| Default | Fill `#141917`, 1px `#3A443C`, value `#F2F4F0`, placeholder `#8B978F` | Fill transparent, text `#F2F4F0` |
| Hover | Border `#4E5A54` | Fill `#26302B` |
| Pressed | 2px border `#C4A15A` | Fill `#1C2320` |
| Disabled | Fill `#101412`, text `#667068`, chevron `#667068` | Row omitted |
| Focus | 2px border `#C4A15A` plus outer ring `#E2D2A0` | Focused row keeps the ring inside the list |
| Selected | Value shown in `#F2F4F0` | Fill `#2A3324`, text `#E2D2A0`, 2px left bar `#C4A15A` |

Opening and closing fade the list in 80ms. Reduced motion shows it immediately. Escape closes and returns focus to the field. A selected row stays marked while the pointer hovers a different row.

### Panel

The stone surface behind a group of controls, a world card, or a player row.

**Anatomy.** Fill, 1px stroke, 4px bottom lip, optional title and subtitle. Content padding 16. Internal stacks use 8px. Title-to-content gap is 16.

**Dimensions.** Radius 2. Width is the parent’s content width. Menu panels max at 420. Clickable cards hug their content and keep a minimum height of 64.

| State | Fill | Stroke | Lip | Title |
| --- | --- | --- | --- | --- |
| Default | `#1C2320` | 1px `#3A443C` | 4px `#0A0C0B` | `#F2F4F0` |
| Hover | `#26302B` | 1px `#4E5A54` | 4px | `#F2F4F0` |
| Pressed | `#141917` | 1px `#0C100E` | Collapsed to 1px | `#F2F4F0` |
| Disabled | `#141917` | 1px `#2A312D` | 4px | `#667068` |
| Focus | Unchanged | Unchanged | Unchanged | 2px ring `#E2D2A0` when the panel is a control |
| Selected | `#2A3324` | 2px `#C4A15A` | 4px | `#E2D2A0` |

Hover, press, focus, and selected apply only when the panel is clickable, such as a world card. A static window panel stays in the default row. Subtitle remains 13px `color.text.secondary` in every active state and `#667068` when disabled.

### Popup window

A modal layer over a scrim: settings is not a popup; a short task, the lobby code, or an error is.

**Anatomy.** Scrim `color.bg.scrim` over the full viewport. Window is a panel, padding 16, max width 480, centered. Header row: title 18px semibold, and a ghost icon button for close. An 8px gap, then a 1px `#3A443C` rule, then 16px, then the body. Body copy is 16px `color.text.secondary`. The footer is a right-aligned row of buttons, gap 8, margin-top 24.

**Dimensions.** Minimum width 320. Margin from the viewport edge 16. Radius 2. Lip 4px.

| State | Window | Scrim | Close button |
| --- | --- | --- | --- |
| Default | Panel default | `#070908` at 62% | Icon button ghost, default |
| Hover | Children take hover | Unchanged | Icon button hover |
| Pressed | Children take press | Unchanged | Icon button pressed |
| Disabled | Unused on the shell | — | Close follows icon-button disabled only while a task blocks dismissal |
| Focus | Focus is trapped inside | Unchanged | The ring appears on the focused child |
| Selected | Unused | — | — |

Enter from scale 0.98 and opacity 0 to rest, 120ms. Leave reverses in 80ms. Reduced motion uses a 80ms opacity change only. Escape runs the close button. The first focus stop is the close button, unless the popup is a confirmation dialog.

### Confirmation dialog

A popup that asks for a yes or no: quit, delete world, disconnect, discard settings.

**Anatomy.** Popup window at width 400. Title 18px semibold `color.text.onSecondary`. One sentence of body, 16px `color.text.secondary`. Footer: secondary button, then the confirm button.

**Dimensions.** Same shell as the popup. Button row height 40. Gap 8.

| State | Confirm button | Cancel button | Opening focus |
| --- | --- | --- | --- |
| Default | Primary, or danger when the action destroys or leaves | Secondary | Cancel when confirm is danger. Confirm when it is primary |
| Hover | That button’s hover | That button’s hover | Unchanged |
| Pressed | That button’s pressed | That button’s pressed | Unchanged |
| Disabled | Both disabled while the action is in flight | Both disabled | Focus stays on the control that was activated |
| Focus | Button focus ring | Button focus ring | Ring visible immediately |
| Selected | Unused | Unused | — |

Enter activates the focused button. Escape activates Cancel. The title names the object (“Delete Oak House?”). The confirm label is a verb (“Delete”). Danger confirm uses the danger button colors from the foundation table: rest `#8E3A3A`, hover `#9C4545`, pressed `#762F2F`, label `#F8F3F3`, top edge `#C47A7A`.

### Loading indicator

Progress for world load, join, and save.

**Anatomy.** A caption 13px `color.text.secondary`, 8px below a horizontal bar. Determinate mode fills the bar from the left. Indeterminate mode steps a 16px square along the track in 25% jumps.

**Dimensions.** Track height 8, radius 0, 1px `color.border`, fill of the empty track `#141917`. The moving square is 16 × 16, `#C4A15A`, 1px `#0C100E`. The row’s hit height is 40 when a Cancel button sits beside it. The bar itself is display-only. Minimum track length 160. Width otherwise fills the popup.

| State | Track | Indicator | Caption |
| --- | --- | --- | --- |
| Default | Hidden | Hidden | Hidden |
| Hover | Unchanged | Unchanged | Unchanged |
| Pressed | Unchanged | Unchanged | Unchanged |
| Disabled | `#243028` | `#667068` square, motion stopped | `#667068` |
| Focus | Unused on the bar | The paired Cancel button carries focus | — |
| Running | `#141917` | Indeterminate square, 150ms per step | `#B7C0B8` |
| Progress | `#141917` | Left fill `#C4A15A`, width equals the ratio | `#B7C0B8` plus percent in tabular figures |
| Complete | `#141917` | Full fill `#6F9A62` for 200ms | `#F2F4F0` |
| Failed | `#141917` | Full fill `#8E3A3A` | `#E7B8B8` |

Reduced motion replaces the stepping square with a static `#C4A15A` block at the left of the track. Complete and failed are the outcome states. They replace “selected.”

### Player profile card

One person in the lobby or the pause session line.

**Anatomy.** A clickable panel when the local player can select it. Padding 12. A 40 × 40 avatar well, fill `#141917`, 1px `#3A443C`, radius 0. Then 8px. Name 16px semibold. Under it, 4px, a status indicator and a 13px caption. Optional trailing value: ping in 14px tabular, or a ready mark.

**Dimensions.** Minimum width 240. Height hugs content with a minimum of 64. Radius 2. In a list, cards stack with a 8px gap.

| State | Card | Name | Avatar well | Ready mark |
| --- | --- | --- | --- | --- |
| Default | Panel default | `#F2F4F0` | `#141917` | Hidden until ready |
| Hover | `#26302B`, border `#4E5A54` | `#F2F4F0` | `#141917` | `#6F9A62` when ready |
| Pressed | `#141917`, lip collapsed | `#F2F4F0` | `#101412` | Unchanged |
| Disabled | `#141917`, border `#2A312D` | `#667068` | `#101412` | Hidden. Caption reads “Offline” |
| Focus | Outer ring `#E2D2A0` | Unchanged | Unchanged | Unchanged |
| Selected | `#2A3324`, 2px `#C4A15A` | `#E2D2A0` | `#141917` | `#E2D2A0` if ready |

The host adds a 12px brass square (`#C4A15A`) at the top-right of the avatar. The caption always includes the status word from the status indicator, so color is never the only signal. A disconnected card uses the disabled row until the player entry is removed.

### Block inventory slot

A hotbar cell or a storage cell.

**Anatomy.** A 40 × 40 well, radius 0. A 32px nearest-neighbor sprite centered, with the sprite’s own 1px `#1A1E1B` outline. Count is 12px medium tabular `#F2F4F0`, inset 3px from the right and 1px from the bottom. An empty slot has no count.

**Dimensions.** 40 × 40 hit target. Gap between slots 4. The hotbar and the storage grid use the same cell. A picked-up stack follows the pointer as a 32px sprite with no well.

| State | Fill | Border | Sprite | Count |
| --- | --- | --- | --- | --- |
| Default | `#141917` | 1px `#3A443C` | Full color | `#F2F4F0` |
| Hover | `#1C2320` | 1px `#4E5A54` | Full color | `#F2F4F0` |
| Pressed | `#101412` | 1px `#0C100E` | Full color, down 1px | `#F2F4F0` |
| Disabled | `#101412` | 1px `#2A312D` | Recolored toward `#667068` | `#667068` |
| Focus | Unchanged | Unchanged | Unchanged | 2px ring `#E2D2A0`, 2px outside |
| Selected | `#2A3324` | 2px `#C4A15A` | Full color | `#F2F4F0` |

The cell does not scale. Selection is the active hotbar index or the keyboard cursor in the storage grid. Hover and selected can be true together: the brass border wins, and the fill stays `#2A3324`. After 400ms of hover, the tooltip appears. A slot that is the origin of a held stack shows the remaining count and keeps its border.

### Tooltip

The name of a block, a keybind, or a truncated player name.

**Anatomy.** A single line, or a title plus one caption. Fill `color.bg.tooltip`. 1px `color.border`. 2px lip `color.border.lip`. Radius 2. Padding 8 × 10.

**Dimensions.** Max width 240. Offset 8px from the anchor, preferring above the control. The tooltip flips below when 8px of room is missing. Type is 13px regular `#F2F4F0`. A second line is 13px `#B7C0B8` with a 4px gap.

| State | Surface | Text | Timing |
| --- | --- | --- | --- |
| Default | Hidden | — | — |
| Hover | Shown after the pointer rests 400ms | `#F2F4F0` | Fade 80ms |
| Pressed | Hides on press | — | 40ms |
| Disabled | Hidden, including on a disabled control | — | — |
| Focus | Shown when the control has keyboard focus | `#F2F4F0` | Instant |
| Selected | Unused | The tooltip does not show selection | — |

Tooltips do not receive the pointer and do not contain buttons. Reduced motion shows the tooltip with no fade. Touch and controller open it from focus, not from a timer.

### Status indicator

A square status mark plus a word: online, ready, connecting, offline.

**Anatomy.** An 8 × 8 square, radius 0, then 8px, then a 13px label. On the player profile card the square is 10 × 10. The label is always visible.

**Dimensions.** The pair is at least 40px tall when it is the only control in a row. Inline in a card, it sits in the caption line and the card supplies the hit target.

| State | Square | Label | Meaning |
| --- | --- | --- | --- |
| Default | Uses the status color below | `#B7C0B8` | Rest |
| Hover | Unchanged | `#F2F4F0` | Only when the parent card hovers |
| Pressed | Unchanged | `#F2F4F0` | Parent press |
| Disabled | `#667068` | `#667068` | Status unknown |
| Focus | Unchanged | Unchanged | Parent carries the focus ring |
| Online | `#6F9A62` | “Online” | Connected |
| Ready | `#C4A15A` | “Ready” | Lobby ready |
| Connecting | `#7FA8BE` | “Connecting” | Join in progress. The square steps opacity 40% to 100% over 600ms |
| Offline | `#8E3A3A` | “Offline” | Left or failed |

Ready, connecting, and offline are the indicator’s own states. They replace a generic selected state. Connecting stops stepping under reduced motion and stays at full `#7FA8BE`. The word and the square always match.

## Consistency checklist

Use this before adding a screen:

- The control height on the hit axis is 40, or the control is display-only inside a 40px row.
- Radius is 0 or 2.
- Colors are tokens from this document.
- Focus is the brass ring, or the 2px brass field border plus that ring.
- Disabled uses `#243028` and `#667068`.
- Selected uses `#2A3324` and `#C4A15A`.
- One primary button is visible in the view.
- Motion is 80ms for hover and 40ms for press, and reduced motion removes translation.
