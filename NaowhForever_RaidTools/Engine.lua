-- Engine.lua: fires a boss's reminders from BigWigs and DBM: on an ability's message, or when its bar has a set number of seconds left; custom ones also from the pull (later phases from BigWigs' stages), boss casts, long casts and emotes. Cancels them when the bar stops or pauses, or the fight ends.
local ns = _G.NaowhForever

local RT = ns.RaidTools
local S = RT.Settings

local RANGED_CLASS = { HUNTER = true, MAGE = true, WARLOCK = true, PRIEST = true }
local RANGED_SPEC = { DRUID = 1, SHAMAN = 1 }
local MIN_SHOW = 1
local EARLY = 5
local BOSS_UNIT = "^boss%d$"
local CAST_EVENTS = { "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_SUCCEEDED" }
local EMOTE_EVENTS = { "CHAT_MSG_RAID_BOSS_EMOTE", "CHAT_MSG_MONSTER_YELL", "CHAT_MSG_MONSTER_EMOTE" }
local CAST_START = { UNIT_SPELLCAST_START = true, UNIT_SPELLCAST_CHANNEL_START = true }
local END_EVENTS = { "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_CHANNEL_STOP" }
local CAST_END = { UNIT_SPELLCAST_STOP = true, UNIT_SPELLCAST_INTERRUPTED = true, UNIT_SPELLCAST_CHANNEL_STOP = true }
local UNIT_CHANGED = { PLAYER_TARGET_CHANGED = "target", PLAYER_FOCUS_CHANGED = "focus" }
local LONG_UNITS = { target = true, focus = true }
local SAME_CAST = 0.3

local fightID, stage
local fight, bars, messages, casts, emotes, longs
local counts, fired, waiting, early = {}, {}, {}, {}
local timers, stageTimers = {}, {}
local castSeen, startSeen, open = {}, {}, {}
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

local function Count(key)
    counts[key] = (counts[key] or 0) + 1
    return counts[key]
end

local function Fire(alert, delay, list)
    local reminder = RT.Alerts.Reminder(alert)
    local duration = math.max(MIN_SHOW, alert.lead + math.min(delay, 0))
    if delay <= 0 then
        RT.Display.Show(reminder, duration)
        return
    end
    list[#list + 1] = C_Timer.NewTimer(delay, function() RT.Display.Show(reminder, duration) end)
end

-- A cast, emote or long cast reminder comes up at each of its times after it, or at once with none.
local function FireTimes(alert, elapsed, list)
    local times = #alert.times > 0 and alert.times or { 0 }
    for _, time in ipairs(times) do Fire(alert, time - (elapsed or 0), list or timers) end
end

local function Schedule(reminders, phase, list)
    for i = 1, #reminders do
        local r = reminders[i]
        if r.phase == phase then
            local lead = math.min(r.dur, r.time)
            if lead > 0 then
                list[#list + 1] = C_Timer.NewTimer(r.time - lead, function() RT.Display.Show(r, lead) end)
            end
        end
    end
end

-- A restarted bar replaces what its reminder still has waiting; stopping or pausing the bar takes that with it.
local function StartBar(bar)
    if bar.module and fightID ~= 0 and not bar.module:IsEncounterID(fightID) then return end
    local elapsed = GetTime() - bar.at
    local n = Count("bar:" .. bar.count)
    for _, key in ipairs(bar.keys) do
        for _, alert in ipairs(bars[key] or {}) do
            if RT.Alerts.CastMatches(alert.casts, n) then
                if fired[alert] then Cancel(fired[alert]) end
                local list = {}
                fired[alert] = list
                waiting[bar.stop] = waiting[bar.stop] or {}
                table.insert(waiting[bar.stop], list)
                local wait = alert.barLeft and math.max(bar.length - alert.barLeft, 0) or 0
                Fire(alert, wait - elapsed, list)
            end
        end
    end
end

-- Boss mods can start a fight's first bars before this addon sees ENCOUNTER_START (the same event, or an engage
-- from a yell or combat), so bars wait a frame, and ones from before the fight are kept a few seconds for its start.
local function OnModBar(keys, count, stop, length, module)
    local bar = { keys = keys, count = count, stop = stop, length = length, module = module, at = GetTime() }
    C_Timer.After(0, function()
        if bars then return StartBar(bar) end
        while early[1] and bar.at - early[1].at > EARLY do table.remove(early, 1) end
        early[#early + 1] = bar
    end)
end

local function ReplayEarly()
    if not early[1] then return end
    local now = GetTime()
    for _, bar in ipairs(early) do
        if now - bar.at <= EARLY then StartBar(bar) end
    end
    wipe(early)
end

local function OnModBarStop(stop)
    C_Timer.After(0, function()
        for _, list in ipairs(waiting[stop] or {}) do Cancel(list) end
        waiting[stop] = nil
    end)
end

local function OnModMessage(key, module)
    C_Timer.After(0, function()
        if not messages then return end
        if module and fightID ~= 0 and not module:IsEncounterID(fightID) then return end
        key = key:lower()
        local list = messages[key]
        if not list then return end
        local n = Count("message:" .. key)
        for _, alert in ipairs(list) do
            if RT.Alerts.CastMatches(alert.casts, n) then Fire(alert, 0) end
        end
    end)
end

local function Readable(value)
    return value ~= nil and not issecretvalue(value)
end

-- BigWigs_Timer comes for every bar, shown in BigWigs or not. A BigWigs bar counts by its key (its text carries the
-- cast count), a DBM bar by its timer ID, so a spell's cast and cooldown timers count apart.
local function OnBigWigsTimer(_, module, key, length, _, text)
    if not (Readable(key) and Readable(length)) then return end
    key = tostring(key):lower()
    OnModBar({ key }, "bw:" .. key, "bw:" .. (Readable(text) and text or key), length, module)
end

local function OnBigWigsStop(_, _, text)
    if Readable(text) then OnModBarStop("bw:" .. text) end
end

local function OnBigWigsStopAll()
    C_Timer.After(0, function()
        for _, lists in pairs(waiting) do
            for _, list in ipairs(lists) do Cancel(list) end
        end
        wipe(waiting)
    end)
end

local function OnBigWigsMessage(_, module, key)
    if Readable(key) then OnModMessage(tostring(key), module) end
end

local function OnDBMTimer(_, id, _, length, _, _, spellID)
    if not (Readable(id) and Readable(length)) then return end
    local keys = { tostring(id):lower() }
    if Readable(spellID) then keys[2] = tostring(spellID) end
    OnModBar(keys, "dbm:" .. id, "dbm:" .. id, length)
end

local function OnDBMStop(_, id)
    if Readable(id) then OnModBarStop("dbm:" .. id) end
end

local function OnDBMAnnounce(_, _, _, _, spellID)
    if Readable(spellID) then OnModMessage(tostring(spellID)) end
end

local function Watch(on)
    local long = on and next(longs) ~= nil
    local cast = long or on and next(casts) ~= nil
    for _, event in ipairs(CAST_EVENTS) do
        if cast then events:RegisterEvent(event) else events:UnregisterEvent(event) end
    end
    for _, event in ipairs(END_EVENTS) do
        if long then events:RegisterEvent(event) else events:UnregisterEvent(event) end
    end
    for event in pairs(UNIT_CHANGED) do
        if long then events:RegisterEvent(event) else events:UnregisterEvent(event) end
    end
    for _, event in ipairs(EMOTE_EVENTS) do
        if on and #emotes > 0 then events:RegisterEvent(event) else events:UnregisterEvent(event) end
    end
end

-- A cast counts once, at its start or, for an instant one, as it succeeds.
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
    local n = Count("cast:" .. spellID)
    for _, alert in ipairs(list) do
        if RT.Alerts.CastMatches(alert.casts, n) then FireTimes(alert) end
    end
end

local function OnEmote(text)
    local hidden = issecretvalue(text)
    if not hidden then text = text:lower() end
    local n = Count("emote")
    for _, alert in ipairs(emotes) do
        if alert.emote:find("%S") then
            if not hidden and text:find(alert.emote:lower(), 1, true) then FireTimes(alert) end
        elseif RT.Alerts.CastMatches(alert.casts, n) then
            FireTimes(alert)
        end
    end
end

-- A long cast restarts its reminders: what is still waiting from the last one is dropped.
local function FireLong(alert, elapsed)
    if fired[alert] then Cancel(fired[alert]) end
    local list = {}
    fired[alert] = list
    FireTimes(alert, elapsed, list)
end

-- Spell IDs and units can be secret, so a long cast is any hostile boss, target or focus still casting at the
-- length; one cast seen on two units at once (boss1 and target) counts once.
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
            local n = Count("long:" .. len)
            for _, alert in ipairs(list) do
                if RT.Alerts.CastMatches(alert.casts, n) then FireLong(alert, len) end
            end
        end)
    end
end

local function OnCastEnd(unit)
    if issecretvalue(unit) or not open[unit] then return end
    local cast = open[unit]
    for u, c in pairs(open) do
        if c == cast then open[u] = nil end
    end
end

function Engine.Stop()
    Cancel(timers)
    Cancel(stageTimers)
    for _, list in pairs(fired) do Cancel(list) end
    fight, bars, messages, casts, emotes, longs, lastCast = nil, nil, nil, nil, nil, nil, nil
    wipe(counts)
    wipe(fired)
    wipe(waiting)
    wipe(castSeen)
    wipe(startSeen)
    wipe(open)
    if events then Watch(false) end
    RT.Display.Clear()
end

local function OnEvent(_, event, ...)
    if event == "ENCOUNTER_START" then
        local encounterID, encounterName = ...
        RT.Display.Lock()
        Engine.Stop()
        if RT.InRaidInstance() then
            local me = Engine.Me()
            fightID, stage = encounterID, 1
            fight = RT.Alerts.For(encounterID, encounterName, me)
            bars, messages, casts, emotes, longs = RT.Alerts.Watches(encounterID, encounterName, me)
            Schedule(fight, 1, timers)
            Watch(true)
            ReplayEarly()
        end
    elseif event == "ENCOUNTER_END" then
        Engine.Stop()
    elseif CAST_START[event] or event == "UNIT_SPELLCAST_SUCCEEDED" then
        if casts then OnCast(event, ...) end
        if CAST_START[event] and longs and next(longs) then OnLongStart((...)) end
    elseif CAST_END[event] then
        OnCastEnd((...))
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
    if stage > 1 then Schedule(fight, stage, stageTimers) end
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
        BigWigsLoader.RegisterMessage(Engine, "BigWigs_Timer", OnBigWigsTimer)
        BigWigsLoader.RegisterMessage(Engine, "BigWigs_StopBar", OnBigWigsStop)
        BigWigsLoader.RegisterMessage(Engine, "BigWigs_PauseBar", OnBigWigsStop)
        BigWigsLoader.RegisterMessage(Engine, "BigWigs_StopBars", OnBigWigsStopAll)
        BigWigsLoader.RegisterMessage(Engine, "BigWigs_Message", OnBigWigsMessage)
        BigWigsLoader.RegisterMessage(Engine, "BigWigs_SetStage", OnStage)
    end
    if DBM then
        DBM:RegisterCallback("DBM_TimerBegin", OnDBMTimer)
        DBM:RegisterCallback("DBM_TimerStop", OnDBMStop)
        DBM:RegisterCallback("DBM_Announce", OnDBMAnnounce)
    end
    Apply()
end)
