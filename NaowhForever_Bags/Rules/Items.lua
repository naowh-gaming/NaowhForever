-- Items.lua: one slot's item facts for search and categories, read once per item and kept until the slot changes.
local ns = _G.NaowhForever

local GetContainerItemInfo = C_Container.GetContainerItemInfo
local GetContainerItemQuestInfo = C_Container.GetContainerItemQuestInfo
local GetItemInfo = C_Item.GetItemInfo
local GetItemInfoInstant = C_Item.GetItemInfoInstant
local GetDetailedItemLevelInfo = C_Item.GetDetailedItemLevelInfo
local Collection = C_TransmogCollection

local B = ns.Bags
local C = B.C

local POOR = Enum.ItemQuality.Poor
local BIND_ON_EQUIP = 2
local ACCOUNT_BINDS = { [7] = true, [8] = true, [9] = true }
local GEAR = { [Enum.ItemClass.Weapon] = true, [Enum.ItemClass.Armor] = true }
local SET_JOIN = "\n"
local FACT_CLASS, FACT_SUBCLASS, FACT_REQUIRED = 1, 2, 4
local ANY_SUBCLASS, COSMETIC = 0, 5
local gearFacts = {}

local facts, questVersion, lookVersion = {}, 0, 0
local sets, onlySet, setNames, setsDirty = {}, {}, {}, true
local upgradeWatch

local Items = { LOOK_MINE = "mine", LOOK_ALT = "alt", UNKNOWN = "unknown" }
B.Items = Items

local function Lower(text)
    return text and text ~= "" and text:lower() or nil
end

local function ReadSets()
    setsDirty = false
    wipe(sets)
    wipe(onlySet)
    wipe(setNames)
    for _, setID in ipairs(C_EquipmentSet.GetEquipmentSetIDs()) do
        local name = C_EquipmentSet.GetEquipmentSetInfo(setID)
        local ids = C_EquipmentSet.GetItemIDs(setID)
        setNames[#setNames + 1] = name
        for _, id in pairs(ids or {}) do
            if type(id) == "number" and id > 0 and name then
                sets[id] = sets[id] and sets[id] .. SET_JOIN .. name:lower() or name:lower()
                onlySet[id] = (onlySet[id] == nil or onlySet[id] == name) and name
            end
        end
    end
end

function Items.SetsChanged()
    setsDirty = true
    B.Categories.SetsChanged()
end

function Items.SetNames()
    if setsDirty then ReadSets() end
    return setNames
end

function Items.SetOf(id)
    if setsDirty then ReadSets() end
    return sets[id], onlySet[id]
end

function Items.Tool(id, classID, subclassID)
    return C.TOOLS[id] == true or (classID == Enum.ItemClass.Weapon and subclassID == C.FISHING_POLE)
end

function Items.QuestsChanged()
    questVersion = questVersion + 1
end

local function Read(f, info)
    local id = info.itemID
    local _, itemType, subType, equipLoc, _, classID, subclassID = GetItemInfoInstant(id)
    local name, _, _, _, level, _, _, stack, _, _, price, _, _, bindType = GetItemInfo(info.hyperlink)
    f.id, f.link, f.count, f.quality = id, info.hyperlink, info.stackCount or 1, info.quality
    f.name = Lower(name or info.itemName)
    f.type, f.subtype = Lower(itemType), Lower(subType)
    f.slot = Lower(equipLoc and _G[equipLoc])
    f.classID, f.subclassID, f.equipLoc = classID, subclassID, equipLoc
    f.level = level
    f.stack = stack or 1
    f.price = price or 0
    f.ilvl = GEAR[classID] and GetDetailedItemLevelInfo(info.hyperlink) or nil
    f.bound = info.isBound == true
    f.boe = not f.bound and bindType == BIND_ON_EQUIP
    f.soulbound = f.bound and not ACCOUNT_BINDS[bindType]
    f.questVersion = nil
    f.noValue = info.hasNoValue == true
    f.gear = GEAR[classID] == true
    f.tool = Items.Tool(id, classID, subclassID)
    f.complete = name ~= nil
end

function Items.Unwearable(f)
    if not (f.gear and f.equipLoc and f.equipLoc ~= "" and f.level and f.subclassID) then return false end
    local level = UnitLevel("player")
    if level < f.level then return true end
    local _, class, classID = UnitClass("player")
    local classes = ns.Shared.ClassLocks[f.id]
    if classes and math.floor(classes / 2 ^ (classID - 1)) % 2 == 0 then return true end
    if f.tool or (f.classID == Enum.ItemClass.Armor and f.subclassID == COSMETIC) then return false end
    gearFacts[FACT_CLASS] = f.classID
    gearFacts[FACT_SUBCLASS] = f.equipLoc == "INVTYPE_CLOAK" and ANY_SUBCLASS or f.subclassID
    gearFacts[FACT_REQUIRED] = f.level
    return not ns.ClassCanWear(class, gearFacts, level)
end

function Items.LooksChanged()
    lookVersion = lookVersion + 1
end

local function Look(f)
    local _, source = Collection.GetItemInfo(f.link)
    if not source then return nil end
    local info = Collection.GetAppearanceInfoBySource(source)
    if info and (info.appearanceIsCollected or info.sourceIsCollected) then return nil end
    if not info and Collection.PlayerHasTransmogByItemInfo(f.link) then return nil end
    if select(2, Collection.PlayerCanCollectSource(source)) then return Items.LOOK_MINE end
    return not f.bound and select(2, Collection.AccountCanCollectSource(source)) and Items.LOOK_ALT or nil
end

function Items.Look(f)
    if not (f.gear and f.complete) then return nil end
    if f.lookLink ~= f.link or f.lookVersion ~= lookVersion then
        f.look, f.lookLink, f.lookVersion = Look(f), f.link, lookVersion
    end
    return f.look
end
ns.Shared.Search.Derive("look", Items.Look)

local function UpgradesChanged()
    B.Window.Refresh()
    B.BankWindow.Relayout()
end

local function WatchUpgrades(weights)
    upgradeWatch = CreateFrame("Frame")
    upgradeWatch:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
    upgradeWatch:SetScript("OnEvent", UpgradesChanged)
    weights.OnChange(UpgradesChanged)
end

function Items.Upgrade(f)
    if not f.gear then return nil end
    local weights = ns.StatWeights
    if not weights then return Items.UNKNOWN end
    if not upgradeWatch then WatchUpgrades(weights) end
    local better = weights.IsUpgrade(f.id, f.link)
    if better == nil then return Items.UNKNOWN end
    return better or nil
end
ns.Shared.Search.Derive("upgrade", Items.Upgrade)

local function Junk(f)
    if f.locked then return false end
    if f.quality == POOR and not f.noValue then return true end
    local scrap = ns.ScrapMarker
    return scrap ~= nil and scrap.IsScrap(f.id) == true
end

function Items.Fresh(f)
    f.locked = B.Lock.Is(f.id)
    f.junk = Junk(f)
    f.set, f.onlySet = Items.SetOf(f.id)
    f.bis = ns.IsBisItem ~= nil and ns.IsBisItem(f.id) == true
    return f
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
        Read(f, info)
    end
    if f.questVersion ~= questVersion then
        local quest = GetContainerItemQuestInfo(bag, slot)
        f.quest = ns.Shared.Bags.IsQuest(quest, f.classID)
        f.questID = quest and quest.questID
        f.questVersion = questVersion
    end
    f.new = B.News.Is(bag, slot)
    return Items.Fresh(f)
end

function Items.Waiting(id)
    for _, f in pairs(facts) do
        if f.id == id and not f.complete then return true end
    end
    return false
end

function Items.FromLink(link, count)
    local f = {}
    local id = C_Item.GetItemInfoInstant(link)
    if not id then return nil end
    local _, itemType, subType, equipLoc, _, classID, subclassID = GetItemInfoInstant(id)
    local name, _, quality, _, level, _, _, _, _, _, price, _, _, bindType = GetItemInfo(link)
    f.id, f.link, f.count, f.quality = id, link, count or 1, quality
    f.equipLoc = equipLoc
    f.name = Lower(name)
    f.type, f.subtype = Lower(itemType), Lower(subType)
    f.slot = Lower(equipLoc and _G[equipLoc])
    f.classID, f.subclassID, f.level, f.price = classID, subclassID, level, price or 0
    f.ilvl = GEAR[classID] and GetDetailedItemLevelInfo(link) or nil
    f.boe = bindType == BIND_ON_EQUIP
    f.quest = classID == Enum.ItemClass.Questitem
    f.gear = GEAR[classID] == true
    f.tool = Items.Tool(id, classID, subclassID)
    f.complete = name ~= nil
    return Items.Fresh(f)
end
