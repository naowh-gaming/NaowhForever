-- BiomeText.lua: a movable biome label independent of Zone Info's map and current-zone panels.
local ns = _G.NaowhForever
local Z, S = ns.ZoneInfo, ns.QoLSettings
local PAGE, CARD = "QoL/Map & Pins", "QoL/Map & Pins:biomeText"
local LABEL = "Biome Text"
local MIN_WIDTH, PADDING = 120, 12
local INSTANCE_ID = 8
local EVENTS = { "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS",
    "PLAYER_REGEN_ENABLED" }
local frame, current

local function Paint()
    local editing = ns.IsUnlockModeActive()
    local text = current or ""
    if editing and text == "" then text = ns.L("Forest and Grassland") end
    frame.text:SetText(text)
    frame:SetSize(math.max(MIN_WIDTH, frame.text:GetStringWidth() + PADDING), S.Get("biomeTextFontSize") + PADDING)
    frame.text:SetShown(not editing)
    frame.mover:SetShown(editing)
    frame:SetShown(text ~= "")
end

local function ZoneName()
    if IsInInstance() then
        local area = ns.BiomeInstances[select(INSTANCE_ID, GetInstanceInfo())]
        return area and C_Map.GetAreaInfo(area)
    end
    local mapID = Z.ZoneMap(C_Map.GetBestMapForUnit("player"))
    local info = mapID and Z.MapInfo(mapID)
    return info and info.name
end

local function Refresh()
    if not InCombatLockdown() then current = Z.BiomeText(ZoneName(), GetSubZoneText()) end
    Paint()
end

local function EditorChanged()
    if S.Get("enabled") and S.Get("biomeText") then Paint() end
end

local function Save(pos)
    S.Set("biomeTextPos", pos)
end

local function Build()
    frame = CreateFrame("Frame", "NaowhForeverBiomeText", UIParent)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame.text = ns.Font(frame, S.Get("biomeTextFontSize"))
    frame.text:SetPoint("CENTER")
    frame.mover = ns.UI.AttachMover(frame, LABEL, Save, PAGE, CARD)
    frame:SetScript("OnEvent", Refresh)
    hooksecurefunc(ns, "ShowUnlockMode", EditorChanged)
    hooksecurefunc(ns, "HideUnlockMode", EditorChanged)
end

local function Apply()
    if not (S.Get("enabled") and S.Get("biomeText")) then
        if frame then
            frame:UnregisterAllEvents()
            frame.mover:Hide()
            frame:Hide()
            current = nil
        end
        return
    end
    if not frame then Build() end
    for _, event in ipairs(EVENTS) do frame:RegisterEvent(event) end
    local pos = S.Get("biomeTextPos")
    frame:ClearAllPoints()
    frame:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    ns.Shared.Parts.HudFont(frame.text, S.Get("biomeTextFont"), S.Get("biomeTextFontSize"), S.Get("biomeTextOutline"))
    Refresh()
end

local function OnSetting(key)
    if key == "enabled" or key ~= "biomeTextPos" and key:find("^biomeText") then Apply() end
end

S.OnChange(OnSetting)
ns.OnApply(Apply)
Apply()
