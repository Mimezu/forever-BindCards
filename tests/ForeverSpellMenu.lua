local f = assert(io.open('Interface/AddOns/BindCards/UI.lua'))
local source = f:read('*a'); f:close()
local first = assert(source:find('function UI:ShowSpellMacroDialog(', 1, true))
local last = assert(source:find('FlattenCards = function', first, true))
local function frame()
    local obj = { scripts = {} }
    function obj:SetScript(event, fn) self.scripts[event] = fn end
    obj.HookScript = obj.SetScript
    return obj
end
local UI, entry = {}, { id = 'heal', kind = 'spell', highestRank = true }
local function call(name)
    assert(name == 'GetTileDisplay')
    return 'Healing Touch', 1
end
UI.SetStatus = function() error('Unexpected UI error') end
UI.ShowPrompt = function(_, _, _, _, _, options) UI.macroBody = options.value end
local prelude = 'local UI, Mutate, Call, EntryID, SpellRankText = ...\n'
assert(loadstring(prelude .. source:sub(first, last - 1)))(UI, function(_, fn) assert(fn()) end,
    call, function(obj) return obj.id end, function() return 'Rank 2' end)
UI:ShowSpellMacroDialog(nil, entry)
assert(UI.macroBody == '#showtooltip\n/cast Healing Touch','highest rank: no rank in the macro')
entry.highestRank = nil
UI:ShowSpellMacroDialog(nil, entry)
assert(UI.macroBody == '#showtooltip\n/cast Healing Touch(Rank 2)', 'current rank: ranked cast')
local owner = frame()
-- Exercise the actual workspace click handler, including its trailing refresh.
-- RefreshWorkspace hides/reuses tiles, which dismisses menus anchored to them.
local workspace = assert(source:find('function UI:CreateWorkspaceTile(', 1, true))
local clickStart = assert(source:find('tile:SetScript("OnClick", function(self, button)', workspace, true))
local clickEnd = assert(source:find('    view.tiles[index] = tile', clickStart, true))
owner.entry, owner.card = entry, { id = 'card' }
BindCardsDB = { settings = { workspaceMode = 'binder' } }
IsShiftKeyDown = function() return false end
UI.RefreshWorkspace = function() UI.refreshed = true end
assert(loadstring('local UI, tile, CardID = ...\n' .. source:sub(clickStart, clickEnd - 1)))(
    UI, owner, function(card) return card.id end)
UI.ShowEntryActions = function() end
UI.OpenBindPanel = function(_, card, opened, from) UI.panelOpened = { card, opened, from } end
owner.scripts.OnClick(owner, 'RightButton')
assert(UI.panelOpened and UI.panelOpened[2] == entry and UI.panelOpened[3] == owner,
    'right-click opens the binding panel (it holds rank and macro now)')
UI.panelOpened = nil
owner.scripts.OnClick(owner, 'LeftButton')
assert(UI.panelOpened and UI.panelOpened[2] == entry, 'left-click opens the same panel')
print('PASS: macro rank semantics; tile clicks open the binding panel')
