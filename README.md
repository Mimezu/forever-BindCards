# BindCards for WoW Forever

Keybinding cards for spells, items and macros: keys that change with your build, form and rules.

## Install

Put the `BindCards` folder in `_forever_/Interface/AddOns/`.

## Use

- Open with `/bc`, the minimap icon or a window key (header menu).
- Binders: **General** (account), **Class**, and one named after your character (racials, professions).
- Drag a spell from the spellbook onto a card, click the tile, press a key.
- Primary and Secondary cards follow your two talent builds; form and stance subcards follow your form.
- Mouseover bindings: turn on **Friendly** or **Hostile** in a tile's Bind window, then press a key or click.
- Controller: pick **Bar 1-3** in the Bind window, then press a trigger combo and a button.
- Pad: D-pad, A, B, L1/R1 binders, L2/R2 cards ([docs/PAD.md](docs/PAD.md)).
- Appearance: **Menu > Display** (Blizzard Legacy, Mac Mono, MS-DOS, Win 3.1).
- Changes made in combat apply when combat ends.

| Command | Does |
| --- | --- |
| `/bc` | Open or close |
| `/bc rebind` | Refresh bindings |
| `/bc hover` | Mouseover key check |
| `/bc testframes` | Stand-in unit frames |
| `/bc gamepad off` / `on` | Native pad actions back / BindCards again |
| `/bc help` | All commands |

## Settings

Saved in `BindCardsDB` (profiles), `BindCardsDBBackup` and `BindCardsGamepadStorage` (native pad actions to restore).

## Tests

From the game folder: `lua5.1 Interface/AddOns/BindCards/tests/<Suite>.lua` (RetroSkin.lua: from this folder).

## More

- [Guide](docs/GUIDE.md): every feature in full.
- [Changelog](CHANGELOG.md), [in-game checks](PORT-VALIDATION.md), [rule ideas](CONDITION_IDEAS.md).
