-- Engine.lua: schedules a boss's reminders from the encounter start, later phases from BigWigs' stage changes when it is loaded, and reminders set off by the boss's casts, long casts and emotes and by BigWigs' messages and bars; cancels them when the fight ends, and plays them through as a test pull.
local ns = _G.NaowhForever

local RT = ns.RaidTools
local S = RT.Settings

local RANGED_CLASS = { HUNTER = true, MAGE = true, WARLOCK = true, PRIEST = true }
local RANGED_SPEC = { DRUID = 1, SHAMAN = 1 }
local TEST_TAIL = 1
local MIN_SHOW = 1
local BOSS_UNIT = "^boss%d$"
local CAST_EVENTS = { "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_SUCCEEDED" }
local EMOTE_EVENTS = { "CHAT_MSG_RAID_BOSS_EMOTE", "CHAT_MSG_MONSTER_YELL", "CHAT_MSG_MONSTER_EMOTE" }
local CAST_START = { UNIT_SPELLCAST_START = true, UNIT_SPELLCAST_CHANNEL_START = true }
local END_EVENTS = { "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_CHANNEL_STOP" }
local CAST_END = { UNIT_SPELLCAST_STOP = true, UNIT_SPELLCAST_INTERRUPTED = true, UNIT_SPELLCAST_CHANNEL_STOP = true }
local UNIT_CHANGED = { PLAYER_TARGET_CHANGED = "target", PLAYER_FOCUS_CHANGED = "focus" }
local LONG_UNITS = { target = true, focus = true }
local SAME_CAST = 0.3
local BOSS_MOD_MESSAGES = { "BigWigs_Message", "BigWigs_Timer", "BigWigs_StopBar", "BigWigs_PauseBar", "BigWigs_StopBars",
    "BigWigs_OnBossDisable" }

local timers, stageTimers = {}, {}
local testing = false
local fight, fightID, stage
local casts, emotes, longs, msgs, bars
local modCount, barWaits = {}, {}
local castCount, castSeen, startSeen = {}, {}, {}
local emoteCount, longCount, open, fired = 0, {}, {}, {}
local lastCast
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

local function After(list, delay, reminder, duration)
    if duration <= 0 then return end
    if delay <= 0 then
        RT.Display.Show(reminder, duration)
        return
    end
    list[#list + 1] = C_Timer.NewTimer(delay, function() RT.Display.Show(reminder, duration) end)
end

local function Schedule(reminders, phase, list, start)
    local count, last = 0, start
    for i = 1, #reminders do
        local r = reminders[i]
        if r.phase == phase and r.time >= 0 then
            local lead = math.min(r.dur, r.time)
            After(list, start + r.time - lead, r, lead)
            count, last = count + 1, math.max(last, start + r.time)
        end
    end
    return count, last
end

local function Watch(on)
    local long = on and longs and next(longs) ~= nil
    for _, event in ipairs(CAST_EVENTS) do
        if long or on and casts and next(casts) then events:RegisterEvent(event) else events:UnregisterEvent(event) end
    end
    for _, event in ipairs(END_EVENTS) do
        if long then events:RegisterEvent(event) else events:UnregisterEvent(event) end
    end
    for event in pairs(UNIT_CHANGED) do
        if long then events:RegisterEvent(event) else events:UnregisterEvent(event) end
    end
    for _, event in ipairs(EMOTE_EVENTS) do
        if on and emotes and #emotes > 0 then events:RegisterEvent(event) else events:UnregisterEvent(event) end
    end
end

local function Fire(alert, elapsed, list)
    local times = RT.Alerts.TimesFor(alert, alert.phases[1])
    if #times == 0 then times = { 0 } end
    for _, time in ipairs(times) do
        local reminder = RT.Alerts.Reminder(alert, time)
        local delay = time - (elapsed or 0)
        local duration = math.max(MIN_SHOW, reminder.dur + math.min(delay, 0))
        if delay <= 0 then
            RT.Display.Show(reminder, duration)
        else
            list = list or timers
            list[#list + 1] = C_Timer.NewTimer(delay, function() RT.Display.Show(reminder, duration) end)
        end
    end
end

-- A long cast restarts its reminders: what is still waiting from the last one is dropped.
local function FireLong(alert, elapsed)
    local list = fired[alert]
    if list then Cancel(list) else list = {} end
    fired[alert] = list
    Fire(alert, elapsed, list)
end

local function Counted(event, spellID, castGUID)
    local readable = castGUID and not issecretvalue(castGUID)
    if CAST_START[event] then
        if readable then castSeen[castGUID] = true end
        startSeen[spellID] = true
        return true
    end
    if readable then return not castSeen[castGUID] end
    return not startSeen[spellID]
end

local function OnCast(event, unit, castGUID, spellID)
    if issecretvalue(unit) or issecretvalue(spellID) then return end
    local list = casts[spellID]
    if not list or not unit:match(BOSS_UNIT) or not Counted(event, spellID, castGUID) then return end
    local n = (castCount[spellID] or 0) + 1
    castCount[spellID] = n
    for _, alert in ipairs(list) do
        if RT.Alerts.CastMatches(alert.casts, n) then Fire(alert) end
    end
end

local function OnEmote(text)
    local hidden = issecretvalue(text)
    if not hidden then text = text:lower() end
    emoteCount = emoteCount + 1
    for _, alert in ipairs(emotes) do
        if alert.emote:find("%S") then
            if not hidden and text:find(alert.emote:lower(), 1, true) then Fire(alert) end
        elseif RT.Alerts.CastMatches(alert.casts, emoteCount) then
            Fire(alert)
        end
    end
end

local function OnLongStart(unit)
    if issecretvalue(unit) or not (LONG_UNITS[unit] or unit:match(BOSS_UNIT)) or not UnitCanAttack("player", unit) then
        return
    end
    local now = GetTime()
    if lastCast and now - lastCast.start < SAME_CAST and lastCast.unit ~= unit and UnitIsUnit(unit, lastCast.unit) then
        open[unit] = lastCast
        return
    end
    local cast = { unit = unit, start = now }
    lastCast, open[unit] = cast, cast
    for len, list in pairs(longs) do
        timers[#timers + 1] = C_Timer.NewTimer(len, function()
            local casting = false
            for _, c in pairs(open) do casting = casting or c == cast end
            if not casting then return end
            local n = (longCount[len] or 0) + 1
            longCount[len] = n
            for _, alert in ipairs(list) do
                if RT.Alerts.CastMatches(alert.casts, n) then FireLong(alert, len) end
            end
        end)
    end
end

function Engine.Stop()
    Cancel(timers)
    Cancel(stageTimers)
    for _, list in pairs(fired) do Cancel(list) end
    for _, list in pairs(barWaits) do Cancel(list) end
    fight, casts, emotes, longs, msgs, bars, lastCast = nil, nil, nil, nil, nil, nil, nil
    wipe(modCount)
    wipe(barWaits)
    emoteCount = 0
    wipe(castCount)
    wipe(castSeen)
    wipe(startSeen)
    wipe(longCount)
    wipe(open)
    wipe(fired)
    if events then Watch(false) end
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
    local reminders = RT.Alerts.For(boss.encounter, boss.name, Engine.Me())
    local phases, seen = {}, {}
    for i = 1, #reminders do
        local phase = reminders[i].phase
        if not seen[phase] then
            seen[phase] = true
            phases[#phases + 1] = phase
        end
    end
    table.sort(phases)
    local count, start = 0, 0
    for _, phase in ipairs(phases) do
        local n, last = Schedule(reminders, phase, timers, start)
        if n > 0 then count, start = count + n, last + TEST_TAIL end
    end
    if count == 0 then return false end
    timers[#timers + 1] = C_Timer.NewTimer(start, Engine.Stop)
    testing = true
    RT.Fire("TestStarted")
    return true
end

local function OnEvent(_, event, ...)
    if event == "ENCOUNTER_START" then
        local encounterID, encounterName = ...
        RT.Display.Lock(true)
        Engine.Stop()
        if RT.InRaidInstance() then
            local me = Engine.Me()
            fight, fightID, stage = RT.Alerts.For(encounterID, encounterName, me), encounterID, 1
            casts, emotes, longs, msgs, bars = RT.Alerts.Watches(encounterID, encounterName, me)
            Schedule(fight, 1, timers, 0)
            Watch(true)
        end
    elseif event == "ENCOUNTER_END" then
        Engine.Stop()
    elseif CAST_START[event] or event == "UNIT_SPELLCAST_SUCCEEDED" then
        if casts then OnCast(event, ...) end
        if CAST_START[event] and longs and next(longs) then OnLongStart((...)) end
    elseif CAST_END[event] then
        local unit = ...
        if not issecretvalue(unit) and open[unit] then
            local cast = open[unit]
            for u, c in pairs(open) do
                if c == cast then open[u] = nil end
            end
        end
    elseif UNIT_CHANGED[event] then
        open[UNIT_CHANGED[event]] = nil
    elseif emotes then
        OnEmote((...))
    end
end

local function OnStage(_, module, newStage)
    if not fight or newStage == stage then return end
    if fightID ~= 0 and not module:IsEncounterID(fightID) then return end
    stage = newStage
    Cancel(stageTimers)
    if stage > 1 then Schedule(fight, stage, stageTimers, 0) end
end

-- BigWigs: a message reminder fires like a cast reminder; a bar reminder comes up when the bar has its
-- Fire At seconds left and stays up for Show This Early. A bar that is stopped, paused or restarted takes
-- its waiting reminders with it. Keys, durations or texts the game hides are skipped, never stored.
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

local function OnMessage(module, key)
    if not msgs or Secret(key) or key == nil or not ThisFight(module) then return end
    key = tostring(key)
    local list = msgs[key]
    if not list then return end
    local n = ModCount("msg", key)
    for _, alert in ipairs(list) do
        if RT.Alerts.CastMatches(alert.casts, n) then Fire(alert) end
    end
end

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
            local reminder = RT.Alerts.Reminder(alert, 0)
            local stay = math.max(MIN_SHOW, alert.lead)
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
        BigWigsLoader.RegisterMessage(Engine, "BigWigs_SetStage", OnStage)
        for _, message in ipairs(BOSS_MOD_MESSAGES) do BigWigsLoader.RegisterMessage(Engine, message, OnBossMod) end
    end
    Apply()
end)
