local _, private = ...
local Addon = _G.BindCards or private
local S = Addon.EUIFacade
local Clean = { objects = setmetatable({}, { __mode = "k" }) }
Addon.CleanSkin = Clean

-- Clean Forever: smooth chrome from Assets\Clean\Skin (tools\clean_art.py).
-- Decorations only: no changes to geometry, strata, scripts or click targets.
-- Every piece is a texture of the surface itself (no child frames).
local DIR = "Interface\\AddOns\\BindCards\\Assets\\Clean\\Skin\\"
-- size / margin / outset in texels: must match SPEC in tools\clean_art.py.
local ART = {
    window = { size = 64, margin = 12 }, panel = { size = 64, margin = 8 },
    well = { size = 64, margin = 8 }, edit = { size = 64, margin = 8 },
    tile = { size = 64, margin = 6 }, button = { size = 64, margin = 6 },
    button_down = { size = 64, margin = 6 }, button_gold = { size = 64, margin = 6 },
    tab = { size = 64, margin = 6 }, tab_selected = { size = 64, margin = 10 },
    rim8 = { size = 64, margin = 12 }, rim6 = { size = 64, margin = 8 },
    rim5 = { size = 64, margin = 6 }, rim3 = { size = 64, margin = 6 },
    glow = { size = 64, margin = 22, outset = 14 },
    shadow = { size = 128, margin = 48, outset = 24 },
    close = { size = 32 },
}
Clean.ART, Clean.DIR = ART, DIR

local GOLD = { 0.949, 0.800, 0.420, 1 }          -- F2CC6B
local LINE_STRONG = { 0.478, 0.361, 0.180, 1 }   -- 7A5C2E
local HOVER_RIM = { 0.780, 0.620, 0.300, 1 }     -- between line strong and gold
local CROSS = { 0.851, 0.780, 0.639, 1 }         -- D9C7A3
local PANEL = { 0.110, 0.075, 0.047, 1 }         -- 1C130C
local RAISED = { 0.165, 0.114, 0.067, 1 }        -- 2A1D11
local BORDER = { 0.353, 0.263, 0.149, 1 }        -- 5A4326

local function Enabled() return not Clean.suspended and S.GetStyle() == "clean" end

-- Nine-slice ----------------------------------------------------------------
-- Fixed corners, stretched edges and centre, cut with SetTexCoord. "hollow"
-- pieces (rims, glows) have no centre. Glow and shadow reach past the frame.
local function Slice(frame, name, layer, sub, hollow)
    local art = { pieces = {}, name = name }
    function art:Update()
        local w, h = frame:GetSize()
        if type(w) ~= "number" or type(h) ~= "number" or w <= 0 or h <= 0 then return end
        -- Paints call this on every hover and press: size check first.
        if self.w == w and self.h == h and self.drawn == self.name then return end
        self.w, self.h, self.drawn = w, h, self.name
        local spec = ART[self.name]
        local o = spec.outset or 0
        local W, H = w + 2 * o, h + 2 * o
        local m = math.min(spec.margin, W / 2, H / 2)
        local u = spec.margin / spec.size
        local file = DIR .. self.name .. ".png"
        -- Each piece is pinned to the frame's edges (never placed by size):
        -- neighbours share one anchor and round to the same physical pixel,
        -- so no seam opens between them at odd UI scales.
        local e = m - o
        local xs = { { "LEFT", -o, "LEFT", e, 0, u }, { "LEFT", e, "RIGHT", -e, u, 1 - u },
            { "RIGHT", -e, "RIGHT", o, 1 - u, 1 } }
        local ys = { { "TOP", o, "TOP", -e, 0, u }, { "TOP", -e, "BOTTOM", e, u, 1 - u },
            { "BOTTOM", e, "BOTTOM", -o, 1 - u, 1 } }
        local index = 0
        for row = 1, 3 do
            for col = 1, 3 do
                if not (hollow and row == 2 and col == 2) then
                    index = index + 1
                    local t = self.pieces[index]
                    if not t then
                        t = frame:CreateTexture(nil, layer, nil, sub)
                        self.pieces[index] = t
                        if self.tint then t:SetVertexColor(unpack(self.tint)) end
                    end
                    local x, y = xs[col], ys[row]
                    t:SetTexture(file)
                    t:SetTexCoord(x[5], x[6], y[5], y[6])
                    t:ClearAllPoints()
                    t:SetPoint("TOPLEFT", frame, y[1] .. x[1], x[2], y[2])
                    t:SetPoint("BOTTOMRIGHT", frame, y[3] .. x[3], x[4], y[4])
                    t:SetShown(self.visible == true)
                end
            end
        end
    end
    function art:SetArt(newName)
        self.name = newName
    end
    function art:SetShown(show)
        self.visible = show and true or false
        if show then self:Update() end
        -- Facade refreshes fade unknown regions: reassert alpha on every paint.
        for _, t in ipairs(self.pieces) do t:SetAlpha(1); t:SetShown(self.visible) end
    end
    function art:Tint(r, g, b, a)
        a = a or 1
        local tint = self.tint
        if tint and tint[1] == r and tint[2] == g and tint[3] == b and tint[4] == a then return end
        self.tint = { r, g, b, a }
        for _, t in ipairs(self.pieces) do t:SetVertexColor(r, g, b, a) end
    end
    return art
end

local facadeKeys = { "background", "overlay", "modernBackground", "topBar", "bottomBar", "panelBackground",
    "buttonBackground", "buttonHover", "editBackground", "checkboxBackground", "dropdownBackground",
    "closeGlyph", "shellBorder", "border" }

-- Returns the role and whether the surface is a free-floating window.
local function Role(frame, data)
    local ui = Addon.UI
    if ui and (frame == ui.frame or frame == ui.centerPanel) then return "none" end
    if data and data.close then return "close" end
    if frame.bindCardsTopSurface == "header" then return "header" end
    if ui and (frame == ui.modal or frame == ui.profileManager or
        frame == ui.profileTransfer or frame == ui.displayPopover) then return "cover", true end
    local shell = data and data.shell
    if frame.bindCardsLegacyRole then
        return frame.bindCardsLegacyRole, frame.bindCardsLegacyRole == "cover" and shell or false
    end
    if shell then return "cover", true end
    if frame.bindCardsEntryTile then return "tile" end
    if frame.bindCardsTopSurface then return "tab" end
    if frame.bindCardsCardSurface then return "card" end
    if data and data.editBox then return "edit" end
    if frame:IsObjectType("EditBox") then return "edit" end
    if frame:IsObjectType("Button") or (data and data.button) then return "button" end
    return "panel"
end

-- True while the mouse is on the frame itself (not on a window above it).
function Clean.MouseOn(frame)
    if frame.IsMouseMotionFocus then return frame:IsMouseMotionFocus() end
    return frame.IsMouseOver and frame:IsMouseOver() or false
end

local function Bright(color)
    return color and (color[4] or 1) > 0.5 and math.max(color[1], color[2], color[3]) > 0.75
end

-- Neutral ramps are darker than white: lift the tint so the middle of the
-- piece shows the colour the addon asked for, without clipping bright ones.
local function Lift(color, k, shade)
    local top = math.max(color[1], color[2], color[3], 0.001)
    k = math.min(k, 1 / top) * (shade or 1)
    return color[1] * k, color[2] * k, color[3] * k, color[4] or 1
end

local function Part(v, frame, key, name, layer, sub, hollow)
    local part = v[key]
    if not part then
        part = Slice(frame, name, layer, sub, hollow)
        v[key] = part
    end
    part:SetArt(name)
    return part
end

local function Restore(frame, item)
    for _, visual in pairs(item.visuals or {}) do visual:SetShown(false) end
    if item.hiddenGlyph then item.hiddenGlyph:Show(); item.hiddenGlyph = nil end
    for texture, alpha in pairs(item.original) do texture:SetAlpha(alpha) end
    wipe(item.original)
    if item.hiddenBackdrop then
        if item.color then frame:SetBackdropColor(unpack(item.color)) end
        if item.border then frame:SetBackdropBorderColor(unpack(item.border)) end
        item.hiddenBackdrop = nil
    end
end

function Clean:Surface(frame, color, border)
    if not frame or not frame.CreateTexture then return end
    local item = self.objects[frame]
    if not item then
        item = { original = {}, color = color, border = border }
        self.objects[frame] = item
        if frame.HookScript then
            frame:HookScript("OnSizeChanged", function() if Enabled() then self:Paint(frame) end end)
            frame:HookScript("OnShow", function() self:Paint(frame) end)
            if frame:IsObjectType("Button") then
                frame:HookScript("OnEnter", function() item.hovered = true; self:Paint(frame) end)
                frame:HookScript("OnLeave", function() item.hovered = false; self:Paint(frame) end)
                frame:HookScript("OnMouseDown", function() item.pressed = true; self:Paint(frame) end)
                frame:HookScript("OnMouseUp", function() item.pressed = false; self:Paint(frame) end)
                frame:HookScript("OnHide", function() item.pressed = false; item.hovered = false end)
                frame:HookScript("OnEnable", function() self:Paint(frame) end)
                frame:HookScript("OnDisable", function() self:Paint(frame) end)
            elseif frame:IsObjectType("EditBox") then
                frame:HookScript("OnEditFocusGained", function() item.focused = true; self:Paint(frame) end)
                frame:HookScript("OnEditFocusLost", function() item.focused = false; self:Paint(frame) end)
            end
        end
        -- Existing handlers write their selection/hover/drop colors directly.
        -- Keep those semantics while the flat backdrop itself stays hidden.
        if hooksecurefunc and frame.SetBackdropBorderColor then
            hooksecurefunc(frame, "SetBackdropBorderColor", function(_, r, g, b, a)
                if item.painting or not Enabled() then return end
                item.border = { r, g, b, a or 1 }; self:Paint(frame)
            end)
            hooksecurefunc(frame, "SetBackdropColor", function(_, r, g, b, a)
                if item.painting or not Enabled() then return end
                item.color = { r, g, b, a or 1 }; self:Paint(frame)
            end)
        end
    end
    if color then item.color = color end
    if border then item.border = border end
    self:Paint(frame)
end

function Clean:Paint(frame)
    local item = self.objects[frame]
    if not item or item.painting then return end
    item.painting = true
    local data = S.GetVisualState(frame)
    local role, floating = Role(frame, data)
    local on = Enabled() and role ~= "none"
    -- Dim overlays, guides and tiny grips keep their original art.
    local w, h = frame:GetSize()
    if type(w) ~= "number" or type(h) ~= "number" or w < 12 or h < 12 or
        (item.color and (item.color[4] or 1) < 0.4) then on = false end
    if not on then
        Restore(frame, item)
        item.painting = nil
        return
    end
    for _, key in ipairs(facadeKeys) do
        local t = data[key]
        if t and t.SetAlpha then
            if item.original[t] == nil then item.original[t] = t:GetAlpha() end
            t:SetAlpha(0)
        end
    end
    for _, t in ipairs(data.borderTextures or {}) do
        if item.original[t] == nil then item.original[t] = t:GetAlpha() end
        t:SetAlpha(0)
    end
    if frame.SetBackdropColor then
        frame:SetBackdropColor(0, 0, 0, 0); frame:SetBackdropBorderColor(0, 0, 0, 0)
        item.hiddenBackdrop = true
    end
    if item.role ~= role then
        for _, visual in pairs(item.visuals or {}) do visual:SetShown(false) end
        item.cache = item.cache or {}; item.cache[role] = item.cache[role] or {}
        item.visuals = item.cache[role]; item.role = role
    end
    local v = item.visuals

    -- State ------------------------------------------------------------------
    local color, border = item.color or PANEL, item.border or BORDER
    local accent = Bright(border)
    local button = frame:IsObjectType("Button")
    local disabled = button and frame.IsEnabled and not frame:IsEnabled() or false
    -- The addon's own OnEnter writes its hover colour before our hook runs.
    local hovered = not disabled and button and (item.hovered or Clean.MouseOn(frame)) or false
    local pressed = item.pressed and not disabled or false
    local kind = frame.bindCardsButtonKind
    local tabSelected = data.tabState and data.tabState.selected and not data.tabState.disabled or false
    -- A bright rim at rest is a selection (or drop target); one that appears
    -- under the mouse is only the hover colour.
    if not hovered then item.selected = accent and kind ~= "danger" end
    local selected = (item.selected and accent) or tabSelected or item.focused or false

    -- Fill and rim -----------------------------------------------------------
    local fill, rim
    local rimColor = border
    if role == "cover" or role == "header" then
        fill = Part(v, frame, "fill", "window", "BACKGROUND", -3)
        fill:Tint(1, 1, 1, 1)
        rim = Part(v, frame, "rim", "rim8", "BORDER", 1, true)
        if not accent then rimColor = LINE_STRONG end
    elseif role == "tile" then
        fill = Part(v, frame, "fill", "tile", "BACKGROUND", -3)
        fill:Tint(1, 1, 1, 1)
        rim = Part(v, frame, "rim", "rim3", "BORDER", 1, true)
        if hovered and not accent then rimColor = HOVER_RIM end
    elseif role == "edit" then
        fill = Part(v, frame, "fill", "edit", "BACKGROUND", -3)
        fill:Tint(1, 1, 1, 1)
        rim = Part(v, frame, "rim", "rim5", "BORDER", 1, true)
        if item.focused then rimColor = GOLD end
    elseif role == "tab" then
        fill = Part(v, frame, "fill", tabSelected and "tab_selected" or "tab", "BACKGROUND", -3)
        if tabSelected then
            fill:Tint(1, 1, 1, 1)
            rimColor = GOLD
        else
            fill:Tint(Lift(color, 1 / 0.86, disabled and 0.7 or 1))
            if hovered and not accent then rimColor = HOVER_RIM end
        end
        rim = Part(v, frame, "rim", "rim5", "BORDER", 1, true)
    elseif role == "button" or role == "close" then
        if kind == "primary" then
            -- Bronze with a gold rim and gold ink, like a picked tab: no
            -- bright gold fill (it read as a mobile game).
            fill = Part(v, frame, "fill", "tab_selected", "BACKGROUND", -3)
            local shade = disabled and 0.55 or pressed and 0.80 or hovered and 1.12 or 1
            fill:Tint(math.min(1, shade), math.min(1, shade), math.min(1, shade), 1)
            rimColor = GOLD
        else
            fill = Part(v, frame, "fill", pressed and "button_down" or "button", "BACKGROUND", -3)
            fill:Tint(Lift(role == "close" and RAISED or color, 1 / 0.70, disabled and 0.6 or 1))
            if pressed then rimColor = GOLD
            elseif accent and kind == "danger" and not hovered then
                rimColor = { border[1] * 0.62, border[2] * 0.62, border[3] * 0.62, border[4] or 1 }
            elseif hovered and not accent then rimColor = HOVER_RIM end
        end
        rim = Part(v, frame, "rim", "rim5", "BORDER", 1, true)
    else -- card, panel, sheet
        fill = Part(v, frame, "fill", "panel", "BACKGROUND", -3)
        fill:Tint(Lift(color, 1 / 0.84))
        rim = Part(v, frame, "rim", "rim6", "BORDER", 1, true)
    end
    rim:Tint(rimColor[1], rimColor[2], rimColor[3], (rimColor[4] or 1) * (disabled and 0.5 or 1))
    -- The close button is only its cross until the mouse is over it.
    local plate = role ~= "close" or hovered or pressed
    fill:SetShown(plate)
    rim:SetShown(plate)

    -- Glow and shadow --------------------------------------------------------
    local glowAlpha = selected and 0.80 or (hovered and (accent or kind == "primary") and 0.35) or 0
    if role == "close" or disabled then glowAlpha = 0 end
    if glowAlpha > 0 then
        local glow = Part(v, frame, "glow", "glow", "BACKGROUND", -7, true)
        local c = accent and border or GOLD
        glow:Tint(c[1], c[2], c[3], glowAlpha)
        glow:SetShown(true)
    elseif v.glow then
        v.glow:SetShown(false)
    end
    if floating then
        local shadow = Part(v, frame, "shadow", "shadow", "BACKGROUND", -8)
        shadow:Tint(1, 1, 1, 1)
        shadow:SetShown(true)
    elseif v.shadow then
        v.shadow:SetShown(false)
    end

    -- Close cross ------------------------------------------------------------
    if role == "close" then
        local cross = v.cross
        if not cross then
            cross = frame:CreateTexture(nil, "OVERLAY", nil, 7)
            cross:SetTexture(DIR .. "close.png")
            cross:SetPoint("CENTER")
            v.cross = cross
        end
        local size = math.max(10, math.min(14, math.min(w, h) - 8))
        cross:SetSize(size, size)
        local c = (hovered or pressed) and GOLD or CROSS
        local shade = pressed and 0.8 or 1
        cross:SetVertexColor(c[1] * shade, c[2] * shade, c[3] * shade, 1)
        cross:SetAlpha(1); cross:SetShown(true)
        -- Hide the facade's atlas X outright: fading it alone let other
        -- skins' restores bring it back beside our cross.
        local glyph = data.closeGlyph
        if glyph and glyph.Hide then glyph:Hide(); item.hiddenGlyph = glyph end
        if frame.label then
            if item.original[frame.label] == nil then item.original[frame.label] = frame.label:GetAlpha() end
            frame.label:SetAlpha(0)
        end
    end
    item.painting = nil
end

function Clean:Refresh()
    for frame in pairs(self.objects) do self:Paint(frame) end
end

-- Give every surface back to the facade (and to the next skin) untouched.
function Clean:Restore()
    self.suspended = true
    self:Refresh()
    self.suspended = nil
end

-- Finish after facade methods have painted/stripped their own flat regions.
for _, name in ipairs({ "Shell", "Panel", "Button", "EditBox", "TopSurface", "StyleTab", "CloseButton" }) do
    local original = S[name]
    S[name] = function(frame, ...)
        local result = original(frame, ...)
        if frame then Clean:Surface(frame) end
        return result
    end
end
do
    -- Leaving Clean: restore first, so the next skin saves real alphas.
    local original = S.SetTheme
    S.SetTheme = function(theme, ...)
        if Enabled() and theme ~= "clean" then Clean:Restore() end
        local result = original(theme, ...)
        Clean:Refresh()
        return result
    end
    local refresh = S.RefreshLooks
    S.RefreshLooks = function(...)
        local result = refresh(...)
        Clean:Refresh()
        return result
    end
end
