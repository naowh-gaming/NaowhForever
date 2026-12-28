-- The bulk-action preview and click use the same sources, filters and locks. A trade and the guild bank take one stack
-- at a time, each into a slot it picks, and wait for it: a refused one goes back to your bags and is not counted.
local checks = 0
local function Check(label, ok) assert(ok, label); checks = checks + 1 end
local bags = { 0, 5 }
local slots = {
    [0] = {
        { count = 4, price = 7, junk = true, complete = true },
        { count = 9, price = 1, locked = true },
        { count = 8, price = 1, isLocked = true },
        { count = 1, price = 5, complete = true },
        { count = 6, price = 0, hasNoValue = true },
    },
    [5] = { { count = 2, price = 10, junk = true, complete = true } },
}
local where, busy, cursor, combat, used, message, later = "vendor", {}, nil, false, {}
local function Available()
    for i = 1, 3 do if not busy[i] then return i end end
end
local enabled, refreshed = true, 0
local ns = {
    L = function(key) return key end, Print = function(s) message = s end,
    Bags = { On = function() return enabled end, Items = { Facts = function(bag, slot) return slots[bag][slot] end },
        BankWindow = { IsOpen = function() return where == "bank" end },
        Window = { Relayout = function() refreshed = refreshed + 1 end } },
    Shared = { Parts = { Coins = tostring } }, UI = { HideWidgetTooltip = function() end },
}
local env = setmetatable({
    _G = { NaowhForever = ns }, ATTACHMENTS_MAX_SEND = 3,
    MerchantFrame = { IsShown = function() return where == "vendor" end },
    SendMailFrame = { IsVisible = function() return where == "mail" end },
    HasSendMailItem = function(i) return busy[i] end,
    GetCursorInfo = function() return cursor end, InCombatLockdown = function() return combat end,
    C_Timer = { After = function(_, fn) later = fn end },
    ItemLocation = { CreateFromBagAndSlot = function(_, bag, slot) return { bag, slot } end },
    C_Item = { GetItemGUID = function(at) return tostring(slots[at[1]][at[2]]) end },
    C_Container = {
        GetContainerNumSlots = function(bag) return #slots[bag] end,
        GetContainerItemInfo = function(bag, slot) return slots[bag][slot] end,
        UseContainerItem = function(bag, slot)
            if where == "mail" then busy[assert(Available())] = true end
            used[#used + 1] = slots[bag][slot]
        end,
    },
}, { __index = _G })
for _, path in ipairs({ "Shared/Game/Search.lua", "NaowhForever_Bags/Rules/Mover.lua" }) do
    setfenv(assert(loadfile(path)), env)()
end
local Mover = ns.Bags.Mover
local match = ns.Shared.Search.Matcher("count>=2")
local function Tip() return Mover.Preview(where, bags, match) end
Check("vendor excludes both locks and unsellable items", Tip() == "Items  6    Slots  2\nVendor Price  48")
Check("junk sell total agrees", Mover.JunkValue(bags) == 48)
Check("hover sends nothing", #used == 0 and not Mover.Busy())
Mover.Run(where, bags, match)
Check("click sells the two matching stacks", #used == 2 and used[1] == slots[0][1] and used[2] == slots[5][1])
Check("the bag window hears that it is over, whoever started it", refreshed == 1)
Check("the message counts individual items", message == "Requested sale of 6 items worth 48.")
slots[0][1].complete = false
Check("pending prices are not shown as final", Tip():find("Unknown", 1, true) and Mover.JunkValue(bags) == nil)
where, used = "bank", {}
Check("no vendor restriction at bank", Tip() == "Items  12    Slots  3")
Check("stale sell action cannot deposit", not Mover.Run("vendor", bags, match) and #used == 0)
Check("no search cannot move anything", not Mover.Run(where, bags, nil))
cursor = "item"
Check("cursor blocks preview and move", Tip() == "Unavailable" and not Mover.Run(where, bags, match))
cursor, combat = nil, true
Check("combat blocks preview and move", Tip() == "Unavailable" and not Mover.Run(where, bags, match))
combat, where, busy = false, "mail", { [1] = true, [3] = true }
Check("one free attachment takes the first stack", Tip() == "Items  4    Slots  1\nFree Slots  1")
Mover.Run(where, bags, match)
Check("mail stops at capacity", #used == 1 and used[1] == slots[0][1] and message == "Requested transfer of 4 items.")
Check("a full mail has zero room", Tip() == "Items  0    Slots  0\nFree Slots  0")
busy, used, slots[0][1].soulbound = {}, {}, true
Check("mail counts and attaches nothing soulbound", Tip() == "Items  8    Slots  2\nFree Slots  3"
    and Mover.Run(where, bags, match) and #used == 2 and used[1] == slots[0][5] and used[2] == slots[5][1])
slots[0][1].soulbound = nil
Check("a count gives every match and what they sell for", Mover.Count("bank", bags, match) == 12
    and select(2, Mover.Count("vendor", { 5 }, match)) == 20 and select(2, Mover.Count("vendor", bags, match)) == nil)
where, used = "bank", {}
for i = 1, 8 do slots[0][i] = { count = 2 } end
Mover.Run(where, bags, match)
Check("pacing still counts slots", #used == 6 and later and Mover.Busy() and Tip() == "Unavailable")
where = "vendor"
later()
Check("the next batch stops if the destination changes", #used == 6 and not Mover.Busy())
local function Batch()
    where, used = "vendor", {}
    for i = 1, 10 do slots[0][i] = { count = 2 } end
    assert(Mover.Run(where, { 0 }, match))
    assert(#used == 6)
    return later
end
local resume = Batch()
slots[0][7] = { count = 2 }
slots[0][8].count = 3
slots[0][9].locked = true
resume()
Check("only unchanged stacks move", #used == 7 and used[7] == slots[0][10])
resume = Batch()
enabled = false
resume()
Check("disable cancels the batch", #used == 6 and not Mover.Busy())
enabled = true
resume = Batch()
Mover.Cancel("vendor")
local current = Batch()
resume()
Check("old timer cannot advance a new batch", #used == 6)
current()
Check("new batch resumes once", #used == 10)
-- Trade and guild bank: a picked up stack is on the cursor and locked until its slot takes it.
local clock, trade, tab, refuses, said = 0, {}, {}, {}, {}
local canPut, shownTab = true, 1
ns.Print = function(text) said[#said + 1] = text end
local origin
env.GetTime = function() return clock end
env.GetCursorInfo = function() if origin then return "item", origin.id end end
env.ClearCursor = function() origin.isLocked, origin = nil, nil end
env.C_Container.PickupContainerItem = function(bag, slot)
    assert(not origin, "picked up with a stack on the cursor")
    origin = slots[bag][slot]
    origin.isLocked = true
end
env.C_Container.UseContainerItem = function() error("used an item") end
env.TradeFrame = { IsShown = function() return where == "trade" end }
env.GetTradePlayerItemInfo = function(i) return trade[i] and "item" or nil end
env.ClickTradeButton = function(i)
    assert(not trade[i], "clicked a taken trade slot")
    if refuses[origin.id] then return end
    trade[i], origin = origin, nil
end
ns.Bags.GuildBank = {
    IsOpen = function() return where == "guild" end, CanPut = function() return canPut end, Tab = function() return shownTab end,
    Free = function() return 3 end,
    Count = function(i) return tab[i] and tab[i].count or 0 end,
    Room = function(_, taken)
        for i = 1, 3 do if not (taken[i] or tab[i]) then return i end end
    end,
    Put = function(i)
        assert(not tab[i], "put on a taken slot")
        if refuses[origin.id] then return end
        tab[i], origin = origin, nil
    end,
}
setfenv(assert(loadfile("NaowhForever_Bags/Rules/Mover.lua")), env)()
Mover = ns.Bags.Mover
local function Fill(n)
    slots[0], slots[5], said, later = {}, {}, {}, nil
    for i = 1, n do slots[0][i] = { id = i, count = 2, link = "item:" .. i } end
end
local function Tick(seconds)
    clock = clock + (seconds or 0.25)
    local due = later
    later = nil
    if due then due() end
end
local function Placed(list)
    local n = 0
    for _ in pairs(list) do n = n + 1 end
    return n
end

where, busy = "trade", {}
Fill(9)
slots[0][1].isBound, slots[0][2].locked = true, true
trade[2] = {}
Check("a trade counts what is tradable and fits", Tip() == "Items  10    Slots  5\nFree Slots  5")
Check("Trade Matches starts", Mover.Run(where, bags, match) and Placed(trade) == 2)
Tick()
Check("and adds a stack at a time", Placed(trade) == 3 and trade[1] == slots[0][3] and trade[3] == slots[0][4])
for _ = 1, 9 do Tick() end
Check("until the trade is full, saying what stayed", Placed(trade) == 6 and not Mover.Busy()
    and said[1] == "Requested transfer of 10 items." and said[2] == "2 stacks didn't fit.")
Check("bound and protected items stay", not slots[0][1].isLocked and not slots[0][2].isLocked and not origin)

trade = {}
Fill(3)
refuses[1] = true
Mover.Run(where, bags, match)
Check("one the trade won't take", origin == slots[0][1])
for _ = 1, 5 do Tick() end
Check("goes back to your bags, and the rest go in from the first slot", not origin and not slots[0][1].isLocked
    and trade[1] == slots[0][2] and trade[2] == slots[0][3] and said[1] == "Requested transfer of 4 items." and #said == 1)
refuses = {}

local function Arrive()
    for _, item in pairs(tab) do
        for i = 1, #slots[0] do if slots[0][i] == item then slots[0][i] = false end end
    end
end
env.C_Container.GetContainerItemInfo = function(bag, slot) return slots[bag][slot] or nil end
where = "guild"
Fill(5)
Check("the guild bank shows the tab's room", Tip() == "Items  10    Slots  5\nFree Slots  3")
Mover.Run(where, bags, match)
Tick()
Check("a stack on its way holds the next one", Placed(tab) == 1 and Mover.Busy())
Arrive()
Tick()
Check("which goes once it has arrived", Placed(tab) == 2)
for _ = 1, 5 do Arrive() Tick() end
Check("a full tab ends it, saying what stayed", Placed(tab) == 3 and not Mover.Busy()
    and said[1] == "Requested transfer of 6 items." and said[2] == "2 stacks didn't fit.")

tab = {}
Fill(3)
Mover.Run(where, bags, match)
Tick(3)
Check("one that never leaves isn't waited for past two seconds", Placed(tab) == 2 and Mover.Busy())
Arrive()
shownTab = 2
Tick()
Check("another tab stops it", Placed(tab) == 2 and not Mover.Busy())

tab, shownTab = {}, 1
Fill(3)
local stack, late = 5, 0
local Guild = ns.Bags.GuildBank
local Room, Put, Count = Guild.Room, Guild.Put, Guild.Count
Guild.Count = function() return stack end
Guild.Room = function(f, taken) if not taken[1] and stack + f.count <= 11 then return 1 end end
Guild.Put = function()
    late, origin = late + origin.count, nil
end
local function Leaves()
    for i = 1, #slots[0] do if slots[0][i] and slots[0][i].isLocked then slots[0][i] = false end end
end
Mover.Run(where, bags, match)
Leaves()
Tick()
Check("a stack that left waits until the tab shows it", late == 2 and Mover.Busy())
for _ = 1, 8 do
    stack = 5 + late
    Tick()
    Leaves()
end
Check("then the next goes on the same one while it has room", late == 6 and stack == 11 and not Mover.Busy()
    and #said == 1 and said[1] == "Requested transfer of 6 items.")
Guild.Room, Guild.Put, Guild.Count = Room, Put, Count

canPut, said = false, {}
Check("a tab you can't put items in says so", Tip() == "You can't put items in this guild bank tab right now."
    and not Mover.Run(where, bags, match) and said[1] == Tip())
print(("test-bags-mover: %d checks passed"):format(checks))
