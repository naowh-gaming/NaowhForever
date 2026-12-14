-- Sorter.lua: NF's own sort: merges part stacks, fills special bags and the reagent bag with what they take, never moves an item into a bag that refuses it or a locked item, and keeps the last sort to undo (Bags.Sorter).
local ns = _G.NaowhForever

local GetContainerItemInfo = C_Container.GetContainerItemInfo
local GetContainerNumSlots = C_Container.GetContainerNumSlots
local GetContainerNumFreeSlots = C_Container.GetContainerNumFreeSlots
local PickupContainerItem = C_Container.PickupContainerItem
local SplitContainerItem = C_Container.SplitContainerItem
local GetItemInfo = C_Item.GetItemInfo
local GetItemInfoInstant = C_Item.GetItemInfoInstant
local GetItemFamily = C_Item.GetItemFamily

local B = ns.Bags
local S = B.Settings
local C = B.C
local Lock = B.Lock

local TICK = 0.05
local GIVE_UP = 3
local MAX_ROUNDS = 60
local MAX_MERGES = 20
local STACK_SIZE = 8
local SELL_PRICE = 11
local PLAIN = 0
local REAGENTS_ONLY = -1
local CRAFTING_REAGENT = 17
local CHAR_KEY = "bagsChar"
local TEXT_STOPPED = ns.L("Sort stopped: combat, a vendor, mailbox or trade window, or something on your cursor.")
local TEXT_NOTHING = ns.L("Nothing to undo.")
local TEXT_STUCK = ns.L("Sort stopped: %s wouldn't move.")
local TEXT_AN_ITEM = ns.L("an item")
local SLOT_KEY = "%d:%d"

local running, ticker, waitedFor, onDone
local slots, targets, phase, rounds = {}, {}, nil, 0
local snapshot, moving = {}, {}

local Sorter = {}
B.Sorter = Sorter

local function Char()
    return ns.Shared.CharacterData(CHAR_KEY, true)
end

function Sorter.Ignored(bag)
    local char = Char()
    return char ~= nil and type(char.ignoredBags) == "table" and char.ignoredBags[bag] == true
end

function Sorter.SetIgnored(bag, on)
    local char = Char()
    if not char then return end
    char.ignoredBags = char.ignoredBags or {}
    char.ignoredBags[bag] = on or nil
end

function Sorter.Blocked()
    return InCombatLockdown() or GetCursorInfo() ~= nil or (MerchantFrame and MerchantFrame:IsShown())
        or (MailFrame and MailFrame:IsShown()) or (TradeFrame and TradeFrame:IsShown())
end

function Sorter.Running()
    return running == true
end

local function Read(bags)
    wipe(slots)
    for _, bag in ipairs(bags) do
        if not Sorter.Ignored(bag) then
            local _, family = GetContainerNumFreeSlots(bag)
            if bag == C.REAGENT_BAG then family = REAGENTS_ONLY end
            for slot = 1, GetContainerNumSlots(bag) do
                local info = GetContainerItemInfo(bag, slot)
                if not (info and Lock.Is(info.itemID)) then
                    slots[#slots + 1] = { bag = bag, slot = slot, family = family or PLAIN,
                        link = info and info.hyperlink, id = info and info.itemID, count = info and info.stackCount,
                        locked = info and info.isLocked }
                end
            end
        end
    end
end

local function Fits(id, family)
    if family == PLAIN then return true end
    if family == REAGENTS_ONLY then return id ~= nil and select(CRAFTING_REAGENT, GetItemInfo(id)) == true end
    local itemFamily = id and GetItemFamily(id)
    return itemFamily ~= nil and bit.band(itemFamily, family) ~= 0
end

local function Value(s)
    return (select(SELL_PRICE, GetItemInfo(s.link)) or 0) * (s.count or 1)
end

local ORDERS = {
    quality = function(s)
        local _, _, quality = GetItemInfo(s.link)
        return { -(quality or 0), s.id }
    end,
    ilvl = function(s)
        local _, _, _, ilvl = GetItemInfo(s.link)
        return { -(ilvl or 0), s.id }
    end,
    name = function(s)
        return { GetItemInfo(s.link) or "", s.id }
    end,
    value = function(s)
        return { -Value(s), s.id }
    end,
    type = function(s)
        local _, _, quality, ilvl = GetItemInfo(s.link)
        local _, _, _, _, _, classID, subclassID = GetItemInfoInstant(s.id)
        return { classID or 99, subclassID or 99, -(quality or 0), -(ilvl or 0), s.id }
    end,
}

local function Before(a, b)
    for i = 1, math.max(#a.key, #b.key) do
        local x, y = a.key[i], b.key[i]
        if x ~= y then
            if x == nil then return true end
            if y == nil then return false end
            return x < y
        end
    end
    return (a.count or 0) > (b.count or 0)
end

local function Plan()
    wipe(targets)
    local order = ORDERS[S.Get("sortOrder")] or ORDERS.type
    local items = {}
    for _, s in ipairs(slots) do
        if s.link then items[#items + 1] = { link = s.link, id = s.id, count = s.count, key = order(s) } end
    end
    table.sort(items, Before)
    local used = {}
    for i, s in ipairs(slots) do
        if s.family ~= PLAIN then
            for j, item in ipairs(items) do
                if not used[j] and Fits(item.id, s.family) then
                    used[j], targets[i] = true, item.link
                    break
                end
            end
        end
    end
    local j = 1
    for i, s in ipairs(slots) do
        if s.family == PLAIN then
            while used[j] do j = j + 1 end
            if items[j] then
                used[j], targets[i] = true, items[j].link
                j = j + 1
            end
        end
    end
end

local function Busy()
    if GetCursorInfo() then return true end
    for _, s in pairs(moving) do
        local info = GetContainerItemInfo(s.bag, s.slot)
        if info and info.isLocked then return true end
    end
    wipe(moving)
    return false
end

local function Stuck()
    local _, _, link = GetCursorInfo()
    if not link then
        for _, s in pairs(moving) do
            local info = GetContainerItemInfo(s.bag, s.slot)
            if info and info.isLocked then link = info.hyperlink end
        end
    end
    return TEXT_STUCK:format(link or TEXT_AN_ITEM)
end

local function Move(from, to)
    PickupContainerItem(from.bag, from.slot)
    PickupContainerItem(to.bag, to.slot)
    moving[SLOT_KEY:format(from.bag, from.slot)] = from
    moving[SLOT_KEY:format(to.bag, to.slot)] = to
end

local function Fill(from, to, amount)
    SplitContainerItem(from.bag, from.slot, amount)
    PickupContainerItem(to.bag, to.slot)
    moving[SLOT_KEY:format(from.bag, from.slot)] = from
    moving[SLOT_KEY:format(to.bag, to.slot)] = to
end

local function MergeRound()
    local busy, moved = {}, false
    local partial = {}
    for i, s in ipairs(slots) do
        if s.link and not s.locked and not busy[i] then
            local max = select(STACK_SIZE, GetItemInfo(s.link)) or 1
            if (s.count or 1) < max then
                local first = partial[s.link]
                if first and not busy[first] then
                    local into = slots[first]
                    local room = max - (into.count or 1)
                    if (s.count or 1) <= room then Move(s, into) else Fill(s, into, room) end
                    busy[i], busy[first], partial[s.link], moved = true, true, nil, true
                elseif not first then
                    partial[s.link] = i
                end
            end
        end
    end
    return moved
end

local function OrderRound()
    local busy, moved, done = {}, false, true
    for i, s in ipairs(slots) do
        if s.link ~= targets[i] then
            done = false
            if targets[i] and not busy[i] and not s.locked then
                for j, other in ipairs(slots) do
                    if j ~= i and not busy[j] and not other.locked and other.link == targets[i] and other.link ~= targets[j]
                        and (not s.link or Fits(s.id, other.family)) then
                        Move(other, s)
                        busy[i], busy[j], moved = true, true, true
                        break
                    end
                end
            end
        end
    end
    return moved, done
end

local function Stop(message)
    running, phase = false, nil
    if ticker then ticker:Cancel() end
    ticker = nil
    wipe(moving)
    if GetCursorInfo() then ClearCursor() end
    if message then ns.Print(message) end
    if onDone then onDone() end
end

local function Step()
    if InCombatLockdown() then return Stop(TEXT_STOPPED) end
    Read(snapshot.bags)
    if Busy() then
        if GetTime() - waitedFor > GIVE_UP then Stop(Stuck()) end
        return
    end
    waitedFor = GetTime()
    rounds = rounds + 1
    if rounds > MAX_ROUNDS then return Stop() end
    if phase == "merge" then
        if rounds <= MAX_MERGES and MergeRound() then return end
        phase = "order"
        if not snapshot.undoing then Plan() end
        return
    end
    local moved, done = OrderRound()
    if done or not moved then Stop() end
end

local function Tick()
    local ok, err = pcall(Step)
    if not ok then
        Stop()
        geterrorhandler()(err)
    end
end

local function Remember(kind, bags)
    local char = Char()
    if not char then return end
    local at = {}
    for _, s in ipairs(slots) do at[SLOT_KEY:format(s.bag, s.slot)] = s.link or false end
    char.undo = char.undo or {}
    char.undo[kind] = { bags = bags, at = at }
end

local function Start(bags, first, done)
    running, rounds, phase, onDone = true, 0, first, done
    snapshot.bags = bags
    waitedFor = GetTime()
    ticker = C_Timer.NewTicker(TICK, Tick)
end

function Sorter.Run(kind, bags, done)
    if running then return end
    if Sorter.Blocked() then return ns.Print(TEXT_STOPPED) end
    Read(bags)
    Remember(kind, bags)
    snapshot.undoing = false
    if S.Get("sorter") == "blizzard" then
        if kind == "bank" then C_Container.SortBank(Enum.BankType.Character) else C_Container.SortBags() end
        if done then done() end
        return
    end
    Start(bags, "merge", done)
end

function Sorter.CanUndo(kind)
    local char = Char()
    return char ~= nil and type(char.undo) == "table" and char.undo[kind] ~= nil
end

function Sorter.Undo(kind, done)
    if running then return end
    if Sorter.Blocked() then return ns.Print(TEXT_STOPPED) end
    local char = Char()
    local record = char and type(char.undo) == "table" and char.undo[kind]
    if not record then return ns.Print(TEXT_NOTHING) end
    char.undo[kind] = nil
    Read(record.bags)
    wipe(targets)
    local at = record.at or {}
    for i, s in ipairs(slots) do targets[i] = at[SLOT_KEY:format(s.bag, s.slot)] or nil end
    snapshot.undoing = true
    Start(record.bags, "order", done)
end

function Sorter.Stop()
    if running then Stop() end
end
