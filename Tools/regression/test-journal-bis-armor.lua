-- Run with Lua 5.1 from the repository root: a BiS pick in lighter armor than your class's own (a druid's cloth)
-- counts as yours in the Dungeon Journal; other lighter armor, heavier armor and other classes' items do not.
local checks = 0
local function check(label, value) assert(value, label); checks = checks + 1 end

local CLOTH, OTHER_CLOTH, LEATHER, MAIL, WAND, MAGE_CLOTH = 1, 2, 3, 4, 5, 6
local MAGE_BIT = 128
local facts = { [CLOTH] = { 4, 1, 72, 60 }, [OTHER_CLOTH] = { 4, 1, 72, 60 }, [LEATHER] = { 4, 2, 72, 60 },
    [MAIL] = { 4, 3, 72, 60 }, [WAND] = { 2, 19, 72, 60 }, [MAGE_CLOTH] = { 4, 1, 72, 60 } }

local function Journal(bis)
    local J = {
        C = { ITEM_ARMOR = 4, ITEM_RECIPE = 9, ROUND_HALF = 0.5 },
        FACT = { CLASS = 1, SUBCLASS = 2, ITEM_LEVEL = 3, REQUIRED = 4 },
        Settings = { Get = function() return false end },
        Items = facts,
        Facts = function(id) return facts[id] end,
        IsNotYet = function() return false end,
    }
    local ns = { Journal = J, L = function(s) return s end,
        Shared = { Items = {}, ClassLocks = { [MAGE_CLOTH] = MAGE_BIT } },
        IsBisItem = bis and function(id) return bis[id] end or nil }
    local env = setmetatable({
        _G = { NaowhForever = ns },
        C_Item = { GetItemInfoInstant = function(id) return id, nil, nil, "INVTYPE_LEGS", nil, facts[id][1], facts[id][2] end },
        C_TransmogCollection = {},
        UnitClass = function() return "Druid", "DRUID", 11 end,
        UnitLevel = function() return 60 end,
    }, { __index = _G })
    dofile("Tools/regression/load_files.lua")({ "Shared/Game/Gear.lua", "NaowhForever_DungeonJournal/Loot.lua" }, env)
    return J.Loot
end

local onList = {}
for id in pairs(facts) do onList[id] = 1 end
onList[OTHER_CLOTH] = nil

local Loot = Journal(onList)
local mine = { usableOnly = true, showCosmetic = true, minLevel = 0, maxLevel = 0 }
check("a druid's cloth BiS is theirs", Loot.Usable(CLOTH))
check("and My Class Only lists it", Loot.Shown(CLOTH, mine))
check("cloth off the list is not", not Loot.Usable(OTHER_CLOTH) and not Loot.Shown(OTHER_CLOTH, mine))
check("leather is, on the list or off it", Loot.Usable(LEATHER))
check("mail on the list still cannot be worn", not Loot.Usable(MAIL))
check("nor a wand held", not Loot.Usable(WAND))
check("nor cloth locked to mages", not Loot.Usable(MAGE_CLOTH))

Loot = Journal(nil)
check("without the BiS List only leather is theirs", Loot.Usable(LEATHER) and not Loot.Usable(CLOTH))

print(("test-journal-bis-armor: %d checks passed"):format(checks))
