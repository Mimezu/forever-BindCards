-- Binding panel, look C · Popover: a compact popover beside the clicked tile
-- with an arrow pointing at it. Every binding is one chip (body rebinds, ×
-- unbinds, dashed + adds); listening turns the well gold and lights the held
-- modifiers. Contract: docs/BIND-PANEL.md.
local _, private = ...
local BindCards = _G.BindCards or private
local UI = BindCards and BindCards.UI
if not UI or not UI.Kit or not UI.BindPanelViews then return end
local K = UI.Kit
local C = K.C
local floor, ceil, max = math.floor, math.ceil, math.max

local W, PAD = 296, 12
local WELL_W = W - PAD * 2
local HEADER_H, FOOTER_H = 48, 40
local CHIP_H, CHIP_GAP, WELL_PAD = 26, 6, 8

-- The design's own inks (gold listening well, cream key caps).
local GOLD = { 0.95, 0.80, 0.42, 1 }
local GOLD_TEXT = { 1, 0.91, 0.65, 1 }
local GOLD_DIM = { 0.54, 0.42, 0.20, 1 }
local GOLD_FILL = { 0.29, 0.20, 0.08, 1 }
local CREAM = { 0.96, 0.91, 0.78, 1 }
local CREAM_EDGE = { 1, 0.97, 0.87, 1 }
local CREAM_SHADE = { 0.48, 0.37, 0.20, 1 }
local INK = { 0.16, 0.10, 0.05, 1 }
local DARK = { 0.05, 0.035, 0.024, 0.9 }
local DANGER = { 1, 0.60, 0.66, 1 }
local EDGE_QUIET = { 0.29, 0.21, 0.13, 1 }
local QUIET = { 0.66, 0.58, 0.48, 1 }

local MODES = {
    { mode = "key", tip = "Key" },
    { mode = "click", tip = "Click-cast" },
    { mode = "pad", tip = "Gamepad" },
}
local PROMPT = { key = "Press a key", click = "Click a button", pad = "Hold LT/RT, press a button" }
local MOD_ORDER = { "SHIFT", "CTRL", "ALT" }
local MOD_NAMES = { SHIFT = "Shift", CTRL = "Ctrl", ALT = "Alt" }

-- Small helpers ---------------------------------------------------------------
local function Ink(text, c, alpha)
    text:SetTextColor(c[1], c[2], c[3], alpha or c[4] or 1)
end

local function Paint(texture, c, alpha)
    texture:SetColorTexture(c[1], c[2], c[3], alpha or c[4] or 1)
end

local function TextWidth(text)
    return ceil(text:GetStringWidth() or 0)
end

-- Width of the whole text, even where a fixed width cuts it off.
local function FullWidth(text)
    if text.GetUnboundedStringWidth then return ceil(text:GetUnboundedStringWidth() or 0) end
    return TextWidth(text)
end

local function Tip(button, text)
    button.bcTip = text
    if button.bcTipHooked then return end
    button.bcTipHooked = true
    button:HookScript("OnEnter", function(self)
        if not self.bcTip or not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(self.bcTip)
        GameTooltip:Show()
    end)
    button:HookScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
end

-- A glyph from small colour rectangles: { x, y, w, h [, cut] }. Cuts are dark.
local function Glyph(parent, w, h, rects, file)
    local g = CreateFrame("Frame", nil, parent)
    g:SetSize(w, h)
    g.ink = {}
    if file then
        local t = g:CreateTexture(nil, "ARTWORK")
        t:SetAllPoints(g)
        t:SetTexture(file)
        g.image = t
    end
    for _, r in ipairs(rects or {}) do
        local t = g:CreateTexture(nil, r[5] and "OVERLAY" or "ARTWORK")
        t:SetPoint("TOPLEFT", g, "TOPLEFT", r[1], -r[2])
        t:SetSize(r[3], r[4])
        if r[5] then t:SetColorTexture(0.04, 0.03, 0.02, 0.9) else g.ink[#g.ink + 1] = t end
    end
    function g:SetInk(c, alpha)
        if self.image then self.image:SetVertexColor(c[1], c[2], c[3], alpha or 1) end
        for _, t in ipairs(self.ink) do Paint(t, c, alpha or 1) end
    end
    return g
end

local function Outline(w, h, more)
    local rects = { { 0, 0, w, 1 }, { 0, h - 1, w, 1 }, { 0, 0, 1, h }, { w - 1, 0, 1, h } }
    for _, r in ipairs(more or {}) do rects[#rects + 1] = r end
    return rects
end

local GLYPH = {
    key = { 18, 12, Outline(18, 12, { { 3, 3, 2, 2 }, { 6, 3, 2, 2 }, { 10, 3, 2, 2 }, { 13, 3, 2, 2 }, { 5, 7, 8, 2 } }) },
    pad = { 18, 12, { { 1, 1, 16, 7 }, { 0, 3, 5, 9 }, { 13, 3, 5, 9 },
        { 3, 5, 5, 1, true }, { 5, 3, 1, 5, true }, { 12, 4, 2, 2, true } } },
    icon = { 14, 14, Outline(14, 14, { { 9, 3, 2, 2 }, { 2, 10, 10, 2 }, { 3, 8, 4, 2 }, { 4, 6, 2, 2 }, { 8, 9, 3, 1 } }) },
    macro = { 12, 14, Outline(12, 14, { { 3, 4, 6, 1 }, { 3, 7, 6, 1 }, { 3, 10, 4, 1 } }) },
    rank = { 12, 13, { { 5, 0, 2, 2 }, { 3, 2, 6, 2 }, { 1, 4, 10, 2 }, { 5, 7, 2, 2 }, { 3, 9, 6, 2 }, { 1, 11, 10, 2 } } },
    trash = { 12, 14, { { 4, 0, 4, 1 }, { 0, 2, 12, 2 }, { 2, 5, 8, 9 }, { 4, 7, 1, 5, true }, { 7, 7, 1, 5, true } } },
}

local function NamedGlyph(parent, name)
    local def = GLYPH[name]
    return Glyph(parent, def[1], def[2], def[3])
end

-- A flat box the view paints itself (caps, pills): same in every skin.
local function Box(parent, w, h, fontSize)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(w, h)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints(f)
    f.edges = {}
    for index = 1, 4 do f.edges[index] = f:CreateTexture(nil, "BORDER") end
    local top, bottom, left, right = f.edges[1], f.edges[2], f.edges[3], f.edges[4]
    top:SetPoint("TOPLEFT"); top:SetPoint("TOPRIGHT"); top:SetHeight(1)
    bottom:SetPoint("BOTTOMLEFT"); bottom:SetPoint("BOTTOMRIGHT"); bottom:SetHeight(1)
    left:SetPoint("TOPLEFT"); left:SetPoint("BOTTOMLEFT"); left:SetWidth(1)
    right:SetPoint("TOPRIGHT"); right:SetPoint("BOTTOMRIGHT"); right:SetWidth(1)
    f.text = K.Font(f, fontSize or 11, C.text)
    f.text:SetPoint("CENTER", 0, 0)
    f.text:SetJustifyH("CENTER")
    function f:Paint(bg, border, ink)
        Paint(self.bg, bg)
        for _, edge in ipairs(self.edges) do Paint(edge, border) end
        if ink then Ink(self.text, ink) end
    end
    return f
end

-- A dashed outline for a frame of a fixed size.
local function Dashes(frame, w, h, color)
    local function Run(length, place)
        local at = 0
        while at < length do
            local size = math.min(4, length - at)
            local t = frame:CreateTexture(nil, "BORDER")
            Paint(t, color)
            place(t, at, size)
            at = at + 7
        end
    end
    Run(w, function(t, at, size) t:SetSize(size, 1); t:SetPoint("TOPLEFT", frame, "TOPLEFT", at, 0) end)
    Run(w, function(t, at, size) t:SetSize(size, 1); t:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -at, 0) end)
    Run(h, function(t, at, size) t:SetSize(1, size); t:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, at) end)
    Run(h, function(t, at, size) t:SetSize(1, size); t:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -at) end)
end

-- A Kit button that can look chosen: the skin's art plus an accent wash.
local function PaintToggle(b, on, accent)
    accent = accent or GOLD
    b.bcOn, b.bcAccent = on, accent
    K.Skin(b, C.raised, on and accent or C.faint)
    Paint(b.wash, accent, 0.24)
    b.wash:SetShown(on and true or false)
end

local function Toggle(parent, label, w, h)
    local b = K.Button(parent, label, w, h)
    b.wash = b:CreateTexture(nil, "BACKGROUND", nil, 2)
    b.wash:SetPoint("TOPLEFT", 3, -3)
    b.wash:SetPoint("BOTTOMRIGHT", -3, 3)
    b.wash:Hide()
    b:HookScript("OnLeave", function(self) PaintToggle(self, self.bcOn, self.bcAccent) end)
    return b
end

local function CapsText(info)
    return table.concat(info and info.caps or {}, " + ")
end

-- Rebinding a chip listens in that chip's own kind, scope and bar.
local function Rebind(view, info)
    local panel = view.panel
    if not info then return end
    if view.state and view.state.mode ~= info.kind then panel:SetMode(info.kind) end
    if info.kind == "click" and info.scope then
        panel:SetScope(info.scope ~= "HARM", info.scope ~= "HELP")
    elseif info.kind == "pad" and info.bar then
        panel:SetBar(info.bar)
    end
    panel:Listen(info.key)
end

-- Chips: pooled by index ------------------------------------------------------
local function Chip(view, index)
    local chip = view.chips[index]
    if chip then return chip end
    chip = CreateFrame("Frame", nil, view.rest)
    chip:SetHeight(CHIP_H)
    view.chips[index] = chip

    local body = K.Button(chip, "", 60, CHIP_H)
    body:SetPoint("TOPLEFT", chip, "TOPLEFT", 0, 0)
    body.label:SetFont(body.label:GetFont(), 13, "")
    body.label:ClearAllPoints()
    body.label:SetPoint("LEFT", body, "LEFT", 10, 0)
    body.mark = body:CreateTexture(nil, "OVERLAY")
    body.mark:SetSize(12, 12)
    body.mark:SetPoint("LEFT", body, "LEFT", 7, 0)
    body.mark:SetTexture(K.HOVER_TEXTURE)
    body.tag = K.Font(body, 9, C.muted)
    body.tag:SetPoint("LEFT", body.label, "RIGHT", 6, 0)
    body:SetScript("OnClick", function() Rebind(view, chip.info) end)
    Tip(body, "Rebind")
    chip.body = body

    local x = K.Button(chip, "×", 20, CHIP_H)
    x:SetPoint("LEFT", body, "RIGHT", -1, 0)
    x.label:SetFont(x.label:GetFont(), 13, "")
    x:SetScript("OnClick", function()
        if chip.info then view.panel:Remove(chip.info.key) end
    end)
    Tip(x, "Unbind")
    chip.x = x
    return chip
end

-- Fill one chip from a binding; returns its width.
local function FillChip(chip, info, locked)
    chip.info = info
    local body = chip.body
    body.label:SetText(CapsText(info))
    Ink(body.label, GOLD_TEXT)
    local left = 10
    if info.kind == "click" then
        local tint = info.scope == "HARM" and C.hoverHostile or (info.scope == "HELP" and C.hoverFriendly or C.amber)
        body.mark:SetVertexColor(tint[1], tint[2], tint[3], 1)
        body.mark:Show()
        left = 24
    else
        body.mark:Hide()
    end
    body.label:ClearAllPoints()
    body.label:SetPoint("LEFT", body, "LEFT", left, 0)
    local width = left + TextWidth(body.label) + 10
    if info.kind == "pad" and info.bar then
        body.tag:SetText("Bar " .. info.bar)
        body.tag:Show()
        width = width + 6 + TextWidth(body.tag)
    else
        body.tag:SetText("")
        body.tag:Hide()
    end
    width = math.min(width, WELL_W - WELL_PAD * 2 - 19)
    body:SetWidth(width)
    chip:SetWidth(width + 19)
    K.SetButtonEnabled(body, not locked)
    K.SetButtonEnabled(chip.x, not locked)
    chip:Show()
    return width + 19
end

-- Build -----------------------------------------------------------------------
local function BuildArrow(view, root)
    local arrow = CreateFrame("Frame", nil, root)
    arrow:SetSize(7, 14)
    arrow.cols = {}
    for index = 1, 7 do
        local height = 16 - index * 2
        local rim = arrow:CreateTexture(nil, "ARTWORK")
        rim:SetSize(1, height)
        Paint(rim, GOLD_DIM)
        local fill
        if height > 2 then
            fill = arrow:CreateTexture(nil, "OVERLAY")
            fill:SetSize(1, height - 2)
            Paint(fill, { 0.125, 0.082, 0.05, 1 })
        end
        arrow.cols[index] = { rim = rim, fill = fill }
    end
    arrow:Hide()
    view.arrow = arrow
end

-- side "right": the panel is right of the tile, the arrow sits on its left edge.
local function PlaceArrow(view, side)
    local arrow = view.arrow
    if side ~= "right" and side ~= "left" then arrow:Hide(); view.arrowSide = nil; return end
    if view.arrowSide ~= side then
        view.arrowSide = side
        arrow:ClearAllPoints()
        local point = side == "right" and "RIGHT" or "LEFT"
        local sign = side == "right" and -1 or 1
        if side == "right" then
            arrow:SetPoint("RIGHT", view.root, "LEFT", 0, 0)
        else
            arrow:SetPoint("LEFT", view.root, "RIGHT", 0, 0)
        end
        for index, col in ipairs(arrow.cols) do
            col.rim:ClearAllPoints()
            col.rim:SetPoint(point, arrow, point, sign * (index - 1), 0)
            if col.fill then
                col.fill:ClearAllPoints()
                col.fill:SetPoint(point, arrow, point, sign * (index - 1), 0)
            end
        end
    end
    arrow:Show()
end

local function BuildHeader(view, panel, root)
    local rim = root:CreateTexture(nil, "BORDER")
    Paint(rim, GOLD_DIM)
    local icon = root:CreateTexture(nil, "ARTWORK")
    icon:SetSize(28, 28)
    icon:SetPoint("TOPLEFT", root, "TOPLEFT", PAD + 1, -11)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    rim:SetPoint("TOPLEFT", icon, "TOPLEFT", -1, 1)
    rim:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", 1, -1)
    view.icon = icon

    view.name = K.Font(root, 14, C.text)
    view.name:SetWidth(122)
    if view.name.SetWordWrap then view.name:SetWordWrap(false) end
    view.rank = K.Font(root, 10, C.muted)
    view.rank:SetPoint("TOPLEFT", icon, "TOPRIGHT", 8, -17)

    -- Mode tabs, left of the engine's ×.
    view.tabs = {}
    for index, def in ipairs(MODES) do
        local b = Toggle(root, "", 28, 22)
        b:SetPoint("TOPRIGHT", root, "TOPRIGHT", -30 - (#MODES - index) * 30, -5)
        if def.mode == "click" then
            b.glyph = Glyph(b, 14, 14, nil, K.HOVER_TEXTURE)
        else
            b.glyph = NamedGlyph(b, def.mode)
        end
        b.glyph:SetPoint("CENTER", b, "CENTER", 0, 0)
        b:SetScript("OnClick", function() panel:SetMode(def.mode) end)
        Tip(b, def.tip)
        b.mode = def.mode
        view.tabs[index] = b
    end
end

local function BuildWell(view, panel, root)
    local well = CreateFrame("Frame", nil, root, "BackdropTemplate")
    well.bindCardsLegacyRole = "tile"
    well:SetPoint("TOPLEFT", root, "TOPLEFT", PAD, -HEADER_H)
    well:SetSize(WELL_W, 44)
    K.Skin(well, C.slot, C.faint)
    view.well = well

    -- Listening glow: a wash, a soft inner rim and a faint halo.
    local glow = CreateFrame("Frame", nil, well)
    glow:SetAllPoints(well)
    glow:SetFrameLevel(well:GetFrameLevel() + 1)
    local wash = glow:CreateTexture(nil, "BACKGROUND", nil, 3)
    wash:SetPoint("TOPLEFT", 2, -2); wash:SetPoint("BOTTOMRIGHT", -2, 2)
    Paint(wash, GOLD, 0.05)
    local function Band(inset, size, alpha)
        local specs = {
            { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true },
            { "TOPLEFT", "BOTTOMLEFT", false }, { "TOPRIGHT", "BOTTOMRIGHT", false },
        }
        for _, spec in ipairs(specs) do
            local t = glow:CreateTexture(nil, "BACKGROUND", nil, 4)
            local ax = spec[1]:find("LEFT") and inset or -inset
            local ay = spec[1]:find("TOP") and -inset or inset
            local bx = spec[2]:find("LEFT") and inset or -inset
            local by = spec[2]:find("TOP") and -inset or inset
            t:SetPoint(spec[1], glow, spec[1], ax, ay)
            t:SetPoint(spec[2], glow, spec[2], bx, by)
            if spec[3] then t:SetHeight(size) else t:SetWidth(size) end
            Paint(t, GOLD, alpha)
        end
    end
    Band(2, 8, 0.05)
    Band(2, 4, 0.07)
    Band(0, 1, 0.9)
    Band(-2, 2, 0.16)
    glow:Hide()
    view.glow = glow

    view.lockText = K.Font(well, 13, C.amber)
    view.lockText:SetPoint("CENTER", well, "CENTER", 0, 0)
    view.lockText:SetText("Locked in combat")

    -- Resting: chips, the dashed +, the limit.
    local rest = CreateFrame("Frame", nil, well)
    rest:SetAllPoints(well)
    rest:SetFrameLevel(well:GetFrameLevel() + 2)
    view.rest = rest
    view.chips = {}

    local add = CreateFrame("Button", nil, rest)
    add:SetSize(CHIP_H, CHIP_H)
    Dashes(add, CHIP_H, CHIP_H, GOLD_DIM)
    local hover = add:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints(add)
    Paint(hover, GOLD, 0.16)
    add.label = K.Font(add, 16, GOLD)
    add.label:SetPoint("CENTER", add, "CENTER", 0, 0)
    add.label:SetText("+")
    add:SetScript("OnClick", function() panel:Listen(nil) end)
    Tip(add, "Add")
    view.add = add

    view.full = K.Font(rest, 11, C.muted)

    -- Listening: held caps + ?, the prompt, the modifier pills.
    local listen = CreateFrame("Frame", nil, well)
    listen:SetAllPoints(well)
    listen:SetFrameLevel(well:GetFrameLevel() + 2)
    view.listen = listen

    view.caps, view.plus = {}, {}
    for index = 1, 3 do
        local cap = CreateFrame("Frame", nil, listen)
        cap:SetSize(40, 30)
        cap.shade = cap:CreateTexture(nil, "BACKGROUND")
        cap.shade:SetPoint("TOPLEFT", cap, "TOPLEFT", 0, -3)
        cap.shade:SetPoint("BOTTOMRIGHT", cap, "BOTTOMRIGHT", 0, -3)
        Paint(cap.shade, CREAM_SHADE)
        cap.face = cap:CreateTexture(nil, "BORDER")
        cap.face:SetAllPoints(cap)
        Paint(cap.face, CREAM)
        cap.shine = cap:CreateTexture(nil, "ARTWORK")
        cap.shine:SetPoint("TOPLEFT"); cap.shine:SetPoint("TOPRIGHT"); cap.shine:SetHeight(1)
        Paint(cap.shine, CREAM_EDGE)
        cap.text = K.Font(cap, 14, INK)
        cap.text:SetPoint("CENTER", cap, "CENTER", 0, 0)
        if cap.text.SetShadowColor then cap.text:SetShadowColor(0, 0, 0, 0) end
        view.caps[index] = cap
        local plus = K.Font(listen, 14, C.muted)
        plus:SetText("+")
        view.plus[index] = plus
    end

    local q = CreateFrame("Frame", nil, listen)
    q:SetSize(30, 30)
    Dashes(q, 30, 30, GOLD)
    q.text = K.Font(q, 17, GOLD)
    q.text:SetPoint("CENTER", q, "CENTER", 0, 0)
    q.text:SetText("?")
    if q.CreateAnimationGroup then
        local pulse = q:CreateAnimationGroup()
        local fade = pulse and pulse:CreateAnimation("Alpha")
        if fade then
            fade:SetFromAlpha(1); fade:SetToAlpha(0.35); fade:SetDuration(0.75)
            if fade.SetSmoothing then fade:SetSmoothing("IN_OUT") end
            pulse:SetLooping("BOUNCE")
            q.pulse = pulse
        end
    end
    view.q = q

    view.prompt = K.Font(listen, 14, GOLD_TEXT)
    view.prompt:SetJustifyH("CENTER")

    view.pills = {}
    for index = 1, 3 do view.pills[index] = Box(listen, 36, 18, 10) end
end

local function BuildRows(view, panel, root)
    -- Click-cast: Friendly / Hostile.
    local scope = CreateFrame("Frame", nil, root)
    scope:SetSize(WELL_W, 24)
    local half = floor((WELL_W - 6) / 2)
    view.friendly = Toggle(scope, "Friendly", half, 24)
    view.friendly:SetPoint("LEFT", scope, "LEFT", 0, 0)
    view.friendly:SetScript("OnClick", function() panel:ToggleScope("friendly") end)
    view.hostile = Toggle(scope, "Hostile", half, 24)
    view.hostile:SetPoint("RIGHT", scope, "RIGHT", 0, 0)
    view.hostile:SetScript("OnClick", function() panel:ToggleScope("hostile") end)
    view.scopeRow = scope

    view.native = K.Font(root, 10, C.amber)
    view.native:SetWidth(WELL_W)
    if view.native.SetWordWrap then view.native:SetWordWrap(true) end
    if view.native.SetMaxLines then view.native:SetMaxLines(2) end

    -- Gamepad: Bar 1 / 2 / 3.
    local bars = CreateFrame("Frame", nil, root)
    bars:SetSize(WELL_W, 24)
    view.bars = {}
    for index = 1, 3 do
        local b = Toggle(bars, "Bar " .. index, 89, 24)
        b:SetPoint("LEFT", bars, "LEFT", (index - 1) * 91, 0)
        b:SetScript("OnClick", function() panel:SetBar(index) end)
        view.bars[index] = b
    end
    view.barRow = bars

    -- Listening: Now <current>, Cancel.
    local now = CreateFrame("Frame", nil, root)
    now:SetSize(WELL_W, 24)
    view.nowLabel = K.Font(now, 11, C.muted)
    view.nowLabel:SetPoint("LEFT", now, "LEFT", 2, 0)
    view.nowLabel:SetText("Now")
    view.nowTag = Box(now, 40, 22, 12)
    view.nowTag:SetPoint("LEFT", view.nowLabel, "RIGHT", 7, 0)
    local cancel = K.Button(now, "Cancel", 94, 24)
    cancel:SetPoint("RIGHT", now, "RIGHT", 0, 0)
    cancel.label:ClearAllPoints()
    cancel.label:SetPoint("LEFT", cancel, "LEFT", 42, 0)
    cancel.esc = Box(cancel, 28, 15, 9)
    cancel.esc:SetPoint("LEFT", cancel, "LEFT", 8, 0)
    cancel.esc.text:SetText("Esc")
    cancel.esc:Paint(DARK, GOLD_DIM, QUIET)
    cancel:SetScript("OnClick", function() panel:StopListening() end)
    view.cancel = cancel
    view.nowRow = now
end

local function BuildFooter(view, panel, root)
    local footer = CreateFrame("Frame", nil, root)
    footer:SetPoint("BOTTOMLEFT", root, "BOTTOMLEFT", 4, 4)
    footer:SetPoint("BOTTOMRIGHT", root, "BOTTOMRIGHT", -4, 4)
    footer:SetHeight(FOOTER_H)
    local bg = footer:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(footer)
    bg:SetColorTexture(0, 0, 0, 0.28)
    local line = K.Divider(footer)
    line:SetPoint("TOPLEFT", footer, "TOPLEFT", 0, 0)
    line:SetPoint("TOPRIGHT", footer, "TOPRIGHT", 0, 0)
    view.footer = footer

    local function Cell(key, glyph, label, weight, onClick)
        local b = CreateFrame("Button", nil, footer)
        b:SetHeight(FOOTER_H - 1)
        b.weight = weight
        local hover = b:CreateTexture(nil, "HIGHLIGHT")
        hover:SetAllPoints(b)
        Paint(hover, GOLD, 0.10)
        b.wash = b:CreateTexture(nil, "BACKGROUND", nil, 1)
        b.wash:SetAllPoints(b)
        Paint(b.wash, GOLD, 0.10)
        b.wash:Hide()
        b.bar = b:CreateTexture(nil, "ARTWORK")
        b.bar:SetPoint("TOPLEFT", b, "TOPLEFT", 6, 0)
        b.bar:SetPoint("TOPRIGHT", b, "TOPRIGHT", -6, 0)
        b.bar:SetHeight(2)
        Paint(b.bar, GOLD)
        b.bar:Hide()
        b.glyph = NamedGlyph(b, glyph)
        b.glyph:SetPoint("TOP", b, "TOP", 0, -7)
        b.label = K.Font(b, 10, C.muted)
        b.label:SetPoint("BOTTOM", b, "BOTTOM", 0, 6)
        b.label:SetJustifyH("CENTER")
        b.label:SetText(label)
        b.split = K.Divider(b, true)
        b.split:SetPoint("TOPRIGHT", b, "TOPRIGHT", 0, -1)
        b.split:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, 0)
        b:SetScript("OnClick", onClick)
        view.cells[key] = b
        view.cellOrder[#view.cellOrder + 1] = b
        return b
    end
    view.cells, view.cellOrder = {}, {}
    Cell("icon", "icon", "Icon", 1, function() panel:Icon() end)
    Cell("macro", "macro", "Macro", 1, function(self) panel:Macro(self) end)
    Cell("rank", "rank", "Highest rank", 1.3, function() panel:ToggleRank() end)
    Cell("remove", "trash", "Remove", 1, function() panel:RemoveTile() end)
end

local function Build(view, panel, root)
    BuildArrow(view, root)
    BuildHeader(view, panel, root)
    BuildWell(view, panel, root)
    BuildRows(view, panel, root)
    BuildFooter(view, panel, root)
end

-- Refresh ---------------------------------------------------------------------
local function RefreshHeader(view, state)
    view.icon:SetTexture(state.icon or 134400)
    local name = view.name
    name:SetText(state.name or state.label or "")
    local font, _, flags = name:GetFont()
    name:SetFont(font, 14, flags or "")
    if FullWidth(name) > 122 then name:SetFont(font, 12, flags or "") end
    name:ClearAllPoints()
    if state.rank and state.rank ~= "" then
        name:SetPoint("TOPLEFT", view.icon, "TOPRIGHT", 8, -1)
        view.rank:SetText(state.rank)
        view.rank:Show()
    else
        name:SetPoint("LEFT", view.icon, "RIGHT", 8, 0)
        view.rank:Hide()
    end
    for _, b in ipairs(view.tabs) do
        local on = state.mode == b.mode
        PaintToggle(b, on)
        b.glyph:SetInk(on and GOLD_TEXT or C.muted)
        K.SetButtonEnabled(b, not state.locked)
    end
end

-- The well while listening; returns its height.
local function RefreshListening(view, state)
    local listening, pad = state.listening, state.mode == "pad"
    local held, pills = {}, {}
    if pad then
        pills = { { "LT", listening.padLT }, { "RT", listening.padRT } }
    else
        for _, mod in ipairs(MOD_ORDER) do
            pills[#pills + 1] = { MOD_NAMES[mod], listening.mods and listening.mods[mod] }
        end
    end
    for _, pill in ipairs(pills) do
        if pill[2] then held[#held + 1] = pill[1] end
    end

    -- Held caps + ?, centred.
    local total = 30
    for index, cap in ipairs(view.caps) do
        local text = held[index]
        if text then
            cap.text:SetText(text)
            cap:SetWidth(max(34, TextWidth(cap.text) + 20))
            total = total + cap:GetWidth() + 22
        end
    end
    local x, top = floor((WELL_W - total) / 2), -14
    for index, cap in ipairs(view.caps) do
        local plus = view.plus[index]
        if held[index] then
            cap:ClearAllPoints()
            cap:SetPoint("TOPLEFT", view.listen, "TOPLEFT", x, top)
            cap:Show()
            x = x + cap:GetWidth()
            plus:ClearAllPoints()
            plus:SetPoint("CENTER", view.listen, "TOPLEFT", x + 11, top - 15)
            plus:Show()
            x = x + 22
        else
            cap:Hide()
            plus:Hide()
        end
    end
    view.q:ClearAllPoints()
    view.q:SetPoint("TOPLEFT", view.listen, "TOPLEFT", x, top)
    if view.q.pulse and not view.q.pulse:IsPlaying() then view.q.pulse:Play() end

    view.prompt:ClearAllPoints()
    view.prompt:SetPoint("TOP", view.listen, "TOP", 0, -57)
    view.prompt:SetText(PROMPT[state.mode] or PROMPT.key)

    -- Modifier pills: lit while held.
    local width = -5
    for index, box in ipairs(view.pills) do
        local pill = pills[index]
        if pill then
            box.text:SetText(pill[1])
            box:SetWidth(TextWidth(box.text) + 14)
            if pill[2] then box:Paint(GOLD_FILL, GOLD, GOLD_TEXT) else box:Paint(DARK, EDGE_QUIET, QUIET) end
            width = width + box:GetWidth() + 5
            box:Show()
        else
            box:Hide()
        end
    end
    x = floor((WELL_W - width) / 2)
    for index, box in ipairs(view.pills) do
        if pills[index] then
            box:ClearAllPoints()
            box:SetPoint("TOPLEFT", view.listen, "TOPLEFT", x, -83)
            x = x + box:GetWidth() + 5
        end
    end
    return 113
end

-- The well at rest: chips flow and wrap; returns its height.
local function RefreshResting(view, state)
    local inner = WELL_W - WELL_PAD * 2
    local x, row = 0, 0
    local function Place(frame, width)
        if x > 0 and x + width > inner then x, row = 0, row + 1 end
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", view.rest, "TOPLEFT", WELL_PAD + x, -(WELL_PAD + row * (CHIP_H + CHIP_GAP)))
        x = x + width + CHIP_GAP
    end
    for index, info in ipairs(state.bindings or {}) do
        local chip = Chip(view, index)
        Place(chip, FillChip(chip, info, state.locked))
    end
    for index = #(state.bindings or {}) + 1, #view.chips do
        view.chips[index].info = nil
        view.chips[index]:Hide()
    end
    if state.canAdd then
        Place(view.add, CHIP_H)
        view.add:Show()
        K.SetButtonEnabled(view.add, not state.locked)
        view.full:Hide()
    else
        view.add:Hide()
        view.full:SetText((state.count or 0) .. " of " .. (state.max or 8))
        local width = TextWidth(view.full)
        if x > 0 and x + width > inner then x, row = 0, row + 1 end
        view.full:ClearAllPoints()
        view.full:SetPoint("LEFT", view.rest, "TOPLEFT", WELL_PAD + x + 2,
            -(WELL_PAD + row * (CHIP_H + CHIP_GAP) + CHIP_H / 2))
        view.full:Show()
    end
    return WELL_PAD * 2 + (row + 1) * CHIP_H + row * CHIP_GAP
end

local function RefreshFooter(view, state)
    local cells = view.cells
    cells.macro:SetShown(state.macroAction ~= nil)
    cells.rank:SetShown(state.isSpell and true or false)
    local weight, shown = 0, {}
    for _, cell in ipairs(view.cellOrder) do
        if cell:IsShown() then weight = weight + cell.weight; shown[#shown + 1] = cell end
    end
    local x, width = 0, W - 8
    for index, cell in ipairs(shown) do
        local w = index == #shown and (width - x) or floor(width * cell.weight / weight)
        cell:ClearAllPoints()
        cell:SetPoint("BOTTOMLEFT", view.footer, "BOTTOMLEFT", x, 0)
        cell:SetWidth(w)
        cell.split:SetShown(index < #shown)
        x = x + w
        K.SetButtonEnabled(cell, not state.locked)
    end

    local function Tone(cell, c)
        cell.glyph:SetInk(c)
        Ink(cell.label, c)
    end
    Tone(cells.icon, state.manualIcon and GOLD_TEXT or C.text)
    Tip(cells.icon, state.manualIcon and "Auto icon" or "Icon ID")
    Tone(cells.macro, C.text)
    Tip(cells.macro, state.macroAction == "edit" and "Edit macro" or "Make macro")
    local high = state.highestRank and true or false
    Tone(cells.rank, high and GOLD_TEXT or C.muted)
    cells.rank.bar:SetShown(high)
    cells.rank.wash:SetShown(high)
    Tip(cells.rank, high and "On" or "Off")
    Tone(cells.remove, DANGER)
    Tip(cells.remove, "Remove tile")
end

local function Refresh(view, state)
    view.state = state
    local panel = view.panel
    local locked = state.locked and true or false
    local listening = not locked and state.listening or nil

    PlaceArrow(view, state.side)
    RefreshHeader(view, state)

    -- The well: locked, listening or chips.
    local well, wellH = view.well, 44
    view.lockText:SetShown(locked)
    view.rest:SetShown(not locked and not listening)
    view.listen:SetShown(listening ~= nil)
    view.glow:SetShown(listening ~= nil)
    if listening then
        wellH = RefreshListening(view, state)
        panel:SetCatcherRegion(well)
    else
        if not locked then wellH = RefreshResting(view, state) end
        if view.q.pulse then view.q.pulse:Stop() end
    end
    local lit = listening and "gold" or (locked and "amber" or "quiet")
    if view.wellLit ~= lit then
        view.wellLit = lit
        K.Skin(well, C.slot, listening and GOLD or (locked and C.amberMuted or C.faint))
    end
    well:SetHeight(wellH)
    local y = HEADER_H + wellH

    -- Click-cast scope, gamepad bar.
    local click, pad = state.mode == "click", state.mode == "pad"
    view.scopeRow:SetShown(click)
    view.barRow:SetShown(pad)
    if click then
        y = y + 8
        view.scopeRow:ClearAllPoints()
        view.scopeRow:SetPoint("TOPLEFT", view.root, "TOPLEFT", PAD, -y)
        PaintToggle(view.friendly, state.friendly, C.hoverFriendly)
        PaintToggle(view.hostile, state.hostile, C.hoverHostile)
        Ink(view.friendly.label, state.friendly and C.text or C.muted)
        Ink(view.hostile.label, state.hostile and C.text or C.muted)
        K.SetButtonEnabled(view.friendly, not locked)
        K.SetButtonEnabled(view.hostile, not locked)
        y = y + 24
    elseif pad then
        y = y + 8
        view.barRow:ClearAllPoints()
        view.barRow:SetPoint("TOPLEFT", view.root, "TOPLEFT", PAD, -y)
        for index, b in ipairs(view.bars) do
            local on = state.bar == index
            PaintToggle(b, on)
            Ink(b.label, on and GOLD_TEXT or C.muted)
            K.SetButtonEnabled(b, not locked)
        end
        y = y + 24
    end

    -- The Click Casting clash: one short line.
    local clicks = click and state.nativeClicks or nil
    if clicks and #clicks > 0 then
        y = y + 7
        view.native:SetText("Click Casting uses: " .. table.concat(clicks, ", "))
        view.native:ClearAllPoints()
        view.native:SetPoint("TOPLEFT", view.root, "TOPLEFT", PAD + 2, -y)
        view.native:Show()
        y = y + max(11, ceil(view.native:GetStringHeight() or 11))
    else
        view.native:Hide()
    end

    -- Listening: Now <current>, Cancel.
    view.nowRow:SetShown(listening ~= nil)
    if listening then
        y = y + 8
        view.nowRow:ClearAllPoints()
        view.nowRow:SetPoint("TOPLEFT", view.root, "TOPLEFT", PAD, -y)
        local current = listening.targetInfo
        view.nowLabel:SetShown(current ~= nil)
        view.nowTag:SetShown(current ~= nil)
        if current then
            view.nowTag.text:SetText(CapsText(current))
            view.nowTag:SetWidth(math.min(WELL_W - 140, TextWidth(view.nowTag.text) + 16))
            view.nowTag:Paint(DARK, GOLD_DIM, C.text)
        end
        y = y + 24
    end

    RefreshFooter(view, state)
    return W, y + 10 + FOOTER_H + 4
end

UI.BindPanelViews.C = {
    name = "Popover",
    width = W,
    anchor = "tile",
    Build = Build,
    Refresh = Refresh,
}
