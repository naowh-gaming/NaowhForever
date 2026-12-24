-- Mover.lua: moving many items at a pace the game takes: sell junk at a vendor, deposit or withdraw at the bank, attach to mail, all with the game's own item use (Bags.Mover).
local ns = _G.NaowhForever

local GetContainerNumSlots = C_Container.GetContainerNumSlots
local GetContainerItemInfo = C_Container.GetContainerItemInfo
local UseContainerItem = C_Container.UseContainerItem

local B = ns.Bags
local Items = B.Items

local BATCH = 6
local STEP_DELAY = 0.25
local MAIL_SLOTS = ATTACHMENTS_MAX_SEND or 12
local TEXT_SELL = ns.L("Requested sale of %d items worth %s.")
local TEXT_MOVE = ns.L("Requested transfer of %d items.")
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
    if done.onDone then done.onDone() end
end

local function MailFull()
    for i = 1, MAIL_SLOTS do
        if not HasSendMailItem(i) then return false end
    end
    return true
end

local function Match(bag, slot, test, where)
    local info = GetContainerItemInfo(bag, slot)
    if not info or info.isLocked or (where == "vendor" and info.hasNoValue) then return end
    local f = Items.Facts(bag, slot)
    if f and not f.locked and test(f) then return f end
end

function Mover.Cancel(where)
    if job and (not where or job.where == where) then Finish() end
end

local function Step(run)
    if job ~= run then return end
    if not B.On() or Mover.Where() ~= run.where or GetCursorInfo() then return Finish() end
    local moved = 0
    while run.i <= #run.items do
        local item = run.items[run.i]
        run.i = run.i + 1
        local f = Match(item.bag, item.slot, run.test, run.where)
        if f and (f.count or 1) == item.count and C_Item.GetItemGUID(item.location) == item.guid then
            if run.where == "mail" and MailFull() then return Finish() end
            UseContainerItem(item.bag, item.slot)
            if job ~= run then return end
            run.requested = run.requested + item.count
            run.value = run.value + (f.price or 0) * item.count
            moved = moved + 1
            if moved >= BATCH then return C_Timer.After(STEP_DELAY, run.resume) end
        end
    end
    Finish()
end

local function CanStart(where, test)
    return not job and test and where and where == Mover.Where() and not GetCursorInfo()
end

function Mover.Run(where, bags, test, onDone)
    if not B.On() or not CanStart(where, test) then return false end
    ns.UI.HideWidgetTooltip()
    local items = {}
    for _, bag in ipairs(bags) do
        for slot = 1, GetContainerNumSlots(bag) do
            local f = Match(bag, slot, test, where)
            if f then
                local location = ItemLocation:CreateFromBagAndSlot(bag, slot)
                local guid = C_Item.GetItemGUID(location)
                if guid then
                    items[#items + 1] = { bag = bag, slot = slot, location = location, guid = guid, count = f.count or 1 }
                end
            end
        end
    end
    local run = { items = items, test = test, where = where, i = 1, requested = 0, value = 0, onDone = onDone }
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

function Mover.Preview(where, bags, test)
    if not CanStart(where, test) then return TEXT_UNAVAILABLE end
    local free
    if where == "mail" then
        free = 0
        for i = 1, MAIL_SLOTS do
            if not HasSendMailItem(i) then free = free + 1 end
        end
    end
    local value, count, slots, known = Totals(bags, test, where, free)
    local text = TEXT_TOTALS:format(TEXT_ITEMS, count, TEXT_SLOTS, slots)
    if free then return text .. "\n" .. TEXT_FREE .. "  " .. free end
    if where ~= "vendor" or slots == 0 then return text end
    return text .. "\n" .. TEXT_PRICE .. "  " .. (known and ns.Shared.Parts.Coins(value) or TEXT_UNKNOWN)
end
