-- Binding panel, look D · Lanes (docs/BIND-PANEL.md). No mode switch: Key,
-- Click-cast and Gamepad are three stacked lanes, each with its own chips and
-- its own +. The lane last touched is open: gold rail, its controls below.
local _, private = ...
local BindCards = _G.BindCards or private
local UI = BindCards and BindCards.UI
if not UI or not UI.Kit or not UI.BindPanelViews then return end
local K = UI.Kit
local C = K.C
local max, ceil = math.max, math.ceil

local W = 420
local SIDE = 3                 -- lanes stay inside the window rim
local LANE_W = W - SIDE * 2
local RAIL = 76
local CX = RAIL + 13           -- lane content: left edge, width
local CW = LANE_W - CX - 13
local PADY = 14
local LANE_MIN = 60
local CHIP_H, GAP, ROW = 30, 6, 36
local HEADER_H, LOCK_H, FOOTER_H = 62, 24, 50
local PIC_H = 98

-- Key caps are key caps in every skin: cream top, brown lip, dark ink.
local CREAM = { 0.93, 0.87, 0.73, 1 }
local LIP = { 0.45, 0.35, 0.19, 1 }
local INK = { 0.15, 0.09, 0.04, 1 }
local DARK = { 0, 0, 0, 1 }

local LANES = {
    { kind = "key", label = "Key", add = "Add key", prompt = "Press a key", mods = true },
    { kind = "click", label = "Click-cast", add = "Add click", prompt = "Click a button", mods = true },
    { kind = "pad", label = "Gamepad", add = "Add chord", prompt = "Hold LT/RT, press a button" },
}
local MODS = { { "SHIFT", "Shift" }, { "CTRL", "Ctrl" }, { "ALT", "Alt" } }

-- Paint helpers: repaint only on change (Refresh runs on every modifier press).
local function Paint(texture, color, alpha)
    if texture.dColor == color and texture.dAlpha == alpha then return end
    texture.dColor, texture.dAlpha = color, alpha
    K.ThemeSolid(texture, color, alpha)
end

local function PaintAll(list, color, alpha)
    for index = 1, #list do Paint(list[index], color, alpha) end
end

local function Ink(text, color, alpha)
    text:SetTextColor(color[1], color[2], color[3], alpha or color[4] or 1)
end

local function Outline(host, owner, layer)
    local lines = {}
    for index = 1, 4 do lines[index] = owner:CreateTexture(nil, layer or "BORDER") end
    lines[1]:SetPoint("TOPLEFT", host, "TOPLEFT"); lines[1]:SetPoint("TOPRIGHT", host, "TOPRIGHT"); lines[1]:SetHeight(1)
    lines[2]:SetPoint("BOTTOMLEFT", host, "BOTTOMLEFT"); lines[2]:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT"); lines[2]:SetHeight(1)
    lines[3]:SetPoint("TOPLEFT", host, "TOPLEFT"); lines[3]:SetPoint("BOTTOMLEFT", host, "BOTTOMLEFT"); lines[3]:SetWidth(1)
    lines[4]:SetPoint("TOPRIGHT", host, "TOPRIGHT"); lines[4]:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT"); lines[4]:SetWidth(1)
    return lines
end

local function Hover(button, color, alpha)
    local glow = button:CreateTexture(nil, "HIGHLIGHT")
    glow:SetPoint("TOPLEFT", 2, -2)
    glow:SetPoint("BOTTOMRIGHT", -2, 2)
    K.ThemeSolid(glow, color or C.amber, alpha or 0.14)
    return glow
end

-- Locked lanes dim as one (lane alpha), so a locked control keeps its own alpha.
local function Enable(button, on, locked)
    K.SetButtonEnabled(button, on and not locked)
    if locked then button:SetAlpha(1) end
end

local function Tip(button, words)
    button:HookScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(words)
        GameTooltip:Show()
    end)
    button:HookScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
end

-- A key cap: "key" (cream), "lit" (held, gold), "dim" (not held / Esc).
local function NewCap(parent, size)
    local cap = CreateFrame("Frame", nil, parent)
    cap:SetHeight(20)
    cap.lip = cap:CreateTexture(nil, "BACKGROUND")
    cap.lip:SetPoint("TOPLEFT", 0, -2)
    cap.lip:SetPoint("BOTTOMRIGHT", 0, -2)
    cap.bg = cap:CreateTexture(nil, "BORDER")
    cap.bg:SetAllPoints(cap)
    cap.text = K.Font(cap, size or 12, INK)
    cap.text:SetPoint("CENTER", 0, 0)
    cap.text:SetJustifyH("CENTER")
    return cap
end

local function SetCap(cap, word, style)
    cap.text:SetText(word)
    if style == "dim" then
        Paint(cap.bg, DARK, 0.42)
        cap.lip:Hide()
        Ink(cap.text, C.muted)
    else
        Paint(cap.bg, style == "lit" and C.amber or CREAM)
        Paint(cap.lip, LIP)
        cap.lip:Show()
        Ink(cap.text, INK)
    end
    local width = max(22, ceil(cap.text:GetStringWidth() or 0) + 12)
    cap:SetWidth(width)
    cap:Show()
    return width
end

-- Rail pictures, from small colour textures ------------------------------------
local function Glyph(parent, width, height)
    local glyph = CreateFrame("Frame", nil, parent)
    glyph:SetSize(width, height)
    glyph.parts = {}
    function glyph:Px(x, y, w, h)
        local part = self:CreateTexture(nil, "ARTWORK")
        part:SetPoint("TOPLEFT", x, -y)
        part:SetSize(w, h)
        self.parts[#self.parts + 1] = part
        return part
    end
    function glyph:Box(x, y, w, h)
        self:Px(x, y, w, 1); self:Px(x, y + h - 1, w, 1)
        self:Px(x, y + 1, 1, h - 2); self:Px(x + w - 1, y + 1, 1, h - 2)
    end
    return glyph
end

local GLYPHS = {
    key = function(parent) -- a keyboard
        local g = Glyph(parent, 28, 20)
        g:Box(0, 2, 28, 16)
        for column = 0, 3 do g:Px(5 + column * 5, 7, 3, 2) end
        g:Px(8, 12, 12, 2)
        return g
    end,
    click = function(parent) -- a unit frame under the click-cast reticle
        local g = Glyph(parent, 28, 20)
        g:Box(0, 1, 21, 12)
        g:Px(3, 5, 12, 2)
        g:Px(3, 8, 7, 1)
        g.reticle = g:CreateTexture(nil, "OVERLAY")
        g.reticle:SetTexture(K.HOVER_TEXTURE)
        g.reticle:SetSize(15, 15)
        g.reticle:SetPoint("BOTTOMRIGHT", 1, -1)
        return g
    end,
    pad = function(parent) -- a controller
        local g = Glyph(parent, 28, 20)
        g:Box(0, 3, 28, 12)
        g:Px(0, 15, 8, 3); g:Px(20, 15, 8, 3)
        g:Px(5, 8, 6, 2); g:Px(7, 6, 2, 6)
        g:Px(19, 8, 3, 3)
        return g
    end,
}

local function PaintGlyph(glyph, color)
    PaintAll(glyph.parts, color)
    if glyph.reticle and glyph.dReticle ~= color then
        glyph.dReticle = color
        K.Color(glyph.reticle, color)
    end
end

-- Chips ---------------------------------------------------------------------------
local function NewChip(view, lane)
    local chip = CreateFrame("Frame", nil, lane, "BackdropTemplate")
    chip:SetHeight(CHIP_H)
    chip.bindCardsLegacyRole = "button"
    K.Skin(chip, C.raised, C.border)

    chip.glow = chip:CreateTexture(nil, "ARTWORK")
    chip.glow:SetPoint("TOPLEFT", 2, -2)
    chip.glow:SetPoint("BOTTOMRIGHT", -2, 2)
    chip.edge = Outline(chip, chip, "OVERLAY")

    local body = CreateFrame("Button", nil, chip)
    body:SetPoint("TOPLEFT", 0, 0)
    body:SetPoint("BOTTOMRIGHT", -23, 0)
    Hover(body)
    Tip(body, "Change")
    body:SetScript("OnClick", function()
        local info, panel, state = chip.info, view.panel, view.state
        if not info or not state or state.locked then return end
        if state.mode ~= lane.kind then panel:SetMode(lane.kind) end
        -- The lane's own controls follow the binding being changed.
        if info.kind == "click" and info.scope then
            panel:SetScope(info.scope ~= "HARM", info.scope ~= "HELP")
        elseif info.kind == "pad" and info.bar then
            panel:SetBar(info.bar)
        end
        panel:Listen(info.key)
    end)
    chip.body = body

    chip.dotL = body:CreateTexture(nil, "ARTWORK")
    chip.dotL:SetSize(5, 10)
    chip.dotR = body:CreateTexture(nil, "ARTWORK")
    chip.dotR:SetSize(5, 10)
    chip.dotR:SetPoint("LEFT", chip.dotL, "RIGHT", 0, 0)
    chip.caps = {}
    chip.tag = K.Font(body, 11, C.muted)

    chip.div = K.Divider(chip, true)
    chip.div:SetPoint("TOPRIGHT", -22, -4)
    chip.div:SetPoint("BOTTOMRIGHT", -22, 4)

    local x = CreateFrame("Button", nil, chip)
    x:SetPoint("TOPRIGHT", 0, 0)
    x:SetPoint("BOTTOMRIGHT", 0, 0)
    x:SetWidth(22)
    x.label = K.Font(x, 14, C.muted)
    x.label:SetPoint("CENTER", 0, 0)
    x.label:SetText("×")
    Hover(x, C.red, 0.28)
    Tip(x, "Remove")
    x:SetScript("OnClick", function()
        if chip.info and view.state and not view.state.locked then view.panel:Remove(chip.info.key) end
    end)
    chip.x = x
    return chip
end

local function FillChip(chip, info, target, locked)
    chip.info = info
    local body, x = chip.body, 7
    local dots = info.kind == "click" and info.scope
    chip.dotL:SetShown(dots and true or false)
    chip.dotR:SetShown(dots and true or false)
    if dots then
        chip.dotL:ClearAllPoints()
        chip.dotL:SetPoint("LEFT", body, "LEFT", x, 0)
        Paint(chip.dotL, info.scope == "HARM" and C.hoverHostile or C.hoverFriendly)
        Paint(chip.dotR, info.scope == "HELP" and C.hoverFriendly or C.hoverHostile)
        x = x + 16
    end
    local caps = info.caps or {}
    for index = 1, #caps do
        local cap = chip.caps[index]
        if not cap then
            cap = NewCap(body, 12)
            chip.caps[index] = cap
        end
        local width = SetCap(cap, caps[index], "key")
        cap:ClearAllPoints()
        cap:SetPoint("LEFT", body, "LEFT", x, 1)
        x = x + width + 3
    end
    for index = #caps + 1, #chip.caps do chip.caps[index]:Hide() end
    x = x - 3
    if info.kind == "pad" and info.bar then
        chip.tag:SetText("Bar " .. info.bar)
        chip.tag:ClearAllPoints()
        chip.tag:SetPoint("LEFT", body, "LEFT", x + 7, 0)
        chip.tag:Show()
        x = x + 7 + ceil(chip.tag:GetStringWidth() or 0)
    else
        chip.tag:Hide()
    end
    local width = x + 7 + 23
    chip:SetWidth(width)

    chip.glow:SetShown(target)
    for index = 1, 4 do chip.edge[index]:SetShown(target) end
    if target then
        Paint(chip.glow, C.amber, 0.2)
        PaintAll(chip.edge, C.amber)
    end
    Enable(chip.body, true, locked)
    Enable(chip.x, true, locked)
    chip:Show()
    return width
end

-- The dashed +: adds in its lane.
local DASHES = { 0, 6, 13, 19, 26 }
local function NewAdd(view, lane)
    local add = CreateFrame("Button", nil, lane)
    add:SetSize(CHIP_H, CHIP_H)
    add.dashes = {}
    for _, at in ipairs(DASHES) do
        local top, bottom = add:CreateTexture(nil, "BORDER"), add:CreateTexture(nil, "BORDER")
        top:SetSize(4, 1); top:SetPoint("TOPLEFT", at, 0)
        bottom:SetSize(4, 1); bottom:SetPoint("BOTTOMLEFT", at, 0)
        local left, right = add:CreateTexture(nil, "BORDER"), add:CreateTexture(nil, "BORDER")
        left:SetSize(1, 4); left:SetPoint("TOPLEFT", 0, -at)
        right:SetSize(1, 4); right:SetPoint("TOPRIGHT", 0, -at)
        local list = add.dashes
        list[#list + 1], list[#list + 2], list[#list + 3], list[#list + 4] = top, bottom, left, right
    end
    add.fill = add:CreateTexture(nil, "BACKGROUND")
    add.fill:SetPoint("TOPLEFT", 2, -2)
    add.fill:SetPoint("BOTTOMRIGHT", -2, 2)
    add.plus = { add:CreateTexture(nil, "ARTWORK"), add:CreateTexture(nil, "ARTWORK") }
    add.plus[1]:SetSize(11, 1); add.plus[1]:SetPoint("CENTER", 0, 0)
    add.plus[2]:SetSize(1, 11); add.plus[2]:SetPoint("CENTER", 0, 0)
    Hover(add)
    Tip(add, lane.spec.add)
    add:SetScript("OnClick", function()
        local state = view.state
        if not state or state.locked or not state.canAdd then return end
        view.panel:SetMode(lane.kind)
        view.panel:Listen(nil)
    end)
    return add
end

-- Open-lane parts ---------------------------------------------------------------
-- Listening strip: held modifiers, the prompt, Esc + Cancel.
local function NewListen(view, lane, topLevel)
    local row = CreateFrame("Frame", nil, lane)
    row:SetSize(CW, 24)
    local x = 0
    if lane.spec.mods then
        row.mods = {}
        for index, mod in ipairs(MODS) do
            local cap = NewCap(row, 11)
            local width = SetCap(cap, mod[2], "dim")
            cap:SetPoint("LEFT", x, 1)
            x = x + width + 3
            row.mods[index] = cap
        end
        x = x + 5
    end
    row.prompt = K.Font(row, 12, C.amber)
    row.prompt:SetPoint("LEFT", x, 0)
    row.prompt:SetText(lane.spec.prompt)
    row.cancel = K.Button(row, "Cancel", 60, 22)
    row.cancel:SetPoint("RIGHT", 0, 0)
    row.cancel:SetFrameLevel(topLevel)
    row.cancel:SetScript("OnClick", function() view.panel:StopListening() end)
    row.esc = NewCap(row, 11)
    SetCap(row.esc, "Esc", "dim")
    row.esc:SetPoint("RIGHT", row.cancel, "LEFT", -6, 1)
    row:Hide()
    return row
end

local function NewPill(view, parent, label, which, color, topLevel)
    local pill = K.Button(parent, label, 80, 24)
    pill.label:ClearAllPoints()
    pill.label:SetPoint("LEFT", 23, 0)
    pill:SetWidth(max(72, 33 + ceil(pill.label:GetStringWidth() or 0)))
    pill.tint = pill:CreateTexture(nil, "ARTWORK")
    pill.tint:SetPoint("TOPLEFT", 3, -3)
    pill.tint:SetPoint("BOTTOMRIGHT", -3, 3)
    pill.dot = pill:CreateTexture(nil, "OVERLAY")
    pill.dot:SetSize(8, 8)
    pill.dot:SetPoint("LEFT", 9, 0)
    pill.color = color
    pill:SetFrameLevel(topLevel)
    pill:SetScript("OnClick", function() view.panel:ToggleScope(which) end)
    return pill
end

local function PaintPill(pill, on, locked)
    pill.tint:SetShown(on)
    if on then Paint(pill.tint, pill.color, 0.3) end
    Paint(pill.dot, pill.color, on and 1 or 0.35)
    Ink(pill.label, on and C.text or C.muted)
    Enable(pill, true, locked)
end

-- The pad: triggers, D-pad, face diamond, and the bar in the middle.
local PAD_CELLS = {
    PADDUP = { 45, -49 }, PADDDOWN = { 45, -79 }, PADDLEFT = { 30, -64 }, PADDRIGHT = { 60, -64 },
    PAD4 = { CW - 45, -46, true }, PAD1 = { CW - 45, -82, true },
    PAD3 = { CW - 63, -64, true }, PAD2 = { CW - 27, -64, true },
}

local function NewPad(view, lane, topLevel)
    local pic = CreateFrame("Frame", nil, lane)
    pic:SetSize(CW, PIC_H)
    pic.bg = pic:CreateTexture(nil, "BACKGROUND")
    pic.bg:SetAllPoints(pic)
    K.ThemeSolid(pic.bg, DARK, 0.38)
    PaintAll(Outline(pic, pic, "BORDER"), C.faint)

    pic.triggers = {}
    for _, name in ipairs({ "LT", "RT" }) do
        local trigger = CreateFrame("Frame", nil, pic)
        trigger:SetSize(64, 20)
        if name == "LT" then trigger:SetPoint("TOPLEFT", 13, -10) else trigger:SetPoint("TOPRIGHT", -13, -10) end
        trigger.bg = trigger:CreateTexture(nil, "BACKGROUND")
        trigger.bg:SetAllPoints(trigger)
        trigger.edge = Outline(trigger, trigger, "BORDER")
        trigger.text = K.Font(trigger, 11, C.muted)
        trigger.text:SetPoint("CENTER", 0, 0)
        trigger.text:SetText(name)
        pic.triggers[name] = trigger
    end

    pic.cells = {}
    for button, at in pairs(PAD_CELLS) do
        local cell = pic:CreateTexture(nil, "ARTWORK")
        cell:SetSize(at[3] and 13 or 14, at[3] and 13 or 14)
        cell:SetPoint("CENTER", pic, "TOPLEFT", at[1], at[2])
        -- Face buttons stand on a corner; the D-pad is a plus.
        if at[3] and cell.SetRotation then cell:SetRotation(math.pi / 4) end
        pic.cells[button] = cell
    end
    pic.hub = pic:CreateTexture(nil, "ARTWORK")
    pic.hub:SetSize(14, 14)
    pic.hub:SetPoint("CENTER", pic, "TOPLEFT", 45, -64)
    K.ThemeSolid(pic.hub, C.muted, 0.16)

    pic.barLabel = K.Font(pic, 11, C.muted)
    pic.barLabel:SetPoint("CENTER", pic, "TOP", 0, -44)
    pic.barLabel:SetText("Bar")
    pic.bars = {}
    for bar = 1, 3 do
        local b = K.Button(pic, tostring(bar), 30, 22)
        b:SetPoint("CENTER", pic, "TOP", (bar - 2) * 30, -66)
        b.tint = b:CreateTexture(nil, "ARTWORK")
        b.tint:SetPoint("TOPLEFT", 3, -3)
        b.tint:SetPoint("BOTTOMRIGHT", -3, 3)
        b:SetFrameLevel(topLevel)
        b:SetScript("OnClick", function() view.panel:SetBar(bar) end)
        pic.bars[bar] = b
    end
    pic:Hide()
    return pic
end

-- level: "on" (held now), "ghost" (the chord being changed), nil.
local function PaintTrigger(trigger, level)
    if level == "on" then
        Paint(trigger.bg, C.amber, 0.9)
        PaintAll(trigger.edge, C.amber)
        Ink(trigger.text, INK)
    elseif level == "ghost" then
        Paint(trigger.bg, C.amber, 0.22)
        PaintAll(trigger.edge, C.amberMuted)
        Ink(trigger.text, C.amber)
    else
        Paint(trigger.bg, DARK, 0.4)
        PaintAll(trigger.edge, C.faint)
        Ink(trigger.text, C.muted)
    end
end

local function PaintPad(pic, state)
    local listening = state.listening
    local was = listening and listening.targetInfo
    if was and was.kind ~= "pad" then was = nil end
    local layer = was and was.layer
    local lt = listening and listening.padLT and "on" or ((layer == "lt" or layer == "both") and "ghost") or nil
    local rt = listening and listening.padRT and "on" or ((layer == "rt" or layer == "both") and "ghost") or nil
    PaintTrigger(pic.triggers.LT, lt)
    PaintTrigger(pic.triggers.RT, rt)
    for button, cell in pairs(pic.cells) do
        if was and was.base == button then Paint(cell, C.amber, 0.9) else Paint(cell, C.muted, 0.3) end
    end
    for bar, b in ipairs(pic.bars) do
        local on = state.bar == bar
        b.tint:SetShown(on)
        if on then Paint(b.tint, C.amber, 0.32) end
        Ink(b.label, on and C.text or C.muted)
        Enable(b, true, state.locked)
    end
end

-- Lanes ---------------------------------------------------------------------------
local function BuildLane(view, root, spec, topLevel)
    local lane = CreateFrame("Frame", nil, root)
    lane.kind, lane.spec = spec.kind, spec
    lane:SetSize(LANE_W, LANE_MIN)

    lane.line = K.Divider(lane)
    lane.line:SetPoint("TOPLEFT", 0, 0)
    lane.line:SetPoint("TOPRIGHT", 0, 0)

    local rail = CreateFrame("Button", nil, lane)
    rail:SetPoint("TOPLEFT", 0, -1)
    rail:SetPoint("BOTTOMLEFT", 0, 0)
    rail:SetWidth(RAIL)
    rail.bg = rail:CreateTexture(nil, "BACKGROUND")
    rail.bg:SetAllPoints(rail)
    rail.edge = rail:CreateTexture(nil, "BORDER")
    rail.edge:SetPoint("TOPRIGHT", 0, 0)
    rail.edge:SetPoint("BOTTOMRIGHT", 0, 0)
    rail.edge:SetWidth(1)
    Hover(rail, C.amber, 0.08)
    rail.glyph = GLYPHS[spec.kind](rail)
    rail.glyph:SetPoint("TOP", 0, -12)
    rail.caption = K.Font(rail, 11, C.muted)
    rail.caption:SetPoint("TOP", rail.glyph, "BOTTOM", 0, -4)
    rail.caption:SetJustifyH("CENTER")
    rail.caption:SetText(spec.label)
    rail:SetScript("OnClick", function()
        if view.state and not view.state.locked then view.panel:SetMode(spec.kind) end
    end)
    lane.rail = rail

    lane.chips = {}
    lane.add = NewAdd(view, lane)
    lane.listen = NewListen(view, lane, topLevel)

    if spec.kind == "click" then
        lane.friendly = NewPill(view, lane, "Friendly", "friendly", C.hoverFriendly, topLevel)
        lane.hostile = NewPill(view, lane, "Hostile", "hostile", C.hoverHostile, topLevel)
        lane.hostile:SetPoint("LEFT", lane.friendly, "RIGHT", 6, 0)
        lane.note = K.Font(lane, 11, C.amber)
        lane.note:SetWidth(CW)
        if lane.note.SetWordWrap then lane.note:SetWordWrap(true) end
    elseif spec.kind == "pad" then
        lane.pad = NewPad(view, lane, topLevel)
    end
    return lane
end

local function Place(region, lane, y)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", lane, "TOPLEFT", CX, -(PADY + y))
end

-- Lay one lane out from state; returns its height.
local function RefreshLane(view, lane, state)
    local kind, locked = lane.kind, state.locked
    local open = state.mode == kind
    local listening = open and state.listening or nil
    local items = state.byKind and state.byKind[kind] or {}
    local rail = lane.rail

    -- Rail: gold when open, bright when it holds bindings, quiet when empty.
    Paint(rail.bg, open and C.amber or DARK, open and 0.16 or 0.25)
    Paint(rail.edge, open and C.amber or C.faint)
    local ink = open and C.amber or (#items > 0 and C.text or C.muted)
    PaintGlyph(rail.glyph, ink)
    Ink(rail.caption, ink)
    rail:SetEnabled(not locked)

    -- Chips, then the +, flowing in rows.
    local x, y = 0, 0
    for index = 1, #items do
        local chip = lane.chips[index]
        if not chip then
            chip = NewChip(view, lane)
            lane.chips[index] = chip
        end
        local info = items[index]
        local width = FillChip(chip, info, listening ~= nil and listening.target == info.key, locked)
        if x > 0 and x + width > CW then x, y = 0, y + ROW end
        chip:ClearAllPoints()
        chip:SetPoint("TOPLEFT", lane, "TOPLEFT", CX + x, -(PADY + y))
        x = x + width + GAP
    end
    for index = #items + 1, #lane.chips do lane.chips[index]:Hide() end

    local add = lane.add
    if x > 0 and x + CHIP_H > CW then x, y = 0, y + ROW end
    add:ClearAllPoints()
    add:SetPoint("TOPLEFT", lane, "TOPLEFT", CX + x, -(PADY + y))
    local adding = listening ~= nil and listening.target == nil
    Paint(add.fill, C.amber, adding and 0.24 or 0)
    PaintAll(add.dashes, adding and C.amber or C.amberMuted)
    PaintAll(add.plus, C.amber)
    Enable(add, state.canAdd, locked)
    y = y + CHIP_H

    -- What an open lane adds below its chips.
    if kind == "click" then
        lane.friendly:SetShown(open)
        lane.hostile:SetShown(open)
        local clicks = open and state.nativeClicks or nil
        local clash = clicks ~= nil and #clicks > 0
        if open then
            y = y + 10
            Place(lane.friendly, lane, y)
            PaintPill(lane.friendly, state.friendly, locked)
            PaintPill(lane.hostile, state.hostile, locked)
            y = y + 24
        end
        lane.note:SetShown(clash)
        if clash then
            lane.note:SetText("Click Casting uses: " .. table.concat(clicks, ", "))
            y = y + 8
            Place(lane.note, lane, y)
            y = y + max(12, ceil(lane.note:GetStringHeight() or 12))
        end
    elseif kind == "pad" then
        lane.pad:SetShown(open)
        if open then
            y = y + 10
            Place(lane.pad, lane, y)
            PaintPad(lane.pad, state)
            y = y + PIC_H
        end
    end

    local row = lane.listen
    row:SetShown(listening ~= nil)
    if listening then
        y = y + 10
        Place(row, lane, y)
        if row.mods then
            for index, mod in ipairs(MODS) do
                SetCap(row.mods[index], mod[2], listening.mods and listening.mods[mod[1]] and "lit" or "dim")
            end
        end
        y = y + 24
    end

    local height = max(LANE_MIN, PADY + y + PADY)
    lane:SetHeight(height)
    return height
end

-- View ----------------------------------------------------------------------------
local function Build(view, panel, root)
    local topLevel = ((panel.frame and panel.frame:GetFrameLevel()) or root:GetFrameLevel() or 1) + 34

    -- Header: icon + name (the engine's × sits at the top right).
    view.iconEdge = root:CreateTexture(nil, "BORDER")
    view.iconEdge:SetSize(38, 38)
    view.iconEdge:SetPoint("TOPLEFT", 15, -12)
    K.ThemeSolid(view.iconEdge, C.amberMuted)
    view.icon = root:CreateTexture(nil, "ARTWORK")
    view.icon:SetSize(36, 36)
    view.icon:SetPoint("CENTER", view.iconEdge, "CENTER", 0, 0)
    view.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    view.name = K.Font(root, 16, C.text)
    view.name:SetWidth(W - 66 - 96)
    if view.name.SetWordWrap then view.name:SetWordWrap(false) end
    view.rank = K.Font(root, 11, C.muted)
    view.full = K.Font(root, 11, C.amber)
    view.full:SetPoint("TOPRIGHT", -36, -10)
    view.full:SetJustifyH("RIGHT")

    view.lock = CreateFrame("Frame", nil, root)
    view.lock:SetSize(LANE_W, LOCK_H)
    view.lock.bg = view.lock:CreateTexture(nil, "BACKGROUND")
    view.lock.bg:SetAllPoints(view.lock)
    K.ThemeSolid(view.lock.bg, C.amber, 0.2)
    view.lock.text = K.Font(view.lock, 12, C.amber)
    view.lock.text:SetPoint("CENTER", 0, 0)
    view.lock.text:SetText("Locked in combat")
    view.lock:Hide()

    view.lanes, view.laneList = {}, {}
    for index, spec in ipairs(LANES) do
        local lane = BuildLane(view, root, spec, topLevel)
        view.lanes[spec.kind], view.laneList[index] = lane, lane
    end

    -- Footer: upkeep.
    local footer = CreateFrame("Frame", nil, root)
    footer:SetSize(LANE_W, FOOTER_H)
    footer.line = K.Divider(footer)
    footer.line:SetPoint("TOPLEFT", 0, 0)
    footer.line:SetPoint("TOPRIGHT", 0, 0)
    footer.bg = footer:CreateTexture(nil, "BACKGROUND")
    footer.bg:SetPoint("TOPLEFT", 0, -1)
    footer.bg:SetPoint("BOTTOMRIGHT", 0, 0)
    K.ThemeSolid(footer.bg, DARK, 0.28)
    view.footer = footer

    view.iconButton = K.Button(footer, "Icon", 54, 26)
    view.iconButton:SetScript("OnClick", function() panel:Icon() end)
    view.macro = K.Button(footer, "Make macro", 96, 26)
    view.macro:SetScript("OnClick", function(self) panel:Macro(self) end)

    local rank = K.Button(footer, "Highest rank", 140, 26)
    rank.label:ClearAllPoints()
    rank.label:SetPoint("LEFT", 10, 0)
    rank.track = rank:CreateTexture(nil, "ARTWORK")
    rank.track:SetSize(26, 12)
    rank.track:SetPoint("RIGHT", -9, 0)
    rank.knob = rank:CreateTexture(nil, "OVERLAY")
    rank.knob:SetSize(10, 10)
    rank:SetScript("OnClick", function() panel:ToggleRank() end)
    view.rankSwitch = rank

    view.remove = K.Button(footer, "Remove", 72, 26, "danger")
    view.remove:SetPoint("RIGHT", footer, "RIGHT", -11, 0)
    view.remove:SetScript("OnClick", function() panel:RemoveTile() end)
end

local function Refresh(view, state)
    view.state = state
    local root, locked = view.root, state.locked

    -- Header
    view.icon:SetTexture(state.icon or 134400)
    view.name:SetText(state.name or state.label or "")
    view.name:ClearAllPoints()
    if state.rank then
        view.name:SetPoint("TOPLEFT", root, "TOPLEFT", 66, -14)
        view.rank:ClearAllPoints()
        view.rank:SetPoint("TOPLEFT", root, "TOPLEFT", 66, -35)
        view.rank:SetText(state.rank)
        view.rank:Show()
    else
        view.name:SetPoint("LEFT", view.iconEdge, "RIGHT", 13, 0)
        view.rank:Hide()
    end
    local full = (state.count or 0) >= (state.max or 8)
    view.full:SetShown(full)
    if full then view.full:SetText((state.count or 0) .. " of " .. (state.max or 8)) end

    local y = HEADER_H
    view.lock:SetShown(locked)
    if locked then
        view.lock:ClearAllPoints()
        view.lock:SetPoint("TOPLEFT", root, "TOPLEFT", SIDE, -y)
        y = y + LOCK_H
    end

    -- Lanes
    for _, lane in ipairs(view.laneList) do
        local height = RefreshLane(view, lane, state)
        lane:ClearAllPoints()
        lane:SetPoint("TOPLEFT", root, "TOPLEFT", SIDE, -y)
        lane:SetAlpha(locked and 0.55 or 1)
        y = y + height
    end
    if state.listening then view.panel:SetCatcherRegion(view.lanes[state.mode] or view.lanes.key) end

    -- Footer
    local footer = view.footer
    footer:ClearAllPoints()
    footer:SetPoint("TOPLEFT", root, "TOPLEFT", SIDE, -y)
    local x = 11
    view.iconButton:ClearAllPoints()
    view.iconButton:SetPoint("LEFT", footer, "LEFT", x, 0)
    K.SetButtonEnabled(view.iconButton, not locked)
    x = x + 54 + 8
    local macro = view.macro
    macro:SetShown(state.macroAction ~= nil)
    if state.macroAction then
        macro.label:SetText(state.macroAction == "edit" and "Edit macro" or "Make macro")
        macro:ClearAllPoints()
        macro:SetPoint("LEFT", footer, "LEFT", x, 0)
        K.SetButtonEnabled(macro, not locked)
        x = x + 96 + 8
    end
    local rank = view.rankSwitch
    rank:SetShown(state.isSpell and true or false)
    if state.isSpell then
        rank:ClearAllPoints()
        rank:SetPoint("LEFT", footer, "LEFT", x, 0)
        rank:SetWidth(max(120, LANE_W - 11 - 72 - 8 - x))
        local on = state.highestRank
        Paint(rank.track, on and C.amber or DARK, 0.5)
        Paint(rank.knob, on and C.text or C.muted)
        rank.knob:ClearAllPoints()
        if on then
            rank.knob:SetPoint("RIGHT", rank.track, "RIGHT", -1, 0)
        else
            rank.knob:SetPoint("LEFT", rank.track, "LEFT", 1, 0)
        end
        K.SetButtonEnabled(rank, not locked)
    end
    K.SetButtonEnabled(view.remove, not locked)
    y = y + FOOTER_H

    return W, y + SIDE
end

UI.BindPanelViews.D = {
    name = "Lanes",
    width = W,
    anchor = "free",
    Build = Build,
    Refresh = Refresh,
}
