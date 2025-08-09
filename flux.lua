---@diagnostic disable: lowercase-global
--
-- flux
--
-- Copyright (c) 2016 rxi
--
-- This library is free software; you can redistribute it and/or modify it
-- under the terms of the MIT license. See LICENSE for details.
--

if _G and _G._VERSION then
  -- add = table.insert
  -- del = table.remove
  -- cls = function() end
  -- circ = cls
  -- dofile("../pico8-emmylua-definitions/pico8.lua")
end

function flux_init()
  _flux = { _version = "0.1.5" }
  _flux.__index = _flux

  local function repeat_p(n, p)
    local r = 1
    for _ = 1, n do
      r = r * p
    end
    return r
  end
  local function inoutmaker(n)
    return function(p)
      p = p * 2
      if p < 1 then
        return .5 * repeat_p(n, p)
      else
        p = 2 - p
        return .5 * (1 - (repeat_p(n, p))) + .5
      end
    end
  end
  _flux.tweens = {}
  _flux.easing = {
    linear = function(p) return p end,
    inout = inoutmaker(3),
    inout1 = inoutmaker(1),
    inout9 = inoutmaker(9)
  }

  -- local easing = {
  --   quad    = "p * p",
  --   cubic   = "p * p * p",
  --   quart   = "p * p * p * p",
  --   quint   = "p * p * p * p * p",
  --   expo    = "2 ^ (10 * (p - 1))",
  --   sine    = "-math.cos(p * (math.pi * .5)) + 1",
  --   circ    = "-(math.sqrt(1 - (p * p)) - 1)",
  --   back    = "p * p * (2.7 * p - 1.7)",
  --   elastic = "-(2^(10 * (p - 1)) * math.sin((p - 1.075) * (math.pi * 2) / .3))"
  -- }

  -- local makefunc = function(str, expr)
  --   local load = loadstring or load
  --   return load("return function(p) " .. str:gsub("%$e", expr) .. " end")()
  -- end

  -- for k, v in pairs(easing) do
  --   flux.easing[k .. "in"] = makefunc("return $e", v)
  --   flux.easing[k .. "out"] = makefunc([[
  --     p = 1 - p
  --     return 1 - ($e)
  --   ]], v)
  --   flux.easing[k .. "inout"] = makefunc([[
  --     p = p * 2
  --     if p < 1 then
  --       return .5 * ($e)
  --     else
  --       p = 2 - p
  --       return .5 * (1 - ($e)) + .5
  --     end
  --   ]], v)
  -- end



  _tween = {}
  _tween.__index = _tween

  local function makefsetter(field)
    return function(self, x)
      local mt = getmetatable(x)
      if type(x) ~= "function" and not (mt and mt.__call) then
        error("expected function or callable", 2)
      end
      local old = self[field]
      self[field] = old and function()
        old()
        x()
      end or x
      return self
    end
  end

  local function makesetter(field, checkfn, errmsg)
    return function(self, x)
      if checkfn and not checkfn(x) then
        error(errmsg:gsub("%$x", tostring(x)), 2)
      end
      self[field] = x
      return self
    end
  end

  _tween.ease       = makesetter("_ease",
    function(x) return _flux.easing[x] end,
    "bad easing type '$x'")
  _tween.delay      = makesetter("_delay",
    function(x) return type(x) == "number" end,
    "bad delay time; expected number")
  _tween.onstart    = makefsetter("_onstart")
  _tween.onupdate   = makefsetter("_onupdate")
  _tween.oncomplete = makefsetter("_oncomplete")

  function _flux.set_ease(x)
    if not x then
      return _flux.set_ease("inout")
    end
    _flux.ease_default = x
  end

  _flux.set_ease("inout")

  function _tween.new(obj, time, vars)
    local self = setmetatable({}, _tween)
    self.obj = obj
    self.rate = time > 0 and 1 / time or 0
    self.progress = time > 0 and 0 or 1
    self._delay = 0
    self._ease = _flux.ease_default
    self.vars = {}

    for k, v in pairs(vars) do
      if type(v) ~= "number" then
        error("bad value for key '" .. k .. "'; expected number")
      end
      self.vars[k] = v
    end
    return self
  end

  function _tween:init()
    for k, v in pairs(self.vars) do
      local x = self.obj[k]
      if type(x) ~= "number" then
        error("bad value on object key '" .. k .. "'; expected number")
      end
      self.vars[k] = { start = x, diff = v - x }
    end
    self.inited = true
  end

  function _tween:after(...)
    local t = _tween.new(...)
    t.parent = self.parent
    self:oncomplete(function() _flux.add(self.parent, t) end)
    return t
  end

  function _tween:stop()
    _flux.remove(self.parent, self)
  end

  function _flux.group()
    return setmetatable({}, _flux)
  end

  ---Tweens are started by using the `flux.to` command.
  ---@param obj table
  ---@param time number
  ---@param vars {[string]: number}
  ---@return unknown
  function _flux:to(obj, time, vars)
    return _flux.add(self, _tween.new(obj, time, vars))
  end

  function _flux:update(deltatime)
    for i = #self, 1, -1 do
      local t = self[i]
      if t._delay > 0 then
        t._delay = t._delay - deltatime
      else
        if not t.inited then
          _flux.clear(self, t.obj, t.vars)
          t:init()
        end
        if t._onstart then
          t._onstart()
          t._onstart = nil
        end
        t.progress = t.progress + t.rate * deltatime
        local p = t.progress
        local x = p >= 1 and 1 or _flux.easing[t._ease](p)
        for k, v in pairs(t.vars) do
          t.obj[k] = v.start + x * v.diff
        end
        if t._onupdate then t._onupdate() end
        if p >= 1 then
          _flux.remove(self, i)
          if t._oncomplete then t._oncomplete() end
        end
      end
    end
  end

  function _flux:clear(obj, vars)
    for t in pairs(self[obj]) do
      if t.inited then
        for k in pairs(vars) do t.vars[k] = nil end
      end
    end
  end

  function _flux:add(tween)
    -- Add to object table, create table if it does not exist
    local obj = tween.obj
    self[obj] = self[obj] or {}
    self[obj][tween] = true
    -- Add to array
    add(self, tween)
    tween.parent = self
    return tween
  end

  function _flux:remove(x)
    if type(x) == "number" then
      -- Remove from object table, destroy table if it is empty
      if not self[x] then return end -- crash bug fixed?
      local obj = self[x].obj
      self[obj][self[x]] = nil
      if not next(self[obj]) then self[obj] = nil end
      -- Remove from array
      return deli(self, x)
    end
    for i, v in ipairs(self) do
      if v == x or v.obj == x then
        return _flux.remove(self, i)
      end
    end
  end

  local bound = {
    to       = function(...) return _flux.to(_flux.tweens, ...) end,
    update   = function(...) return _flux.update(_flux.tweens, ...) end,
    remove   = function(...) return _flux.remove(_flux.tweens, ...) end,
    set_ease = _flux.set_ease
  }
  setmetatable(bound, _flux)

  return bound
end

flux = flux_init()
