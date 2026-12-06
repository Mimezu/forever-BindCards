# Clean Forever skin

Theme key `clean`, label "Clean Forever". Smooth, warm, dark: the look of the
binding-panel mockups (design canvas `bc-layouts/project/Main.dc.html`, `C.dc.html`).

## Tokens (from the mockups)

| Token | Value | Use |
|---|---|---|
| window top / bottom | `#261910` → `#17100A` | window gradient |
| panel | `#1C130C` | cards, sections |
| well | `#0F0A06` → `#150E09` | insets, edit boxes (inner shadow) |
| line | `#4A3620` | 1 px inner rims |
| line strong | `#5A4326` / `#7A5C2E` | control rims, hover rims |
| outer | `#000000` | 1 px outer edge of windows |
| top light | `rgba(255,225,160,.10)` | 1 px highlight under the top edge |
| gold | `#F2CC6B` | selection, focus, primary |
| gold glow | `rgba(242,204,107,.55)`, ~14 px | selected / focused glow |
| gold fill | `#FFF1A8` → `#E09A2B` | primary buttons, gold icons |
| button | `#6B4A1C` → `#3F2A10` | raised controls |
| cap | `#F6E9C8` → `#D6BD8A`, edge `#7A5F33` | keycaps (parchment) |
| title | `#FFF3D6` | headings |
| text | `#F0E2C4` | body |
| muted | `#B8A584` | labels |
| faint | `#8F7D60` | hints, disabled |
| friendly | `#33937F` | help scope |
| hostile | `#C2414F` (ink `#FF9AA8`) | harm scope |

Corners: windows 8 px, controls 5 px, chips 11 px (pill). Shadows soft (8-14 px).

## Files

- `CleanSkin.lua`: draws the chrome per role (cover, panel, button, tab, edit,
  tile, card, close) like `LegacySkin.lua`; on only when `S.GetStyle() == "clean"`.
- `Assets\Clean\Skin\`: surface art (9-slice PNGs, glow).
- `Assets\Clean\Panel\`, `Assets\Clean\Icons\`: binding panel art and smooth icons.
- Pixel glyphs only when `S.GetRetro()` is set (Mac Mono, MS-DOS, Win 3.1).
- Art is generated with PIL by `tools\clean_art.py` (skin) and
  `tools\clean_panel_art.py` (panel, icons); rerun them to change the look.
