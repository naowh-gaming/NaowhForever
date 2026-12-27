-- CompareRow.lua: a slot in the Compare view: each list's BiS side by side, or one wide cell when they match.
local ns = _G.NaowhForever

local GetItemInfo = C_Item.GetItemInfo
local GetItemIconByID = C_Item.GetItemIconByID

local T = ns.THEME
local B = ns.BiS
local L, Second, Compare = B.Lists, B.Second, B.Compare
local Shared = ns.Shared
local Items, Parts = Shared.Items, Shared.Parts
local Cells, PickRow = B.View.Cells, B.View.PickRow
local St = B.Style

local ROW_H, ROW_ICON = St.ROW_H, St.ROW_ICON
local INSET, SLOT_W, NAME_GAP = St.STATUS_W, St.SLOT_W, St.NAME_GAP
local COLUMN_GAP, PLACE_DOT, HAVE_RGB = St.COMPARE_GAP, St.PLACE_DOT, St.HAVE_RGB
local CELL_H = ROW_H - 4
local STATE_W = 104
local SLOT_NAME_PAD = 8
local BOTH_FILL, BOTH_EDGE = 0.16, 0.45
local BOTH_DROP = Parts.CARD_DROP
local MAIN_HAND, OFF_HAND = B.C.MAIN_HAND, B.C.OFF_HAND
local TEXT_WORN = ns.L("Worn")
local TEXT_BOTH = ns.L("On both lists")
local TEXT_PICK_BIS = ns.L("Pick its BiS")
local TEXT_TWO_HAND = ns.L("Two-hander")
local TEXT_NO_DUAL_WIELD = ns.L("Unused until you can dual wield.")
local TEXT_WOWHEAD = ns.L("Right-click: Wowhead link")
local HINT = { [true] = ns.L("Click: change picks") .. PLACE_DOT .. TEXT_WOWHEAD,
    [false] = ns.L("Click: use this list and change picks") .. PLACE_DOT .. TEXT_WOWHEAD }

local function CellClicked(cell, button)
    if button == "RightButton" or cell.itemID and IsModifiedClick() then
        if cell.itemID then PickRow.Clicked(cell, button) end
        return
    end
    local slot, column = cell.slot, cell.column
    if not column.used then L.UseOn(column.id, column.spec.key) end
    Cells.OpenPicker(slot, cell)
end

local function CellEnter(cell)
    cell.hover:Show()
end

local function CellLeave(cell)
    if cell:IsMouseOver() then return end
    cell.hover:Hide()
    GameTooltip:Hide()
end

local function TipEnter(zone)
    local cell = zone:GetParent()
    if cell.itemID then Cells.ItemTip(zone, cell.itemID, HINT[cell.column.used]) end
end

local function Cell(row)
    local cell = CreateFrame("Button", nil, row)
    cell:SetHeight(CELL_H)
    cell.mode = "list"
    cell.fill = ns.Solid(cell, "BACKGROUND", T.accent, BOTH_FILL)
    cell.fill:SetAllPoints()
    cell.edge = ns.Border(cell, T.accentSoft, BOTH_EDGE)
    cell.hover = ns.Solid(cell, "BORDER", T.fg, St.HOVER)
    cell.hover:SetAllPoints()
    cell.iconFrame = Parts.ItemIcon(cell, ROW_ICON)
    cell.icon = cell.iconFrame.texture
    Cells.TipZone(cell, cell.iconFrame, CELL_H, TipEnter)
    cell.iconFrame:SetPoint("LEFT", 0, 0)
    cell.meta = ns.Font(cell, St.SMALL_SIZE, nil, T.muted)
    cell.meta:SetPoint("RIGHT", 0, 0)
    cell.meta:SetWidth(STATE_W)
    cell.meta:SetJustifyH("LEFT")
    cell.meta:SetWordWrap(false)
    Cells.SourceZone(cell)
    cell.both = ns.Font(cell, St.SMALL_SIZE, nil, T.accentSoft)
    cell.both:SetPoint("RIGHT", cell.meta, "LEFT", -NAME_GAP, 0)
    cell.name = ns.Font(cell, St.TEXT_SIZE)
    cell.name:SetJustifyH("LEFT")
    cell.name:SetWordWrap(false)
    cell:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    cell:SetScript("OnClick", CellClicked)
    cell:SetScript("OnEnter", CellEnter)
    cell:SetScript("OnLeave", CellLeave)
    return cell
end

local function New(view)
    local row = CreateFrame("Frame", nil, view)
    row:SetHeight(ROW_H)
    row.stripe = ns.Solid(row, "BACKGROUND", T.fg, St.STRIPE)
    row.stripe:SetAllPoints()
    row.lit = ns.Solid(row, "BACKGROUND", T.accent, St.LIT)
    row.lit:SetAllPoints()
    row.lit:Hide()
    row.slotName = ns.Font(row, St.TEXT_SIZE, nil, T.muted)
    row.slotName:SetPoint("LEFT", INSET, 0)
    row.slotName:SetWidth(SLOT_W - SLOT_NAME_PAD)
    row.slotName:SetJustifyH("LEFT")
    row.slotName:SetWordWrap(false)
    row.cells = { Cell(row), Cell(row) }
    return row
end

local function EmptyText(cell)
    local column = cell.column
    if cell.slot ~= OFF_HAND or not column.idle then return ns.Color("accentSoft", TEXT_PICK_BIS) end
    local main = column.slots[MAIN_HAND]
    return ns.Color("muted", main and Items.IsTwoHand(main) and TEXT_TWO_HAND or TEXT_NO_DUAL_WIELD)
end

local function PaintState(cell, itemID)
    local meta = cell.meta
    local worn = Items.Wearing(cell.slot, itemID)
    local kept = worn and "" or Items.Kept(itemID)
    local away = not worn and kept == ""
    local color = worn and HAVE_RGB or T.muted
    meta:SetTextColor(color.r, color.g, color.b)
    meta:SetText(worn and TEXT_WORN or away and (Cells.Place(itemID)) or kept)
    Cells.FitSource(cell, away and itemID or nil)
end

local function PaintCell(cell, view, column, slot, itemID, both)
    cell.column, cell.slot, cell.itemID = column, slot, itemID
    cell.hover:Hide()
    cell.fill:SetShown(both)
    cell.edge._frame:SetShown(both)
    cell.both:SetText(both and Second.Icon(Compare.columns[1].spec.key, BOTH_DROP) .. " "
        .. Second.Icon(Compare.columns[2].spec.key, BOTH_DROP) .. " " .. TEXT_BOTH or "")
    cell.iconFrame:SetShown(itemID ~= nil)
    cell.name:SetPoint("LEFT", cell.iconFrame, itemID and "RIGHT" or "LEFT", itemID and NAME_GAP or 0, 0)
    cell.name:SetPoint("RIGHT", itemID and cell.both or cell, itemID and "LEFT" or "RIGHT", itemID and -NAME_GAP or 0, 0)
    cell.tipZone:SetShown(itemID ~= nil)
    if not itemID then
        cell.name:SetText(EmptyText(cell))
        cell.meta:SetText("")
        Cells.FitSource(cell, nil)
        return false
    end
    local name = GetItemInfo(itemID)
    if not name then view.waitingFor[itemID] = true end
    cell.icon:SetTexture(GetItemIconByID(itemID))
    Parts.MarkForever(cell.iconFrame, itemID)
    cell.name:SetText(Cells.Named(itemID, name))
    Cells.FitTip(cell)
    PaintState(cell, itemID)
    return name == nil
end

local function Set(row, entry)
    local view = row:GetParent()
    local columns, cells = Compare.columns, row.cells
    local w, left, right = B.View.CompareColumns(row:GetWidth())
    local both = entry.both
    local first = both and Compare.used or 1
    row.stripe:SetShown(view.striped)
    row.slotName:SetText(Items.SlotName(entry.slots[1]))
    cells[1]:SetPoint("LEFT", left, 0)
    cells[1]:SetWidth(both and w * 2 + COLUMN_GAP or w)
    local waiting = PaintCell(cells[1], view, columns[first], entry.slots[first], entry.items[first], both)
    cells[2]:SetShown(not both)
    if both then return ROW_H, waiting end
    cells[2]:SetPoint("LEFT", right, 0)
    cells[2]:SetWidth(w)
    return ROW_H, PaintCell(cells[2], view, columns[2], entry.slots[2], entry.items[2], false) or waiting
end

B.View.Kinds.compare = { New = New, Set = Set }
