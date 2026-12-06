# Binding panel

One click on an ability tile (Binder or Panel mode) opens one panel: its
bindings on top, a four-cell toolbar below. An ability holds up to 8 bindings of any
kind: key (keyboard, mouse button, wheel), click-cast (mouseover on unit
frames, Friendly / Hostile / both) and gamepad chord (LT/RT + face or D-pad,
on Bar 1, 2 or 3). It replaced the Binder capture window, the Panel-mode
Ability Settings window and the right-click spell menu.

| File | Role |
| --- | --- |
| `BindPanelModel.lua` | Words: a saved binding as kind + key caps (no frames) |
| `BindPanel.lua` | Engine: shell, capture, actions, state |
| `BindPanelA.lua` | The look (a view); four were compared, A stayed |
| `Bindings.lua` | `AddTileBinding`, `ReplaceTileBinding`, `RemoveTileBinding` |
| `Assets/Clean/Panel`, `Assets/Clean/Icons` | Look A's baked art and smooth icons |
| `tools/clean_panel_art.py` | Draws that art (PIL); `--preview DIR` composites the panel |
| `tests/ForeverBindPanel.lua` | The view through every state, headless |

## A view

```lua
local _, private = ...
local BindCards = _G.BindCards or private
local UI = BindCards and BindCards.UI
if not UI or not UI.Kit or not UI.BindPanelViews then return end
local K = UI.Kit

UI.BindPanelViews.A = {
    name = "Keycap",      -- shown nowhere yet; for tests and notes
    width = 340,          -- for placing beside the tile before the first Refresh
    anchor = "free",      -- "free": movable, remembered; "tile": always beside the tile
    Build = function(view, panel, root) ... end,   -- once; make frames on root
    Refresh = function(view, state) ... return width, height end, -- often
}
```

- `Build` runs once per look. `view.panel`, `view.root`, `view.letter` are set.
  Make every frame there or lazily in pools (chips by index): `Refresh` runs on
  every change, modifier press and grid refresh, so it must never make frames
  without reuse.
- `Refresh(view, state)` updates everything from `state` and returns the
  panel's size. Hide what a state doesn't use.
- The engine owns the shell: skinned window (`K.Skin`), a close **×** at
  TOPRIGHT (-4, -4, 22 px; leave room), dragging on empty areas. The view owns everything else, the ability's icon
  and name included.

## Look A

Top to bottom: icon and name, mode tray (Key, Click-cast, Gamepad), scope or
bar pills, the well with the key caps, a chip per binding, the toolbar.

- **Faces.** Two sets of frames, each built on first use and kept: `smooth`
  (baked art, tinted from `K.C`) and `retro` (Kit buttons, pixel glyphs) while
  `UI.euiSkin.GetRetro()` returns a value. `view.face` is the one shown.
- **Toolbar** (`face.cells`): `icon`, `macro`, `rank`, `remove`, a glyph with
  one word under it: Icon (`panel:Icon()`), Macro (`panel:Macro(cell)`, spells
  and macros), Highest rank (`panel:ToggleRank()`, a toggle, spells only),
  Remove (`panel:RemoveTile()`). Shown cells share the width; all are off when
  `state.locked`. There is no Rank row.
- **Scope pills.** With a click-cast picked (`face.scopeKey`) Friendly and
  Hostile show that binding's scope and call
  `panel:ToggleBindingScope(key, which)`: it is re-saved in place and stays
  picked. While adding they call `panel:ToggleScope(which)` for the next capture.
- **Target circle** on click-cast chips and on the first cap (`chip.ring`,
  `face.well.ring`; `ring.state`): `friendly` a teal ring, `hostile` a red
  ring, `both` a teal left half and a red right half.
- **Art.** `SHAPES` in `BindPanelA.lua` and in the tool are the same table:
  one image cut in three across (caps, pills, tray; scaled to the frame's
  height) or in nine (well, lock bar) with `SetTexCoord`. Tintable art is
  white; only the parchment cap carries colour. Change the look in the tool,
  rerun it, keep both tables equal.
- **Listening.** The well's rim turns gold and its glow breathes (`OnUpdate`
  on the well, only while listening).

## State (what `Refresh` gets)

| Field | |
| --- | --- |
| `name`, `label`, `icon`, `rank` | Ability name, name with rank, icon file id, "Rank 2" or nil |
| `isSpell`, `isMacro`, `highestRank`, `manualIcon` | Flags for upkeep |
| `macroAction` | `"make"` (spell), `"edit"` (macro), nil (none) |
| `locked` | In combat: nothing can change; show it |
| `mode` | `"key"`, `"click"`, `"pad"` — the kind the next capture makes |
| `friendly`, `hostile`, `scope` | Click-cast scope for the next capture (`"HELP"`, `"HARM"`, `"ANY"`) |
| `bar` | 1-3: gamepad bar for the next capture |
| `bindings` | Every binding in saved order (the first is the tile's label) |
| `byKind` | `{ key = {...}, click = {...}, pad = {...} }`, same items |
| `count`, `max`, `canAdd` | n of 8; `canAdd` false at 8 |
| `listening` | nil, or `{ target, targetInfo, mods = {SHIFT,CTRL,ALT}, padLT, padRT }`; `target` nil = adding |
| `nativeClicks` | Click mode: clicks Blizzard Click Casting already runs ("Shift-Left click") |
| `side` | `"right"`/`"left"`: which side of the tile the panel opened on, nil if placed freely |

A binding item: `{ key, kind, caps = {"Shift","2"}, short = "S-2", mods = {SHIFT=true}, base, scope, bar, layer }`.
`caps` are key-cap words: `{"Shift","2"}`, `{"Ctrl","Middle"}` (click-cast),
`{"LT","South"}` (pad: South/East/West/North, Up/Down/Left/Right).
`scope` on click-cast, `bar` and `layer` (`base`, `lt`, `rt`, `both`) on pad.

## Panel calls (what the view's controls do)

| Call | |
| --- | --- |
| `panel:Listen(key)` | Capture the next input: `key` replaces that binding, nil adds one |
| `panel:StopListening()` | Cancel |
| `panel:SetCatcherRegion(frame)` | In `Refresh` while listening: clicks and wheel over `frame` bind (default: the whole panel) |
| `panel:SetMode("key"|"click"|"pad")` | Kind of the next capture (keeps listening) |
| `panel:ToggleScope("friendly"|"hostile")` | Scope of the next capture; never both off |
| `panel:ToggleBindingScope(key, "friendly"|"hostile")` | Re-saves that click-cast with the new scope at once |
| `panel:SetScope(friendly, hostile)` | Both on = any unit frame |
| `panel:SetBar(n)` | 1-3 |
| `panel:Remove(key)` | Remove one binding |
| `panel:ToggleRank()` | Spells: highest learned rank on/off |
| `panel:Macro(anchor)` | Make macro (spell) / edit macro |
| `panel:Icon()` | Icon ID / back to auto |
| `panel:RemoveTile()` | Asks, then removes the tile |
| `panel:Close()` | |

While listening the engine takes the keyboard (Escape cancels; Backspace or
Delete removes the binding being changed), the mouse over the catcher region
(plain right click cancels in key mode; in click mode every click binds), the
wheel, and in pad mode the gamepad (hold LT/RT, press a face or D-pad button).

## Kit (`UI.Kit`)

`C` (palette), `Skin(frame, color, border)`, `Button(parent, label, w, h, kind)`
(`kind`: nil, `"primary"`, `"danger"`), `IconButton(parent, text, size)`,
`Font(parent, size, color, flags)`, `ShortcutLabel(parent, size)`,
`Divider(parent, vertical)`, `ThemeSolid(texture, color, alpha)`,
`Color(texture, color, alpha)`, `SetButtonEnabled(button, on)`, `InCombat()`,
`EntryIcon(entry)`, `HOVER_TEXTURE` (the click-cast reticle).

Use them for surfaces, buttons and text: every skin (Legacy Blizzard art,
Retro desktops, EUI, flat) then paints the panel like the rest of BindCards.
`frame.bindCardsLegacyRole = "panel" | "button" | "tab" | "edit" | "tile"`
picks the Legacy/Retro art for a frame that isn't a plain button.

## Words

Labels name, never explain: 1-4 words ("Key", "Click-cast", "Gamepad",
"Friendly", "Hostile", "Bar 2", "Highest rank", "Icon", "Macro",
"Remove"). No helper sentences. A short line only for a limit or risk:
"Locked in combat", "8 of 8", the Click Casting clash. No "only" on a toggle.
One control per action. Icon-only buttons get a 1-2 word tooltip.
