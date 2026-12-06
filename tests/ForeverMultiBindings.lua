-- The binding panel: several bindings of any kind on one tile, each added,
-- replaced in place or removed on its own; a key still lives on one tile.
local root = 'Interface/AddOns/BindCards'
local function read(path)
    local f = assert(io.open(path)); local s = f:read('*a'); f:close(); return s
end
local fixture = read('StorageInvestigation/attach-validation-20260918/tests/BindCardsSmoke.lua')
fixture = fixture:sub(1, assert(fixture:find(';(function()', 1, true)) - 1)
local addon = assert(loadstring(fixture .. '\nreturn BindCards'))(root)
addon.RequestRecompile = function() end
addon:InitializeDatabase()
C_Spell.GetSpellInfo = function(id) return { name = 'Spell ' .. tostring(id), spellID = id, iconID = 1 } end
IsSpellKnown = function() return true end
local profile = assert(addon:CreateProfile('Multi', nil, 'class:EVOKER'))
addon.GetSelectedProfileSets = function() return nil, profile end
addon.GetSelectedProfile = function() return profile end
local cardId = profile.cards[1].id
local heal = assert(addon:CreateTile(cardId, { kind = 'spell', spellID = 100 }, profile.id))
local other = assert(addon:CreateTile(cardId, { kind = 'spell', spellID = 200 }, profile.id))
local function keys(tile) return table.concat(tile.bindings or {}, ',') end

assert(addon:AddTileBinding(heal.id, '2', profile.id))
assert(addon:AddTileBinding(heal.id, 'shift-q', profile.id))
assert(addon:AddTileBinding(heal.id, 'F', profile.id))
assert(keys(heal) == '2,SHIFT-Q,F', 'two plain keys and more stay side by side: ' .. keys(heal))
assert(addon:AddTileBinding(heal.id, 'HOVER:HELP:BUTTON3', profile.id))
assert(addon:AddTileBinding(heal.id, 'HOVER:HELP:SHIFT-BUTTON1', profile.id))
assert(addon:AddTileBinding(heal.id, 'GAMEPAD:BAR1:LT:PAD1', profile.id))
assert(addon:AddTileBinding(heal.id, 'GAMEPAD:BAR1:RT:PAD1', profile.id))
assert(#heal.bindings == 7, 'two mouseover clicks of one scope and two pad chords of one bar')
assert(addon:AddTileBinding(heal.id, '2', profile.id) and #heal.bindings == 7, 'adding a key it has is a no-op')
assert(addon:AddTileBinding(heal.id, 'F5', profile.id))
local ok, message = addon:AddTileBinding(heal.id, 'F6', profile.id)
assert(ok == false and message:find('8'), 'eight is the cap')

-- Replace keeps the chip's place, so the first binding stays the tile's label.
assert(addon:ReplaceTileBinding(heal.id, '2', 'ctrl-2', profile.id))
assert(heal.bindings[1] == 'CTRL-2', 'replace in place')
assert(addon:ReplaceTileBinding(heal.id, 'F5', 'SHIFT-Q', profile.id))
assert(#heal.bindings == 7 and keys(heal):find('F5') == nil, 'replacing with a key it has drops the old one')
assert(addon:ReplaceTileBinding(heal.id, 'F5', 'F7', profile.id) and heal.bindings[#heal.bindings] == 'F7',
    'replacing a key it lacks adds')

-- A key moves off the card's other tiles.
assert(addon:AddTileBinding(other.id, 'F', profile.id))
assert(keys(heal):find(',F,', 1, true) == nil and keys(other) == 'F', 'one tile per key on a card')

assert(addon:RemoveTileBinding(heal.id, 'shift-q', profile.id))
assert(keys(heal):find('SHIFT-Q') == nil, 'remove one')
assert(addon:RemoveTileBinding(heal.id, 'HOVER:HELP:BUTTON3', profile.id))
assert(keys(heal):find('HOVER:HELP:SHIFT-BUTTON1', 1, true), 'removing one mouseover click keeps the other')
assert(not addon:AddTileBinding(heal.id, 'BUTTON1', profile.id), 'plain left click needs a unit frame')

-- The old one-per-kind assign is unchanged for Quick Bind.
assert(addon:AssignTileBinding(heal.id, 'F9', profile.id))
assert(keys(heal):find('CTRL-2') == nil and keys(heal):find('F7') == nil and keys(heal):find('F9'),
    'assign still replaces keys of its kind')
assert(addon:ApplyBindings('multi'))
print('PASS: several bindings per tile: add, replace in place, remove one, cap 8, one tile per key')

-- The panel's words for each kind.
assert(loadfile(root .. '/BindPanelModel.lua'))('BindCards', addon)
local M = addon.BindPanelModel
local function caps(key) return table.concat(M.Describe(addon, key).caps, '+') end
assert(caps('ALT-SHIFT-2') == 'Shift+Alt+2' and M.Describe(addon, 'ALT-SHIFT-2').short == 'S-A-2')
assert(caps('HOVER:HELP:CTRL-BUTTON3') == 'Ctrl+Middle' and M.Describe(addon, 'HOVER:HELP:CTRL-BUTTON3').scope == 'HELP')
assert(M.Describe(addon, 'HOVER:ANY:BUTTON1').kind == 'click' and caps('HOVER:ANY:BUTTON1') == 'Left')
local pad = M.Describe(addon, 'GAMEPAD:BAR2:BOTH:PADDUP')
assert(pad.kind == 'pad' and pad.bar == 2 and pad.layer == 'both' and caps('GAMEPAD:BAR2:BOTH:PADDUP') == 'LT+RT+Up')
assert(caps('MOUSEWHEELUP') == 'Wheel Up' and caps('NUMPAD4') == 'Num 4' and caps('BUTTON4') == 'Mouse 4')
assert(M.OpeningMode(addon, { bindings = { 'GAMEPAD:BAR1:LT:PAD1' } }) == 'pad')
assert(M.OpeningMode(addon, { bindings = {} }) == 'key')
print('PASS: panel words: caps, short labels, kinds, scope, bar, opening mode')
