-- The binding panel: one click on a tile opens it, in Binder and Panel mode.
-- This file is the engine (shell, capture, actions, state). The look is a
-- view: BindPanelA..D.lua each register one, picked with the A B C D switch
-- above the panel until the user keeps one (docs/BIND-PANEL.md).
local _, private = ...
local BindCards = _G.BindCards or private
local UI = BindCards and BindCards.UI
if not UI or not UI.Kit then return end
local K, Model = UI.Kit, BindCards.BindPanelModel
local C, Call = K.C, K.Call

UI.BindPanelViews = UI.BindPanelViews or {}
local STYLES = { "A", "B", "C", "D" }
local P = { views = {} }
UI.BindPanel = P

local function Settings()
    BindCardsDB = BindCardsDB or {}
    BindCardsDB.settings = BindCardsDB.settings or {}
    return BindCardsDB.settings
end

local function Style()
    local style = Settings().bindPanelStyle
    for _, letter in ipairs(STYLES) do
        if letter == style and UI.BindPanelViews[letter] then return letter end
    end
    for _, letter in ipairs(STYLES) do
        if UI.BindPanelViews[letter] then return letter end
    end
end

local function IsSpell(entry) return entry and (entry.kind == "spell" or entry.type == "spell") end
local function IsMacro(entry) return entry and (entry.kind == "macro" or entry.type == "macro") end

-- Shell ----------------------------------------------------------------------
function P:Create()
    if self.frame then return self.frame end
    local f = CreateFrame("Frame", "BindCardsBindPanel", UIParent, "BackdropTemplate")
    self.frame, UI.bindPanelFrame = f, f
    f:SetFrameStrata("DIALOG")
    f:SetFrameLevel(700)
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetSize(320, 300)
    f.bindCardsLegacyRole = "cover"
    K.Skin(f, C.window, C.blueSoft)
    f:Hide()
    if UISpecialFrames then table.insert(UISpecialFrames, "BindCardsBindPanel") end

    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self)
        if K.InCombat() or P.listen then return end
        self:StartMoving()
    end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local x, y = self:GetCenter()
        local px, py = UIParent:GetCenter()
        if x and y and px and py and not (issecretvalue and
            (issecretvalue(x) or issecretvalue(y) or issecretvalue(px) or issecretvalue(py))) then
            local settings = Settings()
            settings.bindPanelX, settings.bindPanelY = x - px, y - py
        end
    end)

    f.body = CreateFrame("Frame", nil, f)
    f.body:SetAllPoints(f)

    f.close = K.IconButton(f, "×", 22)
    f.close:SetPoint("TOPRIGHT", -4, -4)
    f.close:SetFrameLevel(f:GetFrameLevel() + 40)
    f.close:SetScript("OnClick", function() P:Close() end)

    -- A B C D: which look, while the user compares them. Goes when one stays.
    f.switcher = CreateFrame("Frame", nil, f)
    f.switcher:SetSize(#STYLES * 30, 22)
    f.switcher:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", 0, 4)
    f.switcher.buttons = {}
    for index, letter in ipairs(STYLES) do
        local b = K.Button(f.switcher, letter, 28, 20)
        b:SetPoint("LEFT", (index - 1) * 30, 0)
        b:SetScript("OnClick", function() P:SetStyle(letter) end)
        b:HookScript("OnLeave", function() P:PaintSwitcher() end)
        f.switcher.buttons[letter] = b
    end

    -- Mouse capture: a clear button over the view's listening area.
    local catcher = CreateFrame("Button", nil, f)
    catcher:RegisterForClicks("AnyDown")
    catcher:EnableMouseWheel(true)
    catcher:SetFrameLevel(f:GetFrameLevel() + 30)
    catcher:Hide()
    catcher:SetScript("OnClick", function(_, button) P:CaptureMouse(button) end)
    catcher:SetScript("OnMouseWheel", function(_, delta) P:CaptureWheel(delta) end)
    f.catcher = catcher

    f:EnableKeyboard(false)
    f:SetScript("OnKeyDown", function(_, raw) P:CaptureKey(raw) end)
    if f.EnableGamePadButton then
        f:SetScript("OnGamePadButtonDown", function(_, button) P:CapturePad(button, true) end)
        f:SetScript("OnGamePadButtonUp", function(_, button) P:CapturePad(button, false) end)
    end
    f:SetScript("OnHide", function()
        P:StopListening(true)
        P.card, P.entry, P.tile = nil, nil, nil
    end)
    f:RegisterEvent("MODIFIER_STATE_CHANGED")
    f:RegisterEvent("PLAYER_REGEN_DISABLED")
    f:RegisterEvent("PLAYER_REGEN_ENABLED")
    f:SetScript("OnEvent", function(_, event)
        if not f:IsShown() then return end
        if event == "PLAYER_REGEN_DISABLED" then P:StopListening(true) end
        if event == "MODIFIER_STATE_CHANGED" and not P.listen then return end
        P:Refresh()
    end)
    return f
end

function P:PaintSwitcher()
    if not self.frame then return end
    local current = Style()
    for letter, b in pairs(self.frame.switcher.buttons) do
        local on = letter == current
        K.Skin(b, on and C.blueSoft or C.raised, on and C.amber or C.faint)
        K.SetButtonEnabled(b, UI.BindPanelViews[letter] ~= nil)
    end
end

function P:SetStyle(letter)
    if not UI.BindPanelViews[letter] then return end
    Settings().bindPanelStyle = letter
    self:StopListening(true)
    self:Place()
    self:Refresh()
end

-- One root frame per look; only the current one shows.
function P:View()
    local letter = Style()
    if not letter then return nil end
    local view = self.views[letter]
    if not view then
        local spec = UI.BindPanelViews[letter]
        view = setmetatable({ letter = letter, panel = self }, { __index = spec })
        view.root = CreateFrame("Frame", nil, self.frame.body)
        view.root:SetAllPoints(self.frame.body)
        view:Build(self, view.root)
        self.views[letter] = view
    end
    for other, v in pairs(self.views) do v.root:SetShown(other == letter) end
    return view
end

-- Where it opens: next to the tile for a popover look, else where the user
-- last left it (next to the tile the first time).
function P:Place()
    local f, view = self.frame, self:View()
    if not f or not view then return end
    local settings = Settings()
    f:SetScale(tonumber(settings.uiScale) or 1)
    f:ClearAllPoints()
    local tile = self.tile
    local besideTile = tile and tile.IsVisible and tile:IsVisible() and
        (view.anchor == "tile" or type(settings.bindPanelX) ~= "number")
    if besideTile then
        local right = tile:GetRight()
        local roomRight = nil
        if right and not (issecretvalue and issecretvalue(right)) then
            local rightOnScreen = right * tile:GetEffectiveScale() / UIParent:GetEffectiveScale()
            roomRight = rightOnScreen + ((view.width or 340) + 24) * f:GetScale() < UIParent:GetWidth()
        end
        if roomRight ~= false then
            f:SetPoint("LEFT", tile, "RIGHT", 14, 0)
        else
            f:SetPoint("RIGHT", tile, "LEFT", -14, 0)
        end
        f.sideOfTile = roomRight ~= false and "right" or "left"
    else
        f:SetPoint("CENTER", UIParent, "CENTER", settings.bindPanelX or 280, settings.bindPanelY or -20)
        f.sideOfTile = nil
    end
end

-- Open / close -----------------------------------------------------------------
function UI:OpenBindPanel(card, entry, tile)
    return P:Open(card, entry, tile)
end

function UI:RefreshBindPanel()
    if P.frame and P.frame:IsShown() then P:Refresh() end
end

function UI:CloseBindPanel()
    P:Close()
end

function P:Open(card, entry, tile)
    if not card or not entry then return end
    self:Create()
    if UI.frame and not self.followsWindow then
        self.followsWindow = true
        UI.frame:HookScript("OnHide", function() P:Close() end)
    end
    local same = self.frame:IsShown() and self.entry and K.EntryID(self.entry) == K.EntryID(entry)
    self:StopListening(true)
    self.card, self.entry, self.tile = card, entry, tile
    if not same then
        local _, byKind = Model.List(BindCards, entry)
        self.mode = Model.OpeningMode(BindCards, entry)
        local click = byKind.click[1]
        self.friendly, self.hostile = Model.ScopeFlags(click and click.scope or "HELP")
        local pad = byKind.pad[1]
        self.bar = (pad and pad.bar) or self.bar or 1
    end
    if not self:View() then return end
    self:Place()
    self.frame:Show()
    self.frame:Raise()
    self:PaintSwitcher()
    -- Nothing bound yet: it opens listening.
    if not same and #(entry.bindings or {}) == 0 and not K.InCombat() then
        self:Listen(nil)
    else
        self:Refresh()
    end
end

function P:Close()
    if self.frame then self.frame:Hide() end
end

-- The entry as saved now (a refresh can rebuild tables); gone = close.
function P:Resolve()
    local id = K.EntryID(self.entry)
    for _, entry in ipairs(K.Entries(self.card)) do
        if K.EntryID(entry) == id then self.entry = entry; return entry end
    end
    if UI.GetSelectedCard then
        for _, entry in ipairs(K.Entries(UI:GetSelectedCard())) do
            if K.EntryID(entry) == id then self.entry = entry; return entry end
        end
    end
end

-- State: everything a view draws -------------------------------------------
function P:State()
    local entry = self.entry
    local all, byKind = Model.List(BindCards, entry)
    local name, icon = Call("GetTileDisplay", entry)
    local listen = self.listen
    local state = {
        card = self.card, entry = entry,
        name = name or K.EntryLabel(entry), label = K.EntryLabel(entry), icon = K.EntryIcon(entry),
        rank = K.SpellRankText(entry),
        isSpell = IsSpell(entry), isMacro = IsMacro(entry),
        highestRank = entry.highestRank and true or false,
        manualIcon = entry.manualIcon and true or false,
        macroAction = IsSpell(entry) and "make" or (IsMacro(entry) and "edit") or nil,
        locked = K.InCombat() and true or false,
        mode = self.mode or "key",
        friendly = self.friendly and true or false, hostile = self.hostile and true or false,
        scope = Call("GetHoverScope", self.friendly, self.hostile),
        bar = self.bar or 1,
        bindings = all, byKind = byKind, count = #all, max = Model.MAX,
        canAdd = #all < Model.MAX,
        side = self.frame and self.frame.sideOfTile,
    }
    if listen then
        state.listening = {
            target = listen.target,
            mods = {
                SHIFT = IsShiftKeyDown and IsShiftKeyDown() and true or false,
                CTRL = IsControlKeyDown and IsControlKeyDown() and true or false,
                ALT = IsAltKeyDown and IsAltKeyDown() and true or false,
            },
            padLT = listen.held and listen.held.PADLTRIGGER or false,
            padRT = listen.held and listen.held.PADRTRIGGER or false,
        }
        for _, info in ipairs(all) do
            if info.key == listen.target then state.listening.targetInfo = info end
        end
    end
    if state.mode == "click" then
        local clicks = {}
        for _, click in ipairs(Call("GetNativeActionClicks") or {}) do clicks[#clicks + 1] = K.ReadableClick(click) end
        state.nativeClicks = clicks
    end
    return state
end

function P:Refresh()
    local f = self.frame
    if not f or not f:IsShown() then return end
    if not self:Resolve() then return self:Close() end
    local view = self:View()
    if not view then return end
    self.catcherRegion = nil
    local width, height = view:Refresh(self:State())
    f:SetSize(width or view.width or 340, height or view.height or 300)
    local catcher = f.catcher
    catcher:ClearAllPoints()
    if self.listen then
        local region = self.catcherRegion or f
        catcher:SetPoint("TOPLEFT", region, "TOPLEFT")
        catcher:SetPoint("BOTTOMRIGHT", region, "BOTTOMRIGHT")
        catcher:Show()
    else
        catcher:Hide()
    end
    self:PaintSwitcher()
end

-- Views call this from Refresh while listening: clicks and the wheel there bind.
function P:SetCatcherRegion(region)
    self.catcherRegion = region
end

-- Actions (views call these) ---------------------------------------------------
function P:SetMode(mode)
    if mode ~= "key" and mode ~= "click" and mode ~= "pad" then return end
    local listening = self.listen ~= nil
    local target = self.listen and self.listen.target
    self:StopListening(true)
    self.mode = mode
    if mode == "click" and not self.friendly and not self.hostile then self.friendly = true end
    if listening then self:Listen(target) else self:Refresh() end
end

-- Click-cast scope: Friendly and Hostile toggle; never both off.
function P:ToggleScope(which)
    if which == "friendly" then
        if self.friendly and not self.hostile then return end
        self.friendly = not self.friendly
    elseif which == "hostile" then
        if self.hostile and not self.friendly then return end
        self.hostile = not self.hostile
    end
    self:Refresh()
end

function P:SetScope(friendly, hostile)
    if not friendly and not hostile then return end
    self.friendly, self.hostile = friendly and true or false, hostile and true or false
    self:Refresh()
end

function P:SetBar(bar)
    if bar ~= 1 and bar ~= 2 and bar ~= 3 then return end
    self.bar = bar
    self:Refresh()
end

-- Listen for the next key: target = a saved key to replace, nil = add one.
function P:Listen(target)
    if K.InCombat() then return UI:SetStatus("Bindings are locked during combat.", "warning") end
    local f = self.frame
    if not f or not self.entry then return end
    if not target and #(self.entry.bindings or {}) >= Model.MAX then
        return UI:SetStatus("A tile can have up to 8 bindings.", "warning")
    end
    if UI.SetQuickBind and UI.quickBind then UI:SetQuickBind(false) end
    self.listen = { target = target, held = {} }
    f:EnableKeyboard(true)
    K.SetKeyPropagation(f, false)
    if f.EnableGamePadButton then f:EnableGamePadButton(self.mode == "pad") end
    self:Refresh()
end

function P:StopListening(quiet)
    local f = self.frame
    if not self.listen then return end
    self.listen = nil
    if f then
        if not K.InCombat() then pcall(f.EnableKeyboard, f, false) end
        K.SetKeyPropagation(f, true)
        if f.EnableGamePadButton and not K.InCombat() then pcall(f.EnableGamePadButton, f, false) end
        f.catcher:Hide()
    end
    if not quiet then self:Refresh() end
end

function P:Commit(raw)
    local listen = self.listen
    if not listen or not raw then return end
    local key = raw
    if self.mode == "click" then
        local scope = Call("GetHoverScope", self.friendly, self.hostile)
        if not scope then return end
        key = Call("MakeHoverBinding", scope, raw)
        if not key then return UI:SetStatus("That click is not supported.", "warning") end
    end
    self:StopListening(true)
    UI:BindEntryKey(self.card, self.entry, key, listen.target)
    self:Refresh()
end

function P:Remove(key)
    if self.listen and self.listen.target == key then self:StopListening(true) end
    UI:RemoveEntryKey(self.card, self.entry, key)
    self:Refresh()
end

function P:ToggleRank()
    local entry = self.entry
    if not IsSpell(entry) then return end
    K.Mutate("Spell rank mode updated", function()
        local result, message = Call("SetTileHighestRank", K.EntryID(entry), not entry.highestRank)
        return result ~= nil and result ~= false, message
    end)
    self:Refresh()
end

function P:Macro(anchor)
    local card, entry = self.card, self.entry
    if IsSpell(entry) then UI:ShowSpellMacroDialog(card, entry, anchor)
    elseif IsMacro(entry) then UI:ShowMacroDialog(card, entry, nil, anchor) end
end

function P:Icon()
    UI:EditEntryIcon(self.entry)
end

function P:RemoveTile()
    local card, entry = self.card, self.entry
    UI:Confirm("Remove " .. K.EntryLabel(entry) .. "?", "This removes the tile and its bindings.", function()
        UI:DeleteEntry(card, entry)
        P:Close()
    end)
end

-- Capture ----------------------------------------------------------------------
function P:Cancel()
    -- Keep Escape from reaching other windows: stop on the next frame.
    if C_Timer and C_Timer.After then
        C_Timer.After(0, function() P:StopListening() end)
    else
        self:StopListening()
    end
end

function P:CaptureKey(raw)
    if not self.listen then return end
    if K.InCombat() then return self:StopListening() end
    if type(raw) == "string" and raw:match("^PAD") then return end
    if raw == "ESCAPE" then
        K.SetKeyPropagation(self.frame, false)
        return self:Cancel()
    end
    if (raw == "BACKSPACE" or raw == "DELETE") and self.listen.target then
        local target = self.listen.target
        self:StopListening(true)
        return self:Remove(target)
    end
    if self.mode == "pad" then return end
    local key = K.CapturedKey(raw)
    if not key then return self:Refresh() end -- a modifier alone: light it
    self:Commit(key)
end

function P:CaptureMouse(button)
    if not self.listen then return end
    local modified = (IsShiftKeyDown and IsShiftKeyDown()) or (IsControlKeyDown and IsControlKeyDown()) or
        (IsAltKeyDown and IsAltKeyDown())
    if self.mode == "click" then return self:Commit(K.MouseKey(button, true)) end
    -- Plain right click cancels (it cannot be a key off unit frames).
    if button == "RightButton" and not modified then return self:StopListening() end
    if self.mode == "pad" then return end
    self:Commit(K.MouseKey(button, false))
end

function P:CaptureWheel(delta)
    if not self.listen or self.mode == "pad" then return end
    self:Commit(K.CapturedKey(delta > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN"))
end

function P:CapturePad(button, down)
    local listen = self.listen
    if not listen or self.mode ~= "pad" then return end
    if not down then listen.held[button] = nil; return end
    if K.InCombat() then return self:StopListening() end
    listen.held[button] = true
    if button == "PADLTRIGGER" or button == "PADRTRIGGER" then return self:Refresh() end
    local key = Call("MakeGamepadShortcut", button, listen.held.PADLTRIGGER, listen.held.PADRTRIGGER, self.bar or 1)
    if key then self:Commit(key) end
end

function P:IsListening()
    return self.listen ~= nil and self.frame ~= nil and self.frame:IsShown()
end
