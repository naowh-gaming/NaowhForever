-- Logging out keeps a character's last experience, rested and level: the game reports zeros by then,
-- so rested changes and level ups are saved as they happen.
-- From the repo root:
--   lua5.1 Tools/regression/test-instance-tracker-logout.lua
local f = assert(io.open("NaowhForever_Utilities/InstanceTracker/InstanceTracker.lua", "rb"))
local tracker = f:read("*a"):gsub("\r\n", "\n"); f:close()
local function Slice(a, b)
    local first = assert(tracker:find(a, 1, true), a)
    return tracker:sub(first, assert(tracker:find(b, first + #a, true), b) - 1)
end

local checks = 0
local function Check(label, ok) assert(ok, label); checks = checks + 1 end

local code = Slice("local function WholeNumber(v)", "\n\nlocal function FormatDuration") .. "\n"
    .. Slice('events = CreateFrame("Frame")', "\n\nlocal function Apply()")
local row, open, onEvent = {}, nil, nil
local clock, xp, xpMax, rested = 1000, 5000, 20000, 4000
local function noop() end
local env = setmetatable({
    Secret = function() return false end, Mine = function(create) return row or (create and {} or nil) end,
    DisplayName = function() return "You" end, RealmKey = function() return "Realm-Alliance" end,
    OpenRun = function() return open end, NoteGroup = noop, NoteXP = noop, UpdateFrame = noop,
    UnitLevel = function() return 30 end, UnitClass = function() return "Mage", "MAGE" end,
    UnitXP = function() return xp end, UnitXPMax = function() return xpMax end,
    GetXPExhaustion = function() return rested end, time = function() return clock end,
    CreateFrame = function() return { SetScript = function(_, _, fn) onEvent = fn end } end,
}, { __index = _G })
env.QueueSheet = function() env.ReadXP() end
local chunk = assert(loadstring(code .. "\nReadXP = TouchXP"))
setfenv(chunk, env)
chunk()

onEvent(nil, "PLAYER_XP_UPDATE")
Check("read while playing", row.xp == 5000 and row.xpMax == 20000 and row.rested == 4000 and row.seen == 1000)

rested = 4200
onEvent(nil, "UPDATE_EXHAUSTION")
Check("rested gained while idle is saved", row.rested == 4200)

open = {}
onEvent(nil, "PLAYER_LEVEL_UP", 31, 10, 10)
Check("a level up saves the new level while UnitLevel is still the old one", row.level == 31 and open.level == 31)

clock, xp, xpMax, rested, open = 1050, 0, 0, nil, {}
onEvent(nil, "PLAYER_LOGOUT")
Check("logging out keeps the last reading", row.xp == 5000 and row.xpMax == 20000 and row.rested == 4200 and row.level == 31)
Check("and saves when you left", row.seen == 1050 and open.seen == 1050)

row, open = nil, nil
onEvent(nil, "PLAYER_LOGOUT")
Check("no saved character, nothing to do", row == nil)

Check("the tracker listens for rested changes", tracker:find('events:RegisterEvent("UPDATE_EXHAUSTION")', 1, true))

print("OK " .. checks .. " instance tracker logout checks")
