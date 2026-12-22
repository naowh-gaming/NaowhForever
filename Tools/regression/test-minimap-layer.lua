-- Run with Lua 5.1 from the repository root: the shared minimap layer (Parts.MinimapLayer). A spot the game marks
-- itself is left to the game while you are near it, and gets its pin back once you are not; spots without that
-- rule keep their pins at any distance. Standing still moves no pin. Spots out of view get arrows on the edge.
local function Read(path)
    local f = assert(io.open(path, "rb"))
    local s = f:read("*a"):gsub("\r\n", "\n"); f:close()
    return s
end

local checks = 0
local function Check(ok, label) assert(ok, label); checks = checks + 1 end

local SIZE = 1000
local player = { x = 0.5, y = 0.5 }
local function Frame()
    local f = { shown = false }
    function f:SetScript() end
    function f:RegisterEvent() end
    function f:UnregisterEvent() end
    function f:ClearAllPoints() end
    function f:SetPoint(_, _, _, x, y) self.placed, self.x, self.y = (self.placed or 0) + 1, x, y end
    function f:Show() self.shown = true end
    function f:Hide() self.shown = false end
    return f
end

local Parts = {}
local env = setmetatable({
    _G = { NaowhForever = { Shared = { Parts = Parts } } },
    CreateFrame = Frame,
    CreateVector2D = function(x, y) return { x = x, y = y } end,
    C_Map = {
        GetWorldPosFromMapPos = function(_, v)
            return 0, { GetXY = function() return v.x * SIZE, v.y * SIZE end }
        end,
        GetMapWorldSize = function() return SIZE, SIZE end,
    },
    C_Minimap = { GetViewRadius = function() return 300 end },
    C_CVar = { GetCVarBool = function() return player.facing ~= nil end },
    UnitPosition = function() return player.x * SIZE, player.y * SIZE, 0, 0 end,
    GetPlayerFacing = function() return player.facing end,
    IsPlayerMoving = function() return false end,
    GetMinimapShape = function() return player.shape end,
    Minimap = { GetWidth = function() return 140 end, GetHeight = function() return 140 end },
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
}, { __index = _G })
env._G = setmetatable(env._G, { __index = env })
local chunk = assert(loadstring(Read("Shared/UI/MinimapPins.lua")))
setfenv(chunk, env)
chunk()

-- One spot 50 yards east of you, one 150 yards east.
local spots = { { x = 0.55, y = 0.5 }, { x = 0.65, y = 0.5 } }
local function XY(list, i) return list[i].x, list[i].y end
local function Shown(layer)
    local n = 0
    for _, pin in ipairs(layer.pins) do if pin.shown then n = n + 1 end end
    return n
end

local plain = Parts.MinimapLayer({ max = 10, new = Frame, paint = function() end, xy = XY })
plain:Set(1, spots, #spots)
Check(Shown(plain) == 2, "a layer without game marks pins every spot in view")

local marks = Parts.MinimapLayer({ max = 10, new = Frame, paint = function() end, xy = XY,
    gameMarks = function() return true end })
marks:Set(1, spots, #spots)
Check(Shown(marks) == 1 and marks.pins[1].spot == 2, "a spot the game marks is left to it while you are near it")

player.x = 0.4
marks.at = nil
marks:Place()
Check(Shown(marks) == 2, "and pinned again once you are further than the game marks it")

player.x = 0.5
local some = Parts.MinimapLayer({ max = 10, new = Frame, paint = function() end, xy = XY,
    gameMarks = function() return false end })
some:Set(1, spots, #spots)
Check(Shown(some) == 2, "a near spot the game does not mark keeps its pin")

local placed = some.pins[1].placed
some:Place()
Check(some.pins[1].placed == placed, "standing still moves no pin")
some:Repaint()
Check(some.pins[1].placed == placed + 1, "a repaint places the pins again")
player.y = 0.49
some:Place()
Check(some.pins[1].placed == placed + 2 and Shown(some) == 2, "a step moves them")

Check(#some.arrows == 0, "a layer without an edge makes no arrow")

-- Arrows: 300 yards of view, so spots 400 east, 500 north, 350 south-west and 590 west are out of it, the last by twice
-- the view at most, and one 5000 yards off is past that.
player.x, player.y = 0.5, 0.5
local far = { { x = 0.9, y = 0.5 }, { x = 0.5, y = 0 }, { x = 0.25, y = 0.75 }, { x = -0.09, y = 0.5 }, { x = 5.5, y = 0.5 },
    { x = 0.55, y = 0.5 } }
local gone = {}
local function Edge(max)
    return Parts.MinimapLayer({ max = 10, new = Frame, paint = function() end, xy = XY, edge = { max = max, new = Frame,
        paint = function(arrow, _, i) arrow.painted = i end, turn = function(arrow, angle) arrow.angle = angle end,
        skip = function(_, i) return gone[i] end } })
end
local function Arrows(layer)
    local out = {}
    for _, arrow in ipairs(layer.arrows) do if arrow.shown then out[#out + 1] = arrow.spot end end
    return table.concat(out, ",")
end
local function Near(a, b) return math.abs(a - b) < 1e-6 end
local edge = Edge(3)
edge:Set(1, far, #far)
Check(Arrows(edge) == "3,1,2" and Shown(edge) == 1, "the nearest spots out of view get arrows, no more than the most")
local east, north = edge.arrows[2], edge.arrows[3]
Check(Near(east.angle, 0) and Near(east.x, 64) and Near(east.y, 0), "an arrow sits on the edge toward its spot")
Check(Near(north.angle, math.pi / 2) and Near(north.y, 64), "north is up")
Check(Near(math.sqrt(edge.arrows[1].x ^ 2 + edge.arrows[1].y ^ 2), 64), "a diagonal one is on the circle")
player.shape = "SQUARE"
edge:Repaint()
Check(Arrows(edge) == "1,2,4" and Shown(edge) == 2, "a square minimap's corner shows it, so it has a pin instead")
far[3] = { x = 0.15, y = 0.85 }
edge:Repaint()
Check(Arrows(edge) == "1,3,2" and Near(edge.arrows[2].x, -64) and Near(edge.arrows[2].y, -64),
    "and further off its arrow is in the corner")
far[3] = { x = 0.25, y = 0.75 }
player.shape, player.facing = nil, math.pi / 2
edge:Repaint()
Check(Near(edge.arrows[3].angle, 0) and Near(edge.arrows[3].x, 64), "a turning minimap turns them: facing west, north is right")
player.facing = nil
gone[3] = true
edge:Repaint()
Check(Arrows(edge) == "1,2,4", "a skipped spot gives its arrow to the next nearest")
edge:Set(1, far, #far, 5)
Check(Arrows(edge) == "5,1,2,4", "the spot asked for has one at any distance, besides the others")
edge:Set(1, far, #far, 1)
Check(Arrows(edge) == "1,2,4", "and only one when it is among the nearest")
edge:Set(1, far, #far, 6)
Check(Arrows(edge) == "1,2,4" and Shown(edge) == 1, "in view it has its pin and no arrow")
player.x = 0.85
edge:Place()
Check(not Arrows(edge):find("1") and Shown(edge) == 2, "riding up to a spot turns its arrow into a pin")
edge:Set(nil)
Check(Arrows(edge) == "" and Shown(edge) == 0, "clearing the layer clears them")

player.x, player.y = 0.5, 0.5
local crowd = { { x = 0.51, y = 0.5 }, { x = 0.52, y = 0.5 }, { x = 0.53, y = 0.5 } }
local full = Parts.MinimapLayer({ max = 1, new = Frame, paint = function() end, xy = XY, edge = { max = 1, new = Frame,
    paint = function() end, turn = function() end, skip = function() end } })
full:Set(1, crowd, #crowd, 3)
Check(Shown(full) == 2 and full.pins[2].spot == 3, "past the most pins, the spot asked for still has its own")

print(("test-minimap-layer: %d checks passed"):format(checks))
