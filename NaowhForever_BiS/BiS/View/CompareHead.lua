-- CompareHead.lua: the Compare view's top: its filter and a heading per list, pinned over the rows.
local ns = _G.NaowhForever

local T = ns.THEME
local B = ns.BiS
local L = B.Lists
local Parts = ns.Shared.Parts
local St = B.Style

local INSET, SLOT_W, GAP = St.STATUS_W, St.SLOT_W, St.COMPARE_GAP
local FILTER_W, BORDER_RGB = St.COMPARE_FILTER_W, St.BORDER_RGB
local HEAD_TOP, HEAD_H = St.TAB_H + 10, 44
local HEAD_BOTTOM = 8
local ICON, ICON_X = 28, 8
local TEXT_GAP, TEXT_TOP = 9, 7
local COUNT_X = 10
local ICON_PATH = "Interface\\Icons\\"
local TEXT_USE = ns.L("Use This List")
local TEXT_USE_TIP = ns.L("Your character, the tabs and the picker show the list you use.")
local FILTER_ITEMS = {
    { key = "all", word = "All", tip = ns.L("Every slot.") },
    { key = "get", word = "To get", tip = ns.L("Slots where either list's BiS is not yours yet.") },
    { key = "both", word = "On both", tip = ns.L("Slots with the same BiS on both lists.") },
}

local FilterLabel = B.View.Memo("%s %d")

local function HeadClicked(head)
    if not head.column.used then L.UseOn(head.column.id, head.column.spec.key) end
end

local function HeadEnter(head)
    if not head.column.used then Parts.TipLines(head, "ANCHOR_BOTTOM", TEXT_USE, TEXT_USE_TIP) end
end

local function Line(head, size, color, bold)
    local text = ns.Font(head, size, nil, color, bold)
    text:SetPoint("RIGHT", head.count, "LEFT", -TEXT_GAP, 0)
    text:SetJustifyH("LEFT")
    text:SetWordWrap(false)
    return text
end

local function Heading(top)
    local head = CreateFrame("Button", nil, top)
    head:SetHeight(HEAD_H)
    head.fill = ns.Solid(head, "BACKGROUND", T.panel, 1)
    head.fill:SetAllPoints()
    head.edge = ns.Border(head, BORDER_RGB)
    Parts.HoverFade(head)
    head.icon = Parts.ItemIcon(head, ICON)
    head.icon:SetPoint("LEFT", ICON_X, 0)
    head.count = ns.Font(head, St.NAME_SIZE, nil, T.fg)
    head.count:SetPoint("RIGHT", -COUNT_X, 0)
    head.name = Line(head, St.NAME_SIZE, T.fg, true)
    head.name:SetPoint("TOPLEFT", head.icon, "TOPRIGHT", TEXT_GAP, TEXT_TOP - ICON_X)
    head.spec = Line(head, St.SMALL_SIZE, T.muted)
    head.spec:SetPoint("BOTTOMLEFT", head.icon, "BOTTOMRIGHT", TEXT_GAP, 0)
    head:SetScript("OnClick", HeadClicked)
    head:HookScript("OnEnter", HeadEnter)
    head:HookScript("OnLeave", GameTooltip_Hide)
    return head
end

local function PaintHeading(head, column)
    head.column = column
    head.icon.texture:SetTexture(ICON_PATH .. ns.BiSSpecIcons[column.spec.key])
    head.name:SetText(column.name)
    head.spec:SetText(L.SpecShort(column.spec))
    head.count:SetText(Parts.Fraction(column.have, column.total))
    local edge = column.used and T.accent or BORDER_RGB
    head.edge:SetColor(edge.r, edge.g, edge.b, 1)
    local fill = column.used and T.accent or T.panel
    head.fill:SetColorTexture(fill.r, fill.g, fill.b, column.used and St.TAB_SELECTED_FILL or 1)
end

local function PaintFilters(top, filter, counts)
    FILTER_ITEMS[1].label = ns.L(FILTER_ITEMS[1].word)
    for i = 2, #FILTER_ITEMS do
        local item = FILTER_ITEMS[i]
        item.label = FilterLabel(ns.L(item.word), counts[item.key])
    end
    Parts.SetTabs(top.tabs, FILTER_ITEMS)
    Parts.PaintTabs(top.tabs, filter)
end

B.View.COMPARE_H = HEAD_TOP + HEAD_H + HEAD_BOTTOM

function B.View.CompareColumns(width)
    local left = INSET + SLOT_W
    local w = math.floor((width - left - GAP - INSET) / 2)
    return w, left, left + w + GAP
end

function B.View.CompareHead(parent, view)
    local top = CreateFrame("Frame", nil, parent)
    top:SetHeight(B.View.COMPARE_H)
    top.tabs = Parts.Tabs(top, FILTER_W, FILTER_ITEMS, function(key) view:SetCompareFilter(key) end)
    top.tabs:SetPoint("TOPLEFT", INSET, 0)
    top.heads = { Heading(top), Heading(top) }
    return top
end

function B.View.PaintCompareHead(top, filter)
    PaintFilters(top, filter, B.Compare.counts)
    local w, left, right = B.View.CompareColumns(top:GetWidth())
    for i, head in ipairs(top.heads) do
        head:SetPoint("TOPLEFT", i == 1 and left or right, -HEAD_TOP)
        head:SetWidth(w)
        PaintHeading(head, B.Compare.columns[i])
    end
end
