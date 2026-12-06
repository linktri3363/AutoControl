-- The burden display, with Windower mocked out. Run from the repo root: python3 tests/run.py tests/hud_smoke.lua
package.path = './?.lua;' .. package.path
dofile('tests/harness.lua')
local events = {}
local saves = 0
windower = {register_event = function(name, f) events[name] = events[name] or {}; table.insert(events[name], f) end,
  add_to_chat = function() end, ffxi = {get_player = function() return nil end}}
config = {save = function() saves = saves + 1 end}
package.preload['sets'] = function() return {} end
S = function(t) local s = {} for _, v in ipairs(t) do s[v] = true end return setmetatable(s, {__index = {contains = function(self, x) return self[x] end}}) end
package.preload['burden'] = function()
  local b = {fire = 0, ice = 0, wind = 0, earth = 0, thunder = 0, water = 0, light = 0, dark = 0, threshold = 30, decay_rate = 1}
  b.set_decay_event = function(f) b.decay_event = f end
  return b
end
settings = {pos = {x = 400, y = 300}}
local hud = require('burdometer')
local burden = require('burden')
local fails = 0
local function check(c, w) if not c then fails = fails + 1 print('FAIL: ' .. w) else print('ok   ' .. w) end end
hud:show()
check(settings.hud.font == 'Grammara' and settings.hud.size == 8, 'defaults: Grammara 8')
burden.fire = 20; update_hud('fire')
burden.ice = 45; update_hud('ice')
burden.wind = 80; update_hud('wind')
local found = {}
for _, o in ipairs(OBJECTS) do if not o._destroyed then found[o._text] = o end end
check(found['Burden'] and found['Fire'] and found['Dark'], 'title and element names')
check(found['20'] and found['20']._color[1] == 235 and found['60s'], 'calm value white, cool-down seconds')
check(found['45']._color[1] == 255 and found['45']._color[2] == 215 and found['15%'], 'risk shows gold with %')
check(found['80']._color[2] == 90 and found['50%'], 'over 33% risk shows red')
local title = found['Burden']
local mouse = events.mouse[1]
check(mouse(1, title._pos[1] + 5, title._pos[2] + 5) == true, 'press on title starts drag')
mouse(0, title._pos[1] + 25, title._pos[2] + 15)
check(settings.pos.x == 420 and settings.pos.y == 310 and found['Fire']._pos[1] == 420, 'drag moves the whole display')
mouse(2, 0, 0)
check(saves == 1, 'drop saves position')
hud:size(12)
local big
for _, o in ipairs(OBJECTS) do if not o._destroyed and o._text == 'Burden' then big = o end end
check(big and big ~= title, 'size rebuilds the display')
hud:hide()
check(not big._shown, 'hide')
print(fails == 0 and 'ALL PASS' or fails .. ' FAILED')
