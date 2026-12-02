-- RestockItems.lua: the Restock Reminder's own item list: drag or Shift-click an item in and set how many to keep.
local ns = _G.NaowhForever

local UI = ns.UI
local T = ns.THEME
local Items = ns.Shared.Items
local Restock = ns.Restock

local LIST = { W = 440, H = 460, ROW = 30, ICON = 24, INSET = 2, ICON_CROP = ns.QoLConstants.ICON_CROP,
    REMOVE = 22, AMOUNT_W = 56, AMOUNT_H = 22, AMOUNT_LETTERS = 4, GAP = 6, TEXT_GAP = 8,
    SMALL = 11, TEXT = 12, HEAD = 14, NOTE_Y = 6, CONTENT_ROOM = 62, HEAD_Y = 16, SIDE = 20,
    SCROLL_TOP = 48, SCROLL_RIGHT = 40, SCROLL_BOTTOM = 100, DROP_H = 34, DROP_Y = 54,
    BUTTON_W = 100, BUTTON_H = 26, BUTTON_Y = 16, DEFAULT_KEEP = 20, STACK_SIZE = 8 }
local TEXT = {
    HEAD = ns.L("Restock: Your Items (%d)"),
    HAVE = ns.L("have %d"),
    EMPTY = ns.L("No items yet. Drop one below, or Shift-click one in your bags or a link in chat."),
    DROP = ns.L("Drop an item here to keep it stocked"),
    AMOUNT = ns.L("Keep"),
    AMOUNT_HELP = ns.L("How many to keep in your bags."),
    WHITE_CODE = "|cffffffff",
    DONE = "Done",
}

local dimmer, panel, hooked
local sorted = {}
local FillList

local function ByName(a, b)
    local na, nb = Items.Name(a), Items.Name(b)
    if na ~= nb then return na < nb end
    return a < b
end

local function Refresh()
    Restock.Check()
    if dimmer and dimmer:IsShown() then FillList() end
end

local function Add(itemID)
    if not itemID then return end
    local kept = Restock.Items()
    if not kept[itemID] then
        kept[itemID] = select(LIST.STACK_SIZE, C_Item.GetItemInfo(itemID)) or LIST.DEFAULT_KEEP
    end
    Refresh()
end

local function Remove(itemID)
    Restock.Items()[itemID] = nil
    Refresh()
end

local function AddFromCursor()
    local kind, id = GetCursorInfo()
    if kind ~= "item" or not id then return end
    ClearCursor()
    Add(id)
end

local function OnModifiedClick(link)
    if not (dimmer and dimmer:IsShown() and IsModifiedClick("CHATLINK")) then return end
    Add(Items.IDFrom(link))
end

local function AmountDone(box)
    local id = box:GetParent().id
    local amount = tonumber(box:GetText())
    if not amount or amount < 1 then return Remove(id) end
    Restock.Items()[id] = amount
    Refresh()
end

local function AmountEscape(box)
    box:SetText(Restock.Items()[box:GetParent().id] or "")
    box:ClearFocus()
end

local function RowEnter(row)
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:SetItemByID(row.id)
    GameTooltip:Show()
end

local function NewAmountBox(row)
    local box = ns.NewEditBox(row)
    box:SetSize(LIST.AMOUNT_W, LIST.AMOUNT_H)
    box:SetNumeric(true)
    box:SetMaxLetters(LIST.AMOUNT_LETTERS)
    box:SetJustifyH("CENTER")
    box:SetScript("OnEnterPressed", box.ClearFocus)
    box:SetScript("OnEscapePressed", AmountEscape)
    box:SetScript("OnEditFocusLost", AmountDone)
    ns.Tooltip(box, TEXT.AMOUNT, TEXT.AMOUNT_HELP)
    return box
end

local function NewRow(parent)
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(LIST.ROW)
    row:EnableMouse(true)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(LIST.ICON, LIST.ICON)
    row.icon:SetPoint("LEFT", row, "LEFT", LIST.INSET, 0)
    row.icon:SetTexCoord(LIST.ICON_CROP, 1 - LIST.ICON_CROP, LIST.ICON_CROP, 1 - LIST.ICON_CROP)
    row.remove = ns.Button(row, "X", LIST.REMOVE, LIST.REMOVE, function() Remove(row.id) end)
    row.remove:SetPoint("RIGHT", row, "RIGHT", -LIST.INSET, 0)
    row.amount = NewAmountBox(row)
    row.amount:SetPoint("RIGHT", row.remove, "LEFT", -LIST.GAP, 0)
    row.have = ns.Font(row, LIST.SMALL, nil, T.muted)
    row.have:SetPoint("RIGHT", row.amount, "LEFT", -LIST.GAP, 0)
    row.text = ns.Font(row, LIST.TEXT, nil)
    row.text:SetPoint("LEFT", row.icon, "RIGHT", LIST.TEXT_GAP, 0)
    row.text:SetPoint("RIGHT", row.have, "LEFT", -LIST.TEXT_GAP, 0)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)
    row:SetScript("OnEnter", RowEnter)
    row:SetScript("OnLeave", GameTooltip_Hide)
    return row
end

local function FillRow(row, id, amount)
    row.id = id
    row.icon:SetTexture(C_Item.GetItemIconByID(id))
    local name = C_Item.GetItemNameByID(id)
    if name then
        row.text:SetText(Items.QualityHex(id) .. name .. "|r")
    else
        row.text:SetText(TEXT.WHITE_CODE .. Items.Name(id) .. "|r")
        Item:CreateFromItemID(id):ContinueOnItemLoad(Refresh)
    end
    row.have:SetText(TEXT.HAVE:format(C_Item.GetItemCount(id)))
    if not row.amount:HasFocus() then row.amount:SetText(amount) end
end

function FillList()
    local content = panel.scroll.content
    UI.BeginReusableRows(content)
    local kept = Restock.Items()
    wipe(sorted)
    for id in pairs(kept) do sorted[#sorted + 1] = id end
    table.sort(sorted, ByName)
    panel.head:SetText(TEXT.HEAD:format(#sorted))
    local y = 0
    for _, id in ipairs(sorted) do
        local row = UI.Keep(content, "keepRow", NewRow)
        row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, y)
        row:SetPoint("RIGHT", content, "RIGHT", 0, 0)
        FillRow(row, id, kept[id])
        y = y - LIST.ROW
    end
    if #sorted == 0 then
        local note = UI.KeepFont(content, "note", LIST.TEXT, nil, T.muted)
        note:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -LIST.NOTE_Y)
        note:SetWidth(LIST.W - LIST.CONTENT_ROOM)
        note:SetJustifyH("LEFT")
        note:SetText(TEXT.EMPTY)
        y = y - LIST.ROW
    end
    content:SetHeight(-y)
end

local function DropEnter(self)
    if GetCursorInfo() == "item" then self.border:SetColor(T.accent.r, T.accent.g, T.accent.b, 1) end
end

local function DropLeave(self)
    self.border:SetColor(T.line.r, T.line.g, T.line.b, 1)
end

local function NewDropZone(parent)
    local zone = CreateFrame("Button", nil, parent)
    zone:SetHeight(LIST.DROP_H)
    ns.Solid(zone, "BACKGROUND", T.bg, 1):SetAllPoints()
    zone.border = ns.Border(zone)
    zone.text = ns.Font(zone, LIST.TEXT, nil, T.muted)
    zone.text:SetPoint("CENTER")
    zone.text:SetText(TEXT.DROP)
    zone:SetScript("OnReceiveDrag", AddFromCursor)
    zone:SetScript("OnClick", AddFromCursor)
    zone:SetScript("OnEnter", DropEnter)
    zone:SetScript("OnLeave", DropLeave)
    return zone
end

local function NewScroll(p)
    local sf = UI.SlimScroll(p)
    sf.content = CreateFrame("Frame", nil, sf)
    sf.content:SetSize(LIST.W - LIST.CONTENT_ROOM, 1)
    sf:SetScrollChild(sf.content)
    return sf
end

function ns.ShowRestockItems()
    if not hooked then
        hooked = true
        hooksecurefunc("HandleModifiedItemClick", OnModifiedClick)
    end
    dimmer, panel = ns.MakeModal(LIST.W, LIST.H, "restockItems")
    panel.head = UI.KeepFont(panel, "head", LIST.HEAD, "OUTLINE")
    panel.head:SetPoint("TOP", 0, -LIST.HEAD_Y)
    panel.scroll = UI.Keep(panel, "scroll", NewScroll)
    panel.scroll:SetPoint("TOPLEFT", panel, "TOPLEFT", LIST.SIDE, -LIST.SCROLL_TOP)
    panel.scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -LIST.SCROLL_RIGHT, LIST.SCROLL_BOTTOM)
    panel.scroll:SetVerticalScroll(0)
    panel.drop = UI.Keep(panel, "drop", NewDropZone)
    panel.drop:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", LIST.SIDE, LIST.DROP_Y)
    panel.drop:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -LIST.SIDE, LIST.DROP_Y)
    UI.KeepButton(panel, "done", TEXT.DONE, LIST.BUTTON_W, LIST.BUTTON_H, function() dimmer:Hide() end)
        :SetPoint("BOTTOM", panel, "BOTTOM", 0, LIST.BUTTON_Y)
    FillList()
    dimmer:Show()
end
