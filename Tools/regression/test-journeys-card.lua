-- Run with Lua 5.1 from the repository root: when the Journey card shows. It is hidden while the steps left
-- are all walking on a loop or on the way to the last stop, shown for a flight or boat, and shown through a
-- walk when stops are still to come after this one or a guide is being followed. A stopped journey shows its
-- header.
local f = assert(io.open("NaowhForever_Utilities/Journeys/UI/Card.lua", "rb"))
local source = f:read("*a"):gsub("\r\n", "\n"); f:close()
local first = assert(source:find("local function Rides(", 1, true))
local last = assert(source:find("\nlocal function PreviewStep(", first, true))

local current, stopped, shown
local card = { mover = { IsShown = function() return false end } }
function card:Show() shown = true end
function card:Hide() shown = false end
local env = setmetatable({
    card = card, ipairs = ipairs,
    On = function() return true end,
    Build = function() end, Render = function() end, RenderStopped = function() end,
    Guide = { Current = function() return current end, Stopped = function() return stopped end },
}, { __index = _G })
local chunk = assert(loadstring(source:sub(first, last) .. "\nreturn Refresh"))
setfenv(chunk, env)
local Refresh = chunk()

local checks = 0
local function Check(value, label) assert(value, label); checks = checks + 1 end
local WALK = { legs = { { mode = "walk" } } }
local FLY = { legs = { { mode = "walk" }, { mode = "fly" } } }
local function Journey(plan, at, stops, again)
    local list = {}
    for i = 1, stops do list[i] = {} end
    return { plan = plan, at = at, stops = list, again = again, done = 0 }
end
local function Shows(journey, kept)
    current, stopped, shown = journey, kept, nil
    Refresh()
    return shown == true
end

Check(not Shows(Journey(WALK, 1, 1)), "a walk to a journey's only stop: no card")
Check(not Shows(Journey(WALK, 3, 3)), "the walk to the last stop: no card")
Check(not Shows(Journey(WALK, 1, 4, true)), "a Farm loop's walks: no card")
Check(Shows(Journey(FLY, 1, 1)), "a flight on the way: the card")
Check(Shows(Journey(WALK, 1, 3)), "a walk with stops still to come after it, as a Crates & Writs route: the card")
Check(Shows(Journey(nil, 2, 3)), "and while the next leg is planned")
local guide = Journey(WALK, 1, 1)
guide.details = { guide = true }
Check(Shows(guide), "a walk to a followed guide's step, as Follow RestedXP: the card")
Check(Shows(nil, {}), "a stopped journey: its header")
Check(not Shows(nil, nil), "no journey: no card")
print(("test-journeys-card: %d checks passed"):format(checks))
