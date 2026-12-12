-- BagBar.lua: a row of bag slots with how full each is: hover lights a bag's items, a click shows only that bag, and bags drag on and off.
local ns = _G.NaowhForever

local GetContainerNumSlots = C_Container.GetContainerNumSlots
local GetContainerNumFreeSlots = C_Container.GetContainerNumFreeSlots
local GetContainerItemInfo = C_Container.GetContainerItemInfo
local ContainerIDToInventoryID = C_Container.ContainerIDToInventoryID
local PickupContainerItem = C_Container.PickupContainerItem

local B = ns.Bags
local C = B.C
local T = ns.THEME

local COUNT_SIZE = 10
local EDGE_OUT = 1
local TEXT_SHOW_ONE = ns.L("Click to show only this bag.")
local TEXT_SHOW_ALL = ns.L("Click to show every bag.")
local TEXT_KEYRING_TIP = ns.L("Click to show your keyring.")
local TEXT_EMPTY = ns.L("Empty bag slot")
local TEXT_BACKPACK = ns.L("Backpack")
local TEXT_KEYRING = ns.L("Keyring")
local TEXT_BANK = ns.L("Bank")
local TEXT_UNBOUGHT = ns.L("Not bought yet")
local TEXT_BUY_TIP = ns.L("Click to buy this bank slot.")
local TEXT_BUY_ASK = ns.L("Buy the next bank slot for %s?")
local TEXT_IGNORE = ns.L("Ignore in Sort")
local TEXT_MENU_TIP = ns.L("Right-click for more.")
local KIND_BACKPACK, KIND_BAG, KIND_BANK, KIND_KEYRING = "backpack", "bag", "bank", "keyring"
local BANK_SLOTS = Enum.BagIndex.Characterbanktab

local BagBar = {}
B.BagBar = BagBar

local function NextSlotCost()
    local data = C_Bank.FetchNextPurchasableBankTabData(Enum.BankType.Character)
    return data and data.tabCost
end

local function Buy()
    local cost = NextSlotCost()
    if not cost then return end
    ns.Confirm(TEXT_BUY_ASK:format(ns.Shared.Parts.Coins(cost)), function()
        C_Bank.PurchaseBankTab(Enum.BankType.Character)
    end)
end

local function Menu(button)
    if button.kind == KIND_KEYRING or button.size == 0 then return end
    local bag = button.bag
    ns.ContextMenu(button, function(_, root)
        root:CreateCheckbox(TEXT_IGNORE, function() return B.Sorter.Ignored(bag) end,
            function() B.Sorter.SetIgnored(bag, not B.Sorter.Ignored(bag)) end)
    end)
end

local function Holding()
    return GetCursorInfo() == "item"
end

local function Put(button)
    if button.kind == KIND_BACKPACK then
        PutItemInBackpack()
    elseif button.kind == KIND_BAG then
        PutItemInBag(button.inv)
    elseif button.kind == KIND_BANK and button.bankSlot then
        PickupContainerItem(BANK_SLOTS, button.bankSlot)
    end
end

local function Pickup(button)
    if button.kind == KIND_BAG then
        PickupBagFromSlot(button.inv)
    elseif button.kind == KIND_BANK and button.bankSlot then
        PickupContainerItem(BANK_SLOTS, button.bankSlot)
    end
end

local function OnClick(button, mouse)
    if Holding() then return Put(button) end
    if mouse == "RightButton" then return Menu(button) end
    if button.kind == KIND_BANK and not button.bought then return Buy() end
    button.bar.onPick(button.bag, button.kind)
end

local function OnEnter(button)
    GameTooltip:SetOwner(button, "ANCHOR_BOTTOM")
    if button.kind == KIND_BAG and GetInventoryItemTexture("player", button.inv) then
        GameTooltip:SetInventoryItem("player", button.inv)
    elseif button.kind == KIND_BANK and button.bankSlot and GetContainerItemInfo(BANK_SLOTS, button.bankSlot) then
        GameTooltip:SetBagItem(BANK_SLOTS, button.bankSlot)
    elseif button.kind == KIND_BACKPACK then
        GameTooltip:SetText(TEXT_BACKPACK)
    elseif button.kind == KIND_KEYRING then
        GameTooltip:SetText(TEXT_KEYRING)
    elseif button.kind == KIND_BANK then
        GameTooltip:SetText(button.bought and TEXT_BANK or TEXT_UNBOUGHT)
    else
        GameTooltip:SetText(TEXT_EMPTY)
    end
    if button.kind == KIND_KEYRING then
        GameTooltip:AddLine(TEXT_KEYRING_TIP, 1, 1, 1, true)
    elseif button.kind == KIND_BANK and not button.bought then
        GameTooltip:AddLine(TEXT_BUY_TIP, 1, 1, 1, true)
    elseif button.size > 0 then
        GameTooltip:AddLine(button.bar.only == button.bag and TEXT_SHOW_ALL or TEXT_SHOW_ONE, 1, 1, 1, true)
        GameTooltip:AddLine(TEXT_MENU_TIP, 1, 1, 1, true)
    end
    GameTooltip:Show()
    if button.size > 0 and button.kind ~= KIND_KEYRING then button.bar.onHover(button.bag) end
end

local function OnLeave(button)
    GameTooltip:Hide()
    button.bar.onHover(nil)
end

local function New(bar)
    local button = CreateFrame("Button", nil, bar)
    button:SetSize(C.BAR_SLOT, C.BAR_SLOT)
    button.bar = bar
    ns.Solid(button, "BACKGROUND", T.panel, 1):SetAllPoints()
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetAllPoints()
    button.count = ns.Font(button, COUNT_SIZE, "OUTLINE", T.fg)
    button.count:SetPoint("BOTTOMRIGHT", -1, 1)
    button.edge = CreateFrame("Frame", nil, button)
    button.edge:SetPoint("TOPLEFT", -EDGE_OUT, EDGE_OUT)
    button.edge:SetPoint("BOTTOMRIGHT", EDGE_OUT, -EDGE_OUT)
    ns.Border(button.edge, T.accent)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetScript("OnClick", OnClick)
    button:SetScript("OnEnter", OnEnter)
    button:SetScript("OnLeave", OnLeave)
    button:SetScript("OnDragStart", Pickup)
    button:SetScript("OnReceiveDrag", Put)
    return button
end

function BagBar.New(parent, onPick, onHover)
    local bar = CreateFrame("Frame", nil, parent)
    bar.buttons, bar.onPick, bar.onHover = {}, onPick, onHover
    bar:SetHeight(C.BAR_SLOT)
    return bar
end

local function Icon(button)
    if button.kind == KIND_BACKPACK then return C.BACKPACK_ICON end
    if button.kind == KIND_KEYRING then return C.KEYRING_ICON end
    if button.kind == KIND_BAG then return GetInventoryItemTexture("player", button.inv) or C.EMPTY_BAG_ICON end
    local info = button.bankSlot and GetContainerItemInfo(BANK_SLOTS, button.bankSlot)
    if info then return info.iconFileID end
    return button.bankSlot and C.EMPTY_BAG_ICON or C.BANK_ICON
end

local function Paint(button)
    button.icon:SetTexture(Icon(button))
    button.icon:SetDesaturated(button.kind == KIND_BANK and not button.bought)
    local size = button.kind == KIND_KEYRING and 0 or GetContainerNumSlots(button.bag)
    button.size = size
    if size > 0 then
        button.count:SetText(size - (GetContainerNumFreeSlots(button.bag) or 0) .. "/" .. size)
    else
        button.count:SetText("")
    end
    button.edge:SetShown(button.bar.only == button.bag)
end

local function Kind(bag)
    if bag == Enum.BagIndex.Backpack then return KIND_BACKPACK end
    if bag == C.KEYRING then return KIND_KEYRING end
    if bag >= Enum.BagIndex.CharacterBankTab_1 then return KIND_BANK end
    return KIND_BAG
end

function BagBar.Set(bar, bags, bought)
    for i, bag in ipairs(bags) do
        local button = bar.buttons[i] or New(bar)
        bar.buttons[i] = button
        button.bag, button.kind = bag, Kind(bag)
        button.inv = button.kind == KIND_BAG and ContainerIDToInventoryID(bag) or nil
        local bankSlot = bag - Enum.BagIndex.CharacterBankTab_1 + 1
        button.bankSlot = bag > Enum.BagIndex.CharacterBankTab_1 and bag <= Enum.BagIndex.CharacterBankTab_9
            and bankSlot or nil
        button.bought = not bought or bought[bag] == true
        button:ClearAllPoints()
        button:SetPoint("RIGHT", bar, "RIGHT", -(#bags - i) * (C.BAR_SLOT + C.BAR_GAP), 0)
        button:Show()
    end
    for i = #bags + 1, #bar.buttons do bar.buttons[i]:Hide() end
    bar:SetWidth(#bags * (C.BAR_SLOT + C.BAR_GAP) - C.BAR_GAP)
    BagBar.Paint(bar)
end

function BagBar.Paint(bar)
    for _, button in ipairs(bar.buttons) do
        if button:IsShown() then Paint(button) end
    end
end

function BagBar.Width(count)
    return count * (C.BAR_SLOT + C.BAR_GAP) - C.BAR_GAP
end
