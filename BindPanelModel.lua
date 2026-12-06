-- The binding panel's words: what a saved binding is (key, click-cast or
-- gamepad) and how it reads as key caps. No frames here (tests/ForeverBindPanelModel.lua).
local _, private = ...
local BindCards = _G.BindCards or private or {}
local M = {}
BindCards.BindPanelModel = M

M.MAX = 8
M.MODES = { "key", "click", "pad" }

local MODIFIER_NAMES = { SHIFT = "Shift", CTRL = "Ctrl", ALT = "Alt" }
local NAMED = {
    SPACE = "Space", TAB = "Tab", ENTER = "Enter", ESCAPE = "Esc", BACKSPACE = "Backspace",
    DELETE = "Del", INSERT = "Ins", HOME = "Home", END = "End", PAGEUP = "PgUp", PAGEDOWN = "PgDn",
    UP = "Up", DOWN = "Down", LEFT = "Left", RIGHT = "Right",
    MOUSEWHEELUP = "Wheel Up", MOUSEWHEELDOWN = "Wheel Down",
    NUMPADPLUS = "Num +", NUMPADMINUS = "Num -", NUMPADMULTIPLY = "Num *",
    NUMPADDIVIDE = "Num /", NUMPADDECIMAL = "Num .",
}
-- Mouse buttons: "Left" etc. on unit frames (click-cast), "Mouse 4" as keys.
local CLICK_NAMES = { BUTTON1 = "Left", BUTTON2 = "Right", BUTTON3 = "Middle", BUTTON4 = "Mouse 4", BUTTON5 = "Mouse 5" }
local SHORT_MOUSE = { BUTTON1 = "M1", BUTTON2 = "M2", BUTTON3 = "M3", BUTTON4 = "M4", BUTTON5 = "M5",
    MOUSEWHEELUP = "MwU", MOUSEWHEELDOWN = "MwD" }
local PAD_NAMES = {
    PAD1 = "South", PAD2 = "East", PAD3 = "West", PAD4 = "North",
    PADDUP = "Up", PADDDOWN = "Down", PADDLEFT = "Left", PADDRIGHT = "Right",
}
local PAD_LAYERS = { base = {}, lt = { "LT" }, rt = { "RT" }, both = { "LT", "RT" } }

-- "ALT-SHIFT-Q" -> { "SHIFT", "ALT" } (display order Shift, Ctrl, Alt), "Q"
local function Split(key)
    local mods, base = {}, key
    while true do
        local token, rest = base:match("^([A-Z]+)%-(.+)$")
        if not token or not MODIFIER_NAMES[token] then break end
        mods[token], base = true, rest
    end
    local ordered = {}
    for _, name in ipairs({ "SHIFT", "CTRL", "ALT" }) do
        if mods[name] then ordered[#ordered + 1] = name end
    end
    return ordered, base
end

local function BaseName(base)
    if CLICK_NAMES[base] then return CLICK_NAMES[base] end
    if NAMED[base] then return NAMED[base] end
    local pad = base:match("^NUMPAD(%d)$")
    if pad then return "Num " .. pad end
    local mouse = base:match("^BUTTON(%d+)$")
    if mouse then return "Mouse " .. mouse end
    return base
end

-- Kind of a saved binding: "key", "click" or "pad".
function M.Kind(addon, key)
    if addon:ParseGamepadShortcut(key) or addon:IsGamepadShortcut(key) then return "pad" end
    if addon:ParseHoverBinding(key) then return "click" end
    return "key"
end

-- One saved binding as the panel shows it:
-- { key, kind, caps = {"Shift","2"}, short = "S-2", mods = {SHIFT=true},
--   base = "2" | "BUTTON3" | "PAD1", scope = "HELP"|"HARM"|"ANY", bar = 1..3, layer = "lt" }
function M.Describe(addon, key)
    local info = { key = key, kind = M.Kind(addon, key), caps = {}, mods = {} }
    if info.kind == "pad" then
        local gesture = addon:ParseGamepadShortcut(key)
        if not gesture then
            info.caps[1] = key; info.short = key
            return info
        end
        info.bar, info.layer, info.base = gesture.page, gesture.layer, gesture.button
        for _, name in ipairs(PAD_LAYERS[gesture.layer] or {}) do info.caps[#info.caps + 1] = name end
        info.caps[#info.caps + 1] = PAD_NAMES[gesture.button] or gesture.button
        info.short = table.concat(info.caps, "+")
        return info
    end
    local inner = key
    if info.kind == "click" then
        local hover = addon:ParseHoverBinding(key)
        info.scope, inner = hover.scope, hover.key
    end
    local mods, base = Split(inner)
    info.base = base
    local short = {}
    for _, name in ipairs(mods) do
        info.mods[name] = true
        info.caps[#info.caps + 1] = MODIFIER_NAMES[name]
        short[#short + 1] = name:sub(1, 1)
    end
    info.caps[#info.caps + 1] = BaseName(base)
    short[#short + 1] = SHORT_MOUSE[base] or base
    info.short = table.concat(short, "-")
    return info
end

-- Every binding of an entry, in saved order, plus the same split by kind.
function M.List(addon, entry)
    local all, byKind = {}, { key = {}, click = {}, pad = {} }
    for _, key in ipairs(entry and entry.bindings or {}) do
        local info = M.Describe(addon, key)
        all[#all + 1] = info
        local group = byKind[info.kind]
        group[#group + 1] = info
    end
    return all, byKind
end

-- The mode a panel opens in: the first binding's kind, else Key.
function M.OpeningMode(addon, entry)
    local first = entry and entry.bindings and entry.bindings[1]
    return first and M.Kind(addon, first) or "key"
end

-- Friendly/Hostile toggles for a scope.
function M.ScopeFlags(scope)
    return scope == "HELP" or scope == "ANY", scope == "HARM" or scope == "ANY"
end

M.CLICK_NAMES, M.PAD_NAMES, M.MODIFIER_NAMES = CLICK_NAMES, PAD_NAMES, MODIFIER_NAMES
