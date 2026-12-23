-- The bulk-action preview and click use the same sources, filters and locks.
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
local ns = {
    L = function(key) return key end, Print = function(s) message = s end,
    Bags = { Items = { Facts = function(bag, slot) return slots[bag][slot] end },
        BankWindow = { IsOpen = function() return where == "bank" end } },
    Shared = { Parts = { Coins = tostring } }, UI = { HideWidgetTooltip = function() end },
}
local env = setmetatable({
    _G = { NaowhForever = ns }, ATTACHMENTS_MAX_SEND = 3,
    MerchantFrame = { IsShown = function() return where == "vendor" end },
    SendMailFrame = { IsVisible = function() return where == "mail" end },
    HasSendMailItem = function(i) return busy[i] end,
    GetCursorInfo = function() return cursor end, InCombatLockdown = function() return combat end,
    C_Timer = { After = function(_, fn) later = fn end },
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
Check("the message counts individual items", message == "Sold 6 items for 48.")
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
Check("mail stops at capacity", #used == 1 and used[1] == slots[0][1] and message == "Moved 4 items.")
Check("a full mail has zero room", Tip() == "Items  0    Slots  0\nFree Slots  0")
where, used = "bank", {}
for i = 1, 8 do slots[0][i] = { count = 2 } end
Mover.Run(where, bags, match)
Check("pacing still counts slots", #used == 6 and later and Mover.Busy() and Tip() == "Unavailable")
where = "vendor"
later()
Check("the next batch stops if the destination changes", #used == 6 and not Mover.Busy())
print(("test-bags-mover: %d checks passed"):format(checks))
