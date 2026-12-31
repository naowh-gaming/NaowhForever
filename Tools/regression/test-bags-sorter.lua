-- Loads the Bags module's sorter (NaowhForever_Bags/Rules/Sorter.lua) against fake bags whose pickups move items at
-- once (two part stacks too big to join trade places, as in game), and checks: part stacks merge or fill; a herb bag
-- takes herbs first and never anything it refuses; the rest lands in order with empty slots last; the reagent bag
-- only takes crafting reagents, and a herb bag in its slot only herbs, never a spare herb bag; ignored bags and
-- locked items are left alone, as is an item the game holds locked;
-- Start From the Last Bag fills from the last slot back; ties in an order fall back to type then name; a move the game keeps refusing stops it with the item named; it
-- refuses in combat; Undo puts it back. Then random bags, each sorted in at most two rounds of trades once its stacks
-- are merged, a few more with a herb bag in the way, with nothing lost and Undo
-- putting it all back; and bags that change as it runs.
-- Run from the repo root: lua Tools/regression/test-bags-sorter.lua
local checks = 0
local function Check(label, ok, detail)
    assert(ok, label .. (detail and " (" .. detail .. ")" or ""))
    checks = checks + 1
end

local HERB_FAMILY = 32
local ITEMS = {
    [2447] = { name = "Peacebloom", stack = 20, family = HERB_FAMILY, class = 7, quality = 1 },
    [2449] = { name = "Earthroot", stack = 20, family = HERB_FAMILY, class = 7, quality = 1 },
    [22250] = { name = "Herb Pouch", stack = 1, family = HERB_FAMILY, class = 1, quality = 2 },
    [118] = { name = "Minor Healing Potion", stack = 5, family = 0, class = 0, quality = 1 },
    [2488] = { name = "Gladius", stack = 1, family = 0, class = 2, quality = 2 },
    [6265] = { name = "Soul Shard", stack = 1, family = 4, class = 15, quality = 1 },
    [4865] = { name = "Ruined Pelt", stack = 10, family = 0, class = 15, quality = 0, reagent = true },
}
local REAGENT_BAG = 3
local bags = { [0] = { size = 4, family = 0 }, [1] = { size = 4, family = 0 }, [2] = { size = 2, family = HERB_FAMILY },
    [REAGENT_BAG] = { size = 2, family = 0 } }
local cursor, combat, charData, account = nil, false, {}, {}
local picked, rounds, asked, now = false, 0, 0, 0
local function Link(id) return "item:" .. id end
local function IdOf(link) return tonumber(link:match("item:(%d+)")) end
local function Put(bag, slot, id, count) bags[bag][slot] = id and { id = id, count = count } or nil end

local function Pickup(bag, slot)
    local here = bags[bag][slot]
    picked = true
    if not cursor then
        if here and not bags[bag].refuse then cursor, bags[bag][slot] = { id = here.id, count = here.count, bag = bag, slot = slot }, nil end
        return
    end
    local held = cursor
    if bags[bag].refuse then
        Put(held.bag, held.slot, held.id, held.count)
        cursor = nil
        return
    end
    if here and here.id == held.id and here.count + held.count <= ITEMS[held.id].stack then
        here.count = here.count + held.count
        cursor = nil
        return
    end
    if held.split then
        cursor = nil
        local source = bags[held.bag][held.slot]
        source.count = source.count + held.count
        return
    end
    bags[bag][slot] = { id = held.id, count = held.count }
    if here then Put(held.bag, held.slot, here.id, here.count) end
    cursor = nil
end

local function Split(bag, slot, amount)
    local here = bags[bag][slot]
    if cursor or not here or amount >= here.count then return end
    here.count = here.count - amount
    cursor = { id = here.id, count = amount, bag = bag, slot = slot, split = true }
end

local ticker, printed, frame
local values = {}
local ns = {
    L = function(s) return s end,
    AccountSettings = function() return account end,
    Print = function(text) printed = text end,
    UI = { ModuleSettings = function(_, defaults)
        return { Get = function(k) if values[k] == nil then return defaults[k] end return values[k] end,
            Raw = function(k) return values[k] end, DB = function() return values end,
            Set = function(k, v) values[k] = v end, OnChange = function() end }
    end },
    FEATURES = { bags = { enabled = true } },
    Shared = { Bags = {}, CharacterData = function() return charData end },
}
local env = setmetatable({
    _G = { NaowhForever = ns },
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    bit = { band = function(a, b) return (a % (2 * b) >= b) and b or 0 end },
    C_Container = {
        GetContainerItemQuestInfo = function(bag, slot)
            local item = bags[bag][slot]
            if item and item.id == 118 then return { questID = 123 } end
        end,
        GetContainerNumSlots = function(bag) return bags[bag] and bags[bag].size or 0 end,
        GetContainerNumFreeSlots = function(bag)
            local free = 0
            for slot = 1, bags[bag].size do if not bags[bag][slot] then free = free + 1 end end
            return free, bags[bag].family
        end,
        GetContainerItemInfo = function(bag, slot)
            local item = bags[bag][slot]
            return item and { itemID = item.id, hyperlink = Link(item.id), stackCount = item.count,
                quality = ITEMS[item.id].quality, itemName = ITEMS[item.id].name, isLocked = item.stuck == true }
        end,
        PickupContainerItem = Pickup,
        SplitContainerItem = Split,
        SortBags = function() end,
    },
    C_Item = {
        GetItemInfo = function(link)
            local item = ITEMS[tonumber(link) or IdOf(link)]
            return item.name, link, item.quality, 1, 1, "", "", item.stack, "", 0, 1, 0, 0, 0, 0, nil, item.reagent == true
        end,
        GetItemInfoInstant = function(id) return id, "", "", "", 0, ITEMS[id].class, 0 end,
        GetItemFamily = function(id)
            asked = asked + 1
            return ITEMS[id].family
        end,
        GetDetailedItemLevelInfo = function() return 1 end,
    },
    C_Timer = { NewTicker = function(_, fn)
        ticker = { fn = fn, Cancel = function(self) self.cancelled = true end }
        return ticker
    end },
    CreateFrame = function()
        frame = { SetScript = function(self, _, fn) self.onEvent = fn end, RegisterEvent = function() end,
            UnregisterAllEvents = function() end }
        return frame
    end,
    InCombatLockdown = function() return combat end,
    GetCursorInfo = function() return cursor and "item" or nil end,
    ClearCursor = function() cursor = nil end,
    geterrorhandler = function() return error end,
    Enum = { BagIndex = { ReagentBag = REAGENT_BAG }, ItemClass = { Container = 1, Weapon = 2, Armor = 4, Quiver = 11 } },
    GetTime = function() return now end,
}, { __index = _G })
local function Load(path)
    local chunk = assert(loadfile(path))
    setfenv(chunk, env)
    chunk()
end
Load("NaowhForever_Bags/Bags.lua")
Load("NaowhForever_Bags/Constants.lua")
Load("Shared/Game/Bags.lua")
Load("NaowhForever_Bags/Rules/Lock.lua")
Load("NaowhForever_Bags/Rules/Checks.lua")
Load("NaowhForever_Bags/Rules/Groups.lua")
Load("NaowhForever_Bags/Rules/Sections.lua")
local Sorter
Load("NaowhForever_Bags/Rules/Sorter.lua")
Sorter = ns.Bags.Sorter

local function Run(between)
    for pass = 1, 200 do
        if not ticker or ticker.cancelled then return end
        now, picked = now + 0.05, false
        ticker.fn()
        if picked then rounds = rounds + 1 end
        frame.onEvent(frame, "BAG_UPDATE_DELAYED")
        if between then between(pass) end
    end
end
local function At(bag, slot)
    local item = bags[bag][slot]
    return item and item.id, item and item.count
end

Put(0, 1, 4865, 3); Put(0, 2, 2447, 5); Put(0, 3, 118, 2); Put(0, 4, 2488, 1)
Put(1, 1, 118, 2); Put(1, 2, 2447, 4); Put(1, 3, 4865, 1)
local before = {}
for bag = 0, 2 do for slot = 1, bags[bag].size do before[#before + 1] = At(bag, slot) or false end end

combat = true
Sorter.Run("bags", { 0, 1, 2 })
Check("it refuses in combat", ticker == nil and not Sorter.Running())
combat = false

local done = false
Sorter.Run("bags", { 0, 1, 2 }, function() done = true end)
Run()
Check("it finishes and calls back", done and not Sorter.Running())
local herbs, potions = 0, 0
for bag = 0, 2 do
    for slot = 1, bags[bag].size do
        local id, count = At(bag, slot)
        if id == 2447 then herbs = herbs + 1 end
        if id == 118 then potions = potions + 1; Check("potions merged to one stack of 4", count == 4) end
    end
end
Check("herb and potion stacks merged", herbs == 1 and potions == 1)
Check("the herb bag took the herbs", At(2, 1) == 2447 and At(2, 2) == nil)
Check("and nothing it refuses", not (At(2, 1) and ITEMS[At(2, 1)].family ~= HERB_FAMILY))
Check("the rest is in order by type, empty slots last", At(0, 1) == 118 and At(0, 2) == 2488 and At(0, 3) == 4865
    and At(0, 4) == nil and At(1, 1) == nil)
Check("Undo is kept", Sorter.CanUndo("bags"))

Sorter.Undo("bags")
Run()
Check("Undo puts items back where it can", At(0, 4) == 2488 and At(0, 1) == 4865 and not Sorter.CanUndo("bags"))

Sorter.SetIgnored(1, true)
Put(1, 4, 2488, 1)
Sorter.Run("bags", { 0, 1, 2 })
Run()
Check("an ignored bag is left alone", At(1, 4) == 2488 and Sorter.Ignored(1))

Sorter.SetIgnored(1, false)
for bag = 0, 2 do for slot = 1, bags[bag].size do Put(bag, slot, nil) end end
Put(0, 4, 4865, 1); Put(1, 1, 2488, 1); Put(1, 2, 118, 1)
account.bagsLocked = { [4865] = true }
account.bagsPinned = nil
local Lock = ns.Bags.Lock
Check("migrate both controls", Lock.Is(4865) and Lock.Pinned(4865))
Lock.Protect(4865, false)
Check("pin alone", Lock.Pinned(4865) and not ns.ItemLocked(4865))
Sorter.Run("bags", { 0, 1, 2 })
Run()
Check("a locked item is never moved, and the rest sort around it", At(0, 4) == 4865 and At(0, 1) == 118
    and At(0, 2) == 2488 and At(1, 1) == nil)

Lock.Pin(4865, false)
Lock.Protect(4865, true)
Check("protect alone after migration", not Lock.Pinned(4865) and ns.ItemLocked(4865))
values.questLast = true
Sorter.Run("bags", { 0, 1, 2 })
Run()
Check("protection allows sorting and quest goes last", At(0, 1) == 2488 and At(0, 2) == 4865 and At(0, 3) == 118)
values.questLast = false
Lock.Toggle(4865)
Check("shortcut clears both", not Lock.Is(4865) and not Lock.Pinned(4865))
Lock.Toggle(4865)
Check("shortcut sets both", Lock.Is(4865) and Lock.Pinned(4865))
Lock.Set(4865, false)
for bag = 0, REAGENT_BAG do for slot = 1, bags[bag].size do Put(bag, slot, nil) end end
Put(0, 1, 4865, 6); Put(1, 1, 4865, 8)
Sorter.Run("bags", { 0, 1 })
Run()
Check("two part stacks too big to join fill one up instead of trading places", not Sorter.Running()
    and At(0, 1) == 4865 and select(2, At(0, 1)) == 10 and At(0, 2) == 4865 and select(2, At(0, 2)) == 4)

for bag = 0, REAGENT_BAG do for slot = 1, bags[bag].size do Put(bag, slot, nil) end end
for slot = 1, 4 do Put(0, slot, slot == 1 and 4865 or 118, 1); Put(1, slot, 2488, 1) end
Sorter.Run("bags", { 0, 1, REAGENT_BAG })
Run()
local reagentOnly = true
for slot = 1, bags[REAGENT_BAG].size do
    local id = At(REAGENT_BAG, slot)
    if id and not ITEMS[id].reagent then reagentOnly = false end
end
Check("the reagent bag only takes crafting reagents", reagentOnly and At(REAGENT_BAG, 1) == 4865 and cursor == nil
    and not Sorter.Running())

for bag = 0, REAGENT_BAG do for slot = 1, bags[bag].size do Put(bag, slot, nil) end end
Put(REAGENT_BAG, 2, 6265, 1); Put(0, 1, 6265, 1); Put(0, 2, 4865, 8); Put(0, 3, 2447, 3); Put(REAGENT_BAG, 1, 2447, 5)
Sorter.Run("bags", { 0, 1, 2, REAGENT_BAG })
Run()
local kept = {}
for slot = 1, 2 do kept[At(REAGENT_BAG, slot) or 0] = select(2, At(REAGENT_BAG, slot)) end
Check("what is in the reagent bag stays there, soul shards too, and its part stacks fill first", kept[6265] == 1
    and kept[2447] == 8 and At(2, 1) == nil and not Sorter.Running())
Check("and what doesn't fit beside it stays out", At(0, 1) == 6265 and At(0, 2) == 4865)

for bag = 0, REAGENT_BAG do for slot = 1, bags[bag].size do Put(bag, slot, nil) end end
Put(0, 2, 6265, 1); Put(0, 3, 4865, 1)
Sorter.Run("bags", { 0, 1, 2, REAGENT_BAG })
Run()
Check("a soul shard outside the reagent bag isn't pulled in, a crafting reagent is", At(0, 1) == 6265
    and At(REAGENT_BAG, 1) == 4865 and At(REAGENT_BAG, 2) == nil)

for bag = 0, REAGENT_BAG do for slot = 1, bags[bag].size do Put(bag, slot, nil) end end
bags[REAGENT_BAG].family = HERB_FAMILY
Put(0, 1, 4865, 1); Put(0, 2, 2449, 3)
Sorter.Run("bags", { 0, 1, REAGENT_BAG })
Run()
Check("a herb bag in the reagent bag's slot takes herbs and no other reagent", At(REAGENT_BAG, 1) == 2449
    and At(REAGENT_BAG, 2) == nil and At(0, 1) == 4865 and not Sorter.Running())
Check("nor is another reagent offered a free slot there", Sorter.FreeSlot({ REAGENT_BAG }, 4865) == nil
    and Sorter.FreeSlot({ REAGENT_BAG }, 2449) == REAGENT_BAG)
Put(0, 1, 22250, 1); Put(REAGENT_BAG, 1, nil)
Sorter.Run("bags", { 0, 1, 2, REAGENT_BAG })
Run()
Check("a spare herb bag, which reports the family it holds, goes into no herb bag", At(0, 1) == 22250
    and At(2, 1) == nil and At(REAGENT_BAG, 1) == nil and Sorter.FreeSlot({ 2, REAGENT_BAG }, 22250) == nil)
bags[REAGENT_BAG].family = 0
Put(REAGENT_BAG, 1, nil); Put(0, 1, 2449, 3)
Sorter.Run("bags", { 0, 1, REAGENT_BAG })
Run()
Check("and what it held isn't pulled into a reagent bag put there later", At(0, 1) == 2449
    and At(REAGENT_BAG, 1) == nil)

for bag = 0, REAGENT_BAG do for slot = 1, bags[bag].size do Put(bag, slot, nil) end end
Put(0, 1, 2488, 1); Put(0, 2, 118, 1); Put(0, 4, 118, 1)
bags[0][1].stuck = true
Sorter.Run("bags", { 0, 1 })
Run()
Check("an item the game holds locked is left alone, and the rest still sort", not Sorter.Running()
    and At(0, 1) == 2488 and At(0, 2) == 118 and bags[0][2].count == 2 and At(0, 4) == nil)

for bag = 0, REAGENT_BAG do for slot = 1, bags[bag].size do Put(bag, slot, nil) end end
Put(0, 1, 118, 5); Put(0, 2, 2488, 1); Put(0, 3, 4865, 10)
bags[0][2].stuck = true
Sorter.Run("bags", { 0, 1 })
local landed
local function Lands(pass)
    if pass and pass < 2 or landed then return end
    landed = true
    Put(1, 3, 2488, 1)
    Put(0, 2, nil)
end
Run(Lands)
Lands()
Check("an item still landing when the sort starts is waited for, and leaves no gap", At(0, 1) == 118 and At(0, 2) == 2488
    and At(0, 3) == 4865 and At(1, 3) == nil)

for bag = 0, REAGENT_BAG do for slot = 1, bags[bag].size do Put(bag, slot, nil) end end
bags[0].refuse = true
Put(1, 1, 2488, 1)
Sorter.Run("bags", { 0, 1 })
Run()
bags[0].refuse = nil
Check("a move the game keeps refusing stops the sort and names the item", not Sorter.Running() and At(1, 1) == 2488
    and printed and printed:find("item:2488", 1, true) ~= nil)

for bag = 0, REAGENT_BAG do for slot = 1, bags[bag].size do Put(bag, slot, nil) end end
Put(0, 1, 118, 5); Put(0, 3, 2447, 20); Put(1, 2, 4865, 10); Put(1, 3, 118, 5); Put(1, 4, 2488, 1)
values.sortOrder = "quality"
Sorter.Run("bags", { 0, 1 })
Run()
values.sortOrder = nil
Check("quality ties fall back to type, so stacks of one item sit together", At(0, 1) == 2488 and At(0, 2) == 118
    and At(0, 3) == 118 and At(0, 4) == 2447 and At(1, 1) == 4865 and At(1, 2) == nil)

for bag = 0, REAGENT_BAG do for slot = 1, bags[bag].size do Put(bag, slot, nil) end end
Put(0, 1, 118, 3); Put(0, 2, 118, 5)
Sorter.Run("bags", { 0, 1 })
Run()
Check("stacks of one item go biggest first", select(2, At(0, 1)) == 5 and select(2, At(0, 2)) == 3)

for bag = 0, REAGENT_BAG do for slot = 1, bags[bag].size do Put(bag, slot, nil) end end
Put(0, 1, 4865, 3); Put(0, 2, 2447, 5); Put(0, 3, 118, 2); Put(0, 4, 2488, 1); Put(1, 1, 118, 2); Put(REAGENT_BAG, 1, 6265, 1)
values.sortFromEnd = true
Sorter.Run("bags", { 0, 1, 2, REAGENT_BAG })
values.sortFromEnd = nil
Run()
Check("Start From the Last Bag fills the last bag first, from its last slot, and leaves the first bag empty",
    At(1, 4) == 118 and select(2, At(1, 4)) == 4 and At(1, 3) == 2488 and At(1, 2) == nil
    and At(0, 1) == nil and At(0, 4) == nil)
Check("special bags fill from their end too", At(2, 2) == 2447 and At(2, 1) == nil and At(REAGENT_BAG, 2) == 6265
    and At(REAGENT_BAG, 1) == 4865)
Sorter.Undo("bags")
Run()
Check("and Undo puts it back", At(0, 1) == 4865 and At(0, 2) == 2447 and At(0, 4) == 2488 and At(REAGENT_BAG, 1) == 6265
    and At(1, 4) == nil)

values.questLast = true
for _, order in ipairs({ "name", "type", "ilvl", "quality", "value" }) do
    values.sortOrder = order
    for _, reverse in ipairs({ false, true }) do
        values.sortFromEnd = reverse
        Put(0, 1, 118, 1); Put(0, 2, 2488, 1); Put(0, 3, nil); Put(0, 4, nil)
        Sorter.Run("bags", { 0 })
        Run()
        Check("quest last " .. order .. tostring(reverse), At(0, reverse and 3 or 2) == 118
            and At(0, reverse and 4 or 1) == 2488)
        Sorter.Undo("bags")
        Run()
        Check("undo " .. order .. tostring(reverse), At(0, 1) == 118 and At(0, 2) == 2488)
    end
end
Lock.Pin(118, true)
Put(0, 4, 118, 1)
Sorter.Run("bags", { 0 })
Run()
Check("pinned quest stacks stay separate", At(0, 1) == 118 and At(0, 4) == 118)

Lock.Pin(118, false)

values.questLast, values.sortFromEnd, values.sortOrder = nil, nil, nil
bags[0].size, bags[1].size = 16, 30
local ALL, LOOSE = { 0, 1, 2, REAGENT_BAG }, { 0, 1 }
local IDS = { 2447, 2449, 118, 2488, 6265, 4865 }
local function Fill(list, chance, full)
    for bag = 0, REAGENT_BAG do for slot = 1, bags[bag].size do Put(bag, slot, nil) end end
    for _, bag in ipairs(list) do
        for slot = 1, bags[bag].size do
            local id = IDS[math.random(bags[bag].family == HERB_FAMILY and 2 or #IDS)]
            if math.random() < chance then Put(bag, slot, id, full and ITEMS[id].stack or math.random(ITEMS[id].stack)) end
        end
    end
end
local function Held(list)
    local at, totals = {}, {}
    for _, bag in ipairs(list) do
        for slot = 1, bags[bag].size do
            local id, count = At(bag, slot)
            at[#at + 1] = id and id .. "x" .. count or "-"
            if id then totals[id] = (totals[id] or 0) + count end
        end
    end
    local sums = {}
    for _, id in ipairs(IDS) do sums[#sums + 1] = id .. "x" .. (totals[id] or 0) end
    return table.concat(at, " "), table.concat(sums, " ")
end
math.randomseed(7)
local worst, most = 0, 0
for _ = 1, 200 do
    Fill(LOOSE, 0.9, true)
    local was, had = Held(LOOSE)
    rounds = 0
    Sorter.Run("bags", LOOSE)
    Run()
    worst = math.max(worst, rounds)
    local sorted, have = Held(LOOSE)
    Check("nothing is lost", have == had and not Sorter.Running() and cursor == nil)
    Sorter.Undo("bags")
    Run()
    Check("Undo puts random bags back", (Held(LOOSE)) == was)
    Sorter.Run("bags", LOOSE)
    Run()
    rounds = 0
    Sorter.Run("bags", LOOSE)
    Run()
    Check("sorted bags are left alone", rounds == 0 and (Held(LOOSE)) == sorted)
end
-- The bags change under a sort: an item you pinned is looted, or a bag is gone.
for _, undo in ipairs({ false, true }) do
    for try = 1, 100 do
        Fill(LOOSE, 0.8, true)
        for _, bag in ipairs(LOOSE) do
            for slot = 1, bags[bag].size do
                if At(bag, slot) == 2447 then Put(bag, slot, nil) end
            end
        end
        if undo then
            Sorter.Run("bags", LOOSE)
            Run()
        end
        local _, had = Held(LOOSE)
        Lock.Pin(2447, true)
        if undo then Sorter.Undo("bags") else Sorter.Run("bags", LOOSE) end
        local put, size
        Run(function(pass)
            if pass ~= 1 then return end
            for slot = 1, bags[0].size do
                if try % 2 == 0 and not put and not At(0, slot) then
                    Put(0, slot, 2447, 20)
                    put = slot
                end
            end
            if try % 2 == 1 then size, bags[1].size = bags[1].size, 0 end
        end)
        bags[1].size = size or bags[1].size
        Check("the sort still ends", not Sorter.Running() and cursor == nil)
        if put then
            Check("a pinned item looted as it runs stays where it landed", At(0, put) == 2447)
            Put(0, put, nil)
        end
        Check("and nothing is lost", select(2, Held(LOOSE)) == had)
        Lock.Pin(2447, false)
    end
end
Check("full stacks are in order after two rounds of trades", worst == 2, worst)
bags[2].size, bags[REAGENT_BAG].size = 8, 8
for _ = 1, 200 do
    Fill(ALL, 0.8)
    bags[REAGENT_BAG][1] = nil
    local _, had = Held(ALL)
    rounds, printed = 0, nil
    Sorter.Run("bags", ALL)
    Run()
    local sorted, have = Held(ALL)
    most = math.max(most, rounds)
    Check("nothing is lost with special bags", have == had and not Sorter.Running() and cursor == nil and printed == nil)
    for slot = 1, bags[2].size do
        local id = At(2, slot)
        Check("a herb bag only holds herbs", not id or ITEMS[id].family == HERB_FAMILY)
    end
    Sorter.Run("bags", ALL)
    Run()
    Check("a second sort has nothing to do", (Held(ALL)) == sorted)
end
Check("and special bags take a few rounds more", most <= 12, most)
Fill(LOOSE, 0.9, true)
bags[2].size = 28
asked = 0
Sorter.Run("bags", { 0, 1, 2 })
Run()
Check("each item is asked for its family once", asked <= #IDS)

print(("PASS bags sorter: %d checks"):format(checks))
