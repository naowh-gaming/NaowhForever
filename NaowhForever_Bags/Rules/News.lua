-- News.lua: which items count as new, from when they reach your bags until the bags close, a time you pick has passed or you clear them (Bags.News).
local ns = _G.NaowhForever

local GetContainerNumSlots = C_Container.GetContainerNumSlots
local GetContainerItemID = C_Container.GetContainerItemID
local IsNewItem, RemoveNewItem = C_NewItems.IsNewItem, C_NewItems.RemoveNewItem
local GetItemGUID = C_Item.GetItemGUID
local GetItemInfoInstant = C_Item.GetItemInfoInstant

local B = ns.Bags
local S = B.Settings

local KEEP, KINDS = "newKeep", "newKinds"
local CLASS_ID = 6
local GEAR = { [Enum.ItemClass.Weapon] = true, [Enum.ItemClass.Armor] = true }
local LASTS = { close = 0, ten = 600, hour = 3600, clear = math.huge }
local UNSEEN = 0
local BANK = {}
for _, list in ipairs({ B.C.BANK_BAGS, B.C.ACCOUNT_BAGS }) do
    for _, bag in ipairs(list) do BANK[bag] = true end
end

local listeners = {}
local spot, held

local News = {}
B.News = News

local function Held()
    if held then return held end
    local mine = ns.Shared.Inventory.Mine()
    if not mine then return {} end
    if type(mine.newItems) ~= "table" then mine.newItems = {} end
    held = mine.newItems
    return held
end

local function Guid(bag, slot)
    spot = spot or ItemLocation:CreateEmpty()
    spot:SetBagAndSlot(bag, slot)
    return GetItemGUID(spot)
end

local function Lasts()
    return LASTS[S.Get(KEEP)] or LASTS.close
end

local function Drop(bag, slot, guid)
    if IsNewItem(bag, slot) then RemoveNewItem(bag, slot) end
    Held()[guid] = nil
    local mine = S.Get(KINDS) and ns.Shared.Inventory.Mine()
    if mine and type(mine.carried) == "table" then mine.carried[GetContainerItemID(bag, slot)] = true end
end

local function Carried(bag, slot)
    if not S.Get(KINDS) then return false end
    local mine = ns.Shared.Inventory.Mine()
    local carried = mine and mine.carried
    local id = GetContainerItemID(bag, slot)
    return id ~= nil and type(carried) == "table" and carried[id] == true and not GEAR[select(CLASS_ID, GetItemInfoInstant(id))]
end

function News.Is(bag, slot)
    if BANK[bag] then return false end
    local new, list = IsNewItem(bag, slot), Held()
    if not new and next(list) == nil then return false end
    local guid = Guid(bag, slot)
    if not guid then return new == true end
    if new and not list[guid] and not Carried(bag, slot) then list[guid] = UNSEEN end
    return list[guid] ~= nil
end

function News.Closed(bag, slot)
    if not GetContainerItemID(bag, slot) then return end
    if not News.Is(bag, slot) then
        if not BANK[bag] and IsNewItem(bag, slot) then RemoveNewItem(bag, slot) end
        return
    end
    local guid = Guid(bag, slot)
    if Lasts() == LASTS.close then return Drop(bag, slot, guid) end
    local list = Held()
    if list[guid] == UNSEEN then list[guid] = time() end
end

function News.Age(bags)
    local list = Held()
    if next(list) == nil then return end
    local here, now, lasts = {}, time(), Lasts()
    for bag in pairs(bags) do
        for slot = 1, GetContainerNumSlots(bag) do
            local guid = GetContainerItemID(bag, slot) and Guid(bag, slot)
            local since = guid and list[guid]
            if since and since ~= UNSEEN and since + lasts <= now then
                Drop(bag, slot, guid)
            elseif since then
                here[guid] = true
            end
        end
    end
    for guid in pairs(list) do
        if not here[guid] then list[guid] = nil end
    end
end

function News.Any(bags)
    for bag in pairs(bags) do
        for slot = 1, GetContainerNumSlots(bag) do
            if GetContainerItemID(bag, slot) and News.Is(bag, slot) then return true end
        end
    end
    return false
end

function News.Clear(bags, ids)
    for bag in pairs(bags) do
        for slot = 1, GetContainerNumSlots(bag) do
            local id = GetContainerItemID(bag, slot)
            if id and (not ids or ids[id]) and News.Is(bag, slot) then Drop(bag, slot, Guid(bag, slot)) end
        end
    end
    for i = 1, #listeners do listeners[i]() end
end

function News.Remember(bags)
    local mine = S.Get(KINDS) and ns.Shared.Inventory.Mine()
    if not mine then return end
    mine.carried = {}
    for bag in pairs(bags) do
        for slot = 1, GetContainerNumSlots(bag) do
            local id = GetContainerItemID(bag, slot)
            if id and not News.Is(bag, slot) then mine.carried[id] = true end
        end
    end
end

function News.OnChange(fn)
    listeners[#listeners + 1] = fn
end
