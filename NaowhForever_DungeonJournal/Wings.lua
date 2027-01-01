-- Wings.lua: which wing of a shared instance you are in, from the door you came in by, the mobs and bosses you meet there and the rooms you walk into.
local ns = _G.NaowhForever

local J = ns.Journal
local S = J.Settings
local Kills = J.Kills

local ZONE_EVENTS = { "LOADING_SCREEN_ENABLED", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS" }
local MOB_EVENTS = { "ENCOUNTER_START", "PARTY_KILL", "PLAYER_TARGET_CHANGED", "NAME_PLATE_UNIT_ADDED" }
-- Dire Maul's wings join up inside one instance, so a later mob can mean you walked into another wing.
local JOINED = { [429] = true }
local INSTANCE_ID = 8

local frame
local shown
local sure

local function Listen(on)
    for _, event in ipairs(MOB_EVENTS) do
        if on then frame:RegisterEvent(event) else frame:UnregisterEvent(event) end
    end
end

local function Check(event)
    local here = J.Current()
    if event == "PLAYER_ENTERING_WORLD" then
        sure = false
        J.ForgetWing(here and select(INSTANCE_ID, GetInstanceInfo()))
    end
    Listen(here ~= nil and here[2] ~= nil and not sure)
    local key = here and here[1].key
    if key == shown then return end
    shown = key
    if event ~= "PLAYER_ENTERING_WORLD" then Kills.NoteRun(here, false) end
end

local function Met(npc)
    if not (npc and J.SawNpc(npc)) then return end
    sure = not JOINED[select(INSTANCE_ID, GetInstanceInfo())]
    Check()
end

local function Saw(guid)
    if not guid or issecretvalue(guid) then return end
    Met(J.NpcID(guid))
end

local function Pulled(encounterID)
    if issecretvalue(encounterID) then return end
    local boss = Kills.BossFor(encounterID)
    Met(boss and boss.npc)
end

local function OnEvent(_, event, arg1, arg2)
    if event == "LOADING_SCREEN_ENABLED" then
        J.NoteDoor()
    elseif event == "ENCOUNTER_START" then
        Pulled(arg1)
    elseif event == "PARTY_KILL" then
        Saw(arg2)
    elseif event == "PLAYER_TARGET_CHANGED" then
        Saw(UnitGUID("target"))
    elseif event == "NAME_PLATE_UNIT_ADDED" then
        Saw(UnitGUID(arg1))
    else
        Check(event)
    end
end

local function Sync()
    local on = S.Get("enabled")
    if not on then J.ForgetWing() end
    if not (on or frame) then return end
    if not frame then
        frame = CreateFrame("Frame")
        frame:SetScript("OnEvent", OnEvent)
    end
    if not on then
        frame:UnregisterAllEvents()
        shown, sure = nil, false
        return
    end
    for _, event in ipairs(ZONE_EVENTS) do frame:RegisterEvent(event) end
end

local function OnSettingChanged(key)
    if key == "enabled" then Sync() end
end

S.OnChange(OnSettingChanged)
ns.OnApply(Sync)
