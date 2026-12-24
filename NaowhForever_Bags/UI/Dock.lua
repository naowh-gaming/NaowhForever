-- Dock.lua: Bag Space sits against the bag window while it is open, and goes back to its own spot when it closes (Bags.Dock).
local ns = _G.NaowhForever

local B = ns.Bags
local S = B.Settings

local GAP = 4
local BAG_SPACE = "NaowhForeverBagSpace"

local saved = {}

local Dock = {}
B.Dock = Dock

local function Save(frame)
    if saved[frame] then return end
    local points = {}
    for i = 1, frame:GetNumPoints() do points[i] = { frame:GetPoint(i) } end
    saved[frame] = points
end

local function Restore(frame)
    local points = saved[frame]
    if not points then return end
    saved[frame] = nil
    frame:ClearAllPoints()
    for _, p in ipairs(points) do frame:SetPoint(unpack(p)) end
end

local function Keyring(window, flyout, left, right)
    if not flyout:IsShown() then return end
    local width = flyout:GetWidth() + GAP
    local onLeft = left >= width or left >= right
    flyout:ClearAllPoints()
    if onLeft then
        flyout:SetPoint("TOPRIGHT", window, "TOPLEFT", -GAP, 0)
    else
        flyout:SetPoint("TOPLEFT", window, "TOPRIGHT", GAP, 0)
    end
    return onLeft, width
end

local function PlaceSpace(space, window, left, right, above, below, keyLeft, keyWidth)
    local scale = space:GetEffectiveScale() / window:GetEffectiveScale()
    local halfW, halfH = space.cardW / 2, space.cardH / 2
    local x, y = -space.cardX, -space.cardY
    local need = (space.cardH + GAP) * scale
    local point
    local leftGap = keyLeft and keyWidth or 0
    local rightGap = keyWidth and not keyLeft and keyWidth or 0
    if above < need and below < need
        and math.max(left - leftGap, right - rightGap) >= (space.cardW + GAP) * scale then
        if left - leftGap > right - rightGap then
            point, x = "LEFT", x - halfW - GAP - leftGap / scale
        else
            point, x = "RIGHT", x + halfW + GAP + rightGap / scale
        end
    else
        local up = above >= need or above >= below
        local alignRight = left >= right
        point = (up and "TOP" or "BOTTOM") .. (alignRight and "RIGHT" or "LEFT")
        x = x + (alignRight and -halfW or halfW)
        y = y + (up and 1 or -1) * (halfH + GAP)
    end
    Save(space)
    space:ClearAllPoints()
    space:SetPoint("CENTER", window, point, x, y)
end

function Dock.Attach(window, flyout)
    local space = _G[BAG_SPACE]
    if not S.Get("dock") then
        if space and saved[space] then Restore(space) end
        space = nil
    end
    if not (flyout:IsShown() or (space and space.cardW)) then return end
    local left, right, top, bottom = window:GetLeft(), window:GetRight(), window:GetTop(), window:GetBottom()
    if not (left and right and top and bottom) then return end
    local scale = UIParent:GetEffectiveScale() / window:GetEffectiveScale()
    right = UIParent:GetWidth() * scale - right
    local onLeft, width = Keyring(window, flyout, left, right)
    if not (space and space.cardW) then return end
    PlaceSpace(space, window, left, right, UIParent:GetHeight() * scale - top, bottom, onLeft, width)
end

function Dock.Detach()
    for frame in pairs(saved) do Restore(frame) end
end
