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

-- The binder's cards, ids in the Card Stack order
function PadNav.Cards()
    local _, key, model = UI:EnsureBinderSelection()
    local ids = {}
    if not (model and model[key] and UI.FlattenCards) then return ids end
    for _, info in ipairs(UI.FlattenCards(model[key].cards, PanelMode())) do ids[#ids + 1] = CardID(info.card) end
    return ids
end

function PadNav.HasGroups(popup) return not popup and #PadNav.Cards() > 1 end

function PadNav.Groups(dir, popup)
    if popup then return false end
    local ids = PadNav.Cards()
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
    return UI.quickBind and UI.keyboardTile ~= nil or false
end

-- B in the panel: the inspector closes first (its own ×)
function PadNav.Back()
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

local function MarkTile(tile)
    if not tile then return end
    tile.padY, tile.padTip = TileMenu, TileTip
    tile.padX = PanelMode() and TileBind or nil
end

local function MarkView(view)
    if not view then return end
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
    for _, tile in ipairs(view.tiles or {}) do MarkTile(tile) end
end

-- (X follows the mode: only Panel mode has one)
function PadNav.MarkAll()
    for _, view in pairs(UI.cardViews or {}) do MarkView(view) end
end

---------------------------------------------------------------------------
-- Attach
---------------------------------------------------------------------------
local WORDS = { PAD3 = "Bind", PAD4 = "Menu", PADTRIGGERS = "Cards" }
local function Footer()
    if PanelMode() then return { UI.frame, "BOTTOMLEFT", 13, 10 } end
    -- (no status line in Binder mode: just below the window)
    return { UI.frame, "BOTTOMLEFT", 12, -22 }
end
-- (the legend sits on the status line in Panel mode)
local function OnActive(on)
    if UI.statusText then UI.statusText:SetAlpha(on and PanelMode() and 0 or 1) end
end

function PadNav.Attach()
    local Pad = _G.MimezuPad
    if not (Pad and Pad.Attach and UI.frame) or PadNav.pad then return end
    for _, f in ipairs({ UI.windowResizeGrip, UI.spellbookButton }) do f.padSkip = true end
    PadNav.pad = Pad.Attach(UI.frame, {
        tabs = PadNav.Tabs, groups = PadNav.Groups, hasGroups = PadNav.HasGroups,
        back = PadNav.Back, close = function() UI.closeButton:Click() end,
        controls = PadNav.Controls, popup = PadNav.Popup, busy = PadNav.Busy,
        footer = Footer, words = WORDS, onActive = OnActive,
    })
    if UI.modal then UI.modal.padBack = function() UI.modal.cancel:Click(); return true end end
    local manager = UI.profileManager
    if manager then
        for _, section in ipairs(manager.librarySections or {}) do
            local bar = section.listScroll and section.listScroll.ScrollBar
            if bar then bar.padSkip = true end
        end
        PadNav.managerPad = Pad.Attach(manager, {
            popup = PadNav.Popup, busy = PadNav.Busy, footer = { manager, "BOTTOMLEFT", 12, -22 },
        })
    end
    local transfer = UI.profileTransfer
    if transfer then
        PadNav.transferPad = Pad.Attach(transfer, {
            popup = PadNav.Popup, busy = PadNav.Busy, close = function() UI:CloseProfileTransfer() end,
            footer = { transfer, "BOTTOMLEFT", 12, -22 },
        })
    end
    PadNav.MarkAll()
end

if type(hooksecurefunc) == "function" then
    hooksecurefunc(UI, "Build", PadNav.Attach)
    hooksecurefunc(UI, "CreateWorkspaceCard", function(_, id) MarkView(UI.cardViews and UI.cardViews[id]) end)
    hooksecurefunc(UI, "CreateWorkspaceTile", function(_, view, index) MarkTile(view and view.tiles and view.tiles[index]) end)
    hooksecurefunc(UI, "ShowMenu", function()
        if UI.cardMenu and not rawget(UI.cardMenu, "padBack") then
            UI.cardMenu.padBack = function() return PadNav.MenuBack(UI.cardMenu) end
        end
    end)
    hooksecurefunc(UI, "ApplyWorkspaceMode", function()
        PadNav.MarkAll()
        if PadNav.pad then PadNav.pad:Refresh(); OnActive(PadNav.pad.awake) end
    end)
end
