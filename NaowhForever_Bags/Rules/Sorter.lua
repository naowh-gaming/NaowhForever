-- Sorter.lua: NF's own sort: merges part stacks, then puts every item in its place in two rounds of trades, fills special bags and the reagent bag with what they take, never moves an item into a bag that refuses it, a locked item or one in a section set to Ignore Sort, and keeps the last sort to undo (Bags.Sorter).
local ns = _G.NaowhForever

local GetContainerItemInfo = C_Container.GetContainerItemInfo
local GetContainerNumSlots = C_Container.GetContainerNumSlots
local GetContainerNumFreeSlots = C_Container.GetContainerNumFreeSlots
local PickupContainerItem = C_Container.PickupContainerItem
local SplitContainerItem = C_Container.SplitContainerItem
local GetItemInfo = C_Item.GetItemInfo
local GetItemInfoInstant = C_Item.GetItemInfoInstant
local GetItemFamily = C_Item.GetItemFamily
local GetDetailedItemLevelInfo = C_Item.GetDetailedItemLevelInfo

local B = ns.Bags
local S = B.Settings
local C = B.C
local Lock, Sections = B.Lock, B.Sections

local TICK = 0.05
local GIVE_UP = 3
local SETTLE = 0.5
local GAME_SORT = 2
local MAX_PASSES = 100
local MAX_TRIES = 3
local STACK_SIZE = 8
local SELL_PRICE = 11
local PLAIN = 0
local REAGENTS_ONLY = -1
local CRAFTING_REAGENT = 17
local ITEM_CLASS = 6
local CHAR_KEY = "bagsChar"
local GEAR = { [Enum.ItemClass.Weapon] = true, [Enum.ItemClass.Armor] = true }
local BAGS = { [Enum.ItemClass.Container] = true, [Enum.ItemClass.Quiver] = true }
local NO_CLASS = 99
local TEXT_STOPPED = ns.L("Sort stopped: combat, a vendor, mailbox or trade window, or something on your cursor.")
local TEXT_NOTHING = ns.L("Nothing to undo.")
local TEXT_STUCK = ns.L("Sort stopped: %s wouldn't move.")
local TEXT_AN_ITEM = ns.L("an item")
local SLOT_KEY, LOCKED_KEY = "%d:%d", "%d:%d locked"

local running, ticker, waitedFor, onDone, events
local slots, targets, phase, passes = {}, {}, nil, 0
local snapshot, moving, busy, later, planned = {}, {}, {}, {}, {}
local taken, families, reagents = {}, {}, {}
local settled, sentAt, lastLink, lastLayout, tries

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

function Sorter.Running(kind)
    return running ~= nil and (kind == nil or running == kind)
end

local function Kept(kind, info, bag, slot)
    if not info then return false end
    return Lock.Pinned(info.itemID) or (kind ~= nil and Sections.Holds(kind, bag, slot))
end

local function Reverse(list)
    local n = #list
    for i = 1, math.floor(n / 2) do list[i], list[n + 1 - i] = list[n + 1 - i], list[i] end
end

local function FamilyOf(bag)
    local _, family = GetContainerNumFreeSlots(bag)
    family = family or PLAIN
    if bag == C.REAGENT_BAG and family == PLAIN then return REAGENTS_ONLY end
    return family
end

local function Read(bags, kind)
    wipe(slots)
    for _, bag in ipairs(bags) do
        if not Sorter.Ignored(bag) then
            local family = FamilyOf(bag)
            for slot = 1, GetContainerNumSlots(bag) do
                local info = GetContainerItemInfo(bag, slot)
                if info and family == REAGENTS_ONLY then taken[info.itemID] = true end
                if not Kept(kind, info, bag, slot) then
                    slots[#slots + 1] = { bag = bag, slot = slot, family = family,
                        link = info and info.hyperlink, id = info and info.itemID, count = info and info.stackCount,
                        locked = info and info.isLocked, quality = info and info.quality,
                        name = info and info.itemName }
                end
            end
        end
    end
    if snapshot.fromEnd then Reverse(slots) end
end

local function Reagent(id)
    if reagents[id] == nil and GetItemInfo(id) then reagents[id] = select(CRAFTING_REAGENT, GetItemInfo(id)) == true end
    return reagents[id] == true
end

local function ItemFamily(id)
    if not families[id] then
        families[id] = BAGS[select(ITEM_CLASS, GetItemInfoInstant(id))] and PLAIN or GetItemFamily(id)
    end
    return families[id] or PLAIN
end

local function Fits(id, family)
    if family == PLAIN then return true end
    if family == REAGENTS_ONLY then return id ~= nil and (taken[id] or Reagent(id)) end
    return id ~= nil and bit.band(ItemFamily(id), family) ~= 0
end

function Sorter.FreeSlot(bags, id, skip)
    for _, bag in ipairs(bags) do
        if (GetContainerNumFreeSlots(bag) or 0) > 0 and Fits(id, FamilyOf(bag)) then
            for slot = 1, GetContainerNumSlots(bag) do
                if not GetContainerItemInfo(bag, slot) and not (skip and skip[SLOT_KEY:format(bag, slot)]) then
                    return bag, slot
                end
            end
        end
    end
end

local function Price(s)
    return select(SELL_PRICE, GetItemInfo(s.link)) or 0
end

local function Ilvl(s, classID)
    return GEAR[classID] and GetDetailedItemLevelInfo(s.link) or 0
end

local ORDERS = {
    quality = function(s, classID, subclassID)
        return { -s.quality, classID, subclassID, s.name, s.id }
    end,
    ilvl = function(s, classID, subclassID)
        return { -Ilvl(s, classID), -s.quality, classID, subclassID, s.name, s.id }
    end,
    name = function(s)
        return { s.name, -s.quality, s.id }
    end,
    value = function(s, classID, subclassID)
        return { -Price(s), classID, subclassID, s.name, s.id }
    end,
    type = function(s, classID, subclassID)
        return { classID, subclassID, -s.quality, -Ilvl(s, classID), s.name, s.id }
    end,
}

local function Key(order, s)
    local _, _, _, _, _, classID, subclassID = GetItemInfoInstant(s.id)
    s.quality = s.quality or 0
    s.name = s.name or ""
    local key = order(s, classID or NO_CLASS, subclassID or NO_CLASS)
    if snapshot.questLast then
        local quest = C_Container.GetContainerItemQuestInfo(s.bag, s.slot)
        table.insert(key, 1, ns.Shared.Bags.IsQuest(quest, classID) and 1 or 0)
    end
    return key
end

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

local function FillReagents(items, used)
    local free, stays = 0, {}
    for _, s in ipairs(slots) do
        if s.family == REAGENTS_ONLY and not s.locked then free = free + 1 end
    end
    for _, item in ipairs(items) do
        if item.reagents then free = free - 1 end
    end
    for j, item in ipairs(items) do
        local joins = not item.reagents and not used[j] and free > 0 and Reagent(item.id)
        if joins then free = free - 1 end
        if joins or item.reagents then
            used[j] = true
            stays[#stays + 1] = item
        end
    end
    local at = 0
    for i, s in ipairs(slots) do
        if s.family == REAGENTS_ONLY and not s.locked then
            at = at + 1
            targets[i] = stays[at]
        end
    end
end

local function Plan()
    wipe(targets)
    local order = ORDERS[S.Get("sortOrder")] or ORDERS.type
    local items = {}
    for _, s in ipairs(slots) do
        if s.link and not s.locked then items[#items + 1] = { link = s.link, id = s.id, count = s.count, key = Key(order, s),
            reagents = s.family == REAGENTS_ONLY } end
    end
    table.sort(items, Before)
    local used = {}
    for i, s in ipairs(slots) do
        if s.family ~= PLAIN and s.family ~= REAGENTS_ONLY and not s.locked then
            for j, item in ipairs(items) do
                if not used[j] and not item.reagents and Fits(item.id, s.family) then
                    used[j], targets[i] = true, item
                    break
                end
            end
        end
    end
    FillReagents(items, used)
    local j = 1
    for i, s in ipairs(slots) do
        if s.family == PLAIN and not s.locked then
            while used[j] do j = j + 1 end
            if items[j] then
                used[j], targets[i] = true, items[j]
                j = j + 1
            end
        end
    end
end

local function Restore()
    wipe(targets)
    for i, s in ipairs(slots) do
        local link = snapshot.at[SLOT_KEY:format(s.bag, s.slot)]
        targets[i] = link and { link = link } or nil
    end
end

local function SlotsChanged()
    local changed = #slots ~= #planned
    for i, s in ipairs(slots) do
        local key = (s.locked and LOCKED_KEY or SLOT_KEY):format(s.bag, s.slot)
        if planned[i] ~= key then planned[i], changed = key, true end
    end
    for i = #planned, #slots + 1, -1 do planned[i] = nil end
    return changed
end

local function Landing()
    if passes > 0 or GetTime() - sentAt > SETTLE then return false end
    for _, s in ipairs(slots) do
        if s.locked then return true end
    end
    return false
end

local function Busy()
    if GetCursorInfo() or (not settled and GetTime() - sentAt < SETTLE) then return true end
    for _, s in pairs(moving) do
        local info = GetContainerItemInfo(s.bag, s.slot)
        if info and info.isLocked then return true end
    end
    return false
end

local function Stuck()
    local _, _, link = GetCursorInfo()
    return TEXT_STUCK:format(link or lastLink or TEXT_AN_ITEM)
end

local function Layout()
    local parts = {}
    for i, s in ipairs(slots) do parts[i] = (s.link or "") .. (s.count or "") end
    return table.concat(parts, ",")
end

local function Sent(from, to)
    lastLink = lastLink or from.link
    moving[#moving + 1], moving[#moving + 2] = from, to
end

local function Move(from, to)
    Sent(from, to)
    PickupContainerItem(from.bag, from.slot)
    PickupContainerItem(to.bag, to.slot)
end

local function Fill(from, to, amount)
    Sent(from, to)
    SplitContainerItem(from.bag, from.slot, amount)
    PickupContainerItem(to.bag, to.slot)
end

local function MergeAll()
    local partial = {}
    for _, s in ipairs(slots) do
        if s.link and not s.locked then
            local max = select(STACK_SIZE, GetItemInfo(s.link)) or 1
            if (s.count or 1) < max then
                local into = partial[s.link]
                if into then
                    if s.family == REAGENTS_ONLY then s, into = into, s end
                    local room = max - (into.count or 1)
                    if (s.count or 1) <= room then Move(s, into) else Fill(s, into, room) end
                    partial[s.link] = nil
                else
                    partial[s.link] = s
                end
            end
        end
    end
end

local function Has(s, want)
    return want ~= nil and s.link == want.link and (want.count == nil or s.count == want.count)
end

local function Sources()
    local spare, source = {}, {}
    for i, s in ipairs(slots) do
        if s.link and not s.locked and not Has(s, targets[i]) then
            spare[s.link] = spare[s.link] or {}
            table.insert(spare[s.link], i)
        end
    end
    for i, s in ipairs(slots) do
        local want = targets[i]
        local list = want and not s.locked and not Has(s, want) and spare[want.link]
        for n = 1, list and #list or 0 do
            if Has(slots[list[n]], want) then
                source[i] = table.remove(list, n)
                break
            end
        end
    end
    return source
end

local function Loops()
    local source, goesTo, loops, seen = Sources(), {}, {}, {}
    for i, j in pairs(source) do goesTo[j] = i end
    for i = 1, #slots do
        if source[i] and not seen[i] then
            local first = i
            while source[first] and source[first] ~= i do first = source[first] end
            local loop, at = {}, first
            repeat
                loop[#loop + 1], seen[at] = at, true
                at = goesTo[at]
            until not at or at == first
            loops[#loops + 1] = loop
        end
    end
    return loops
end

local function Trades(a, b)
    return not a.locked and not b.locked and (not a.link or Fits(a.id, b.family)) and (not b.link or Fits(b.id, a.family))
end

local function Trade(a, b)
    if not Trades(a, b) or (a.link == b.link and (snapshot.at or a.count == b.count)) then return end
    if a.link then Move(a, b) else Move(b, a) end
end

local function Partner(loop, k, turn)
    return loop[(turn - k + 1) % #loop + 1]
end

local function Turn(loop)
    local first, last = slots[loop[1]], slots[loop[#loop]]
    if last.link and not Fits(last.id, first.family) then return nil end
    for turn = 1, #loop do
        local all = true
        for k, i in ipairs(loop) do
            local j = Partner(loop, k, turn)
            if i < j and not Trades(slots[i], slots[j]) then
                all = false
                break
            end
        end
        if all then return turn end
    end
end

local function Straight(loop)
    for k, i in ipairs(loop) do
        local j = loop[k % #loop + 1]
        local from, to = slots[i], slots[j]
        if Has(from, targets[j]) and not busy[from] and not busy[to] and Trades(from, to) then
            busy[from], busy[to] = true, true
            Move(from, to)
        end
    end
end

local function Arrange()
    for _, loop in ipairs(Loops()) do
        local turn = Turn(loop)
        if turn then
            for k, i in ipairs(loop) do
                local now, after = Partner(loop, k, turn), Partner(loop, k, turn + 1)
                if i < now then Trade(slots[i], slots[now]) end
                if i < after then later[#later + 1] = { i, after } end
            end
        else
            Straight(loop)
        end
    end
end

local function Finish()
    for _, pair in ipairs(later) do
        local i, j = pair[1], pair[2]
        local a, b = slots[i], slots[j]
        if Has(a, targets[j]) or Has(b, targets[i]) then Trade(a, b) end
    end
    wipe(later)
end

local function OrderAll()
    Finish()
    if #moving > 0 then return end
    Arrange()
    if #moving == 0 then Finish() end
end

local function Stop(message)
    running, phase = nil, nil
    if ticker then ticker:Cancel() end
    ticker = nil
    if events then events:UnregisterAllEvents() end
    wipe(moving)
    if GetCursorInfo() then ClearCursor() end
    if message then ns.Print(message) end
    if onDone then onDone() end
end

local function Step()
    if InCombatLockdown() then return Stop(TEXT_STOPPED) end
    if Busy() then
        if GetTime() - waitedFor > GIVE_UP then Stop(Stuck()) end
        return
    end
    waitedFor = GetTime()
    Read(snapshot.bags, snapshot.kind)
    if Landing() then return end
    local layout = Layout()
    if #moving > 0 then
        tries = layout == lastLayout and tries + 1 or 0
        if tries >= MAX_TRIES then return Stop(Stuck()) end
    end
    lastLayout = layout
    passes = passes + 1
    if passes > MAX_PASSES then return Stop() end
    wipe(moving)
    wipe(busy)
    lastLink = nil
    if phase == "merge" then
        MergeAll()
        if #moving == 0 then phase = "order" end
    end
    if phase == "order" then
        if SlotsChanged() then
            wipe(later)
            if snapshot.at then Restore() else Plan() end
        end
        OrderAll()
    end
    if #moving == 0 then return Stop() end
    settled, sentAt = false, GetTime()
end

local function Tick()
    local ok, err = pcall(Step)
    if not ok then
        Stop()
        geterrorhandler()(err)
    end
end

local function Settled()
    settled = true
end

local function Remember(kind, bags, keep)
    local char = Char()
    if not char then return end
    local at = {}
    for _, s in ipairs(slots) do at[SLOT_KEY:format(s.bag, s.slot)] = s.link or false end
    char.undo = char.undo or {}
    char.undo[kind] = { bags = bags, at = at, keep = keep }
end

local function Start(kind, bags, first, done, keep)
    running, passes, phase, onDone = kind, 0, first, done
    settled, sentAt, lastLink, lastLayout, tries = true, GetTime(), nil, nil, 0
    wipe(moving)
    wipe(planned)
    wipe(families)
    wipe(reagents)
    snapshot.bags, snapshot.kind = bags, keep
    waitedFor = GetTime()
    if not events then
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", Settled)
    end
    events:RegisterEvent("BAG_UPDATE_DELAYED")
    ticker = C_Timer.NewTicker(TICK, Tick)
end

function Sorter.AfterGame(done)
    C_Timer.After(GAME_SORT, done)
end

function Sorter.Run(kind, bags, done)
    if running then return end
    if Sorter.Blocked() then return ns.Print(TEXT_STOPPED) end
    bags = { unpack(bags) }
    local game = S.Get("sorter") == "blizzard"
    local keep = not game and kind or nil
    snapshot.questLast = S.Get("questLast")
    snapshot.fromEnd = S.Get("sortFromEnd")
    Read(bags, keep)
    Remember(kind, bags, keep)
    snapshot.at = nil
    if game then
        if kind == "bank" then C_Container.SortBank(Enum.BankType.Character) else C_Container.SortBags() end
        if done then Sorter.AfterGame(done) end
        return
    end
    Start(kind, bags, "merge", done, keep)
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
    local keep = record.keep and kind or nil
    snapshot.at = record.at or {}
    Start(kind, record.bags, "order", done, keep)
end

function Sorter.Stop()
    if running then Stop() end
end
