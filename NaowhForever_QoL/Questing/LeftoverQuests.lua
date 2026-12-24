-- LeftoverQuests.lua: Leftover Quest Items: quest items in your bags whose every known quest is handed in, deleted one stack a click.
local ns = _G.NaowhForever
local BagGUID = ns.Shared.Items and ns.Shared.Items.BagGUID

local UI = ns.UI
local T = ns.THEME
local Items = ns.Shared.Items
local QuestItems = ns.QuestItems

local IsOnQuest = C_QuestLog.IsOnQuest
local IsDone = C_QuestLog.IsQuestFlaggedCompleted
local GetTitle = C_QuestLog.GetTitleForQuestID

local LIST = { W = 480, H = 480, ROW = 40, ICON = 28, INSET = 2, ICON_CROP = ns.QoLConstants.ICON_CROP,
    DELETE_W = 70, DELETE_H = 22, GAP = 8, SMALL = 11, TEXT = 12, HEAD = 14, NOTE_Y = 6, LINE_Y = 8,
    CONTENT_ROOM = 62, HEAD_Y = 16, SIDE = 20, SCROLL_TOP = 48, SCROLL_RIGHT = 40, SCROLL_BOTTOM = 56,
    BUTTON_W = 100, BUTTON_H = 26, BUTTON_Y = 16 }
local LAST_BAG = NUM_BAG_SLOTS or 4
local BIND_TYPE = 14
local DATA_STEP = 3
local NONE = {}
local CONFIRM_WINDOW = 5
local TEXT = {
    HEAD = ns.L("Leftover Quest Items (%d)"),
    FOR = ns.L("Handed in: %s"),
    EMPTY = ns.L("No leftover quest items. Only items whose every known quest is handed in are listed."),
    ASK = ns.L("Click Delete again within %d seconds to delete %s. Every quest it is known for is handed in: %s."),
    DELETED = ns.L("Deleted %s."),
    ON_CURSOR = ns.L("%s is on your cursor: drop it outside your bags to delete it."),
    MOVED = ns.L("That item moved or changed. The list is up to date again."),
    COMBAT = ns.L("Not in combat."),
    HOLDING = ns.L("Put down what you are holding first."),
    COUNT = " x%d",
    LIST_JOIN = ", ",
    DELETE = "Delete",
    DONE = "Done",
}

local dimmer, panel, events
local entries = {}
local armed, armedUntil = nil, 0
local FillList

local function Done(questID)
    return IsDone(questID) and not IsOnQuest(questID)
end

local function QuestName(questID, saved)
    return GetTitle(questID) or (type(saved) == "string" and saved) or tostring(questID)
end

local function OtherQuestNeeds(id)
    local data = ns.CompletoQuestData
    local list = data and data.Items[id]
    for i = 1, #(list or NONE), DATA_STEP do
        if not Done(list[i]) then return true end
    end
    return false
end

local function SpentQuests(store, id)
    local quests, start = store.links[id], store.starts[id]
    if not (quests or start) then return end
    local names = {}
    if type(start) == "table" and start[1] then
        if not Done(start[1]) then return end
        names[#names + 1] = QuestName(start[1], start[2])
    end
    for questID, saved in pairs(quests or NONE) do
        if not Done(questID) then return end
        names[#names + 1] = QuestName(questID, saved)
    end
    if #names == 0 or OtherQuestNeeds(id) then return end
    table.sort(names)
    return table.concat(names, TEXT.LIST_JOIN)
end

local function QuestBound(id)
    local _, _, _, _, _, classID = C_Item.GetItemInfoInstant(id)
    if classID ~= Enum.ItemClass.Questitem then return false end
    return select(BIND_TYPE, C_Item.GetItemInfo(id)) == Enum.ItemBind.Quest
end

local function StartsOpenQuest(bag, slot)
    local quest = C_Container.GetContainerItemQuestInfo(bag, slot)
    return quest and quest.questID and not Done(quest.questID)
end

local function ByName(a, b)
    if a.name ~= b.name then return a.name < b.name end
    if a.bag ~= b.bag then return a.bag < b.bag end
    return a.slot < b.slot
end

local function Scan()
    wipe(entries)
    local store = QuestItems.Store()
    for bag = 0, LAST_BAG do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            local id = info and info.itemID
            local quests = id and QuestBound(id) and not StartsOpenQuest(bag, slot) and SpentQuests(store, id)
            if quests and not (ns.ItemLocked and ns.ItemLocked(id)) then
                entries[#entries + 1] = { bag = bag, slot = slot, id = id, link = info.hyperlink,
                    guid = BagGUID and BagGUID(bag, slot), count = info.stackCount, quests = quests, name = Items.Name(id) }
            end
        end
    end
    table.sort(entries, ByName)
end

local function StillThere(e)
    local info = C_Container.GetContainerItemInfo(e.bag, e.slot)
    return info and info.itemID == e.id and info.stackCount == e.count and not info.isLocked
        and not (ns.ItemLocked and ns.ItemLocked(e.id)) and info.hyperlink == e.link
        and (not BagGUID or (e.guid and e.guid == BagGUID(e.bag, e.slot)))
        and not StartsOpenQuest(e.bag, e.slot) and SpentQuests(QuestItems.Store(), e.id) ~= nil
end

local function Delete(e)
    if InCombatLockdown() then return ns.Print(TEXT.COMBAT) end
    if GetCursorInfo() then return ns.Print(TEXT.HOLDING) end
    if not StillThere(e) then
        ns.Print(TEXT.MOVED)
        return FillList()
    end
    C_Container.PickupContainerItem(e.bag, e.slot)
    local kind, id = GetCursorInfo()
    if kind ~= "item" or id ~= e.id then
        ClearCursor()
        ns.Print(TEXT.MOVED)
        return FillList()
    end
    DeleteCursorItem()
    if GetCursorInfo() then
        ns.Print(TEXT.ON_CURSOR:format(e.link))
    else
        ns.Print(TEXT.DELETED:format(e.link))
    end
end

local function Armed(e)
    return armed and armed.bag == e.bag and armed.slot == e.slot and armed.id == e.id and armed.count == e.count
        and armed.guid == e.guid and armed.link == e.link and GetTime() < armedUntil
end

local function OnDeleteClick(row)
    local e = row.entry
    if not Armed(e) then
        armed, armedUntil = e, GetTime() + CONFIRM_WINDOW
        return ns.Print(TEXT.ASK:format(CONFIRM_WINDOW, e.link, e.quests))
    end
    armed = nil
    Delete(e)
end

local function RowEnter(row)
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:SetBagItem(row.entry.bag, row.entry.slot)
    GameTooltip:Show()
end

local function NewRow(parent)
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(LIST.ROW)
    row:EnableMouse(true)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(LIST.ICON, LIST.ICON)
    row.icon:SetPoint("LEFT", row, "LEFT", LIST.INSET, 0)
    row.icon:SetTexCoord(LIST.ICON_CROP, 1 - LIST.ICON_CROP, LIST.ICON_CROP, 1 - LIST.ICON_CROP)
    row.delete = ns.Button(row, TEXT.DELETE, LIST.DELETE_W, LIST.DELETE_H, function() OnDeleteClick(row) end)
    row.delete:SetPoint("RIGHT", row, "RIGHT", -LIST.INSET, 0)
    row.text = ns.Font(row, LIST.TEXT, nil)
    row.text:SetPoint("BOTTOMLEFT", row.icon, "RIGHT", LIST.GAP, 0)
    row.text:SetPoint("RIGHT", row.delete, "LEFT", -LIST.GAP, 0)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)
    row.quests = ns.Font(row, LIST.SMALL, nil, T.muted)
    row.quests:SetPoint("TOPLEFT", row.icon, "RIGHT", LIST.GAP, -LIST.LINE_Y / 2)
    row.quests:SetPoint("RIGHT", row.delete, "LEFT", -LIST.GAP, 0)
    row.quests:SetJustifyH("LEFT")
    row.quests:SetWordWrap(false)
    row:SetScript("OnEnter", RowEnter)
    row:SetScript("OnLeave", GameTooltip_Hide)
    return row
end

local function FillRow(row, e)
    row.entry = e
    row.icon:SetTexture(C_Item.GetItemIconByID(e.id))
    row.text:SetText(e.link .. (e.count > 1 and TEXT.COUNT:format(e.count) or ""))
    row.quests:SetText(TEXT.FOR:format(e.quests))
end

function FillList()
    if not (dimmer and dimmer:IsShown()) then return end
    Scan()
    local content = panel.scroll.content
    UI.BeginReusableRows(content)
    panel.head:SetText(TEXT.HEAD:format(#entries))
    local y = 0
    for _, e in ipairs(entries) do
        local row = UI.Keep(content, "leftoverRow", NewRow)
        row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, y)
        row:SetPoint("RIGHT", content, "RIGHT", 0, 0)
        FillRow(row, e)
        y = y - LIST.ROW
    end
    if #entries == 0 then
        local note = UI.KeepFont(content, "note", LIST.TEXT, nil, T.muted)
        note:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -LIST.NOTE_Y)
        note:SetWidth(LIST.W - LIST.CONTENT_ROOM)
        note:SetJustifyH("LEFT")
        note:SetText(TEXT.EMPTY)
        y = y - LIST.ROW
    end
    content:SetHeight(-y)
end

local function NewScroll(p)
    local sf = UI.SlimScroll(p)
    sf.content = CreateFrame("Frame", nil, sf)
    sf.content:SetSize(LIST.W - LIST.CONTENT_ROOM, 1)
    sf:SetScrollChild(sf.content)
    return sf
end

local function OnHide()
    events:UnregisterAllEvents()
end

function ns.ShowLeftoverQuestItems()
    dimmer, panel = ns.MakeModal(LIST.W, LIST.H, "leftoverQuestItems")
    if not events then
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", FillList)
        dimmer:HookScript("OnHide", OnHide)
    end
    panel.head = UI.KeepFont(panel, "head", LIST.HEAD, "OUTLINE")
    panel.head:SetPoint("TOP", 0, -LIST.HEAD_Y)
    panel.scroll = UI.Keep(panel, "scroll", NewScroll)
    panel.scroll:SetPoint("TOPLEFT", panel, "TOPLEFT", LIST.SIDE, -LIST.SCROLL_TOP)
    panel.scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -LIST.SCROLL_RIGHT, LIST.SCROLL_BOTTOM)
    panel.scroll:SetVerticalScroll(0)
    UI.KeepButton(panel, "done", TEXT.DONE, LIST.BUTTON_W, LIST.BUTTON_H, function() dimmer:Hide() end)
        :SetPoint("BOTTOM", panel, "BOTTOM", 0, LIST.BUTTON_Y)
    dimmer:Show()
    events:RegisterEvent("BAG_UPDATE_DELAYED")
    FillList()
end
