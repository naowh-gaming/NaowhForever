-- AlertPopups.lua: Move Alert Pop-ups, the game's pop-ups for loot, achievements and the like stacked up from a spot set in the HUD Editor.
local ns = _G.NaowhForever

local S = ns.QoLSettings

local PAGE, CARD = "QoL/Loot & Items", "QoL/Loot & Items:lootTrade"
local ORDER = 11
local MOVER_LABEL = "Alert Pop-ups"
local POPUP_W, POPUP_H = 276, 96

local anchor

local function On()
    return S.Get("enabled") and S.Get("moveAlerts")
end

local function Restack(alerts)
    if not On() or alerts.baseAnchorFrame ~= alerts then return end
    for _, system in ipairs(alerts.alertFrameSubSystems) do
        local pool = system.alertFramePool
        local popup = pool and pool:GetNextActive()
        if popup then
            popup:SetPoint("BOTTOM", anchor, "BOTTOM", 0, 0)
            return
        end
    end
end

local function ShowMover()
    anchor.mover:SetShown(On() and ns.IsUnlockModeActive())
end

local function SavePosition(pos)
    S.Set("moveAlertsPos", pos)
end

local function Build()
    anchor = CreateFrame("Frame", nil, UIParent)
    anchor:SetSize(POPUP_W, POPUP_H)
    anchor:SetMovable(true)
    anchor:SetClampedToScreen(true)
    anchor.mover = ns.UI.AttachMover(anchor, MOVER_LABEL, SavePosition, PAGE, CARD)
    hooksecurefunc(AlertFrame, "UpdateAnchors", Restack)
    hooksecurefunc(ns, "ShowUnlockMode", ShowMover)
    hooksecurefunc(ns, "HideUnlockMode", ShowMover)
end

local function Apply()
    if On() then
        if not anchor then Build() end
        local pos = S.Get("moveAlertsPos")
        anchor:ClearAllPoints()
        anchor:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    end
    if anchor then ShowMover() end
end

S.OnChange(function(key)
    if key == "enabled" or key == "moveAlerts" then Apply() end
end)
ns.OnApply(Apply)
Apply()

ns.Shared.Settings.Page(PAGE, S):Card({
    id = "alertPopups", name = "Alert Pop-ups", order = ORDER, into = "lootTrade",
    rows = {
        { key = "moveAlerts", label = "Move Alert Pop-ups", toggle = true,
          help = "Adds a HUD Editor box for the game's loot, achievement and other pop-ups." },
    },
})
