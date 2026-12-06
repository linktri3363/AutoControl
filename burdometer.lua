local sets = require("sets")
local texts = require("texts")
local burden = require("burden")

local pet_actions = 
{
    [136] = "activate",
    [139] = "deactivate",
    [141] = "fire",
    [142] = "ice",
    [143] = "wind",
    [144] = "earth",
    [145] = "thunder",
    [146] = "water",
    [147] = "light",
    [148] = "dark",
    [309] = "cooldown",
    [310] = "deus_ex_automata",
}

local maneuvers = 
S{
    141,
    142,
    143,
    144,
    145,
    146,
    147,
    148,
}

-- On-screen burden display, in EnemyBar2's look: bold stroked Grammara, no background, colour by state.
-- One line per element: burden, seconds until it has cooled off, and overload chance.
-- Drag it by the "Burden" title. Settings: settings.hud (font, size) and settings.pos (where it is).
local ELEMENTS = {'fire', 'ice', 'wind', 'earth', 'thunder', 'water', 'light', 'dark'}
local LABEL = {fire = 'Fire', ice = 'Ice', wind = 'Wind', earth = 'Earth', thunder = 'Thunder', water = 'Water',
    light = 'Light', dark = 'Dark'}
local ELEMENT_RGB = {fire = {255, 110, 90}, ice = {150, 200, 255}, wind = {110, 230, 110}, earth = {220, 190, 110},
    thunder = {230, 130, 255}, water = {110, 150, 255}, light = {245, 245, 255}, dark = {170, 150, 190}}
local COL = {header = {200, 220, 255}, calm = {235, 235, 235}, risk = {255, 215, 0}, danger = {255, 90, 90},
    dim = {150, 160, 180}}
local STROKE = {width = 2, alpha = 180, red = 50, green = 50, blue = 50}
local COLUMNS = {0, 56, 86, 118}            -- x of name / burden / seconds / risk at size 8 (scaled with size)

settings.hud = settings.hud or {}
settings.hud.font = settings.hud.font or 'Grammara'
settings.hud.size = tonumber(settings.hud.size) or 8

local hud = {visible = false, rows = {}, header = {}}

local function new_text(rgb)
    return texts.new('', {
        pos = {x = 0, y = 0},
        text = {font = settings.hud.font, size = settings.hud.size, red = rgb[1], green = rgb[2], blue = rgb[3],
            stroke = STROKE},
        flags = {bold = true, draggable = false, italic = false},
        bg = {visible = false},
    })
end

local function all_texts()
    local list = {}
    for _, t in ipairs(hud.header) do list[#list + 1] = t end
    for _, e in ipairs(ELEMENTS) do for _, t in ipairs(hud.rows[e]) do list[#list + 1] = t end end
    return list
end

local function build()
    for _, t in ipairs(hud.header[1] and all_texts() or {}) do t:destroy() end
    hud.header = {new_text(COL.header), new_text(COL.dim), new_text(COL.dim), new_text(COL.dim)}
    hud.header[1]:text('Burden')
    hud.header[2]:text('')
    hud.header[3]:text('Cool')
    hud.header[4]:text('Risk')
    for _, e in ipairs(ELEMENTS) do
        hud.rows[e] = {new_text(ELEMENT_RGB[e]), new_text(COL.calm), new_text(COL.dim), new_text(COL.dim)}
        hud.rows[e][1]:text(LABEL[e])
    end
end

local function place()
    local x, y = settings.pos.x, settings.pos.y
    local scale = settings.hud.size / 8
    local line = math.floor(settings.hud.size * 1.75 + 0.5)
    for k, t in ipairs(hud.header) do t:pos(x + math.floor(COLUMNS[k] * scale), y) end
    for r, e in ipairs(ELEMENTS) do
        for k, t in ipairs(hud.rows[e]) do t:pos(x + math.floor(COLUMNS[k] * scale), y + r * line) end
    end
end

function update_hud(element)
    local row = hud.rows[element]
    if not row then return end
    local value = burden[element] or 0
    local risk = math.max(0, value - burden.threshold)
    local rgb = risk > 33 and COL.danger or (risk > 0 and COL.risk or COL.calm)
    row[2]:text(tostring(math.floor(value)))
    row[2]:color(rgb[1], rgb[2], rgb[3])
    local secs = math.floor((value / burden.decay_rate) * 3)
    row[3]:text(secs > 0 and (secs .. 's') or '-')
    row[4]:text(risk > 0 and (risk .. '%') or '-')
    row[4]:color(rgb[1], rgb[2], rgb[3])
end

function hud:show() self.visible = true; for _, t in ipairs(all_texts()) do t:show() end end
function hud:hide() self.visible = false; for _, t in ipairs(all_texts()) do t:hide() end end
function hud:pos(x, y)
    x, y = tonumber(x), tonumber(y)
    if x and y then settings.pos.x, settings.pos.y = x, y; place() end
end
function hud:size(n)
    n = tonumber(n)
    if not n then return end
    settings.hud.size = math.max(6, math.min(24, n))
    build(); place()
    for _, e in ipairs(ELEMENTS) do update_hud(e) end
    if self.visible then self:show() end
end
function hud:font(name)
    if not name then return end
    settings.hud.font = name
    self:size(settings.hud.size)
end
-- Text colour for calm values (old txtcolor command)
function hud:color(r, g, b)
    r, g, b = tonumber(r), tonumber(g), tonumber(b)
    if r and g and b then COL.calm = {r, g, b}; for _, e in ipairs(ELEMENTS) do update_hud(e) end end
end
-- The EnemyBar2 look has no background; kept so the old bgcolor command doesn't error.
function hud:bgcolor() windower.add_to_chat(207, '[AutoControl] The burden display has no background now (EnemyBar2 style).') end

build()
place()

-- Drag the display by its "Burden" title.
local drag
windower.register_event('mouse', function(kind, x, y, delta, blocked)
    if blocked or not hud.visible then return end
    if kind == 1 and hud.header[1]:hover(x, y) then
        drag = {dx = x - settings.pos.x, dy = y - settings.pos.y}
        return true
    elseif kind == 0 and drag then
        settings.pos.x, settings.pos.y = x - drag.dx, y - drag.dy
        place()
        return true
    elseif kind == 2 and drag then
        drag = nil
        config.save(settings, 'all')
        return true
    end
end)

windower.register_event("action", function(act)
    local abil_id = act['param']
    local actor_id = act['actor_id']
    local player = windower.ffxi.get_player()
    -- Fixed: check the job first, and don't look up the player mob (it can be missing while zoning).
    if not player or player.main_job_id ~= 18 then
        return
    end

    if act["category"] == 6 and actor_id == player.id and pet_actions[abil_id] then
        burden:update(pet_actions[abil_id]) -- Always assumes good burden (+15).
        if maneuvers:contains(abil_id) then
            if act.targets[1].actions[1].param > 0 then
                burden[pet_actions[abil_id]] = burden.threshold + act.targets[1].actions[1].param -- Corrects for bad burden when over threshold.
            end
            update_hud(pet_actions[abil_id])
        end
    end
end)

local function decay_event()
    for element in pairs(burden) do
        update_hud(element)
    end
end
burden.set_decay_event(decay_event)

windower.register_event("zone change", function()
    burden:zone()
end)

local function update_decay_rate(buff_id)
    if buff_id == 305 then
        burden:update_decay_rate()
    end
end

windower.register_event("gain buff", update_decay_rate)
windower.register_event("lose buff", update_decay_rate)

decay_event()

return hud
