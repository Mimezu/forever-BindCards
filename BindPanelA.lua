-- Binding panel, look A · Keycap: icon and name, a three-icon mode toggle, a
-- dark well with large parchment key caps (click them to rebind), a chip per
-- binding, a four-cell toolbar below. Contract: docs/BIND-PANEL.md.
--
-- Two faces, each built once on first use: smooth (baked art from
-- Assets\Clean, tinted from the Kit palette) and retro (Kit buttons and pixel
-- glyphs, while a retro desktop skin is on).
local _, private = ...
local BindCards = _G.BindCards or private
local UI = BindCards and BindCards.UI
if not UI or not UI.Kit or not UI.BindPanelViews then return end
local K = UI.Kit
local C = K.C

local W, PAD = 340, 14
local INNER = W - PAD * 2
local LOCK_H = 40
local CHIP_H, CHIP_GAP = 24, 6
local TOOL_H = 46
local ART = "Interface\\AddOns\\BindCards\\Assets\\Clean\\"

-- Fixed inks: parchment caps read the same in every skin.
local PAPER = { face = { 0.93, 0.86, 0.69 }, shine = { 1, 0.97, 0.87 }, drop = { 0.48, 0.37, 0.20 }, ink = { 0.16, 0.10, 0.05, 1 } }
local DIM = { face = { 0.17, 0.13, 0.09 }, shine = { 0.31, 0.24, 0.16 }, drop = { 0.07, 0.05, 0.03 }, ink = { 0.60, 0.53, 0.42, 1 } }
local HOLE = { 0.06, 0.04, 0.03, 1 }
local BRIGHT = { 1, 0.91, 0.65, 1 }
local WHITE = { 1, 1, 1, 1 }
local BLACK = { 0, 0, 0, 1 }

-- Cap sizes, largest that fits: height, font, side padding, least width, drop.
local TIERS = {
    big = { h = 52, font = 22, pad = 16, min = 52, drop = 5, gap = 22 },
    mid = { h = 40, font = 17, pad = 12, min = 40, drop = 4, gap = 18 },
    small = { h = 28, font = 12, pad = 8, min = 28, drop = 3, gap = 13 },
}
local RETRO_TIERS = {
    big = { h = 40, font = 18, pad = 13, min = 40, drop = 4, gap = 20 },
    mid = { h = 32, font = 14, pad = 9, min = 32, drop = 3, gap = 16 },
    small = { h = 24, font = 11, pad = 7, min = 24, drop = 2, gap = 12 },
}

local MODES = {
    { id = "key", name = "Key" },
    { id = "click", name = "Click-cast" },
    { id = "pad", name = "Gamepad" },
}

-- The toolbar: a glyph and one word per cell, in this order.
local CELLS = {
    { id = "icon", glyph = "image", word = "Icon", weight = 1 },
    { id = "macro", glyph = "macro", word = "Macro", weight = 1 },
    { id = "rank", glyph = "rank", word = "Highest rank", weight = 1.3 },
    { id = "remove", glyph = "trash", word = "Remove", weight = 1 },
}

-- Retro glyphs from small colour textures: { x, y, w, h, hole }, origin top left.
local GLYPHS = {
    key = { w = 24, h = 16,
        { 0, 0, 24, 2 }, { 0, 14, 24, 2 }, { 0, 2, 2, 12 }, { 22, 2, 2, 12 },
        { 5, 5, 2, 2 }, { 9, 5, 2, 2 }, { 13, 5, 2, 2 }, { 17, 5, 2, 2 }, { 7, 10, 10, 2 } },
    click = { w = 23, h = 16, -- a unit frame and the pointer over its corner
        { 0, 0, 14, 2 }, { 0, 8, 14, 2 }, { 0, 2, 2, 6 }, { 12, 2, 2, 6 }, { 4, 4, 6, 2 },
        { 16, 7, 1, 9 }, { 17, 8, 1, 7 }, { 18, 9, 1, 6 }, { 19, 10, 1, 4 }, { 20, 11, 1, 3 },
        { 21, 12, 1, 2 }, { 22, 13, 1, 1 } },
    pad = { w = 24, h = 15,
        { 5, 0, 4, 2 }, { 15, 0, 4, 2 }, { 3, 2, 18, 8 }, { 0, 5, 6, 10 }, { 18, 5, 6, 10 },
        { 6, 4, 2, 6, true }, { 4, 6, 6, 2, true },
        { 17, 4, 2, 2, true }, { 15, 6, 2, 2, true }, { 19, 6, 2, 2, true }, { 17, 8, 2, 2, true } },
    miniKey = { w = 12, h = 10,
        { 0, 0, 12, 1 }, { 0, 9, 12, 1 }, { 0, 1, 1, 8 }, { 11, 1, 1, 8 }, { 4, 3, 4, 3 } },
    miniPad = { w = 12, h = 9,
        { 1, 0, 10, 5 }, { 0, 2, 3, 7 }, { 9, 2, 3, 7 },
        { 3, 1, 1, 3, true }, { 2, 2, 3, 1, true }, { 8, 2, 1, 1, true } },
    lock = { w = 12, h = 14,
        { 3, 0, 6, 2 }, { 2, 1, 2, 5 }, { 8, 1, 2, 5 }, { 0, 6, 12, 8 }, { 5, 9, 2, 3, true } },
    image = { w = 14, h = 12, -- a framed picture
        { 0, 0, 14, 1 }, { 0, 11, 14, 1 }, { 0, 1, 1, 10 }, { 13, 1, 1, 10 },
        { 9, 3, 2, 2 }, { 4, 6, 1, 1 }, { 3, 7, 3, 1 }, { 2, 8, 5, 1 }, { 8, 7, 1, 1 }, { 7, 8, 5, 1 } },
    macro = { w = 10, h = 13, -- a written page
        { 0, 0, 10, 1 }, { 0, 12, 10, 1 }, { 0, 1, 1, 11 }, { 9, 1, 1, 11 },
        { 2, 3, 6, 1 }, { 2, 6, 6, 1 }, { 2, 9, 4, 1 } },
    rank = { w = 11, h = 12, -- two chevrons up
        { 5, 0, 1, 2 }, { 4, 1, 1, 2 }, { 6, 1, 1, 2 }, { 3, 2, 1, 2 }, { 7, 2, 1, 2 },
        { 2, 3, 1, 2 }, { 8, 3, 1, 2 }, { 1, 4, 1, 2 }, { 9, 4, 1, 2 },
        { 5, 6, 1, 2 }, { 4, 7, 1, 2 }, { 6, 7, 1, 2 }, { 3, 8, 1, 2 }, { 7, 8, 1, 2 },
        { 2, 9, 1, 2 }, { 8, 9, 1, 2 }, { 1, 10, 1, 2 }, { 9, 10, 1, 2 } },
    trash = { w = 12, h = 14,
        { 4, 0, 4, 1 }, { 4, 1, 1, 1 }, { 7, 1, 1, 1 }, { 0, 2, 12, 1 },
        { 1, 4, 1, 9 }, { 10, 4, 1, 9 }, { 1, 13, 10, 1 }, { 4, 5, 1, 6 }, { 7, 5, 1, 6 } },
}

-- Smooth icons (Assets\Clean\Icons): the 64 px file near 24 px, the "S" file below.
local ICONS = {
    key = "Key", click = "Click", pad = "Pad", miniKey = "KeyS", miniPad = "PadS", lock = "LockS",
    image = "ImageS", macro = "MacroS", rank = "RankS", trash = "TrashS", plus = "PlusS", close = "CloseS",
}

-- Stretchable art (Assets\Clean\Panel), the same table as tools\clean_panel_art.py:
-- texels of the canvas (w, h), of the shape's box (l, t, r, b) and of the corner
-- piece (cap, inward from the box). One row: three pieces across, scaled to the
-- frame's height. Three rows: nine pieces at half a pixel per texel.
local SHAPES = {
    cap = { file = "Panel\\Cap", w = 128, h = 256, l = 24, t = 8, r = 104, b = 122, cap = 16 },
    capDim = { file = "Panel\\CapDim", w = 128, h = 256, l = 24, t = 8, r = 104, b = 122, cap = 16 },
    pill = { file = "Panel\\Pill", w = 128, h = 64, l = 0, t = 0, r = 128, b = 64, cap = 40 },
    pillRim = { file = "Panel\\PillRim", w = 128, h = 64, l = 0, t = 0, r = 128, b = 64, cap = 40 },
    pillGlow = { file = "Panel\\PillGlow", w = 256, h = 128, l = 64, t = 32, r = 192, b = 96, cap = 40 },
    round = { file = "Panel\\Round", w = 128, h = 64, l = 0, t = 0, r = 128, b = 64, cap = 24 },
    roundGrad = { file = "Panel\\RoundGrad", w = 128, h = 64, l = 0, t = 0, r = 128, b = 64, cap = 24 },
    roundRim = { file = "Panel\\RoundRim", w = 128, h = 64, l = 0, t = 0, r = 128, b = 64, cap = 24 },
    box = { file = "Panel\\Box", w = 128, h = 128, l = 0, t = 0, r = 128, b = 128, cap = 48, rows = 3 },
    boxRim = { file = "Panel\\BoxRim", w = 128, h = 128, l = 0, t = 0, r = 128, b = 128, cap = 48, rows = 3 },
    boxShade = { file = "Panel\\BoxShade", w = 128, h = 128, l = 0, t = 0, r = 128, b = 128, cap = 48, rows = 3 },
    boxGlowIn = { file = "Panel\\BoxGlowIn", w = 128, h = 128, l = 0, t = 0, r = 128, b = 128, cap = 48, rows = 3 },
    boxGlow = { file = "Panel\\BoxGlow", w = 128, h = 128, l = 40, t = 40, r = 88, b = 88, cap = 16, rows = 3 },
}

-- Pixel glyphs only on the retro desktops (Mac Mono, MS-DOS, Win 3.1).
local function Retro()
    local skin = UI.euiSkin
    return skin and skin.GetRetro and skin.GetRetro() or nil
end

local function Solid(parent, layer, sub, color, alpha)
    local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
    t:SetColorTexture(color[1], color[2], color[3], alpha or color[4] or 1)
    return t
end

local function Art(parent, layer, sub, file)
    local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
    t:SetTexture(ART .. file .. ".png")
    return t
end

-- Icons sit between pixels: let them.
local function Unsnap(t)
    if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false) end
    if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
    return t
end

local function Tint(t, color, alpha)
    t:SetVertexColor(color[1], color[2], color[3], alpha or color[4] or 1)
end

local function Mix(out, a, b, amount)
    for i = 1, 3 do out[i] = a[i] + (b[i] - a[i]) * amount end
    out[4] = 1
    return out
end

-- Inks worked out from the palette, kept in place so a theme repaint follows.
local INK = { bright = { 1, 0.91, 0.65, 1 }, gold = { 0, 0, 0, 1 }, chip = { 0, 0, 0, 1 }, dimCap = { 0, 0, 0, 1 },
    light = false }
local function RefreshInks()
    local window = C.window
    INK.light = window[1] * 0.30 + window[2] * 0.59 + window[3] * 0.11 > 0.5
    if INK.light then Mix(INK.bright, C.text, C.text, 0) else Mix(INK.bright, C.amber, WHITE, 0.45) end
    Mix(INK.gold, C.raised, C.amber, 0.36)
    Mix(INK.chip, C.raised, C.amber, 0.24)
    Mix(INK.dimCap, C.raised, C.muted, 0.18)
end

-- Slices: one image cut in three (or nine) with SetTexCoord ----------------------
local Slice = {}
Slice.__index = Slice

local function MakeSlice(parent, layer, sub, shape)
    local slice = setmetatable({ shape = shape, parts = {} }, Slice)
    for index = 1, 3 * (shape.rows or 1) do slice.parts[index] = Art(parent, layer, sub, shape.file) end
    return slice
end

-- Over `frame`; its anchors follow the frame, so only a new height needs a refit.
function Slice:Fit(frame, height)
    local a = self.shape
    local rows = a.rows or 1
    local f = rows == 1 and height / (a.b - a.t) or 0.5
    local us = { 0, (a.l + a.cap) / a.w, (a.r - a.cap) / a.w, 1 }
    local xs = { { "LEFT", -a.l * f }, { "LEFT", a.cap * f }, { "RIGHT", -a.cap * f }, { "RIGHT", (a.w - a.r) * f } }
    local vs, ys
    if rows == 1 then
        vs = { 0, 1 }
        ys = { { "TOP", a.t * f }, { "BOTTOM", -(a.h - a.b) * f } }
    else
        vs = { 0, (a.t + a.cap) / a.h, (a.b - a.cap) / a.h, 1 }
        ys = { { "TOP", a.t * f }, { "TOP", -a.cap * f }, { "BOTTOM", a.cap * f }, { "BOTTOM", -(a.h - a.b) * f } }
    end
    for row = 1, rows do
        for column = 1, 3 do
            local t = self.parts[(row - 1) * 3 + column]
            local left, right, top, bottom = xs[column], xs[column + 1], ys[row], ys[row + 1]
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", frame, top[1] .. left[1], left[2], top[2])
            t:SetPoint("BOTTOMRIGHT", frame, bottom[1] .. right[1], right[2], bottom[2])
            t:SetTexCoord(us[column], us[column + 1], vs[row], vs[row + 1])
        end
    end
    return self
end

function Slice:Tint(color, alpha)
    local r, g, b, a = color[1], color[2], color[3], alpha or color[4] or 1
    for _, t in ipairs(self.parts) do t:SetVertexColor(r, g, b, a) end
end

function Slice:SetShown(on)
    self.shown = on and true or false
    for _, t in ipairs(self.parts) do t:SetShown(self.shown) end
end

function Slice:Show() self:SetShown(true) end
function Slice:Hide() self:SetShown(false) end

-- Glyphs -------------------------------------------------------------------------
local function Glyph(face, parent, name, size)
    local g = CreateFrame("Frame", nil, parent)
    g.ink = {}
    if face.retro then
        local spec = GLYPHS[name]
        g:SetSize(spec.w, spec.h)
        for _, r in ipairs(spec) do
            local t = Solid(g, r[5] and "OVERLAY" or "ARTWORK", 0, r[5] and HOLE or WHITE)
            t:SetPoint("TOPLEFT", r[1], -r[2])
            t:SetSize(r[3], r[4])
            if not r[5] then g.ink[#g.ink + 1] = t end
        end
    else
        g.smooth = true
        g:SetSize(size, size)
        local t = Unsnap(Art(g, "ARTWORK", 0, "Icons\\" .. ICONS[name]))
        t:SetAllPoints(g)
        g.ink[1] = t
    end
    return g
end

local function TintGlyph(g, color, alpha)
    for _, t in ipairs(g.ink) do t:SetVertexColor(color[1], color[2], color[3], alpha or 1) end
end

-- A font colour that also survives a theme repaint.
local function Ink(text, color)
    text:SetTextColor(color[1], color[2], color[3], color[4] or 1)
    if UI.themeFontColors then UI.themeFontColors[text] = color end
end

-- Ink on a button: retro buttons are flat grey or white, so their text and
-- glyphs keep the skin's dark button ink, picked or not (the mark shows it).
local function PlateInk(face, on, onColor, offColor)
    if not face.retro then return on and onColor or offColor end
    local skin = UI.euiSkin
    return skin and skin.GetThemeColor and skin.GetThemeColor("buttonInk") or C.text
end

local function Resize(text, size)
    text:SetFont((text:GetFont()), size, "")
end

local function Tip(button, words)
    button:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(words)
        GameTooltip:Show()
    end)
    button:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

-- Plates: the mode segments, the toggles, the chips -------------------------------
-- Retro: a Kit button with an own "on" fill, plus the flat border.
local function Markable(b)
    b.mark = Solid(b, "BACKGROUND", 2, WHITE)
    b.mark:SetPoint("TOPLEFT", 3, -3)
    b.mark:SetPoint("BOTTOMRIGHT", -3, 3)
    b.mark:Hide()
    b:HookScript("OnLeave", function(self)
        if self.markEdge then self:SetBackdropBorderColor(unpack(self.markEdge)) end
    end)
    return b
end

local function SetMark(b, on, color, alpha)
    color = color or C.amber
    b.mark:SetShown(on and true or false)
    b.mark:SetColorTexture(color[1], color[2], color[3], alpha or 0.34)
    b.markEdge = on and color or nil
    b:SetBackdropBorderColor(unpack(on and color or C.border))
end

-- Smooth: own art. "seg" is clear until picked; "pill" always has a body.
local function PaintPlate(b)
    local color = b.onColor or C.amber
    if b.on then
        if b.solid then
            b.fill:Tint(color, 0.92)
            b.rim:Tint(Mix(b.rimColor, color, WHITE, 0.25), 1)
        else
            b.fill:Tint(b.kind == "seg" and INK.gold or INK.chip, 1)
            b.rim:Tint(color, 1)
        end
        b.fill:SetShown(true)
        b.rim:SetShown(true)
    elseif b.kind == "seg" then
        b.fill:Tint(C.hover, 0.7)
        b.fill:SetShown(b.hovered)
        b.rim:SetShown(false)
    else
        b.fill:Tint(b.hovered and C.hover or C.raised, b.hovered and 1 or 0.78)
        b.rim:Tint(b.hovered and C.amberMuted or C.border)
        b.fill:SetShown(true)
        b.rim:SetShown(true)
    end
    if b.glow then
        b.glow:Tint(color, 0.55)
        b.glow:SetShown(b.on and b.glows)
    end
end

local function Plate(face, parent, label, width, height, kind, glows)
    if face.retro then return Markable(K.Button(parent, label or "", width, height)) end
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width, height)
    b.smooth, b.kind, b.glows, b.rimColor = true, kind, glows and true or false, { 1, 1, 1, 1 }
    if glows then b.glow = MakeSlice(b, "BACKGROUND", 0, SHAPES.pillGlow):Fit(b, height) end
    b.fill = MakeSlice(b, "BACKGROUND", 1, kind == "seg" and SHAPES.roundGrad or SHAPES.pill):Fit(b, height)
    b.rim = MakeSlice(b, "BORDER", 0, kind == "seg" and SHAPES.roundRim or SHAPES.pillRim):Fit(b, height)
    b.label = K.Font(b, 11, C.text)
    b.label:SetPoint("CENTER", 0, 0)
    b.label:SetText(label or "")
    b:SetScript("OnEnter", function(self) self.hovered = true; PaintPlate(self) end)
    b:SetScript("OnLeave", function(self) self.hovered = false; PaintPlate(self) end)
    return b
end

-- solid: the colour is the body (Friendly teal, Hostile red), else a gold wash.
local function SetPlate(b, on, color, solid)
    b.on = on and true or false
    if not b.smooth then return SetMark(b, on, color, solid and 0.62 or nil) end
    b.onColor, b.solid = color, solid
    PaintPlate(b)
end

-- The target circle: teal friendly, red hostile, half and half for both ----------
local function MakeRing(face, parent, size)
    local ring = CreateFrame("Frame", nil, parent)
    ring:SetSize(size, size)
    if face.retro then
        -- The reticle, friendly and hostile halves as on the tiles.
        ring.left = ring:CreateTexture(nil, "ARTWORK")
        ring.left:SetTexture(K.HOVER_TEXTURE)
        ring.left:SetPoint("TOPLEFT")
        ring.left:SetPoint("BOTTOMRIGHT", ring, "BOTTOM")
        ring.left:SetTexCoord(0, 0.5, 0, 1)
        ring.right = ring:CreateTexture(nil, "ARTWORK")
        ring.right:SetTexture(K.HOVER_TEXTURE)
        ring.right:SetPoint("TOPLEFT", ring, "TOP")
        ring.right:SetPoint("BOTTOMRIGHT")
        ring.right:SetTexCoord(0.5, 1, 0, 1)
    else
        ring.smooth = true
        ring.back = Unsnap(Art(ring, "BACKGROUND", 0, "Panel\\RingBack"))
        ring.full = Unsnap(Art(ring, "ARTWORK", 0, "Panel\\Ring"))
        ring.left = Unsnap(Art(ring, "ARTWORK", 1, "Panel\\RingLeft"))
        ring.right = Unsnap(Art(ring, "ARTWORK", 1, "Panel\\RingRight"))
        for _, t in ipairs({ ring.back, ring.full, ring.left, ring.right }) do t:SetAllPoints(ring) end
    end
    return ring
end

local function SetRing(ring, scope)
    local state = scope == "HELP" and "friendly" or (scope == "HARM" and "hostile" or "both")
    local left = state == "hostile" and C.hoverHostile or C.hoverFriendly
    local right = state == "friendly" and C.hoverFriendly or C.hoverHostile
    ring.state, ring.leftColor, ring.rightColor = state, left, right
    Tint(ring.left, left, 1)
    Tint(ring.right, right, 1)
    if ring.full then
        Tint(ring.full, left, 1)
        ring.full:SetShown(state ~= "both")
        ring.left:SetShown(state == "both")
        ring.right:SetShown(state == "both")
    end
end

-- Key caps ---------------------------------------------------------------------
local function MakeCap(face, parent)
    local cap = CreateFrame("Frame", nil, parent)
    cap:SetFrameLevel(parent:GetFrameLevel() + 2)
    if face.retro then
        cap.edge = Solid(cap, "BACKGROUND", 0, { 0, 0, 0, 0.9 })
        cap.edge:SetAllPoints(cap)
        cap.drop = Solid(cap, "BACKGROUND", 1, PAPER.drop)
        cap.drop:SetPoint("TOPLEFT", 1, -1)
        cap.drop:SetPoint("BOTTOMRIGHT", -1, 1)
        cap.face = Solid(cap, "BORDER", 0, PAPER.face)
        cap.shine = Solid(cap, "BORDER", 1, PAPER.shine)
        cap.shine:SetHeight(1)
        cap.shine:SetPoint("TOPLEFT", 1, -1)
        cap.shine:SetPoint("TOPRIGHT", -1, -1)
    else
        cap.smooth = true
        cap.art = MakeSlice(cap, "BORDER", 0, SHAPES.cap)
        cap.dim = MakeSlice(cap, "BORDER", 0, SHAPES.capDim)
        cap.dash = Art(cap, "BORDER", 0, "Panel\\Dash")
    end
    cap.text = K.Font(cap, 18, PAPER.ink)
    cap.text:SetJustifyH("CENTER")
    return cap
end

-- look: "lit" (parchment), "dim" (dark), "dash" (the empty outline; dim on retro).
local function SetCap(cap, words, tier, look)
    Resize(cap.text, tier.font)
    cap.text:SetText(words)
    local width = math.max(tier.min, math.ceil(cap.text:GetStringWidth() or 0) + tier.pad * 2)
    local height = tier.h + tier.drop
    cap:SetSize(width, height)
    cap.look = look
    if cap.smooth then
        if cap.fitted ~= height then
            cap.fitted = height
            cap.art:Fit(cap, height)
            cap.dim:Fit(cap, height)
            cap.dash:ClearAllPoints()
            cap.dash:SetPoint("TOPLEFT", cap, "TOPLEFT", 0, 0)
            cap.dash:SetPoint("BOTTOMRIGHT", cap, "BOTTOMRIGHT", 0, tier.drop)
        end
        cap.art:SetShown(look == "lit")
        cap.dim:SetShown(look == "dim")
        cap.dash:SetShown(look == "dash")
        cap.dim:Tint(INK.dimCap, 1)
        Tint(cap.dash, C.amberMuted, 1)
        Ink(cap.text, look == "lit" and PAPER.ink or (look == "dim" and C.muted or C.amber))
    else
        local paint = look == "lit" and PAPER or DIM
        Ink(cap.text, paint.ink)
        cap.face:ClearAllPoints()
        cap.face:SetPoint("TOPLEFT", 1, -1)
        cap.face:SetPoint("BOTTOMRIGHT", -1, 1 + tier.drop)
        cap.face:SetColorTexture(paint.face[1], paint.face[2], paint.face[3], 1)
        cap.shine:SetColorTexture(paint.shine[1], paint.shine[2], paint.shine[3], 1)
        cap.drop:SetColorTexture(paint.drop[1], paint.drop[2], paint.drop[3], 1)
    end
    cap.text:ClearAllPoints()
    cap.text:SetPoint("CENTER", cap, "CENTER", 0, tier.drop / 2)
    cap:Show()
    return width
end

-- A centred row of caps in the well. items: { words, look }; joined puts "+"
-- between them. Takes the largest tier that fits.
local function CapRow(face, items, tiers, joined, y)
    local well = face.well
    local tier, widths, total
    for _, try in ipairs(tiers) do
        tier, widths, total = try, {}, 0
        local gap = joined and try.gap or 6
        for index, item in ipairs(items) do
            local cap = face.caps[index]
            if not cap then cap = MakeCap(face, well); face.caps[index] = cap end
            widths[index] = SetCap(cap, item[1], try, item[2])
            total = total + widths[index] + (index > 1 and gap or 0)
        end
        if total <= INNER - 20 then break end
    end
    local gap = joined and tier.gap or 6
    local x = (INNER - total) / 2
    for index = 1, #items do
        local cap = face.caps[index]
        cap:ClearAllPoints()
        cap:SetPoint("LEFT", well, "LEFT", x, y)
        x = x + widths[index]
        if joined and index < #items then
            local plus = face.pluses[index]
            if not plus then
                plus = K.Font(well, 14, C.muted)
                plus:SetText("+")
                face.pluses[index] = plus
            end
            Resize(plus, math.max(11, tier.font - 4))
            plus:ClearAllPoints()
            plus:SetPoint("CENTER", well, "LEFT", x + gap / 2, y + tier.drop / 2)
            plus:Show()
        end
        x = x + gap
    end
end

local function HideCaps(face, from, plusFrom)
    for index = from, #face.caps do face.caps[index]:Hide() end
    for index = plusFrom, #face.pluses do face.pluses[index]:Hide() end
end

-- Chips ------------------------------------------------------------------------
local function ChipText(info)
    if info.kind == "pad" and info.bar then return (info.short or "") .. "  B" .. info.bar end
    return info.short or info.key or ""
end

local function MakeChip(face, index)
    local panel, view, smooth = face.panel, face.view, not face.retro
    local chip = Plate(face, face.root, "", 60, CHIP_H, "pill", true)
    chip.label:ClearAllPoints()
    chip.label:SetPoint("LEFT", smooth and 26 or 23, 0)
    chip.keyGlyph = Glyph(face, chip, "miniKey", 14)
    chip.keyGlyph:SetPoint("LEFT", smooth and 7 or 6, 0)
    chip.padGlyph = Glyph(face, chip, "miniPad", 14)
    chip.padGlyph:SetPoint("LEFT", smooth and 7 or 6, 0)
    chip.ring = MakeRing(face, chip, 12)
    chip.ring:SetPoint("LEFT", smooth and 8 or 6, 0)

    chip:SetScript("OnClick", function(self)
        local info = self.info
        if not info then return end
        if panel:IsListening() then panel:StopListening(true) end
        if info.kind == "click" and info.scope then
            panel:SetScope(info.scope ~= "HARM", info.scope ~= "HELP")
        elseif info.kind == "pad" and info.bar then
            panel:SetBar(info.bar)
        end
        -- Picked last: the refreshes above still ran in the old mode.
        view.selectedKey, view.selectedIndex, view.addFrom = info.key, self.index, nil
        panel:SetMode(info.kind)
    end)

    local x = CreateFrame("Button", nil, chip)
    x:SetSize(smooth and 20 or 18, CHIP_H)
    x:SetPoint("RIGHT", smooth and -3 or -1, 0)
    if smooth then
        x.glyph = Unsnap(Art(x, "OVERLAY", 0, "Icons\\" .. ICONS.close))
        x.glyph:SetSize(10, 10)
    else
        x.glyph = x:CreateTexture(nil, "OVERLAY")
        x.glyph:SetAtlas("uitools-icon-close")
        x.glyph:SetSize(9, 9)
    end
    x.glyph:SetPoint("CENTER")
    x:SetScript("OnEnter", function(self) self.glyph:SetVertexColor(C.red[1], C.red[2], C.red[3], 1) end)
    x:SetScript("OnLeave", function(self) self.glyph:SetVertexColor(C.muted[1], C.muted[2], C.muted[3], 0.9) end)
    x:SetScript("OnClick", function()
        if chip.info then panel:Remove(chip.info.key) end
    end)
    Tip(x, "Remove")
    chip.x = x
    chip.index = index
    face.chips[index] = chip
    return chip
end

local function SetChip(face, chip, info, selected, locked)
    chip.info = info
    chip.label:SetText(ChipText(info))
    Ink(chip.label, PlateInk(face, selected, face.bright, C.text))
    chip.keyGlyph:SetShown(info.kind == "key")
    chip.padGlyph:SetShown(info.kind == "pad")
    chip.ring:SetShown(info.kind == "click")
    local tint = PlateInk(face, selected, face.bright, C.muted)
    if info.kind == "key" then
        TintGlyph(chip.keyGlyph, tint)
    elseif info.kind == "pad" then
        TintGlyph(chip.padGlyph, tint)
    else
        SetRing(chip.ring, info.scope)
    end
    chip.x.glyph:SetVertexColor(C.muted[1], C.muted[2], C.muted[3], 0.9)
    K.SetButtonEnabled(chip.x, not locked)
    SetPlate(chip, selected)
    local width = (face.retro and 23 or 26) + math.ceil(chip.label:GetStringWidth() or 0) + 4 + (face.retro and 19 or 23)
    chip:SetSize(math.min(width, INNER), CHIP_H)
    chip:Show()
    return chip:GetWidth()
end

-- The dashed "+": own textures, so no skin turns it into a solid button.
local function MakeAdd(face)
    local add = CreateFrame("Button", nil, face.root)
    add:SetSize(CHIP_H, CHIP_H)
    if face.retro then
        add.fill = Solid(add, "BACKGROUND", 0, C.amber, 0.16)
        add.fill:SetAllPoints(add)
        add.dashes = {}
        local function Dash(point, x, y, w, h)
            local t = Solid(add, "BORDER", 0, WHITE)
            t:SetPoint(point, x, y)
            t:SetSize(w, h)
            add.dashes[#add.dashes + 1] = t
        end
        for _, at in ipairs({ 0, 7, 13, 20 }) do
            Dash("TOPLEFT", at, 0, 4, 1)
            Dash("BOTTOMLEFT", at, 0, 4, 1)
            Dash("TOPLEFT", 0, -at, 1, 4)
            Dash("TOPRIGHT", 0, -at, 1, 4)
        end
        add.plus = K.Font(add, 15, C.amber)
        add.plus:SetPoint("CENTER", 0, 0)
        add.plus:SetText("+")
    else
        add.smooth = true
        add.fill = Art(add, "BACKGROUND", 0, "Panel\\Round")
        add.fill:SetPoint("TOPLEFT", 2, -2)
        add.fill:SetPoint("BOTTOMRIGHT", -2, 2)
        add.dash = Art(add, "BORDER", 0, "Panel\\Dash")
        add.dash:SetAllPoints(add)
        add.glyph = Glyph(face, add, "plus", 12)
        add.glyph:SetPoint("CENTER", 0, 0)
    end
    add.fill:Hide()
    add:SetScript("OnEnter", function(self) self.hovered = true; self.fill:Show() end)
    add:SetScript("OnLeave", function(self) self.hovered = false; self.fill:SetShown(self.on or false) end)
    add:SetScript("OnClick", function() face.panel:Listen(nil) end)
    Tip(add, "Add")
    return add
end

local function SetAdd(face, add, on)
    add.on = on
    add.fill:SetShown(on or add.hovered or false)
    if add.smooth then
        Tint(add.fill, C.amber, 0.16)
        Tint(add.dash, on and face.bright or C.amberMuted, 1)
        TintGlyph(add.glyph, on and face.bright or C.amber)
    else
        local color = on and BRIGHT or C.amberMuted
        for _, t in ipairs(add.dashes) do t:SetVertexColor(color[1], color[2], color[3], 1) end
    end
end

-- The well ----------------------------------------------------------------------
-- Listening, smooth: the gold glow breathes.
local function Pulse(well)
    local beat = 0.72 + 0.28 * math.sin((GetTime and GetTime() or 0) * 3.4)
    well.glowOut:Tint(C.amber, 0.34 * beat)
    well.glowIn:Tint(C.amber, 0.15 * beat)
end

local function MakeWell(face, root)
    local panel = face.panel
    local well = CreateFrame("Button", nil, root, face.retro and "BackdropTemplate" or nil)
    well:SetSize(INNER, face.wellH)
    if face.retro then
        well.bindCardsLegacyRole = "panel"
        K.Skin(well, C.slot, C.faint)
        well.shade = Solid(well, "BACKGROUND", 1, { 0, 0, 0, 0.42 })
        well.shade:SetPoint("TOPLEFT", 3, -3)
        well.shade:SetPoint("BOTTOMRIGHT", -3, 3)
        well.hover = Solid(well, "BACKGROUND", 2, { 1, 0.9, 0.6, 0.05 })
        well.hover:SetPoint("TOPLEFT", 3, -3)
        well.hover:SetPoint("BOTTOMRIGHT", -3, 3)
        well.glow = Solid(well, "BACKGROUND", 3, C.amber, 0.13)
        well.glow:SetPoint("TOPLEFT", 3, -3)
        well.glow:SetPoint("BOTTOMRIGHT", -3, 3)
        well.rim = {}
        for index, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
            local t = Solid(well, "BORDER", 3, C.amber, 0.95)
            local flat = index <= 2
            t:SetPoint(flat and side .. "LEFT" or "TOP" .. side, well, flat and side .. "LEFT" or "TOP" .. side,
                flat and 2 or (side == "LEFT" and 2 or -2), flat and (side == "TOP" and -2 or 2) or -2)
            t:SetPoint(flat and side .. "RIGHT" or "BOTTOM" .. side, well, flat and side .. "RIGHT" or "BOTTOM" .. side,
                flat and -2 or (side == "LEFT" and 2 or -2), flat and (side == "TOP" and -2 or 2) or 2)
            if flat then t:SetHeight(2) else t:SetWidth(2) end
            well.rim[index] = t
        end
        local pulse = well.glow.CreateAnimationGroup and well.glow:CreateAnimationGroup()
        local fade = pulse and pulse.CreateAnimation and pulse:CreateAnimation("Alpha")
        if fade and fade.SetFromAlpha and fade.SetToAlpha and pulse.SetLooping then
            fade:SetFromAlpha(1)
            fade:SetToAlpha(0.35)
            fade:SetDuration(0.9)
            if fade.SetSmoothing then fade:SetSmoothing("IN_OUT") end
            pulse:SetLooping("BOUNCE")
            well.pulse = pulse
        end
    else
        well.smooth = true
        well.glowOut = MakeSlice(well, "BACKGROUND", 0, SHAPES.boxGlow):Fit(well)
        well.fill = MakeSlice(well, "BACKGROUND", 1, SHAPES.box):Fit(well)
        well.shade = MakeSlice(well, "BACKGROUND", 2, SHAPES.boxShade):Fit(well)
        well.hover = MakeSlice(well, "BACKGROUND", 3, SHAPES.box):Fit(well)
        well.glowIn = MakeSlice(well, "BACKGROUND", 4, SHAPES.boxGlowIn):Fit(well)
        well.edge = MakeSlice(well, "BORDER", 0, SHAPES.boxRim):Fit(well)
    end
    well.hover:Hide()
    well.hint = K.Font(well, 10, C.muted)
    well.hint:SetPoint("BOTTOM", 0, 11)
    well.prompt = K.Font(well, 14, BRIGHT)
    well.esc = MakeCap(face, well)
    well.cancel = K.Font(well, 11, C.muted)
    well.cancel:SetText("Cancel")
    -- Click-cast: who the caps land on, on the first cap's corner.
    well.ring = MakeRing(face, well, face.retro and 16 or 20)
    well.ring:SetFrameLevel(well:GetFrameLevel() + 4)
    well.ring:Hide()
    well:SetScript("OnEnter", function(self) self.hover:SetShown(self.canClick or false) end)
    well:SetScript("OnLeave", function(self) self.hover:Hide() end)
    well:SetScript("OnClick", function(self)
        if not self.canClick or panel:IsListening() then return end
        panel:Listen(self.target)
    end)
    return well
end

local function LightWell(well, lit)
    if well.smooth then
        well.fill:Tint(C.slot)
        well.shade:Tint(BLACK, INK.light and 0.30 or 1)
        well.hover:Tint(C.amber, 0.06)
        well.edge:Tint(lit and C.amber or C.border, lit and 1 or nil)
        well.glowOut:SetShown(lit)
        well.glowIn:SetShown(lit)
        if lit then Pulse(well) end
        if (well.pulsing or false) ~= lit then
            well.pulsing = lit
            well:SetScript("OnUpdate", lit and Pulse or nil)
        end
        return
    end
    well.glow:SetShown(lit)
    for _, t in ipairs(well.rim) do t:SetShown(lit) end
    well:SetBackdropBorderColor(unpack(lit and C.amber or C.faint))
    if well.pulse then
        if lit then
            if not well.pulse:IsPlaying() then well.pulse:Play() end
        else
            well.pulse:Stop()
        end
    end
end

-- Toolbar -----------------------------------------------------------------------
local function MakeCell(face, root, spec)
    local cell = CreateFrame("Button", nil, root)
    cell:SetSize(80, TOOL_H)
    cell.id = spec.id
    cell.hover = Solid(cell, "BACKGROUND", 2, WHITE, 0.05)
    cell.hover:SetAllPoints(cell)
    cell.hover:Hide()
    cell.mark = Solid(cell, "ARTWORK", 0, C.amber)
    cell.mark:SetSize(18, 2)
    cell.mark:SetPoint("TOP", 0, -1)
    cell.mark:Hide()
    cell.glyph = Glyph(face, cell, spec.glyph, 16)
    cell.glyph:SetPoint("CENTER", cell, "TOP", 0, -16)
    cell.label = K.Font(cell, 11, C.muted)
    cell.label:SetPoint("BOTTOM", 0, 7)
    cell.label:SetText(spec.word)
    cell:SetScript("OnEnter", function(self) self.hover:Show() end)
    cell:SetScript("OnLeave", function(self) self.hover:Hide() end)
    return cell
end

local function PaintCell(cell, color, alpha)
    Ink(cell.label, color)
    TintGlyph(cell.glyph, color, alpha)
end

-- Build ------------------------------------------------------------------------
local function BuildFace(face, panel, root)
    local smooth = not face.retro
    face.caps, face.pluses, face.chips = {}, {}, {}

    -- Header: icon, name, rank. The engine's × sits at the top right.
    face.iconEdge = Solid(root, "BORDER", 0, C.amberMuted)
    face.iconEdge:SetSize(38, 38)
    face.iconEdge:SetPoint("TOPLEFT", PAD - 1, -11)
    face.iconBack = Solid(root, "BORDER", 1, { 0, 0, 0, 1 })
    face.iconBack:SetSize(36, 36)
    face.iconBack:SetPoint("TOPLEFT", PAD, -12)
    face.icon = root:CreateTexture(nil, "ARTWORK")
    face.icon:SetSize(34, 34)
    face.icon:SetPoint("CENTER", face.iconBack, "CENTER")
    face.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    face.name = K.Font(root, smooth and 16 or 15, C.text)
    face.name:SetWidth(W - PAD - 36 - 10 - 34)
    face.name:SetWordWrap(false)
    face.rank = K.Font(root, 11, C.muted)

    -- Mode: three icons in a tray, the picked one gold, its name beside them.
    if smooth then
        face.tray = CreateFrame("Frame", nil, root)
        face.tray:SetSize(148, 34)
        face.tray:SetPoint("TOPLEFT", PAD, -58)
        face.tray.fill = MakeSlice(face.tray, "BACKGROUND", 0, SHAPES.round):Fit(face.tray, 34)
        face.tray.rim = MakeSlice(face.tray, "BORDER", 0, SHAPES.roundRim):Fit(face.tray, 34)
    end
    face.modeButtons = {}
    for index, mode in ipairs(MODES) do
        local b
        if smooth then
            b = Plate(face, root, "", 46, 28, "seg")
            b:SetPoint("TOPLEFT", PAD + 3 + (index - 1) * 48, -61)
        else
            b = Plate(face, root, "", 44, 30)
            b:SetPoint("TOPLEFT", PAD + (index - 1) * 46, -58)
        end
        b.glyph = Glyph(face, b, mode.id, 24)
        b.glyph:SetPoint("CENTER", 0, 0)
        b:SetScript("OnClick", function() panel:SetMode(mode.id) end)
        Tip(b, mode.name)
        face.modeButtons[mode.id] = b
    end
    face.modeName = K.Font(root, 14, C.amber)
    face.modeName:SetPoint("LEFT", face.modeButtons.pad, "RIGHT", smooth and 15 or 12, 0)

    -- Click-cast: who it lands on. On a picked click-cast the toggles change
    -- that binding at once; else they set the next capture.
    local function Scope(which)
        return function()
            if face.scopeKey then
                panel:ToggleBindingScope(face.scopeKey, which)
            else
                panel:ToggleScope(which)
            end
        end
    end
    face.friendly = Plate(face, root, "Friendly", 84, 22, "pill")
    face.friendly:SetScript("OnClick", Scope("friendly"))
    face.hostile = Plate(face, root, "Hostile", 84, 22, "pill")
    face.hostile:SetPoint("LEFT", face.friendly, "RIGHT", smooth and 6 or 4, 0)
    face.hostile:SetScript("OnClick", Scope("hostile"))
    face.native = K.Font(root, 11, C.amber)
    face.native:SetWidth(INNER)
    face.native:SetWordWrap(true)

    -- Gamepad: which bar.
    face.bars = {}
    for bar = 1, 3 do
        local b = Plate(face, root, "Bar " .. bar, 54, 22, "pill")
        if bar > 1 then b:SetPoint("LEFT", face.bars[bar - 1], "RIGHT", smooth and 6 or 4, 0) end
        b:SetScript("OnClick", function() panel:SetBar(bar) end)
        face.bars[bar] = b
    end

    -- The well: the binding as key caps; a click rebinds it.
    face.well = MakeWell(face, root)

    -- Combat: the lock bar takes the well's place.
    local lock = CreateFrame("Frame", nil, root, face.retro and "BackdropTemplate" or nil)
    face.lock = lock
    lock:SetSize(INNER, LOCK_H)
    if smooth then
        lock.fill = MakeSlice(lock, "BACKGROUND", 1, SHAPES.box):Fit(lock)
        lock.shade = MakeSlice(lock, "BACKGROUND", 2, SHAPES.boxShade):Fit(lock)
        lock.edge = MakeSlice(lock, "BORDER", 0, SHAPES.boxRim):Fit(lock)
    else
        lock.bindCardsLegacyRole = "panel"
        K.Skin(lock, C.slot, C.amberFaint)
        lock.shade = Solid(lock, "BACKGROUND", 1, { 0, 0, 0, 0.42 })
        lock.shade:SetPoint("TOPLEFT", 3, -3)
        lock.shade:SetPoint("BOTTOMRIGHT", -3, 3)
    end
    lock.text = K.Font(lock, 13, C.amber)
    lock.text:SetText("Locked in combat")
    lock.glyph = Glyph(face, lock, "lock", 16)

    -- Chips.
    face.chipsLabel = K.Font(root, 11, C.muted)
    face.chipsLabel:SetText("Bindings")
    face.add = MakeAdd(face)
    face.full = K.Font(root, 11, C.muted)

    -- Toolbar: Icon, Macro, Highest rank, Remove.
    face.footShade = Solid(root, "BACKGROUND", 1, { 0, 0, 0, 0.28 })
    face.footLine = K.Divider(root)
    face.cells, face.cellLines = {}, {}
    for index, spec in ipairs(CELLS) do
        face.cells[spec.id] = MakeCell(face, root, spec)
        if index > 1 then
            face.cellLines[index - 1] = K.Divider(root, true)
            face.cellLines[index - 1]:SetHeight(TOOL_H - 1)
        end
    end
    face.cells.icon:SetScript("OnClick", function() panel:Icon() end)
    face.cells.macro:SetScript("OnClick", function(self) panel:Macro(self) end)
    face.cells.rank:SetScript("OnClick", function() panel:ToggleRank() end)
    face.cells.remove:SetScript("OnClick", function() panel:RemoveTile() end)
end

-- The engine builds the view once; a face follows on the first Refresh.
local function Build(view)
    view.faces = {}
end

local function Face(view)
    local retro = Retro() and true or false
    local id = retro and "retro" or "smooth"
    local face = view.faces[id]
    if not face then
        face = { id = id, retro = retro, view = view, panel = view.panel,
            tiers = retro and RETRO_TIERS or TIERS, wellH = retro and 116 or 124, bright = retro and BRIGHT or INK.bright }
        face.fit = { face.tiers.big, face.tiers.mid, face.tiers.small }
        face.root = CreateFrame("Frame", nil, view.root)
        face.root:SetAllPoints(view.root)
        BuildFace(face, view.panel, face.root)
        view.faces[id] = face
    end
    for _, other in pairs(view.faces) do other.root:SetShown(other == face) end
    view.face = face
    return face
end

-- Which binding the well shows: always one of the current mode's kind (the
-- caps rebind in that kind), the one being changed while listening, none
-- while adding.
local function Selected(view, state)
    local id = K.EntryID and K.EntryID(state.entry) or state.label
    if view.entryID ~= id then
        view.entryID, view.selectedKey, view.selectedIndex, view.addFrom = id, nil, nil, nil
    end
    local list, listening = state.bindings, state.listening
    if listening then
        if listening.target then
            view.selectedKey, view.addFrom = listening.target, nil
        else
            view.addFrom = view.addFrom or #list
        end
    elseif view.addFrom then
        if #list > view.addFrom then view.selectedKey = list[#list].key end -- the one just added
        view.addFrom = nil
    end
    local found, at
    for index, info in ipairs(list) do
        if info.key == view.selectedKey then found, at = info, index; break end
    end
    if not found and view.selectedIndex and list[view.selectedIndex] then -- replaced in place
        found, at = list[view.selectedIndex], view.selectedIndex
    end
    local changing = listening and listening.target
    if found and found.kind ~= state.mode and found.key ~= changing then found = nil end
    if not found then
        for index, info in ipairs(list) do
            if info.kind == state.mode then found, at = info, index; break end
        end
    end
    if listening and not listening.target then return nil end -- adding: keep what was picked for after
    view.selectedKey, view.selectedIndex = found and found.key or nil, found and at or nil
    return found
end

local function Place(region, root, x, y)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", root, "TOPLEFT", x, -y)
end

local PROMPTS = { key = "Press a key", click = "Click a button", pad = "Hold LT/RT, press a button" }

local function RefreshWell(face, state, selected)
    local well, listening, tiers = face.well, state.listening, face.tiers
    well.target = selected and selected.key or nil
    well.canClick = not state.locked and not listening and (selected ~= nil or state.canAdd)
    K.SetButtonEnabled(well, listening ~= nil or well.canClick)
    if not well.canClick then well.hover:Hide() end

    local lit = listening ~= nil
    LightWell(well, lit)
    well.prompt:SetShown(lit)
    well.esc:SetShown(lit)
    well.cancel:SetShown(lit)
    well.hint:SetShown(not lit)
    well.ring:Hide()

    if listening then
        face.panel:SetCatcherRegion(well)
        local items
        if state.mode == "pad" then
            items = { { "LT", listening.padLT and "lit" or "dim" }, { "RT", listening.padRT and "lit" or "dim" } }
        else
            local mods = listening.mods or {}
            items = { { "Shift", mods.SHIFT and "lit" or "dim" }, { "Ctrl", mods.CTRL and "lit" or "dim" },
                { "Alt", mods.ALT and "lit" or "dim" } }
        end
        CapRow(face, items, { tiers.mid }, false, well.smooth and 32 or 30)
        HideCaps(face, #items + 1, 1)
        well.prompt:SetText(PROMPTS[state.mode] or PROMPTS.key)
        Ink(well.prompt, face.bright)
        well.prompt:ClearAllPoints()
        well.prompt:SetPoint("CENTER", 0, -6)
        local escWidth = SetCap(well.esc, "Esc", tiers.small, "dim")
        local total = escWidth + 6 + math.ceil(well.cancel:GetStringWidth() or 0)
        well.esc:ClearAllPoints()
        well.esc:SetPoint("BOTTOMLEFT", well, "BOTTOMLEFT", (INNER - total) / 2, well.smooth and 8 or 10)
        well.cancel:ClearAllPoints()
        well.cancel:SetPoint("LEFT", well.esc, "RIGHT", 6, 1)
        return
    end

    local rowY = well.smooth and 10 or 8
    if selected then
        local items = {}
        for index, words in ipairs(selected.caps or {}) do items[index] = { words, "lit" } end
        if #items == 0 then items[1] = { selected.short or selected.key or "?", "lit" } end
        CapRow(face, items, face.fit, true, rowY)
        HideCaps(face, #items + 1, #items)
        well.hint:SetText("REBIND")
        if selected.kind == "click" then
            SetRing(well.ring, selected.scope)
            well.ring:ClearAllPoints()
            well.ring:SetPoint("CENTER", face.caps[1], "BOTTOMLEFT", 3, 3)
            well.ring:Show()
        end
    else
        CapRow(face, { { "+", "dash" } }, { tiers.big }, false, rowY)
        HideCaps(face, 2, 1)
        well.hint:SetText(state.canAdd and "ADD" or (state.count .. " of " .. state.max))
    end
end

local function Refresh(view, state)
    local face = Face(view)
    local root, bright = face.root, face.bright
    local smooth = not face.retro
    local locked = state.locked and true or false
    local selected = Selected(view, state)
    local y
    RefreshInks()

    -- Header.
    face.icon:SetTexture(state.icon)
    face.name:SetText(state.name or state.label or "")
    face.name:ClearAllPoints()
    face.rank:ClearAllPoints()
    if state.rank and state.rank ~= "" then
        face.name:SetPoint("TOPLEFT", root, "TOPLEFT", PAD + 46, -14)
        face.rank:SetPoint("TOPLEFT", face.name, "BOTTOMLEFT", 0, -3)
        face.rank:SetText(state.rank)
        face.rank:Show()
    else
        face.name:SetPoint("LEFT", face.iconBack, "RIGHT", 10, 0)
        face.rank:Hide()
    end

    -- Mode.
    if face.tray then
        face.tray.fill:Tint(C.slot)
        face.tray.rim:Tint(C.border)
    end
    for _, mode in ipairs(MODES) do
        local b, on = face.modeButtons[mode.id], state.mode == mode.id
        SetPlate(b, on)
        TintGlyph(b.glyph, PlateInk(face, on, bright, C.muted))
        K.SetButtonEnabled(b, not locked)
        if on then face.modeName:SetText(mode.name) end
    end
    y = smooth and 58 + 34 + 10 or 58 + 30 + 8

    -- Click-cast scope, the Click Casting clash. A picked click-cast shows its
    -- own scope and the toggles re-save it.
    local click = state.mode == "click"
    face.friendly:SetShown(click)
    face.hostile:SetShown(click)
    local clicks = click and state.nativeClicks or nil
    local clash = clicks ~= nil and #clicks > 0
    face.native:SetShown(clash)
    face.scopeKey = click and selected and selected.kind == "click" and selected.key or nil
    if click then
        local friendly, hostile = state.friendly, state.hostile
        if face.scopeKey then friendly, hostile = selected.scope ~= "HARM", selected.scope ~= "HELP" end
        Place(face.friendly, root, PAD, y)
        SetPlate(face.friendly, friendly, C.hoverFriendly, true)
        SetPlate(face.hostile, hostile, C.hoverHostile, true)
        Ink(face.friendly.label, PlateInk(face, friendly, WHITE, C.muted))
        Ink(face.hostile.label, PlateInk(face, hostile, WHITE, C.muted))
        K.SetButtonEnabled(face.friendly, not locked)
        K.SetButtonEnabled(face.hostile, not locked)
        y = y + 22 + 8
        if clash then
            face.native:SetText("Click Casting uses: " .. table.concat(clicks, ", "))
            Place(face.native, root, PAD, y)
            y = y + math.ceil(face.native:GetStringHeight() or 12) + 8
        end
    end

    -- Gamepad bar.
    local pad = state.mode == "pad"
    for bar, b in ipairs(face.bars) do
        b:SetShown(pad)
        if pad then
            SetPlate(b, state.bar == bar)
            Ink(b.label, PlateInk(face, state.bar == bar, bright, C.text))
            K.SetButtonEnabled(b, not locked)
        end
    end
    if pad then
        Place(face.bars[1], root, PAD, y)
        y = y + 22 + 8
    end

    -- The well, or the lock bar.
    face.well:SetShown(not locked)
    face.lock:SetShown(locked)
    if locked then
        Place(face.lock, root, PAD, y)
        local lock = face.lock
        if smooth then
            lock.fill:Tint(C.slot)
            lock.shade:Tint(BLACK, INK.light and 0.30 or 1)
            lock.edge:Tint(C.amberMuted)
        end
        TintGlyph(lock.glyph, C.amber)
        local total = lock.glyph:GetWidth() + 8 + math.ceil(lock.text:GetStringWidth() or 0)
        lock.glyph:ClearAllPoints()
        lock.glyph:SetPoint("LEFT", lock, "LEFT", (INNER - total) / 2, 0)
        lock.text:ClearAllPoints()
        lock.text:SetPoint("LEFT", lock.glyph, "RIGHT", 8, 0)
        y = y + LOCK_H + 10
    else
        Place(face.well, root, PAD, y)
        RefreshWell(face, state, selected)
        y = y + face.wellH + 10
    end

    -- Chips: every binding, then the dashed plus (or "8 of 8").
    Place(face.chipsLabel, root, PAD, y + 6)
    local x = math.ceil(face.chipsLabel:GetStringWidth() or 0) + 10
    local function Flow(region, width)
        if x > 0 and x + width > INNER then x, y = 0, y + CHIP_H + CHIP_GAP end
        Place(region, root, PAD + x, y)
        x = x + width + CHIP_GAP
    end
    for index, info in ipairs(state.bindings) do
        local chip = face.chips[index] or MakeChip(face, index)
        Flow(chip, SetChip(face, chip, info, selected ~= nil and selected.key == info.key, locked))
    end
    for index = #state.bindings + 1, #face.chips do
        face.chips[index].info = nil
        face.chips[index]:Hide()
    end
    local adding = state.listening ~= nil and state.listening.target == nil
    face.add:SetShown(state.canAdd)
    face.full:SetShown(not state.canAdd)
    if state.canAdd then
        Flow(face.add, CHIP_H)
        SetAdd(face, face.add, adding)
        K.SetButtonEnabled(face.add, not locked)
    else
        face.full:SetText(state.count .. " of " .. state.max)
        local width = math.ceil(face.full:GetStringWidth() or 0)
        if x > 0 and x + width > INNER then x, y = 0, y + CHIP_H + CHIP_GAP end
        Place(face.full, root, PAD + x + 2, y + 6)
    end
    y = y + CHIP_H + 12

    -- Toolbar: Icon, Macro (spells and macros), Highest rank (spells), Remove.
    face.footLine:ClearAllPoints()
    face.footLine:SetPoint("TOPLEFT", root, "TOPLEFT", 4, -y)
    face.footLine:SetPoint("TOPRIGHT", root, "TOPRIGHT", -4, -y)
    face.footShade:ClearAllPoints()
    face.footShade:SetPoint("TOPLEFT", root, "TOPLEFT", 4, -y)
    face.footShade:SetPoint("BOTTOMRIGHT", root, "BOTTOMRIGHT", -4, 4)
    local cells = face.cells
    local highest = state.highestRank and true or false
    cells.icon.show, cells.macro.show = true, state.macroAction ~= nil
    cells.rank.show, cells.remove.show = state.isSpell and true or false, true
    local weight = 0
    for _, spec in ipairs(CELLS) do
        if cells[spec.id].show then weight = weight + spec.weight end
    end
    local unit, at, shown = (W - 8) / weight, 4, 0
    for _, line in ipairs(face.cellLines) do line:Hide() end
    for _, spec in ipairs(CELLS) do
        local cell = cells[spec.id]
        cell:SetShown(cell.show)
        if cell.show then
            local width = unit * spec.weight
            cell:SetSize(width, TOOL_H)
            Place(cell, root, at, y)
            if shown > 0 then
                local line = face.cellLines[shown]
                Place(line, root, at, y + 1)
                line:Show()
            end
            K.SetButtonEnabled(cell, not locked)
            at, shown = at + width, shown + 1
        end
    end
    cells.icon.label:SetText(state.manualIcon and "Auto icon" or "Icon")
    PaintCell(cells.icon, C.text, 0.85)
    PaintCell(cells.macro, C.text, 0.85)
    cells.rank.on = highest
    cells.rank.mark:SetShown(highest)
    cells.rank.mark:SetColorTexture(C.amber[1], C.amber[2], C.amber[3], 1)
    PaintCell(cells.rank, highest and bright or C.muted, 1)
    PaintCell(cells.remove, C.red, 1)
    y = y + TOOL_H + 4

    return W, y
end

UI.BindPanelViews.A = {
    name = "Keycap",
    width = W,
    anchor = "free",
    Build = Build,
    Refresh = Refresh,
}
