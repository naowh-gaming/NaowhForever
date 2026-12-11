-- Items.lua: one slot's item facts for search and categories, read once per item and kept until the slot changes.
local ns = _G.NaowhForever

local GetContainerItemInfo = C_Container.GetContainerItemInfo
local GetContainerItemQuestInfo = C_Container.GetContainerItemQuestInfo
local GetItemInfo = C_Item.GetItemInfo
local GetItemInfoInstant = C_Item.GetItemInfoInstant
local GetDetailedItemLevelInfo = C_Item.GetDetailedItemLevelInfo
local IsNewItem = C_NewItems.IsNewItem

local B = ns.Bags

local POOR = Enum.ItemQuality.Poor
local BIND_ON_EQUIP = 2
local GEAR = { [Enum.ItemClass.Weapon] = true, [Enum.ItemClass.Armor] = true }

local facts = {}

local Items = {}
B.Items = Items

local function Lower(text)
    return text and text ~= "" and text:lower() or nil
end

local function Read(f, info, bag, slot)
    local id = info.itemID
    local _, itemType, subType, equipLoc, _, classID, subclassID = GetItemInfoInstant(id)
    local name, _, _, _, level, _, _, _, _, _, _, _, _, bindType = GetItemInfo(info.hyperlink)
    local quest = GetContainerItemQuestInfo(bag, slot)
    f.id, f.link, f.count, f.quality = id, info.hyperlink, info.stackCount or 1, info.quality
    f.name = Lower(name or info.itemName)
    f.type, f.subtype = Lower(itemType), Lower(subType)
    f.slot = Lower(equipLoc and _G[equipLoc])
    f.classID, f.subclassID = classID, subclassID
    f.level = level
    f.ilvl = GEAR[classID] and GetDetailedItemLevelInfo(info.hyperlink) or nil
    f.bound = info.isBound == true
    f.boe = not f.bound and bindType == BIND_ON_EQUIP
    f.quest = quest ~= nil and (quest.isQuestItem or quest.questID ~= nil) or classID == Enum.ItemClass.Questitem
    f.junk = info.quality == POOR and not info.hasNoValue
    f.gear = GEAR[classID] == true
    f.complete = name ~= nil
end

function Items.Facts(bag, slot)
    local key = bag * 1000 + slot
    local info = GetContainerItemInfo(bag, slot)
    if not info then
        facts[key] = nil
        return nil
    end
    local f = facts[key]
    if not (f and f.complete and f.link == info.hyperlink and f.count == info.stackCount) then
        f = f or {}
        facts[key] = f
        Read(f, info, bag, slot)
    end
    f.new = IsNewItem(bag, slot) == true
    return f
end
