-- LootZones.lua: the farm zones, where the loot session starts and pauses by itself and the Gold per Hour Box can show only there (LF.AddFarmZone).
local ns = _G.NaowhForever

local S = ns.QoLSettings
local LF = ns.LootFeed

local SEPARATOR = ", "
local SESSION_KEYS = { enabled = true, lootFeed = true, lootFeedAutoStart = true, lootFeedZones = true }
local BOX_KEYS = { lootFeedGPHBox = true, lootFeedGPHZones = true }

local events, inside

local function AutoStart()
    return LF.On() and S.Get("lootFeedAutoStart") == true
end

local function BoxZones()
    return LF.On() and S.Get("lootFeedGPHBox") and S.Get("lootFeedGPHZones")
end

local function Listed(zone)
    if not zone or zone == "" then return false end
    zone = zone:lower()
    for name in S.Get("lootFeedZones"):gmatch("[^,]+") do
        if strtrim(name):lower() == zone then return true end
    end
    return false
end

local function Check()
    local now = Listed(GetRealZoneText())
    if now == inside then return end
    local was = inside
    inside = now
    local _, _, _, running = LF.Session()
    if now and not running then
        LF.StartStop()
    elseif was and not now and running then
        LF.StartStop()
    end
end

local function OnZoneChanged()
    if AutoStart() then Check() end
    if BoxZones() then LF.ApplyBox() end
end

local function Apply()
    if not AutoStart() then inside = nil end
    if not (AutoStart() or BoxZones()) then
        if events then events:UnregisterAllEvents() end
        return
    end
    if not events then
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", OnZoneChanged)
    end
    events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
end

function LF.InFarmZone()
    return Listed(GetRealZoneText())
end

function LF.AddFarmZone()
    local zone = GetRealZoneText()
    if not zone or zone == "" or Listed(zone) then return end
    local zones = strtrim(S.Get("lootFeedZones"))
    S.Set("lootFeedZones", zones == "" and zone or zones .. SEPARATOR .. zone)
    ns.UI:RefreshPage(true)
end

hooksecurefunc(S, "Set", function(key)
    if not (SESSION_KEYS[key] or BOX_KEYS[key]) then return end
    Apply()
    if SESSION_KEYS[key] and AutoStart() then Check() end
end)
ns.OnApply(Apply)

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", Apply)
