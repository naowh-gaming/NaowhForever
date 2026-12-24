-- Top Bar Professions launcher: its tooltip lists your professions with skill and cap and their cooldowns,
-- and a click opens the main profession. NaowhForever_QoL/TopBar/UI/Professions.lua runs on stubs. Run from
-- the repo root.
local checks = 0
local function check(label, ok) assert(ok, label); checks = checks + 1 end

local professions = {
    [1] = { "Alchemy", 171, 250, 300 },
    [2] = { "Herbalism", 182, 300, 300 },
    [4] = { "Cooking", 185, 75, 150 },
}
local slots = { 1, 2, nil, nil, 4, nil }
local cooldowns
local opened
local launcher

local ns = {
    L = dofile("Tools/regression/locale_stub.lua").L,
    RegisterMinimapFeature = function(feature) launcher = feature end,
    TopBar = {
        Style = { WHITE = 1, LABEL_GREY = 0.7, EMPTY_GREY = 0.6,
            READY_RGB = { r = 0, g = 1, b = 0 }, COOLDOWN_RGB = { r = 1, g = 0, b = 0 } },
        Info = { FmtCD = function(left) return "cd" .. left end },
        Look = { Tone = function(_, grey) return grey, grey, grey end, Accent = function() return 0, 0.5, 1 end },
    },
}
local env = setmetatable({
    NaowhForever = ns,
    GetProfessions = function() return unpack(slots, 1, 6) end,
    GetProfessionInfo = function(index)
        local p = professions[index]
        return p[1], nil, p[3], p[4], 0, 0, p[2]
    end,
    C_TradeSkillUI = { OpenTradeSkill = function(line) opened = line; return true end },
}, { __index = _G })
env._G = env
local chunk = assert(loadfile("NaowhForever_QoL/TopBar/UI/Professions.lua"))
setfenv(chunk, env)
chunk()

local function Tip()
    local tip = { lines = {} }
    function tip:AddLine(text) self.lines[#self.lines + 1] = text end
    function tip:AddDoubleLine(left, right) self.lines[#self.lines + 1] = left .. "=" .. right end
    launcher.lines(tip)
    return table.concat(tip.lines, "|")
end

check("it registers a Professions launcher", launcher and launcher.id == "Professions" and launcher.lines and launcher.open)
check("without Buff Reminders it lists the professions only", Tip() == "Alchemy=250/300|Herbalism=300/300|Cooking=75/150| ")

ns.AuraBuffs = { Buffs = { EachProfessionCooldown = function(fn)
    for _, c in ipairs(cooldowns) do fn(c[1], c[2]) end
end } }
cooldowns = {}
check("with no cooldowns known, no Cooldowns header", Tip() == "Alchemy=250/300|Herbalism=300/300|Cooking=75/150| ")
cooldowns = { { "Transmute: Arcanite", 0 }, { "Mooncloth", 3600 } }
check("cooldowns list ready and counting down",
    Tip() == "Alchemy=250/300|Herbalism=300/300|Cooking=75/150| |Cooldowns|Transmute: Arcanite=Ready|Mooncloth=cd3600| ")

launcher.open()
check("a click opens the first profession", opened == 171)
slots = { nil, nil, nil, nil, 4, nil }
opened = nil
launcher.open()
check("with no main profession a click does nothing", opened == nil)
check("a character with only secondary skills lists them", Tip():find("Cooking=75/150", 1, true) == 1)
slots = {}
cooldowns = {}
check("no professions says so", Tip() == "No professions learned| ")

local options = { altRested = true, altGold = true, altIlvl = true }
ns.TopBar.Settings = { Get = function(key) return options[key] end }
ns.Shared = { Parts = { Coins = function(n) return n .. "c" end } }
env.time = function() return 888 end
env.wipe = function(t) for k in pairs(t) do t[k] = nil end end
ns.OpenAltDashboard = function() opened = "dashboard" end
setfenv(assert(loadfile("NaowhForever_QoL/TopBar/UI/AltDashboard.lua")), env)()
check("empty dashboard", launcher.id == "AltDashboard" and Tip() == "No saved characters")
local tracking = true
ns.Characters = {
    On = function() return tracking end,
    List = function() return { { name = "Sam", realm = "A", money = 13, ilvl = 44 }, { name = "Sam", realm = "B" } } end,
    Rested = function(c, now) if c.realm == "A" and now == 888 then return 1.25 end end,
}
tracking = false
local disabled = Tip()
check("disabled tracking hides stale snapshots", disabled:find("Turn on Characters", 1, true)
    and not disabled:find("Sam", 1, true))
tracking = true
check("dashboard realm and rested over a level", Tip():find("Sam - A=125%   /   13c   /   44", 1, true))
options.altRested, options.altGold = false, false
check("only the chosen column and missing values", Tip() == "Item Level|Sam - A=44|Sam - B=-")
launcher.open()
check("launcher opens the dashboard", opened == "dashboard")

print(("PASS top bar professions: %d checks"):format(checks))
