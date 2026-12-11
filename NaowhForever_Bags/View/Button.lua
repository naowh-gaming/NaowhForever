-- Button.lua: one item button, made from the game's bag button so a click uses the item as the game's own would.
local ns = _G.NaowhForever

local GetContainerItemInfo = C_Container.GetContainerItemInfo
local GetContainerItemQuestInfo = C_Container.GetContainerItemQuestInfo

local B = ns.Bags
local C = B.C
local T = ns.THEME

local TEMPLATE = "ContainerFrameItemButtonTemplate"
local NAME = "NaowhForeverBagsSlot%d_%d"
local SLOT_ALPHA = 0.6
local FREE_SIZE = 14
local PAD_KEYS = { PAD1 = "LeftButton", PAD3 = "RightButton" }
local PAD_HINTS = {
    { keys = { "DIRPAD" }, text = ns.L("Move") },
    { keys = { "PAD1" }, text = ns.L("Pick Up") },
    { keys = { "PAD3" }, text = ns.L("Use") },
    { keys = { "PAD2" }, text = ns.L("Back") },
}

local Button = {}
B.Button = Button

function Button.New(holder, bag, slot)
    local button = CreateFrame("ItemButton", NAME:format(bag, slot), holder, TEMPLATE)
    button:SetID(slot)
    local bg = button:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(T.panel.r, T.panel.g, T.panel.b, SLOT_ALPHA)
    button.padSecure, button.padHints = PAD_KEYS, PAD_HINTS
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

function Button.Free(button, n)
    local text = button.freeText
    if not n then
        if text then text:Hide() end
        return
    end
    if not text then
        text = ns.Font(button, FREE_SIZE, "OUTLINE", T.muted)
        text:SetPoint("CENTER")
        button.freeText = text
    end
    text:SetText(n)
    text:Show()
end

function Button.Dim(button, dim)
    button:SetAlpha(dim and C.DIM_ALPHA or 1)
end

function Button.Cooldown(button)
    button:UpdateCooldown(button:HasItem())
end

function Button.Locked(button)
    local info = GetContainerItemInfo(button:GetParent():GetID(), button:GetID())
    SetItemButtonDesaturated(button, info and info.isLocked)
end

