-- AutoGreed.lua: Auto Greed Green Items, Greed rolled for you on the green items a dungeon drops.
local ns = _G.NaowhForever

local S = ns.QoLSettings
local Items = ns.Shared.Items

local DUNGEON = "party"
local GREED = 2
local UNCOMMON = Enum.ItemQuality.Uncommon

local held = {}
local events

local function OnBisLists(rollID)
    return ns.OnBisLists ~= nil and ns.OnBisLists(Items.IDFrom(GetLootRollItemLink(rollID)))
end

local function Roll(rollID)
    local _, _, _, quality, bindOnPickup, _, canGreed, _, _, _, _, _, canTransmog = GetLootRollItemInfo(rollID)
    if quality ~= UNCOMMON or not canGreed or canTransmog then return end
    if bindOnPickup and not S.Get("lootBindConfirm") then return end
    if OnBisLists(rollID) then return end
    RollOnLoot(rollID, GREED)
end

local function Queued(rollID)
    for _, roll in ipairs(GroupLootContainer.waitingRolls) do
        if roll.rollID == rollID then return true end
    end
    return false
end

local function RollHeld()
    local i = 1
    while held[i] do
        if Queued(held[i]) then
            i = i + 1
        else
            Roll(table.remove(held, i))
        end
    end
end

local function RollSoon()
    if held[1] then C_Timer.After(0, RollHeld) end
end

local function OnEvent(_, _, rollID)
    local _, kind = IsInInstance()
    if kind ~= DUNGEON then return end
    held[#held + 1] = rollID
    RollSoon()
end

local function Apply()
    if not (S.Get("enabled") and S.Get("autoGreed")) or ns.GamepadStandDown() then
        if events then events:UnregisterAllEvents() end
        wipe(held)
        return
    end
    if not events then
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", OnEvent)
        hooksecurefunc("GroupLootContainer_AddRoll", RollSoon)
    end
    events:RegisterEvent("START_LOOT_ROLL")
end

S.OnChange(function(key)
    if key == "enabled" or key == "autoGreed" then Apply() end
end)
ns.OnApply(Apply)
Apply()
