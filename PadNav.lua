-- The pad in BindCards' windows: MimezuPad (one feel in every Mimezu addon,
-- docs/PAD.md). Navigation only. The bind capture, Quick Bind and hover
-- binding keep their own key handling: while one listens, every press passes.
--
-- Hooks are added to our own frames after UI.lua builds them (post-hooks on
-- UI's methods); no frame is made mouse-enabled, and no OnEnter is ever run
-- from here (a tile's OnEnter turns its keyboard capture on).
local BindCards = _G.BindCards
if not BindCards then return end
local UI = BindCards.UI
local PadNav = {}
BindCards.PadNav = PadNav

local function CardID(card) return card and (card.id or card.cardID or card.uid) end
local function Shown(f) return f and f:IsShown() and true or false end
local function Visible(f) return f and f:IsVisible() and true or false end
local function Within(f, root)
    while f do
        if f == root then return true end
        f = f.GetParent and f:GetParent() or nil
    end
    return false
end
local function PanelMode()
    return BindCardsDB and BindCardsDB.settings and BindCardsDB.settings.workspaceMode == "panel" or false
end

-- The next one in a ring (wrapping); current not in it: the first that way
function PadNav.Step(list, current, dir)
    local n = #list
    if n == 0 then return nil end
    for i, v in ipairs(list) do
        if v == current then return list[(i - 1 + dir) % n + 1] end
    end
    return dir < 0 and list[n] or list[1]
end

---------------------------------------------------------------------------
-- L1 / R1: the binder tabs; L2 / R2: the binder's cards
---------------------------------------------------------------------------
local BINDERS = { "general", "class", "character" }
-- The binder tabs on screen, in order
function PadNav.Binders()
    local buttons = { general = UI.generalBinder, class = UI.classBinder, character = UI.characterBinder }
    local keys = {}
    for _, key in ipairs(BINDERS) do
        if Visible(buttons[key]) then keys[#keys + 1] = key end
    end
    return keys
end

function PadNav.Tabs(dir)
    local _, current = UI:EnsureBinderSelection()
    local key = PadNav.Step(PadNav.Binders(), current, dir)
    if key and key ~= current then UI:SelectBinder(key) end
end

-- The binder shown now, read only (no selection repaired on a read path)
function PadNav.BinderKey()
    local settings = BindCardsDB and BindCardsDB.settings or {}
    return UI.selectedBinderKey or settings.selectedBinderKey or "general"
end

-- The binder's cards, ids in the Card Stack order (key, model: read only)
function PadNav.Cards(key, model)
    local ids = {}
    if not (model and model[key] and UI.FlattenCards) then return ids end
    for _, info in ipairs(UI.FlattenCards(model[key].cards, PanelMode())) do ids[#ids + 1] = CardID(info.card) end
    return ids
end

function PadNav.HasGroups(popup)
    return not popup and #PadNav.Cards(PadNav.BinderKey(), UI:GetBinderModel()) > 1
end

function PadNav.Groups(dir, popup)
    if popup then return false end
    local _, key, model = UI:EnsureBinderSelection()
    local ids = PadNav.Cards(key, model)
    if #ids < 2 then return false end
    local id = PadNav.Step(ids, CardID(UI:GetSelectedCard()), dir)
    if id then UI:SelectCard(id) end
    return true
end

---------------------------------------------------------------------------
-- What the pad reaches: the window, plus the stacks, ears and sheets moved to
-- UIParent, plus the ability inspector (Panel mode). Not the cards themselves
-- (whole-card buttons): their tabs, buttons and tiles.
---------------------------------------------------------------------------
function PadNav.Controls()
    local Pad, window = _G.MimezuPad, UI.frame
    local out = Pad.Collect(window, {})
    local function Outside(f) return Visible(f) and not Within(f, window) end
    for _, view in pairs(UI.cardViews or {}) do
        if Outside(view) then Pad.Collect(view, out) end
        local tab = view.tab
        if tab and Outside(tab) and not Within(tab, view) then
            out[#out + 1] = tab
            Pad.Collect(tab, out)
        end
    end
    for _, sheets in pairs(UI.floatingSheets or {}) do
        for _, sheet in ipairs(sheets) do
            if Outside(sheet) then out[#out + 1] = sheet end
        end
    end
    if Visible(UI.entryPanel) then Pad.Collect(UI.entryPanel, out) end
    if Visible(UI.bindPanelFrame) then Pad.Collect(UI.bindPanelFrame, out) end
    local views, seen, list = {}, {}, {}
    for _, view in pairs(UI.cardViews or {}) do views[view] = true end
    for _, c in ipairs(out) do
        if not views[c] and not seen[c] then seen[c] = true; list[#list + 1] = c end
    end
    return list
end

-- The top popup: the modal, else a menu, else the Display popover
function PadNav.Popup()
    for _, p in ipairs({ UI.modal, UI.cardMenu, UI.spellMenu, UI.headerMenu, UI.displayPopover }) do
        if Shown(p) then return p end
    end
    return nil
end

-- A key being listened for: the bind capture, the window key, or Quick Bind's
-- tile under the mouse
function PadNav.Busy()
    if Shown(UI.capture) or Shown(_G.BindCardsWindowKeyCapture) then return true end
    if UI.BindPanel and UI.BindPanel:IsListening() then return true end
    return UI.quickBind and UI.keyboardTile ~= nil or false
end

-- B in the panel: the inspector closes first (its own ×)
function PadNav.Back()
    if Visible(UI.bindPanelFrame) then UI:CloseBindPanel(); return true end
    if Visible(UI.entryPanel) and UI.entryInspectorClose then UI.entryInspectorClose:Click(); return true end
    return false
end

-- B on the card menu's sub-list: its "< Back" row
function PadNav.MenuBack(menu)
    local row = menu and menu.rows and menu.rows[1]
    if Shown(row) and row.label and row.label:GetText() == "< Back" then row:Click(); return true end
    return false
end

---------------------------------------------------------------------------
-- Rows: X / Y / R3 and the tooltip, on our own frames
---------------------------------------------------------------------------
local function IsSpell(entry) return entry.kind == "spell" or entry.type == "spell" end
local function IsMacro(entry) return entry.kind == "macro" or entry.type == "macro" end

-- X (Panel mode, where A opens the inspector): Set binding
local function TileBind(tile)
    if tile.card and tile.entry then UI:BeginBindCapture(tile.card, tile.entry) end
end
-- Y: the tile's right click (spell menu, macro editor)
local function TileMenu(tile)
    if tile.entry and (IsSpell(tile.entry) or IsMacro(tile.entry)) then tile:Click("RightButton") end
end
local function TileTip(tile, shown)
    if shown and tile.entry and UI.TooltipEntry then UI.TooltipEntry(tile, tile.entry)
    elseif GameTooltip and GameTooltip:IsOwned(tile) then GameTooltip:Hide() end
end

-- (Y only on a spell or macro tile, where the right click has a menu; the
-- tiles are reused, so this follows each refresh)
local function MarkTile(tile)
    if not tile then return end
    local entry = tile.entry
    tile.padTip = TileTip
    tile.padY = entry and (IsSpell(entry) or IsMacro(entry)) and TileMenu or nil
    tile.padX = PanelMode() and TileBind or nil
end

local function MarkView(view)
    if not view then return end
    if not rawget(view, "padSwitch") then
        local function Menu() UI:ShowCardMenu(Shown(view.actions) and view.actions or view.tab, view.card) end
        view.padY = Menu
        if view.tab then view.tab.padY = Menu end
        view.padSwitch = function()
            local b = view.enable
            if Shown(b) and b:IsEnabled() then b:Click() end
        end
        if view.columns then view.columns.padY = function() view.columns:Click("RightButton") end end
        for _, grip in ipairs({ view.resizeGrip, view.paperResizeGrip }) do
            if grip then grip.padSkip = true end
        end
    end
    for _, tile in ipairs(view.tiles or {}) do MarkTile(tile) end
end

-- (X follows the mode: only Panel mode has one; Y follows the tile's entry)
function PadNav.MarkAll()
    for _, view in pairs(UI.cardViews or {}) do MarkView(view) end
end

-- Where the focus starts: the selected card's first tile, else the binder tab
function PadNav.First()
    local view = UI.cardViews and UI.cardViews[UI.selectedCardID]
    local tile = view and view.tiles and view.tiles[1]
    if tile and Visible(tile) then return tile end
    local tabs = { general = UI.generalBinder, class = UI.classBinder, character = UI.characterBinder }
    return tabs[PadNav.BinderKey()]
end

---------------------------------------------------------------------------
-- The game's pad: Binder mode is click-through and stays open beside the
-- spellbook, so there (and while the spellbook is shown) every press is the
-- game's (A jumps, the spellbook's own pad navigation). Panel mode only.
---------------------------------------------------------------------------
local SPELLBOOKS = { "PlayerSpellsFrame", "SpellBookFrame" }
local function SpellbookShown()
    for _, name in ipairs(SPELLBOOKS) do
        if Shown(_G[name]) then return true end
    end
    return false
end
function PadNav.GameHasPad() return not PanelMode() or SpellbookShown() end

-- (only on a change: another panel showing never moves the focus)
function PadNav.Sync()
    local pad = PadNav.pad
    if not (pad and Shown(UI.frame)) then return end
    local game = PadNav.GameHasPad()
    if game and PadNav.handedBack ~= true then pad:Leave(); PadNav.handedBack = true
    elseif not game and PadNav.handedBack == true then pad:Enter(nil); PadNav.handedBack = false end
end

-- (the spellbook's own show and hide, once it exists: never a field written on it)
local watched = {}
local function WatchSpellbook(panel)
    if watched[panel] then return end
    for _, name in ipairs(SPELLBOOKS) do
        if _G[name] == panel then
            watched[panel] = true
            panel:HookScript("OnShow", PadNav.Sync)
            panel:HookScript("OnHide", PadNav.Sync)
        end
    end
end

---------------------------------------------------------------------------
-- Attach
---------------------------------------------------------------------------
local WORDS = { PAD3 = "Bind", PAD4 = "Menu", PADTRIGGERS = "Cards" }
-- (Panel mode only: on the status line, which fades while the pad is in use)
local function Footer()
    if PanelMode() then return { UI.frame, "BOTTOMLEFT", 13, 10 } end
    return nil
end
local function Fade(text, on)
    if text then text:SetAlpha(on and 0 or 1) end
end
local function OnActive(on) Fade(UI.statusText, on and PanelMode()) end

function PadNav.Attach()
    local Pad = _G.MimezuPad
    if not (Pad and Pad.Attach and UI.frame) or PadNav.pad then return end
    for _, f in ipairs({ UI.windowResizeGrip, UI.spellbookButton }) do f.padSkip = true end
    PadNav.pad = Pad.Attach(UI.frame, {
        tabs = PadNav.Tabs, groups = PadNav.Groups, hasGroups = PadNav.HasGroups,
        back = PadNav.Back, close = function() UI.closeButton:Click() end, first = PadNav.First,
        controls = PadNav.Controls, popup = PadNav.Popup,
        busy = function() return PadNav.GameHasPad() or PadNav.Busy() end,
        footer = Footer, words = WORDS, onActive = OnActive,
    })
    -- (after the library's own OnShow: Binder mode hands the page back at once)
    UI.frame:HookScript("OnShow", PadNav.Sync)
    -- (closing the window ends the library's Leave too)
    UI.frame:HookScript("OnHide", function() PadNav.handedBack = nil end)
    -- (Cancel, then the popup's close returns the focus to the opener)
    if UI.modal then UI.modal.padBack = function() UI.modal.cancel:Click(); return false end end
    local manager = UI.profileManager
    if manager then
        for _, section in ipairs(manager.librarySections or {}) do
            local bar = section.listScroll and section.listScroll.ScrollBar
            if bar then bar.padSkip = true end
        end
        PadNav.managerPad = Pad.Attach(manager, {
            popup = PadNav.Popup, busy = PadNav.Busy, footer = { manager, "BOTTOMLEFT", 16, 8 },
            onActive = function(on) Fade(manager.status, on) end,
        })
    end
    local transfer = UI.profileTransfer
    if transfer then
        PadNav.transferPad = Pad.Attach(transfer, {
            popup = PadNav.Popup, busy = PadNav.Busy, close = function() UI:CloseProfileTransfer() end,
            footer = { transfer, "BOTTOMLEFT", 24, 22 },
        })
    end
    PadNav.MarkAll()
end

if type(hooksecurefunc) == "function" then
    hooksecurefunc(UI, "Build", PadNav.Attach)
    hooksecurefunc(UI, "CreateWorkspaceCard", function(_, id) MarkView(UI.cardViews and UI.cardViews[id]) end)
    hooksecurefunc(UI, "CreateWorkspaceTile", function(_, view, index) MarkTile(view and view.tiles and view.tiles[index]) end)
    hooksecurefunc(UI, "RefreshWorkspace", PadNav.MarkAll)
    hooksecurefunc(UI, "ShowMenu", function()
        if UI.cardMenu and not rawget(UI.cardMenu, "padBack") then
            UI.cardMenu.padBack = function() return PadNav.MenuBack(UI.cardMenu) end
        end
    end)
    hooksecurefunc(UI, "ApplyWorkspaceMode", function()
        PadNav.MarkAll()
        if PadNav.pad then PadNav.Sync(); PadNav.pad:Refresh(); OnActive(PadNav.pad.awake) end
    end)
    if _G.ShowUIPanel then
        hooksecurefunc("ShowUIPanel", function(panel)
            if panel then WatchSpellbook(panel); PadNav.Sync() end
        end)
    end
end
