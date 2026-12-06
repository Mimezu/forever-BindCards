-- Run from the game directory. Real facade and skins, mocked rendering API.
-- Clean Forever: theme registration, picker, every role, restore, TOC order.
local root = "Interface/AddOns/BindCards/"
local M = {}; M.__index = M
local frames = 0
local function Object(kind, parent)
    return setmetatable({ kind = kind, parent = parent, regions = {}, points = {}, hooks = {},
        width = 180, height = 40, level = 20, alpha = 1, shown = true, enabled = true }, M)
end
function CreateFrame(kind, _, parent) frames = frames + 1; return Object(kind, parent) end
function M:IsObjectType(kind) return self.kind == kind end
function M:GetRegions() return unpack(self.regions) end
function M:CreateTexture(_, layer, _, sub)
    local t = Object("Texture", self); t.layer, t.sub = layer, sub
    table.insert(self.regions, t); return t
end
function M:SetSize(w, h) self.width, self.height = w, h; self:Fire("OnSizeChanged") end
function M:GetSize() return self.width, self.height end
function M:SetWidth(w) self.width = w end
function M:SetHeight(h) self.height = h end
function M:GetWidth() return self.width end
function M:GetHeight() return self.height end
function M:SetPoint(...) table.insert(self.points, { ... }) end
function M:ClearAllPoints() self.points = {} end
function M:SetAllPoints(owner) self.all = owner end
function M:GetFrameLevel() return self.level end
function M:SetFrameLevel(v) self.level = v end
function M:SetTexture(v) self.texture = v end
function M:SetColorTexture(...) self.color = { ... } end
function M:SetVertexColor(...) self.tint = { ... } end
function M:SetTexCoord(...) self.coords = { ... } end
function M:SetAlpha(v) self.alpha = v end
function M:GetAlpha() return self.alpha end
function M:SetShown(v) self.shown = not not v end
function M:Show() self.shown = true end
function M:Hide() self.shown = false end
function M:SetDrawLayer(layer, sub) self.layer, self.sub = layer, sub end
function M:SetHorizTile() end
function M:SetVertTile() end
function M:SetSnapToPixelGrid() end
function M:SetTexelSnappingBias() end
function M:IsEnabled() return self.enabled end
function M:SetText(v) self.text = v end
function M:SetTextColor(...) self.ink = { ... } end
function M:SetBackdropColor(...) self.bg = { ... } end
function M:SetBackdropBorderColor(...) self.edge = { ... } end
function M:SetNormalTexture() end
function M:SetPushedTexture() end
function M:SetHighlightTexture() end
function M:SetDisabledTexture() end
function M:HookScript(event, fn)
    self.hooks[event] = self.hooks[event] or {}; table.insert(self.hooks[event], fn)
end
function M:Fire(event, ...) for _, fn in ipairs(self.hooks[event] or {}) do fn(self, ...) end end
function M:SetAtlas(name) self.atlas = name end
function hooksecurefunc(object, key, hook)
    local original = object[key]
    object[key] = function(...) original(...); hook(...) end
end
function wipe(t) for k in pairs(t) do t[k] = nil end end
C_Texture = { GetAtlasInfo = function()
    return { file = 123, width = 64, height = 32, leftTexCoord = 0, rightTexCoord = 1, topTexCoord = 0, bottomTexCoord = 1 }
end }
local nineSlice = {}
for _, key in ipairs({ "TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner",
    "TopEdge", "BottomEdge", "LeftEdge", "RightEdge" }) do nineSlice[key] = { atlas = key } end
NineSliceUtil = { GetLayout = function() return nineSlice end }

local function Read(path, mode)
    local file = assert(io.open(root .. path, mode or "rb"), "missing " .. path)
    local text = file:read("*a"); file:close()
    return text
end

local addon = {}
for _, file in ipairs({ "EUIFacade.lua", "LegacySkin.lua", "RetroSkin.lua", "CleanSkin.lua" }) do
    assert(loadfile(root .. file))("BindCards", addon)
end
local S, Clean, Legacy, Retro = addon.EUIFacade, addon.CleanSkin, addon.LegacySkin, addon.RetroSkin
assert(Clean and Clean.ART and Clean.DIR, "CleanSkin registers on the addon")

-- Theme registered and valid ------------------------------------------------
do
    local core = Read("Core.lua"):gsub("\r\n", "\n")
    local block = assert(core:match("BindCards%.VALID_UI_THEMES = (%b{})"))
    local valid = assert(loadstring("return " .. block))()
    assert(valid.clean == true, "clean is a valid saved theme")
    assert(S.SetTheme("clean") == "clean" and S.GetStyle() == "clean", "facade knows the theme")
    local clean, base = S.GetPalette("clean"), S.GetPalette("mimezu")
    for key in pairs(base) do assert(clean[key], "palette key " .. key) end
    assert(clean.topText, "selected-tab ink")
    local function Hex(color)
        return string.format("%02X%02X%02X", color[1] * 255 + 0.5, color[2] * 255 + 0.5, color[3] * 255 + 0.5)
    end
    -- Token inks and selection colour (docs/CLEAN-SKIN.md).
    assert(Hex(clean.text) == "F0E2C4" and Hex(clean.muted) == "B8A584" and Hex(clean.blue) == "F2CC6B")
    assert(Hex(clean.panel) == "1C130C" and Hex(clean.slot) == "0F0A06" and Hex(clean.border) == "5A4326")
    assert(not S.GetRetro(), "clean is not a retro desktop")
    -- Contrast (WCAG ratio) of every ink on every surface it is drawn on.
    local function Lum(color)
        local sum, weights = 0, { 0.2126, 0.7152, 0.0722 }
        for i = 1, 3 do
            local c = color[i]
            sum = sum + weights[i] * (c <= 0.03928 and c / 12.92 or ((c + 0.055) / 1.055) ^ 2.4)
        end
        return sum
    end
    local function Contrast(a, b)
        local la, lb = Lum(a), Lum(b)
        if la < lb then la, lb = lb, la end
        return (la + 0.05) / (lb + 0.05)
    end
    local surfaces = { "window", "panel", "paper", "paperAlt", "slot", "raised" }
    for _, ink in ipairs({ "text", "muted", "shortcutInactive", "topText", "blue", "teal", "drop", "amber", "amberMuted", "red" }) do
        for _, surface in ipairs(surfaces) do
            local ratio = Contrast(clean[ink], clean[surface])
            assert(ratio >= 4.5, ("%s on %s: %.2f"):format(ink, surface, ratio))
        end
    end
    assert(Contrast(clean.text, clean.hover) >= 7 and Contrast(clean.muted, clean.hover) >= 4.5, "hover rows stay legible")
    assert(Contrast(clean.topText, clean.blueSoft) >= 7, "selected tab ink")
    local fill, ink = S.GetPrimaryButtonStyle(false)
    assert(Hex(fill) == "4A3415" and Contrast(ink, fill) >= 7, "gold ink on the bronze button")
    assert(Contrast(ink, (S.GetPrimaryButtonStyle(true))) >= 7, "and on its hover")
    -- Lines must read as lines, not as text: visible but quiet.
    for _, line in ipairs({ "border", "faint", "amberFaint" }) do
        local ratio = Contrast(clean[line], clean.panel)
        assert(ratio >= 1.3 and ratio < 4.5, ("%s line on panel: %.2f"):format(line, ratio))
    end
    local selected, tabInk, rim = S.GetTabStyle(true, true, false)
    assert(Hex(selected) == "4A3415" and Hex(tabInk) == "FFE7A6" and Hex(rim) == "F2CC6B", "selected tab: bronze, gold rim")
    print("PASS: Clean Forever theme registered, token palette, contrast of every ink")
end

-- Picker, labels, wiring in UI.lua --------------------------------------------
do
    local ui = Read("UI.lua"):gsub("\r\n", "\n")
    local options = assert(loadstring("return " .. assert(ui:match("local appearanceOptions = (%b{})"))))()
    local core = Read("Core.lua"):gsub("\r\n", "\n")
    local valid = assert(loadstring("return " .. core:match("BindCards%.VALID_UI_THEMES = (%b{})")))()
    local width, height = ui:match("display:SetSize%((%d+), (%d+)%)")
    width, height = tonumber(width), tonumber(height)
    local found, lowest = nil, 0
    for index, option in ipairs(options) do
        local theme, label, w, x, y = unpack(option)
        assert(valid[theme], theme .. " is a valid theme")
        assert(x >= 0 and x + w <= width - 10 and -y + 22 <= height, label .. " fits the popover")
        if theme == "clean" then found = option end
        lowest = math.min(lowest, y)
        for other = 1, index - 1 do
            local o = options[other]
            local apart = o[5] ~= y or o[4] + o[3] <= x or x + w <= o[4]
            assert(apart, label .. " overlaps " .. o[2])
        end
        local words = select(2, label:gsub("%S+", ""))
        assert(words >= 1 and words <= 4, "labels are names")
    end
    assert(found and found[2] == "Clean Forever", "picker has Clean Forever")
    local scaleY = tonumber(assert(ui:match('ds:SetPoint%("TOPLEFT", 10, (%-%d+)%)')))
    local iconsY = tonumber(assert(ui:match('di:SetPoint%("TOPLEFT", 10, (%-%d+)%)')))
    assert(scaleY <= lowest - 22 - 12, "Scale row sits below the last choice")
    assert(iconsY <= scaleY - 28 and -iconsY + 20 <= height, "Icons row below Scale, inside the popover")
    for _, key in ipairs({ "dsm", "dsp" }) do
        assert(tonumber(ui:match(key .. ':SetPoint%("TOPLEFT", %d+, (%-%d+)%)')) == scaleY + 7, key .. " on the Scale row")
    end
    for _, key in ipairs({ "dim", "dip" }) do
        assert(tonumber(ui:match(key .. ':SetPoint%("TOPLEFT", %d+, (%-%d+)%)')) == iconsY + 7, key .. " on the Icons row")
    end
    assert(ui:find('clean = "Clean Forever"', 1, true), "status label")
    assert(ui:find("BindCards.CleanSkin:Surface(frame, color or C.panel, b)", 1, true), "Skin() feeds CleanSkin")
    assert(ui:find("BindCards.CleanSkin:Refresh()", 1, true), "theme changes refresh CleanSkin")
    print("PASS: appearance picker lists Clean Forever; Scale and Icons rows moved below it")
end

-- Art files ---------------------------------------------------------------
do
    local function PowerOfTwo(n) return n == 16 or n == 32 or n == 64 or n == 128 or n == 256 end
    local count = 0
    for name, spec in pairs(Clean.ART) do
        local png = Read("Assets/Clean/Skin/" .. name .. ".png")
        assert(png:sub(2, 4) == "PNG", name .. " is a PNG")
        local function Int(at) local a, b, c, d = png:byte(at, at + 3); return ((a * 256 + b) * 256 + c) * 256 + d end
        local w, h = Int(17), Int(21)
        assert(w == spec.size and h == spec.size and PowerOfTwo(w), name .. " size matches CleanSkin.ART")
        assert(png:byte(25) == 8 and png:byte(26) == 6, name .. " is 8-bit RGBA")
        if spec.margin then assert(spec.margin * 2 < spec.size and (spec.outset or 0) < spec.margin, name .. " slice") end
        count = count + 1
    end
    assert(count == 17)
    print("PASS: 17 skin images present, power-of-two RGBA, sizes match the slice table")
end

-- Roles ---------------------------------------------------------------------
local GOLD = { 0xF2 / 255, 0xCC / 255, 0x6B / 255, 1 }
local function Near(a, b) return math.abs(a - b) < 0.01 end
local function Visuals(frame) return Clean.objects[frame].visuals end
local function File(part) return part.pieces[1].texture:match("([%w_]+)%.png$") end
local function Shown(part) return part and part.visible == true and part.pieces[1].shown and part.pieces[1].alpha == 1 end
local function CheckSlice(frame, part, count)
    assert(#part.pieces == count, "piece count")
    local spec = Clean.ART[part.name]
    local o = spec.outset or 0
    local w, h = frame:GetSize()
    local area, xEdges, yEdges = 0, {}, {}
    -- Two anchors on the frame's own edges: resolve them to a rectangle.
    local function Resolve(point)
        local rel = point[3]
        local x = (rel:find("RIGHT") and w or 0) + point[4]
        local y = (rel:find("BOTTOM") and h or 0) - point[5]
        return x, y
    end
    for _, piece in ipairs(part.pieces) do
        assert(#piece.points == 2 and piece.points[1][1] == "TOPLEFT" and piece.points[2][1] == "BOTTOMRIGHT" and
            piece.points[1][2] == frame and piece.points[2][2] == frame, "pinned by two anchors, not sized")
        local x, y = Resolve(piece.points[1])
        local r, b = Resolve(piece.points[2])
        assert(x >= -o - 1e-6 and y >= -o - 1e-6 and r <= w + o + 0.02 and b <= h + o + 0.02,
            part.name .. " stays inside its bounds")
        for _, coord in ipairs(piece.coords) do assert(coord >= 0 and coord <= 1) end
        assert(piece.coords[1] < piece.coords[2] and piece.coords[3] < piece.coords[4])
        area = area + (r - x) * (b - y)
        -- Shared edges use the very same anchor: the rounding is shared too.
        for _, edge in ipairs({ { piece.points[1][3]:match("LEFT") or "RIGHT", piece.points[1][4] },
            { piece.points[2][3]:match("RIGHT") or "LEFT", piece.points[2][4] } }) do
            xEdges[edge[1] .. edge[2]] = (xEdges[edge[1] .. edge[2]] or 0) + 1
        end
        for _, edge in ipairs({ { piece.points[1][3]:match("TOP") or "BOTTOM", piece.points[1][5] },
            { piece.points[2][3]:match("BOTTOM") or "TOP", piece.points[2][5] } }) do
            yEdges[edge[1] .. edge[2]] = (yEdges[edge[1] .. edge[2]] or 0) + 1
        end
    end
    if count == 9 then
        local function Count(t) local n = 0; for _ in pairs(t) do n = n + 1 end; return n end
        assert(Count(xEdges) == 4 and Count(yEdges) == 4, part.name .. ": neighbours share their edges (no seams)")
    end
    if count == 9 then
        assert(math.abs(area - (w + 2 * o) * (h + 2 * o)) < 1 + 0.02 * (w + h), "nine pieces tile the surface")
    end
end

S.SetTheme("eui")
local made = {}
local function Make(kind, w, h, setup, facade, ...)
    local frame = CreateFrame(kind)
    frame.width, frame.height = w, h
    if setup then setup(frame) end
    if facade then S[facade](frame, ...) end
    Clean:Surface(frame)
    made[#made + 1] = frame
    return frame
end
local window = Make("Frame", 600, 400, nil, "Shell")
local header = Make("Frame", 600, 35, function(f) f.bindCardsTopSurface = "header" end, "Panel")
local card = Make("Frame", 330, 220, function(f) f.bindCardsLegacyRole = "card"; f.bindCardsCardSurface = true end, "Panel")
local sheet = Make("Frame", 300, 200, function(f) f.bindCardsLegacyRole = "sheet" end, "Panel")
local panel = Make("Frame", 178, 300, nil, "Panel", { inset = true })
local tile = Make("Button", 54, 54, function(f) f.bindCardsEntryTile = true end)
local tab = Make("Button", 90, 26, function(f) f.bindCardsTopSurface = true end, "Button")
local edit = Make("EditBox", 180, 24, nil, "EditBox")
local button = Make("Button", 88, 24, nil, "Button")
local primary = Make("Button", 56, 24, function(f) f.bindCardsButtonKind = "primary" end, "Button")
local danger = Make("Button", 70, 24, function(f) f.bindCardsButtonKind = "danger" end, "Button")
local close = Make("Button", 24, 24, function(f) f.label = Object("FontString", f) end, "CloseButton")
local dimmer = Make("Frame", 2560, 1440, function(f) f.bindCardsLegacyRole = "none" end)
local grip = Make("Frame", 8, 8)
for _, frame in ipairs(made) do
    assert(not Visuals(frame), "nothing is painted under another theme")
end
local before = frames
local regions = {}
for i, frame in ipairs(made) do regions[i] = #frame.regions end
S.SetTheme("clean")
assert(frames == before, "decorations add no child frames")
local expected = {
    [window] = { "window", "rim8" }, [header] = { "window", "rim8" }, [card] = { "panel", "rim6" },
    [sheet] = { "panel", "rim6" }, [panel] = { "panel", "rim6" }, [tile] = { "tile", "rim3" },
    [tab] = { "tab", "rim5" }, [edit] = { "edit", "rim5" }, [button] = { "button", "rim5" },
    [primary] = { "tab_selected", "rim5" }, [danger] = { "button", "rim5" },
}
for frame, art in pairs(expected) do
    local v = Visuals(frame)
    assert(Shown(v.fill) and File(v.fill) == art[1], art[1] .. " fill")
    assert(Shown(v.rim) and File(v.rim) == art[2], art[2] .. " rim")
    CheckSlice(frame, v.fill, 9); CheckSlice(frame, v.rim, 8)
    assert(v.fill.pieces[1].layer == "BACKGROUND" and v.rim.pieces[1].layer == "BORDER")
    assert(not Shown(v.glow), "no glow at rest")
    local data = S.GetVisualState(frame)
    for _, key in ipairs({ "background", "overlay", "panelBackground", "buttonBackground", "buttonHover", "editBackground" }) do
        if data[key] then assert(data[key].alpha == 0, "flat facade region hidden: " .. key) end
    end
    for _, t in ipairs(data.borderTextures or {}) do assert(t.alpha == 0) end
    assert(frame.bg[4] == 0 and frame.edge[4] == 0, "flat backdrop hidden")
    assert(frame.width == frame.width and #frame.points == 0, "geometry untouched")
end
assert(Shown(Visuals(window).shadow) and not Visuals(card).shadow and not Visuals(header).shadow,
    "only free windows cast the soft shadow")
CheckSlice(window, Visuals(window).shadow, 9)
assert(not Visuals(dimmer) and not Visuals(grip), "dimmers and tiny grips keep their own art")
do
    -- The Panel-mode window is a shell with an explicit role: it floats too.
    local shell = Make("Frame", 900, 600, function(f) f.bindCardsLegacyRole = "cover" end, "Shell")
    assert(Shown(Visuals(shell).shadow), "main window shadow")
    -- The addon's OnEnter writes gold before our hook: the mouse focus tells hover from selection.
    local row = Make("Button", 160, 24, function(f) f.IsMouseMotionFocus = function(self) return self.focus end end)
    row.focus = true; row:SetBackdropBorderColor(0xF2 / 255, 0xCC / 255, 0x6B / 255, 1)
    assert(Near(Visuals(row).glow.tint[4], 0.35), "hover colour written before OnEnter is not a selection")
    row.focus = false; row:SetBackdropBorderColor(0.353, 0.263, 0.149, 1)
    assert(not Shown(Visuals(row).glow))
end

-- Close: a smooth cross; the plate appears under the mouse.
do
    local v = Visuals(close)
    assert(v.cross.shown and v.cross.texture:find("close.png", 1, true) and v.cross.layer == "OVERLAY")
    assert(not Shown(v.fill) and not Shown(v.rim), "no plate at rest")
    assert(S.GetVisualState(close).closeGlyph.alpha == 0 and close.label.alpha == 0, "atlas and text glyphs hidden")
    close:Fire("OnEnter")
    assert(Shown(v.fill) and Shown(v.rim) and Near(v.cross.tint[1], GOLD[1]), "hover: plate and gold cross")
    close:Fire("OnLeave")
    assert(not Shown(v.fill))
end

-- Buttons: hover, press, disabled, primary.
do
    local v = Visuals(button)
    local rest = v.rim.tint[1]
    button:Fire("OnEnter")
    assert(v.rim.tint[1] > rest and v.rim.tint[1] > 0.7, "hover brightens the rim towards gold")
    assert(not Shown(v.glow), "a plain hover has no selection glow")
    button:SetBackdropBorderColor(unpack(GOLD)) -- what Button()'s own OnEnter writes
    assert(Near(v.rim.tint[1], GOLD[1]) and Shown(v.glow) and Near(v.glow.tint[4], 0.35), "hover colour: gold rim, faint glow")
    CheckSlice(button, v.glow, 8)
    assert(v.glow.pieces[1].layer == "BACKGROUND" and v.glow.pieces[1].sub < v.fill.pieces[1].sub, "glow under the fill")
    button:Fire("OnMouseDown")
    assert(File(v.fill) == "button_down" and Near(v.rim.tint[1], GOLD[1]), "pressed art")
    button:Fire("OnMouseUp")
    assert(File(v.fill) == "button")
    button:SetBackdropBorderColor(0.353, 0.263, 0.149, 1)
    button:Fire("OnLeave")
    assert(not Shown(v.glow) and Near(v.rim.tint[1], 0.353), "back to rest")
    local count = #button.regions
    button:SetSize(240, 25)
    assert(#button.regions == count and v.fill.pieces[1].points[2][4] == 6, "resize reuses the fixed corners")
    CheckSlice(button, v.fill, 9)
    button.enabled = false; button:Fire("OnDisable")
    assert(Near(v.rim.tint[4], 0.5) and v.fill.tint[1] < 0.2, "disabled is dimmed")
    button:Fire("OnEnter"); assert(not Shown(v.glow) and Near(v.rim.tint[1], 0.353), "disabled ignores hover")
    button:Fire("OnLeave"); button.enabled = true; button:Fire("OnEnable")
    -- A bright rim at rest is a selection (nav rows, mode buttons, choices).
    button:SetBackdropBorderColor(unpack(GOLD))
    assert(Shown(v.glow) and Near(v.glow.tint[4], 0.80) and Near(v.glow.tint[2], GOLD[2]), "selected: soft gold glow")
    button:Fire("OnEnter"); assert(Near(v.glow.tint[4], 0.80), "stays selected under the mouse")
    button:Fire("OnLeave")
    button:SetBackdropBorderColor(0.2, 0.9, 0.4, 1)
    assert(Near(v.rim.tint[2], 0.9) and Near(v.glow.tint[2], 0.9) and button.edge[4] == 0, "drop colour survives backdrop stripping")
    button:SetBackdropColor(0.333, 0.227, 0.086, 1)
    assert(v.fill.tint[1] > 0.333 and Near(v.fill.tint[2] / v.fill.tint[1], 0.227 / 0.333) and button.bg[4] == 0,
        "fill follows the colour the addon writes")

    local p = Visuals(primary)
    assert(File(p.fill) == "tab_selected" and Near(p.fill.tint[1], 1) and Near(p.rim.tint[1], GOLD[1]) and
        not Shown(p.glow), "primary: bronze, gold rim, no gold fill")
    primary:Fire("OnEnter"); assert(p.fill.tint[1] == 1 and Shown(p.glow), "primary hover: faint glow")
    primary:Fire("OnMouseDown"); assert(Near(p.fill.tint[1], 0.80)); primary:Fire("OnMouseUp"); primary:Fire("OnLeave")
    assert(not Shown(p.glow))

    local d = Visuals(danger)
    danger:SetBackdropBorderColor(0.91, 0.44, 0.49, 1)
    assert(not Shown(d.glow) and Near(d.rim.tint[1], 0.91 * 0.62), "danger rim is quiet red, no glow")
end

-- Tabs, cards, tiles, edit boxes: selection and focus.
do
    local v = Visuals(tab)
    S.StyleTab(tab, true, true, false)
    assert(File(v.fill) == "tab_selected" and Near(v.rim.tint[1], GOLD[1]) and Shown(v.glow), "selected tab: bronze, gold rim, glow")
    CheckSlice(tab, v.fill, 9)
    S.StyleTab(tab, false, true, false)
    assert(File(v.fill) == "tab" and not Shown(v.glow), "unselected tab")

    local c = Visuals(card)
    card:SetBackdropBorderColor(unpack(GOLD))
    assert(Shown(c.glow) and Near(c.rim.tint[1], GOLD[1]) and card.edge[4] == 0, "selected card glows")
    card:SetBackdropBorderColor(0.29, 0.21, 0.125, 1)
    assert(not Shown(c.glow) and Near(c.rim.tint[1], 0.29), "plain card rim is the colour asked for")
    card.bindCardsLegacyRole = "cover"; Clean:Refresh()
    assert(not Shown(c.fill) and File(Visuals(card).fill) == "window", "role change swaps the art")
    card.bindCardsLegacyRole = "card"; Clean:Refresh()
    assert(Visuals(card) == c and Shown(c.fill), "and back, reusing the pieces")
    for _, height in ipairs({ 51, 35, 14, 220 }) do
        card:SetSize(330, height)
        CheckSlice(card, c.fill, 9); CheckSlice(card, c.rim, 8)
    end

    local t = Visuals(tile)
    tile:SetBackdropBorderColor(unpack(GOLD))
    assert(Shown(t.glow) and Near(t.rim.tint[1], GOLD[1]), "selected tile glows")
    tile:SetBackdropBorderColor(0.29, 0.21, 0.125, 1)
    tile:Fire("OnEnter"); assert(t.rim.tint[1] > 0.7 and not Shown(t.glow)); tile:Fire("OnLeave")

    local e = Visuals(edit)
    edit:Fire("OnEditFocusGained")
    assert(Near(e.rim.tint[1], GOLD[1]) and Shown(e.glow), "focused edit box: gold rim and glow")
    edit:Fire("OnEditFocusLost")
    assert(not Shown(e.glow) and e.rim.tint[1] < 0.5)

    S.Panel(card) -- a facade refresh fades unknown regions before our repaint
    assert(Shown(c.fill) and Shown(c.rim), "art survives facade refreshes")
    print("PASS: Clean skin paints every role: slices, hover, press, disabled, selection glow, colours kept")
end

-- Off and restored under other themes --------------------------------------
do
    card:SetBackdropColor(0.11, 0.075, 0.047, 1); card:SetBackdropBorderColor(0.29, 0.21, 0.125, 1)
    local function Clean0()
        for _, frame in ipairs(made) do
            for _, part in pairs(Visuals(frame) or {}) do
                if part.pieces then
                    assert(part.visible == false, "slice hidden")
                    for _, piece in ipairs(part.pieces) do assert(not piece.shown) end
                else
                    assert(not part.shown, "cross hidden")
                end
            end
            local data = S.GetVisualState(frame)
            for _, key in ipairs({ "background", "overlay", "panelBackground", "buttonBackground", "buttonHover", "editBackground" }) do
                if data[key] and S.GetStyle() ~= "legacy" then assert(data[key].alpha == 1, key .. " restored") end
            end
        end
    end
    for _, theme in ipairs({ "eui", "clean", "mimezu", "clean", "legacy", "clean", "macmono", "clean", "legacy", "clean", "eui" }) do
        assert(S.SetTheme(theme) == theme)
        if theme == "clean" then
            assert(Shown(Visuals(card).fill) and S.GetVisualState(card).panelBackground.alpha == 0)
            assert(card.bg[4] == 0 and card.edge[4] == 0)
            assert(S.GetVisualState(close).closeGlyph.alpha == 0 and Visuals(close).cross.shown)
            local glyph = S.GetVisualState(close).closeGlyph
            assert(not glyph.shown, "atlas X hidden, not only faded")
            glyph:SetAlpha(1)
            assert(not glyph.shown, "another skin's alpha restore cannot bring the second X back")
            glyph:SetAlpha(0)
            local retro = Retro.objects[card]
            assert(not retro or not retro.border or retro.border[4] ~= 0, "RetroSkin ignores our zeroed backdrop")
        else
            Clean0()
            if theme == "legacy" then
                assert(Legacy.objects[card].visuals.main.shown and S.GetVisualState(card).panelBackground.alpha == 0,
                    "Blizzard Legacy takes over cleanly")
            else
                assert(Near(card.bg[1], 0.11) and card.bg[4] == 1 and Near(card.edge[1], 0.29) and card.edge[4] == 1,
                    "backdrop colours restored")
                assert(S.GetVisualState(card).panelBackground.alpha == 1)
            end
            if theme == "eui" or theme == "mimezu" then
                assert(S.GetVisualState(close).closeGlyph.alpha == 1 and close.label.alpha == 1, "close glyph restored")
                assert(S.GetVisualState(close).closeGlyph.shown, "close glyph shown again")
            end
        end
    end
    card:SetBackdropBorderColor(unpack(GOLD))
    assert(not Shown(Visuals(card).glow), "colour writes paint nothing while the theme is off")
    -- A surface excluded after painting recovers its own backdrop too.
    S.SetTheme("clean")
    local veil = CreateFrame("Frame")
    Clean:Surface(veil, { 0.1, 0.1, 0.1, 1 }, { 0.3, 0.3, 0.3, 1 })
    assert(Shown(Visuals(veil).fill) and veil.bg[4] == 0)
    veil.bindCardsLegacyRole = "none"; Clean:Refresh()
    assert(not Shown(Visuals(veil).fill) and veil.bg[4] == 1 and veil.edge[4] == 1)
    S.SetTheme("eui")
    print("PASS: Clean skin is off and fully restored under other themes (eui, mimezu, legacy, retro)")
end

-- TOC order -----------------------------------------------------------------
do
    local toc = Read("BindCards.toc"):gsub("\r\n", "\n")
    local order, index = {}, 0
    for line in toc:gmatch("[^\n]+") do
        if line:match("%.lua$") then index = index + 1; order[line] = index end
    end
    assert(order["CleanSkin.lua"], "CleanSkin.lua is loaded")
    assert(order["EUIFacade.lua"] < order["LegacySkin.lua"] and order["LegacySkin.lua"] < order["CleanSkin.lua"],
        "after the facade and LegacySkin")
    assert(order["RetroSkin.lua"] < order["CleanSkin.lua"], "outermost wrapper: restores before, paints after the others")
    assert(order["CleanSkin.lua"] < order["UI.lua"], "before UI.lua")
    print("PASS: TOC loads CleanSkin.lua after EUIFacade, LegacySkin and RetroSkin, before UI")
end
