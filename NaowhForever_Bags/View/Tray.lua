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
local STRATA = "DIALOG"
local BAG_SPACE = "NaowhForeverBagSpace"
local ABOVE, BELOW, LEFT, RIGHT = 1, 2, 3, 4
local SIDES = { ABOVE, BELOW, LEFT, RIGHT }
local TEXT_HEAD = ns.L("Empty Sections")
local TEXT_TIP = ns.L("Drop an item here to pin it to this section.")

local trays, made, avoided = {}, {}, {}

local Tray = {}
B.Tray = Tray

local function NewTray(v)
    local tray = CreateFrame("Frame", nil, v.content:GetParent())
    tray:SetClampedToScreen(true)
    tray:SetFrameStrata(STRATA)
    tray:EnableMouse(true)
    local backdrop = Parts.Backdrop(tray)
    backdrop:Paint(1)
    if ns.foreverSkin then ns.Border(tray, St.BORDER_RGB) else Parts.WindowEdge(tray, backdrop.gradient) end
    B.Themes.Paint(tray)
    tray.head = ns.Font(tray, St.SMALL_SIZE, nil, T.muted)
    tray.head:SetPoint("TOPLEFT", C.BAG_PAD, -C.BAG_PAD)
    tray.head:SetText(TEXT_HEAD)
    tray.chips = {}
    trays[v], made[#made + 1] = tray, tray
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

local function Rect(region)
    local left, bottom, width, height = region:GetScaledRect()
    if not left then return nil end
    return { left = left, bottom = bottom, right = left + width, top = bottom + height }
end

local function Logo(window)
    local portrait = window.forever and window.forever.portrait
    return portrait and (portrait.ringArt or portrait.ring) or window.logo
end

local function Room(tray)
    local window = tray:GetParent()
    local home = Rect(window)
    if not home then return nil end
    return (home.right - Rect(Logo(window)).right) / tray:GetEffectiveScale() - GAP - 2 * C.BAG_PAD
end

local function Fill(v, tray, ids, room)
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

local function Add(walls, region)
    if region and region:IsVisible() then walls[#walls + 1] = Rect(region) end
end

local function Walls(tray)
    local walls = {}
    for _, frame in ipairs(avoided) do
        Add(walls, frame.forever or frame)
        if frame.forever then Add(walls, Logo(frame)) end
    end
    local space = _G[BAG_SPACE]
    Add(walls, space and space.card)
    for _, other in ipairs(made) do
        if other ~= tray then Add(walls, other) end
    end
    return walls
end

local function Hit(walls, x, y, w, h)
    for _, wall in ipairs(walls) do
        if x < wall.right and x + w > wall.left and y < wall.top and y + h > wall.bottom then return wall end
    end
end

local function Past(walls, side, x, y, w, h, gap)
    local wall = Hit(walls, x, y, w, h)
    while wall do
        if side == ABOVE then
            y = wall.top + gap
        elseif side == BELOW then
            y = wall.bottom - gap - h
        elseif side == LEFT then
            x = wall.left - gap - w
        else
            x = wall.right + gap
        end
        wall = Hit(walls, x, y, w, h)
    end
    return x, y
end

local function Between(value, low, high)
    return math.max(low, math.min(value, high))
end

local function Spot(tray, home, logo, w, h, gap)
    local screen, walls = Rect(UIParent), Walls(tray)
    local farX, farY = screen.right - w, screen.top - h
    local clear = logo.right + gap
    for _, side in ipairs(SIDES) do
        local x = side == ABOVE and logo.top > home.top and clear or home.left
        x = Between(x, screen.left, farX)
        local y = Between(home.top - h, screen.bottom, farY)
        x, y = Past(walls, side, x, y, w, h, gap)
        if x >= screen.left and x <= farX and y >= screen.bottom and y <= farY then return x, y end
    end
    return Between(clear, screen.left, farX), Between(home.top + gap, screen.bottom, farY)
end

local function Place(tray)
    local window, scale = tray:GetParent(), tray:GetEffectiveScale()
    local home, logo = Rect(window.forever or window), Rect(Logo(window))
    local x, y = Spot(tray, home, logo, tray:GetWidth() * scale, tray:GetHeight() * scale, GAP * scale)
    local screen = Rect(UIParent)
    tray:ClearAllPoints()
    tray:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", (x - screen.left) / scale, (y - screen.bottom) / scale)
end

local function Settle()
    for _ = 1, #made do
        for _, tray in ipairs(made) do
            local at = tray:IsVisible() and Rect(tray)
            if at and Hit(Walls(tray), at.left, at.bottom, at.right - at.left, at.top - at.bottom) then Place(tray) end
        end
    end
end

local function Wanted()
    return S.Get(SETTING) and GetCursorInfo() == "item" and not B.Sorter.Running()
end

local function Show(v)
    local tray = trays[v]
    if tray and tray:IsShown() and tray.mode == v.mode then return end
    local ids = Layout.Out(v)
    if #ids == 0 then
        if tray then tray:Hide() end
        return
    end
    tray = tray or NewTray(v)
    tray.mode = v.mode
    local room = Room(tray)
    tray:SetShown(room ~= nil)
    if not room then return end
    Fill(v, tray, ids, room)
    Place(tray)
end

function Tray.Avoid(frame)
    avoided[#avoided + 1] = frame
end

function Tray.Update(v)
    if Wanted() then
        Show(v)
        Settle()
    elseif trays[v] then
        trays[v]:Hide()
    end
end

S.OnChange(function(key)
    if key ~= SETTING then return end
    for _, tray in ipairs(made) do tray:Hide() end
end)
