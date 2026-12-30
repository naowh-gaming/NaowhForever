-- Sharing.lua: a spec's weights as a line to share, and back, a simulator's export, and Pawn's scales (SW.Export, SW.Import, SW.ExportPawn, SW.UsePawnScale).
local ns = _G.NaowhForever

local SW = ns.StatWeights

local PREFIX = "NFSW1"
local LINE_PATTERN = "^%s*" .. PREFIX .. ":([%w%-]+):([%w=.,%-]*)%s*$"
local PART_PATTERN = "^(%w+)=([%d.]+)$"
local SIM_STRING = '^%s*%(%s*%a+%s*:%s*v1%s*:%s*"([^"]*)"%s*:%s*(.-)%s*%)%s*$'
local SIM_PART = "^%s*(%w+)%s*=%s*(%S-)%s*$"
local WEIGHT = "%s=%g"
local MAX_WORTH = SW.MAX_WORTH
local MAX_NAME = 40
local CLASS_KEY, RANGED_DPS = "class", "rangeddps"
local HUNTER = "HUNTER"
local EMPTY = {}
local PAWN_ADDON = "Pawn"
local PAWN_TAG = '( Pawn: v1: "%s": Class=%s%s )'
local PAWN_PART = ", %s=%s"
local PAWN_PLACES = "%.3f"
local PAWN_PROFILE = "Pawn: %s"
local PAWN_RANGED_DPS = "RangedDps"
local PAWN_STATS = {
    str = "Strength", agi = "Agility", sta = "Stamina", int = "Intellect", spi = "Spirit", ap = "Ap", rap = "Rap",
    dps = "MeleeDps", hit = "HitRating", crit = "CritRating", haste = "HasteRating", exp = "ExpertiseRating",
    arp = "ArmorPenetration", spell = "SpellDamage", heal = "Healing", mp5 = "Mp5", fire = "FireSpellDamage",
    frost = "FrostSpellDamage",
    shadow = "ShadowSpellDamage", nature = "NatureSpellDamage", arcane = "ArcaneSpellDamage",
    holy = "HolySpellDamage", def = "DefenseRating", dodge = "DodgeRating", block = "BlockRating",
    bv = "BlockValue", armor = "Armor", pierce = "SpellPenetration",
}
local TEXT_PICK_SPEC = ns.L("Pick your spec first.")
local TEXT_OTHER_CLASS = ns.L("Those weights are for a %s.")
local TEXT_NO_STAT = ns.L("Those weights name no stat it can read.")
local TEXT_SIM_IMPORTED = ns.L("%s imported for %s.")
local TEXT_THE_WEIGHTS = ns.L("The weights")
local TEXT_NOT_A_LINE = ns.L("That is not a Naowh stat weights line, nor a simulator's export.")
local TEXT_BAD_WEIGHT = ns.L("That line has a weight it cannot read: %s.")
local TEXT_IMPORTED = ns.L("Weights for %s imported.")
local TEXT_PAWN_IMPORTED = ns.L("%s is now a %s profile.")
local SIM_KEYS = {
    strength = "str", agility = "agi", stamina = "sta", intellect = "int", spirit = "spi",
    ap = "ap", rap = "rap", dps = "dps", meleedps = "dps", mainhanddps = "dps", onehanddps = "dps",
    twohanddps = "dps", hitrating = "hit", spellhitrating = "shit", critrating = "crit",
    spellcritrating = "scrit", hasterating = "haste", spellhasterating = "haste", spelldamage = "spell",
    spellpower = "spell", healing = "heal", mp5 = "mp5", armor = "armor", defenserating = "def",
    dodgerating = "dodge", blockrating = "block", firespelldamage = "fire", frostspelldamage = "frost",
    shadowspelldamage = "shadow", naturespelldamage = "nature", arcanespelldamage = "arcane",
    holyspelldamage = "holy", spellhaste = "haste", expertiserating = "exp", armorpenetrationrating = "arp",
    armorpenetration = "arp", blockvalue = "bv", spellpen = "pierce", spellpenetration = "pierce",
}
local PER_POINT_MARK = "spellhaste"
local PER_POINT_RATINGS = {
    critrating = "ITEM_MOD_CRIT_RATING_SHORT", spellcritrating = "ITEM_MOD_CRIT_SPELL_RATING_SHORT",
    hitrating = "ITEM_MOD_HIT_RATING_SHORT", spellhitrating = "ITEM_MOD_HIT_SPELL_RATING_SHORT",
}
local MELEE_DPS = { meleedps = true, mainhanddps = true, onehanddps = true, twohanddps = true }
local SPELL_STATS = { crit = "scrit", hit = "shit" }

local function Caster(spec)
    return (spec.weights.scrit or 0) > (spec.weights.crit or 0)
end

local function SimStat(stat, class, caster)
    if stat == RANGED_DPS then return class == HUNTER and "dps" end
    if class == HUNTER and MELEE_DPS[stat] then return nil end
    local mine = SIM_KEYS[stat]
    return caster and SPELL_STATS[mine] or mine
end

local function PerPoint(body)
    for part in body:gmatch("[^,]+") do
        local stat = part:match(SIM_PART)
        if stat and stat:lower() == PER_POINT_MARK then return true end
    end
    return false
end

local function ReadSim(body, class, caster, read)
    local count = 0
    local perPoint = PerPoint(body)
    for part in body:gmatch("[^,]+") do
        local stat, value = part:match(SIM_PART)
        stat = stat and stat:lower()
        if stat == CLASS_KEY then
            if value:upper():gsub("%s", "") ~= class then
                return nil, TEXT_OTHER_CLASS:format(ns.Shared.Decode.Text(value, MAX_NAME))
            end
        else
            local mine = SimStat(stat, class, caster)
            local worth = tonumber(value)
            local rating = perPoint and PER_POINT_RATINGS[stat]
            if worth and rating then worth = worth * SW.PER_PERCENT[rating] end
            if mine and worth and worth > 0 and worth < MAX_WORTH then
                read[mine] = (read[mine] or 0) + worth
                count = count + 1
            end
        end
    end
    return count
end

local function SetAll(key, read)
    for _, stat in ipairs(SW.STATS) do SW.Set(key, stat[1], read[stat[1]] or 0) end
end

local function ImportSim(name, body, key)
    local spec = SW.Spec(key)
    if not spec then return false, TEXT_PICK_SPEC end
    local class = SW.Class()
    local read = {}
    local count, err = ReadSim(body, class, Caster(spec), read)
    if not count then return false, err end
    if count == 0 then return false, TEXT_NO_STAT end
    SetAll(key, read)
    name = ns.Shared.Decode.Text(name, MAX_NAME)
    return true, TEXT_SIM_IMPORTED:format(name ~= "" and name or TEXT_THE_WEIGHTS, spec.name)
end

local function PawnNumber(worth)
    return (PAWN_PLACES:format(worth):gsub("%.?0+$", ""))
end

local function PawnStat(stat, class)
    if stat == "dps" and class == HUNTER then return PAWN_RANGED_DPS end
    return PAWN_STATS[stat]
end

local function ReadLine(body)
    local read = {}
    for part in body:gmatch("[^,]+") do
        local stat, worth = part:match(PART_PATTERN)
        worth = tonumber(worth)
        if not (SW.IsStat(stat) and worth and worth < MAX_WORTH) then return nil, TEXT_BAD_WEIGHT:format(part) end
        read[stat] = worth
    end
    return read
end

function SW.Export(key)
    local weights = key and SW.Own(key)
    if not weights then return "" end
    local parts = {}
    for _, stat in ipairs(SW.STATS) do
        if SW.Changed(key, stat[1]) then parts[#parts + 1] = WEIGHT:format(stat[1], weights[stat[1]] or 0) end
    end
    return PREFIX .. ":" .. key .. ":" .. table.concat(parts, ",")
end

function SW.Import(text, key)
    local name, simBody = (text or ""):match(SIM_STRING)
    if simBody then return ImportSim(name, simBody, key) end
    local lineKey, body = (text or ""):match(LINE_PATTERN)
    local spec = lineKey and SW.Spec(lineKey)
    if not spec then return false, TEXT_NOT_A_LINE end
    local read, err = ReadLine(body)
    if not read then return false, err end
    SW.Reset(lineKey)
    for stat, worth in pairs(read) do SW.Set(lineKey, stat, worth) end
    return true, TEXT_IMPORTED:format(spec.name)
end

function SW.ExportPawn(key)
    local spec = SW.Spec(key)
    if not spec then return "" end
    local weights = SW.For(key)
    local parts = {}
    for _, stat in ipairs(SW.STATS) do
        local pawn = PawnStat(stat[1], spec.class)
        local worth = pawn and PawnNumber((weights[stat[1]] or 0) + (weights[SPELL_STATS[stat[1]]] or 0))
        if worth and worth ~= "0" then parts[#parts + 1] = PAWN_PART:format(pawn, worth) end
    end
    local name = (SW.Profile(key) or spec.name):gsub('"', "")
    return PAWN_TAG:format(name, spec.class:sub(1, 1) .. spec.class:sub(2):lower(), table.concat(parts))
end

function SW.PawnScales()
    local ready = _G.PawnIsReady
    if not (C_AddOns.IsAddOnLoaded(PAWN_ADDON) and ready and ready()) then return nil end
    local scales = {}
    for _, scale in ipairs(_G.PawnGetAllScalesEx()) do
        if scale.IsVisible then scales[#scales + 1] = scale end
    end
    return scales
end

function SW.UsePawnScale(scale, key)
    local spec = SW.Spec(key)
    if not spec then return false, TEXT_PICK_SPEC end
    local read, count = {}, 0
    for stat, worth in pairs(_G.PawnGetAllStatValues(scale.Name) or EMPTY) do
        local mine = type(stat) == "string" and type(worth) == "number" and SimStat(stat:lower(), spec.class, Caster(spec))
        if mine and worth > 0 and worth < MAX_WORTH then
            read[mine] = (read[mine] or 0) + worth
            count = count + 1
        end
    end
    if count == 0 then return false, TEXT_NO_STAT end
    local name = PAWN_PROFILE:format(ns.Shared.Decode.Text(scale.LocalizedName or scale.Name, MAX_NAME))
    if SW.HasProfile(key, name) then SW.UseProfile(key, name) else SW.NewProfile(key, name) end
    SetAll(key, read)
    return true, TEXT_PAWN_IMPORTED:format(name, spec.name)
end
