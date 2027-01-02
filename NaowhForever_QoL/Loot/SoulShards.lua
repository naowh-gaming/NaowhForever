-- SoulShards.lua: the Soul Shards Button (QoL), a small movable button, or a key, that deletes one Soul Shard past the number Bag Space keeps, for each click.
local ns = _G.NaowhForever

local GetContainerItemID = C_Container.GetContainerItemID
local GetContainerNumFreeSlots = C_Container.GetContainerNumFreeSlots
local GetContainerNumSlots = C_Container.GetContainerNumSlots

local S = ns.QoLSettings

local SOUL_SHARD = 6265
local SHARD_ICON = "Interface\\Icons\\INV_Misc_Gem_Amethyst_02"
local PLAIN_BAG = ns.QoLConstants.PLAIN_BAG
local PAGE = "QoL/Loot & Items"
local CARD = PAGE .. ":soulShards"
local PREFIX = "soulShardsButton"
local DEFAULT_Y = -270
local SIZE_RANGE = { 20, 70, 1 }
local KEEP_RANGE = { 1, 60, 1 }
local DIALOGS = { "DELETE_ITEM", "DELETE_QUEST_ITEM", "DELETE_GOOD_ITEM", "DELETE_GOOD_QUEST_ITEM" }
local NONE = {}
local TEXT_HELP = "A movable button that deletes one Soul Shard past the number you keep in Bag Space, for each click."
local TEXT = {
    TITLE = ns.L("Soul Shards"),
    CARRIED = ns.L("%d carried, keeping %d."),
    CLICK = ns.L("%d past the number. Click to delete one."),
    NONE_PAST = ns.L("None past the number."),
    DELETED = ns.L("deleted %s: past the %d Soul Shards you keep."),
    NOTHING = ns.L("no Soul Shard is past the number you keep."),
    IGNORED = ns.L("Soul Shard is on Bag Space's ignore list, so it is not deleted."),
    PROTECTED = ns.L("Soul Shard is protected in Bags, so it is not deleted."),
    BUSY = ns.L("not now: you are in combat, hold something on the cursor, or have a vendor, bank, mail or trade "
        .. "window open."),
    CURSOR = ns.L("the game did not delete that Soul Shard, so it is back in your bags."),
    DIALOG = ns.L("the game asks you to confirm deleting a Soul Shard, so it is back in your bags."),
}

local bar, events, moving
local here = ItemLocation:CreateEmpty()

local function On()
    return S.Get("enabled") and S.Get("soulShards")
end

local function Keep()
    return S.Get("bagSpaceShardsKeep")
end

local function Count(plain)
    local count = 0
    for bag = BACKPACK_CONTAINER, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS do
        local _, family = GetContainerNumFreeSlots(bag)
        if (family == PLAIN_BAG) == plain then
            for slot = 1, GetContainerNumSlots(bag) do
                if GetContainerItemID(bag, slot) == SOUL_SHARD then
                    here:SetBagAndSlot(bag, slot)
                    count = count + (C_Item.GetStackCount(here) or 1)
                end
            end
        end
    end
    return count
end

local function Ignored()
    local list = ns.BagSpace and ns.BagSpace.Ignored and ns.BagSpace.Ignored()
    return list and list[SOUL_SHARD]
end

local function Protected()
    return ns.ItemLocked and ns.ItemLocked(SOUL_SHARD)
end

local function Past()
    local soul, plain = Count(false), Count(true)
    return math.max(0, math.min(plain, soul + plain - Keep())), soul + plain
end

local function LastExtra()
    local number = Keep()
    local total = Count(false)
    local lastBag, lastSlot
    for bag = BACKPACK_CONTAINER, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS do
        local _, family = GetContainerNumFreeSlots(bag)
        if family == PLAIN_BAG then
            for slot = 1, GetContainerNumSlots(bag) do
                if GetContainerItemID(bag, slot) == SOUL_SHARD then
                    here:SetBagAndSlot(bag, slot)
                    if total >= number and not C_Item.IsLocked(here) then lastBag, lastSlot = bag, slot end
                    total = total + (C_Item.GetStackCount(here) or 1)
                end
            end
        end
    end
    return lastBag, lastSlot
end

local function DialogOpen()
    for i = 1, #DIALOGS do
        if StaticPopup_FindVisible(DIALOGS[i]) then return true end
    end
    return false
end

local function HideDialogs()
    for i = 1, #DIALOGS do StaticPopup_Hide(DIALOGS[i]) end
end

local function Busy()
    if InCombatLockdown() or GetCursorInfo() then return true end
    local frames = ns.DestroyCheapest and ns.DestroyCheapest.TRANSFER_FRAMES or NONE
    for i = 1, #frames do
        local frame = _G[frames[i]]
        if frame and frame.IsShown and frame:IsShown() then return true end
    end
    return false
end

local function Click()
    if Busy() then return ns.Print(TEXT.BUSY) end
    if Ignored() then return ns.Print(TEXT.IGNORED) end
    if Protected() then return ns.Print(TEXT.PROTECTED) end
    local bag, slot = LastExtra()
    if not bag then return ns.Print(TEXT.NOTHING) end
    local link = C_Container.GetContainerItemLink(bag, slot)
    C_Container.PickupContainerItem(bag, slot)
    local kind, id = GetCursorInfo()
    if kind ~= "item" or id ~= SOUL_SHARD then
        ClearCursor()
        return
    end
    DeleteCursorItem()
    local asked = DialogOpen()
    if asked or GetCursorInfo() then
        HideDialogs()
        ClearCursor()
        return ns.Print(asked and TEXT.DIALOG or TEXT.CURSOR)
    end
    ns.Print(TEXT.DELETED:format(link, Keep()))
end

function NaowhForever_DeleteSoulShard()
    if On() then Click() end
end

local function Tip(button)
    local extra, carried = Past()
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    GameTooltip:SetText(TEXT.TITLE)
    GameTooltip:AddLine(TEXT.CARRIED:format(carried, Keep()), 1, 1, 1)
    GameTooltip:AddLine(extra > 0 and TEXT.CLICK:format(extra) or TEXT.NONE_PAST, 1, 1, 1)
    if Ignored() then GameTooltip:AddLine(TEXT.IGNORED, 1, 1, 1) end
    if Protected() then GameTooltip:AddLine(TEXT.PROTECTED, 1, 1, 1) end
    GameTooltip:Show()
end

local function TipLeave()
    GameTooltip:Hide()
end

local function SavePosition(pos)
    S.Set("soulShardsButtonPos", pos)
end

local function Build()
    local ItemBar = ns.Shared.ItemBar
    bar = ItemBar.Frame("NaowhForeverSoulShards", TEXT.TITLE, SavePosition, PAGE, CARD)
    ItemBar.Outline(bar, 0)
    bar.button = ItemBar.NewButton(bar)
    bar.button:SetPoint("TOPLEFT")
    bar.button:RegisterForClicks("LeftButtonUp")
    ns.Shared.Parts.Press(bar.button)
    bar.button:SetScript("OnClick", Click)
    bar.button:SetScript("OnEnter", Tip)
    bar.button:SetScript("OnLeave", TipLeave)
end

local function Refresh()
    if not bar then return end
    local extra = Past()
    ns.Shared.ItemBar.Fill(bar.button, C_Item.GetItemIconByID(SOUL_SHARD) or SHARD_ICON, extra > 0 and extra or nil,
        extra == 0)
    bar:SetShown(extra > 0 or S.Get("soulShardsButtonHide") == false or moving == true)
end

local function Apply()
    if events then events:UnregisterAllEvents() end
    if not On() then
        if bar then
            bar:Hide()
            bar.mover:Hide()
        end
        return
    end
    if not bar then Build() end
    if not events then
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", Refresh)
    end
    events:RegisterEvent("BAG_UPDATE_DELAYED")
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    local size = S.Get("soulShardsButtonSize")
    bar:SetSize(size, size)
    local ItemBar = ns.Shared.ItemBar
    ItemBar.Shape(bar.button, size, size)
    ItemBar.Put(bar, S, PREFIX, DEFAULT_Y)
    bar.mover:SetShown(moving == true)
    Refresh()
end

S.OnChange(function(key)
    if key == "soulShardsButtonPos" or (key ~= "enabled" and key ~= "bagSpaceShardsKeep" and not key:find("^soulShards")) then
        return
    end
    Apply()
end)
ns.OnApply(Apply)
hooksecurefunc(ns, "ShowUnlockMode", function()
    moving = true
    Apply()
end)
hooksecurefunc(ns, "HideUnlockMode", function()
    moving = false
    Apply()
end)

local Settings = ns.Shared and ns.Shared.Settings
if not Settings then return end
Settings.Page(PAGE, S):Card({
    id = "soulShards", name = "Soul Shards Button", order = 63, switch = "soulShards", help = TEXT_HELP,
    rows = {
        { key = "bagSpaceShardsKeep", label = "Soul Shards to Keep", slider = KEEP_RANGE,
          help = "The same number as in Bag Space, and shards in a Soul Bag count towards it." },
        { key = "soulShardsButtonSize", label = "Icon Size", slider = SIZE_RANGE, help = "How big each button is." },
        { key = "soulShardsButtonHide", label = "Only When Past the Number", toggle = true,
          help = "Hides the button until you carry more Soul Shards than you keep." },
        { label = "Delete Extra Soul Shard", binding = "NAOWHFOREVER_SOULSHARDS_DELETE",
          help = "Deletes one Soul Shard past the number, like a click on the button." },
    },
})
