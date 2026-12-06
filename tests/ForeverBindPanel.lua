-- The binding panel without the game: the engine (BindPanel.lua) and its
-- look (BindPanelA.lua) built on stub frames, then driven through every
-- state: each mode, listening, locked, empty, full, capture rules, then the
-- look's own parts: toolbar cells, scope toggles on a picked click-cast and
-- its target circle, smooth and retro glyphs. Catches nil calls and wrong
-- API use; the look itself is checked in game.
-- Run from the game folder: lua5.1 Interface/AddOns/BindCards/tests/ForeverBindPanel.lua
local root = 'Interface/AddOns/BindCards'
local function read(path)
    local f = assert(io.open(path)); local s = f:read('*a'); f:close(); return s
end
local fixture = read('StorageInvestigation/attach-validation-20260918/tests/BindCardsSmoke.lua')
fixture = fixture:sub(1, assert(fixture:find(';(function()', 1, true)) - 1)
local addon = assert(loadstring(fixture .. '\nreturn BindCards'))(root)
addon.RequestRecompile = function() end
addon:InitializeDatabase()

-- Stub frames: known getters return numbers/strings, anything else is a no-op.
local created = {}
local Obj
local methods = {}
function methods:CreateTexture() return Obj('Texture', self) end
function methods:CreateFontString() return Obj('FontString', self) end
function methods:CreateMaskTexture() return Obj('MaskTexture', self) end
function methods:CreateLine() return Obj('Line', self) end
function methods:CreateAnimationGroup() return Obj('AnimationGroup', self) end
function methods:CreateAnimation() return Obj('Animation', self) end
function methods:GetWidth() return self.w end
function methods:GetHeight() return self.h end
function methods:GetSize() return self.w, self.h end
function methods:SetWidth(w) assert(type(w) == 'number', 'SetWidth needs a number'); self.w = w end
function methods:SetHeight(h) assert(type(h) == 'number', 'SetHeight needs a number'); self.h = h end
function methods:SetSize(w, h)
    assert(type(w) == 'number' and type(h) == 'number', 'SetSize needs numbers'); self.w, self.h = w, h
end
function methods:SetText(t) self.text = t == nil and '' or tostring(t) end
function methods:SetFormattedText(fmt, ...) self.text = string.format(fmt, ...) end
function methods:GetText() return self.text end
function methods:GetStringWidth() return #(self.text or '') * 6 end
function methods:GetStringHeight() return 12 end
function methods:GetUnboundedStringWidth() return #(self.text or '') * 6 end
function methods:GetFont() return 'Fonts\\FRIZQT__.TTF', self.fontSize or 12, self.fontFlags or '' end
function methods:SetFont(_, size, flags)
    assert(type(size) == 'number', 'SetFont needs a size'); self.fontSize, self.fontFlags = size, flags
end
function methods:Show() self.shown = true end
function methods:Hide()
    local was = self.shown
    self.shown = false
    if was and self.scripts.OnHide then self.scripts.OnHide(self) end
end
function methods:SetShown(v) if v then self:Show() else self:Hide() end end
function methods:IsShown() return self.shown end
function methods:IsVisible()
    local o = self
    while o do if not o.shown then return false end; o = o.parent end
    return true
end
function methods:GetParent() return self.parent end
function methods:SetParent(p) self.parent = p end
function methods:GetEffectiveScale() return 1 end
function methods:GetScale() return 1 end
function methods:GetFrameLevel() return self.level or 1 end
function methods:SetFrameLevel(l) self.level = l end
function methods:GetFrameStrata() return 'DIALOG' end
function methods:GetLeft() return 100 end
function methods:GetRight() return 100 + self.w end
function methods:GetTop() return 500 end
function methods:GetBottom() return 500 - self.h end
function methods:GetCenter() return 100 + self.w / 2, 500 - self.h / 2 end
function methods:GetNumPoints() return 0 end
function methods:IsObjectType(kind) return self.kind == kind or (kind == 'Frame' and self.kind == 'Button') end
function methods:GetObjectType() return self.kind end
function methods:SetScript(name, fn) self.scripts[name] = fn end
function methods:GetScript(name) return self.scripts[name] end
function methods:HookScript(name, fn)
    local old = self.scripts[name]
    self.scripts[name] = old and function(...) old(...); fn(...) end or fn
end
function methods:IsMouseOver() return false end
function methods:IsEnabled() return self.enabled ~= false end
function methods:SetEnabled(v) self.enabled = v and true or false end
function methods:Enable() self.enabled = true end
function methods:Disable() self.enabled = false end
function methods:GetAlpha() return self.alpha or 1 end
function methods:SetAlpha(a) self.alpha = a end
function methods:GetName() return self.name end
function methods:GetAtlas() return self.atlas end
function methods:SetAtlas(a) self.atlas = a; return true end
function methods:SetTexture(t) self.texture = t end
function methods:GetTexture() return self.texture end
function methods:SetVertexColor(r, g, b, a) self.tint = { r, g, b, a } end
function methods:IsPlaying() return false end
function methods:GetChildren() return unpack(self.children) end
function methods:GetRegions() return end
function methods:Click(button) if self.scripts.OnClick then self.scripts.OnClick(self, button or 'LeftButton', false) end end
Obj = function(kind, parent, name)
    local o = { kind = kind, parent = parent, name = name, w = 10, h = 10, text = '', shown = true,
        scripts = {}, children = {} }
    if parent and parent.children then parent.children[#parent.children + 1] = o end
    created[#created + 1] = o
    -- Methods are CamelCase; a lower-case field that is not set is nil.
    return setmetatable(o, { __index = function(_, key)
        if methods[key] then return methods[key] end
        if type(key) == 'string' and key:match('^%u') then return function() end end
    end })
end
CreateFrame = function(kind, name, parent)
    local o = Obj(kind or 'Frame', parent, name)
    o.shown = true
    if name then _G[name] = o end
    return o
end
UIParent = Obj('Frame', nil, 'UIParent'); UIParent.w, UIParent.h = 1920, 1080
UISpecialFrames = {}
GameTooltip = Obj('GameTooltip', UIParent, 'GameTooltip')
local timers = {}
C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end, NewTimer = function() return { Cancel = function() end } end,
    NewTicker = function() return { Cancel = function() end } end }
local function flush() local t = timers; timers = {}; for _, fn in ipairs(t) do fn() end end
local combat, shift = false, false
InCombatLockdown = function() return combat end
IsShiftKeyDown = function() return shift end
IsControlKeyDown = function() return false end
IsAltKeyDown = function() return false end
GetTime = function() return 100 end
C_Texture = { GetAtlasInfo = function() return { width = 32, height = 32, leftTexCoord = 0, rightTexCoord = 1,
    topTexCoord = 0, bottomTexCoord = 1, file = 1 } end }
C_Spell = C_Spell or {}
C_Spell.GetSpellInfo = function(id) return { name = 'Spell ' .. tostring(id), spellID = id, iconID = 1 } end
C_Spell.GetSpellSubtext = function() return 'Rank 2' end
IsSpellKnown = function() return true end
BindCardsDB = BindCardsDB or { settings = {} }
BindCardsDB.settings = BindCardsDB.settings or {}

-- A fake UI: the Kit the views draw with, and the calls the engine makes.
local calls = {}
local function Note(name) return function(_, ...) calls[#calls + 1] = { name, ... } end end
local C = setmetatable({ hoverFriendly = { 0.20, 0.576, 0.498, 1 }, hoverHostile = { 0.769, 0.118, 0.227, 1 } },
    { __index = function() return { 0.5, 0.5, 0.5, 1 } end })
local function Button(parent, label, w, h)
    local b = CreateFrame('Button', nil, parent)
    b.w, b.h = w or 88, h or 24
    b.label = b:CreateFontString(); b.label:SetText(label or '')
    return b
end
local function Font(parent, size) local t = parent:CreateFontString(); t.fontSize = size or 12; return t end
local UI = {
    SetStatus = Note('SetStatus'), Confirm = function(_, title, _, fn) calls[#calls + 1] = { 'Confirm', title }; fn() end,
    DeleteEntry = Note('DeleteEntry'), EditEntryIcon = Note('EditEntryIcon'),
    ShowSpellMacroDialog = Note('ShowSpellMacroDialog'), ShowMacroDialog = Note('ShowMacroDialog'),
    GetSelectedCard = function() return nil end, SetQuickBind = Note('SetQuickBind'),
}
UI.Kit = {
    C = C, Skin = function() end, Button = Button,
    IconButton = function(parent, text, size) return Button(parent, text, size or 24, size or 24) end,
    Font = Font, ShortcutLabel = Font,
    Divider = function(parent) return parent:CreateTexture() end,
    ThemeSolid = function() end, Color = function() end,
    SetButtonEnabled = function(b, on) b.enabled = on and true or false end,
    CursorInside = function() return false end, InCombat = function() return combat end,
    SetKeyPropagation = function() end,
    Call = function(method, ...) local fn = addon[method]; if fn then return fn(addon, ...) end end,
    Mutate = function(_, fn) local ok = fn(); return ok ~= false end,
    CapturedKey = function(raw)
        if raw:match('SHIFT$') or raw:match('CTRL$') or raw:match('ALT$') then return nil end
        return (shift and 'SHIFT-' or '') .. raw
    end,
    MouseKey = function(button, allowPlain)
        local map = { LeftButton = 'BUTTON1', RightButton = 'BUTTON2', MiddleButton = 'BUTTON3', Button4 = 'BUTTON4' }
        local key = (shift and 'SHIFT-' or '') .. (map[button] or button)
        if (key == 'BUTTON1' or key == 'BUTTON2') and not allowPlain then return nil end
        return key
    end,
    FormatKey = function(key) return key end, ReadableClick = function(key) return key end,
    EntryLabel = function(entry) return 'Spell ' .. tostring(entry.spellID) end,
    EntryIcon = function() return 134400 end,
    EntryID = function(entry) return entry and entry.id end,
    CardID = function(card) return card and card.id end,
    Entries = function(card) return card and card.tiles or {} end,
    SpellRankText = function() return 'Rank 2' end,
    HOVER_TEXTURE = 'Interface\\AddOns\\BindCards\\Assets\\HoverReticle',
}
addon.UI = UI
_G.BindCards = addon
addon.GetNativeActionClicks = function() return { 'SHIFT-BUTTON1' } end

-- Bind calls hit the real engine, so the panel shows what was saved.
function UI:BindEntryKey(_, entry, key, replaceKey)
    calls[#calls + 1] = { 'BindEntryKey', key, replaceKey }
    return addon:ReplaceTileBinding(entry.id, replaceKey, key)
end
function UI:RemoveEntryKey(_, entry, key)
    calls[#calls + 1] = { 'RemoveEntryKey', key }
    return addon:RemoveTileBinding(entry.id, key)
end

local function load(file) assert(loadfile(root .. '/' .. file))('BindCards', addon) end
load('BindPanelModel.lua')
load('BindPanel.lua')
local P = assert(UI.BindPanel, 'BindPanel.lua must set UI.BindPanel')

local profile = assert(addon:CreateProfile('Panel', nil, 'class:PALADIN'))
addon.GetSelectedProfileSets = function() return nil, profile end
addon.GetSelectedProfile = function() return profile end
local card = profile.cards[1]
local spell = assert(addon:CreateTile(card.id, { kind = 'spell', spellID = 100 }, profile.id))
local tileFrame = CreateFrame('Button', nil, UIParent); tileFrame.w, tileFrame.h = 36, 36

local function last(name)
    for i = #calls, 1, -1 do if calls[i][1] == name then return calls[i] end end
end

local styles = { 'A' }

for _, letter in ipairs(styles) do
    UI.BindPanelViews[letter] = nil
    load('BindPanel' .. letter .. '.lua')
    local spec = assert(UI.BindPanelViews[letter], 'BindPanel' .. letter .. '.lua must register UI.BindPanelViews.' .. letter)
    assert(type(spec.Build) == 'function' and type(spec.Refresh) == 'function', letter .. ': Build and Refresh')
    assert(type(spec.name) == 'string' and spec.name ~= '', letter .. ': name')
    spell.bindings = {}
    calls = {}

    -- Empty: opens listening; a key binds.
    P:Open(card, spell, tileFrame)
    assert(P.frame:IsShown(), letter .. ': opens')
    assert(P:IsListening(), letter .. ': nothing bound opens listening')
    local w, h = P.frame:GetSize()
    assert(w >= 200 and w <= 480 and h >= 80 and h <= 700, letter .. ': sane size ' .. w .. 'x' .. h)
    shift = true; P:CaptureKey('LSHIFT'); P:Refresh(); P:CaptureKey('2'); shift = false
    assert(spell.bindings[1] == 'SHIFT-2', letter .. ': Shift-2 bound, got ' .. tostring(spell.bindings[1]))
    assert(not P:IsListening(), letter .. ': stops listening after a key')

    -- Add more of each kind; replace one; remove one.
    P:Listen(nil); P:CaptureKey('Q')
    P:SetMode('click'); P:SetScope(true, false)
    P:Listen(nil); P:CaptureMouse('MiddleButton')
    P:ToggleScope('hostile'); P:Listen(nil); shift = true; P:CaptureMouse('LeftButton'); shift = false
    P:SetMode('pad'); P:SetBar(2)
    P:Listen(nil); P:CapturePad('PADLTRIGGER', true); P:CapturePad('PAD1', true)
    P:CapturePad('PAD1', false); P:CapturePad('PADLTRIGGER', false)
    assert(#spell.bindings == 5, letter .. ': five bindings, got ' .. table.concat(spell.bindings, ','))
    assert(spell.bindings[3] == 'HOVER:HELP:BUTTON3' and spell.bindings[4] == 'HOVER:ANY:SHIFT-BUTTON1', letter .. ': clicks')
    assert(spell.bindings[5] == 'GAMEPAD:BAR2:LT:PAD1', letter .. ': pad chord on bar 2')
    P:SetMode('key'); P:Listen('Q'); P:CaptureKey('E')
    assert(spell.bindings[2] == 'E', letter .. ': replaced in place')
    P:Listen('E'); P:CaptureKey('BACKSPACE')
    assert(#spell.bindings == 4, letter .. ': backspace removes the one being changed')
    P:Remove('HOVER:ANY:SHIFT-BUTTON1')
    assert(#spell.bindings == 3, letter .. ': remove one')

    -- Every mode, listening or not, locked, a full tile, rank and icon flags.
    for _, mode in ipairs({ 'key', 'click', 'pad' }) do
        P:SetMode(mode); P:Refresh()
        P:Listen(nil); P:Refresh(); shift = true; P:Refresh(); shift = false
        P:Listen(spell.bindings[1]); P:Refresh()
        P:CaptureKey('ESCAPE'); flush()
        assert(not P:IsListening(), letter .. ': Escape stops listening in ' .. mode)
    end
    combat = true; P:Refresh(); P:Listen(nil); assert(not P:IsListening(), letter .. ': no listening in combat')
    combat = false
    for i = 1, 8 do addon:AddTileBinding(spell.id, 'F' .. i) end
    P:Refresh(); P:Listen(nil); assert(not P:IsListening(), letter .. ': full tile cannot add')
    spell.highestRank = true; spell.manualIcon = 123; P:Refresh()
    P:ToggleRank(); P:Icon(); P:Macro()
    assert(last('ShowSpellMacroDialog') and last('EditEntryIcon'), letter .. ': macro and icon actions')

    -- Clicking every shown button in every mode must not error.
    for _, mode in ipairs({ 'key', 'click', 'pad' }) do
        P:SetMode(mode)
        for _, o in ipairs(created) do
            if o.kind == 'Button' and o.scripts.OnClick and o:IsVisible() and o ~= P.frame.close and
                not (o.label and (o.label.text == 'Remove' or o.label.text == 'Remove tile')) then
                local ok, err = pcall(o.scripts.OnClick, o, 'LeftButton', false)
                assert(ok, letter .. ': clicking a button in ' .. mode .. ' mode: ' .. tostring(err))
                if P:IsListening() then P:StopListening() end
                flush()
            end
        end
    end
    -- Refresh reuses its frames: a hundred refreshes make nothing new.
    for _, mode in ipairs({ 'key', 'click', 'pad' }) do
        P:SetMode(mode); P:Refresh(); P:Listen(spell.bindings[1]); P:Refresh(); P:StopListening()
    end
    local before = #created
    for _ = 1, 100 do
        for _, mode in ipairs({ 'key', 'click', 'pad' }) do
            P:SetMode(mode); P:Refresh(); P:Listen(spell.bindings[1]); P:Refresh(); P:StopListening()
        end
    end
    assert(#created == before, letter .. ': refresh made ' .. (#created - before) .. ' new frames')
    P:RemoveTile(); assert(last('DeleteEntry'), letter .. ': remove tile')
    spell.highestRank, spell.manualIcon = nil, nil
    P:Close(); assert(not P.frame:IsShown(), letter .. ': closes')
    print('PASS ' .. letter .. ' (' .. spec.name .. '): open, listen, add/replace/remove each kind, modes, locked, full, actions')
end

-- Capture rules per mode (they were the old capture window's).
spell.bindings = {}
P:Open(card, spell, tileFrame); P:StopListening()
P:SetMode('click'); P:SetScope(true, false)
P:Listen(nil); P:CaptureMouse('LeftButton')
assert(spell.bindings[1] == 'HOVER:HELP:BUTTON1', 'plain left click binds on friendly frames')
P:Listen(nil); P:CaptureMouse('RightButton')
assert(spell.bindings[2] == 'HOVER:HELP:BUTTON2' and not P:IsListening(), 'right click binds in click-cast mode')
P:SetScope(true, true); P:Listen(nil); P:CaptureKey('F')
assert(spell.bindings[3] == 'HOVER:ANY:F', 'a key over any unit frame')
P:Listen(nil); P:CaptureWheel(1)
assert(spell.bindings[4] == 'HOVER:ANY:MOUSEWHEELUP', 'the wheel over unit frames')
P:Listen(nil); P:CapturePad('PAD1', true)
assert(#spell.bindings == 4 and P:IsListening(), 'the pad is ignored in click-cast mode'); P:StopListening()
assert(P:State().nativeClicks and P:State().nativeClicks[1], 'click-cast mode lists Blizzard Click Casting clicks')
P:SetMode('key'); assert(P:State().nativeClicks == nil, 'only in click-cast mode')
P:Listen(nil); P:CaptureMouse('LeftButton')
assert(#spell.bindings == 4 and P:IsListening(), 'plain left click is no key off unit frames')
P:CaptureMouse('RightButton')
assert(not P:IsListening() and #spell.bindings == 4, 'plain right click cancels in key mode')
P:SetMode('pad')
for bar = 1, 3 do
    P:SetBar(bar); P:Listen(nil)
    P:CapturePad('PADRTRIGGER', true); P:CapturePad('PAD1', true); P:CapturePad('PAD1', false); P:CapturePad('PADRTRIGGER', false)
    assert(spell.bindings[#spell.bindings] == 'GAMEPAD:BAR' .. bar .. ':RT:PAD1', 'chord on bar ' .. bar)
end
-- Friendly/Hostile on a saved click-cast re-saves it at once, in place.
P:ToggleBindingScope('HOVER:HELP:BUTTON1', 'hostile')
assert(spell.bindings[1] == 'HOVER:ANY:BUTTON1', 'Hostile on: any unit frame, same place')
P:ToggleBindingScope('HOVER:ANY:BUTTON1', 'friendly')
assert(spell.bindings[1] == 'HOVER:HARM:BUTTON1', 'Friendly off: hostile frames')
P:ToggleBindingScope('HOVER:HARM:BUTTON1', 'hostile')
assert(spell.bindings[1] == 'HOVER:HARM:BUTTON1', 'never both off')
P:Close()
print('PASS capture: clicks, keys and wheel over unit frames, pad lockout, Click Casting list, key-mode clicks, bars, scope re-save')

-- Look A ---------------------------------------------------------------------
local view = assert(P.views.A, 'look A was built')
local retro = nil
UI.euiSkin = { GetRetro = function() return retro end }
spell.bindings = {}
for _, key in ipairs({ 'SHIFT-2', 'HOVER:HELP:BUTTON3', 'HOVER:HARM:BUTTON4' }) do addon:AddTileBinding(spell.id, key) end
spell.highestRank, spell.manualIcon = nil, nil
addon.GetHighestLearnedSpellID = function(_, tile) return tile.spellID end
P:Open(card, spell, tileFrame)
local face = assert(view.face, 'a face after the first refresh')
assert(face.id == 'smooth' and face.root:IsShown(), 'smooth art without a retro skin')

-- Toolbar: Icon, Macro, Highest rank, Remove; a glyph and one word each.
local cells = assert(face.cells, 'toolbar cells')
local words = { icon = 'Icon', macro = 'Macro', rank = 'Highest rank', remove = 'Remove' }
local at = {}
for id, word in pairs(words) do
    local cell = assert(cells[id], 'cell ' .. id)
    assert(cell:IsShown() and cell.label.text == word, id .. ' cell reads ' .. word)
    assert(cell.glyph and cell.glyph.smooth, id .. ' cell has a smooth glyph')
    at[id] = cell.w
end
assert(at.rank > at.icon and at.icon == at.macro and at.icon == at.remove, 'Highest rank is the wide cell')
assert(math.abs(at.icon + at.macro + at.rank + at.remove - (340 - 8)) < 0.01, 'the cells fill the toolbar')
assert(face.rankThis == nil and face.rankHighest == nil and face.rankLabel == nil, 'no Rank row')
for _, o in ipairs(created) do
    assert(not (o.kind == 'FontString' and (o.text == 'This rank' or o.text == 'Rank')), 'no Rank row text')
end
calls = {}
cells.icon:Click(); assert(last('EditEntryIcon'), 'Icon cell: panel:Icon()')
cells.macro:Click()
assert(last('ShowSpellMacroDialog') and last('ShowSpellMacroDialog')[4] == cells.macro, 'Macro cell: panel:Macro(anchor)')
assert(not cells.rank.on and not cells.rank.mark:IsShown(), 'this rank: the cell is off')
cells.rank:Click()
assert(spell.highestRank and cells.rank.on and cells.rank.mark:IsShown(), 'Highest rank cell: panel:ToggleRank(), then on')
cells.rank:Click()
assert(not spell.highestRank and not cells.rank.on, 'Highest rank cell toggles back')
spell.manualIcon = 123; P:Refresh(); assert(cells.icon.label.text == 'Auto icon', 'a manual icon: Auto icon')
spell.manualIcon = nil; P:Refresh()
-- Not a spell: no Highest rank; no macro to make or edit: no Macro.
local state = P:State(); state.isSpell, state.macroAction = false, nil
view:Refresh(state)
assert(not cells.rank:IsShown() and not cells.macro:IsShown() and cells.icon:IsShown() and cells.remove:IsShown(),
    'Highest rank only for spells')
assert(cells.icon.w == cells.remove.w and math.abs(cells.icon.w * 2 - 332) < 0.01, 'two cells share the toolbar')
state = P:State(); state.isSpell, state.isMacro, state.macroAction = false, true, 'edit'
view:Refresh(state)
assert(cells.macro:IsShown() and not cells.rank:IsShown(), 'a macro tile: Icon, Macro, Remove')
combat = true; P:Refresh()
for id in pairs(words) do assert(cells[id].enabled == false, id .. ' cell is locked in combat') end
combat = false; P:Refresh()
for id in pairs(words) do assert(cells[id].enabled == true, id .. ' cell unlocks') end

-- Friendly / Hostile on a picked click-cast change that binding at once; the
-- chip's circle and the cap's circle follow.
local function circle(ring, want, note)
    assert(ring.state == want, note .. ': circle is ' .. tostring(ring.state) .. ', want ' .. want)
    local both = want == 'both'
    assert(ring.full:IsShown() == not both and ring.left:IsShown() == both and ring.right:IsShown() == both,
        note .. ': ring or half rings')
    local left = want == 'hostile' and C.hoverHostile or C.hoverFriendly
    local right = want == 'friendly' and C.hoverFriendly or C.hoverHostile
    assert(ring.leftColor == left and ring.rightColor == right, note .. ': teal and red')
    assert(ring.left.tint[1] == left[1] and ring.right.tint[1] == right[1] and ring.full.tint[1] == left[1], note .. ': tinted')
end
P:SetMode('click')
assert(view.selectedKey == 'HOVER:HELP:BUTTON3' and face.scopeKey == view.selectedKey, 'click mode picks the first click-cast')
local chip = face.chips[2]
assert(chip.info.key == 'HOVER:HELP:BUTTON3' and chip.on and chip.ring:IsShown() and face.well.ring:IsShown(), 'its chip is lit')
circle(chip.ring, 'friendly', 'chip'); circle(face.well.ring, 'friendly', 'cap')
assert(face.friendly.on and not face.hostile.on, 'the toggles show the binding')
calls = {}
face.hostile:Click()
assert(spell.bindings[2] == 'HOVER:ANY:BUTTON3', 'Hostile on: re-saved for any unit frame, same place')
assert(last('BindEntryKey')[2] == 'HOVER:ANY:BUTTON3' and last('BindEntryKey')[3] == 'HOVER:HELP:BUTTON3', 'through ToggleBindingScope')
assert(view.selectedKey == 'HOVER:ANY:BUTTON3' and view.selectedIndex == 2 and chip.on, 'the same chip stays picked')
circle(chip.ring, 'both', 'chip'); circle(face.well.ring, 'both', 'cap')
assert(face.friendly.on and face.hostile.on, 'both toggles on')
face.friendly:Click()
assert(spell.bindings[2] == 'HOVER:HARM:BUTTON3' and view.selectedIndex == 2, 'Friendly off: hostile frames')
circle(chip.ring, 'hostile', 'chip'); circle(face.well.ring, 'hostile', 'cap')
assert(not face.friendly.on and face.hostile.on, 'Hostile alone')
face.hostile:Click()
assert(spell.bindings[2] == 'HOVER:HARM:BUTTON3', 'never both off')
assert(spell.bindings[3] == 'HOVER:HARM:BUTTON4', 'other click-casts are untouched')
circle(face.chips[3].ring, 'hostile', 'other chip')
-- Adding: no click-cast is picked, so the toggles set the next capture.
P:Listen(nil)
assert(face.scopeKey == nil and not face.well.ring:IsShown(), 'adding: nothing picked')
assert(type(face.well.scripts.OnUpdate) == 'function', 'listening: the well pulses')
face.well.scripts.OnUpdate(face.well, 0.016)
calls = {}
face.friendly:Click()
assert(not last('BindEntryKey') and spell.bindings[2] == 'HOVER:HARM:BUTTON3', 'adding: no binding is re-saved')
assert(P.friendly and P.hostile and P:IsListening(), 'adding: the next capture lands on both')
P:CaptureMouse('Button4'); assert(spell.bindings[4] == 'HOVER:ANY:BUTTON4', 'the new click-cast took the scope')
assert(face.well.scripts.OnUpdate == nil, 'not listening: no pulse')
circle(face.chips[4].ring, 'both', 'new chip')
P:Remove('HOVER:ANY:BUTTON4')

-- Smooth glyphs come from Assets\Clean; every file the face uses is there.
local function file(t) return type(t.texture) == 'string' and t.texture:match('BindCards\\(Assets\\Clean\\.+)$') end
local function inked(glyph, name)
    return glyph.smooth and #glyph.ink == 1 and file(glyph.ink[1]) == 'Assets\\Clean\\Icons\\' .. name .. '.png'
end
P:SetMode('key')
assert(inked(face.modeButtons.key.glyph, 'Key') and inked(face.modeButtons.click.glyph, 'Click') and
    inked(face.modeButtons.pad.glyph, 'Pad'), 'smooth mode icons')
assert(inked(cells.icon.glyph, 'ImageS') and inked(cells.macro.glyph, 'MacroS') and inked(cells.rank.glyph, 'RankS') and
    inked(cells.remove.glyph, 'TrashS'), 'smooth toolbar icons')
assert(inked(face.chips[1].keyGlyph, 'KeyS') and inked(face.chips[1].padGlyph, 'PadS') and inked(face.add.glyph, 'PlusS') and
    inked(face.lock.glyph, 'LockS'), 'smooth chip, plus and lock icons')
assert(file(face.chips[1].x.glyph) == 'Assets\\Clean\\Icons\\CloseS.png' and face.chips[1].x.glyph.atlas == nil, 'smooth x')
assert(file(chip.ring.full) == 'Assets\\Clean\\Panel\\Ring.png' and file(chip.ring.left) == 'Assets\\Clean\\Panel\\RingLeft.png' and
    file(chip.ring.right) == 'Assets\\Clean\\Panel\\RingRight.png', 'the circle is a ring and two half rings')
local art = 0
for _, o in ipairs(created) do
    local path = o.kind == 'Texture' and file(o)
    if path then
        art = art + 1
        local f = io.open(root .. '/' .. path:gsub('\\', '/'), 'rb')
        assert(f, 'missing art: ' .. path); f:close()
    end
end
assert(art > 100, 'the smooth face draws with baked art')

-- A retro desktop: pixel glyphs and Kit buttons on a second face; back again.
retro = 'macmono'; P:Refresh()
local pixel = view.face
assert(pixel ~= face and pixel.id == 'retro' and pixel.root:IsShown() and not face.root:IsShown(), 'retro skin: the pixel face')
local function pixels(glyph) return not glyph.smooth and #glyph.ink > 1 and not file(glyph.ink[1]) end
assert(pixels(pixel.modeButtons.key.glyph) and pixels(pixel.modeButtons.click.glyph) and pixels(pixel.modeButtons.pad.glyph),
    'pixel mode icons')
-- MS-DOS buttons are the muted grey: glyphs keep the skin's dark button ink.
UI.euiSkin.GetThemeColor = function(key) if key == 'buttonInk' then return { 0, 0, 0, 1 } end end
P:Refresh()
for _, b in pairs(pixel.modeButtons) do
    local tint = b.glyph.ink[1].tint
    assert(tint and tint[1] == 0 and tint[2] == 0 and tint[3] == 0, 'retro mode icons in the button ink, picked or not')
end
UI.euiSkin.GetThemeColor = nil
P:Refresh()
for id, word in pairs(words) do
    assert(pixel.cells[id]:IsShown() and pixel.cells[id].label.text == word and pixels(pixel.cells[id].glyph), 'pixel ' .. id .. ' cell')
end
assert(pixels(pixel.chips[1].keyGlyph) and pixel.chips[1].x.glyph.atlas == 'uitools-icon-close', 'pixel chip glyphs')
assert(pixel.add.plus and pixel.add.plus.text == '+' and not pixel.add.smooth, 'the dashed plus')
assert(pixel.rankThis == nil and pixel.rankHighest == nil, 'no Rank row on retro either')
P:SetMode('click')
assert(pixel.chips[2].ring.state == 'hostile' and pixel.well.ring.state == 'hostile', 'retro circle follows the scope')
pixel.friendly:Click()
assert(spell.bindings[2] == 'HOVER:ANY:BUTTON3' and pixel.chips[2].ring.state == 'both' and pixel.well.ring.state == 'both',
    'retro toggles re-save the picked click-cast')
pixel.cells.rank:Click(); assert(spell.highestRank and pixel.cells.rank.on, 'retro Highest rank cell')
pixel.cells.rank:Click()
for _, mode in ipairs({ 'key', 'click', 'pad' }) do
    P:SetMode(mode); P:Refresh(); P:Listen(spell.bindings[1]); P:Refresh(); P:StopListening()
    P:Listen(nil); P:Refresh(); P:StopListening()
end
combat = true; P:Refresh(); combat = false; P:Refresh()
local before = #created
for _ = 1, 100 do
    for _, mode in ipairs({ 'key', 'click', 'pad' }) do
        P:SetMode(mode); P:Refresh(); P:Listen(spell.bindings[1]); P:Refresh(); P:StopListening()
    end
end
assert(#created == before, 'retro face: refresh made ' .. (#created - before) .. ' new frames')
retro = nil; P:Refresh()
assert(view.face == face and face.root:IsShown() and not pixel.root:IsShown(), 'retro off: the smooth face again')
for _ = 1, 100 do
    for _, mode in ipairs({ 'key', 'click', 'pad' }) do
        P:SetMode(mode); P:Refresh(); P:Listen(spell.bindings[1]); P:Refresh(); P:StopListening()
    end
end
assert(#created == before, 'smooth face: refresh made ' .. (#created - before) .. ' new frames')
calls = {}
cells.remove:Click()
assert(last('Confirm') and last('DeleteEntry') and not P.frame:IsShown(), 'Remove cell: panel:RemoveTile()')
print('PASS look A: toolbar cells, no Rank row, scope toggles and circle on a picked click-cast, smooth and retro glyphs, no new frames')
