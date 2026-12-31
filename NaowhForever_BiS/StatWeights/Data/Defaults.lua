-- Defaults.lua: each spec's default stat weights (ns.StatWeightDefaults), from Wowhead's stat guides and MythicSim's Forever sims.
local ns = _G.NaowhForever

local NONE = {}
local MELEE = { sta = 0.1, armor = 0.005 }
local CASTER = { spell = 1, sta = 0.05, armor = 0.005 }
local HEALER = { heal = 1, sta = 0.05, armor = 0.005 }
local TANK = { sta = 1, def = 1.5, armor = 0.06, dodge = 10, threat = 6 }

local function Spec(class, key, name, role, own)
    local weights = {}
    for stat, worth in pairs(role) do weights[stat] = worth end
    for stat, worth in pairs(own or NONE) do weights[stat] = worth end
    return { class = class, key = key, name = name, weights = weights, healer = role == HEALER }
end

ns.StatWeightDefaultsUpdated = "30 Dec 2026"

ns.StatWeightDefaults = {
    Spec("DRUID", "balance-druid", "Balance", CASTER, { int = 0.27, spi = 0.05, nature = 0.38, arcane = 0.62,
        mp5 = 0.14, shit = 11.73, scrit = 10.82, haste = 9.66, pierce = 1.98 }),
    Spec("DRUID", "feral-dps-druid", "Feral DPS", MELEE, { str = 0.87, agi = 1, ap = 0.36, dps = 8.6, hit = 7.1,
        crit = 11, haste = 2.7, exp = 6.8, arp = 0.12 }),
    Spec("DRUID", "feral-tank-druid", "Feral Tank", TANK, { str = 0.486, agi = 0.433, ap = 0.221, dps = 3.093,
        hit = 6.88, crit = 5.08, haste = 3.58, exp = 17.76, arp = 0.083, def = 0.876, dodge = 1.28, armor = 0.174,
        threat = 5 }),
    Spec("DRUID", "restoration-druid", "Restoration", HEALER, { int = 0.8, spi = 1.2, mp5 = 1, scrit = 6.5,
        haste = 8.4 }),
    Spec("HUNTER", "beast-mastery-hunter", "Beast Mastery", MELEE, { agi = 1, int = 0.37, spi = 0.05, ap = 0.09,
        rap = 0.34, dps = 3.1, mp5 = 0.01, hit = 6.5, crit = 12.2, haste = 6, exp = 4.5, arp = 0.13 }),
    Spec("HUNTER", "marksmanship-hunter", "Marksmanship", MELEE, { str = 0.11, agi = 1, int = 0.58, spi = 0.05,
        ap = 0.1, rap = 0.3, dps = 3.6, mp5 = 0.21, hit = 11.1, crit = 11.8, haste = 3.8, exp = 3.1, arp = 0.13 }),
    Spec("HUNTER", "survival-hunter", "Survival", MELEE, { str = 0.17, agi = 1, int = 0.67, ap = 0.16, rap = 0.2,
        dps = 3.2, mp5 = 0.39, hit = 10.5, crit = 10.8, haste = 4.1, exp = 6.2, arp = 0.13 }),
    Spec("MAGE", "arcane-mage", "Arcane", CASTER, { int = 1, spi = 0.3, fire = 0.43, arcane = 0.57, mp5 = 0.42,
        shit = 18.8, scrit = 9.9, haste = 6.4, pierce = 0.8 }),
    Spec("MAGE", "fire-mage", "Fire", CASTER, { int = 0.35, spi = 0.02, fire = 0.86, arcane = 0.14, mp5 = 0.04,
        shit = 14.7, scrit = 11.2, haste = 8.4, pierce = 0.8 }),
    Spec("MAGE", "frost-mage", "Frost", CASTER, { int = 0.16, spi = 0.01, frost = 1, mp5 = 0.02, shit = 16.8,
        scrit = 8.3, haste = 12.4, pierce = 0.8 }),
    Spec("PALADIN", "holy-paladin", "Holy", HEALER, { int = 1, spi = 0.4, mp5 = 1, scrit = 11.6, haste = 9.3 }),
    Spec("PALADIN", "protection-paladin", "Protection", TANK, { str = 0.45, agi = 0.33, int = 0.01, ap = 0.2, dps = 3,
        spell = 0.79, holy = 0.45, mp5 = 0.6, hit = 10.2, shit = 3.8, crit = 7.2, scrit = 0.8, haste = 3.2, exp = 15.5,
        arp = 0.03, block = 2.7 }),
    Spec("PALADIN", "retribution-paladin", "Retribution", MELEE, { str = 1, agi = 1.15, int = 0.97, ap = 0.42, dps = 8,
        spell = 1.3, holy = 0.25, mp5 = 0.3, hit = 12, shit = 2, crit = 20.5, haste = 15.3, exp = 23.8, arp = 0.12,
        pierce = 0.2 }),
    Spec("PRIEST", "discipline-priest", "Discipline", HEALER, { int = 1, spi = 0.75, spell = 0.08, mp5 = 2,
        scrit = 7.3, haste = 10.9 }),
    Spec("PRIEST", "holy-priest", "Holy", HEALER, { int = 1, spi = 0.9, mp5 = 1, scrit = 6.4, haste = 11.6 }),
    Spec("PRIEST", "shadow-priest", "Shadow", CASTER, { int = 0.28, shadow = 1, shit = 12.1, scrit = 13.9,
        haste = 6.8, pierce = 0.5 }),
    Spec("ROGUE", "assassination-rogue", "Assassination", MELEE, { str = 0.57, agi = 1, ap = 0.52, dps = 7.5, hit = 7.6,
        crit = 11.3, haste = 7.6, exp = 13.6, arp = 0.2 }),
    Spec("ROGUE", "combat-rogue", "Combat", MELEE, { str = 0.58, agi = 1, ap = 0.53, dps = 7.2, hit = 8.5, crit = 10.9,
        haste = 7.3, exp = 12.3, arp = 0.19 }),
    Spec("ROGUE", "subtlety-rogue", "Subtlety", MELEE, { str = 0.62, agi = 1, ap = 0.56, dps = 5.3, hit = 7.2,
        crit = 10.1, haste = 8.8, exp = 10.8, arp = 0.13 }),
    Spec("SHAMAN", "elemental-shaman", "Elemental", CASTER, { int = 0.2, spi = 0.1, fire = 0.25, frost = 0.1,
        nature = 0.88, shit = 14.5, scrit = 10.3, haste = 15.1, pierce = 2 }),
    Spec("SHAMAN", "enhancement-shaman", "Enhancement", MELEE, { str = 1, agi = 1, int = 0.92, ap = 0.45, dps = 8,
        spell = 0.73, nature = 0.33, mp5 = 0.3, hit = 21.7, shit = 12.4, crit = 17.7, scrit = 7.1, haste = 11.2,
        exp = 21.7, arp = 0.22, pierce = 0.7 }),
    Spec("SHAMAN", "restoration-shaman", "Restoration", HEALER, { int = 1, spi = 0.9, mp5 = 1, scrit = 18.9,
        haste = 10.9 }),
    Spec("WARLOCK", "affliction-warlock", "Affliction", CASTER, { sta = 0.1, int = 0.25, spi = 0.24,
        shadow = 0.99, shit = 8, scrit = 10.2, haste = 7.9, pierce = 0.24 }),
    Spec("WARLOCK", "demonology-warlock", "Demonology", CASTER, { sta = 0.1, int = 0.23, spi = 0.22, fire = 0.2,
        shadow = 0.9, mp5 = 0.28, shit = 12.2, scrit = 8, haste = 3.4, pierce = 1.1 }),
    Spec("WARLOCK", "destruction-warlock", "Destruction", CASTER, { sta = 0.1, int = 0.37, spi = 0.3, fire = 0.67,
        shadow = 0.33, mp5 = 0.24, shit = 11.8, scrit = 10.2, haste = 7, pierce = 2 }),
    Spec("WARRIOR", "arms-warrior", "Arms", MELEE, { str = 1, agi = 0.84, ap = 0.45, dps = 8, hit = 11.2, crit = 15.1,
        haste = 8.3, exp = 10.4, arp = 0.2 }),
    Spec("WARRIOR", "fury-warrior", "Fury", MELEE, { str = 1, agi = 0.74, ap = 0.45, dps = 7.5, hit = 13.3, crit = 14,
        haste = 8.8, exp = 13.6, arp = 0.2 }),
    Spec("WARRIOR", "protection-warrior", "Protection", TANK, { str = 0.65, agi = 0.33, ap = 0.28, dps = 4, hit = 8,
        crit = 7.2, haste = 3.5, exp = 22.6, arp = 0.13, bv = 0.52, block = 4 }),
}
