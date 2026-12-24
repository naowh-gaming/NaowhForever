-- Loads the Create All bag room check (NaowhForever_Professions/BagRoom.lua) against fake bags and checks which free
-- slots a craft counts: a plain bag's always, a reagent bag's for reagents, a profession bag's for its own kind in any
-- slot, the reagent bag's included, and a crafted bag never goes inside a special one.
-- Run from the repo root: lua Tools/regression/test-profession-bag-room.lua
local checks = 0
local function Check(label, ok) assert(ok, label); checks = checks + 1 end

local HERB_FAMILY, REAGENT_BAG, LIMIT = 32, 5, 20
local HERB, BAR, POTION, POUCH = 1, 2, 3, 4
local ITEMS = {
    [HERB] = { family = HERB_FAMILY, reagent = true, class = 7 },
    [BAR] = { family = 0, reagent = true, class = 7 },
    [POTION] = { family = 0, class = 0 },
    [POUCH] = { family = HERB_FAMILY, class = 1 },
}
local bags = {}
local ns = {}
local env = setmetatable({
    _G = { NaowhForever = ns },
    NUM_TOTAL_EQUIPPED_BAG_SLOTS = REAGENT_BAG,
    Enum = { BagIndex = { ReagentBag = REAGENT_BAG }, ItemClass = { Container = 1, Quiver = 11 } },
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    bit = { band = function(a, b) return (a % (2 * b) >= b) and b or 0 end },
    C_Container = {
        GetContainerNumSlots = function(bag) return bags[bag] and bags[bag].size or 0 end,
        GetContainerNumFreeSlots = function(bag)
            if bags[bag] then return bags[bag].size, bags[bag].family end
        end,
        GetContainerItemInfo = function() end,
    },
    C_Item = {
        GetItemMaxStackSizeByID = function() return 1 end,
        GetItemFamily = function(id) return ITEMS[id].family end,
        GetItemInfo = function(id)
            return "", "", 1, 1, 1, "", "", 1, "", 0, 0, 0, 0, 0, 0, nil, ITEMS[id].reagent == true
        end,
        GetItemInfoInstant = function(id) return id, "", "", "", 0, ITEMS[id].class, 0 end,
    },
}, { __index = _G })
setfenv(assert(loadfile("NaowhForever_Professions/BagRoom.lua")), env)()
local function Room(item) return ns.CraftBagRoom(item, 1, nil, LIMIT) end

bags = { [0] = { size = 2, family = 0 }, [REAGENT_BAG] = { size = 4, family = 0 } }
Check("a reagent counts the reagent bag's slots", Room(BAR) == 6)
Check("anything else doesn't", Room(POTION) == 2)
bags[REAGENT_BAG].family = nil
Check("a reagent bag with no family still counts", Room(BAR) == 6)

bags[REAGENT_BAG].family = HERB_FAMILY
Check("a herb bag in the reagent bag's slot has no room for other reagents", Room(BAR) == 2)
Check("and has room for herbs", Room(HERB) == 6)

bags[1] = { size = 3, family = HERB_FAMILY }
Check("a herb bag in another slot takes herbs only", Room(HERB) == 9 and Room(BAR) == 2)
Check("a crafted herb bag has no room inside either", Room(POUCH) == 2)

print(("PASS profession bag room: %d checks"):format(checks))
