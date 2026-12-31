-- Haul.lua: moves the rest of a combined item's stacks after the one you dropped in another bag, each onto a stack with room or into an empty slot, and leaves those that don't fit (Bags.Haul).
local ns = _G.NaowhForever

local GetContainerItemInfo = C_Container.GetContainerItemInfo
local GetContainerNumSlots = C_Container.GetContainerNumSlots
local PickupContainerItem = C_Container.PickupContainerItem

local B = ns.Bags
local C = B.C
local Sorter = B.Sorter

local GIVE_UP = 3
local STACK_SIZE = 8
local SLOT_KEY = "%d:%d"
local EVENTS = { "BAG_UPDATE_DELAYED", "ITEM_LOCK_CHANGED" }

local events, job, working

local Haul = {}
B.Haul = Haul

local function Has(list, bag)
    for _, other in ipairs(list) do
        if other == bag then return true end
    end
    return false
end

function Haul.Area(bag)
    if Has(C.BANK_BAGS, bag) then return C.BANK_BAGS end
    if Has(C.ACCOUNT_BAGS, bag) then return C.ACCOUNT_BAGS end
    local pouch = B.Layout.PouchOf(bag)
    if not pouch and not Has(C.BAGS, bag) then return { bag } end
    local list = {}
    for _, other in ipairs(C.BAGS) do
        if B.Layout.PouchOf(other) == pouch then list[#list + 1] = other end
    end
    if pouch and B.Layout.PouchOf(C.REAGENT_BAG) == pouch then list[#list + 1] = C.REAGENT_BAG end
    return list
end

function Haul.Together(a, b)
    return a == b or Has(Haul.Area(a), b)
end

function Haul.Most(id)
    return select(STACK_SIZE, C_Item.GetItemInfo(id)) or 1
end

function Haul.Spot(bags, id, count, taken)
    local most = Haul.Most(id)
    for _, bag in ipairs(bags) do
        for slot = 1, GetContainerNumSlots(bag) do
            local info = GetContainerItemInfo(bag, slot)
            if info and info.itemID == id and not info.isLocked and info.stackCount + count <= most
                and not (taken and taken[SLOT_KEY:format(bag, slot)]) then
                return bag, slot
            end
        end
    end
    return Sorter.FreeSlot(bags, id, taken)
end

function Haul.Stop()
    job = nil
    if events then events:UnregisterAllEvents() end
end

local function There()
    local total = 0
    for _, bag in ipairs(job.bags) do
        for slot = 1, GetContainerNumSlots(bag) do
            local info = GetContainerItemInfo(bag, slot)
            if info and info.itemID == job.id and not (bag == job.from.bag and slot == job.from.slot) then
                total = total + info.stackCount
            end
        end
    end
    return total
end

local function Landed()
    local from = GetContainerItemInfo(job.from.bag, job.from.slot)
    if from and from.isLocked then return false end
    if not from or from.itemID ~= job.id then return There() > job.had end
    if not job.to then return false end
    local to = GetContainerItemInfo(job.to.bag, job.to.slot)
    return to ~= nil and to.itemID == job.id and not to.isLocked
end

local function Send(stack, info)
    local bag, slot = Haul.Spot(job.bags, job.id, info.stackCount, job.taken)
    if not bag then return true end
    job.taken[SLOT_KEY:format(bag, slot)] = true
    PickupContainerItem(stack.bag, stack.slot)
    PickupContainerItem(bag, slot)
    if not GetCursorInfo() then return true end
    ClearCursor()
    return false
end

local function Step()
    if GetCursorInfo() or not B.On() or Sorter.Running() or not job.alive() then return Haul.Stop() end
    if not job.landed then
        if not Landed() then return end
        job.landed = true
    end
    for i = #job.stacks, 1, -1 do
        local stack = job.stacks[i]
        local info = GetContainerItemInfo(stack.bag, stack.slot)
        if not (info and info.itemID == job.id and info.isLocked) then
            table.remove(job.stacks, i)
            if info and info.itemID == job.id and not Send(stack, info) then return Haul.Stop() end
        end
    end
    if #job.stacks == 0 then Haul.Stop() end
end

local function OnEvent()
    if working or not job then return end
    working = true
    Step()
    working = false
end

function Haul.Start(id, stacks, from, to, bags, alive)
    Haul.Stop()
    local mine = { id = id, stacks = stacks, from = from, to = to, bags = bags, alive = alive, taken = {} }
    job = mine
    job.had = There()
    if not events then
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", OnEvent)
    end
    for _, name in ipairs(EVENTS) do events:RegisterEvent(name) end
    C_Timer.After(GIVE_UP, function() if job == mine then Haul.Stop() end end)
end
