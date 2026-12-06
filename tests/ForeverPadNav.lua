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
    function f:HookScript(event, fn) self[event] = fn end
    function f:Show() self.shown = true; if self.OnShow then self.OnShow(self) end end
    function f:Hide() self.shown = false; if self.OnHide then self.OnHide(self) end end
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
        local h = { window = window, opts = opts, refreshed = 0, leaves = 0, enters = 0 }
        function h:Refresh() self.refreshed = self.refreshed + 1 end
        function h:Leave() self.leaves = self.leaves + 1 end
        function h:Enter(region) assert(region == nil); self.enters = self.enters + 1 end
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
local ensured = 0
local MODEL = { general = { cards = { { id = "c1" }, { id = "c2" }, { id = "c3" } } }, class = { cards = { { id = "k1" } } } }
UI.GetBinderModel = function() return MODEL end
UI.EnsureBinderSelection = function() ensured = ensured + 1; UI.selectedBinderKey = binder; return nil, binder, MODEL end
UI.GetSelectedCard = function() return { id = selected } end
UI.SelectCard = function(_, id) selected = id end
UI.SelectBinder = function(_, key) binder = key end
UI.ShowCardMenu = function(_, owner, card) UI.menuFor = { owner, card } end
UI.OpenBindPanel = function(_, card, entry) UI.bound = { card, entry } end
UI.CloseBindPanel = function() UI.bindPanelFrame.shown = false; UI.panelClosed = true end
UI.BindPanel = { IsListening = function(self) return self.listening end, Listen = function(self, key) self.listening, self.target = true, key end }
UI.TooltipEntry = function(owner) owner.tipped = true end
UI.Build = function(self)
    self.frame = window
    local bar = frame(window)
    self.generalBinder, self.classBinder, self.characterBinder = frame(bar), frame(bar), frame(bar, false)
    self.windowResizeGrip, self.spellbookButton = frame(window), frame(window)
    self.closeButton = frame(window)
    self.statusText = frame(window)
    self.bindPanelFrame = frame(UIParent, false)
    self.bindPanelClose = frame(self.bindPanelFrame)
    self.modal = frame(UIParent, false); self.modal.cancel = frame(self.modal)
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
UI.RefreshWorkspace = function() end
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
assert(UI.modal.padBack() == false and UI.modal.cancel.clicks[1] == "LeftButton", 'B on the modal: Cancel, then the opener')
assert(h.opts.footer() == nil, 'Binder mode: no legend')

-- Binder mode is the game's: handed back on show, every press passes
assert(h.opts.busy() == true)
window:Show(); assert(h.leaves == 1)
UI:ApplyWorkspaceMode("binder"); assert(h.leaves == 1 and h.enters == 0, 'only on a change')
UI:ApplyWorkspaceMode("panel"); assert(h.enters == 1 and not h.opts.busy())
assert(h.opts.footer()[1] == window)
PlayerSpellsFrame = frame(UIParent)
assert(h.opts.busy() == true, 'the spellbook shown: the game has the pad')
P.Sync(); assert(h.leaves == 2)
PlayerSpellsFrame.shown = false; P.Sync(); assert(h.enters == 2)
window:Hide(); window:Show(); assert(h.leaves == 2 and h.enters == 2, 'Panel mode on show: nothing to hand back')
UI:ApplyWorkspaceMode("binder"); assert(h.leaves == 3)
window:Hide(); window.shown = true

-- L1 / R1: only the binder tabs on screen (Character hidden here)
assert(table.concat(P.Binders(), ",") == "general,class")
P.Tabs(1); assert(binder == "class")
P.Tabs(1); assert(binder == "general", 'wraps past the hidden tab')

-- L2 / R2: the binder's cards in order; none with a popup or a single card
UI.selectedBinderKey = nil
assert(P.HasGroups(nil) and not P.HasGroups({}) and ensured == 2, 'HasGroups reads only')
assert(P.Groups(1) == true and selected == "c2")
P.Groups(-1); P.Groups(-1); assert(selected == "c3")
assert(P.Groups(1, {}) == false and selected == "c3")
binder = "class"; assert(P.Groups(1) == false and not P.HasGroups()); binder = "general"; UI.selectedBinderKey = "general"

-- Cards and tiles get their hooks; X on any ability tile opens the panel listening
local view = UI:CreateWorkspaceCard("c1")
local tile = UI:CreateWorkspaceTile(view, 1)
local item = UI:CreateWorkspaceTile(view, 2); item.entry = { kind = "item" }
UI:RefreshWorkspace()
assert(item.padY == nil and item.padTip and item.padX, 'X on every ability tile, no Y')
UI.selectedCardID = "c1"
assert(h.opts.first() == tile, 'first: the selected card first tile')
tile.shown = false; assert(h.opts.first() == UI.generalBinder, 'else the binder tab'); tile.shown = true
assert(view.resizeGrip.padSkip and type(view.padSwitch) == "function" and type(view.tab.padY) == "function")
assert(tile.padY == nil and tile.padTip and tile.padX)
tile.padTip(tile, true); assert(tile.tipped)
tile.padTip(tile, false); assert(hidden == 1)
view.padSwitch(); assert(view.enable.clicks[1] == "LeftButton", 'R3: the card on/off')
view.padY(); assert(UI.menuFor[1] == view.tab and UI.menuFor[2] == view.card, 'Y: the card menu')
view.columns.padY(); assert(view.columns.clicks[1] == "RightButton")
UI:ApplyWorkspaceMode("panel")
local r = h.refreshed
UI:ApplyWorkspaceMode("panel"); assert(tile.padX and h.refreshed == r + 1 and UI.statusText.alpha == 1)
tile.padX(tile); assert(UI.bound[1] == view.card and UI.bound[2] == tile.entry and UI.BindPanel.listening and UI.BindPanel.target == nil,
    'X: the panel, listening for a new binding')
UI.BindPanel.listening = false
UI:ApplyWorkspaceMode("binder"); assert(tile.padX, 'X in Binder mode too')

-- Controls: the window's, never a whole card; a stack on UIParent and the binding panel too
local floating = UI:CreateWorkspaceCard("c9")
floating.parent = UIParent
local ear = frame(UIParent); view.tab = ear
UI.floatingSheets = { c9 = { frame(UIParent), frame(UIParent, false) } }
local list = P.Controls()
local has = {}
for _, c in ipairs(list) do assert(not has[c], 'no doubles'); has[c] = true end
assert(not has[view] and not has[floating], 'never a whole card')
assert(has[tile] and has[floating.enable] and has[ear] and has[UI.floatingSheets.c9[1]] and not has[UI.floatingSheets.c9[2]])
assert(not has[UI.bindPanelClose])
UI.bindPanelFrame.shown = true
assert(#P.Controls() == #list + 1)

-- Back: the binding panel first, then nothing (the window closes)
assert(P.Back() == true and UI.panelClosed and not UI.bindPanelFrame.shown)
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

-- Busy: the binding panel listening, the window key, Quick Bind's tile under the mouse
assert(not P.Busy())
UI.BindPanel.listening = true; assert(P.Busy()); UI.BindPanel.listening = false
BindCardsWindowKeyCapture = frame(UIParent); assert(P.Busy()); BindCardsWindowKeyCapture = nil
UI.quickBind = true; assert(not P.Busy()); UI.keyboardTile = tile; assert(P.Busy())

print('PASS: pad tabs, cards, controls, back, popups, busy and row hooks')
