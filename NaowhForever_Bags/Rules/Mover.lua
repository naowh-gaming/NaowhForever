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
local TEXT_SOLD = ns.L("Sold %d items for %s.")
local TEXT_MOVED = ns.L("Moved %d items.")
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
    if done.where == "vendor" and done.n > 0 then
        ns.Print(TEXT_SOLD:format(done.n, ns.Shared.Parts.Coins(done.value)))
    elseif done.n > 0 then
        ns.Print(TEXT_MOVED:format(done.n))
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

local function Step()
    if not job then return end
    if Mover.Where() ~= job.where or GetCursorInfo() then return Finish() end
    local moved = 0
    while job.i <= #job.bags do
        local bag = job.bags[job.i]
        local size = GetContainerNumSlots(bag)
        while job.slot <= size do
            local slot = job.slot
            job.slot = slot + 1
            local f = Match(bag, slot, job.test, job.where)
            if f then
                if job.where == "mail" and MailFull() then return Finish() end
                local count = f.count or 1
                UseContainerItem(bag, slot)
                job.n = job.n + count
                job.value = job.value + (f.price or 0) * count
                moved = moved + 1
                if moved >= BATCH then return C_Timer.After(STEP_DELAY, Step) end
            end
        end
        job.i, job.slot = job.i + 1, 1
    end
    Finish()
end

local function CanStart(where, test)
    return not job and test and where and where == Mover.Where() and not GetCursorInfo()
end

function Mover.Run(where, bags, test, onDone)
    if not CanStart(where, test) then return false end
    ns.UI.HideWidgetTooltip()
    job = { bags = { unpack(bags) }, test = test, where = where, i = 1, slot = 1, n = 0, value = 0, onDone = onDone }
    Step()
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
