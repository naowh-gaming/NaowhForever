-- Dock.lua: the Junk List and Bag Space sit against the bag window while it is open, and go back to their own spots when it closes (Bags.Dock).
local ns = _G.NaowhForever

local B = ns.Bags
local S = B.Settings

local GAP = 4
local BAG_SPACE = "NaowhForeverBagSpace"

local saved = {}
local docked, listHooked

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

local function Beside(frame, window, point, relative, x, y)
    Save(frame)
    frame:ClearAllPoints()
    frame:SetPoint(point, window, relative, x, y)
end

function Dock.Attach(window)
    if not S.Get("dock") then return end
    docked = window
    local space = _G[BAG_SPACE]
    if space then Beside(space, window, "BOTTOMRIGHT", "TOPRIGHT", 0, GAP) end
end

function Dock.Detach()
    docked = nil
    for frame in pairs(saved) do Restore(frame) end
end

function Dock.JunkList(window)
    if not ns.OpenScrapList then return end
    local list = ns.ScrapListWindow and ns.ScrapListWindow()
    if list and list:IsShown() then return list:Hide() end
    ns.OpenScrapList()
    list = ns.ScrapListWindow and ns.ScrapListWindow()
    if list and S.Get("dock") and docked == window then
        Beside(list, window, "TOPRIGHT", "TOPLEFT", -GAP, 0)
        if not listHooked then
            listHooked = true
            list:HookScript("OnHide", Restore)
        end
    end
end
