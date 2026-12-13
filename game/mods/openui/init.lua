local path = core.get_modpath("openui")
local http = core.request_http_api()
local text = dofile(path .. "/text.lua")
local C = dofile(path .. "/components.lua")
local BRIDGE = core.settings:get("openui_bridge") or "http://127.0.0.1:8790"

local function post(route, data)
  if not http then return end
  http.fetch({url = BRIDGE .. route, post_data = core.write_json(data), extra_headers = {"Content-Type: application/json"}, timeout = 3}, function() end)
end

-- Blocks ---------------------------------------------------------------------

local touch = {}   -- position hash -> what pressing that block does

local function press(pos)
  local b = touch[core.hash_node_position(pos)]
  if not b then return end
  if b.ask then
    post("/ask", {intent = b.ask, change = true})
    core.chat_send_all("Asking: " .. b.ask)
  else post("/set", b) end
end

local colors = {
  floor = "#1d2029", plaza = "#2e3340", panel = "#f4f1ea", accent = "#ff6b35", plate = "#737b91",
  off = "#474d5f", on = "#3ddc97", t1 = "#3ddc97", t2 = "#4ea8ff", t3 = "#ffd23f", t4 = "#c77dff", t5 = "#ff6b9d",
}
for name, c in pairs(colors) do
  local ground = name == "floor" or name == "plaza"
  core.register_node("openui:" .. name, {
    description = name,
    tiles = {"[fill:16x16:" .. c .. "^[colorize:#000000:" .. (ground and 60 or 45) .. "^[fill:14x14:1,1:" .. c},
    groups = {ui = 1}, diggable = false, light_source = ground and 0 or 9,
    on_punch = function(pos) press(pos) end,
    on_rightclick = function(pos) press(pos) end,
  })
end
core.register_node("openui:beam", {
  description = "beam", drawtype = "glasslike", tiles = {"[fill:16x16:#ff6b35^[opacity:110"},
  use_texture_alpha = "blend", paramtype = "light", sunlight_propagates = true, light_source = 12,
  walkable = false, pointable = false, diggable = false, groups = {ui = 1},
})
core.register_item(":", {type = "none", wield_image = "blank.png", range = 24})

core.register_on_generated(function(minp, maxp)
  if minp.y > 0 or maxp.y < 0 then return end
  local vm, emin, emax = core.get_mapgen_object("voxelmanip")
  local area = VoxelArea:new{MinEdge = emin, MaxEdge = emax}
  local data = vm:get_data()
  local id = core.get_content_id("openui:floor")
  for z = minp.z, maxp.z do for x = minp.x, maxp.x do data[area:index(x, 0, z)] = id end end
  vm:set_data(data); vm:write_to_map()
end)

-- Layout: the tree becomes a set of wanted blocks and texts --------------------

local want, order, seq, top = {}, {}, 0, 0

local function pen_at(ox, oy, oz, id)
  return {
    block = function(dx, y, dz, name, bind)
      local h = core.hash_node_position({x = ox + dx, y = oy + y, z = oz + dz})
      if not want[h] then seq = seq + 1; order[h] = seq end
      want[h] = "openui:" .. name
      touch[h] = bind
      top = math.max(top, oy + y)
    end,
    text = function(suffix, dx, y, dz, s, opts)
      top = math.max(top, oy + y)
      text.put(id .. "/" .. suffix, {x = ox + dx, y = oy + y, z = oz + dz}, s, opts)
    end,
  }
end

-- The singlenode world needs no terrain, but the engine still looks these up.
core.register_alias("mapgen_stone", "air")
core.register_alias("mapgen_water_source", "air")
core.register_alias("mapgen_river_water_source", "air")

local GAP = 2
C.Section = {
  size = function(p)
    local w, d = 1, 0
    for _, it in ipairs(p.items or {}) do
      local c = C[it.type]
      if c and it.type ~= "Section" then local cw, cd = c.size(it.props); w = w + cw + 1; d = math.max(d, cd) end
    end
    return math.max(w, #tostring(p.title or "") / 2 + 2), d + 2
  end,
  build = function(it, pen, ox, oy, oz)
    local p = it.props
    local w, d = C.Section.size(p)
    for x = 0, w - 1 do pen.block(x, 0, 0, "accent"); pen.block(x, 0, d - 1, "accent") end
    for z = 0, d - 1 do pen.block(0, 0, z, "accent"); pen.block(w - 1, 0, z, "accent") end
    local x = 1
    for i, child in ipairs(p.items or {}) do
      local c = C[child.type]
      if c and child.type ~= "Section" then
        local cw = c.size(child.props)
        c.build(child, pen_at(ox + x, oy, oz + 1, it.id .. "/" .. (child.id ~= "" and child.id or i)))
        x = x + cw + 1
      end
    end
    if oy > 0 then pen.text("", w / 2 - 0.5, 0, -0.55, tostring(p.title or ""), {size = 0.8, color = "#1d2029", width = 60})
    else pen.text("", w / 2 - 0.5, 6.4, d - 1, tostring(p.title or ""), {size = 0.8, color = "#ff6b35", width = 60}) end
  end,
}

local MAX_ROW, TERRACE = 60, 5
-- While a program streams, a list can briefly hold values that are not components yet.
local lists = {items = true, towers = true, options = true}
local function sanitize(node)
  if type(node.props) ~= "table" then node.props = {} end
  for key in pairs(lists) do
    local list = node.props[key]
    if list ~= nil then
      local kept = {}
      if type(list) == "table" then
        for _, child in ipairs(list) do
          if type(child) == "table" and type(child.type) == "string" then kept[#kept + 1] = sanitize(child)
          elseif type(child) ~= "table" and key == "items" and node.type == "List" then kept[#kept + 1] = child end
        end
      end
      node.props[key] = kept
    end
  end
  node.id = type(node.id) == "string" and node.id or ""
  return node
end

local EYE = {y = 1.6, z = -20}   -- where the player spawns; terraces are raised to stay visible from here
local function layout(root)
  want, order, seq, touch, top = {}, {}, 0, {}, 0
  text.begin()
  if type(root) ~= "table" or type(root.type) ~= "string" then return end
  sanitize(root)
  local front, back = {}, {}
  for i, it in ipairs(root.props.items or {}) do
    local c = C[it.type]
    if c then
      if it.id == "" then it.id = "item" .. i end
      local input = c.input
      if it.type == "Section" then
        input = #(it.props.items or {}) > 0
        for _, child in ipairs(it.props.items) do input = input and C[child.type] and C[child.type].input end
      end
      table.insert(input and front or back, it)
    end
  end
  -- Taller structures go further back, so a row never has to climb over towers to be seen.
  local function tall(it)
    if it.type == "Towers" then return 2 end
    if it.type == "Table" or it.type == "List" then return 1 end
    local t = 0
    if it.type == "Section" then for _, child in ipairs(it.props.items) do t = math.max(t, tall(child)) end end
    return t
  end
  for i, it in ipairs(back) do it.rank = tall(it) * 100 + i end
  table.sort(back, function(a, b) return a.rank < b.rank end)
  local rows = {}
  for _, group in ipairs({front, back}) do
    local row
    for _, it in ipairs(group) do
      local w, d = C[it.type].size(it.props)
      if not row or row.w + w + GAP > MAX_ROW then row = {w = 0, d = 0, items = {}}; rows[#rows + 1] = row end
      row.items[#row.items + 1] = {it = it, w = w, d = d}
      row.w = row.w + w + (#row.items > 1 and GAP or 0)
      row.d = math.max(row.d, d)
    end
  end
  -- Each row sits on a higher terrace than the one in front, so nothing hides behind the inputs.
  local z, y, slope = 0, 0, 0
  for _, row in ipairs(rows) do
    top = y
    local x = -math.floor(row.w / 2)
    for _, e in ipairs(row.items) do
      local pen = pen_at(x, y, z, e.it.id)
      for dx = 0, e.w - 1 do for dz = 0, e.d - 1 do pen.block(dx, 0, dz, "plaza") end end
      C[e.it.type].build(e.it, pen, x, y, z)
      x = x + e.w + GAP
    end
    slope = math.max(slope, (top - EYE.y) / (z + 2 - EYE.z))
    local behind = z + row.d + GAP
    local clear = EYE.y + (top + 1 - EYE.y) * (behind - EYE.z) / (z + 2 - EYE.z)
    y = math.max(y + TERRACE, math.ceil(clear))
    z = behind
  end
  local tz = math.min(z, 24)
  text.put("title", {x = 0, y = EYE.y + slope * (tz - EYE.z) + 5, z = tz}, tostring(root.props.title or ""), {size = 2.6, width = 28})
end

-- Sync: move the world toward the wanted set, a few blocks per tick ------------

-- What is placed is remembered across restarts, so a reopened world can still be cleared.
local storage = core.get_mod_storage()
local have, queue = core.deserialize(storage:get_string("have")) or {}, {}
local saved = true

local function reconcile()
  queue = {}
  for h in pairs(have) do
    if not want[h] then queue[#queue + 1] = {h, core.get_position_from_hash(h).y == 0 and "openui:floor" or "air", 0} end
  end
  for h, name in pairs(want) do
    if have[h] ~= name then queue[#queue + 1] = {h, name, order[h]} end
  end
  table.sort(queue, function(a, b) return a[3] < b[3] end)
  text.commit()
end

local hud = {}
local function status(t)
  local lines = {}
  for l in ((t.source or "") .. "\n"):gmatch("(.-)\n") do if l ~= "" then lines[#lines + 1] = l:sub(1, 70) end end
  local tail = {}
  for i = math.max(1, #lines - 13), #lines do tail[#tail + 1] = lines[i] end
  local body = (t.streaming and "streaming OpenUI Lang...\n" or "") .. table.concat(tail, "\n")
  for _, p in ipairs(core.get_connected_players()) do
    local id = hud[p:get_player_name()]
    if id then p:hud_change(id, "text", body) end
  end
end

local rev, busy, timer = -1, true, 0
core.after(0, function()
  core.emerge_area({x = -80, y = 0, z = -48}, {x = 80, y = 64, z = 112}, function(_, _, remaining)
    if remaining == 0 then busy = false end
  end)
end)
core.register_globalstep(function(dt)
  local n = math.min(#queue, math.max(4, math.ceil(#queue / 30)))
  for _ = 1, n do
    local c = table.remove(queue, 1)
    local pos = core.get_position_from_hash(c[1])
    if not core.get_node_or_nil(pos) then core.load_area(pos) end
    core.swap_node(pos, {name = c[2]})
    have[c[1]] = c[3] ~= 0 and c[2] or nil
    saved = false
  end
  if #queue == 0 and not saved then storage:set_string("have", core.serialize(have)); saved = true end
  timer = timer + dt
  if not http or busy or timer < 0.1 then return end
  timer, busy = 0, true
  http.fetch({url = BRIDGE .. "/tree?rev=" .. rev, timeout = 2}, function(r)
    busy = false
    if not r.succeeded then return end
    local t = core.parse_json(r.data)
    if not t or t.rev == rev then return end
    rev = t.rev
    layout(t.root); reconcile(); status(t)
    if t.error then core.chat_send_all("OpenUI: " .. t.error) end
  end)
end)

-- Player ---------------------------------------------------------------------

local stood = {}
core.register_globalstep(function()
  for _, p in ipairs(core.get_connected_players()) do
    local at = p:get_pos()
    local pos = {x = math.floor(at.x + 0.5), y = math.ceil(at.y - 1.01), z = math.floor(at.z + 0.5)}
    local h = core.hash_node_position(pos)
    local name = p:get_player_name()
    if stood[name] ~= h then
      stood[name] = h
      local b = touch[h]
      if b and b.var and type(b.value) == "number" then post("/set", b) end
    end
  end
end)

core.register_on_chat_message(function(_, message)
  if message:sub(1, 1) == "/" then return false end
  local change = message:sub(1, 1) == "+"
  local intent = change and message:sub(2) or message
  post("/ask", {intent = intent, change = change})
  core.chat_send_all((change and "Changing: " or "Building: ") .. intent)
  return true
end)

core.register_chatcommand("source", {
  description = "Show or hide the streamed OpenUI Lang",
  func = function(name)
    local p = core.get_player_by_name(name)
    if not p then return end
    if hud[name] then p:hud_remove(hud[name]); hud[name] = nil
    else hud[name] = p:hud_add({type = "text", position = {x = 0, y = 1}, alignment = {x = 1, y = -1}, offset = {x = 16, y = -16}, text = "", number = 0x3ddc97, style = 4}); rev = -1 end
  end,
})

core.register_on_joinplayer(function(p)
  p:set_pos({x = 0, y = 1, z = -20}); p:set_look_horizontal(0); p:set_look_vertical(-0.22)
  p:override_day_night_ratio(1)
  p:set_sky({type = "plain", base_color = "#12141c", clouds = false})
  p:set_sun({visible = false}); p:set_moon({visible = false})
  p:hud_set_flags({minimap = false, hotbar = false, healthbar = false, breathbar = false, wielditem = false})
  p:set_properties({visual_size = {x = 0, y = 0}})
  local name = p:get_player_name()
  local privs = core.get_player_privs(name); privs.fly = true; privs.fast = true; privs.teleport = true
  core.set_player_privs(name, privs)
  rev = -1
end)

-- Camera rail for recordings: /cam x y z yaw pitch [seconds] glides there.
core.register_entity("openui:rail", {
  initial_properties = {visual = "sprite", textures = {"blank.png"}, physical = false, pointable = false, static_save = false},
})
local flights = {}
core.register_chatcommand("cam", {
  params = "<x> <y> <z> <yaw> <pitch> [seconds] | off",
  description = "Glide the camera to a position and direction (degrees)",
  func = function(name, param)
    local p = core.get_player_by_name(name)
    if not p then return end
    if param == "off" then
      local f = flights[name]; flights[name] = nil
      p:set_detach(); if f then f.rail:remove() end
      return true
    end
    local x, y, z, yaw, pitch, secs = param:match("^(%S+) (%S+) (%S+) (%S+) (%S+) ?(%S*)$")
    x, y, z, yaw, pitch = tonumber(x), tonumber(y), tonumber(z), tonumber(yaw), tonumber(pitch)
    if not (x and y and z and yaw and pitch) then return false, "usage: /cam x y z yaw pitch [seconds]" end
    local f = flights[name]
    if not f or not f.rail:get_pos() then
      f = {rail = core.add_entity(p:get_pos(), "openui:rail")}
      p:set_attach(f.rail, "", {x = 0, y = 0, z = 0}, {x = 0, y = 0, z = 0})
      flights[name] = f
    end
    f.from = f.rail:get_pos(); f.to = vector.new(x, y, z)
    f.yaw0, f.pitch0 = p:get_look_horizontal(), p:get_look_vertical()
    f.yaw1, f.pitch1 = math.rad(yaw), math.rad(pitch)
    f.t, f.dur = 0, math.max(tonumber(secs) or 0, 0.01)
    return true
  end,
})
core.register_globalstep(function(dt)
  for name, f in pairs(flights) do
    local p = core.get_player_by_name(name)
    if p and f.t < f.dur then
      f.t = math.min(f.t + dt, f.dur)
      local k = f.t / f.dur
      k = k * k * (3 - 2 * k)
      f.rail:move_to(vector.add(f.from, vector.multiply(vector.subtract(f.to, f.from), k)), true)
      p:set_look_horizontal(f.yaw0 + (f.yaw1 - f.yaw0) * k)
      p:set_look_vertical(f.pitch0 + (f.pitch1 - f.pitch0) * k)
    end
  end
end)
