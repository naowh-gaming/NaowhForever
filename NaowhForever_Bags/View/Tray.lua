-- Tray.lua: your empty sections that are out of sight, as titles on a strip outside the window while you hold an item, so it can still be dropped on them (Bags.Tray).
local ns = _G.NaowhForever

local Shared = ns.Shared
local Parts, St = Shared.Parts, Shared.Style
local T = ns.THEME
local B = ns.Bags
local S = B.Settings
local C = B.C
local Layout = B.Layout

local SETTING = "hideEmpty"
local GAP, CHIP_GAP = 4, 6
local CHIP_H, CHIP_INSET = 24, 8
local LEVEL = 20
local TEXT_HEAD = ns.L("Empty Sections")
local TEXT_TIP = ns.L("Drop an item here to pin it to this section.")

local trays = {}

local Tray = {}
B.Tray = Tray

local function NewTray(v)
    local tray = CreateFrame("Frame", nil, v.content:GetParent())
    tray:SetClampedToScreen(true)
    tray:SetFrameLevel(tray:GetParent():GetFrameLevel() + LEVEL)
    tray:EnableMouse(true)
    local backdrop = Parts.Backdrop(tray)
    backdrop:Paint(1)
    if ns.foreverSkin then ns.Border(tray, St.BORDER_RGB) else Parts.WindowEdge(tray, backdrop.gradient) end
    B.Themes.Paint(tray)
    tray.head = ns.Font(tray, St.SMALL_SIZE, nil, T.muted)
    tray.head:SetPoint("TOPLEFT", C.BAG_PAD, -C.BAG_PAD)
    tray.head:SetText(TEXT_HEAD)
    tray.chips = {}
    trays[v] = tray
    return tray
end

local function DropTip(chip)
    if GameTooltip:IsOwned(chip) then GameTooltip:Hide() end
end

local function NewChip(v, tray)
    local chip = Layout.NewTarget(v, tray, TEXT_TIP)
    chip:SetHeight(CHIP_H)
    chip:SetScript("OnHide", DropTip)
    chip.text:SetPoint("LEFT", CHIP_INSET, 0)
    chip.text:SetPoint("RIGHT", -CHIP_INSET, 0)
    ns.Solid(chip, "BACKGROUND", T.panel, 1):SetAllPoints()
    ns.Border(chip, T.line)
    tray.chips[#tray.chips + 1] = chip
    return chip
end

local function Fill(v, tray, ids)
    local room = tray:GetParent():GetWidth() - 2 * C.BAG_PAD
    local x, y, widest = 0, C.BAG_PAD + C.LABEL_H, tray.head:GetUnboundedStringWidth()
    for i, id in ipairs(ids) do
        local chip = tray.chips[i] or NewChip(v, tray)
        Layout.Aim(chip, id)
        local width = math.min(room, math.ceil(chip.text:GetUnboundedStringWidth()) + 2 * CHIP_INSET)
        if x > 0 and x + width > room then x, y = 0, y + CHIP_H + CHIP_GAP end
        chip:SetWidth(width)
        chip:ClearAllPoints()
        chip:SetPoint("TOPLEFT", C.BAG_PAD + x, -y)
        chip:Show()
        widest = math.max(widest, x + width)
        x = x + width + CHIP_GAP
    end
    for i = #ids + 1, #tray.chips do tray.chips[i]:Hide() end
    tray:SetSize(widest + 2 * C.BAG_PAD, y + CHIP_H + C.BAG_PAD)
end

local function Spot(tray, left, right, top, bottom)
    local wide, tall = tray:GetWidth() + GAP, tray:GetHeight() + GAP
    local scale = UIParent:GetEffectiveScale() / tray:GetEffectiveScale()
    local above = UIParent:GetHeight() * scale - top >= tall
    if not above and bottom >= tall then return left, bottom - tall end
    if not above and left >= wide then return left - wide, top + GAP - tall end
    if not above and UIParent:GetWidth() * scale - right >= wide then return right + GAP, top + GAP - tall end
    return left, top + GAP
end

local function Place(tray)
    local window = tray:GetParent()
    local left, right, top, bottom = window:GetLeft(), window:GetRight(), window:GetTop(), window:GetBottom()
    if not (left and right and top and bottom) then return false end
    tray:ClearAllPoints()
    tray:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", Spot(tray, left, right, top, bottom))
    return true
end

local function Wanted()
    return S.Get(SETTING) and GetCursorInfo() == "item" and not B.Sorter.Running()
end

function Tray.Update(v)
    local tray = trays[v]
    if not Wanted() then
        if tray then tray:Hide() end
        return
    end
    if tray and tray:IsShown() and tray.mode == v.mode then return end
    local ids = Layout.Out(v)
    if #ids == 0 then
        if tray then tray:Hide() end
        return
    end
    tray = tray or NewTray(v)
    tray.mode = v.mode
    Fill(v, tray, ids)
    tray:SetShown(Place(tray))
end

S.OnChange(function(key)
    if key ~= SETTING then return end
    for _, tray in pairs(trays) do tray:Hide() end
end)
