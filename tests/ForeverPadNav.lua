-- PadNav.lua: the pad's wiring (tabs, cards, controls, busy, hooks) on stub frames.
local root = ... or 'Interface/AddOns/BindCards'

local hooks = {}
hooksecurefunc = function(t, name, fn)
    local old = t[name]
    t[name] = function(...) local a, b = old(...); fn(...); return a, b end
    hooks[name] = true
end
local hidden = 0
GameTooltip = { IsOwned = function(_, f) return f.tipped end, Hide = function() hidden = hidden + 1 end }

local function frame(parent, shown)
    local f = { parent = parent, shown = shown ~= false, children = {}, clicks = {} }
    if parent then parent.children[#parent.children + 1] = f end
    function f:GetParent() return self.parent end
    function f:IsShown() return self.shown end
    function f:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
    function f:IsEnabled() return true end
    function f:Click(button) self.clicks[#self.clicks + 1] = button or "LeftButton" end
    function f:SetAlpha(a) self.alpha = a end
    function f:GetChildren() return unpack(self.children) end
    return f
end

-- (the library's scan: every shown descendant)
local attached = {}
MimezuPad = {
    Collect = function(r, out)
        for _, c in ipairs(r.children) do
            if c.shown then out[#out + 1] = c; MimezuPad.Collect(c, out) end
        end
        return out
    end,
    Attach = function(window, opts)
        local h = { window = window, opts = opts, refreshed = 0 }
        function h:Refresh() self.refreshed = self.refreshed + 1 end
        attached[#attached + 1] = h
        return h
    end,
}

BindCardsDB = { settings = { workspaceMode = "binder" } }
local UIParent = frame(nil)
local UI = {}
BindCards = { UI = UI }
local window = frame(UIParent, false)
local selected, binder = "c1", "general"
UI.FlattenCards = function(cards) local out = {}; for _, c in ipairs(cards) do out[#out + 1] = { card = c } end; return out end
UI.EnsureBinderSelection = function()
    return nil, binder, { general = { cards = { { id = "c1" }, { id = "c2" }, { id = "c3" } } }, class = { cards = { { id = "k1" } } } }
end
UI.GetSelectedCard = function() return { id = selected } end
UI.SelectCard = function(_, id) selected = id end
UI.SelectBinder = function(_, key) binder = key end
UI.ShowCardMenu = function(_, owner, card) UI.menuFor = { owner, card } end
UI.BeginBindCapture = function(_, card, entry) UI.bound = { card, entry } end
UI.TooltipEntry = function(owner) owner.tipped = true end
UI.Build = function(self)
    self.frame = window
    local bar = frame(window)
    self.generalBinder, self.classBinder, self.characterBinder = frame(bar), frame(bar), frame(bar, false)
    self.windowResizeGrip, self.spellbookButton = frame(window), frame(window)
    self.closeButton = frame(window)
    self.statusText = frame(window)
    self.entryPanel = frame(UIParent, false)
    self.entryInspectorClose = frame(self.entryPanel)
    self.modal = frame(UIParent, false); self.modal.cancel = frame(self.modal)
    self.capture = frame(UIParent, false)
    self.cardViews = {}
end
UI.CreateWorkspaceCard = function(self, id)
    local view = frame(window)
    view.card = { id = id }
    view.tab, view.enable, view.actions, view.columns = frame(view), frame(view), frame(view, false), frame(view)
    view.grid = frame(view)
    view.resizeGrip = frame(view)
    view.tiles = {}
    self.cardViews[id] = view
    return view
end
UI.CreateWorkspaceTile = function(_, view, index)
    local tile = frame(view.grid)
    tile.card, tile.entry = view.card, { kind = "spell" }
    view.tiles[index] = tile
    return tile
end
UI.ShowMenu = function(self)
    self.cardMenu = self.cardMenu or frame(UIParent)
end
UI.ApplyWorkspaceMode = function(_, mode) BindCardsDB.settings.workspaceMode = mode end

assert(loadfile(root .. '/PadNav.lua'))('BindCards', BindCards)
local P = BindCards.PadNav
assert(hooks.Build and hooks.CreateWorkspaceCard and hooks.CreateWorkspaceTile and hooks.ShowMenu and hooks.ApplyWorkspaceMode)

-- Step: wraps both ways; a current not in the list starts at that end
assert(P.Step({ 1, 2, 3 }, 3, 1) == 1 and P.Step({ 1, 2, 3 }, 1, -1) == 3 and P.Step({ 1, 2, 3 }, 2, 1) == 3)
assert(P.Step({ 1, 2 }, 9, 1) == 1 and P.Step({ 1, 2 }, 9, -1) == 2 and P.Step({}, 1, 1) == nil)

UI:Build()
local h = attached[1]
assert(h and h.window == window, 'binder window attached')
assert(attached[2] == nil, 'no manager or transfer here: none attached')
assert(UI.windowResizeGrip.padSkip and UI.spellbookButton.padSkip)
assert(UI.modal.padBack() == true and UI.modal.cancel.clicks[1] == "LeftButton", 'B on the modal: its Cancel')
window.shown = true

-- L1 / R1: only the binder tabs on screen (Character hidden here)
assert(table.concat(P.Binders(), ",") == "general,class")
P.Tabs(1); assert(binder == "class")
P.Tabs(1); assert(binder == "general", 'wraps past the hidden tab')

-- L2 / R2: the binder's cards in order; none with a popup or a single card
assert(P.HasGroups(nil) and not P.HasGroups({}))
assert(P.Groups(1) == true and selected == "c2")
P.Groups(-1); P.Groups(-1); assert(selected == "c3")
assert(P.Groups(1, {}) == false and selected == "c3")
binder = "class"; assert(P.Groups(1) == false and not P.HasGroups()); binder = "general"

-- Cards and tiles get their hooks; X only in Panel mode
local view = UI:CreateWorkspaceCard("c1")
local tile = UI:CreateWorkspaceTile(view, 1)
assert(view.resizeGrip.padSkip and type(view.padSwitch) == "function" and type(view.tab.padY) == "function")
assert(tile.padY and tile.padTip and tile.padX == nil)
tile.padY(tile); assert(tile.clicks[1] == "RightButton", 'Y: the right click')
tile.padTip(tile, true); assert(tile.tipped)
tile.padTip(tile, false); assert(hidden == 1)
view.padSwitch(); assert(view.enable.clicks[1] == "LeftButton", 'R3: the card on/off')
view.padY(); assert(UI.menuFor[1] == view.tab and UI.menuFor[2] == view.card, 'Y: the card menu')
view.columns.padY(); assert(view.columns.clicks[1] == "RightButton")
UI:ApplyWorkspaceMode("panel")
assert(tile.padX and h.refreshed == 1 and UI.statusText.alpha == 1)
tile.padX(tile); assert(UI.bound[1] == view.card and UI.bound[2] == tile.entry)
UI:ApplyWorkspaceMode("binder"); assert(tile.padX == nil)

-- Controls: the window's, never a whole card; a stack on UIParent and the inspector too
local floating = UI:CreateWorkspaceCard("c9")
floating.parent = UIParent
local ear = frame(UIParent); view.tab = ear
UI.floatingSheets = { c9 = { frame(UIParent), frame(UIParent, false) } }
local list = P.Controls()
local has = {}
for _, c in ipairs(list) do assert(not has[c], 'no doubles'); has[c] = true end
assert(not has[view] and not has[floating], 'never a whole card')
assert(has[tile] and has[floating.enable] and has[ear] and has[UI.floatingSheets.c9[1]] and not has[UI.floatingSheets.c9[2]])
assert(not has[UI.entryInspectorClose])
UI.entryPanel.shown = true
assert(#P.Controls() == #list + 1)

-- Back: the inspector first, then nothing (the window closes)
assert(P.Back() == true and UI.entryInspectorClose.clicks[1])
UI.entryPanel.shown = false
assert(P.Back() == false)

-- Popup: the modal first
assert(P.Popup() == nil)
UI:ShowMenu(); assert(P.Popup() == UI.cardMenu)
UI.modal.shown = true; assert(P.Popup() == UI.modal); UI.modal.shown = false

-- The card menu's B: its "< Back" row, else the menu closes
local menu = UI.cardMenu
menu.rows = { frame(menu) }
menu.rows[1].label = { GetText = function() return "< Back" end }
assert(menu.padBack() == true and menu.rows[1].clicks[1])
menu.rows[1].label = { GetText = function() return "Rename" end }
assert(menu.padBack() == false)

-- Busy: the bind capture, the window key, Quick Bind's tile under the mouse
assert(not P.Busy())
UI.capture.shown = true; assert(P.Busy()); UI.capture.shown = false
BindCardsWindowKeyCapture = frame(UIParent); assert(P.Busy()); BindCardsWindowKeyCapture = nil
UI.quickBind = true; assert(not P.Busy()); UI.keyboardTile = tile; assert(P.Busy())

print('PASS: pad tabs, cards, controls, back, popups, busy and row hooks')
