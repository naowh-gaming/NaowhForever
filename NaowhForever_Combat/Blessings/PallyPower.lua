-- PallyPower.lua: the plans of the group's paladins running PallyPower, read from its addon messages, and yours sent to them.
local ns = _G.NaowhForever

local B = ns.Blessings
local others = B.others

local PREFIX = "PLPWR"
local ADDON = "PallyPower"
local ASK = "REQ"
local UNKNOWN = "n"
local FREE = "FREEASSIGN YES"
local CLEAR, CLEAR_SKIP = "CLEAR", "CLEAR SKIP"
local CHANGES = { ASSIGN = true, PASSIGN = true, MASSIGN = true, AASSIGN = true, CLEAR = true }
local CLASSES = { "WARRIOR", "ROGUE", "PRIEST", "DRUID", "PALADIN", "HUNTER", "MAGE", "WARLOCK", "SHAMAN" }
local BLESSINGS = { "wisdom", "might", "kings" }
local AURAS = { "devotion", "retribution", "concentration", "shadow", "frost", "fire", "sanctity" }
local BLESSING_SLOTS = 6
local NOT_LEARNED = "nn"
local NO_TALENT = "0"
local NONE = 0
local STATUS = "FREEASSIGN %s | SYMCOUNT %d | COOLDOWNS%s%s"
local YES, NO = "YES", "NO"
local COOLDOWN_UNKNOWN = ":n:n"
local MAX_COOLDOWN = 7200

local CLASS_INDEX, BLESSING_INDEX, AURA_INDEX = {}, {}, {}
for i, class in ipairs(CLASSES) do CLASS_INDEX[class] = i end
for i, key in ipairs(BLESSINGS) do BLESSING_INDEX[key] = i end
for i, key in ipairs(AURAS) do AURA_INDEX[key] = i end

local asked = {}

local function Sharing()
    return B.PallyPowerSync() and B.IsPaladin() and not C_AddOns.IsAddOnLoaded(ADDON)
end

local function Plan(who)
    local plan = others[who]
    if plan then return plan.pallyPower and plan or nil end
    plan = { classes = {}, known = {}, players = {}, choices = 0, pallyPower = true }
    others[who] = plan
    return plan
end

local function Known(plan, keys, ranks)
    for i, key in ipairs(keys) do
        local rank = ranks:sub(2 * i - 1, 2 * i - 1)
        plan.known[key] = rank ~= "" and rank ~= UNKNOWN or nil
    end
end

local function Knows(plan, key)
    if plan.known then return plan.known[key] end
    return B.Learned(B.BY_KEY[key]) ~= nil
end

local function Pick(plan, keys, index)
    local key = keys[tonumber(index)]
    return key and Knows(plan, key) and key or nil
end

local function Classes(plan, given)
    plan.classes = {}
    for i, class in ipairs(CLASSES) do
        plan.classes[class] = Pick(plan, BLESSINGS, given:sub(i, i))
    end
end

local function Ends(left)
    left = tonumber(left)
    return left and left >= 0 and left <= MAX_COOLDOWN and GetTime() + left or nil
end

local function OnStatus(plan, msg, symbols)
    local loh, di = msg:match("COOLDOWNS:[^:]*:([^:]*):[^:]*:([^:]*)$")
    plan.free = msg:find(FREE, 1, true) == 1 or nil
    plan.status = { symbols = math.min(tonumber(symbols), B.MAX_SYMBOLS), loh = Ends(loh), di = Ends(di) }
end

local function Target(name, from)
    local member = B.Sender(name)
    if not member then return end
    if member.guid == UnitGUID("player") then
        if Sharing() and (B.CanAssign(from.unit) or B.Store().free) then return B.Store() end
        return
    end
    local plan = others[member.who]
    if plan and plan.pallyPower and (member.guid == from.guid or B.CanAssign(from.unit) or plan.free) then
        return plan
    end
end

local function OnClear(from, auras)
    local lead = B.CanAssign(from.unit)
    for _, plan in pairs(others) do
        if plan.pallyPower and (lead or plan.free) then
            plan.classes = {}
            if auras then plan.aura = nil end
        end
    end
    if not (Sharing() and (lead or B.Store().free)) then return end
    local store = B.Store()
    store.classes, store.players = {}, {}
    if auras then store.aura = nil end
    return store
end

local function OnChange(msg, from)
    if msg == CLEAR or msg == CLEAR_SKIP then return OnClear(from, msg == CLEAR) end
    local name, class, index = msg:match("^ASSIGN (.+) (%d+) (%d+)$")
    if name then
        local plan, column = Target(name, from), CLASSES[tonumber(class)]
        if not (plan and column) then return end
        plan.classes[column] = Pick(plan, BLESSINGS, index)
        return plan
    end
    local given
    name, given = msg:match("^PASSIGN (.+)@([%dn]*)$")
    if name then
        local plan = Target(name, from)
        if plan then Classes(plan, given) end
        return plan
    end
    name, index = msg:match("^MASSIGN (.+) (%d+)$")
    if name then
        local plan = Target(name, from)
        if not plan then return end
        local key = Pick(plan, BLESSINGS, index)
        for _, column in ipairs(CLASSES) do plan.classes[column] = key end
        return plan
    end
    name, index = msg:match("^AASSIGN (.+) (%d+)$")
    local plan = name and Target(name, from)
    if plan then plan.aura = Pick(plan, AURAS, index) end
    return plan
end

local function Rank(entry)
    for i = #entry.ranks, 1, -1 do
        if C_SpellBook.IsSpellKnown(entry.ranks[i]) then return i end
    end
    if entry.greater and B.HighestKnown(entry.greater) then return 1 end
end

local function Ranks(keys, slots)
    local out = {}
    for i = 1, slots do
        local rank = keys[i] and Rank(B.BY_KEY[keys[i]])
        out[i] = rank and ("%x"):format(rank) .. NO_TALENT or NOT_LEARNED
    end
    return table.concat(out)
end

local function Digits(classes)
    local out = {}
    for i, class in ipairs(CLASSES) do out[i] = BLESSING_INDEX[classes[class]] or UNKNOWN end
    return table.concat(out)
end

local function Cooldown(left)
    if left < 0 then return COOLDOWN_UNKNOWN end
    return (":%d:%d"):format(left, left)
end

function B.OnPallyPower(msg, sender)
    local ask = msg == ASK
    local ranks, given = msg:match("^SELF ([%xn]*)@([%dn]*)$")
    local auraRanks, aura = msg:match("^ASELF ([%xn]*)@([%dn]*)$")
    local symbols = msg:match("SYMCOUNT (%d+)")
    local change = CHANGES[msg:match("^%u+")]
    if not (ask or ranks or auraRanks or symbols or change) then return end
    local from = B.Sender(sender)
    if not from or from.guid == UnitGUID("player") then return end
    if ask then
        if Sharing() then B.BroadcastSoon() end
        return
    end
    if change then
        local plan = OnChange(msg, from)
        if plan and not plan.pallyPower then
            B.BroadcastSoon()
            B.Changed()
        end
        return B.RefreshPage()
    end
    if from.class ~= "PALADIN" then return end
    local plan = ranks and Plan(from.who) or others[from.who]
    if not (plan and plan.pallyPower) then return end
    if ranks then
        plan.name = Ambiguate(sender, "none")
        Known(plan, BLESSINGS, ranks)
        Classes(plan, given)
    elseif auraRanks then
        Known(plan, AURAS, auraRanks)
        plan.aura = Pick(plan, AURAS, aura)
    else
        OnStatus(plan, msg, symbols)
    end
    B.RefreshPage()
end

function B.AskPallyPower()
    local channel = B.Channel()
    if not channel or InCombatLockdown() then return end
    local me, ask = UnitGUID("player"), false
    for _, member in ipairs(B.Roster()) do
        if member.class == "PALADIN" and member.guid ~= me and not others[member.who] and not asked[member.guid] then
            asked[member.guid] = true
            ask = true
        end
    end
    if ask then C_ChatInfo.SendAddonMessage(PREFIX, ASK, channel) end
end

function B.AskPallyPowerAgain()
    asked = {}
end

function B.PallyPowerSync()
    return B.Settings.Get("blessPallyPower")
end

function B.SharePallyPower()
    if not Sharing() then return end
    local store = B.Store()
    local symbols, loh, di = B.OwnStatus()
    B.Send("SELF " .. Ranks(BLESSINGS, BLESSING_SLOTS) .. "@" .. Digits(store.classes), nil, PREFIX)
    B.Send("ASELF " .. Ranks(AURAS, #AURAS) .. "@" .. (AURA_INDEX[store.aura] or NONE), nil, PREFIX)
    B.Send(STATUS:format(store.free and YES or NO, symbols, Cooldown(loh), Cooldown(di)), nil, PREFIX)
end

function B.AssignPallyPower(plan, column, key)
    if column == B.AURA_COLUMN then
        local msg = ("AASSIGN %s %d"):format(plan.name, AURA_INDEX[key] or NONE)
        return B.Send(msg, "AASSIGN " .. plan.name, PREFIX)
    end
    local msg = ("ASSIGN %s %d %d"):format(plan.name, CLASS_INDEX[column], BLESSING_INDEX[key] or NONE)
    B.Send(msg, "ASSIGN " .. plan.name .. " " .. column, PREFIX)
end

B.PALLYPOWER_PREFIX = PREFIX
