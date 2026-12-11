-- Button.lua: one item button, made from the game's bag button so a click uses the item as the game's own would.
local ns = _G.NaowhForever

local GetContainerItemInfo = C_Container.GetContainerItemInfo
local GetContainerItemQuestInfo = C_Container.GetContainerItemQuestInfo

local B = ns.Bags
local T = ns.THEME

local TEMPLATE = "ContainerFrameItemButtonTemplate"
local SLOT_ALPHA = 0.6

local Button = {}
B.Button = Button

function Button.New(holder, slot)
    local button = CreateFrame("ItemButton", nil, holder, TEMPLATE)
    button:SetID(slot)
    local bg = button:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(T.panel.r, T.panel.g, T.panel.b, SLOT_ALPHA)
    return button
end

function Button.Draw(button)
    local bag, slot = button:GetParent():GetID(), button:GetID()
    local info = GetContainerItemInfo(bag, slot)
    local quality = info and info.quality
    SetItemButtonTexture(button, info and info.iconFileID)
    SetItemButtonCount(button, info and info.stackCount or 0)
    SetItemButtonDesaturated(button, info and info.isLocked)
    button:SetItemButtonQuality(quality, info and info.hyperlink)
    button:UpdateCooldown(info ~= nil)
    button:UpdateNewItem(quality)
    button:UpdateJunkItem(quality, info and info.hasNoValue)
    local quest = info and GetContainerItemQuestInfo(bag, slot)
    button:UpdateQuestItem(quest and quest.isQuestItem, quest and quest.questID, quest and quest.isActive)
    return info ~= nil
end

function Button.Cooldown(button)
    button:UpdateCooldown(button:HasItem())
end

function Button.Locked(button)
    local info = GetContainerItemInfo(button:GetParent():GetID(), button:GetID())
    SetItemButtonDesaturated(button, info and info.isLocked)
end
