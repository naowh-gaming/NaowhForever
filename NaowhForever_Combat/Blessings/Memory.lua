-- Memory.lua: the blessings seen before combat and those you cast since, where the game hides auras (combat, battlegrounds).
local ns = _G.NaowhForever

local B = ns.Blessings
local Secret = B.Secret
local BY_KEY, FAMILY, GREATER = B.BY_KEY, B.FAMILY, B.GREATER

local BLESSING_TIME = 3600
local CAST_WINDOW = 5
local HIDING = { pvp = true, arena = true }

local seen = {}
local before = {}
local casts = {}
local sent

function B.HiddenAuras()
    local _, kind = IsInInstance()
    return HIDING[kind] == true
end

local function Forget(guid)
    seen[guid] = nil
    local known = before[guid]
    if known then for key in pairs(known) do known[key] = false end end
end

local function Lasts(key)
    return BY_KEY[key].blessing and BLESSING_TIME or math.huge
end

function B.Remembered(unit, key)
    local guid = UnitGUID(unit)
    local known = guid and not Secret(guid)
    local mine = known and seen[guid]
    local ends = mine and mine[key]
    if not ends and not B.HiddenAuras() then
        ends = known and before[guid] and before[guid][key]
        if ends == nil then return nil end
    end
    if not ends then return false end
    local dead = UnitIsDeadOrGhost(unit)
    if not Secret(dead) and dead then
        Forget(guid)
        return false
    end
    local left = ends - GetTime()
    if left <= 0 then
        if mine then mine[key] = nil end
        return false
    end
    return true, left ~= math.huge and left or nil
end

function B.NoteState(guid, key, has, left)
    before[guid] = before[guid] or {}
    before[guid][key] = has and (left and GetTime() + left or math.huge) or false
    if seen[guid] then seen[guid][key] = nil end
end

function B.ForgetIfDead(unit)
    if not (next(seen) or next(before)) then return end
    local guid = UnitGUID(unit)
    if not guid or Secret(guid) or not (seen[guid] or before[guid]) then return end
    local dead = UnitIsDeadOrGhost(unit)
    if not Secret(dead) and dead then Forget(guid) end
end

-- UNIT_SPELLCAST_SENT is synchronous, so a cast the click started has been sent by its PostClick.
function B.CastSent(castGUID, spell)
    sent = { guid = castGUID, spell = spell, at = GetTime() }
end

function B.NoteCast(unit, spell)
    local cast = sent
    sent = nil
    if not (unit and spell and cast and cast.spell == spell and cast.at == GetTime() and (B.HiddenAuras() or InCombatLockdown())) then
        return
    end
    local key = FAMILY[spell]
    if not key then return end
    local roster = B.Roster()
    local target
    for _, member in ipairs(roster) do
        local same = UnitIsUnit(unit, member.unit)
        if not Secret(same) and same then target = member break end
    end
    if not target then return end
    local guids = {}
    for _, member in ipairs(roster) do
        if member.guid == target.guid or (GREATER[spell] and member.class == target.class) then
            guids[#guids + 1] = member.guid
        end
    end
    for id, old in pairs(casts) do
        if GetTime() - old.at >= CAST_WINDOW then casts[id] = nil end
    end
    casts[cast.guid] = { key = key, guids = guids, at = GetTime() }
end

function B.CastDone(castGUID)
    local cast = casts[castGUID]
    if not cast then return end
    casts[castGUID] = nil
    if GetTime() - cast.at >= CAST_WINDOW then return end
    local ends = GetTime() + Lasts(cast.key)
    for _, guid in ipairs(cast.guids) do
        seen[guid] = seen[guid] or {}
        seen[guid][cast.key] = ends
    end
end

function B.ForgetCasts()
    sent = nil
    wipe(casts)
    wipe(seen)
    wipe(before)
end
