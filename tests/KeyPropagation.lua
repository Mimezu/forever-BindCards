-- Run from the game folder. Keyboard propagation is protected in combat, so
-- UI.lua sets it only through SetKeyPropagation, which skips it in combat.
local root = "Interface/AddOns/BindCards/"
local file = assert(io.open(root .. "UI.lua"))
local source = file:read("*a")
file:close()

local helper = source:match("local function SetKeyPropagation%(frame, propagate%)(.-)\nend")
assert(helper, "SetKeyPropagation helper missing")
assert(helper:find("InCombat()", 1, true), "the helper skips combat")

-- Every mention outside the helper's own body is a direct call.
local outside = source:gsub("local function SetKeyPropagation%(frame, propagate%).-\nend", "", 1)
local direct = 0
for line in (outside .. "\n"):gmatch("([^\n]*)\n") do
    if line:find("SetPropagateKeyboardInput", 1, true) then
        direct = direct + 1
        print("direct call: " .. line)
    end
end
assert(direct == 0, direct .. " direct SetPropagateKeyboardInput calls in UI.lua")

-- The helper itself: nothing in combat, the value out of combat, nil-safe.
local InCombat = false
local env = setmetatable({ InCombat = function() return InCombat end, pcall = pcall }, { __index = _G })
local chunk = assert(loadstring("return function(frame, propagate)" .. helper .. "\nend"))
setfenv(chunk, env)
local SetKeyPropagation = chunk()
local frame = { SetPropagateKeyboardInput = function(self, v) self.value = v end }
SetKeyPropagation(frame, false)
assert(frame.value == false, "sets it out of combat")
InCombat = true
SetKeyPropagation(frame, true)
assert(frame.value == false, "leaves it alone in combat")
SetKeyPropagation(nil, true)
print("PASS: keyboard propagation only through the combat-safe helper")
