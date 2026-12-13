-- Each component: size(props) -> width, depth; build(item, pen) draws it at the pen's origin.
-- pen.block(dx, y, dz, node, bind) / pen.text(suffix, dx, y, dz, string, opts)
local C = {}

local function num(v) return type(v) == "number" and v or 0 end
local function str(v) return v == nil and "" or tostring(v) end

local function fmt(v, unit)
  if type(v) ~= "number" then return str(v) end
  local s
  if v ~= math.floor(v) and math.abs(v) < 100 then s = string.format("%.1f", v)
  else
    s = tostring(math.floor(math.abs(v) + 0.5)):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
    if v < -0.5 then s = "-" .. s end
  end
  if unit == "$" or unit == "€" or unit == "£" then return (s:sub(1, 1) == "-" and "-" .. unit .. s:sub(2) or unit .. s) end
  if unit == "%" then return s .. "%" end
  return (unit and unit ~= "") and (s .. " " .. unit) or s
end
C.fmt = fmt

-- A control the model gave a literal instead of a $variable shows the value but cannot be changed.
local function bound(v)
  if type(v) == "table" then return v end
  return {value = v}
end

local function steps(p)
  local span = num(p.max) - num(p.min)
  local step = num(p.step) > 0 and p.step or span / 10
  if span <= 0 then return 1, step end
  local n = math.floor(span / step + 0.5) + 1
  if n > 13 then n = 13 end
  return math.max(n, 2), step
end

local function wall(pen, x0, x1, y0, y1, z, frame)
  for x = x0, x1 do for y = y0, y1 do
    local edge = frame and (x == x0 or x == x1 or y == y0 or y == y1)
    pen.block(x, y, z, edge and frame or "panel")
  end end
end

-- Inputs ---------------------------------------------------------------------

C.Plates = {
  input = true,
  size = function(p) return math.max(steps(p) + 2, 8), 5 end,
  build = function(it, pen)
    local p, v = it.props, bound(it.props.value)
    local n, step = steps(p)
    local w = C.Plates.size(p)
    local x0 = math.floor((w - n) / 2)
    local min, max = num(p.min), num(p.max)
    local cur = max > min and math.floor((num(v.value) - min) / (max - min) * (n - 1) + 0.5) or 0
    cur = math.max(0, math.min(n - 1, cur))
    for i = 0, n - 1 do
      local val = min + (max - min) * i / (n - 1)
      if step > 0 then val = min + math.floor((val - min) / step + 0.5) * step end
      local bind = v.var and {var = v.var, value = val}
      for dz = 1, 2 do pen.block(x0 + i, 0, dz, i == cur and "accent" or (i < cur and "on" or "plate"), bind) end
      if i == cur then for y = 1, 2 do pen.block(x0 + i, y, 2, "beam") end end
    end
    pen.text("", w / 2 - 0.5, 4.6, 2, str(p.label), {size = 0.7, color = "#c9cede"})
    pen.text("v", w / 2 - 0.5, 3.6, 2, fmt(v.value, p.unit), {size = 1.1, color = "#ff8a5c"})
  end,
}

C.Lever = {
  input = true,
  size = function() return 8, 5 end,
  build = function(it, pen)
    local p, v = it.props, bound(it.props.value)
    local on = v.value == true
    local bind = v.var and {var = v.var, value = not on}
    for x = 2, 5 do pen.block(x, 1, 2, "plate", bind) end
    for x = (on and 4 or 2), (on and 5 or 3) do pen.block(x, 2, 2, on and "on" or "off", bind) end
    pen.text("", 3.5, 4.6, 2, str(p.label), {size = 0.7, color = "#c9cede", width = 22})
    pen.text("v", 3.5, 3.6, 2, on and "ON" or "OFF", {size = 1.1, color = on and "#3ddc97" or "#8c93a8"})
  end,
}

C.Pick = {
  input = true,
  size = function(p) return math.max(#(p.options or {}) * 5 + 1, 8), 5 end,
  build = function(it, pen)
    local p, v = it.props, bound(it.props.value)
    local w = C.Pick.size(p)
    local n = #(p.options or {})
    local x0 = math.floor((w - (n * 5 - 1)) / 2)
    for i, o in ipairs(p.options or {}) do
      local chosen = o.props.value == v.value
      local bind = v.var and {var = v.var, value = o.props.value}
      local x = x0 + (i - 1) * 5
      for dx = 0, 3 do for dz = 1, 2 do pen.block(x + dx, 1, dz, chosen and "accent" or "plate", bind) end end
      if chosen then for dx = 1, 2 do pen.block(x + dx, 2, 2, "beam") end end
      pen.text("o" .. i, x + 1.5, 2.1, 0.45, str(o.props.label), {size = 0.55, color = chosen and "#ffffff" or "#aab0c0", width = 9})
    end
    pen.text("", w / 2 - 0.5, 4.6, 2, str(p.label), {size = 0.7, color = "#c9cede"})
  end,
}

C.Counter = {
  input = true,
  size = function() return 8, 5 end,
  build = function(it, pen)
    local p, v = it.props, bound(it.props.value)
    local step = num(p.step) > 0 and p.step or 1
    local val = num(v.value)
    local down = math.max(p.min or -math.huge, val - step)
    local up = math.min(p.max or math.huge, val + step)
    for y = 1, 2 do
      pen.block(1, y, 2, "off", v.var and {var = v.var, value = down})
      pen.block(6, y, 2, "on", v.var and {var = v.var, value = up})
    end
    pen.text("m", 1, 1.5, 1.45, "-", {size = 1.2})
    pen.text("p", 6, 1.5, 1.45, "+", {size = 1.2, color = "#12141c"})
    pen.text("", 3.5, 4.6, 2, str(p.label), {size = 0.7, color = "#c9cede", width = 22})
    pen.text("v", 3.5, 3.6, 2, fmt(val, p.unit), {size = 1.1, color = "#ff8a5c"})
  end,
}

C.Button = {
  input = true,
  size = function(p) return math.max(#str(p.label) / 2 + 4, 8), 5 end,
  build = function(it, pen)
    local p = it.props
    local w = C.Button.size(p)
    local bind = {ask = str(p.prompt ~= nil and p.prompt or p.label)}
    for x = 1, w - 2 do for y = 1, 2 do pen.block(x, y, 2, "accent", bind) end end
    pen.text("", w / 2 - 0.5, 1.5, 1.45, str(p.label), {size = 0.8, color = "#12141c", width = 30})
  end,
}

-- Outputs --------------------------------------------------------------------

C.Towers = {
  size = function(p) return math.max(#(p.towers or {}) * 4 + 1, 9), 6 end,
  build = function(it, pen)
    local p = it.props
    local towers = p.towers or {}
    local w = C.Towers.size(p)
    local x0 = math.floor((w - (#towers * 4 - 1)) / 2)
    local top = 0
    for _, t in ipairs(towers) do top = math.max(top, num(t.props.value)) end
    local tallest = 1
    for i, t in ipairs(towers) do
      local val = num(t.props.value)
      local h = top > 0 and math.max(1, math.floor(val / top * 12 + 0.5)) or 1
      if val <= 0 then h = 0 end
      tallest = math.max(tallest, h)
      local x = x0 + (i - 1) * 4
      for y = 1, h do for dx = 0, 2 do for dz = 2, 4 do pen.block(x + dx, y, dz, "t" .. ((i - 1) % 5 + 1)) end end end
      local key = t.id ~= "" and t.id or tostring(i)
      pen.text("l" .. key, x + 1, h + 1.9, 3, fmt(val, p.unit), {size = 0.8})
      pen.text("n" .. key, x + 1, h + 1.1, 3, str(t.props.label):sub(1, 14), {size = 0.5, color = "#c9cede", width = 200})
    end
    pen.text("", w / 2 - 0.5, tallest + 3.6, 3, str(p.title), {size = 0.9, color = "#ffd23f", width = 26})
  end,
}

C.Stat = {
  size = function(p) return math.max(#fmt(p.value, p.unit) + 4, math.ceil(#str(p.label) * 0.3) + 4, 9), 4 end,
  build = function(it, pen)
    local p = it.props
    local w = C.Stat.size(p)
    wall(pen, 1, w - 2, 1, 5, 2, "accent")
    pen.text("", w / 2 - 0.5, 4.2, 1.45, str(p.label), {size = 0.6, color = "#5b6275", width = (w - 4) * 3})
    pen.text("v", w / 2 - 0.5, 2.7, 1.45, fmt(p.value, p.unit), {size = 1.5, color = "#12141c"})
  end,
}

C.Sign = {
  size = function() return 13, 4 end,
  build = function(it, pen)
    wall(pen, 1, 11, 2, 5, 2)
    pen.block(6, 1, 2, "plate")
    pen.text("", 6, 4, 1.45, str(it.props.text), {size = 0.6, color = "#12141c", width = 32})
  end,
}

C.Alert = {
  size = function() return 13, 4 end,
  build = function(it, pen)
    local kind = ({good = "on", warn = "t3", bad = "t5", info = "t2"})[str(it.props.kind)] or "t2"
    wall(pen, 1, 11, 2, 4, 2, kind)
    for y = 5, 9 do pen.block(1, y, 2, kind) end
    pen.block(6, 1, 2, "plate")
    pen.text("", 6, 3.5, 1.45, str(it.props.text), {size = 0.6, color = "#12141c", width = 30})
  end,
}

C.Meter = {
  size = function() return 14, 4 end,
  build = function(it, pen)
    local p = it.props
    local max = num(p.max) > 0 and p.max or 100
    local lit = math.floor(math.max(0, math.min(1, num(p.value) / max)) * 12 + 0.5)
    for i = 1, 12 do for y = 1, 2 do pen.block(i, y, 2, i <= lit and "on" or "off") end end
    pen.text("", 6.5, 4.4, 2, str(p.label), {size = 0.7, color = "#c9cede"})
    pen.text("v", 6.5, 3.4, 2, fmt(p.value, p.unit) .. " / " .. fmt(max, p.unit), {size = 0.8, color = "#3ddc97"})
  end,
}

local function rows(p)
  local out = {}
  for _, r in ipairs(p.rows or {}) do if type(r) == "table" then out[#out + 1] = r end end
  return out
end
local function colwidth(p)
  local cols = p.columns or {}
  local widths = {}
  for c, name in ipairs(cols) do widths[c] = #str(name) end
  for _, r in ipairs(rows(p)) do for c = 1, #cols do widths[c] = math.max(widths[c] or 0, #fmt(r[c])) end end
  return widths
end

C.Table = {
  size = function(p)
    local chars = 0
    for _, w in ipairs(colwidth(p)) do chars = chars + w + 2 end
    return math.max(math.ceil(chars * 0.3) + 4, 10), 4
  end,
  build = function(it, pen)
    local p = it.props
    local w = C.Table.size(p)
    local data = rows(p)
    local h = #data + 3
    wall(pen, 1, w - 2, 1, h, 2, "plate")
    local widths = colwidth(p)
    local function line(cells)
      local s = ""
      for c, cw in ipairs(widths) do
        local cell = fmt(cells[c])
        s = s .. cell .. string.rep(" ", cw - #cell + 2)
      end
      return s
    end
    pen.text("h", w / 2 - 0.5, h - 1, 1.45, line(p.columns or {}), {size = 0.6, color = "#ff6b35", width = 200})
    for i, r in ipairs(data) do
      pen.text("r" .. i, w / 2 - 0.5, h - 1 - i, 1.45, line(r), {size = 0.6, color = "#12141c", width = 200})
    end
    pen.text("", w / 2 - 0.5, h + 1.4, 2, str(p.title), {size = 0.9, color = "#ffd23f", width = 30})
  end,
}

C.List = {
  size = function(p)
    local longest = #str(p.title)
    for _, s in ipairs(p.items or {}) do longest = math.max(longest, #str(s) + 3) end
    return math.max(math.ceil(math.min(longest, 60) * 0.3) + 4, 10), 4
  end,
  build = function(it, pen)
    local p = it.props
    local w = C.List.size(p)
    local n = #(p.items or {})
    wall(pen, 1, w - 2, 1, n + 2, 2, "plate")
    for i, s in ipairs(p.items or {}) do
      pen.text("i" .. i, w / 2 - 0.5, n + 2 - i, 1.45, i .. ". " .. str(s):sub(1, 57), {size = 0.6, color = "#12141c", width = 200})
    end
    pen.text("", w / 2 - 0.5, n + 3.4, 2, str(p.title), {size = 0.9, color = "#ffd23f", width = 30})
  end,
}

return C
