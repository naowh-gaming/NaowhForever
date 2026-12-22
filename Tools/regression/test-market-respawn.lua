-- Run with Lua 5.1 from the repository root: The Market's learned respawns: how long a gathered node stays faded, from how
-- often it was up when you came back.
local World = dofile("Tools/regression/market_world.lua")

local checks = 0
local function Check(label, value) assert(value, label); checks = checks + 1 end

local COPPER, TIN, SILVERLEAF, LOTUS = 1731, 1732, 1617, 176589
local MINUTE = 60

-- counts: for each node its kind, then { up, empty } for each five minutes from the first.
local function Learned(nodes)
    local t = World.Setup()
    local store = {}
    for id, counts in pairs(nodes or {}) do
        local node = { kind = counts.kind, up = {}, empty = {} }
        for step, seen in pairs(counts) do
            if type(step) == "number" then node.up[step], node.empty[step] = seen[1], seen[2] end
        end
        store[id] = node
    end
    t.account.marketRespawns = nodes and store
    return t.M.Respawn, t
end

local R = Learned()
Check("with nothing learned a node fades ten minutes", R.Fade(COPPER, "ore") == 10 * MINUTE)
Check("and so do pools", R.Fade(180582, "fish") == 10 * MINUTE)

R = Learned({ [COPPER] = { kind = "ore", { 0, 10 }, { 0, 9 } } })
Check("nineteen visits are not enough", R.Fade(COPPER, "ore") == 10 * MINUTE)

R = Learned({ [COPPER] = { kind = "ore", { 0, 10 }, { 0, 10 }, { 0, 10 }, { 0, 10 }, { 5, 5 }, { 6, 4 }, { 5, 5 } } })
Check("empty for 20 minutes, then up half the time: it fades 20", R.Fade(COPPER, "ore") == 20 * MINUTE)
Check("another vein goes by all veins", R.Fade(TIN, "ore") == 20 * MINUTE)
Check("a herb does not", R.Fade(SILVERLEAF, "herb") == 10 * MINUTE)
Check("nor a pool", R.Fade(180582, "fish") == 10 * MINUTE)

R = Learned({ [COPPER] = { kind = "ore", { 9, 1 }, { 9, 1 } } })
Check("one nearly always up still fades five minutes", R.Fade(COPPER, "ore") == 5 * MINUTE)

R = Learned({ [COPPER] = { kind = "ore", { 0, 15 }, { 0, 15 }, { 0, 15 } } })
Check("past the longest wait you tried, it is not held back", R.Fade(COPPER, "ore") == 15 * MINUTE)

local never = { kind = "ore" }
for step = 1, 12 do never[step] = { 0, 20 } end
R = Learned({ [COPPER] = never })
Check("one never up again within the hour stays faded all of it", R.Fade(COPPER, "ore") == 60 * MINUTE)

R = Learned({ [COPPER] = { kind = "ore", { 0, 20 }, { 1, 0 }, { 0, 20 }, { 0, 20 }, { 10, 10 }, { 10, 10 } } })
Check("one lucky visit does not end it early", R.Fade(COPPER, "ore") == 20 * MINUTE)

R = Learned({ [COPPER] = { kind = "ore", { 0, 20 }, { 0, 20 }, { 10, 10 } },
    [TIN] = { kind = "ore", { 0, 20 }, { 0, 20 }, { 0, 20 }, { 0, 20 }, { 10, 10 } } })
Check("each node with enough visits goes by its own", R.Fade(COPPER, "ore") == 10 * MINUTE
    and R.Fade(TIN, "ore") == 20 * MINUTE)

R = Learned({ [LOTUS] = { kind = "herb", { 0, 20 }, { 0, 20 } } })
Check("a rare spawn is judged against its own usual chance", R.Fade(LOTUS, "herb") >= 5 * MINUTE)

R = Learned({ [COPPER] = { kind = "ore", { 0, 2 }, { 1, 2 } } })
Check("the tooltip waits for three visits after about as long", R.Seen(COPPER, 4 * MINUTE) == nil)
local up, visits, from, to = R.Seen(COPPER, 7 * MINUTE)
Check("then counts them", up == 1 and visits == 3 and from == 5 * MINUTE and to == 10 * MINUTE)
Check("and says nothing past the hour or of a node never met", R.Seen(COPPER, 60 * MINUTE) == nil
    and R.Seen(TIN, 7 * MINUTE) == nil)

-- Learning.
local t
R, t = Learned()
local function Visit(minutes, isUp)
    local spot = { id = COPPER, kind = "ore", x = 0.5, y = 0.5, picked = 0 }
    R.Look({ spot }, 0.6, 0.5, 1000, 1000, 1)
    R.Look({ spot }, 0.5, 0.5, 1000, 1000, minutes * MINUTE)
    if isUp then R.Picked(spot, minutes * MINUTE) end
    R.Look({ spot }, 0.6, 0.5, 1000, 1000, minutes * MINUTE + 20)
    return spot
end
Check("before any visit, ten minutes", R.Fade(COPPER, "ore") == 10 * MINUTE)
for _ = 1, 10 do
    Visit(3, false)
    Visit(8, false)
    Visit(12, false)
    Visit(17, true)
end
local node = t.account.marketRespawns[COPPER]
Check("visits are counted by how long after the gather you arrived", node.empty[1] == 10 and node.empty[3] == 10
    and node.up[4] == 10 and node.up[1] == nil and node.empty[4] == nil)
Check("and the fade follows at once", R.Fade(COPPER, "ore") == 15 * MINUTE)
Check("a gather starts the wait again", Visit(17, true).picked == 17 * MINUTE)
Visit(61, false)
Visit(61, true)
Check("a visit after the hour is not counted", node.empty[13] == nil and node.up[13] == nil)

print("market respawn: " .. checks .. " checks passed")
