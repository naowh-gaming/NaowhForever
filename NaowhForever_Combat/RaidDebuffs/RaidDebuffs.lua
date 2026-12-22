-- RaidDebuffs.lua: the Raid Debuffs settings (ns.RaidDebuffSettings) and the module table (ns.RaidDebuffs).
local ns = _G.NaowhForever

local F = ns.FEATURES.raidDebuffs
local SPELLS = ns.RaidDebuffSpells

local PREFIX = "debuff_"
local PICKED = { sunderArmor = true, faerieFire = true, demoralizingShout = true, thunderClap = true,
    hitChance = true, healingTaken = true, curseOfRecklessness = true, curseOfElements = true,
    judgementOfLight = true, judgementOfWisdom = true, judgementOfTheCrusader = true }
local MERGED = { exposeArmor = "sunderArmor", demoralizingRoar = "demoralizingShout",
    curseOfShadow = "curseOfElements" }

local DEFAULTS = {
    enabled = F.enabled, missingOnly = F.missingOnly, growLeft = F.growLeft, perRow = #SPELLS,
    show = "raid", highlightMissing = false,
    size = 32, timer = true, count = true, warn = false, warnAt = 3, warnBlink = false,
    pos = { point = "CENTER", relPoint = "CENTER", x = 0, y = 220 },
}
for _, entry in ipairs(SPELLS) do DEFAULTS[PREFIX .. entry.key] = PICKED[entry.key] == true end

local S = ns.UI.ModuleSettings("raidDebuffs", DEFAULTS)
ns.RaidDebuffSettings = S

local RD = {
    Settings = S,
    PREFIX = PREFIX,
    PAGE = "Raid Debuffs/Settings",
}
ns.RaidDebuffs = RD

function RD.On()
    return S.Get("enabled") == true
end

function RD.Migrate()
    local db = S.DB()
    for old, key in pairs(MERGED) do
        if db[PREFIX .. old] then db[PREFIX .. key] = true end
        db[PREFIX .. old] = nil
    end
end

function RD.Picked(entry)
    return S.Get(PREFIX .. entry.key) == true
end
