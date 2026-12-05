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

local function Setup(addons)
    local ns, loads = {}, {}
    local env = setmetatable({
        ns = ns,
        C_AddOns = { LoadAddOn = function(name)
            loads[#loads + 1] = name
            local data = addons[name]
            if not data then return false, "MISSING" end
            data(ns)
            return true
        end },
    }, { __index = _G })
    local chunk = assert(loadstring(block))
    setfenv(chunk, env)
    chunk()
    return ns, loads
end

local ns, loads = Setup({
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

local missing, missingLoads = Setup({})
missing.Professions = {}
missing.LoadOnFirstUse(missing, "RecipeData", "ProfData", {})
missing.LoadOnFirstUse(missing.Professions, "RecipeReagents", "ProfData", { none = true })
check("a missing or disabled data addon leaves the fallback", next(missing.RecipeData) == nil)
check("for every field it would have defined", missing.Professions.RecipeReagents.none == true)
check("after one try", #missingLoads == 1)
check("and drops the hook there too", getmetatable(missing) == nil)

print(("test-load-on-first-use: %d checks passed"):format(passed))
