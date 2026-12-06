-- Binding panel, look A · Keycap: icon and name, a three-icon mode toggle, a
-- dark well with large parchment key caps (click them to rebind), a chip per
-- binding, small upkeep below. Contract: docs/BIND-PANEL.md.
local _, private = ...
local BindCards = _G.BindCards or private
local UI = BindCards and BindCards.UI
if not UI or not UI.Kit or not UI.BindPanelViews then return end
local K = UI.Kit
local C = K.C

local W, PAD = 340, 14
local INNER = W - PAD * 2
local WELL_H, LOCK_H = 116, 40
local CHIP_H, CHIP_GAP = 24, 6

-- Fixed inks: parchment caps read the same in every skin.
local PAPER = { face = { 0.93, 0.86, 0.69 }, shine = { 1, 0.97, 0.87 }, drop = { 0.48, 0.37, 0.20 }, ink = { 0.16, 0.10, 0.05, 1 } }
local DIM = { face = { 0.17, 0.13, 0.09 }, shine = { 0.31, 0.24, 0.16 }, drop = { 0.07, 0.05, 0.03 }, ink = { 0.60, 0.53, 0.42, 1 } }
local HOLE = { 0.06, 0.04, 0.03, 1 }
local BRIGHT = { 1, 0.91, 0.65, 1 }
local WHITE = { 1, 1, 1, 1 }

-- Cap sizes, largest that fits: height, font, side padding, least width, drop.
local TIERS = {
    big = { h = 40, font = 18, pad = 13, min = 40, drop = 4, gap = 20 },
    mid = { h = 32, font = 14, pad = 9, min = 32, drop = 3, gap = 16 },
    small = { h = 24, font = 11, pad = 7, min = 24, drop = 2, gap = 12 },
}
local FIT = { TIERS.big, TIERS.mid, TIERS.small }

local MODES = {
    { id = "key", name = "Key" },
    { id = "click", name = "Click-cast" },
    { id = "pad", name = "Gamepad" },
}

-- Glyphs from small colour textures: { x, y, w, h, hole }, origin top left.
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
}

local function Solid(parent, layer, sub, color, alpha)
    local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
    t:SetColorTexture(color[1], color[2], color[3], alpha or color[4] or 1)
    return t
end

local function Glyph(parent, name)
    local spec = GLYPHS[name]
    local g = CreateFrame("Frame", nil, parent)
    g:SetSize(spec.w, spec.h)
    g.ink = {}
    for _, r in ipairs(spec) do
        local t = Solid(g, r[5] and "OVERLAY" or "ARTWORK", 0, r[5] and HOLE or WHITE)
        t:SetPoint("TOPLEFT", r[1], -r[2])
        t:SetSize(r[3], r[4])
        if not r[5] then g.ink[#g.ink + 1] = t end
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

-- "On" for a Kit button in any skin: an own fill, plus the flat border.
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

-- Key caps ---------------------------------------------------------------------
local function MakeCap(parent)
    local cap = CreateFrame("Frame", nil, parent)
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
    cap.text = K.Font(cap, 18, PAPER.ink)
    cap.text:SetJustifyH("CENTER")
    return cap
end

local function SetCap(cap, words, tier, lit)
    local look = lit and PAPER or DIM
    Resize(cap.text, tier.font)
    cap.text:SetText(words)
    Ink(cap.text, look.ink)
    local width = math.max(tier.min, math.ceil(cap.text:GetStringWidth() or 0) + tier.pad * 2)
    cap:SetSize(width, tier.h + tier.drop)
    cap.face:ClearAllPoints()
    cap.face:SetPoint("TOPLEFT", 1, -1)
    cap.face:SetPoint("BOTTOMRIGHT", -1, 1 + tier.drop)
    cap.face:SetColorTexture(look.face[1], look.face[2], look.face[3], 1)
    cap.shine:SetColorTexture(look.shine[1], look.shine[2], look.shine[3], 1)
    cap.drop:SetColorTexture(look.drop[1], look.drop[2], look.drop[3], 1)
    cap.text:ClearAllPoints()
    cap.text:SetPoint("CENTER", cap, "CENTER", 0, tier.drop / 2)
    cap:Show()
    return width
end

-- A centred row of caps in the well. items: { words, lit }; joined puts "+"
-- between them. Takes the largest tier that fits.
local function CapRow(view, items, tiers, joined, y)
    local well = view.well
    local tier, widths, total
    for _, try in ipairs(tiers) do
        tier, widths, total = try, {}, 0
        local gap = joined and try.gap or 6
        for index, item in ipairs(items) do
            local cap = view.caps[index]
            if not cap then cap = MakeCap(well); view.caps[index] = cap end
            widths[index] = SetCap(cap, item[1], try, item[2])
            total = total + widths[index] + (index > 1 and gap or 0)
        end
        if total <= INNER - 20 then break end
    end
    local gap = joined and tier.gap or 6
    local x = (INNER - total) / 2
    for index = 1, #items do
        local cap = view.caps[index]
        cap:ClearAllPoints()
        cap:SetPoint("LEFT", well, "LEFT", x, y)
        x = x + widths[index]
        if joined and index < #items then
            local plus = view.pluses[index]
            if not plus then
                plus = K.Font(well, 14, C.muted)
                plus:SetText("+")
                view.pluses[index] = plus
            end
            Resize(plus, math.max(11, tier.font - 4))
            plus:ClearAllPoints()
            plus:SetPoint("CENTER", well, "LEFT", x + gap / 2, y + tier.drop / 2)
            plus:Show()
        end
        x = x + gap
    end
end

local function HideCaps(view, from, plusFrom)
    for index = from, #view.caps do view.caps[index]:Hide() end
    for index = plusFrom, #view.pluses do view.pluses[index]:Hide() end
end

-- Chips ------------------------------------------------------------------------
local function ChipText(info)
    if info.kind == "pad" and info.bar then return (info.short or "") .. "  B" .. info.bar end
    return info.short or info.key or ""
end

local function MakeChip(view, index)
    local panel = view.panel
    local chip = Markable(K.Button(view.root, "", 60, CHIP_H))
    chip.label:ClearAllPoints()
    chip.label:SetPoint("LEFT", 23, 0)
    chip.keyGlyph = Glyph(chip, "miniKey")
    chip.keyGlyph:SetPoint("LEFT", 6, 0)
    chip.padGlyph = Glyph(chip, "miniPad")
    chip.padGlyph:SetPoint("LEFT", 6, 0)
    -- Click-cast: the reticle, friendly and hostile halves as on the tiles.
    chip.reticle = CreateFrame("Frame", nil, chip)
    chip.reticle:SetSize(12, 12)
    chip.reticle:SetPoint("LEFT", 6, 0)
    chip.left = chip.reticle:CreateTexture(nil, "ARTWORK")
    chip.left:SetTexture(K.HOVER_TEXTURE)
    chip.left:SetPoint("TOPLEFT")
    chip.left:SetPoint("BOTTOMRIGHT", chip.reticle, "BOTTOM")
    chip.left:SetTexCoord(0, 0.5, 0, 1)
    chip.right = chip.reticle:CreateTexture(nil, "ARTWORK")
    chip.right:SetTexture(K.HOVER_TEXTURE)
    chip.right:SetPoint("TOPLEFT", chip.reticle, "TOP")
    chip.right:SetPoint("BOTTOMRIGHT")
    chip.right:SetTexCoord(0.5, 1, 0, 1)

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
    x:SetSize(18, CHIP_H)
    x:SetPoint("RIGHT", -1, 0)
    x.glyph = x:CreateTexture(nil, "OVERLAY")
    x.glyph:SetAtlas("uitools-icon-close")
    x.glyph:SetSize(9, 9)
    x.glyph:SetPoint("CENTER")
    x:SetScript("OnEnter", function(self) self.glyph:SetVertexColor(C.red[1], C.red[2], C.red[3], 1) end)
    x:SetScript("OnLeave", function(self) self.glyph:SetVertexColor(C.muted[1], C.muted[2], C.muted[3], 0.9) end)
    x:SetScript("OnClick", function()
        if chip.info then panel:Remove(chip.info.key) end
    end)
    Tip(x, "Remove")
    chip.x = x
    chip.index = index
    view.chips[index] = chip
    return chip
end

local function SetChip(chip, info, selected, locked)
    chip.info = info
    chip.label:SetText(ChipText(info))
    Ink(chip.label, selected and BRIGHT or C.text)
    chip.keyGlyph:SetShown(info.kind == "key")
    chip.padGlyph:SetShown(info.kind == "pad")
    chip.reticle:SetShown(info.kind == "click")
    local tint = selected and BRIGHT or C.muted
    if info.kind == "key" then
        TintGlyph(chip.keyGlyph, tint)
    elseif info.kind == "pad" then
        TintGlyph(chip.padGlyph, tint)
    else
        local left = info.scope == "HARM" and C.hoverHostile or C.hoverFriendly
        local right = info.scope == "HELP" and C.hoverFriendly or C.hoverHostile
        chip.left:SetVertexColor(left[1], left[2], left[3])
        chip.right:SetVertexColor(right[1], right[2], right[3])
    end
    chip.x.glyph:SetVertexColor(C.muted[1], C.muted[2], C.muted[3], 0.9)
    K.SetButtonEnabled(chip.x, not locked)
    SetMark(chip, selected)
    local width = 23 + math.ceil(chip.label:GetStringWidth() or 0) + 4 + 18 + 1
    chip:SetSize(math.min(width, INNER), CHIP_H)
    chip:Show()
    return chip:GetWidth()
end

-- The dashed "+": own textures, so no skin turns it into a solid button.
local function MakeAdd(view)
    local add = CreateFrame("Button", nil, view.root)
    add:SetSize(CHIP_H, CHIP_H)
    add.fill = Solid(add, "BACKGROUND", 0, C.amber, 0.16)
    add.fill:SetAllPoints(add)
    add.fill:Hide()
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
    add:SetScript("OnEnter", function(self) self.hovered = true; self.fill:Show() end)
    add:SetScript("OnLeave", function(self) self.hovered = false; self.fill:SetShown(self.on or false) end)
    add:SetScript("OnClick", function() view.panel:Listen(nil) end)
    Tip(add, "Add")
    return add
end

local function SetAdd(add, on)
    add.on = on
    add.fill:SetShown(on or add.hovered or false)
    local color = on and BRIGHT or C.amberMuted
    for _, t in ipairs(add.dashes) do t:SetVertexColor(color[1], color[2], color[3], 1) end
end

-- Build ------------------------------------------------------------------------
local function Build(view, panel, root)
    view.caps, view.pluses, view.chips = {}, {}, {}

    -- Header: icon, name, rank. The engine's × sits at the top right.
    view.iconEdge = Solid(root, "BORDER", 0, C.amberMuted)
    view.iconEdge:SetSize(38, 38)
    view.iconEdge:SetPoint("TOPLEFT", PAD - 1, -11)
    view.iconBack = Solid(root, "BORDER", 1, { 0, 0, 0, 1 })
    view.iconBack:SetSize(36, 36)
    view.iconBack:SetPoint("TOPLEFT", PAD, -12)
    view.icon = root:CreateTexture(nil, "ARTWORK")
    view.icon:SetSize(34, 34)
    view.icon:SetPoint("CENTER", view.iconBack, "CENTER")
    view.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    view.name = K.Font(root, 15, C.text)
    view.name:SetWidth(W - PAD - 36 - 10 - 34)
    view.name:SetWordWrap(false)
    view.rank = K.Font(root, 11, C.muted)

    -- Mode: three icons, the active one filled, its name beside them.
    view.modeButtons = {}
    for index, mode in ipairs(MODES) do
        local b = Markable(K.Button(root, "", 44, 30))
        b:SetPoint("TOPLEFT", PAD + (index - 1) * 46, -58)
        b.glyph = Glyph(b, mode.id)
        b.glyph:SetPoint("CENTER", 0, 0)
        b:SetScript("OnClick", function() panel:SetMode(mode.id) end)
        Tip(b, mode.name)
        view.modeButtons[mode.id] = b
    end
    view.modeName = K.Font(root, 14, C.amber)
    view.modeName:SetPoint("LEFT", view.modeButtons.pad, "RIGHT", 12, 0)

    -- Click-cast: who it lands on.
    view.friendly = Markable(K.Button(root, "Friendly", 84, 22))
    view.friendly:SetScript("OnClick", function() panel:ToggleScope("friendly") end)
    view.hostile = Markable(K.Button(root, "Hostile", 84, 22))
    view.hostile:SetPoint("LEFT", view.friendly, "RIGHT", 4, 0)
    view.hostile:SetScript("OnClick", function() panel:ToggleScope("hostile") end)
    view.native = K.Font(root, 11, C.amber)
    view.native:SetWidth(INNER)
    view.native:SetWordWrap(true)

    -- Gamepad: which bar.
    view.bars = {}
    for bar = 1, 3 do
        local b = Markable(K.Button(root, "Bar " .. bar, 54, 22))
        if bar > 1 then b:SetPoint("LEFT", view.bars[bar - 1], "RIGHT", 4, 0) end
        b:SetScript("OnClick", function() panel:SetBar(bar) end)
        view.bars[bar] = b
    end

    -- The well: the binding as key caps; a click rebinds it.
    local well = CreateFrame("Button", nil, root, "BackdropTemplate")
    view.well = well
    well.bindCardsLegacyRole = "panel"
    well:SetSize(INNER, WELL_H)
    K.Skin(well, C.slot, C.faint)
    well.shade = Solid(well, "BACKGROUND", 1, { 0, 0, 0, 0.42 })
    well.shade:SetPoint("TOPLEFT", 3, -3)
    well.shade:SetPoint("BOTTOMRIGHT", -3, 3)
    well.hover = Solid(well, "BACKGROUND", 2, { 1, 0.9, 0.6, 0.05 })
    well.hover:SetPoint("TOPLEFT", 3, -3)
    well.hover:SetPoint("BOTTOMRIGHT", -3, 3)
    well.hover:Hide()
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
    if well.glow.CreateAnimationGroup then
        local pulse = well.glow:CreateAnimationGroup()
        local fade = pulse:CreateAnimation("Alpha")
        fade:SetFromAlpha(1)
        fade:SetToAlpha(0.35)
        fade:SetDuration(0.9)
        fade:SetSmoothing("IN_OUT")
        pulse:SetLooping("BOUNCE")
        well.pulse = pulse
    end
    well.hint = K.Font(well, 10, C.muted)
    well.hint:SetPoint("BOTTOM", 0, 11)
    well.prompt = K.Font(well, 14, BRIGHT)
    well.prompt:SetPoint("CENTER", 0, -6)
    well.esc = MakeCap(well)
    well.cancel = K.Font(well, 11, C.muted)
    well.cancel:SetText("Cancel")
    well:SetScript("OnEnter", function(self) self.hover:SetShown(self.canClick or false) end)
    well:SetScript("OnLeave", function(self) self.hover:Hide() end)
    well:SetScript("OnClick", function(self)
        if not self.canClick or panel:IsListening() then return end
        panel:Listen(self.target)
    end)

    -- Combat: the lock bar takes the well's place.
    local lock = CreateFrame("Frame", nil, root, "BackdropTemplate")
    view.lock = lock
    lock.bindCardsLegacyRole = "panel"
    lock:SetSize(INNER, LOCK_H)
    K.Skin(lock, C.slot, C.amberFaint)
    lock.shade = Solid(lock, "BACKGROUND", 1, { 0, 0, 0, 0.42 })
    lock.shade:SetPoint("TOPLEFT", 3, -3)
    lock.shade:SetPoint("BOTTOMRIGHT", -3, 3)
    lock.text = K.Font(lock, 13, C.amber)
    lock.text:SetText("Locked in combat")
    lock.glyph = Glyph(lock, "lock")

    -- Chips.
    view.chipsLabel = K.Font(root, 11, C.muted)
    view.chipsLabel:SetText("Bindings")
    view.add = MakeAdd(view)
    view.full = K.Font(root, 11, C.muted)

    -- Upkeep.
    view.footShade = Solid(root, "BACKGROUND", 1, { 0, 0, 0, 0.28 })
    view.footLine = K.Divider(root)
    view.rankLabel = K.Font(root, 11, C.muted)
    view.rankLabel:SetText("Rank")
    view.rankThis = Markable(K.Button(root, "This rank", 80, 22))
    view.rankThis:SetScript("OnClick", function(self) if not self.on then panel:ToggleRank() end end)
    view.rankHighest = Markable(K.Button(root, "Highest rank", 98, 22))
    view.rankHighest:SetPoint("RIGHT", view.rankThis, "LEFT", -2, 0)
    view.rankHighest:SetScript("OnClick", function(self) if not self.on then panel:ToggleRank() end end)
    view.iconButton = K.Button(root, "Icon", 84, 24)
    view.iconButton:SetScript("OnClick", function() panel:Icon() end)
    view.macro = K.Button(root, "Make macro", 132, 24)
    view.macro:SetScript("OnClick", function(self) panel:Macro(self) end)
    view.remove = K.Button(root, "Remove", 84, 24, "danger")
    view.remove:SetScript("OnClick", function() panel:RemoveTile() end)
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

local function RefreshWell(view, state, selected)
    local well, listening = view.well, state.listening
    well.target = selected and selected.key or nil
    well.canClick = not state.locked and not listening and (selected ~= nil or state.canAdd)
    K.SetButtonEnabled(well, listening ~= nil or well.canClick)
    if not well.canClick then well.hover:Hide() end

    local lit = listening ~= nil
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
    well.prompt:SetShown(lit)
    well.esc:SetShown(lit)
    well.cancel:SetShown(lit)
    well.hint:SetShown(not lit)

    if listening then
        view.panel:SetCatcherRegion(well)
        local items
        if state.mode == "pad" then
            items = { { "LT", listening.padLT and true or false }, { "RT", listening.padRT and true or false } }
        else
            local mods = listening.mods or {}
            items = { { "Shift", mods.SHIFT and true or false }, { "Ctrl", mods.CTRL and true or false },
                { "Alt", mods.ALT and true or false } }
        end
        CapRow(view, items, { TIERS.mid }, false, 30)
        HideCaps(view, #items + 1, 1)
        well.prompt:SetText(PROMPTS[state.mode] or PROMPTS.key)
        local escWidth = SetCap(well.esc, "Esc", TIERS.small, false)
        local total = escWidth + 6 + math.ceil(well.cancel:GetStringWidth() or 0)
        well.esc:ClearAllPoints()
        well.esc:SetPoint("BOTTOMLEFT", well, "BOTTOMLEFT", (INNER - total) / 2, 10)
        well.cancel:ClearAllPoints()
        well.cancel:SetPoint("LEFT", well.esc, "RIGHT", 6, 1)
        return
    end

    if selected then
        local items = {}
        for index, words in ipairs(selected.caps or {}) do items[index] = { words, true } end
        if #items == 0 then items[1] = { selected.short or selected.key or "?", true } end
        CapRow(view, items, FIT, true, 8)
        HideCaps(view, #items + 1, #items)
        well.hint:SetText("REBIND")
    else
        CapRow(view, { { "+", false } }, { TIERS.big }, false, 8)
        HideCaps(view, 2, 1)
        well.hint:SetText(state.canAdd and "ADD" or (state.count .. " of " .. state.max))
    end
end

local function Refresh(view, state)
    local root, panel = view.root, view.panel
    local locked = state.locked and true or false
    local selected = Selected(view, state)
    local y

    -- Header.
    view.icon:SetTexture(state.icon)
    view.name:SetText(state.name or state.label or "")
    view.name:ClearAllPoints()
    view.rank:ClearAllPoints()
    if state.rank and state.rank ~= "" then
        view.name:SetPoint("TOPLEFT", root, "TOPLEFT", PAD + 46, -14)
        view.rank:SetPoint("TOPLEFT", view.name, "BOTTOMLEFT", 0, -3)
        view.rank:SetText(state.rank)
        view.rank:Show()
    else
        view.name:SetPoint("LEFT", view.iconBack, "RIGHT", 10, 0)
        view.rank:Hide()
    end

    -- Mode.
    for _, mode in ipairs(MODES) do
        local b, on = view.modeButtons[mode.id], state.mode == mode.id
        SetMark(b, on)
        TintGlyph(b.glyph, on and BRIGHT or C.muted)
        K.SetButtonEnabled(b, not locked)
        if on then view.modeName:SetText(mode.name) end
    end
    y = 58 + 30 + 8

    -- Click-cast scope, the Click Casting clash.
    local click = state.mode == "click"
    view.friendly:SetShown(click)
    view.hostile:SetShown(click)
    local clicks = click and state.nativeClicks or nil
    local clash = clicks ~= nil and #clicks > 0
    view.native:SetShown(clash)
    if click then
        Place(view.friendly, root, PAD, y)
        SetMark(view.friendly, state.friendly, C.hoverFriendly, 0.62)
        SetMark(view.hostile, state.hostile, C.hoverHostile, 0.62)
        Ink(view.friendly.label, state.friendly and WHITE or C.muted)
        Ink(view.hostile.label, state.hostile and WHITE or C.muted)
        K.SetButtonEnabled(view.friendly, not locked)
        K.SetButtonEnabled(view.hostile, not locked)
        y = y + 22 + 8
        if clash then
            view.native:SetText("Click Casting uses: " .. table.concat(clicks, ", "))
            Place(view.native, root, PAD, y)
            y = y + math.ceil(view.native:GetStringHeight() or 12) + 8
        end
    end

    -- Gamepad bar.
    local pad = state.mode == "pad"
    for bar, b in ipairs(view.bars) do
        b:SetShown(pad)
        if pad then
            SetMark(b, state.bar == bar)
            Ink(b.label, state.bar == bar and BRIGHT or C.text)
            K.SetButtonEnabled(b, not locked)
        end
    end
    if pad then
        Place(view.bars[1], root, PAD, y)
        y = y + 22 + 8
    end

    -- The well, or the lock bar.
    view.well:SetShown(not locked)
    view.lock:SetShown(locked)
    if locked then
        Place(view.lock, root, PAD, y)
        local lock = view.lock
        TintGlyph(lock.glyph, C.amber)
        local total = 12 + 8 + math.ceil(lock.text:GetStringWidth() or 0)
        lock.glyph:ClearAllPoints()
        lock.glyph:SetPoint("LEFT", lock, "LEFT", (INNER - total) / 2, 0)
        lock.text:ClearAllPoints()
        lock.text:SetPoint("LEFT", lock.glyph, "RIGHT", 8, 0)
        y = y + LOCK_H + 10
    else
        Place(view.well, root, PAD, y)
        RefreshWell(view, state, selected)
        y = y + WELL_H + 10
    end

    -- Chips: every binding, then the dashed plus (or "8 of 8").
    Place(view.chipsLabel, root, PAD, y + 6)
    local x = math.ceil(view.chipsLabel:GetStringWidth() or 0) + 10
    local function Flow(region, width)
        if x > 0 and x + width > INNER then x, y = 0, y + CHIP_H + CHIP_GAP end
        Place(region, root, PAD + x, y)
        x = x + width + CHIP_GAP
    end
    for index, info in ipairs(state.bindings) do
        local chip = view.chips[index] or MakeChip(view, index)
        Flow(chip, SetChip(chip, info, selected ~= nil and selected.key == info.key, locked))
    end
    for index = #state.bindings + 1, #view.chips do
        view.chips[index].info = nil
        view.chips[index]:Hide()
    end
    local adding = state.listening ~= nil and state.listening.target == nil
    view.add:SetShown(state.canAdd)
    view.full:SetShown(not state.canAdd)
    if state.canAdd then
        Flow(view.add, CHIP_H)
        SetAdd(view.add, adding)
        K.SetButtonEnabled(view.add, not locked)
    else
        view.full:SetText(state.count .. " of " .. state.max)
        local width = math.ceil(view.full:GetStringWidth() or 0)
        if x > 0 and x + width > INNER then x, y = 0, y + CHIP_H + CHIP_GAP end
        Place(view.full, root, PAD + x + 2, y + 6)
    end
    y = y + CHIP_H + 12

    -- Upkeep.
    view.footLine:ClearAllPoints()
    view.footLine:SetPoint("TOPLEFT", root, "TOPLEFT", 4, -y)
    view.footLine:SetPoint("TOPRIGHT", root, "TOPRIGHT", -4, -y)
    view.footShade:ClearAllPoints()
    view.footShade:SetPoint("TOPLEFT", root, "TOPLEFT", 4, -y)
    view.footShade:SetPoint("BOTTOMRIGHT", root, "BOTTOMRIGHT", -4, 4)
    y = y + 10
    local spell = state.isSpell and true or false
    view.rankLabel:SetShown(spell)
    view.rankHighest:SetShown(spell)
    view.rankThis:SetShown(spell)
    if spell then
        Place(view.rankLabel, root, PAD, y + 5)
        view.rankThis:ClearAllPoints()
        view.rankThis:SetPoint("TOPRIGHT", root, "TOPRIGHT", -PAD, -y)
        local highest = state.highestRank and true or false
        view.rankHighest.on, view.rankThis.on = highest, not highest
        SetMark(view.rankHighest, highest)
        SetMark(view.rankThis, not highest)
        Ink(view.rankHighest.label, highest and BRIGHT or C.muted)
        Ink(view.rankThis.label, highest and C.muted or BRIGHT)
        K.SetButtonEnabled(view.rankHighest, not locked)
        K.SetButtonEnabled(view.rankThis, not locked)
        y = y + 22 + 8
    end
    local macro = state.macroAction
    view.macro:SetShown(macro ~= nil)
    view.iconButton.label:SetText(state.manualIcon and "Auto icon" or "Icon")
    if macro then
        view.macro.label:SetText(macro == "edit" and "Edit macro" or "Make macro")
        view.iconButton:SetWidth(84)
        view.remove:SetWidth(84)
        Place(view.iconButton, root, PAD, y)
        Place(view.macro, root, PAD + 84 + 6, y)
        Place(view.remove, root, PAD + 84 + 6 + 132 + 6, y)
        K.SetButtonEnabled(view.macro, not locked)
    else
        local half = (INNER - 6) / 2
        view.iconButton:SetWidth(half)
        view.remove:SetWidth(half)
        Place(view.iconButton, root, PAD, y)
        Place(view.remove, root, PAD + half + 6, y)
    end
    K.SetButtonEnabled(view.iconButton, not locked)
    K.SetButtonEnabled(view.remove, not locked)
    y = y + 24 + 12

    return W, y
end

UI.BindPanelViews.A = {
    name = "Keycap",
    width = W,
    anchor = "free",
    Build = Build,
    Refresh = Refresh,
}
