-- Engine.lua: schedules a boss's reminders from the encounter start, cancels them when the fight ends, and plays them through as a test pull.
local ns = _G.NaowhForever

local RT = ns.RaidTools
local S = RT.Settings

local RANGED_CLASS = { HUNTER = true, MAGE = true, WARLOCK = true, PRIEST = true }
local RANGED_SPEC = { DRUID = 1, SHAMAN = 1 }
local FIRST_PHASE = { 0 }
local TEST_TAIL = 1

local timers = {}
local testing = false
local events

local Engine = {}
RT.Engine = Engine

local function Me()
    local _, classFile = UnitClass("player")
    local role = UnitGroupRolesAssigned("player")
    local spec = C_SpecializationInfo.GetSpecialization()
    local specID = spec and C_SpecializationInfo.GetSpecializationInfo(spec)
    local range = "melee"
    if role == "HEALER" or RANGED_CLASS[classFile] or (role ~= "TANK" and RANGED_SPEC[classFile] == spec) then
        range = "ranged"
    end
    return {
        name = UnitName("player"):lower(),
        role = role and role ~= "NONE" and role:lower() or nil,
        range = range,
        specID = specID and tostring(specID) or nil,
        class = classFile,
    }
end

local function After(delay, reminder, duration)
    if duration <= 0 then return end
    if delay <= 0 then
        RT.Display.Show(reminder, duration)
        return
    end
    timers[#timers + 1] = C_Timer.NewTimer(delay, function() RT.Display.Show(reminder, duration) end)
end

local function Schedule(reminders)
    local count, last = 0, 0
    for i = 1, #reminders do
        local r = reminders[i]
        local start = FIRST_PHASE[r.phase]
        if start and r.time >= 0 then
            local fires = start + r.time
            local lead = math.min(r.dur, fires)
            After(fires - lead, r, lead)
            count, last = count + 1, math.max(last, fires)
        end
    end
    return count, last
end

function Engine.Stop()
    for i = 1, #timers do timers[i]:Cancel() end
    wipe(timers)
    local wasTesting = testing
    testing = false
    RT.Display.Clear()
    if wasTesting then RT.Fire("TestEnded") end
end

function Engine.IsTesting()
    return testing
end

function Engine.TestPull(boss)
    Engine.Stop()
    local count, last = Schedule(RT.Alerts.For(boss.encounter, boss.name, Me()))
    if count == 0 then return false end
    timers[#timers + 1] = C_Timer.NewTimer(last + TEST_TAIL, Engine.Stop)
    testing = true
    RT.Fire("TestStarted")
    return true
end

local function OnEvent(_, event, encounterID, encounterName)
    if event == "ENCOUNTER_START" then
        RT.Display.Lock(true)
        Engine.Stop()
        if RT.InRaidInstance() then Schedule(RT.Alerts.For(encounterID, encounterName, Me())) end
    else
        Engine.Stop()
    end
end

local function Apply()
    if not RT.On() then
        if events then
            events:UnregisterAllEvents()
            Engine.Stop()
        end
        return
    end
    if not events then
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", OnEvent)
    end
    events:RegisterEvent("ENCOUNTER_START")
    events:RegisterEvent("ENCOUNTER_END")
end

local function OnSet(key)
    if key == "enabled" then Apply() end
end

hooksecurefunc(S, "Set", OnSet)

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", Apply)
