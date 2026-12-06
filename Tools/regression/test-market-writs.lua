-- Run with Lua 5.1 from the repository root: The Market's writs by zone. Your side's writs with a known customer
-- gather in the customer's zone, the best gold per rep first and a zone with none open last, each priced from your
-- scans for what you do not hold, and placed on its continent; zones are picked per character. The writs you carry
-- list by zone with where their goods are, the next one to open, its quest's time left and the rep they add.
local checks = 0
local function check(label, value) assert(value, label); checks = checks + 1 end

local counts, bank, prices, done, onQuest, waiting, timed = {}, {}, {}, {}, {}, {}, {}
local character = {}
local side = "Horde"

local function wipe(t) for k in pairs(t) do t[k] = nil end return t end

local ns = {
    AuctionPrice = function(id) return prices[id] end,
    Shared = { CharacterData = function(key, create)
        if not character[key] and create then character[key] = {} end
        return character[key]
    end },
    WritRequests = { [501] = 51, [502] = 52, [503] = 53, [504] = 54, [505] = 55, [506] = 56 },
    Market = {
        WRIT_REP = { [501] = 75, [502] = 75, [503] = 200, [504] = 125, [505] = 75, [506] = 75 },
        WRIT_QUEST = { [501] = 9501, [502] = 9502, [503] = 9503, [504] = 9504, [505] = 9505, [506] = 9506 },
        WRIT_SIDE = { [505] = "Alliance" },
        ORDER_NPCS = { [801] = { 10, 20, 40, "Ada" }, [802] = { 20, 50, 50, "Bo" }, [803] = { 10, 40, 60, "Cy" },
            [805] = { 30, 1, 1, "Ed" } },
        CUSTOMER = { [501] = 801, [502] = 802, [503] = 803, [504] = 801, [505] = 805 },
    },
}
ns.Market.Plan = {
    Customer = function(writ) return ns.Market.CUSTOMER[writ] end,
    WritDone = function(writ) return done[writ] == true end,
    WritOpen = function(writ)
        local only = ns.Market.WRIT_SIDE[writ]
        return not done[writ] and not (only and only ~= side)
    end,
    WritMap = function(writ)
        local spot = ns.Market.ORDER_NPCS[ns.Market.CUSTOMER[writ] or 0]
        return spot and spot[1]
    end,
    Waiting = function(item) return waiting[item] == true end,
}

local maps = {
    [10] = { mapID = 10, name = "Durotar", mapType = 3, parentMapID = 1 },
    [20] = { mapID = 20, name = "Barrens", mapType = 3, parentMapID = 1 },
    [1] = { mapID = 1, name = "Kalimdor", mapType = 2, parentMapID = 0 },
}
local env = setmetatable({
    _G = { NaowhForever = ns },
    Enum = { UIMapType = { Continent = 2 } },
    C_Item = { GetItemCount = function(id, withBank)
        return (counts[id] or 0) + (withBank and bank[id] or 0)
    end },
    C_QuestLog = {
        IsOnQuest = function(quest) return onQuest[quest] == true end,
        GetTimeAllowed = function(quest) local t = timed[quest] if t then return t[1], t[2] end end,
    },
    C_Map = {
        GetMapInfo = function(map) return maps[map] end,
        GetMapRectOnMap = function(map) if map == 10 then return 0.5, 0.7, 0.4, 0.6 end return 0.1, 0.3, 0.1, 0.3 end,
    },
    C_Reputation = { GetFactionDataByID = function(id) return { factionID = id } end },
    UnitFactionGroup = function() return side end,
    wipe = wipe,
}, { __index = _G })
local fn = assert(loadfile("NaowhForever_Market/Writs.lua"))
setfenv(fn, env)
fn()
local Writs = ns.Market.Writs

local function Maps(zones)
    local out = {}
    for i, zone in ipairs(zones) do out[i] = zone.map end
    return table.concat(out, ",")
end

prices = { [501] = 100, [51] = 10, [502] = 100, [52] = 400, [503] = 100, [53] = 100, [504] = 100 }
local zones = Writs.Zones()
check("your side's writs with a customer, by the customer's zone", Maps(zones) == "10,20")
local durotar = zones[1]
check("a zone counts what is open and gives", durotar.open == 3 and durotar.rep == 400 and durotar.done == 0)
check("priced for what you do not hold, with what has no price counted", durotar.cost == 410
    and durotar.unpriced == 1)
check("with who takes them", durotar.takers.Ada == 2 and durotar.takers.Cy == 1)
check("placed among its customers on the continent", durotar.continent == 1
    and math.abs(durotar.cx - (0.5 + 0.2 * 80 / 300)) < 1e-9 and math.abs(durotar.cy - (0.4 + 0.2 * 140 / 300)) < 1e-9)
check("named from the map", durotar.name == "Durotar" and Writs.MapName(1) == "Kalimdor")

counts[51], bank[54] = 1, 1
check("goods you hold are not priced", Writs.Zones()[1].cost == 400 and Writs.Zones()[1].unpriced == 0)
counts[51], bank[54] = nil, nil
done[501], done[503], done[504] = true, true, true
zones = Writs.Zones()
check("a zone with nothing open goes last", Maps(zones) == "20,10" and zones[2].open == 0 and zones[2].done == 3)
done[501], done[503], done[504] = nil, nil, nil
side = "Alliance"
check("the other side's writs join their zone, one with no prices after those with", Maps(Writs.Zones()) == "10,20,30")
side = "Horde"

check("nothing picked at first", not Writs.IsPicked(10) and next(Writs.Picked()) == nil)
Writs.Toggle(10)
Writs.Toggle(20)
check("a zone is picked per character", Writs.IsPicked(10) and character.marketWritZones[20] == true)
Writs.Toggle(20)
check("and dropped again", not Writs.IsPicked(20))
Writs.Clear()
check("clearing drops them all", next(Writs.Picked()) == nil)

local held = {}
counts[502], counts[501] = 1, 1
onQuest[9504] = true
Writs.Held(held)
check("the writs you carry or have taken, by zone", table.concat(held, ",") == "502,501,504")
check("the rep they add", Writs.Rep(held) == 275)
check("the next to open is one in your bags not yet taken", Writs.NextToOpen(held) == 502)
done[501] = true
check("one handed in today is not carried", #Writs.Held(held) == 2)
done[501] = nil
Writs.Held(held)

counts[51] = 1
local taken, goods = Writs.State(501)
check("goods in your bags", not taken and goods == "bags")
counts[51], bank[51] = nil, 1
check("in the bank", select(2, Writs.State(501)) == "bank")
bank[51], waiting[51] = nil, true
check("bought and waiting in the mailbox", select(2, Writs.State(501)) == "mail")
waiting[51] = nil
check("or none", select(2, Writs.State(501)) == "none")
check("a taken quest says so", (Writs.State(504)))

timed[9504] = { 1800, 600 }
check("a taken quest's time left", Writs.TimeLeft(504) == 1200 and Writs.TimeLeft(501) == nil)
timed[9504] = { 0, 0 }
check("none for an untimed one", Writs.TimeLeft(504) == nil)
check("your side's trade reputation", Writs.Standing().factionID == 2587)
side = "Alliance"
check("for either side", Writs.Standing().factionID == 2586)
side = "Horde"

ns.WritRequests = nil
check("without QoL's data there are no zones", Writs.Zones() == nil)

print(("test-market-writs: %d checks passed"):format(checks))
