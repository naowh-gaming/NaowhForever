-- The Weapon Skills panel's list (NaowhForever_Training/Weapons.lua): Unarmed is listed once known and
-- counts as equipped while no weapon is in the main hand.
local Load = dofile("Tools/regression/load_files.lua")

local WARRIOR = 1
local MAIN_HAND = 16
local UNARMED, TWO_HANDED_MACES = 203, 199
local MACE_ITEM, FISHING_POLE = 1000, 1001

local function Fixture(mainHand)
    local ns = { Training = { C = { ENTRY_LEVEL = 1, ENTRY_SPELL = 2, ROUND = 0.5 } },
        TrainingWeapons = { [WARRIOR] = { { 1, TWO_HANDED_MACES, 0 } } } }
    local env = setmetatable({
        NaowhForever = ns,
        UnitClass = function() return "Warrior", "WARRIOR", WARRIOR end,
        GetInventoryItemID = function(_, slot) if slot == MAIN_HAND then return mainHand end end,
        C_Item = { GetItemInfoInstant = function(id)
            if id == MACE_ITEM then return id, nil, nil, nil, nil, 2, 5 end
            if id == FISHING_POLE then return id, nil, nil, nil, nil, 2, 20 end
        end },
        C_Container = { GetContainerNumSlots = function() return 0 end },
        C_SpellBook = { IsSpellKnown = function(spell) return spell == UNARMED or spell == TWO_HANDED_MACES end },
        C_SkillInfo = { GetSkillLineInfoByID = function(line) return { rank = line, maxRank = 300 } end },
        C_Spell = { GetSpellName = function(spell) return tostring(spell) end },
    }, { __index = _G })
    env._G = env
    Load({ "NaowhForever_Training/Weapons.lua" }, env)
    return ns.Training
end

local function Row(list, spell)
    for _, row in ipairs(list) do
        if row.spell == spell then return row end
    end
end

local bare = Fixture(nil).WeaponSkills(false)
local unarmed = Row(bare.known, UNARMED)
assert(unarmed and unarmed.where == "equipped", "no weapon in hand: Unarmed is listed as equipped")
assert(unarmed.skill and unarmed.skill.rank == 162, "Unarmed reads skill line 162")
assert(not Row(bare.known, TWO_HANDED_MACES), "a weapon you do not carry stays off the short list")

local armed = Fixture(MACE_ITEM).WeaponSkills(false)
assert(Row(armed.known, TWO_HANDED_MACES).where == "equipped", "the mace in hand is equipped")
assert(not Row(armed.known, UNARMED), "with a weapon in hand Unarmed stays off the short list")
assert(Row(Fixture(MACE_ITEM).WeaponSkills(true).known, UNARMED), "Show All lists Unarmed")
assert(not Row(Fixture(FISHING_POLE).WeaponSkills(false).known, UNARMED), "a fishing pole in hand is not Unarmed")

print("weapon skills: Unarmed listed")
