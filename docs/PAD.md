# BindCards on the pad

Contract: `WowHelper\work\pad-nav\PAD-NAV.md`, library `MimezuPad.lua` (v2). The wiring is all in `PadNav.lua`: post-hooks on UI's methods add fields to our own frames. Unlisted buttons follow the contract (D-pad moves, A picks, sticks / Start never taken).

## Windows

**Binder window** (`BindCardsFrame`), **Panel mode only**. Binder mode is click-through and stays open beside the spellbook, so there, and whenever the spellbook is shown, the pad is the game's: `pad:Leave()` (no ring, no legend) and `busy` (every press passes on, popups included). A still jumps and the spellbook keeps its own pad navigation. Switching to Panel mode or closing the spellbook gives the window the pad back. Its `controls()` adds the stacks, ears and sheets moved to UIParent and, in Panel mode, the ability inspector. The cards themselves (whole-card buttons) are left out; their tabs, buttons and tiles are in.
- L1 / R1: the binder tabs on screen, General / Class / Character (`SelectBinder`).
- L2 / R2 ("Cards"): the binder's cards in Card Stack order (`SelectCard`, wrapping). None with a popup open or with one card.
- The focus starts (`first`) on the selected card's first tile, else on the current binder tab.
- A on a tile: its left click (the inspector). On an empty cell: New macro.
- X ("Bind"): Set binding on the tile.
- Y ("Menu"): on a spell or macro tile, its right click (spell menu, macro editor); other tiles have no Y. Anywhere else on a card: the card menu. On the columns chip: one row less.
- R3 anywhere on a card: that card's on/off (`view.enable`, when shown).
- B: the popup, else the inspector (its ×), else the window (the header ×).
- Out of the ring (`padSkip`): Spells (an action button), the window and card resize grips.
- Legend: on the status line (the line fades while the pad is in use).

**Popups** (`popup()`, top first): the modal (prompts, confirms, macro editor), the card / rule / condition menu, the spell menu, the header menu, the Display popover.
- B on the modal: Cancel (the focus returns to the opener). B on a card-menu sub-list: its `< Back` row (`padBack`). B on any other popup: it closes.

**Captures**: `busy` is true while the bind capture or the window-key capture is shown, and in Quick Bind while a tile under the mouse takes keys. Every press passes on. The capture records chords exactly as before.

**Binding sets** (`BindCardsProfileManager`): its own attach. No tabs, no groups. A on a section header: fold it; on a row: load that set. The lists' scroll bars are out of the ring (the focus scrolls them). Legend at the bottom left, inside; the status line fades while the pad is in use.

**Export / Import** (`BindCardsProfileTransfer`): its own attach (the manager hides while it is open). A: Select all / Import. B: Close (back to the manager). Legend at the bottom left, inside.

**Not attached:** the test unit frames (secure unit buttons, a mouse tool) and the Settings > AddOns page (Blizzard's).

## Safety
- No `OnEnter` from the pad. A tile's OnEnter switches keyboard capture on (the 0.4.45 lesson). `padTip` shows the tile's tooltip itself (`TooltipEntry`).
- No frame made mouse-enabled. In Binder mode the window and the workspace stay click-through.
- UI.lua's capture, Quick Bind, hover binding and keyboard guard are unchanged. UI.lua only exports `FlattenCards` and `TooltipEntry`.

## Differences from the contract (unchanged; for the user)
- The bind capture takes every pad press as a binding: plain A / B are valid chords (BASE layer). So the pad can't cancel or close it. Esc or the mouse does.
- Spells can't be focused (it is an action button).
- Quick Bind stays mouse-hover only. The pad can't Quick Bind.
- Binder mode has no pad navigation (the game keeps the pad); use Panel mode.
- A card-menu sub-list two levels deep has no `< Back` row (an existing quirk). There, B closes the menu.
- Y is a menu here, not Default (BindCards has no defaults), so its word is "Menu".
