local root = (arg and arg[0] or ''):match('^(.*)[/\]tests[/\]') or '.'
local addon = {}
assert(loadfile(root .. '/UIHelpers.lua'))('BindCards', addon)
local size = addon.UIHelpers.NameFontSize
assert(size(48) == 8 and size(38) == 8, 'large icons keep the old 8')
assert(size(36) == 7, '36 px icons get 7')
assert(size(30) == 6 and size(24) == 6 and size(18) == 6, 'never below 6')
print('ForeverNameFontSize ok')
