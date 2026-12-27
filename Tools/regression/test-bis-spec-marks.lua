-- Run with Lua 5.1 from the repository root: Other Specs on Tooltips (NaowhForever_BiS/BiS/Marks.lua).
-- Off by default, an item's tooltip says nothing of other specs; on, it gets a line of each other spec's
-- pre-raid BiS rank for it, by class icon and star, best rank of a spec's slots, leaving out the spec of
-- the list you use; a class with two specs on the item names them; long rows wrap; the lines are built
-- once per item and spec, so hovering again makes no garbage.
local Load = dofile("Tools/regression/load_files.lua")
local Measure = dofile("Tools/regression/measure.lua")

local checks = 0
local function check(label, ok) assert(ok, label); checks = checks + 1 end

local HEX = { muted = "999999" }
local values = { bis = true, bisTooltip = true }
local ns = {
    L = dofile("Tools/regression/locale_stub.lua").L, Upper = string.upper, Lower = string.lower,
    THEME = { muted = { r = 0.6, g = 0.6, b = 0.6 }, accent = {}, fg = {}, bg = {}, line = {}, accentSoft = {} },
    Color = function(token, text) return "|cff" .. HEX[token] .. text .. "|r" end,
    IsBisItem = function() return nil end,
}
local SPECS = {
    { class = "MAGE", key = "fire-mage", name = "Fire Mage", preRaid = { [1] = { 101, 102 }, [11] = { 201 }, [12] = { 202, 201 } } },
    { class = "MAGE", key = "frost-mage", name = "Frost Mage", preRaid = { [1] = { 102, 101 } } },
    { class = "PRIEST", key = "shadow-priest", name = "Shadow Priest", preRaid = { [1] = { 101 }, [11] = { 201 } } },
    { class = "WARLOCK", key = "affliction-warlock", name = "Affliction Warlock", preRaid = { [1] = { 103, 101 } } },
    { class = "WARLOCK", key = "destruction-warlock", name = "Destruction Warlock", preRaid = { [1] = { 101 } } },
    { class = "ROGUE", key = "combat-rogue", name = "Combat Rogue", preRaid = { [1] = { 104, 106, 105 } } },
}
ns.BiSData = { specs = SPECS }
local current = SPECS[1]
local postCall
local env = setmetatable({
    NaowhForever = ns,
    TooltipDataProcessor = { AddTooltipPostCall = function(_, fn) postCall = fn end },
    Enum = { TooltipDataType = { Item = 0 } },
    hooksecurefunc = function() end,
    issecretvalue = function() return false end,
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
}, { __index = _G })
env._G = env
Load({ "Shared/Shared.lua", "Shared/Style.lua", "Shared/UI/Parts.lua", "Shared/UI/Marks.lua" }, env)
ns.Shared.Items = {}
ns.BiS = {
    Settings = { Get = function(key) return values[key] end },
    On = function() return values.bis == true end,
    Lists = {
        CurrentSpec = function() return current end,
        SpecShort = function(spec) return (spec.name:match("^(.-)%s+%S+$")) end,
        List = function() return { name = "Mine" } end,
    },
}
local second, onSecond
ns.BiS.Second = {
    List = function() return second end,
    Rank = function(id) return onSecond and onSecond[id] end,
    Icon = function(key) return "<" .. key .. ">" end,
}
Load({ "NaowhForever_BiS/BiS/Marks.lua" }, env)
check("the tooltip hook is registered", postCall ~= nil)

local tip = { lines = {} }
function tip:AddLine(text) self.lines[#self.lines + 1] = text end
function tip:AddDoubleLine(left, right) self.lines[#self.lines + 1] = left .. " >> " .. right end
local function Hover(id)
    tip.lines = {}
    postCall(tip, { id = id })
    return tip.lines
end
local function Count(text, pattern) return select(2, text:gsub(pattern, "")) end

check("off by default: no other spec's line", #Hover(101) == 0)
values.bisTooltipSpecs = true
local lines = Hover(101)
check("on: one line under the label, for an item on four other specs' lists", #lines == 1
    and lines[1]:find("Pre-raid BiS", 1, true) ~= nil)
local line = lines[1]
check("your own spec left out; Frost, Shadow and both Warlocks listed by class icon, not the Rogue",
    Count(line, "ClassIcon_MAGE") == 1 and Count(line, "ClassIcon_PRIEST") == 1
    and Count(line, "ClassIcon_WARLOCK") == 2 and line:find("ClassIcon_ROGUE", 1, true) == nil)
check("a class with two specs on the item names them; one alone is its icon",
    line:find("Affliction", 1, true) and line:find("Destruction", 1, true)
    and not line:find("Frost", 1, true) and not line:find("Shadow", 1, true))
check("each spec's rank is its star", Count(line, "|T") == 8)
check("the third pick on a list is a star too", Hover(105)[1] and Count(Hover(105)[1], "|T") == 2
    and Hover(105)[1]:find("ClassIcon_ROGUE", 1, true))
current = SPECS[3]
line = Hover(201)[1]
check("a ring takes its best rank of the two ring slots", line and Count(line, "ClassIcon_MAGE") == 1
    and not line:find("ClassIcon_PRIEST", 1, true))
check("switching your list's spec leaves out the new one instead", Count(Hover(101)[1], "ClassIcon_MAGE") == 2
    and Hover(101)[1]:find("Fire", 1, true) and Hover(101)[1]:find("Frost", 1, true))
current = SPECS[6]
local wide = Hover(101)
check("more than four specs wrap to a second line", #wide == 2 and Count(wide[1], "ClassIcon_") == 4
    and Count(wide[2], "ClassIcon_") == 1)
check("an item on no list adds nothing", #Hover(999) == 0)
values.bisTooltip = false
check("the other specs show without your own list's line", #Hover(101) == 2)
values.bis = false
check("the BiS List off: nothing", #Hover(101) == 0)
values.bis = true
local added = 0
local counter = { AddLine = function() added = added + 1 end }
local data = { id = 101 }
postCall(counter, data)
Measure(check)("hovering an item again", 1, function() postCall(counter, data) end)

-- Second List: a line for each list the item is on, with its spec's icon and name.
ns.IsBisItem = function(id) return id == 900 and 1 or nil end
values.bisTooltip, values.bisTooltipSpecs = true, false
check("no Second List: one plain line", #Hover(900) == 1 and Hover(900)[1]:find("Your BiS", 1, true)
    and Hover(900)[1]:find("Mine", 1, true) and not Hover(900)[1]:find("<", 1, true))
second, onSecond = { name = "Off", spec = SPECS[2] }, { [900] = 2, [901] = 1 }
current = SPECS[1]
lines = Hover(900)
check("on both: a line each, yours first", #lines == 2
    and lines[1]:find("^<fire%-mage> .*Your BiS.*Mine.* >> .*Fire") ~= nil
    and lines[2]:find("^<frost%-mage> .*Your second pick.*Off.* >> .*Frost") ~= nil)
check("on the second only: its line alone", #Hover(901) == 1 and Hover(901)[1]:find("Off", 1, true) ~= nil)
check("on neither: nothing", #Hover(902) == 0)

print(("test-bis-spec-marks: %d checks passed"):format(checks))
