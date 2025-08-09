---@diagnostic disable: lowercase-global

if _G and _G._VERSION then
    inspect = require("inspect")
    require("flux")
    function deli(c, i)
        if c ~= nil then
            -- delete at i if specified, otherwise at the end
            -- i=i and mid(1,i/1,#c) or #c -- dep err
            i = i and i or #c
            local v = c[i]
            for j = i, #c do c[j] = c[j + 1] end
            return v
        end
    end
end


o = { x = 00, y = 100, test = "test" }

flux.to(o, 50, { x = 120 })
    :onupdate(function()
        cls()
        circ(o.x, o.y, 8)
    end)
    :oncomplete(function() print("oh yeah!!") end)

if _G and _G._VERSION then
    flux.update(50)
    assert(o.x == 120)
    print("tests passed.")
    flux.update(1)
    flux.update(1)
else
    f = 0
    function _draw()
        f = f + 1
        flux.update(1)
    end
end
