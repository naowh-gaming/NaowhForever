-- Engine.lua: fires a boss's reminders from BigWigs: on an ability's message, or when its bar has a set number of seconds left; cancels them when the bar stops or the fight ends.
local ns = _G.NaowhForever

local RT = ns.RaidTools
local S = RT.Settings

local RANGED_CLASS = { HUNTER = true, MAGE = true, WARLOCK = true, PRIEST = true }
local RANGED_SPEC = { DRUID = 1, SHAMAN = 1 }
local MIN_SHOW = 1
local BOSS_MOD_MESSAGES = { "BigWigs_Message", "BigWigs_Timer", "BigWigs_StopBar", "BigWigs_PauseBar", "BigWigs_StopBars",
    "BigWigs_OnBossDisable" }

local fight, fightID
local msgs, bars
local modCount, barWaits, fired = {}, {}, {}
local events

local Engine = {}
RT.Engine = Engine

function Engine.Me()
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

local function Cancel(list)
    for i = 1, #list do list[i]:Cancel() end
    wipe(list)
end

function Engine.Stop()
    for _, list in pairs(barWaits) do Cancel(list) end
    for _, list in pairs(fired) do Cancel(list) end
    fight, msgs, bars = nil, nil, nil
    wipe(modCount)
    wipe(barWaits)
    wipe(fired)
    RT.Display.Clear()
end

-- Keys, durations or texts the game hides are skipped, never stored.
local function Secret(value)
    return issecretvalue ~= nil and issecretvalue(value)
end

local function ThisFight(module)
    if not fight then return false end
    if fightID == 0 or type(module) ~= "table" or not module.IsEncounterID then return true end
    return module:IsEncounterID(fightID)
end

local function ModCount(kind, key)
    local id = kind .. ":" .. key
    modCount[id] = (modCount[id] or 0) + 1
    return modCount[id]
end

local function Stay(alert)
    return math.max(MIN_SHOW, alert.lead)
end

local function OnMessage(module, key)
    if not msgs or Secret(key) or key == nil or not ThisFight(module) then return end
    key = tostring(key)
    local list = msgs[key]
    if not list then return end
    local n = ModCount("msg", key)
    for _, alert in ipairs(list) do
        if RT.Alerts.CastMatches(alert.casts, n) then RT.Display.Show(RT.Alerts.Reminder(alert), Stay(alert)) end
    end
end

-- A bar reminder comes up when its bar has Fire At seconds left; a restarted bar replaces the wait,
-- and a bar that stops or pauses takes it with it.
local function OnBar(module, key, duration, text)
    if not bars or Secret(key) or Secret(duration) or key == nil or not ThisFight(module) then return end
    if type(duration) ~= "number" then return end
    key = tostring(key)
    local list = bars[key]
    if not list then return end
    if Secret(text) then text = nil end
    local n = ModCount("bar", key)
    for _, alert in ipairs(list) do
        if RT.Alerts.CastMatches(alert.casts, n) then
            local waiting = fired[alert]
            if waiting then Cancel(waiting) else waiting = {} end
            fired[alert] = waiting
            local reminder, stay = RT.Alerts.Reminder(alert), Stay(alert)
            local delay = duration - (alert.barLeft or 0)
            if delay <= 0 then
                RT.Display.Show(reminder, stay)
            else
                local timer = C_Timer.NewTimer(delay, function() RT.Display.Show(reminder, stay) end)
                waiting[#waiting + 1] = timer
                if text then
                    barWaits[text] = barWaits[text] or {}
                    table.insert(barWaits[text], timer)
                end
            end
        end
    end
end

local function OnBossMod(event, ...)
    if event == "BigWigs_Message" then
        local module, key = ...
        OnMessage(module, key)
    elseif event == "BigWigs_Timer" then
        local module, key, duration, _, text = ...
        OnBar(module, key, duration, text)
    elseif event == "BigWigs_StopBar" or event == "BigWigs_PauseBar" then
        local _, text = ...
        if text == nil or Secret(text) or not barWaits[text] then return end
        Cancel(barWaits[text])
        barWaits[text] = nil
    elseif event == "BigWigs_StopBars" or event == "BigWigs_OnBossDisable" then
        for _, list in pairs(barWaits) do Cancel(list) end
        wipe(barWaits)
    end
end

local function OnEvent(_, event, ...)
    if event == "ENCOUNTER_START" then
        local encounterID, encounterName = ...
        RT.Display.Lock(true)
        Engine.Stop()
        if RT.InRaidInstance() then
            fight, fightID = true, encounterID
            msgs, bars = RT.Alerts.Watches(encounterID, encounterName, Engine.Me())
        end
    elseif event == "ENCOUNTER_END" then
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
boot:SetScript("OnEvent", function()
    if BigWigsLoader then
        for _, message in ipairs(BOSS_MOD_MESSAGES) do BigWigsLoader.RegisterMessage(Engine, message, OnBossMod) end
    end
    Apply()
end)
