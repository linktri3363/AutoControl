--------------------------------------------------------------------------------------------------
-- ui.lua - AutoControl's window. Same look and controls as bluGuide and MacroBuilder.
-- By Linktri. MIT License (see LICENSE).
--
-- Left: the editor - head, frame, 12 slots and elemental capacity. It starts as what your automaton
-- has on. Change it, then press [Equip] to put it on your automaton (or [Save] to update the set it
-- came from).
-- Right: Sets / Attachments / Burden tabs.
--------------------------------------------------------------------------------------------------
local ui     = require('linkui')   -- shared window toolkit (copy of the LinkUI library)
local res    = require('resources')
local burden = require('burden')

local UI = {}

local PAD, GAP = 8, 4
local ROW_H, LINE_H = 22, 16
local SET_W, LIST_W = 214, 336
local BAR_W = 6
local BODY_ROWS = 24
local W = PAD + SET_W + PAD + LIST_W + PAD
local X_LIST = PAD + SET_W + PAD
local Y_TITLE, Y_TABS, Y_BODY = 0, 26, 52
local Y_DETAIL = Y_BODY + BODY_ROWS * LINE_H + GAP
local DETAIL_H = 36
local Y_HELP = Y_DETAIL + DETAIL_H + GAP
local HELP_H = 70
local SCROLL_STEP = 3

local C = ui.palette({entry = {255, 30, 37, 50}})
local WHITE, DIM, GOLD = '\\cs(235,235,235)', '\\cs(150,160,180)', '\\cs(255,210,110)'
local GREEN, RED, GREY = '\\cs(110,255,110)', '\\cs(255,110,110)', '\\cs(120,124,132)'

local ELEMENTS = {[0] = 'Fire', 'Ice', 'Wind', 'Earth', 'Thunder', 'Water', 'Light', 'Dark'}
local SHORT = {[0] = 'Fi', 'Ic', 'Wi', 'Ea', 'Th', 'Wa', 'Li', 'Da'}
local ELEMENT_COLOR = {
	[0] = '\\cs(255,110,90)', '\\cs(150,200,255)', '\\cs(110,230,110)', '\\cs(220,190,110)',
	'\\cs(230,130,255)', '\\cs(110,150,255)', '\\cs(245,245,255)', '\\cs(170,150,190)',
}
local SLOT_KEYS = {}
for i = 1, 12 do SLOT_KEYS[i] = ('slot%02d'):format(i) end

local TABS = {'Sets', 'Attachments', 'Burden'}

local cfg                                  -- settings.ui
local state = {open = false, rows = {}, scroll = {}}
local draft = {head = nil, frame = nil, slots = {}, from = nil}   -- item ids; `from` = set name it came from
local parts                                -- {heads, frames, by_element[0..7], by_id}

--------------------------------------------------------------------------------------------------
-- Automaton data
--------------------------------------------------------------------------------------------------
local function load_parts()
	if parts then return parts end
	parts = {heads = {}, frames = {}, by_element = {}, by_id = {}, by_name = {}}
	for e = 0, 7 do parts.by_element[e] = {} end
	for item in res.items:category('Automaton'):it() do
		if item.id > 5000 and item.elements then
			local p = {id = item.id, name = item.en, slot = item.slot, elements = item.elements, element = item.subtype and item.subtype - 2}
			parts.by_id[item.id] = p
			parts.by_name[item.en:lower()] = p
			if item.slot == 1 then parts.heads[#parts.heads + 1] = p
			elseif item.slot == 2 then parts.frames[#parts.frames + 1] = p
			elseif p.element and parts.by_element[p.element] then parts.by_element[p.element][#parts.by_element[p.element] + 1] = p end
		end
	end
	local function by_name(a, b) return a.name < b.name end
	table.sort(parts.heads, by_name); table.sort(parts.frames, by_name)
	for e = 0, 7 do table.sort(parts.by_element[e], by_name) end
	return parts
end

local function mjob()
	local p = windower.ffxi.get_player()
	if not p or p.main_job_id ~= 18 then return nil end
	return windower.ffxi.get_mjob_data()
end

local owned_cache
local function owned(id)
	if not owned_cache then
		owned_cache = {}
		local m = mjob()
		for _, list in ipairs({m and m.available_heads, m and m.available_frames, m and m.available_attachments}) do
			for _, v in pairs(list or {}) do owned_cache[v] = true end
		end
	end
	return owned_cache[id] or false
end

-- The draft from a set table (names) or from the automaton.
local function draft_from_set(set, name)
	load_parts()
	local function id(n) local p = n and parts.by_name[n:lower()]; return p and p.id end
	draft = {head = id(set.head), frame = id(set.frame), slots = {}, from = name}
	for i = 1, 12 do draft.slots[i] = id(set[SLOT_KEYS[i]]) end
end

local function draft_from_automaton()
	local m = mjob()
	draft = {head = nil, frame = nil, slots = {}, from = nil}
	if not m then return end
	local function ok(v) return v and v ~= 0 and parts.by_id[v] and v or nil end
	draft.head, draft.frame = ok(m.head), ok(m.frame)
	for i = 1, 12 do draft.slots[i] = ok(m.attachments and m.attachments[i]) end
	-- If it matches a saved set, say so.
	for name, set in pairs(settings.autosets) do
		if name ~= 'default' then
			local same = true
			local function n(v) return v and parts.by_id[v].name:lower() end
			if (set.head or '') ~= (n(draft.head) or '') or (set.frame or '') ~= (n(draft.frame) or '') then same = false end
			for i = 1, 12 do if same and (set[SLOT_KEYS[i]] or '') ~= (n(draft.slots[i]) or '') then same = false end end
			if same then draft.from = name break end
		end
	end
end

local function draft_set()
	local t = T{}
	local function n(v) return v and parts.by_id[v] and parts.by_id[v].name:lower() or nil end
	t.head, t.frame = n(draft.head), n(draft.frame)
	for i = 1, 12 do t[SLOT_KEYS[i]] = n(draft.slots[i]) end
	return t
end

local function draft_has(id)
	if draft.head == id or draft.frame == id then return true end
	for i = 1, 12 do if draft.slots[i] == id then return i end end
	return false
end

-- Elemental capacity: head + frame + Puppetmaster gift bonus (setting), and what the draft uses.
local function capacity()
	local cap, used = {}, {}
	for e = 0, 7 do
		cap[e] = (draft.head and parts.by_id[draft.head].elements[e] or 0) +
			(draft.frame and parts.by_id[draft.frame].elements[e] or 0) + (cfg.capacity_bonus or 0)
		used[e] = 0
	end
	for i = 1, 12 do
		local p = draft.slots[i] and parts.by_id[draft.slots[i]]
		if p then for e = 0, 7 do used[e] = used[e] + (p.elements[e] or 0) end end
	end
	return cap, used
end

local function blocked(p)
	if p.slot ~= 3 then return nil end
	if draft_has(p.id) then return nil end
	local free = false
	for i = 1, 12 do if not draft.slots[i] then free = true break end end
	if not free then return 'no free slots' end
	return nil
end

-- Capacity is only a warning: the game has the final say, and the gift bonus is a setting.
local function over_capacity(p)
	if p.slot ~= 3 or draft_has(p.id) then return nil end
	local cap, used = capacity()
	for e = 0, 7 do
		if (p.elements[e] or 0) > 0 and used[e] + p.elements[e] > cap[e] then return 'over ' .. ELEMENTS[e] .. ' capacity' end
	end
	return nil
end

--------------------------------------------------------------------------------------------------
-- Widgets
--------------------------------------------------------------------------------------------------
local function window_h() return (cfg.show_help and (Y_HELP + HELP_H) or (Y_DETAIL + DETAIL_H)) + PAD end

-- The window: dragging, hover, clicks and the mouse wheel are handled by LinkUI.
local render, wheel, save
local win = ui.window{
	pos = function() return cfg end,          -- cfg.x, cfg.y
	save = function() save() end,
	width = W,
	height = function() return window_h() end,
	font = function() return 'Consolas', cfg.font_size end,
	title_h = ROW_H,
	redraw_on_drag = true,
	render = function() render() end,
	on_wheel = function(x, y, delta) return wheel(x, y, delta) end,
}
local widgets, by_id = win.list, win.by_id
local function add(id, x, y, w, h, opts) return win:add(id, x, y, w, h, opts) end
local function set_color(wdg, c) win:set_color(wdg, c) end
local function place_widgets() win:place() end
local function origin() return win:origin() end

local function chars(width) return ui.chars(width, cfg.font_size) end
local short, pad, wrap = ui.short, ui.pad, ui.wrap

save = function() config.save(settings, 'all') end

--------------------------------------------------------------------------------------------------
-- Rows for the right side
--------------------------------------------------------------------------------------------------
local function expanded_set()
	local t = {}
	for key in (cfg.expanded or ''):gmatch('[^|]+') do t[key] = true end
	return t
end
local function save_expanded(t)
	local keys = {}
	for k in pairs(t) do keys[#keys + 1] = k end
	table.sort(keys)
	cfg.expanded = table.concat(keys, '|')
	save()
end

local function set_names()
	local names = {}
	for name in pairs(settings.autosets) do if name ~= 'default' then names[#names + 1] = name end end
	table.sort(names)
	return names
end

local function groups()
	load_parts()
	local out = {}
	if cfg.tab == 'Sets' then
		for _, name in ipairs(set_names()) do out[#out + 1] = {key = 'S:' .. name, title = name, set = name} end
	elseif cfg.tab == 'Attachments' then
		out[#out + 1] = {key = 'A:Heads', title = 'Heads', list = parts.heads}
		out[#out + 1] = {key = 'A:Frames', title = 'Frames', list = parts.frames}
		for e = 0, 7 do out[#out + 1] = {key = 'A:' .. ELEMENTS[e], title = ELEMENTS[e], list = parts.by_element[e], element = e} end
	end
	return out
end

local function build_rows()
	local rows, open = {}, expanded_set()
	if cfg.tab == 'Burden' then
		for e = 0, 7 do rows[#rows + 1] = {kind = 'burden', element = e} end
		state.rows = rows
		return
	end
	for _, g in ipairs(groups()) do
		rows[#rows + 1] = {kind = 'header', group = g, open = open[g.key] or false}
		if open[g.key] then
			if g.set then
				rows[#rows + 1] = {kind = 'action', group = g, action = 'equip', text = '> Equip this set'}
				rows[#rows + 1] = {kind = 'action', group = g, action = 'edit', text = '> Open in editor'}
				local set = settings.autosets[g.set]
				for _, k in ipairs({'head', 'frame', unpack(SLOT_KEYS)}) do
					if set[k] then rows[#rows + 1] = {kind = 'setpart', group = g, name = set[k]} end
				end
			else
				for _, p in ipairs(g.list) do
					if not cfg.owned_only or owned(p.id) or draft_has(p.id) then rows[#rows + 1] = {kind = 'part', group = g, part = p} end
				end
			end
		end
	end
	state.rows = rows
end

local scroller = ui.scroller{count = function() return #state.rows end, visible = BODY_ROWS, step = SCROLL_STEP,
	key = function() return cfg.tab end}
local function max_scroll() return scroller:max() end
local function get_scroll() return scroller:get() end
local function set_scroll(v) scroller:set(v) end

--------------------------------------------------------------------------------------------------
-- Actions
--------------------------------------------------------------------------------------------------
local function msg(t) windower.add_to_chat(207, '[AutoControl] ' .. t) end

local function toggle_group(g)
	local open = expanded_set()
	open[g.key] = not open[g.key] or nil
	save_expanded(open)
	build_rows(); render()
end

function UI.set_all(want_open)
	local open = expanded_set()
	local gs = groups()
	if want_open == nil then
		want_open = true
		for _, g in ipairs(gs) do if open[g.key] then want_open = false break end end
	end
	for _, g in ipairs(gs) do open[g.key] = want_open or nil end
	save_expanded(open)
	build_rows(); render()
end

local function pick_part(p)
	if p.slot == 1 then draft.head = p.id
	elseif p.slot == 2 then draft.frame = p.id
	else
		local where = draft_has(p.id)
		if where then draft.slots[where] = nil
		else
			local why = blocked(p)
			if why then msg(p.name .. ': ' .. why .. '.') return end
			local over = over_capacity(p)
			if over then msg(p.name .. ': ' .. over .. ' - the game may refuse it.') end
			for i = 1, 12 do if not draft.slots[i] then draft.slots[i] = p.id break end end
		end
	end
	build_rows(); render()
end

function UI.equip_draft()
	if not mjob() then msg('Switch to Puppetmaster main first.') return end
	local cap, used = capacity()
	for e = 0, 7 do
		if used[e] > cap[e] then msg(('Warning: over %s capacity (%d/%d); the game may refuse some attachments.'):format(ELEMENTS[e], used[e], cap[e])) end
	end
	state.keep_from = draft.from     -- so [Save] still knows which set this was after it's equipped
	equip_table(draft_set(), draft.from or 'draft')
end

function UI.save_draft()
	if not draft.from then
		msg('This isn\'t a saved set yet. Equip it, then //acon saveset <name>.')
		return
	end
	settings.autosets[draft.from] = draft_set()
	save()
	msg('Saved ' .. draft.from .. '.')
	build_rows(); render()
end

function UI.revert()
	draft_from_automaton()
	build_rows(); render()
end

function UI.set_tab(name)
	for _, t in ipairs(TABS) do
		if t:lower() == (name or ''):lower() then cfg.tab = t; save(); build_rows(); render(); return true end
	end
	return false
end

local function toggle_owned() cfg.owned_only = not cfg.owned_only; save(); build_rows(); render() end
local function toggle_help() cfg.show_help = not cfg.show_help; save(); render() end

--------------------------------------------------------------------------------------------------
-- Build
--------------------------------------------------------------------------------------------------
local built = false
local function build()
	if built then return end
	built = true
	add('bg', 0, 0, W, 10, {color = C.window, label = false})
	add('title', 0, Y_TITLE, W, ROW_H, {color = C.bar})
	add('owned', W - 90 - 100, Y_TITLE + 2, 100, ROW_H - 4, {text_dy = 1, on_click = toggle_owned})
	-- [Btn]: turns the One-Touch Button on or off ("owned" sits left of it)
	add('otbtn', W - 86, Y_TITLE + 2, 30, ROW_H - 4, {text = 'Btn', center = true, on_click = function()
		UI.set_button(cfg.show_button == false) end})
	add('helpbtn', W - 52, Y_TITLE + 2, 22, ROW_H - 4, {text = '?', text_dy = 1, on_click = toggle_help})
	add('close', W - 26, Y_TITLE + 2, 22, ROW_H - 4, {text = 'X', text_dy = 1, on_click = function() UI.close() end})

	-- Editor
	add('draftname', PAD, Y_TABS, SET_W, ROW_H, {color = C.slot})
	local labels = {'head', 'frame'}
	for i = 1, 12 do labels[#labels + 1] = i end
	for r, key in ipairs(labels) do
		add('ed_' .. key, PAD, Y_BODY + (r - 1) * LINE_H, SET_W, LINE_H - 1, {color = C.slot, text_dy = 1,
			on_click = function()
				if type(key) == 'number' then draft.slots[key] = nil; build_rows(); render()
				else UI.set_tab('Attachments') end
			end})
	end
	for k = 1, 4 do
		add('cap' .. k, PAD, Y_BODY + (13 + k) * LINE_H + 2, SET_W, LINE_H - 1, {color = C.slot, text_dy = 1})
	end
	local by = Y_BODY + 18 * LINE_H + 6
	add('equip', PAD, by, SET_W, ROW_H, {color = C.go, text = WHITE .. '  Equip on automaton', on_click = UI.equip_draft})
	add('save', PAD, by + ROW_H + GAP, (SET_W - GAP) / 2, ROW_H, {on_click = UI.save_draft})
	add('revert', PAD + (SET_W + GAP) / 2, by + ROW_H + GAP, (SET_W - GAP) / 2, ROW_H, {text = 'Revert', on_click = UI.revert})

	local tx = X_LIST
	for k, tab in ipairs(TABS) do
		local w = 18 + #tab * 8
		add('tab' .. k, tx, Y_TABS, w, ROW_H, {text = tab, on_click = function() UI.set_tab(tab) end})
		tx = tx + w + GAP
	end

	for r = 1, BODY_ROWS do
		add('row' .. r, X_LIST, Y_BODY + (r - 1) * LINE_H, LIST_W - BAR_W - 2, LINE_H - 1, {color = C.entry, text_dy = 1,
			on_click = function()
				local row = state.rows[get_scroll() + r]
				if not row then return end
				if row.kind == 'header' then toggle_group(row.group)
				elseif row.kind == 'action' and row.action == 'equip' then
					if settings.autosets[row.group.set] then
						draft_from_set(settings.autosets[row.group.set], row.group.set)
						render()
						attach_set(row.group.set)
					end
				elseif row.kind == 'action' and row.action == 'edit' then
					draft_from_set(settings.autosets[row.group.set], row.group.set); render()
				elseif row.kind == 'part' then pick_part(row.part) end
			end,
			on_right = function()
				local row = state.rows[get_scroll() + r]
				if row and row.kind == 'header' then UI.set_all() end
			end})
	end
	add('track', X_LIST + LIST_W - BAR_W, Y_BODY, BAR_W, BODY_ROWS * LINE_H - 1, {color = C.track, label = false})
	add('thumb', X_LIST + LIST_W - BAR_W, Y_BODY, BAR_W, 10, {color = C.thumb, label = false})
	add('detail', PAD, Y_DETAIL, W - 2 * PAD, DETAIL_H, {color = C.slot})
	add('help', PAD, Y_HELP, W - 2 * PAD, HELP_H, {color = C.help, visible = function() return cfg.show_help end, text =
		wrap(DIM .. 'Left: your automaton. Change it, then Equip. Save updates its set.\n' ..
		'Attachments: click to add or remove. Click a left slot to clear it.\n' ..
		'Sets: open one to Equip it or edit it. Right-click: open/close all.\n' ..
		'[Owned] hides parts you don\'t have. [?] hides this help.', chars(W - 2 * PAD), 4)})
end

--------------------------------------------------------------------------------------------------
-- Render
--------------------------------------------------------------------------------------------------
local function part_line(p)
	local cost = {}
	for e = 0, 7 do
		local v = p.elements[e] or 0
		if v > 0 then cost[#cost + 1] = (ELEMENT_COLOR[e] or WHITE) .. SHORT[e] .. v end
	end
	return table.concat(cost, ' ')
end

local function detail_part(p)
	local bits = {GOLD .. p.name .. '\\cr' .. DIM}
	if p.slot == 3 then
		bits[#bits + 1] = (ELEMENTS[p.element] or '?') .. ' attachment, cost'
		bits[#bits + 1] = part_line(p) .. DIM
	else
		bits[#bits + 1] = (p.slot == 1 and 'head' or 'frame') .. ', capacity'
		bits[#bits + 1] = part_line(p) .. DIM
	end
	bits[#bits + 1] = owned(p.id) and '' or (RED .. 'not owned' .. DIM)
	local where = draft_has(p.id)
	if p.slot == 3 then
		local why = blocked(p) or over_capacity(p)
		bits[#bits + 1] = where and (GREEN .. 'in editor (click to remove)') or (why and (RED .. why) or (WHITE .. 'click to add'))
	else
		bits[#bits + 1] = where and (GREEN .. 'in editor') or (WHITE .. 'click to use')
	end
	return table.concat(bits, '  ')
end

local function burden_line(e, width)
	local key = ELEMENTS[e]:lower()
	local v = burden[key] or 0
	local risk = math.max(0, v - burden.threshold)
	local color = risk > 33 and RED or (risk > 0 and GOLD or GREEN)
	local secs = burden.decay_rate and burden.decay_rate > 0 and math.floor(v / burden.decay_rate * 3) or 0
	local bar_n = math.min(20, math.floor(v / 5))
	return (ELEMENT_COLOR[e] or WHITE) .. pad(ELEMENTS[e], 8) .. color .. string.format('%3d', math.floor(v)) .. DIM ..
		string.format('  %3ds  ', secs) .. color .. string.format('%3d%% ', math.floor(risk)) .. string.rep('|', bar_n) .. '\\cr'
end

render = function()
	if not state.open then return end
	load_parts()
	by_id.bg.box:size(W, window_h())
	local m = mjob()
	by_id.title.label:text(WHITE .. 'AutoControl' .. DIM .. '   ' .. (m and (m.name or 'Automaton') or 'not PUP') .. '\\cr')

	local changed = draft.from and settings.autosets[draft.from] and not settings.autosets[draft.from]:map(string.lower):equals(draft_set())
	by_id.draftname.label:text(DIM .. 'Set: ' .. (draft.from and (GOLD .. draft.from .. (changed and (RED .. ' *') or '')) or (WHITE .. '(unsaved)')) .. '\\cr')

	local w = chars(SET_W)
	local function part_name(id) return id and parts.by_id[id] and parts.by_id[id].name end
	local function ed(id, label, value, element)
		local wdg = by_id[id]
		local name = part_name(value)
		wdg.label:text((name and (element and ELEMENT_COLOR[element] or WHITE) or GREY) .. pad(label, 3) .. ' ' .. (name or '-') .. '\\cr')
		set_color(wdg, win.hovered == id and C.hover or (name and C.filled or C.slot))
	end
	ed('ed_head', 'H', draft.head); ed('ed_frame', 'F', draft.frame)
	for i = 1, 12 do
		local p = draft.slots[i] and parts.by_id[draft.slots[i]]
		ed('ed_' .. i, tostring(i), draft.slots[i], p and p.element)
	end
	local cap, used = capacity()
	-- Capacity: two elements per row, "Fire     10/10  Ice      0/6". Gold = full, red = over.
	local function capcell(e)
		local col = used[e] > cap[e] and RED or (used[e] == cap[e] and GOLD or (ELEMENT_COLOR[e] or WHITE))
		return col .. pad(ELEMENTS[e], 8) .. pad(used[e] .. '/' .. cap[e], 5)
	end
	for k = 1, 4 do by_id['cap' .. k].label:text(capcell(k - 1) .. ' ' .. capcell(k + 3) .. '\\cr') end
	by_id.save.label:text(draft.from and (WHITE .. 'Save ' .. short(draft.from, 12)) or (DIM .. 'Save'))
	for _, id in ipairs({'equip', 'save', 'revert', 'helpbtn', 'close'}) do
		set_color(by_id[id], win.hovered == id and C.hover or (id == 'equip' and C.go or C.button))
	end
	-- [Btn]: gold when the One-Touch Button is on, dim when it's off
	win:set_text('otbtn', (cfg.show_button ~= false and ui.GOLD or ui.DIM) .. 'Btn')
	set_color(by_id.otbtn, win.hovered == 'otbtn' and C.hover or C.button)

	for k, tab in ipairs(TABS) do
		local wdg = by_id['tab' .. k]
		set_color(wdg, tab == cfg.tab and C.active or (win.hovered == wdg.id and C.hover or C.button))
	end
	by_id.owned.label:text(cfg.owned_only and (WHITE .. 'Owned: on') or (DIM .. 'Owned: off'))
	set_color(by_id.owned, cfg.owned_only and C.active or (win.hovered == 'owned' and C.hover or C.button))

	local lw, top = chars(LIST_W - BAR_W - 2), get_scroll()
	for r = 1, BODY_ROWS do
		local wdg, row = by_id['row' .. r], state.rows[top + r]
		wdg.visible = row ~= nil
		if row then
			local hov = win.hovered == wdg.id
			local bg = C.entry
			if row.kind == 'header' then
				bg = C.header
				local g, tail = row.group, ''
				if g.set then
					local cur = m and get_current_autoset and get_current_autoset()
					local on = cur and settings.autosets[g.set]:map(string.lower):equals(cur)
					tail = on and (GREEN .. 'on') or ''
				elseif g.list then
					local n = 0
					for _, p in ipairs(g.list) do if draft_has(p.id) then n = n + 1 end end
					tail = (n > 0 and GOLD or DIM) .. tostring(n)
				end
				wdg.label:text((g.element and ELEMENT_COLOR[g.element] or WHITE) .. (row.open and '- ' or '+ ') .. pad(g.title, lw - 6) .. tail .. '\\cr')
			elseif row.kind == 'action' then
				wdg.label:text(GOLD .. '  ' .. row.text .. '\\cr')
			elseif row.kind == 'setpart' then
				local p = parts.by_name[row.name:lower()]
				wdg.label:text(((p and p.element) and ELEMENT_COLOR[p.element] or WHITE) .. '  ' .. (p and p.name or row.name) .. '\\cr')
			elseif row.kind == 'part' then
				local p = row.part
				local col = draft_has(p.id) and GREEN or ((not owned(p.id)) and GREY or ((blocked(p) or over_capacity(p)) and RED or WHITE))
				local cost = (p.slot == 3) and tostring(p.elements[p.element] or 0) or ''
				wdg.label:text(col .. '  ' .. pad(p.name, lw - 2 - 3) .. string.format('%3s', cost) .. '\\cr')
			elseif row.kind == 'burden' then
				wdg.label:text(burden_line(row.element, lw))
			end
			set_color(wdg, hov and row.kind ~= 'burden' and C.hover or bg)
		end
	end

	local track_h = BODY_ROWS * LINE_H - 1
	local thumb = by_id.thumb
	thumb.visible = #state.rows > BODY_ROWS
	if thumb.visible then
		local ty, h = scroller:thumb(track_h, 12)
		win:resize(thumb, BAR_W, h)
		win:move(thumb, thumb.x, Y_BODY + ty)
	end

	local detail = DIM .. 'Hover anything for details.'
	if not m then detail = RED .. 'Switch to Puppetmaster main to change your automaton.'
	elseif cfg.tab == 'Burden' then
		detail = DIM .. ('Threshold %d. Burden, seconds to cool down, overload risk. Decay %d every 3s.'):format(burden.threshold or 30, burden.decay_rate or 1)
	end
	local h = win.hovered
	if h then
		local r = h:match('^row(%d+)$')
		local slot = h:match('^ed_(%w+)$')
		if r then
			local row = state.rows[top + tonumber(r)]
			if row and row.kind == 'part' then detail = detail_part(row.part)
			elseif row and row.group and row.group.set then
				local hint = maneuver_hints and maneuver_hints[row.group.set:lower()]
				detail = GOLD .. row.group.set .. '\\cr' .. DIM .. '  ' .. (hint or '(no maneuver note for this set)')
			end
		elseif slot then
			local id = slot == 'head' and draft.head or (slot == 'frame' and draft.frame or draft.slots[tonumber(slot)])
			if id then detail = detail_part(parts.by_id[id]) .. (tonumber(slot) and (DIM .. '\nClick to clear this slot.') or '') end
		elseif h == 'equip' then detail = DIM .. 'Put the editor\'s setup on your automaton (deactivates it first if it\'s out).'
		elseif h == 'otbtn' then detail = DIM .. 'Turn the gold Auto One-Touch Button on or off (it opens this window; drag it anywhere).'
		elseif h == 'save' then detail = DIM .. (draft.from and ('Overwrite the saved set "' .. draft.from .. '" with the editor.') or 'Equip it, then //acon saveset <name> to save a new set.')
		elseif h == 'revert' then detail = DIM .. 'Reset the editor to what your automaton has on.' end
	end
	by_id.detail.label:text(wrap(detail, math.floor((W - 2 * PAD - 8) / (0.82 * cfg.font_size)), 2))

	win:apply_visibility()
end

--------------------------------------------------------------------------------------------------
-- Open / close / refresh
--------------------------------------------------------------------------------------------------
function UI.init(ui_settings) cfg = ui_settings end

--------------------------------------------------------------------------------------------------
-- One-Touch Button: the gold "Auto" button that opens/closes this window. Same look as the Hub,
-- EB2, SB, Trust and DI buttons; drag it anywhere, drop it near another one to snap to it.
-- The [Btn] toggle in the title bar (or //acon button) turns it on or off.
--------------------------------------------------------------------------------------------------
local otb = ui.launcher{
	name = 'Auto', label = 'Auto', default_x = 460,
	pos = function() return cfg and cfg.button end,
	set_pos = function(p) if cfg then cfg.button = p end end,
	enabled = function() return (cfg and cfg.show_button ~= false) == true end,
	on_click = function() UI.toggle() end,
	save = function() save() end,
}
UI.button = otb
function UI.button_refresh() otb:refresh() end
function UI.button_reset() otb:reset() end
function UI.set_button(on)
	cfg.show_button = on
	save()
	otb:refresh()
	if state.open then render() end
end

function UI.refresh()
	owned_cache = nil
	if not state.open then return end
	load_parts()
	draft_from_automaton()
	if not draft.from and state.keep_from then draft.from = state.keep_from end
	state.keep_from = nil
	build_rows()
	render()
end

function UI.open()
	if not cfg then return end
	load_parts()
	build()
	state.open = true
	win:open()
	owned_cache = nil
	draft_from_automaton()
	build_rows()
	place_widgets()
	render()
end

function UI.close()
	state.open = false
	win:close()
end

function UI.toggle() if state.open then UI.close() else UI.open() end end
function UI.is_open() return state.open end
-- New data from the game (e.g. 0x044): re-check what you own and redraw, but keep the editor as is.
function UI.data_changed() owned_cache = nil; if state.open then build_rows(); render() end end
function UI.tick() if state.open and cfg.tab == 'Burden' then render() end end
function UI.reset_pos() cfg.x, cfg.y = 200, 200; save(); if state.open then place_widgets(); render() end end
function UI.state() return state, draft end                                       -- for tests
function UI.rect(id) local x, y = win:center(id); return x and {x, y} end
function UI.widget(id) return by_id[id] end

--------------------------------------------------------------------------------------------------
-- Input
--------------------------------------------------------------------------------------------------
-- The wheel scrolls the list
wheel = function(x, y, delta)
	local ox, oy = origin()
	if x >= ox + X_LIST and y >= oy + Y_BODY and y < oy + Y_DETAIL then
		scroller:wheel(delta)
		render()
		return true
	end
	return false
end

function UI.mouse(kind, x, y, delta)
	if otb:mouse(kind, x, y, delta) then return true end
	if not state.open then return false end
	return win:mouse(kind, x, y, delta)
end

return UI
