-- mapview.lua - a top-down view of the SRB2 level in a window of its own: the
-- map's lines around the player, the floor heights at both sides, and the
-- objects in it. For Chimera's Lua Console (Tools > Lua Console), with an
-- SRB2 project loaded. It reads the core's "Level" and "Objects" properties
-- (game.get), which the core copies from the game after every step.
--
-- Keys, with the game window focused: = zooms in, - zooms out, H shows or
-- hides the height labels. North is up.
--
-- Lines: white, a wall with nothing behind it; orange, a step (the floors on
-- the two sides differ); grey, the floors are level; blue, a side has 3D
-- floors (floors in mid-air, water and the like). Objects are circles of
-- their size: green the player, red enemies, yellow springs, cyan monitors,
-- magenta other things to touch, dim the rest. Enemies, springs and monitors
-- are labelled "map editor number : height".

local WIDTH, HEIGHT = 640, 480
local zoom = 0.2          -- pixels per map unit
local heights = true      -- label steps with the floor on each side

local FU = 65536
local MF_SPECIAL, MF_SPRING, MF_MONITOR, MF_ENEMY =
	0x1, 0x10000, 0x40000, 0x400000

local have = {}
for _, name in ipairs(game.list()) do have[name] = true end
if not (have["Level.Lines"] and have["Object.ID"]) then
	print("mapview: this SRB2 core has no Level and Objects properties; use a newer one")
	return
end

local function get(name, i)
	if i then return game.get(name .. "[" .. i .. "]") end
	return game.get(name)
end

local lines, floored, loaded = {}, {}, nil

-- the parts of the level that stay put, read once a level
local function load_level()
	local map, n = get("Level.Map"), get("Level.Lines")
	local key = map .. ":" .. n .. ":" .. get("Level.Sectors")
	if key == loaded then return end
	loaded, lines, floored = key, {}, {}
	for i = 0, get("Level.3D Floors") - 1 do
		floored[get("3D Floor.Sector", i)] = true
	end
	for i = 0, n - 1 do
		lines[#lines + 1] = {
			i = i,
			x1 = get("Line.X1", i) / FU, y1 = get("Line.Y1", i) / FU,
			x2 = get("Line.X2", i) / FU, y2 = get("Line.Y2", i) / FU,
			front = get("Line.Front Sector", i), back = get("Line.Back Sector", i),
		}
	end
end

local canvas = gui.createcanvas(WIDTH, HEIGHT)
canvas.SetTitle("SRB2 map")

local function draw()
	canvas.Clear(0xFF101018)
	if not get("Player.In Level") or get("Level.Map") == 0 then
		canvas.DrawText(10, 20, "no level", 0xFFFFFFFF)
		canvas.Refresh()
		return
	end
	load_level()
	local px, py = get("Player.X") / FU, get("Player.Y") / FU
	local function sx(x) return math.floor(WIDTH / 2 + (x - px) * zoom) end
	local function sy(y) return math.floor(HEIGHT / 2 - (y - py) * zoom) end
	local reach_x, reach_y = WIDTH / 2 / zoom, HEIGHT / 2 / zoom

	local floor_of = {}
	local function floorz(s)
		if not floor_of[s] then floor_of[s] = math.floor(get("Sector.Floor Z", s) / FU) end
		return floor_of[s]
	end
	local labelled = {}
	for _, l in ipairs(lines) do
		if math.max(l.x1, l.x2) > px - reach_x and math.min(l.x1, l.x2) < px + reach_x
			and math.max(l.y1, l.y2) > py - reach_y and math.min(l.y1, l.y2) < py + reach_y then
			local color = 0xFFFFFFFF
			if l.back >= 0 then
				local a, b = floorz(l.front), floorz(l.back)
				if floored[l.front] or floored[l.back] then color = 0xFF4080FF
				elseif a ~= b then color = 0xFFFF9030
				else color = 0xFF505060 end
				local mx, my = (l.x1 + l.x2) / 2, (l.y1 + l.y2) / 2
				local cell = math.floor(sx(mx) / 48) .. ":" .. math.floor(sy(my) / 16)
				if heights and a ~= b and not labelled[cell]
					and math.abs(l.x2 - l.x1) + math.abs(l.y2 - l.y1) > 24 / zoom then
					labelled[cell] = true
					canvas.DrawText(sx(mx), sy(my), math.max(a, b) .. "/" .. math.min(a, b), 0xFFB0B0B0, 0, 9)
				end
			end
			canvas.DrawLine(sx(l.x1), sy(l.y1), sx(l.x2), sy(l.y2), color)
		end
	end

	for i = 0, get("Objects.End") - 1 do
		if get("Object.ID", i) ~= 0 then
			local x, y = get("Object.X", i) / FU, get("Object.Y", i) / FU
			if math.abs(x - px) < reach_x and math.abs(y - py) < reach_y then
				local flags = get("Object.Flags", i)
				local r = math.max(1, math.floor(get("Object.Radius", i) / FU * zoom))
				local color, label = 0xFF404858, false
				if flags & MF_ENEMY ~= 0 then color, label = 0xFFFF3030, true
				elseif flags & MF_SPRING ~= 0 then color, label = 0xFFFFE020, true
				elseif flags & MF_MONITOR ~= 0 then color, label = 0xFF20E0E0, true
				elseif flags & MF_SPECIAL ~= 0 then color = 0xFFC040C0 end
				canvas.DrawEllipse(sx(x) - r, sy(y) - r, 2 * r, 2 * r, color)
				if label then
					canvas.DrawText(sx(x) + r, sy(y), get("Object.Thing Number", i) .. ":"
						.. math.floor(get("Object.Z", i) / FU), color, 0, 9)
				end
			end
		end
	end

	local angle = get("Player.Angle") / 4294967296 * 2 * math.pi
	canvas.DrawEllipse(sx(px) - 4, sy(py) - 4, 8, 8, 0xFF30FF30)
	canvas.DrawLine(sx(px), sy(py), math.floor(sx(px) + 14 * math.cos(angle)),
		math.floor(sy(py) - 14 * math.sin(angle)), 0xFF30FF30)
	canvas.DrawText(4, 14, string.format("MAP%02d  x %.0f  y %.0f  z %.0f  floor %.0f  zoom %.2f",
		get("Level.Map"), px, py, get("Player.Z") / FU, get("Player.Floor Z") / FU, zoom), 0xFFFFFFFF, 0xC0000000, 11)
	canvas.Refresh()
end

local was = {}
local last
while true do
	local keys = input.get()
	local function pressed(k) return keys[k] and not was[k] end
	local changed = false
	if pressed("Equals") then zoom, changed = zoom * 1.5, true end
	if pressed("Minus") then zoom, changed = zoom / 1.5, true end
	if pressed("H") then heights, changed = not heights, true end
	was = keys
	local frame = emu.framecount()
	if changed or frame ~= last then
		last = frame
		draw()
	end
	emu.yield()
end
