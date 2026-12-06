-- Binding panel, look B · Scene: the binding is drawn as a small picture.
-- A sliding three-icon switch picks the kind; the stage shows key caps over a
-- keyboard, a mouse over two unit frames (the scope toggles), or a pad with a
-- Bar segment. Chips under the stage hold every binding; upkeep rows below.
-- Everything is drawn from colour textures (docs/BIND-PANEL.md).
local _, private = ...
local BindCards = _G.BindCards or private
local UI = BindCards and BindCards.UI
if not UI or not UI.Kit or not UI.BindPanelViews then return end
local K = UI.Kit
local C = K.C

local WIDTH, MARGIN = 392, 16
local STAGE_W = WIDTH - MARGIN * 2
local HEADER_H, TOP_H, SCENE_H = 58, 46, 160
local DEVICE_H = SCENE_H - 6
local CHIP_H, CHIP_PITCH = 24, 28
local ROW_H = 28
local SEG_W, PILL_H = 48, 34

local BLACK = { 0, 0, 0, 1 }
local WHITE = { 1, 1, 1, 1 }
local GOLD = { 0.95, 0.80, 0.42, 1 }
local PADBLUE = { 0.45, 0.66, 0.95, 1 }
local INK = { 0.02, 0.06, 0.05, 1 }

local MODES = { "key", "click", "pad" }
local MODE_INDEX = { key = 1, click = 2, pad = 3 }
local MODE_NAMES = { key = "Key", click = "Click-cast", pad = "Gamepad" }
local HINTS = { key = "Press a key", click = "Click a button", pad = "Hold LT/RT, press a button" }
local MOD_ORDER = { "SHIFT", "CTRL", "ALT" }
local MOD_NAMES = { SHIFT = "Shift", CTRL = "Ctrl", ALT = "Alt" }
local MOUSE_BASES = { BUTTON1 = true, BUTTON2 = true, BUTTON3 = true, BUTTON4 = true, BUTTON5 = true,
    MOUSEWHEELUP = true, MOUSEWHEELDOWN = true }

local function ModeColor(mode)
    if mode == "click" then return C.hoverFriendly end
    if mode == "pad" then return PADBLUE end
    return GOLD
end

local function ScopeColor(scope)
    if scope == "HARM" then return C.hoverHostile end
    if scope == "ANY" then return C.amber end
    return C.hoverFriendly
end

-- Drawing helpers --------------------------------------------------------------
local Fill = K.ThemeSolid

local function Ink(text, color, alpha)
    text:SetTextColor(color[1], color[2], color[3], alpha or 1)
end

-- A lighter shade of a colour, for text on dark.
local function InkLight(text, color)
    text:SetTextColor(color[1] + (1 - color[1]) * 0.35, color[2] + (1 - color[2]) * 0.35,
        color[3] + (1 - color[3]) * 0.35, 1)
end

local function Tex(parent, layer, sub)
    return parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
end

local function Rect(parent, x, y, w, h, layer, sub)
    local t = Tex(parent, layer, sub)
    t:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    t:SetSize(w, h)
    return t
end

local function Label(parent, size, color, justify)
    local text = K.Font(parent, size, color or C.text, "")
    text:SetJustifyH(justify or "CENTER")
    if text.SetWordWrap then text:SetWordWrap(false) end
    return text
end

-- A flat box on any frame: dark base, colour tint, 1 px edges that stop short
-- of the corners (a softened corner).
local function Box(f)
    f.bg = Tex(f, "BACKGROUND", 0)
    f.bg:SetPoint("TOPLEFT", 1, -1); f.bg:SetPoint("BOTTOMRIGHT", -1, 1)
    f.tint = Tex(f, "BACKGROUND", 1)
    f.tint:SetPoint("TOPLEFT", 1, -1); f.tint:SetPoint("BOTTOMRIGHT", -1, 1)
    f.edges = {}
    local top = Tex(f, "BORDER"); top:SetPoint("TOPLEFT", 1, 0); top:SetPoint("TOPRIGHT", -1, 0); top:SetHeight(1)
    local bottom = Tex(f, "BORDER"); bottom:SetPoint("BOTTOMLEFT", 1, 0); bottom:SetPoint("BOTTOMRIGHT", -1, 0); bottom:SetHeight(1)
    local left = Tex(f, "BORDER"); left:SetPoint("TOPLEFT", 0, -1); left:SetPoint("BOTTOMLEFT", 0, 1); left:SetWidth(1)
    local right = Tex(f, "BORDER"); right:SetPoint("TOPRIGHT", 0, -1); right:SetPoint("BOTTOMRIGHT", 0, 1); right:SetWidth(1)
    f.edges[1], f.edges[2], f.edges[3], f.edges[4] = top, bottom, left, right
    return f
end

-- Dashed edges for a box of a fixed size (the "off" look).
local function AddDashes(f, w, h)
    f.dashes = {}
    local dash, gap = 5, 3
    local x = 2
    while x + dash <= w - 2 do
        f.dashes[#f.dashes + 1] = Rect(f, x, 0, dash, 1, "BORDER")
        f.dashes[#f.dashes + 1] = Rect(f, x, h - 1, dash, 1, "BORDER")
        x = x + dash + gap
    end
    local y = 2
    while y + dash <= h - 2 do
        f.dashes[#f.dashes + 1] = Rect(f, 0, y, 1, dash, "BORDER")
        f.dashes[#f.dashes + 1] = Rect(f, w - 1, y, 1, dash, "BORDER")
        y = y + dash + gap
    end
    for _, t in ipairs(f.dashes) do t:Hide() end
end

local function SetDashed(f, dashed)
    if not f.dashes or f.dashed == dashed then return end
    f.dashed = dashed
    for _, t in ipairs(f.edges) do t:SetShown(not dashed) end
    for _, t in ipairs(f.dashes) do t:SetShown(dashed) end
end

local function BoxPaint(f, baseAlpha, tint, tintAlpha, edge, edgeAlpha)
    Fill(f.bg, BLACK, baseAlpha or 0.4)
    if tint then
        Fill(f.tint, tint, tintAlpha or 0.2)
        f.tint:Show()
    else
        f.tint:Hide()
    end
    for _, t in ipairs(f.edges) do Fill(t, edge, edgeAlpha or 1) end
    if f.dashes then
        for _, t in ipairs(f.dashes) do Fill(t, edge, edgeAlpha or 1) end
    end
end

local function BoxFrame(parent, w, h)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(w, h)
    return Box(f)
end

local function BoxButton(parent, w, h)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    Box(b)
    local hover = Tex(b, "HIGHLIGHT")
    hover:SetPoint("TOPLEFT", 1, -1); hover:SetPoint("BOTTOMRIGHT", -1, 1)
    hover:SetColorTexture(1, 1, 1, 0.06)
    return b
end

local function Tip(button, text)
    button.tip = text
    button:HookScript("OnEnter", function(self)
        if not self.tip or not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(self.tip)
        GameTooltip:Show()
    end)
    button:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
end

-- A soft pulse over a device while it listens.
local function AddPulse(f)
    f.pulse = Tex(f, "ARTWORK", -1)
    f.pulse:SetPoint("TOPLEFT", 1, -1); f.pulse:SetPoint("BOTTOMRIGHT", -1, 1)
    f.pulse:Hide()
    if f.pulse.CreateAnimationGroup then
        local group = f.pulse:CreateAnimationGroup()
        local alpha = group and group.CreateAnimation and group:CreateAnimation("Alpha")
        if alpha and alpha.SetFromAlpha then
            alpha:SetFromAlpha(0.25); alpha:SetToAlpha(1); alpha:SetDuration(0.7)
            if alpha.SetSmoothing then alpha:SetSmoothing("IN_OUT") end
            group:SetLooping("BOUNCE")
            f.pulseGroup = group
        end
    end
end

local function SetPulse(f, on, color)
    if on then
        Fill(f.pulse, color, 0.16)
        f.pulse:Show()
        if f.pulseGroup and not f.pulseGroup:IsPlaying() then f.pulseGroup:Play() end
    else
        if f.pulseGroup then f.pulseGroup:Stop() end
        f.pulse:Hide()
    end
end

-- A device: the clickable picture of the binding.
local function PaintDevice(dev, listening, color, bound)
    if listening then
        BoxPaint(dev, 0.45, color, 0.10, color, 1)
    else
        BoxPaint(dev, 0.38, nil, nil, C.muted, bound and 0.55 or 0.35)
    end
    SetPulse(dev, listening, color)
end

-- Pill glyphs ------------------------------------------------------------------
local function Glyph(button, kind)
    local g = CreateFrame("Frame", nil, button)
    g:SetSize(22, 22)
    g:SetPoint("CENTER")
    g.parts = {}
    local function P(x, y, w, h) g.parts[#g.parts + 1] = Rect(g, x, y, w, h) end
    if kind == "key" then
        P(1, 5, 20, 1); P(1, 16, 20, 1); P(1, 6, 1, 10); P(20, 6, 1, 10)
        P(4, 8, 2, 2); P(8, 8, 2, 2); P(12, 8, 2, 2); P(16, 8, 2, 2)
        P(6, 12, 10, 2)
    elseif kind == "click" then
        P(1, 3, 15, 1); P(1, 11, 15, 1); P(1, 4, 1, 7); P(15, 4, 1, 7)
        P(3, 7, 8, 2)
        g.reticle = Tex(g, "OVERLAY")
        g.reticle:SetTexture(K.HOVER_TEXTURE)
        g.reticle:SetSize(13, 13)
        g.reticle:SetPoint("TOPLEFT", g, "TOPLEFT", 9, -9)
    else
        P(3, 6, 16, 1); P(2, 7, 1, 11); P(19, 7, 1, 11)
        P(7, 14, 8, 1); P(7, 15, 1, 3); P(14, 15, 1, 3)
        P(3, 18, 4, 1); P(15, 18, 4, 1)
        P(6, 9, 1, 3); P(5, 10, 3, 1)
        P(15, 9, 2, 2)
    end
    return g
end

local function PaintGlyph(g, color, alpha)
    for _, t in ipairs(g.parts) do Fill(t, color, alpha) end
    if g.reticle then g.reticle:SetVertexColor(color[1], color[2], color[3], alpha or 1) end
end

-- Mouse picture ------------------------------------------------------------------
local function Mouse(parent)
    local m = BoxFrame(parent, 64, 92)
    m.lines = { Rect(m, 1, 38, 62, 1), Rect(m, 32, 1, 1, 9), Rect(m, 32, 31, 1, 7) }
    m.left = Rect(m, 1, 1, 31, 37, "ARTWORK", -2)
    m.right = Rect(m, 33, 1, 30, 37, "ARTWORK", -2)
    m.wheel = BoxFrame(m, 12, 20)
    m.wheel:SetPoint("TOPLEFT", m, "TOPLEFT", 26, -10)
    m.wheelUp = Rect(m.wheel, 1, 1, 10, 9)
    m.wheelDown = Rect(m.wheel, 1, 10, 10, 9)
    m.side5 = Rect(m, -4, 42, 4, 13)
    m.side4 = Rect(m, -4, 58, 4, 13)
    return m
end

local function PaintMouse(m, base, bright)
    local line = bright and 0.85 or 0.5
    BoxPaint(m, 0.35, nil, nil, C.muted, line)
    for _, t in ipairs(m.lines) do Fill(t, C.muted, line) end
    Fill(m.left, GOLD, 0.9); m.left:SetShown(base == "BUTTON1")
    Fill(m.right, GOLD, 0.9); m.right:SetShown(base == "BUTTON2")
    local wheel = base == "BUTTON3" or base == "MOUSEWHEELUP" or base == "MOUSEWHEELDOWN"
    BoxPaint(m.wheel, 0.5, nil, nil, wheel and GOLD or C.muted, wheel and 1 or line)
    Fill(m.wheelUp, GOLD, 1); m.wheelUp:SetShown(base == "BUTTON3" or base == "MOUSEWHEELUP")
    Fill(m.wheelDown, GOLD, 1); m.wheelDown:SetShown(base == "BUTTON3" or base == "MOUSEWHEELDOWN")
    if base == "BUTTON4" then Fill(m.side4, GOLD, 1) else Fill(m.side4, C.muted, line * 0.7) end
    if base == "BUTTON5" then Fill(m.side5, GOLD, 1) else Fill(m.side5, C.muted, line * 0.7) end
end

-- Keyboard silhouette --------------------------------------------------------------
local KEY_ROWS = {
    { { "ESCAPE", 1 }, { false, 1 }, { "F1", 1 }, { "F2", 1 }, { "F3", 1 }, { "F4", 1 }, { "F5", 1 }, { "F6", 1 },
        { "F7", 1 }, { "F8", 1 }, { "F9", 1 }, { "F10", 1 }, { "F11", 1 }, { "F12", 1 }, { false, 1 } },
    { { "`", 1 }, { "1", 1 }, { "2", 1 }, { "3", 1 }, { "4", 1 }, { "5", 1 }, { "6", 1 }, { "7", 1 }, { "8", 1 },
        { "9", 1 }, { "0", 1 }, { "-", 1 }, { "=", 1 }, { "BACKSPACE", 2 } },
    { { "TAB", 1.5 }, { "Q", 1 }, { "W", 1 }, { "E", 1 }, { "R", 1 }, { "T", 1 }, { "Y", 1 }, { "U", 1 }, { "I", 1 },
        { "O", 1 }, { "P", 1 }, { "[", 1 }, { "]", 1 }, { "\\", 1.5 } },
    { { "CAPSLOCK", 1.75 }, { "A", 1 }, { "S", 1 }, { "D", 1 }, { "F", 1 }, { "G", 1 }, { "H", 1 }, { "J", 1 },
        { "K", 1 }, { "L", 1 }, { ";", 1 }, { "'", 1 }, { "ENTER", 2.25 } },
    { { "SHIFT", 2.25 }, { "Z", 1 }, { "X", 1 }, { "C", 1 }, { "V", 1 }, { "B", 1 }, { "N", 1 }, { "M", 1 },
        { ",", 1 }, { ".", 1 }, { "/", 1 }, { "SHIFT", 2.75 } },
    { { "CTRL", 1.5 }, { false, 1 }, { "ALT", 1.5 }, { "SPACE", 7 }, { "ALT", 1.5 }, { false, 1 }, { "CTRL", 1.5 } },
}
local KEY_UNIT, KEY_GAP, KEY_HEIGHT, KEY_PITCH = 14, 2, 9, 11

local function Keyboard(parent)
    local board = CreateFrame("Frame", nil, parent)
    board:SetSize(15 * KEY_UNIT - KEY_GAP, #KEY_ROWS * KEY_PITCH - KEY_GAP)
    board.keys, board.lit = {}, {}
    for rowIndex, row in ipairs(KEY_ROWS) do
        local x = 0
        for _, key in ipairs(row) do
            local token, units = key[1], key[2]
            if token then
                local t = Rect(board, math.floor(x * KEY_UNIT + 0.5), (rowIndex - 1) * KEY_PITCH,
                    math.floor(units * KEY_UNIT + 0.5) - KEY_GAP, KEY_HEIGHT)
                Fill(t, C.muted, 0.22)
                board.keys[token] = board.keys[token] or {}
                table.insert(board.keys[token], t)
            end
            x = x + units
        end
    end
    return board
end

-- Only the keys that change are repainted.
local function PaintKeyboard(board, mods, base)
    for _, t in ipairs(board.lit) do Fill(t, C.muted, 0.22) end
    for index = #board.lit, 1, -1 do board.lit[index] = nil end
    local function Light(token)
        for _, t in ipairs(board.keys[token] or {}) do
            Fill(t, GOLD, 1)
            board.lit[#board.lit + 1] = t
        end
    end
    for _, name in ipairs(MOD_ORDER) do
        if mods[name] then Light(name) end
    end
    if base then Light(base) end
end

-- Pad picture ------------------------------------------------------------------
local PAD_SPOTS = {
    PADDUP = { 38, 11 }, PADDDOWN = { 38, 31 }, PADDLEFT = { 28, 21 }, PADDRIGHT = { 48, 21 },
    PAD4 = { 114, 11 }, PAD1 = { 114, 31 }, PAD3 = { 104, 21 }, PAD2 = { 124, 21 },
}

local function Pad(parent)
    local pad = CreateFrame("Frame", nil, parent)
    pad:SetSize(180, 96)
    pad.lt = BoxFrame(pad, 42, 15); pad.lt:SetPoint("TOPLEFT", 22, 0)
    pad.rt = BoxFrame(pad, 42, 15); pad.rt:SetPoint("TOPLEFT", 116, 0)
    pad.lt.text = Label(pad.lt, 10, C.muted); pad.lt.text:SetPoint("CENTER", 0, 1); pad.lt.text:SetText("LT")
    pad.rt.text = Label(pad.rt, 10, C.muted); pad.rt.text:SetPoint("CENTER", 0, 1); pad.rt.text:SetText("RT")
    pad.gripL = BoxFrame(pad, 38, 34); pad.gripL:SetPoint("TOPLEFT", 10, -62)
    pad.gripR = BoxFrame(pad, 38, 34); pad.gripR:SetPoint("TOPLEFT", 132, -62)
    pad.body = BoxFrame(pad, 160, 52); pad.body:SetPoint("TOPLEFT", 10, -14)
    pad.body:SetFrameLevel(pad.gripL:GetFrameLevel() + 1)
    pad.hub = Rect(pad.body, 38, 21, 9, 9)
    pad.marks = { Rect(pad.body, 70, 12, 7, 3), Rect(pad.body, 84, 12, 7, 3) }
    pad.spots = {}
    for token, at in pairs(PAD_SPOTS) do pad.spots[token] = Rect(pad.body, at[1], at[2], 9, 9) end
    return pad
end

local function PaintPad(pad, lt, rt, base, bright)
    local line = bright and 0.8 or 0.5
    BoxPaint(pad.body, 0.55, nil, nil, C.muted, line)
    BoxPaint(pad.gripL, 0.45, nil, nil, C.muted, line * 0.7)
    BoxPaint(pad.gripR, 0.45, nil, nil, C.muted, line * 0.7)
    Fill(pad.hub, C.muted, 0.18)
    for _, t in ipairs(pad.marks) do Fill(t, C.muted, 0.3) end
    for which, on in pairs({ lt = lt, rt = rt }) do
        local trigger = pad[which]
        if on then
            BoxPaint(trigger, 0.3, PADBLUE, 0.85, PADBLUE, 1)
            Ink(trigger.text, INK)
        else
            BoxPaint(trigger, 0.4, nil, nil, C.muted, line)
            Ink(trigger.text, C.muted)
        end
    end
    for token, spot in pairs(pad.spots) do
        if token == base then Fill(spot, GOLD, 1) else Fill(spot, C.muted, 0.38) end
    end
end

-- Selection ----------------------------------------------------------------------
-- The stage shows one binding of the current kind: the chosen chip, the one
-- just added or changed, else the first.
local function PickSelection(view, state)
    local id = K.EntryID(state.entry)
    if view.entryID ~= id then
        view.entryID, view.selectedKey, view.selectedIndex, view.lastCount = id, nil, nil, nil
    end
    local listening = state.listening
    if listening then
        if listening.target then view.selectedKey = listening.target end
        view.lastCount = state.count
        return listening.targetInfo
    end
    local found
    if view.lastCount and state.count > view.lastCount then
        local newest = state.bindings[state.count]
        if newest and newest.kind == state.mode then found = newest end
    end
    if not found then
        for index, info in ipairs(state.bindings) do
            if info.key == view.selectedKey and info.kind == state.mode then found = info; view.selectedIndex = index end
        end
    end
    if not found and view.selectedKey and view.selectedIndex and state.count == view.lastCount then
        local same = state.bindings[view.selectedIndex] -- changed in place
        if same and same.kind == state.mode then found = same end
    end
    found = found or (state.byKind[state.mode] or {})[1]
    view.selectedKey, view.selectedIndex = found and found.key or nil, nil
    if found then
        for index, info in ipairs(state.bindings) do
            if info == found then view.selectedIndex = index end
        end
    end
    view.lastCount = state.count
    return found
end

-- Build --------------------------------------------------------------------------
local function BuildHeader(view, root)
    local iconFrame = BoxFrame(root, 38, 38)
    iconFrame:SetPoint("TOPLEFT", MARGIN, -12)
    view.iconFrame = iconFrame
    view.icon = Tex(iconFrame, "ARTWORK")
    view.icon:SetPoint("TOPLEFT", 1, -1); view.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    view.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    view.name = Label(root, 18, C.text, "LEFT")
    view.name:SetWidth(WIDTH - MARGIN - 38 - 12 - 36)
    view.rank = Label(root, 11, C.muted, "LEFT")
end

local function BuildPill(view, panel, stage)
    local pill = BoxFrame(stage, SEG_W * 3 + 6, PILL_H)
    pill:SetPoint("TOPLEFT", 12, -8)
    view.pill = pill
    local knob = BoxFrame(pill, SEG_W, PILL_H - 6)
    knob:SetPoint("LEFT", pill, "LEFT", 3, 0)
    knob.shine = Tex(knob, "ARTWORK")
    knob.shine:SetPoint("TOPLEFT", 2, -1); knob.shine:SetPoint("TOPRIGHT", -2, -1); knob.shine:SetHeight(1)
    knob.shine:SetColorTexture(1, 1, 1, 0.35)
    view.knob = knob
    view.segments = {}
    for index, mode in ipairs(MODES) do
        local b = CreateFrame("Button", nil, pill)
        b:SetSize(SEG_W, PILL_H - 6)
        b:SetPoint("LEFT", pill, "LEFT", 3 + (index - 1) * SEG_W, 0)
        b:SetFrameLevel(knob:GetFrameLevel() + 2)
        b.glyph = Glyph(b, mode)
        b:SetScript("OnClick", function() panel:SetMode(mode) end)
        Tip(b, MODE_NAMES[mode])
        view.segments[mode] = b
    end
    view.modeName = Label(stage, 16, C.text, "LEFT")
    view.modeName:SetPoint("LEFT", pill, "RIGHT", 12, 0)

    view.cancel = K.Button(stage, "Cancel", 62, 22)
    view.cancel:SetPoint("TOPRIGHT", -12, -14)
    view.cancel:SetScript("OnClick", function() panel:StopListening() end)
    view.esc = Label(stage, 11, C.muted, "RIGHT")
    view.esc:SetPoint("RIGHT", view.cancel, "LEFT", -6, 0)
    view.esc:SetText("Esc")
end

-- The knob glides to its segment; it snaps when nothing can animate it.
local function SlideKnob(view, index)
    local knob = view.knob
    local target = 3 + (index - 1) * SEG_W
    local function Place(x)
        knob.x = x
        knob:ClearAllPoints()
        knob:SetPoint("LEFT", view.pill, "LEFT", x, 0)
    end
    if not knob.x or not view.root:IsVisible() or knob.entry ~= view.entryID then
        knob.entry, knob.target = view.entryID, target
        knob:SetScript("OnUpdate", nil)
        return Place(target)
    end
    if knob.target == target then return end
    knob.target = target
    knob:SetScript("OnUpdate", function(self, elapsed)
        local left = self.target - self.x
        if math.abs(left) < 0.5 then
            Place(self.target)
            self:SetScript("OnUpdate", nil)
        else
            Place(self.x + left * math.min(1, (elapsed or 0.016) * 16))
        end
    end)
end

local function OnDeviceClick(view)
    view.panel:Listen(view.selectedKey)
end

local function BuildKeyDevice(view, scene)
    local dev = BoxButton(scene, STAGE_W - 24, DEVICE_H)
    dev:SetPoint("TOPLEFT", 12, 0)
    AddPulse(dev)
    dev:SetScript("OnClick", function() OnDeviceClick(view) end)
    Tip(dev, "Rebind")
    view.keyDev = dev
    dev.row = CreateFrame("Frame", nil, dev)
    dev.row:SetSize(40, 38)
    dev.row:SetPoint("TOP", 0, -10)
    dev.caps, dev.pluses = {}, {}
    dev.board = Keyboard(dev)
    dev.board:SetPoint("TOP", 0, -60)
    dev.mouse = Mouse(dev)
    dev.mouse:SetScale(0.74)
    dev.mouse:SetPoint("TOP", dev, "TOP", 0, -76)
    dev.caption = Label(dev, 13, C.muted)
    dev.caption:SetPoint("BOTTOM", 0, 8)
end

local function Cap(dev, index)
    local cap = dev.caps[index]
    if not cap then
        cap = BoxFrame(dev.row, 38, 38)
        AddDashes(cap, 38, 38)
        cap.shine = Tex(cap, "ARTWORK")
        cap.shine:SetPoint("TOPLEFT", 2, -1); cap.shine:SetPoint("TOPRIGHT", -2, -1); cap.shine:SetHeight(1)
        cap.text = Label(cap, 17, C.text)
        cap.text:SetPoint("CENTER", 0, 0)
        dev.caps[index] = cap
        local plus = Label(dev.row, 14, C.muted)
        plus:SetText("+")
        dev.pluses[index] = plus
    end
    return cap
end

local function BuildClickDevice(view, panel, scene)
    local dev = BoxButton(scene, 112, DEVICE_H)
    dev:SetPoint("TOPLEFT", 12, 0)
    AddPulse(dev)
    dev:SetScript("OnClick", function() OnDeviceClick(view) end)
    Tip(dev, "Rebind")
    view.clickDev = dev
    dev.pips = {}
    local widths, x = { SHIFT = 32, CTRL = 28, ALT = 24 }, 10
    for _, name in ipairs(MOD_ORDER) do
        local pip = BoxFrame(dev, widths[name], 17)
        pip:SetPoint("TOPLEFT", x, -8)
        pip.text = Label(pip, 10, C.muted)
        pip.text:SetPoint("CENTER", 0, 0)
        pip.text:SetText(MOD_NAMES[name])
        dev.pips[name] = pip
        x = x + widths[name] + 4
    end
    dev.mouse = Mouse(dev)
    dev.mouse:SetPoint("TOP", 2, -32)
    dev.caption = Label(dev, 14, C.text)
    dev.caption:SetPoint("BOTTOM", 0, 8)
    dev.caption:SetWidth(108)

    -- "over"
    local arrow = CreateFrame("Frame", nil, scene)
    arrow:SetSize(30, 30)
    arrow:SetPoint("LEFT", dev, "RIGHT", 8, 0)
    arrow.parts = { Rect(arrow, 1, 7, 22, 2), Rect(arrow, 21, 3, 2, 10), Rect(arrow, 23, 5, 2, 6), Rect(arrow, 25, 7, 2, 2) }
    arrow.text = Label(arrow, 11, C.muted)
    arrow.text:SetPoint("TOP", 0, -17)
    arrow.text:SetText("over")
    view.arrow = arrow

    -- The two unit frames are the scope toggles.
    local unitW = STAGE_W - 12 - 112 - 8 - 30 - 8 - 12
    view.units = {}
    for index, which in ipairs({ "friendly", "hostile" }) do
        local u = BoxButton(scene, unitW, 56)
        AddDashes(u, unitW, 56)
        u:SetPoint("TOPRIGHT", scene, "TOPRIGHT", -12, -(DEVICE_H - 122) / 2 - (index - 1) * 66)
        u.portrait = BoxFrame(u, 34, 34)
        u.portrait:SetPoint("LEFT", 10, 0)
        u.label = Label(u, 14, C.text, "LEFT")
        u.label:SetPoint("TOPLEFT", 53, -12)
        u.label:SetText(which == "friendly" and "Friendly" or "Hostile")
        local barW = unitW - 53 - 32
        u.barEdge = Rect(u, 53, 33, barW, 8)
        u.barBg = Rect(u, 54, 34, barW - 2, 6, "ARTWORK", 1)
        u.barFill = Rect(u, 54, 34, math.floor((barW - 2) * 0.78), 6, "ARTWORK", 2)
        u.tick = {}
        local points = { { 0, 6 }, { 2, 8 }, { 4, 10 }, { 6, 8 }, { 8, 6 }, { 10, 4 }, { 12, 2 } }
        for _, at in ipairs(points) do
            u.tick[#u.tick + 1] = Rect(u, unitW - 25 + at[1], 21 + at[2], 3, 3)
        end
        u:SetScript("OnClick", function() panel:ToggleScope(which) end)
        view.units[which] = u
    end
end

local function BuildPadDevice(view, panel, scene)
    local dev = BoxButton(scene, 206, DEVICE_H)
    dev:SetPoint("TOPLEFT", 12, 0)
    AddPulse(dev)
    dev:SetScript("OnClick", function() OnDeviceClick(view) end)
    Tip(dev, "Rebind")
    view.padDev = dev
    dev.pad = Pad(dev)
    dev.pad:SetPoint("TOP", 0, -14)
    dev.caption = Label(dev, 13, C.text)
    dev.caption:SetPoint("BOTTOM", 0, 9)
    dev.caption:SetWidth(200)

    local bars = CreateFrame("Frame", nil, scene)
    bars:SetSize(STAGE_W - 12 - 206 - 12 - 12, 60)
    bars:SetPoint("LEFT", dev, "RIGHT", 12, 0)
    bars.title = Label(bars, 13, C.muted, "LEFT")
    bars.title:SetPoint("TOPLEFT", 1, 0)
    bars.title:SetText("Bar")
    bars.buttons = {}
    local segW = math.floor((bars:GetWidth() - 8) / 3)
    for index = 1, 3 do
        local b = BoxButton(bars, segW, 28)
        b:SetPoint("TOPLEFT", (index - 1) * (segW + 4), -22)
        b.label = Label(b, 14, C.text)
        b.label:SetPoint("CENTER", 0, 0)
        b.label:SetText(tostring(index))
        b:SetScript("OnClick", function() panel:SetBar(index) end)
        bars.buttons[index] = b
    end
    view.bars = bars
end

local function BuildStrip(view, panel, stage)
    local strip = CreateFrame("Frame", nil, stage)
    strip:SetPoint("BOTTOMLEFT", 0, 0); strip:SetPoint("BOTTOMRIGHT", 0, 0)
    strip:SetHeight(CHIP_PITCH + 12)
    strip.line = K.Divider(strip)
    strip.line:SetPoint("TOPLEFT", 8, 0); strip.line:SetPoint("TOPRIGHT", -8, 0)
    view.strip = strip
    view.chips = {}
    local add = BoxButton(strip, CHIP_H, CHIP_H)
    AddDashes(add, CHIP_H, CHIP_H)
    SetDashed(add, true)
    add.plus = { Rect(add, 7, 11, 10, 2), Rect(add, 11, 7, 2, 10) }
    add:SetScript("OnClick", function() panel:Listen(nil) end)
    Tip(add, "Add")
    view.add = add
    view.full = Label(strip, 12, C.amber, "LEFT")
end

local function Chip(view, index)
    local chip = view.chips[index]
    if chip then return chip end
    local panel = view.panel
    chip = BoxButton(view.strip, 60, CHIP_H)
    chip.dot = Rect(chip, 8, 8, 8, 8)
    chip.text = Label(chip, 12, C.text, "LEFT")
    chip.text:SetPoint("LEFT", 21, 0)
    chip.x = CreateFrame("Button", nil, chip)
    chip.x:SetSize(18, CHIP_H - 2)
    chip.x:SetPoint("RIGHT", -1, 0)
    chip.x.text = Label(chip.x, 14, C.muted)
    chip.x.text:SetPoint("CENTER", 0, 0)
    chip.x.text:SetText("×")
    chip.x:SetScript("OnEnter", function(self) Ink(self.text, C.red) end)
    chip.x:SetScript("OnLeave", function(self) Ink(self.text, C.muted) end)
    Tip(chip.x, "Remove")
    chip.x:SetScript("OnClick", function() if chip.info then panel:Remove(chip.info.key) end end)
    -- A chip shows its binding on the stage, with the scope or bar it was made with.
    chip:SetScript("OnClick", function()
        local info = chip.info
        if not info then return end
        view.selectedKey = info.key
        if panel.listen then panel:StopListening(true) end
        if info.kind == "click" and info.scope then
            panel:SetScope(info.scope == "HELP" or info.scope == "ANY", info.scope == "HARM" or info.scope == "ANY")
        elseif info.kind == "pad" and info.bar then
            panel:SetBar(info.bar)
        end
        panel:SetMode(info.kind)
    end)
    view.chips[index] = chip
    return chip
end

local function BuildUpkeep(view, panel, root)
    local upkeep = CreateFrame("Frame", nil, root)
    upkeep:SetPoint("LEFT", 2, 0); upkeep:SetPoint("RIGHT", -2, 0)
    upkeep.shade = Tex(upkeep, "BACKGROUND")
    upkeep.shade:SetAllPoints()
    upkeep.shade:SetColorTexture(0, 0, 0, 0.28)
    upkeep.line = K.Divider(upkeep)
    upkeep.line:SetPoint("TOPLEFT"); upkeep.line:SetPoint("TOPRIGHT")
    view.upkeep = upkeep
    local function Row(text)
        local row = CreateFrame("Button", nil, upkeep)
        row:SetHeight(ROW_H)
        local hover = Tex(row, "HIGHLIGHT")
        hover:SetAllPoints()
        hover:SetColorTexture(1, 1, 1, 0.05)
        row.label = Label(row, 13, C.text, "LEFT")
        row.label:SetPoint("LEFT", MARGIN - 2, 0)
        row.label:SetText(text)
        row.value = Label(row, 13, C.muted, "RIGHT")
        row.value:SetPoint("RIGHT", -(MARGIN - 2), 0)
        row.line = K.Divider(row)
        row.line:SetPoint("BOTTOMLEFT", 0, 0); row.line:SetPoint("BOTTOMRIGHT", 0, 0)
        return row
    end
    view.rowIcon = Row("Icon")
    view.rowIcon:SetScript("OnClick", function() panel:Icon() end)
    view.rowMacro = Row("Make macro")
    view.rowMacro:SetScript("OnClick", function(self) panel:Macro(self) end)
    view.rowRank = Row("Highest rank")
    view.rowRank:SetScript("OnClick", function() panel:ToggleRank() end)
    local track = BoxFrame(view.rowRank, 34, 18)
    track:SetPoint("RIGHT", -(MARGIN - 2), 0)
    track.knob = Tex(track, "ARTWORK")
    track.knob:SetSize(12, 12)
    view.rowRank.track = track
    view.rowRemove = Row("Remove tile")
    view.rowRemove:SetScript("OnClick", function() panel:RemoveTile() end)
    view.rowRemove.line:Hide()
    view.rows = { view.rowIcon, view.rowMacro, view.rowRank, view.rowRemove }
end

local function Build(view, panel, root)
    BuildHeader(view, root)

    local stage = CreateFrame("Frame", nil, root, "BackdropTemplate")
    stage:SetPoint("TOPLEFT", MARGIN, -HEADER_H)
    stage:SetSize(STAGE_W, 240)
    stage.bindCardsLegacyRole = "sheet"
    K.Skin(stage, C.paperAlt, C.faint)
    view.stage = stage
    BuildPill(view, panel, stage)

    local scene = CreateFrame("Frame", nil, stage)
    scene:SetPoint("TOPLEFT", 0, -TOP_H)
    scene:SetSize(STAGE_W, SCENE_H)
    view.scene = scene
    BuildKeyDevice(view, scene)
    BuildClickDevice(view, panel, scene)
    BuildPadDevice(view, panel, scene)

    local lock = CreateFrame("Frame", nil, scene)
    lock:SetPoint("TOPLEFT", 4, 0); lock:SetPoint("BOTTOMRIGHT", -4, 4)
    lock:SetFrameLevel(scene:GetFrameLevel() + 12)
    lock:EnableMouse(true)
    lock.shade = Tex(lock, "BACKGROUND")
    lock.shade:SetAllPoints()
    lock.shade:SetColorTexture(0, 0, 0, 0.66)
    lock.text = Label(lock, 15, C.amber)
    lock.text:SetPoint("CENTER", 0, 0)
    lock.text:SetText("Locked in combat")
    lock:Hide()
    view.lock = lock

    BuildStrip(view, panel, stage)

    local clash = BoxFrame(root, STAGE_W, 28)
    clash.text = Label(clash, 12, C.amber, "LEFT")
    clash.text:SetPoint("TOPLEFT", 10, -8)
    clash.text:SetWidth(STAGE_W - 20)
    if clash.text.SetWordWrap then clash.text:SetWordWrap(true) end
    clash:Hide()
    view.clash = clash

    BuildUpkeep(view, panel, root)
end

-- Refresh ------------------------------------------------------------------------
local function RefreshHeader(view, state)
    BoxPaint(view.iconFrame, 0.6, nil, nil, C.muted, 0.7)
    view.icon:SetTexture(state.icon)
    view.name:SetText(state.name or state.label or "")
    view.name:ClearAllPoints()
    view.rank:ClearAllPoints()
    if state.rank and state.rank ~= "" then
        view.name:SetPoint("TOPLEFT", view.iconFrame, "TOPRIGHT", 12, -2)
        view.rank:SetPoint("TOPLEFT", view.name, "BOTTOMLEFT", 0, -3)
        view.rank:SetText(state.highestRank and "Highest rank" or state.rank)
        view.rank:Show()
    else
        view.name:SetPoint("LEFT", view.iconFrame, "RIGHT", 12, 0)
        view.rank:Hide()
    end
end

local function RefreshPill(view, state, color)
    BoxPaint(view.pill, 0.5, nil, nil, C.muted, 0.5)
    BoxPaint(view.knob, 0, color, 1, color, 1)
    SlideKnob(view, MODE_INDEX[state.mode] or 1)
    for mode, b in pairs(view.segments) do
        if mode == state.mode then PaintGlyph(b.glyph, INK, 1) else PaintGlyph(b.glyph, C.muted, 0.9) end
        K.SetButtonEnabled(b, not state.locked)
    end
    view.modeName:SetText(MODE_NAMES[state.mode] or "")
    InkLight(view.modeName, color)
    local listening = state.listening ~= nil
    view.cancel:SetShown(listening)
    view.esc:SetShown(listening)
end

local function RefreshKey(view, state, sel, color)
    local dev, listening = view.keyDev, state.listening
    PaintDevice(dev, listening ~= nil, color, sel ~= nil)
    dev.tip = sel and "Rebind" or "Bind"

    -- Caps: held modifiers and a waiting cap, the binding, or an empty cap.
    local words, count = view.capWords or {}, 0
    view.capWords = words
    local function Add(text, style)
        count = count + 1
        words[count] = words[count] or {}
        words[count].text, words[count].style = text, style
    end
    if listening then
        for _, name in ipairs(MOD_ORDER) do
            if listening.mods[name] then Add(MOD_NAMES[name], "held") end
        end
        Add("?", "wait")
    elseif sel then
        for index, word in ipairs(sel.caps) do Add(word, index == #sel.caps and "base" or "mod") end
    else
        Add("+", "empty")
    end
    local x = 0
    for index = 1, count do
        local cap, word = Cap(dev, index), words[index]
        cap.text:SetText(word.text)
        local w = math.max(38, math.floor((cap.text:GetStringWidth() or 0) + 22))
        cap:SetSize(w, 38)
        local plus = dev.pluses[index]
        if index > 1 then
            plus:ClearAllPoints()
            plus:SetPoint("LEFT", dev.row, "LEFT", x, 0)
            plus:SetWidth(16)
            plus:Show()
            x = x + 16
        else
            plus:Hide()
        end
        cap:ClearAllPoints()
        cap:SetPoint("LEFT", dev.row, "LEFT", x, 0)
        x = x + w
        local ghost = word.style == "wait" or word.style == "empty"
        SetDashed(cap, ghost and w == 38)
        if ghost then
            BoxPaint(cap, 0.3, nil, nil, word.style == "wait" and color or C.muted, word.style == "wait" and 1 or 0.6)
            Ink(cap.text, word.style == "wait" and color or C.muted)
            cap.shine:Hide()
        else
            BoxPaint(cap, 0.55, GOLD, word.style == "mod" and 0.10 or 0.22, GOLD, word.style == "mod" and 0.7 or 1)
            Ink(cap.text, word.style == "mod" and C.text or WHITE)
            Fill(cap.shine, WHITE, 0.25)
            cap.shine:Show()
        end
        cap:Show()
    end
    for index = count + 1, #dev.caps do
        dev.caps[index]:Hide()
        dev.pluses[index]:Hide()
    end
    dev.row:SetWidth(math.max(1, x))

    local mods = listening and listening.mods or (sel and sel.mods) or {}
    local base = not listening and sel and sel.base or nil
    local onMouse = base and MOUSE_BASES[base] or false
    dev.board:SetShown(not onMouse)
    dev.mouse:SetShown(onMouse)
    if onMouse then PaintMouse(dev.mouse, base, true) else PaintKeyboard(dev.board, mods, base) end

    if listening then
        dev.caption:SetText(HINTS.key)
        InkLight(dev.caption, color)
    else
        dev.caption:SetText(sel and "" or "Not bound")
        Ink(dev.caption, C.muted)
    end
end

local function PaintUnit(u, on, color)
    SetDashed(u, not on)
    BoxPaint(u, on and 0.55 or 0.3, color, on and 0.24 or 0.05, color, on and 1 or 0.6)
    BoxPaint(u.portrait, 0.5, color, on and 0.5 or 0.12, color, on and 1 or 0.5)
    Fill(u.barEdge, color, on and 0.55 or 0.3)
    Fill(u.barBg, BLACK, 0.75)
    Fill(u.barFill, color, on and 1 or 0.35)
    if on then Ink(u.label, C.text) else Ink(u.label, color, 0.8) end
    for _, t in ipairs(u.tick) do
        Fill(t, WHITE, 0.9)
        t:SetShown(on)
    end
end

local function RefreshClick(view, state, sel, color)
    local dev, listening = view.clickDev, state.listening
    PaintDevice(dev, listening ~= nil, color, sel ~= nil)
    dev.tip = sel and "Rebind" or "Bind"
    local mods = listening and listening.mods or (sel and sel.mods) or {}
    for name, pip in pairs(dev.pips) do
        if mods[name] then
            BoxPaint(pip, 0.3, GOLD, 0.85, GOLD, 1)
            Ink(pip.text, INK)
        else
            BoxPaint(pip, 0.3, nil, nil, C.muted, 0.4)
            Ink(pip.text, C.muted, 0.8)
        end
    end
    local base = not listening and sel and sel.base or nil
    PaintMouse(dev.mouse, base, sel ~= nil or listening ~= nil)
    if listening then
        dev.caption:SetText(HINTS.click)
        InkLight(dev.caption, color)
    elseif sel then
        dev.caption:SetText(sel.caps[#sel.caps] or "")
        InkLight(dev.caption, GOLD)
    else
        dev.caption:SetText("Not bound")
        Ink(dev.caption, C.muted)
    end
    for _, t in ipairs(view.arrow.parts) do Fill(t, C.muted, 0.9) end
    PaintUnit(view.units.friendly, state.friendly, C.hoverFriendly)
    PaintUnit(view.units.hostile, state.hostile, C.hoverHostile)
    K.SetButtonEnabled(view.units.friendly, not state.locked)
    K.SetButtonEnabled(view.units.hostile, not state.locked)
end

local function RefreshPad(view, state, sel, color)
    local dev, listening = view.padDev, state.listening
    PaintDevice(dev, listening ~= nil, color, sel ~= nil)
    dev.tip = sel and "Rebind" or "Bind"
    local lt, rt, base
    if listening then
        lt, rt = listening.padLT and true or false, listening.padRT and true or false
    elseif sel then
        lt = sel.layer == "lt" or sel.layer == "both"
        rt = sel.layer == "rt" or sel.layer == "both"
        base = sel.base
    end
    PaintPad(dev.pad, lt, rt, base, sel ~= nil or listening ~= nil)
    if listening then
        dev.caption:SetText(HINTS.pad)
        InkLight(dev.caption, color)
    elseif sel then
        dev.caption:SetText(table.concat(sel.caps, " + "))
        InkLight(dev.caption, GOLD)
    else
        dev.caption:SetText("Not bound")
        Ink(dev.caption, C.muted)
    end
    for index, b in ipairs(view.bars.buttons) do
        if index == state.bar then
            BoxPaint(b, 0.3, color, 0.85, color, 1)
            Ink(b.label, INK)
        else
            BoxPaint(b, 0.4, nil, nil, C.muted, 0.5)
            Ink(b.label, C.muted)
        end
        K.SetButtonEnabled(b, not state.locked)
    end
end

-- Chips: every binding, wrapped; then + or "8 of 8". Returns the strip's height.
local function RefreshStrip(view, state, sel)
    local limit = STAGE_W - 12
    local x, row = 12, 0
    local function Slot(w)
        if x + w > limit and x > 12 then x, row = 12, row + 1 end
        local at = x
        x = x + w + 6
        return at, -(8 + row * CHIP_PITCH)
    end
    for index, info in ipairs(state.bindings) do
        local chip = Chip(view, index)
        chip.info = info
        chip.text:SetText(info.short or info.key)
        local w = math.floor(21 + (chip.text:GetStringWidth() or 0) + 4 + 18 + 2)
        chip:SetSize(w, CHIP_H)
        local cx, cy = Slot(w)
        chip:ClearAllPoints()
        chip:SetPoint("TOPLEFT", view.strip, "TOPLEFT", cx, cy)
        local color = info.kind == "click" and ScopeColor(info.scope) or ModeColor(info.kind)
        Fill(chip.dot, color, 1)
        if sel and sel.key == info.key then
            BoxPaint(chip, 0.5, color, 0.24, color, 1)
            Ink(chip.text, C.text)
        else
            BoxPaint(chip, 0.35, nil, nil, C.muted, 0.45)
            Ink(chip.text, C.muted)
        end
        K.SetButtonEnabled(chip, not state.locked)
        K.SetButtonEnabled(chip.x, not state.locked)
        chip:Show()
    end
    for index = #state.bindings + 1, #view.chips do
        view.chips[index].info = nil
        view.chips[index]:Hide()
    end
    local add, full = view.add, view.full
    if state.canAdd then
        local ax, ay = Slot(CHIP_H)
        add:ClearAllPoints()
        add:SetPoint("TOPLEFT", view.strip, "TOPLEFT", ax, ay)
        local adding = state.listening and not state.listening.target
        local color = adding and ModeColor(state.mode) or GOLD
        BoxPaint(add, 0.3, adding and color or nil, 0.2, color, adding and 1 or 0.7)
        for _, t in ipairs(add.plus) do Fill(t, color, 1) end
        K.SetButtonEnabled(add, not state.locked)
        add:Show()
        full:Hide()
    else
        add:Hide()
        full:SetText(state.count .. " of " .. state.max)
        local fx, fy = Slot(math.floor((full:GetStringWidth() or 40) + 4))
        full:ClearAllPoints()
        full:SetPoint("TOPLEFT", view.strip, "TOPLEFT", fx, fy - 6)
        full:Show()
    end
    return 8 + (row + 1) * CHIP_PITCH + 4
end

local function RefreshUpkeep(view, state)
    local rows = view.rows
    view.rowIcon.value:SetText(state.manualIcon and "Custom" or "Auto")
    view.rowMacro:SetShown(state.macroAction ~= nil)
    view.rowMacro.label:SetText(state.macroAction == "edit" and "Edit macro" or "Make macro")
    view.rowRank:SetShown(state.isSpell and true or false)
    local track, on = view.rowRank.track, state.highestRank
    BoxPaint(track, 0.5, on and GOLD or nil, 0.3, on and GOLD or C.muted, on and 1 or 0.6)
    track.knob:ClearAllPoints()
    track.knob:SetPoint(on and "RIGHT" or "LEFT", on and -3 or 3, 0)
    if on then Fill(track.knob, GOLD, 1) else Fill(track.knob, C.muted, 0.8) end
    Ink(view.rowRemove.label, C.red)
    local y = 0
    for _, row in ipairs(rows) do
        if row:IsShown() then
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", view.upkeep, "TOPLEFT", 0, -y)
            row:SetPoint("TOPRIGHT", view.upkeep, "TOPRIGHT", 0, -y)
            K.SetButtonEnabled(row, not state.locked)
            y = y + ROW_H
        end
    end
    view.upkeep:SetHeight(y)
    return y
end

local function Refresh(view, state)
    local panel = view.panel
    local sel = PickSelection(view, state)
    local color = ModeColor(state.mode)
    local listening = state.listening ~= nil

    RefreshHeader(view, state)
    RefreshPill(view, state, color)

    local devices = { key = view.keyDev, click = view.clickDev, pad = view.padDev }
    for mode, dev in pairs(devices) do
        local shown = mode == state.mode
        dev:SetShown(shown)
        if not shown then SetPulse(dev, false) end
    end
    view.arrow:SetShown(state.mode == "click")
    view.units.friendly:SetShown(state.mode == "click")
    view.units.hostile:SetShown(state.mode == "click")
    view.bars:SetShown(state.mode == "pad")
    local device = devices[state.mode] or view.keyDev
    if state.mode == "click" then
        RefreshClick(view, state, sel, color)
    elseif state.mode == "pad" then
        RefreshPad(view, state, sel, color)
    else
        RefreshKey(view, state, sel, color)
    end
    K.SetButtonEnabled(device, not state.locked)
    K.SetButtonEnabled(view.cancel, not state.locked)
    view.lock:SetShown(state.locked)
    if listening then panel:SetCatcherRegion(device) end

    local stripH = RefreshStrip(view, state, sel)
    view.strip:SetHeight(stripH)
    local stageH = TOP_H + SCENE_H + stripH
    view.stage:SetHeight(stageH)
    local y = HEADER_H + stageH

    -- Blizzard Click Casting already runs these clicks.
    local clicks = state.mode == "click" and state.nativeClicks or nil
    if clicks and #clicks > 0 then
        local clash = view.clash
        clash.text:SetText("Click Casting uses: " .. table.concat(clicks, ", "))
        local h = math.max(28, math.floor((clash.text:GetStringHeight() or 12) + 16))
        clash:SetHeight(h)
        clash:ClearAllPoints()
        clash:SetPoint("TOPLEFT", view.root, "TOPLEFT", MARGIN, -(y + 8))
        BoxPaint(clash, 0.4, C.amber, 0.10, C.amber, 0.7)
        Ink(clash.text, C.amber)
        clash:Show()
        y = y + 8 + h
    else
        view.clash:Hide()
    end

    y = y + 12
    view.upkeep:ClearAllPoints()
    view.upkeep:SetPoint("TOPLEFT", view.root, "TOPLEFT", 2, -y)
    view.upkeep:SetPoint("TOPRIGHT", view.root, "TOPRIGHT", -2, -y)
    y = y + RefreshUpkeep(view, state) + 3
    return WIDTH, y
end

UI.BindPanelViews.B = {
    name = "Scene",
    width = WIDTH,
    anchor = "free",
    Build = Build,
    Refresh = Refresh,
}
