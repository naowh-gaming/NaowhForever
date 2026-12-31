-- Conjured.lua: stock, creation costs and the checks for placing one conjured stack into an open trade.
local ns = _G.NaowhForever

local A = ns.AuraBuffs
local S = A.Settings
local C = {}
A.Conjured = C

local SHARD, SLOTS, ENCHANT = 6265, 6, 7
local TRADE_RANGE = 2
local NO_MANA = { WARRIOR = true, ROGUE = true }
local _, class = UnitClass("player")
local water = { key = "water", name = ns.L("Water"), icon = 132794, quota = "conjuredWater",
    spells = { 468766, 10140, 10139, 10138, 6127, 5506, 5505, 5504 },
    items = { 8079, 8078, 8077, 3772, 2136, 2288, 5350 } }
local food = { key = "food", name = ns.L("Food"), icon = 133971, quota = "conjuredFood",
    spells = { 28612, 10145, 10144, 6129, 990, 597, 587 },
    items = { 22895, 8076, 8075, 1487, 1114, 1113, 5349 } }
local stone = { key = "stone", name = ns.L("Healthstone"), icon = 135230,
    spells = { 11730, 11729, 5699, 6202, 6201 }, items = ns.HEALTHSTONES }
C.types = class == "WARLOCK" and { stone } or class == "MAGE" and { water, food } or {}
C.mage = class == "MAGE"
C.stone = stone
C.slots = SLOTS

local items = {}
for _, kind in ipairs(C.types) do
    for rank, id in ipairs(kind.items) do
        items[id] = kind
        kind[id] = rank
    end
end

local REVIEW = ns.L("Check the trade window")
local GROUP = ns.L("Trade with a group member")
local MANUAL = ns.L("Drag the item manually")
local WAIT = ns.L("Waiting for the trade window")
local CURSOR = ns.L("Clear your cursor first")
local FULL = ns.L("Trade window full")
local ACCEPTED = ns.L("Trade already accepted")
local CHANGED = ns.L("Offer changed. Review it first.")
local TARGET = ns.L("Target a group member first")
local RANGE = ns.L("Move closer to trade")
local secret = issecretvalue

function C.On()
    return #C.types > 0 and A.Enabled() and S.Get("conjured")
end

function C.Selected(kind)
    local pick = S.Get("conjuredItems")
    return kind == stone or pick == "both" or pick == kind.key
end

function C.Limit(kind)
    return kind.quota and math.max(1, math.min(SLOTS, S.Get(kind.quota))) or 1
end

local function Known(kind)
    for _, id in ipairs(kind.spells) do
        if C_SpellBook.IsSpellKnown(id) then return id end
    end
end

local function Allowed(kind, id)
    return kind and C.Selected(kind) and not ns.ItemLocked(id) and not A.Buffs.DisplayOnly(id, kind.spell)
end

local function Complete(kind, id, count)
    if kind == stone then return count == 1 end
    local max = C_Item.GetItemMaxStackSizeByID(id)
    return max and max > 0 and count == max
end

function C.Scan()
    for _, kind in ipairs(C.types) do
        kind.spell = Known(kind)
        kind.count, kind.full, kind.bag, kind.slot, kind.id = 0, 0, nil, nil, nil
        kind.blocked, kind.rank = false, nil
    end
    for bag = BACKPACK_CONTAINER, NUM_TOTAL_EQUIPPED_BAG_SLOTS do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            local id = info and info.itemID
            local kind = id and items[id]
            if kind and C.Selected(kind) then
                kind.count = kind.count + info.stackCount
                if not Allowed(kind, id) or info.isBound then
                    kind.blocked = true
                elseif not info.isLocked and Complete(kind, id, info.stackCount) then
                    kind.full = kind.full + 1
                    if not kind.rank or kind[id] < kind.rank then
                        kind.rank, kind.bag, kind.slot, kind.id = kind[id], bag, slot, id
                    end
                end
            end
        end
    end
    if class == "WARLOCK" then stone.shards = C_Item.GetItemCount(SHARD) end
end

function C.CanMake(kind)
    if not kind.spell then return false, ns.L("Not learned") end
    if A.Buffs.DisplayOnly(nil, kind.spell) then return false, ns.L("Display only") end
    if kind == stone and (stone.shards == 0 or stone.shards < S.Get("conjuredShards")) then
        return false, ns.L("Low shards")
    end
    local usable, mana = C_Spell.IsSpellUsable(kind.spell)
    if secret(usable) or secret(mana) then return false, ns.L("Unavailable") end
    if not usable then return false, mana and ns.L("Low mana") or ns.L("Unavailable") end
    return true
end

local partner, pending, accepted, manual
local function Member(unit)
    local id = UnitGUID(unit)
    if secret(id) or not id then return end
    local party, raid = UnitInParty(unit), UnitInRaid(unit)
    if secret(party) or secret(raid) then return end
    if party or raid then return id end
end

local function AutoStacks(kind)
    if not S.Get("conjuredAuto") or not C.Selected(kind) then return 0 end
    if kind == water then
        local _, theirs = UnitClass("npc")
        if not secret(theirs) and NO_MANA[theirs] then return 0 end
    end
    return C.Limit(kind)
end

function C.Begin()
    C.trading, partner, pending, accepted, manual = true, Member("npc"), nil, false, false
    for _, kind in ipairs(C.types) do kind.auto, kind.seen = AutoStacks(kind), 0 end
end

function C.End()
    C.trading, partner, pending, accepted, manual = false, nil, nil, false, false
end

function C.Accepted(player, target)
    accepted = secret(player) or secret(target) or player == 1 or target == 1 or player == true or target == true
end

local function EmptyMoney()
    local own, theirs = GetPlayerTradeMoney(), GetTargetTradeMoney()
    return not secret(own) and not secret(theirs) and own == 0 and theirs == 0
end

local function ReadOffer()
    if not C.trading or not TradeFrame then return REVIEW end
    local shown = TradeFrame:IsShown()
    if secret(shown) or not shown then return REVIEW end
    if not IsInGroup() or not partner or partner ~= Member("npc") then return GROUP end
    if accepted then return ACCEPTED end
    if not EmptyMoney() then return REVIEW end
    local room
    for i = 1, ENCHANT do
        local incoming = GetTradeTargetItemLink(i)
        local target, texture = GetTradeTargetItemInfo(i)
        if secret(incoming) or secret(target) or secret(texture) or incoming or target or texture then return REVIEW end
        local link = GetTradePlayerItemLink(i)
        local name, icon, count, _, enchant = GetTradePlayerItemInfo(i)
        if secret(link) or secret(name) or secret(icon) or secret(count) or secret(enchant) then return REVIEW end
        if link or icon or name or enchant or (count and count > 0) then
            if i == ENCHANT or not link or enchant then return REVIEW end
            local id = tonumber(link:match("item:(%d+)"))
            local kind = items[id]
            if not Allowed(kind, id) or not Complete(kind, id, count) then return REVIEW end
            kind.offered = kind.offered + 1
            if kind.offered > C.Limit(kind) then return REVIEW end
        elseif i <= SLOTS and not room then
            room = i
        end
    end
    if pending then
        if not GetTradePlayerItemLink(pending) then return WAIT end
        pending = nil
    end
    if not room then
        for _, kind in ipairs(C.types) do
            if C.Selected(kind) and kind.offered < C.Limit(kind) then return FULL end
        end
    end
    return nil, room
end

function C.Check()
    for _, kind in ipairs(C.types) do kind.offered = 0 end
    if not C.trading then return end
    local ok, why, room = pcall(ReadOffer)
    if not ok then return REVIEW end
    return why, room
end

function C.Manual()
    return manual or S.Get("conjuredManual") or not ClickTradeButton
end

local function Fallback()
    pending, manual = nil, true
    return MANUAL
end

function C.Place(kind, expected, before)
    if InCombatLockdown() or not C.On() or not C.trading or not C.Selected(kind) then return REVIEW end
    if C.Manual() then return MANUAL end
    if GetCursorInfo() or GetCursorMoney() ~= 0 then return CURSOR end
    C.Scan()
    local why, room = C.Check()
    if why then return why end
    if not room or not expected or kind.id ~= expected or before ~= kind.offered or kind.offered >= C.Limit(kind) then return CHANGED end
    local bag, slot = kind.bag, kind.slot
    local info = C_Container.GetContainerItemInfo(bag, slot)
    if not info or info.itemID ~= expected or info.isLocked or info.isBound or not Allowed(kind, expected)
        or not Complete(kind, expected, info.stackCount) then return CHANGED end
    local picked = pcall(C_Container.PickupContainerItem, bag, slot)
    local cursor, id = GetCursorInfo()
    if secret(cursor) or secret(id) or cursor ~= "item" or id ~= expected then return Fallback() end
    local changed, stillFree = C.Check()
    if not picked or not C.trading or changed or stillFree ~= room or kind.offered ~= before or InCombatLockdown() then
        ClearCursor()
        return Fallback()
    end
    pending = room
    local ok = pcall(ClickTradeButton, room)
    cursor, id = GetCursorInfo()
    if secret(cursor) or secret(id) then return Fallback() end
    if cursor == "item" and id == expected then ClearCursor() end
    if not ok or cursor then return Fallback() end
end

function C.Fill()
    if not C.trading or C.Manual() or not S.Get("conjuredAuto") then return end
    for _, kind in ipairs(C.types) do
        if kind.offered < kind.seen then kind.auto = 0 end
        kind.seen = kind.offered
    end
    for _, kind in ipairs(C.types) do
        if kind.auto > 0 and kind.id and kind.offered < C.Limit(kind) then
            if not C.Place(kind, kind.id, kind.offered) then
                kind.auto, kind.seen = kind.auto - 1, kind.seen + 1
            end
            return
        end
    end
end

function C.Open()
    if InCombatLockdown() or not C.On() or C.trading then return end
    local id = Member("target")
    if not id or id == UnitGUID("player") then return TARGET end
    local near = CheckInteractDistance("target", TRADE_RANGE)
    if secret(near) or not near then return RANGE end
    InitiateTrade("target")
end
