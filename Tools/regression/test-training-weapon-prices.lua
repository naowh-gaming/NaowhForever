-- A weapon master's price (NaowhForever_Training/Weapons.lua): 10 silver, 1 gold for Polearms, with 10% off
-- from Honored with the nearest master's city and nothing off at Friendly.
local Load = dofile("Tools/regression/load_files.lua")

local NEUTRAL, FRIENDLY, HONORED, REVERED, EXALTED = 4, 5, 6, 7, 8
local STORMWIND = 72
local SWORDS, POLEARMS = 201, 200

local function Price(spell, reaction, master)
    local ns = { Training = { C = { ENTRY_LEVEL = 1, ENTRY_SPELL = 2, ROUND = 0.5 } } }
    ns.Training.NearestMaster = function() return { 0, 0, "profession", master or "Woo Ping" } end
    local env = setmetatable({
        NaowhForever = ns,
        C_Reputation = { GetFactionDataByID = function(id)
            if id == STORMWIND and reaction then return { reaction = reaction } end
        end },
    }, { __index = _G })
    env._G = env
    Load({ "NaowhForever_Training/Weapons.lua" }, env)
    return ns.Training.WeaponPrice({ 1, spell, 0, masters = { "Woo Ping" } })
end

assert(Price(SWORDS, NEUTRAL) == 1000, "Neutral pays 10 silver")
assert(Price(SWORDS, FRIENDLY) == 1000, "Friendly pays full price")
assert(Price(SWORDS, HONORED) == 900, "Honored gets 10% off")
assert(Price(SWORDS, REVERED) == 900, "Revered gets 10% off (assumed, unchecked in game)")
assert(Price(SWORDS, EXALTED) == 900, "Exalted gets 10% off (assumed, unchecked in game)")
assert(Price(SWORDS, nil) == 1000, "no standing pays full price")
assert(Price(SWORDS, EXALTED, "Nobody") == 1000, "a master without a city pays full price")
assert(Price(POLEARMS, FRIENDLY) == 10000, "Polearms costs 1 gold")
assert(Price(POLEARMS, HONORED) == 9000, "Polearms gets 10% off at Honored")

print("weapon prices: 10% from Honored, Polearms 1 gold")
