--[[
Copyright © 2013, 2014, 2020 Ricky Gall, Nifim
All rights reserved.

Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions are met:

    * Redistributions of source code must retain the above copyright
    notice, this list of conditions and the following disclaimer.
    * Redistributions in binary form must reproduce the above copyright
    notice, this list of conditions and the following disclaimer in the
    documentation and/or other materials provided with the distribution.
    * Neither the name of <addon name> nor the
    names of its contributors may be used to endorse or promote products
    derived from this software without specific prior written permission.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND
ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
DISCLAIMED. IN NO EVENT SHALL <your name> BE LIABLE FOR ANY
DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES
(INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND
ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
(INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
]]

_addon.name = 'autocontrol'
_addon.version = '2.2.0'
_addon.author = 'Nitrous (Shiva)'
_addon.commands = {'autocontrol','acon'}

require('tables')
require('strings')
require('logger')
require('sets')
res = require('resources')
config = require('config')
files = require('files')
chat = require('chat')

defaults = {}
defaults.bg = {}
defaults.bg.red = 0
defaults.bg.blue = 0
defaults.bg.green = 0
defaults.pos = {}
defaults.pos.x = 400
defaults.pos.y = 300
defaults.text = {}
defaults.text.red = 255
defaults.text.green = 255
defaults.text.blue = 255
defaults.text.font = 'Consolas'
defaults.text.size = 10
defaults.hud = {}                 -- the burden display (EnemyBar2 look)
defaults.hud.font = 'Grammara'
defaults.hud.size = 8
defaults.autosets = T{}
defaults.autosets.default = T{ }
defaults.AutoActivate = true
defaults.AutoDeusExAutomata = false
defaults.maneuvertimers = true
defaults.burdentracker = true
defaults.presets_imported = false
defaults.ui = {}                  -- the //acon ui window
defaults.ui.x = 200
defaults.ui.y = 200
defaults.ui.font_size = 10
defaults.ui.show_help = true
defaults.ui.owned_only = false
defaults.ui.tab = 'Sets'
defaults.ui.expanded = ''
defaults.ui.capacity_bonus = 4    -- elemental capacity from Puppetmaster job point gifts (0-4)
defaults.ui.show_button = true    -- the gold "Auto" One-Touch Button ([Btn] in the title bar or //acon button)
defaults.ui.button = {x = -9999, y = -9999}   -- its spot (-9999 = the starting spot, in the row with Hub, EB2...)

settings = config.load(defaults)

if not settings.presets_imported then import_presets_pending = true end
burden_hud = require('burdometer') -- has to be loaded after settings are parsed.
require("autoabils")
ui = require('ui')
ui.init(settings.ui)
recast_ids = {}
recast_ids.deactivate = res.job_abilities:with('english', 'Deactivate').recast_id
recast_ids.activate = res.job_abilities:with('english', 'Activate').recast_id
recast_ids.deusex = res.job_abilities:with('english', 'Deus Ex Automata').recast_id

petlessZones = S{50,235,234,224,284,233,70,257,251,14,242,250,226,245,
                 237,249,131,53,252,231,236,246,232,240,247,243,223,248,230,
                 26,71,244,239,238,241,256,257}

hud_wanted = false   -- you asked for the burden display (//acon show) this session

function initialize()
    ui.button_refresh()
    local player = windower.ffxi.get_player()
    if not player then
        windower.send_command('@wait 5;lua i autocontrol initialize')
        return
    end

    mjob_id = player.main_job_id
    atts = res.items:category('Automaton')

    local playermob = windower.ffxi.get_mob_by_index(player.index)
    while(playermob == nil) do
        coroutine.sleep(1)
        playermob = windower.ffxi.get_mob_by_index(player.index)
    end

    -- The burden display stays hidden until you ask for it (//acon show).
    if mjob_id == 18 and playermob.pet_index and settings.burdentracker and hud_wanted then
        burden_hud:show()
    end
end

windower.register_event('load', 'login', initialize)
windower.register_event('load', function()
    if import_presets_pending then import_presets_pending = nil; import_presets(false) end
end)

-- Built-in sets and their maneuver reminders (String Theory, BG-Wiki) live in presets.lua.
presets = require('presets')
maneuver_hints = {}
for _, p in ipairs(presets) do
    if p.hint then maneuver_hints[p.name:lower()] = p.hint end
end

-- Copy built-in sets into your saved sets. Never overwrites a set you already have.
-- Runs once on first load; //acon presets runs it again (e.g. to get back one you deleted).
function import_presets(announce)
    local added = {}
    for _, p in ipairs(presets) do
        local name = p.name:lower()
        if not settings.autosets[name] then
            local set = T{}
            for k, v in pairs(p) do
                if k == 'head' or k == 'frame' or k:match('^slot%d%d$') then set[k] = v:lower() end
            end
            settings.autosets[name] = set
            added[#added + 1] = name
        end
    end
    settings.presets_imported = true
    config.save(settings, 'all')
    if announce or #added > 0 then
        log(#added > 0 and ('Added preset sets: ' .. table.concat(added, ', ')) or 'You already have every preset set.')
    end
end

function is_pup()
    local player = windower.ffxi.get_player()
    if not player or player.main_job_id ~= 18 then
        error('You are not on Puppetmaster.')
        return false
    end
    return true
end

function show_maneuver_hint(autoset)
    local hint = maneuver_hints[autoset:lower()]
    if hint then
        windower.add_to_chat(207, '[Maneuvers] ' .. hint)
    end
end

function attach_set(autoset)
    autoset = autoset:lower()
    if not is_pup() then return end
    if not settings.autosets[autoset] or autoset == 'default' then
        error('No set named ' .. autoset .. '. //acon setlist shows your sets.')
        return
    end
    equip_table(settings.autosets[autoset], autoset)
end

-- Equip a set table ({head=, frame=, slot01=...slot12=}, names). Deactivates the automaton first if it's out.
-- `label` names it in messages and picks the maneuver hint (a saved set's name, or 'draft').
function equip_table(set, label)
    if not is_pup() then return end
    local current = get_current_autoset()
    local function same(a, b)
        for _, k in ipairs({'head', 'frame', 'slot01', 'slot02', 'slot03', 'slot04', 'slot05', 'slot06',
            'slot07', 'slot08', 'slot09', 'slot10', 'slot11', 'slot12'}) do
            if (a[k] and a[k]:lower()) ~= (b[k] and b[k]:lower()) then return false end
        end
        return true
    end
    if current and same(set, current) then
        log('The '..label..' set is already equipped.')
        show_maneuver_hint(label)
        return
    end

    local playermob = windower.ffxi.get_mob_by_index(windower.ffxi.get_player().index)
    if playermob and playermob.pet_index and playermob.pet_index ~= 0 then
        local recast = windower.ffxi.get_ability_recasts()[recast_ids.deactivate]
        if recast == 0 then
            windower.send_command('input /pet "Deactivate" <me>')
            log('Deactivating ' .. windower.ffxi.get_mjob_data().name .. '.')
            coroutine.schedule(function() equip_table(set, label) end, 2)
        elseif recast then
            error('Deactivate is on cooldown. Wait ' .. math.ceil(recast) .. ' seconds and try again.')
        end
    else
        windower.ffxi.reset_attachments()
        log('Starting to equip '..label..' to '..windower.ffxi.get_mjob_data().name..'.')
        set_attachments_from_autoset(set, 'head', label)
    end
end

-- Item id for an attachment, head or frame name (case-insensitive). nil if unknown.
function attachment_id(name)
    if type(name) ~= 'string' then return nil end
    name = name:lower():match('^%s*(.-)%s*$')
    if name == '' then return nil end
    for att in atts:it() do
        if att.id > 5000 and att.name:lower() == name then return att.id end
    end
    return nil
end

-- Equips head, frame, then slots 1-12, one every 0.5s. Missing entries are skipped
-- (fixed: a set with an empty slot, or no head/frame, used to crash halfway through).
function set_attachments_from_autoset(set, slot, label)
    if type(set) == 'string' then label = set; set = settings.autosets[set] end
    if not set then return end
    label = label or 'set'
    if slot == 'head' or slot == 'frame' then
        local id = attachment_id(set[slot])
        if id then windower.ffxi.set_attachment(id)
        elseif set[slot] then error('Unknown ' .. slot .. ': ' .. tostring(set[slot])) end
        coroutine.schedule(function() set_attachments_from_autoset(set, slot == 'head' and 'frame' or 1, label) end, 0.5)
        return
    end
    slot = tonumber(slot)
    local name = set['slot' .. tostring(slot):zfill(2)]
    local id = attachment_id(name)
    if id then windower.ffxi.set_attachment(id, slot)
    elseif name then error('Unknown attachment in slot ' .. slot .. ': ' .. tostring(name)) end

    if slot < 12 then
        coroutine.schedule(function() set_attachments_from_autoset(set, slot + 1, label) end, id and 0.5 or 0)
    else
        log(windower.ffxi.get_mjob_data().name..' has been equipped with the '..label..' set.')
        show_maneuver_hint(label)
        if ui and ui.refresh then ui.refresh() end
        if not petlessZones:contains(windower.ffxi.get_info().zone) then
            coroutine.schedule(activate_puppet, 0.5)
        end
    end
end

function activate_puppet()
    local recasts = windower.ffxi.get_ability_recasts()
    if settings.AutoActivate and recasts[recast_ids.activate] == 0 then
        windower.send_command('input /ja "Activate" <me>')
    elseif settings.AutoDeusExAutomata and recasts[recast_ids.deusex] == 0 then
        if settings.AutoActivate then
            log('Activate is down, using Deus Ex Automata instead.')
        end
        windower.send_command('input /ja "Deus Ex Automata" <me>')
    elseif settings.AutoActivate and settings.AutoDeusExAutomata then
        log('Activate and Deus Ex Automata timers were not ready.')
    elseif settings.AutoActivate then
        log('Activate timer was not ready.')
    elseif settings.AutoDeusExAutomata then
        log('Deus Ex Automata timer was not ready.')
    end
end

-- The automaton's current head, frame and attachments as a set table (names, lowercase).
-- Fixed: empty slots (0) or unknown ids no longer error.
function get_current_autoset()
    if not is_pup() then return nil end
    local autoTable = T{}
    local mjob_data = windower.ffxi.get_mjob_data()
    local function name(id) return id and id ~= 0 and atts[id] and atts[id].name:lower() or nil end
    for i = 1, 12 do
        autoTable['slot' .. tostring(i):zfill(2)] = name(mjob_data.attachments and mjob_data.attachments[i])
    end
    autoTable.head = name(mjob_data.head)
    autoTable.frame = name(mjob_data.frame)
    return autoTable
end

function save_set(setname)
    setname = setname:lower()
    if setname == 'default' then 
        error('Please choose a name other than default.') 
        return 
    end

    local current = get_current_autoset()
    if not current then return end
    settings.autosets[setname] = current
    config.save(settings, 'all')
    notice('Set '..setname..' saved.')
end

-- //acon add <slot> <attachment>: equip one attachment (automaton must be deactivated).
-- Fixed: this command called a function that didn't exist.
function add_attachment(name, slot)
    slot = tonumber(slot)
    if not slot or slot < 1 or slot > 12 then error('Slot must be 1-12.') return end
    local id = attachment_id(name)
    if not id then error('Unknown attachment: ' .. name) return end
    windower.ffxi.set_attachment(id, slot)
    log('Set slot ' .. slot .. ' to ' .. atts[id].name .. '.')
end

function get_autoset_list()
    log('Listing sets:')
    for key,_ in pairs(settings.autosets) do
        if key ~= 'default' then
            local n = 0
            for i = 1, 12 do
                if settings.autosets[key]['slot' .. tostring(i):zfill(2)] then n = n + 1 end
            end
            log('\t' .. key .. ': ' .. n .. ' attachments.')
        end
    end
end

function get_autoset_content(autoset)
    autoset = autoset:lower()
    if not settings.autosets[autoset] then error('No set named ' .. autoset .. '.') return end
    log('Getting '..autoset..'\'s attachment list:')
    settings.autosets[autoset]:vprint()
end

-- Fixed: help, show/hide and the burden display settings work on any job.
local needs_pup = S{'saveset', 'add', 'equipset', 'e', 'equip', 'list'}

windower.register_event('addon command', function(comm, ...)
    local args = L{...}
    comm = (comm or 'help'):lower()
    if needs_pup:contains(comm) and not is_pup() then return end

    if comm == 'saveset' then
        if args[1] then
            save_set(args[1])
        end
    elseif comm == 'add' then
        if args[2] then
            local slot = args[1]
            local attach = args:slice(2):concat(' ')
            add_attachment(attach,slot)
        end
    elseif comm == 'equipset' or comm == 'e' or comm == 'equip' then
        if args[1] then
            attach_set(args[1])
        end
    elseif comm == 'presets' then
        import_presets(true)
        if ui.is_open() then ui.data_changed() end
    elseif comm == 'setlist' then
        get_autoset_list()
    elseif comm == 'attlist' then
        if args[1] then
            get_autoset_content(args[1])
        end
    elseif comm == 'list' then
        local current = get_current_autoset()
        if current then current:vprint() end
    elseif comm == "maneuvertimers" or comm == "mt" then
        -- Fixed: this flipped an unused variable. It now turns the attachment ability timers on/off.
        settings.maneuvertimers = not settings.maneuvertimers
        config.save(settings, 'all')
        log('Attachment ability timers: ' .. (settings.maneuvertimers and 'on' or 'off'))
    elseif S{'fonttype','fontsize','pos','bgcolor','txtcolor'}:contains(comm) then
            if comm == 'fonttype' then burden_hud:font(args[1])
        elseif comm == 'fontsize' then burden_hud:size(args[1])
        elseif comm == 'pos' then burden_hud:pos(args[1], args[2])
        elseif comm == 'bgcolor' then burden_hud:bgcolor(args[1], args[2], args[3])
        elseif comm == 'txtcolor' then burden_hud:color(args[1], args[2], args[3])
        end
        config.save(settings, 'all')
    elseif comm == 'ui' or comm == 'window' or comm == 'w' then
        if args[1] == 'reset' then ui.reset_pos()
        elseif args[1] == 'capacity' and tonumber(args[2]) then
            settings.ui.capacity_bonus = math.max(0, math.min(4, tonumber(args[2])))
            config.save(settings, 'all')
            log('Capacity bonus from gifts: +' .. settings.ui.capacity_bonus)
            ui.data_changed()
        else ui.toggle() end
    elseif comm == 'button' then
        local v = (args[1] or ''):lower()
        if v == 'reset' then ui.button_reset(); log('Auto button moved back to its starting spot.')
        else
            local on = (v == 'on') or (v ~= 'off' and settings.ui.show_button == false)
            ui.set_button(on)
            log('Auto button ' .. (on and 'on (click it to open the window; drag to move it).' or 'off. //acon ui still opens the window.'))
        end
    elseif comm == 'show' then hud_wanted = true; burden_hud:show()
    elseif comm == 'hide' then hud_wanted = false; burden_hud:hide()
    elseif comm == 'settings' then 
        log('BG: R: '..settings.bg.red..' G: '..settings.bg.green..' B: '..settings.bg.blue)
        log('Font: '..settings.text.font..' Size: '..settings.text.size)
        log('Text: R: '..settings.text.red..' G: '..settings.text.green..' B: '..settings.text.blue)
        log('Position: X: '..settings.pos.x..' Y: '..settings.pos.y)
    else
        log('Autosets command list:')
        log('  1. help - Brings up this menu.')
        log('  2. setlist - list all saved automaton sets.')
        log('  3. saveset <setname> - saves <setname> to your settings.')
        log('  4. equipset or equip or e <setname> - equips <setname> to your automaton.')
        log('  5. attlist <setname> - gets the attachment list for <setname>')
        log('  6. list - gets the list of currently equipped attachments.')
        log('  7. maneuvertimers (mt) - Toggles the attachment ability timers on/off.')
        log('  8. add <slot> <attachment> - equips one attachment (deactivate first).')
        log('  9. ui - opens or closes the window (ui reset: move it back; ui capacity <0-4>: gift bonus).')
        log('  10. presets - adds any built-in sets you don\'t have (never overwrites yours).')
        log('  11. button [on|off|reset] - the gold Auto button that opens the window ([Btn] in its title bar too).')
        log('The following all correspond to the burden display (drag it by its "Burden" title):')
        log('  fonttype <name> | fontsize <size> | pos <x> <y> | txtcolor <r> <g> <b>')
        log('  settings - shows current settings')
        log('  show/hide - shows or hides the burden display (hidden until you show it).')
    end
end)

windower.register_event('mouse', function(kind, x, y, delta, blocked)
    if blocked then return end
    return ui.mouse(kind, x, y, delta)
end)

local last_tick = 0
windower.register_event('prerender', function()
    local now = os.time()
    if now ~= last_tick then last_tick = now; ui.tick() end
end)

windower.register_event('incoming chunk', function(id)
    if id == 0x044 then ui.data_changed() end
end)

windower.register_event("job change", function(main_job_id)
    if main_job_id ~= 18 and ui.is_open() then ui.close() end
    if main_job_id == 18 and settings.burdentracker and hud_wanted then
        burden_hud:show()
    else
        burden_hud:hide()
    end
end)
