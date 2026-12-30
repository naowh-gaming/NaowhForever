-- AutoGreed.lua: Auto Greed Green Items, Greed rolled for you on the green items a dungeon drops.
local ns = _G.NaowhForever

local S = ns.QoLSettings
local Items = ns.Shared.Items

local DUNGEON = "party"
local GREED = 2
local UNCOMMON = Enum.ItemQuality.Uncommon

local events

local function OnBisLists(rollID)
    return ns.OnBisLists ~= nil and ns.OnBisLists(Items.IDFrom(GetLootRollItemLink(rollID)))
end

local function Roll(rollID)
    local _, _, _, quality, bindOnPickup, _, canGreed = GetLootRollItemInfo(rollID)
    if quality ~= UNCOMMON or not canGreed then return end
    if bindOnPickup and not S.Get("lootBindConfirm") then return end
    if OnBisLists(rollID) then return end
    RollOnLoot(rollID, GREED)
end

local function OnEvent(_, _, rollID)
    local _, kind = IsInInstance()
    if kind ~= DUNGEON then return end
    C_Timer.After(0, function() Roll(rollID) end)
end

local function Apply()
    if not (S.Get("enabled") and S.Get("autoGreed")) then
        if events then events:UnregisterAllEvents() end
        return
    end
    if not events then
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", OnEvent)
    end
    events:RegisterEvent("START_LOOT_ROLL")
end

S.OnChange(function(key)
    if key == "enabled" or key == "autoGreed" then Apply() end
end)
ns.OnApply(Apply)
Apply()
