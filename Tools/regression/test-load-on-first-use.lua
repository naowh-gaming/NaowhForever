-- Regression: ns.LoadOnFirstUse, which keeps a module's data in a load-on-demand addon until the
-- first read. The modules iterate their data with pairs, which Lua 5.1 runs on the table itself, so
-- the first read of the field has to load the addon, not a read inside a stand-in table.
-- Run from the repo root: lua5.1 Tools/regression/test-load-on-first-use.lua
local passed = 0
local function check(name, ok)
    if not ok then error("FAIL " .. name, 2) end
    passed = passed + 1
end

local f = assert(io.open("Core/Core.lua", "rb"))
local source = f:read("*a"):gsub("\r\n", "\n")
f:close()
local first = assert(source:find("do\n    local waiting = {}", 1, true), "the loader's block")
local last = assert(source:find("\nend\n", first, true), "the end of the loader's block")
local block = source:sub(first, last + 4)

local ME = "Player-1-0000000A"

local function Setup(addons, off)
    local ns, loads, told = {}, {}, {}
    off = off or {}
    function ns.Print(text) told[#told + 1] = text end
    local env = setmetatable({
        ns = ns,
        UnitGUID = function(unit) return unit == "player" and ME or nil end,
        ADDON_LOAD_FAILED = "Couldn't load %s: %s",
        C_AddOns = {
            LoadAddOn = function(name)
                loads[#loads + 1] = name
                local data = addons[name]
                if not data then return false, "MISSING" end
                if off[name] then return false, "DISABLED" end
                data(ns)
                return true
            end,
            EnableAddOn = function(name, who)
                if off[name] ~= "stuck" and who == ME then off[name] = nil end
            end,
        },
    }, { __index = _G })
    env._G = { ADDON_MISSING = "Missing", ADDON_DISABLED = "Disabled" }
    local chunk = assert(loadstring(block))
    setfenv(chunk, env)
    chunk()
    return ns, loads, told
end

local ns, loads, told = Setup({
    ProfData = function(n) n.RecipeData = { [129] = "First Aid", [164] = "Blacksmithing" }; n.Professions.RecipeReagents = { [818] = 1 } end,
    MarketData = function(n) n.MarketSkinningPacked = "packed"; n.Market.SKIN_CREATURES = { [113] = 1 } end,
})
ns.Professions, ns.Market = {}, {}
ns.LoadOnFirstUse(ns, "RecipeData", "ProfData", {})
ns.LoadOnFirstUse(ns.Professions, "RecipeReagents", "ProfData", {})
ns.LoadOnFirstUse(ns, "MarketSkinningPacked", "MarketData")
ns.LoadOnFirstUse(ns.Market, "SKIN_CREATURES", "MarketData", {})
ns.LoadOnFirstUse(ns.Market, "SKIN_LOOT", "MarketData", { fallback = true })

check("nothing loads at registration", #loads == 0)
check("a field nobody registered reads nil and loads nothing", ns.NotData == nil and #loads == 0)

local lines = 0
for _ in pairs(ns.RecipeData) do lines = lines + 1 end
check("pairs over the field's first read walks the real data", lines == 2)
check("which loaded its addon once", #loads == 1 and loads[1] == "ProfData")
check("the addon's field on another table came with it", ns.Professions.RecipeReagents[818] == 1)
check("without loading again", #loads == 1)

check("a nil test is a read too, and loads", ns.MarketSkinningPacked ~= nil and #loads == 2)
ns.MarketSkinningPacked = nil
check("a field the module clears after use stays cleared", ns.MarketSkinningPacked == nil and #loads == 2)
check("a field the addon does not define gets its fallback", ns.Market.SKIN_LOOT.fallback == true)
check("an owner with nothing left to load drops the hook", getmetatable(ns) == nil and getmetatable(ns.Market) == nil)

check("and nothing is said when the data loads", #told == 0)

local missing, missingLoads, missingTold = Setup({})
missing.Professions = {}
missing.LoadOnFirstUse(missing, "RecipeData", "ProfData", {})
missing.LoadOnFirstUse(missing.Professions, "RecipeReagents", "ProfData", { none = true })
check("a missing data addon leaves the fallback", next(missing.RecipeData) == nil)
check("for every field it would have defined", missing.Professions.RecipeReagents.none == true)
check("after one try", #missingLoads == 1)
check("and drops the hook there too", getmetatable(missing) == nil)
check("and says which addon did not load, once", #missingTold == 1
    and missingTold[1] == "Couldn't load ProfData: Missing")

local BIS = { BiSData = function(n) n.BiSData = { specs = { "affliction-warlock" } } end }
local off = { BiSData = true }
local disabled, disabledLoads, disabledTold = Setup(BIS, off)
disabled.LoadOnFirstUse(disabled, "BiSData", "BiSData", { specs = {} })
check("a data addon turned off in the AddOns list is turned on and loaded",
    disabled.BiSData.specs[1] == "affliction-warlock" and not off.BiSData)
check("on the second try, saying nothing", #disabledLoads == 2 and #disabledTold == 0)

local stuck, stuckLoads, stuckTold = Setup(BIS, { BiSData = "stuck" })
stuck.LoadOnFirstUse(stuck, "BiSData", "BiSData", { specs = {} })
check("one that stays off leaves the fallback", #stuck.BiSData.specs == 0 and #stuckLoads == 2)
check("and says so", #stuckTold == 1 and stuckTold[1] == "Couldn't load BiSData: Disabled")

print(("test-load-on-first-use: %d checks passed"):format(passed))
