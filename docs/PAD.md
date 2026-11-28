# BindCards on the pad (plan, 0.4.50)

Contract: `WowHelper\work\pad-nav\PAD-NAV.md`. Unlisted buttons follow it as written (D-pad moves, A picks, sticks / Start never taken).

## Windows

**Binder window** (`BindCardsFrame`, both Binder and Panel modes). One attach. The controls come from a provider: the window, the peeled sheets on UIParent and, in Panel mode, the ability inspector.
- L1 / R1: binder tabs General / Class / Character (`SelectBinder`).
- L2 / R2: the binder's cards in stack order (`SelectCard`, wrapping). Panel mode uses the same order as the Card Stack list.
- A on a tile: its left click (Binder: Set binding; Panel: inspector). A on an empty cell: New macro.
- X on a tile: its inspector (`ShowEntryActions`). Only in Panel mode, where A does something else.
- Y on a tile: its right click (spell menu or macro editor). Y on a card tab or header: the card menu (`•••`). Y on the columns chip: one row less.
- R3 anywhere on a card: that card's on/off (`view.enable`; skipped on fixed cards).
- Value rows (`padNudge`, left / right): the card's columns chip, the rail's Scale and Icons.
- B: the open popup, else the inspector, else the window.
- Out of the ring (`padSkip`): Spells (an action button, so the library skips it anyway), resize grips, the `−` fold, the `::` handle.
- Legend: on the status line in Panel mode; just below the window in Binder mode (no status line there).

**Popups** (`popup()` returns the top one shown): the header menu, the card / rule / condition menu (`BindCardsCardMenu`), the spell menu, the Display popover, and the modal (prompts, confirms, macro editor). D-pad and A move and pick inside them.
- B in the card menu on a sub-list: its `< Back` row (needs hook 1). B anywhere else: closes the popup (the modal through its Cancel).
- Display popover: the theme buttons are a grid; Scale and Icons are value rows.

**Bind capture** (`BindCardsBindingCapture`) and the **window-key capture** (Menu row, `BindCardsWindowKeyCapture`): `busy` is true while either is shown. The library passes every press on. The capture records the chord exactly as today, `OnGamePadButtonDown` and the Bar 1-3 test included. Quick Bind with a key-enabled tile under the mouse: busy too (that tile's `OnKeyDown` may get PAD keys).

**Binding sets** (`BindCardsProfileManager`): its own attach. No tabs. L2 / R2: the next binder section (sets focus and opens it). A on a row: load that set. Export / Import open the transfer dialog: a popup with A = Select all / Import and B = Close (back to the manager).

**Not attached:** test unit frames (secure unit buttons, a mouse tool) and the Settings > AddOns page (Blizzard's own panel).

## Safety
- No `OnEnter` from the pad. A tile's OnEnter switches keyboard capture on (the 0.4.45 lesson). `onFocus` shows the tooltip itself (`TooltipEntry`) and hides it on the next move. The library must never call `EnableMouse` or `SetMouseClickEnabled` on our frames. In Binder mode the window and the workspace stay click-through.
- No change to UI.lua's capture, Quick Bind, hover binding or the `GuardKeyboardFocus` ticker. `ForeverGamepadPages.lua` and `ForeverHoverBindings.lua` still pass unchanged.

## Library needs
1. A per-popup back: `rawget(popup, "padBack")` called before hiding. True means the press was handled.
2. `footer` as a function too, so the anchor can follow the Binder / Panel mode.
3. Confirm that the library never fires OnEnter / OnLeave or tooltips on focus, and that `controls()` may return frames outside the window (UIParent sheets, the inspector).

## Differences from the contract (unchanged; for the user)
- The bind capture takes every pad press as a binding: plain A / B are valid chords (BASE layer). So the pad can't cancel or close it. Esc or the mouse does.
- Spells can't be focused (it is an action button).
- Quick Bind stays mouse-hover only. The pad can't Quick Bind.
- A card-menu sub-list two levels deep has no `< Back` row (an existing quirk).
