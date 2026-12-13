-- In-world text: one upright entity per string, its texture combined from glyph images.
local M = {}
local GW, GH = 16, 32

core.register_entity("openui:text", {
  initial_properties = {visual = "upright_sprite", textures = {"blank.png", "blank.png"}, physical = false,
    pointable = false, static_save = false, glow = 14, visual_size = {x = 1, y = 1}},
})

local function wrap(str, width)
  local lines = {}
  for para in (str .. "\n"):gmatch("(.-)\n") do
    local line = ""
    for word in para:gmatch("%S+") do
      if #line > 0 and #line + 1 + #word > width then lines[#lines + 1] = line; line = word
      else line = (#line > 0 and line .. " " or "") .. word end
    end
    lines[#lines + 1] = line
  end
  return lines
end
M.wrap = wrap

--- Returns texture, columns, rows for a string.
function M.texture(str, color, width)
  -- The font is ASCII: dashes and common currency signs get a stand-in, anything else one "?".
  str = tostring(str):gsub("\226\128[\144-\149]", "-"):gsub("\226\136\146", "-"):gsub("\226\130\172", "EUR "):gsub("\194\163", "GBP ")
    :gsub("[\194-\244][\128-\191]*", "?"):gsub("[^\n\32-\126]", "?")
  -- A width of 200 or more keeps the string as typed, for column-aligned rows.
  local lines = (width or 40) >= 200 and {str} or wrap(str, width or 40)
  local cols = 1
  for _, l in ipairs(lines) do cols = math.max(cols, #l) end
  local parts = {"[combine:" .. cols * GW .. "x" .. #lines * GH}
  for row, l in ipairs(lines) do
    local pad = math.floor((cols - #l) / 2)
    for i = 1, #l do
      local code = l:byte(i)
      if code > 32 and code < 127 then parts[#parts + 1] = ((pad + i - 1) * GW) .. "," .. ((row - 1) * GH) .. "=openui_g" .. code .. ".png" end
    end
  end
  return table.concat(parts, ":") .. "^[multiply:" .. (color or "#ffffff"), cols, #lines
end

local live = {}   -- key -> {obj, sig}
local wanted = {}

function M.begin() wanted = {} end

--- size is the height of one line in nodes.
function M.put(key, pos, str, opts)
  opts = opts or {}
  wanted[key] = {pos = pos, str = tostring(str or ""), color = opts.color or "#ffffff", size = opts.size or 0.6, width = opts.width or 40}
end

function M.commit()
  for key, l in pairs(live) do
    if not wanted[key] then l.obj:remove(); live[key] = nil end
  end
  for key, w in pairs(wanted) do
    local l = live[key]
    if not l or not l.obj:get_pos() then
      local obj = core.add_entity(w.pos, "openui:text")
      if obj then l = {obj = obj}; live[key] = l else l = nil end
    end
    if l then
      local sig = w.str .. "|" .. w.color .. "|" .. w.size .. "|" .. w.width
      if l.sig ~= sig then
        local tex, cols, rows = M.texture(w.str, w.color, w.width)
        l.obj:set_properties({textures = {tex, tex}, visual_size = {x = cols * w.size * 0.5, y = rows * w.size}})
        l.sig = sig
      end
      if not vector.equals(l.obj:get_pos(), w.pos) then l.obj:move_to(w.pos) end
    end
  end
end

function M.clear()
  for key, l in pairs(live) do l.obj:remove(); live[key] = nil end
end

return M
