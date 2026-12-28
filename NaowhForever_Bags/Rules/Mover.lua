-- Mover.lua: moving many items at a pace the game takes: sell junk at a vendor, deposit or withdraw at the bank and attach to mail with the game's own item use, and put items in a trade or the guild bank (Bags.Mover).
local ns = _G.NaowhForever

local GetContainerNumSlots = C_Container.GetContainerNumSlots
local GetContainerItemInfo = C_Container.GetContainerItemInfo
local UseContainerItem = C_Container.UseContainerItem
local PickupContainerItem = C_Container.PickupContainerItem

local B = ns.Bags
local Items = B.Items

local BATCH = 6
local STEP_DELAY = 0.25
local GIVE_UP = 2
local MAIL_SLOTS = ATTACHMENTS_MAX_SEND or 12
local TRADE_SLOTS = MAX_TRADABLE_ITEMS or 6
local PLACED = { trade = true, guild = true }
local TEXT_SELL = ns.L("Requested sale of %d items worth %s.")
local TEXT_MOVE = ns.L("Requested transfer of %d items.")
local TEXT_NO_ROOM = ns.L("%d stacks didn't fit.")
local TEXT_NO_PUT = ns.L("You can't put items in this guild bank tab right now.")
local TEXT_ITEMS = ns.L("Items")
local TEXT_SLOTS = ns.L("Slots")
local TEXT_FREE = ns.L("Free Slots")
local TEXT_PRICE = ns.L("Vendor Price")
local TEXT_UNKNOWN = ns.L("Unknown")
local TEXT_UNAVAILABLE = ns.L("Unavailable")
local TEXT_TOTALS = "%s  %d    %s  %d"

local job

local Mover = {}
B.Mover = Mover

function Mover.Where()
    if InCombatLockdown() then return nil end
    if MerchantFrame and MerchantFrame:IsShown() then return "vendor" end
    if B.BankWindow and B.BankWindow.IsOpen() then return "bank" end
    if SendMailFrame and SendMailFrame:IsVisible() then return "mail" end
    if TradeFrame and TradeFrame:IsShown() then return "trade" end
    if B.GuildBank and B.GuildBank.IsOpen() then return "guild" end
    return nil
end

function Mover.Busy()
    return job ~= nil
end

local function Finish()
    local done = job
    job = nil
    if not done then return end
    if done.where == "vendor" and done.requested > 0 then
        ns.Print(TEXT_SELL:format(done.requested, ns.Shared.Parts.Coins(done.value)))
    elseif done.requested > 0 then
        ns.Print(TEXT_MOVE:format(done.requested))
    end
    if done.noRoom > 0 then ns.Print(TEXT_NO_ROOM:format(done.noRoom)) end
    if done.onDone then done.onDone() end
    B.Window.Relayout()
end

local function MailFull()
    for i = 1, MAIL_SLOTS do
        if not HasSendMailItem(i) then return false end
    end
    return true
end

local function TradeSlots(used)
    local first, free = nil, 0
    for i = 1, TRADE_SLOTS do
        if not used[i] and not GetTradePlayerItemInfo(i) then
            first, free = first or i, free + 1
        end
    end
    return first, free
end

local function Match(bag, slot, test, where)
    local info = GetContainerItemInfo(bag, slot)
    if not info or info.isLocked or (where == "vendor" and info.hasNoValue) or (PLACED[where] and info.isBound) then return end
    local f = Items.Facts(bag, slot)
    if f and not f.locked and not (where == "mail" and f.soulbound) and test(f) then return f end
end

function Mover.Cancel(where)
    if job and (not where or job.where == where) then Finish() end
end

local function Place(run, item, f)
    local slot
    if run.where == "trade" then slot = TradeSlots(run.used) else slot = B.GuildBank.Room(f, run.used) end
    if not slot then return false end
    run.used[slot], run.sent, run.to, run.at = true, item, slot, GetTime()
    if run.where == "guild" then run.before = B.GuildBank.Count(slot) end
    PickupContainerItem(item.bag, item.slot)
    if run.where == "trade" then ClickTradeButton(slot) else B.GuildBank.Put(slot) end
    return true
end

local function Landed(run, item)
    local info = GetContainerItemInfo(item.bag, item.slot)
    if run.where == "trade" then return info ~= nil and info.isLocked end
    return info == nil or C_Item.GetItemGUID(item.location) ~= item.guid
end

local function Waits(run)
    local item = run.sent
    if not item then return false end
    local kind, id = GetCursorInfo()
    local refused = kind == "item" and id == item.id
    if refused then ClearCursor() end
    local landed = not refused and Landed(run, item)
    local shown = run.where ~= "guild" or B.GuildBank.Count(run.to) ~= run.before
    if not (refused or (landed and shown)) and GetTime() - run.at < GIVE_UP then return true end
    if landed then run.requested = run.requested + item.count end
    if refused or (run.where == "guild" and landed and shown) then run.used[run.to] = nil end
    run.sent = nil
    return false
end

local function Step(run)
    if job ~= run then return end
    if not B.On() or Mover.Where() ~= run.where or (run.tab and run.tab ~= B.GuildBank.Tab()) then return Finish() end
    if Waits(run) then return C_Timer.After(STEP_DELAY, run.resume) end
    if GetCursorInfo() then return Finish() end
    local moved = 0
    while run.i <= #run.items do
        local item = run.items[run.i]
        run.i = run.i + 1
        local f = Match(item.bag, item.slot, run.test, run.where)
        if f and (f.count or 1) == item.count and C_Item.GetItemGUID(item.location) == item.guid then
            if run.where == "mail" and MailFull() then return Finish() end
            if PLACED[run.where] then
                if Place(run, item, f) then return C_Timer.After(STEP_DELAY, run.resume) end
                run.noRoom = run.noRoom + 1
            else
                UseContainerItem(item.bag, item.slot)
                if job ~= run then return end
                run.requested = run.requested + item.count
                run.value = run.value + (f.price or 0) * item.count
                moved = moved + 1
                if moved >= BATCH then return C_Timer.After(STEP_DELAY, run.resume) end
            end
        end
    end
    Finish()
end

local function CanStart(where, test)
    return not job and test and where and where == Mover.Where() and not GetCursorInfo()
end

function Mover.Run(where, bags, test, onDone)
    if not B.On() or not CanStart(where, test) then return false end
    if where == "guild" and not B.GuildBank.CanPut() then
        ns.Print(TEXT_NO_PUT)
        return false
    end
    ns.UI.HideWidgetTooltip()
    local items = {}
    for _, bag in ipairs(bags) do
        for slot = 1, GetContainerNumSlots(bag) do
            local f = Match(bag, slot, test, where)
            if f then
                local location = ItemLocation:CreateFromBagAndSlot(bag, slot)
                local guid = C_Item.GetItemGUID(location)
                if guid then
                    items[#items + 1] = { bag = bag, slot = slot, location = location, guid = guid, id = f.id,
                        count = f.count or 1 }
                end
            end
        end
    end
    local run = { items = items, test = test, where = where, i = 1, requested = 0, value = 0, onDone = onDone,
        used = {}, noRoom = 0, tab = where == "guild" and B.GuildBank.Tab() or nil }
    run.resume = function() Step(run) end
    job = run
    Step(run)
    return true
end

function Mover.Junk(f)
    return f.junk == true and not f.noValue
end

local function Totals(bags, test, where, limit)
    local value, count, slots, known = 0, 0, 0, true
    for _, bag in ipairs(bags) do
        for slot = 1, GetContainerNumSlots(bag) do
            if slots == limit then return value, count, slots, known end
            local f = Match(bag, slot, test, where)
            if f then
                local n = f.count or 1
                count, slots = count + n, slots + 1
                if not f.complete then known = false end
                value = value + (f.price or 0) * n
            end
        end
    end
    return value, count, slots, known
end

function Mover.JunkValue(bags)
    local value, _, _, known = Totals(bags, Mover.Junk, "vendor")
    if known then return value end
end

function Mover.Count(where, bags, test)
    local value, count, _, known = Totals(bags, test, where)
    return count, known and value or nil
end

function Mover.Preview(where, bags, test)
    if not CanStart(where, test) then return TEXT_UNAVAILABLE end
    if where == "guild" and not B.GuildBank.CanPut() then return TEXT_NO_PUT end
    local free
    if where == "mail" then
        free = 0
        for i = 1, MAIL_SLOTS do
            if not HasSendMailItem(i) then free = free + 1 end
        end
    elseif where == "trade" then
        free = select(2, TradeSlots({}))
    end
    local value, count, slots, known = Totals(bags, test, where, free)
    local text = TEXT_TOTALS:format(TEXT_ITEMS, count, TEXT_SLOTS, slots)
    if where == "guild" then free = B.GuildBank.Free() end
    if free then return text .. "\n" .. TEXT_FREE .. "  " .. free end
    if where ~= "vendor" or slots == 0 then return text end
    return text .. "\n" .. TEXT_PRICE .. "  " .. (known and ns.Shared.Parts.Coins(value) or TEXT_UNKNOWN)
end
