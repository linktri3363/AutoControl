-- Clicks through the window with Windower mocked out. Run from the repo root: python3 tests/run.py tests/ui_smoke.lua
package.path = './?.lua;' .. package.path
dofile('tests/harness.lua')
local TM = {}
TM.__index = TM
function TM.map(t, f) local o = {} for k, v in pairs(t) do o[k] = f(v) end return setmetatable(o, TM) end
function TM.equals(a, b) for k, v in pairs(a) do if b[k] ~= v then return false end end for k, v in pairs(b) do if a[k] ~= v then return false end end return true end
T = function(t) return setmetatable(t or {}, TM) end
local parts = {
  {id = 8193, en = 'Valoredge Head', slot = 1, elements = {[0]=4,4,4,4,4,4,4,4}},
  {id = 8224, en = 'Valoredge Frame', slot = 2, elements = {[0]=4,4,4,4,4,4,4,4}},
}
for k = 1, 40 do parts[#parts + 1] = {id = 8448 + k, en = 'Attachment ' .. k, slot = 3, subtype = 2 + (k % 8), elements = {[0]=0,0,0,0,0,0,0,0}} end
package.preload['resources'] = function() return {items = {category = function() return {it = function()
  local i = 0 return function() i = i + 1 return parts[i] end end} end}} end
package.preload['burden'] = function() return {threshold = 30, decay_rate = 1} end
local saves = 0
config = {save = function() saves = saves + 1 end}
settings = {autosets = {default = T{}, mine = T{head = 'valoredge head', frame = 'valoredge frame', slot01 = 'attachment 1'}},
  ui = {x = 200, y = 150, font_size = 10, show_help = true, tab = 'Sets', owned_only = false, capacity_bonus = 0, expanded = 'none'}}
windower = {add_to_chat = function() end, send_command = function() end,
  ffxi = {get_player = function() return {main_job_id = 18, main_job = 'PUP'} end,
    get_mjob_data = function() return {name = 'Auto', head = 8193, frame = 8224, attachments = {8449}, available_heads = {8193},
      available_frames = {8224}, available_attachments = {8449, 8450}} end}}
local UI = require('ui')
UI.init(settings.ui)
local fails = 0
local function check(c, w) if not c then fails = fails + 1 print('FAIL: ' .. w) else print('ok   ' .. w) end end
local function click(id) local r = UI.rect(id); UI.mouse(0, r[1], r[2]); UI.mouse(1, r[1], r[2]); UI.mouse(2, r[1], r[2]) end
local ok, err = pcall(UI.open)
check(ok, 'open ' .. tostring(err))
check(UI.is_open() and UI.widget('row1').box._shown and UI.widget('help').box._shown, 'rows and help shown')
local st, draft = UI.state()
check(draft.head == 8193 and draft.from == 'mine', 'editor starts as the automaton (matches set "mine")')
local r = UI.rect('row1'); UI.mouse(0, r[1], r[2])
check(UI.widget('detail').label._text ~= '', 'hover fills details')
for k = 1, 3 do local w = UI.widget('tab' .. k); if w and w.label._text:find('Attach') then click('tab' .. k) end end
check(settings.ui.tab == 'Attachments', 'attachments tab')
local top1 = UI.widget('row1').label._text
UI.mouse(10, r[1], r[2], -1); UI.mouse(10, r[1], r[2], -1)
check(UI.widget('row1').label._text ~= top1 or not UI.widget('thumb').visible, 'wheel scrolls (or nothing to scroll)')
click('helpbtn')
check(not settings.ui.show_help and not UI.widget('help').box._shown, 'help toggles off')
local before = saves
UI.mouse(1, 210, 155); UI.mouse(0, 230, 175); UI.mouse(2, 230, 175)
check(settings.ui.x == 220 and settings.ui.y == 170 and saves > before, 'drag moves and saves')
click('close')
check(not UI.is_open() and not UI.widget('row1').box._shown, 'close hides')
print(fails == 0 and 'ALL PASS' or fails .. ' FAILED')
