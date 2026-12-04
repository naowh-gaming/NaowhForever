-- BulkBuy.lua: Shift-click a vendor item to buy any amount, not just one stack.
local ns = _G.NaowhForever

local S = ns.QoLSettings

local AMOUNT_LETTERS = 6
local ANY_FAMILY = 0

local TEXT_ASK = ns.L("Buy how many %s? Up to %d.")
local TEXT_TOTAL = ns.L("Total %s")
local TEXT_TOO_MANY = ns.L("You can buy up to %d.")
local TEXT_BUY = ns.L("Buy")
local TEXT_BOUGHT = ns.L("Bought %dx %s for %s.")

local hooked, opened

local function On()
    return S.Get("enabled") and S.Get("bulkBuy") and not ns.GamepadStandDown()
end

local function Fits(bag, family)
    local _, bagFamily = C_Container.GetContainerNumFreeSlots(bag)
    return not bagFamily or bagFamily == ANY_FAMILY or bit.band(bagFamily, family) ~= 0
end

local function BagRoom(itemID, stackSize)
    local family = C_Item.GetItemFamily(itemID) or ANY_FAMILY
    local room = 0
    for bag = BACKPACK_CONTAINER, NUM_BAG_SLOTS do
        if Fits(bag, family) then
            for slot = 1, C_Container.GetContainerNumSlots(bag) do
                local info = C_Container.GetContainerItemInfo(bag, slot)
                if not info then
                    room = room + stackSize
                elseif info.itemID == itemID then
                    room = room + math.max(stackSize - info.stackCount, 0)
                end
            end
        end
    end
    return room
end

local function Most(info, itemID, bundle, stackSize)
    local bundles = math.floor(BagRoom(itemID, stackSize) / bundle)
    if info.price > 0 then bundles = math.min(bundles, math.floor(GetMoney() / info.price)) end
    if info.numAvailable >= 0 then bundles = math.min(bundles, info.numAvailable) end
    return math.max(bundles, 0) * bundle
end

local function Buy(index, itemID, amount, bundle, perBuy, price)
    if GetMerchantItemID(index) ~= itemID then return end
    local left = amount
    while left > 0 do
        local count = math.min(left, perBuy)
        BuyMerchantItem(index, count)
        left = left - count
    end
    ns.Print(TEXT_BOUGHT:format(amount, GetMerchantItemLink(index) or "",
        C_CurrencyInfo.GetCoinTextureString(amount / bundle * price)))
end

local function Ask(split, index, itemID, info)
    local bundle = math.max(info.stackCount, 1)
    local maxStack = GetMerchantItemMaxStack(index)
    local stackSize = math.max(C_Item.GetItemMaxStackSizeByID(itemID) or maxStack, 1)
    local perBuy = math.max(math.floor(maxStack / bundle), 1) * bundle
    local most = Most(info, itemID, bundle, stackSize)
    if most <= perBuy then return end
    split:Hide()
    local function Amount(text)
        local typed = tonumber(text)
        if not typed or typed < bundle or typed > most then return end
        return math.floor(typed / bundle) * bundle
    end
    local function Typed(text)
        local amount = Amount(text)
        if amount then return TEXT_TOTAL:format(C_CurrencyInfo.GetCoinTextureString(amount / bundle * info.price)) end
        if (tonumber(text) or 0) > most then return TEXT_TOO_MANY:format(most) end
        return ""
    end
    local function Accept(text)
        local amount = Amount(text)
        if amount then Buy(index, itemID, amount, bundle, perBuy, info.price) end
    end
    ns.PromptText(TEXT_ASK:format(info.name or "", most), tostring(math.min(perBuy, most)), AMOUNT_LETTERS,
        Accept, TEXT_BUY, true, Typed)
end

local function OnModifiedClick(button)
    local fresh = opened == button
    opened = nil
    if not (fresh and On()) then return end
    local split = StackSplitFrame
    if not (split:IsShown() and split.owner == button) or (split.down and next(split.down)) then return end
    local index = button:GetID()
    local itemID = GetMerchantItemID(index)
    local info = itemID and C_MerchantFrame.GetItemInfo(index)
    if not info or info.hasExtendedCost or info.currencyID then return end
    Ask(split, index, itemID, info)
end

local function Apply()
    if hooked or not On() then return end
    hooked = true
    hooksecurefunc(StackSplitFrame, "OpenStackSplitFrame", function(_, _, owner) opened = owner end)
    hooksecurefunc("MerchantItemButton_OnModifiedClick", OnModifiedClick)
end

hooksecurefunc(S, "Set", function(key)
    if key == "enabled" or key == "bulkBuy" then Apply() end
end)
ns.OnApply(Apply)

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", Apply)
