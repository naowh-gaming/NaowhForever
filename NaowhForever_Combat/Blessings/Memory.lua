-- Memory.lua: the blessings seen before combat and those you cast since, where the game hides auras (combat, battlegrounds).
local ns = _G.NaowhForever

local B = ns.Blessings
local Secret = B.Secret
local BY_KEY, FAMILY, GREATER = B.BY_KEY, B.FAMILY, B.GREATER

local BLESSING_TIME = 3600
local CAST_WINDOW = 5
local CLAIM_WINDOW = 0.4
local HIDING = { pvp = true, arena = true }

local seen = {}
local before = {}
local pending, clicked, last, sentAt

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

local function Noting()
    return B.HiddenAuras() or InCombatLockdown()
end

local function Member(unit)
    for _, member in ipairs(B.Roster()) do
        local same = UnitIsUnit(unit, member.unit)
        if not Secret(same) and same then return member end
    end
end

local function Named(name)
    local roster, short = B.Roster(), Ambiguate(name, "none")
    for _, wanted in ipairs({ name, short }) do
        for _, member in ipairs(roster) do
            for _, candidate in ipairs(member.candidates) do
                if candidate == wanted then return member end
            end
        end
    end
end

local function Cast(member, spell)
    return { member = member, spell = spell, at = GetTime() }
end

local function Same(cast, member, spell)
    return cast and cast.member == member and cast.spell == spell and GetTime() - cast.at <= CLAIM_WINDOW
end

-- A click marks its target; the cast it starts is the next one sent, in the same frame or within the spell
-- queue window after it. That cast counts once the next of your blessings lands. While spell casts are
-- restricted the cast events are secret, so whatever lands next is taken to be it; blessings are instant and on
-- the global cooldown, so nothing sent later lands first. Buttons call this on press and release, and only one
-- of the two casts, so a repeat of the same click is ignored.
function B.NoteCast(unit, spell)
    if not (unit and spell and FAMILY[spell] and Noting()) then return end
    local member = Member(unit)
    if not member then return end
    if sentAt == GetTime() then
        pending, clicked = Cast(member, spell), nil
        last = pending
    elseif not Same(last, member, spell) then
        clicked = Cast(member, spell)
        last = clicked
    end
end

-- Readable sends carry the spell and the target's name, so a blessing from an action bar or macro counts too.
function B.CastSent(spell, target)
    local now = GetTime()
    sentAt = now
    local click = clicked
    clicked = nil
    local named = spell and FAMILY[spell] and target and Noting() and Named(target)
    if click and now - click.at <= CLAIM_WINDOW and (spell == nil or FAMILY[spell] == FAMILY[click.spell]) then
        click.spell = spell or click.spell
        click.member = named or click.member
        pending = click
        return
    end
    pending = named and Cast(named, spell) or nil
end

-- No spell: the payload was secret.
function B.CastDone(spell)
    local cast = pending
    if not cast or GetTime() - cast.at >= CAST_WINDOW then return end
    if spell and FAMILY[spell] ~= FAMILY[cast.spell] then return end
    pending = nil
    spell = spell or cast.spell
    local key = FAMILY[spell]
    local target = cast.member
    local ends = GetTime() + Lasts(key)
    for _, member in ipairs(B.Roster()) do
        if member.guid == target.guid or (GREATER[spell] and member.class == target.class) then
            seen[member.guid] = seen[member.guid] or {}
            seen[member.guid][key] = ends
        end
    end
    return true
end

function B.ForgetCasts()
    pending, clicked, last, sentAt = nil, nil, nil, nil
    wipe(seen)
    wipe(before)
end
