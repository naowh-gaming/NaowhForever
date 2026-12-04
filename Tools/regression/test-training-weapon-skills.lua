-- The Weapon Skills panel's list (NaowhForever_Training/Weapons.lua): Unarmed is listed once known and
-- counts as equipped while no weapon is in the main hand; a druid's Feral Combat counts as equipped in any form.
local Load = dofile("Tools/regression/load_files.lua")

local WARRIOR, DRUID = 1, 11
local MAIN_HAND = 16
local UNARMED, TWO_HANDED_MACES, FERAL = 203, 199, 1306742
local MACE_ITEM, FISHING_POLE = 1000, 1001

local function Fixture(mainHand, druidForm)
    local classID = druidForm and DRUID or WARRIOR
    local ns = { Training = { C = { ENTRY_LEVEL = 1, ENTRY_SPELL = 2, ROUND = 0.5 } },
        TrainingWeapons = { [classID] = { { 1, TWO_HANDED_MACES, 0 } } } }
    local env = setmetatable({
        NaowhForever = ns,
        UnitClass = function() return nil, nil, classID end,
        GetShapeshiftForm = function() return druidForm or 0 end,
        GetInventoryItemID = function(_, slot) if slot == MAIN_HAND then return mainHand end end,
        C_Item = { GetItemInfoInstant = function(id)
            if id == MACE_ITEM then return id, nil, nil, nil, nil, 2, 5 end
            if id == FISHING_POLE then return id, nil, nil, nil, nil, 2, 20 end
        end },
        C_Container = { GetContainerNumSlots = function() return 0 end },
        C_SpellBook = { IsSpellKnown = function(spell)
            return spell == UNARMED or spell == TWO_HANDED_MACES or (druidForm and spell == FERAL)
        end },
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

local CAT, CASTER = 3, 0
local cat = Fixture(nil, CAT).WeaponSkills(false)
local feral = Row(cat.known, FERAL)
assert(feral and feral.where == "equipped", "a druid in a form has Feral Combat equipped")
assert(feral.skill and feral.skill.rank == 3014, "Feral Combat reads skill line 3014")
assert(not Row(cat.known, UNARMED), "in a form the empty main hand is not Unarmed")
local armedCat = Fixture(MACE_ITEM, CAT).WeaponSkills(false)
assert(Row(armedCat.known, FERAL).where == "equipped", "in a form with a weapon, Feral Combat is equipped")
assert(Row(armedCat.known, TWO_HANDED_MACES).where == "equipped", "the worn mace stays equipped in a form")
local caster = Fixture(nil, CASTER).WeaponSkills(false)
assert(not Row(caster.known, FERAL), "out of form Feral Combat stays off the short list")
assert(Row(caster.known, UNARMED).where == "equipped", "out of form the empty main hand is Unarmed")
assert(Row(Fixture(nil, CASTER).WeaponSkills(true).known, FERAL), "Show All lists Feral Combat")
assert(not Row(Fixture(nil).WeaponSkills(true).known, FERAL), "a class without it never lists Feral Combat")

print("weapon skills: Unarmed and Feral Combat listed")
