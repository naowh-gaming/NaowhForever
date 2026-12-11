-- Run with Lua 5.1 from the repository root: Raid Tools' boss reminders. A reminder survives Export and
-- Import, pasted lines are added beside the ones already there, a boss with an encounter ID matches by
-- it, a boss without one matches by the name the fight starts under, the old addon being enabled
-- keeps the module off, the fight probe stays off until turned on, then logs a fight timed from its pull, and the
-- Raid List stays off until turned on, starts from a preset per character and opens once per raid or city.
-- Older reminders become BigWigs bar reminders and Naowh's seeded presets leave. A BigWigs message reminder
-- fires on the messages picked; a bar reminder comes up at its seconds left and goes with its bar.

local Load = dofile("Tools/regression/load_files.lua")

local checks = 0
local function Check(ok, label) assert(ok, label); checks = checks + 1 end

local none = function() end

local function Fixture(standalone, extra, shared)
    local saved, account, frames = {}, shared or {}, {}
    local env = setmetatable({}, { __index = _G })
    env.C_AddOns = {
        DoesAddOnExist = function(name) return standalone and name == "ForeverRaidTools" end,
        GetAddOnEnableState = function() return standalone and 2 or 0 end,
    }
    env.CreateFrame = function()
        local frame = { events = {} }
        function frame:RegisterEvent(event) self.events[event] = true end
        function frame:UnregisterEvent(event) self.events[event] = nil end
        function frame:UnregisterAllEvents() self.events = {} end
        function frame:SetScript(_, fn) self.script = fn end
        frames[#frames + 1] = frame
        return frame
    end
    env.C_SpellBook = { IsSpellKnown = function() return false end }
    local ns = { Print = none, AccountSettings = function() return account end, OnApply = none,
        CharKey = function() return "Tester-Realm" end, UsesMana = function() return true end }
    ns.UI = { ModuleSettings = function(key, defaults)
        assert(key == "raidTools", "Raid Tools' settings are its own")
        for k, v in pairs(defaults) do
            if saved[k] == nil then saved[k] = v end
        end
        return { Get = function(k) return saved[k] end, Set = function(k, v) saved[k] = v end }
    end }
    env.hooksecurefunc = function(t, key, hook)
        local original = t[key]
        t[key] = function(...)
            original(...)
            hook(...)
        end
    end
    env.NaowhForever = ns
    env._G = env
    local files = { "Core/Features.lua", "NaowhForever_RaidTools/RaidTools.lua", "NaowhForever_RaidTools/Data/Raids.lua",
        "NaowhForever_RaidTools/Alerts.lua" }
    for _, file in ipairs(extra or {}) do files[#files + 1] = file end
    Load(files, env)
    return ns.RaidTools, env, frames
end

local ME = { name = "tester", role = "dps", range = "ranged", class = "MAGE" }

local function Named(raids, key)
    for _, raid in ipairs(raids) do
        if raid.key == key then return raid end
    end
end
-- Export and Import
do
    local RT = Fixture(false)
    local Alerts = RT.Alerts
    local alert = Alerts.New()
    alert.name, alert.boss, alert.type, alert.text = "Breath", "Onyxia", "Bar", "Dodge {skull}"
    alert.trigger, alert.bwKey, alert.barLeft, alert.casts = "bwmsg", "-2", 4, "2+"
    alert.lead, alert.spellID, alert.classes, alert.barIcon = 5, 18435, { MAGE = true }, false
    Alerts.Add(alert)
    local text = Alerts.Export(Alerts.List())
    Check(text:find("^alert:"), "an exported reminder is one alert: line")
    local count, last = Alerts.Import(text .. "\nnot a reminder\n" .. text)
    Check(count == 2 and #Alerts.List() == 3, "pasted lines are added beside the ones already there; others are skipped")
    Check(last.name == "Breath" and last.boss == "Onyxia" and last.type == "Bar" and last.text == "Dodge {skull}"
        and last.lead == 5 and last.spellID == 18435 and last.classes.MAGE, "an imported reminder keeps its settings")
    Check(last.trigger == "bwmsg" and last.bwKey == "-2" and last.barLeft == 4 and last.casts == "2+"
        and last.barIcon == false, "and its BigWigs trigger and bar icon")
    Check(last.id ~= alert.id, "with an id of its own")
end

-- Matching a boss
do
    local RT = Fixture(false)
    local Alerts = RT.Alerts
    local onyxia = Named(RT.Raids, "OnyxiasLair").bosses[1]
    local barrow = Named(RT.Raids, "BarrowDeeps").bosses
    Check(onyxia.encounter == 1084, "Onyxia has her encounter ID")
    Check(barrow[3].encounter == 3489 and barrow[4].encounter == 3483, "the Barrow Deeps bosses have their encounter IDs")
    Check(#barrow[1].abilities > 0 and #barrow[4].abilities > 0 and #barrow[6].abilities == 0,
        "the Barrow Deeps bosses with logged pulls list their abilities")
    local function Add(boss, encounterID, spellID)
        local alert = Alerts.New()
        alert.boss, alert.encounterID, alert.spellID = boss, encounterID, spellID
        return Alerts.Add(alert)
    end
    Add(onyxia.name, 1084, 10)
    Add(barrow[4].name, 0, 20)
    Add(barrow[3].name, 0, 30)
    local off = Add(barrow[4].name, 0, 40)
    off.enabled = false
    Add(barrow[4].name, 0, nil)
    local function Keys(encounterID, name, me)
        local _, bars = Alerts.Watches(encounterID, name, me)
        local out = {}
        for key in pairs(bars) do out[#out + 1] = key end
        table.sort(out)
        return table.concat(out, ",")
    end
    Check(Keys(1084, "Onyxia", ME) == "10", "a boss with an encounter ID matches by it")
    Check(Keys(1084, "Someone Else", ME) == "10", "whatever name the fight starts under")
    Check(Keys(9999, barrow[4].name, ME) == "20", "a boss without one matches by name, and only its own; off or keyless ones wait")
    Check(Keys(0, nil, ME) == "", "an encounter with no ID or name matches nothing")
    local healer = { name = "tester", role = "healer", range = "ranged", class = "PRIEST" }
    local mage = Add(onyxia.name, 1084, 50)
    mage.classes = { MAGE = true }
    Check(Keys(1084, "Onyxia", healer) == "10", "a reminder for another class does not load")
end

-- A boss renamed in the raid data
do
    local RT = Fixture(false)
    local Alerts = RT.Alerts
    local saved = Alerts.New()
    saved.boss = "Anara Chillwind"
    table.insert(RT.Data().alerts, saved)
    Alerts.List()
    Check(saved.boss == "Priestess of the Eclipse", "a saved reminder moves to the boss's new name")
    Check(Alerts.Encounter(saved) == 3341, "and fights under its encounter")
    local _, imported = Alerts.Import("alert:Marks;boss:Elder Minderel;")
    Check(imported.boss == "The Restoration of Ala'ro", "so does one imported under the old name")
end

-- The old addon
do
    Check(Fixture(false).On(), "on by default")
    local RT = Fixture(true)
    Check(not RT.On() and RT.STANDALONE_ON, "with the old addon enabled, it stays off")
end

-- The raid data's abilities are BigWigs' keys
do
    local RT = Fixture(false)
    local chillhowl = Named(RT.Raids, "BarrowDeeps").bosses[1]
    Check(table.concat(chillhowl.abilities, ",") == "1302623,1302770,1302882,1304936",
        "Chillhowl's abilities are BigWigs' Rime Slam, Snowlder Toss, Frigid Squall and Furious Smash")
    local ok = true
    for _, raid in ipairs(RT.Raids) do
        for _, boss in ipairs(raid.bosses) do
            local listed = {}
            for _, id in ipairs(boss.abilities) do listed[id] = true end
            for _, id in ipairs(boss.messageOnly or {}) do ok = ok and listed[id] == true end
        end
    end
    Check(ok, "every message-only key is one of its boss's abilities")
end

-- Older reminders, and Naowh's presets leaving
do
    local RT = Fixture(false)
    local Alerts = RT.Alerts
    local db = RT.Data()
    db.alerts = {
        { name = "Pull", trigger = "pull", lead = 6, times = { 30 }, phases = { 1 }, spellID = 7, glow = "x",
          auraSound = "applied", roles = {}, classes = {}, specs = {}, names = "" },
        { name = "Yell", trigger = "emote", emote = "go", lead = 4, roles = {}, classes = {}, specs = {}, names = "" },
        { name = "Seeded", trigger = "pull", preset = "Naowh#1", roles = {}, classes = {}, specs = {}, names = "" },
        { name = "Seeded, changed", trigger = "pull", preset = "Naowh#2", text = "mine", roles = {}, classes = {},
          specs = {}, names = "" },
        { name = "My export", trigger = "pull", preset = "Tester-Realm#9", roles = {}, classes = {}, specs = {}, names = "" },
    }
    db.presets = { ["Naowh#1"] = "alert:Seeded;", ["Naowh#2"] = "alert:Seeded, changed;" }
    local list = Alerts.List()
    Check(#list == 3 and list[1].name == "Pull" and list[3].name == "My export",
        "every reminder Naowh's presets seeded leaves; the player's own stay")
    Check(db.presets == nil and list[3].preset == nil, "and the record of them goes")
    Check(list[1].trigger == "bwbar" and list[1].barLeft == 6 and list[1].lead == 6,
        "a pull reminder becomes a bar reminder for its spell, coming up as early as it did")
    Check(list[2].trigger == "bwbar" and list[2].barLeft == 3, "an emote reminder becomes one at the usual 3s")
    Check(list[1].times == nil and list[1].phases == nil and list[1].glow == nil and list[1].auraSound == nil
        and list[2].emote == nil, "and their removed settings go")
    local old = Alerts.Parse("alert:Old;when:long;lead:5;times:1,2;ph:1;glow:me;pre:Naowh#3;")
    Check(old.trigger == "bwbar" and old.times == nil and old.preset == nil, "an old pasted line reads the same way")
end

-- The fight probe
do
    local RT, env, frames = Fixture(false, { "NaowhForever_RaidTools/Probe.lua" })
    local now = 100
    env.GetTime = function() return now end
    env.date = os.date
    env.wipe = function(t) for k in pairs(t) do t[k] = nil end end
    env.GetInstanceInfo = function() return "Onyxia's Lair", "raid", 3, nil, nil, nil, nil, 249 end
    env.GetBuildInfo = function() return "1.16.1", "70800" end
    env.issecretvalue = function(v) return v == "secret" end
    env.issecrettable = function() return false end
    env.UnitExists = function(unit) return unit == "boss1" end
    env.UnitName = function(unit) return unit == "boss1" and "Onyxia" or "Someone" end
    env.UnitHealth = function() return 6500 end
    env.UnitHealthMax = function() return 10000 end
    env.C_Spell = { GetSpellName = function(id) return id == 18435 and "Flame Breath" or "?" end }
    local boot, events = frames[#frames], nil
    boot.script(boot, "PLAYER_LOGIN")
    local made = #frames
    local function Fire(...) events.script(events, ...) end
    Check(RT.Settings.Get("probe") == false and #frames == made, "the probe is off by default and listens to nothing")
    RT.Settings.Set("probe", true)
    events = frames[made + 1]
    Check(events.events.ENCOUNTER_START and not events.events.CHAT_MSG_MONSTER_YELL,
        "turned on, it waits for a pull")
    Fire("CHAT_MSG_MONSTER_YELL", "too early", "Onyxia")
    Fire("ENCOUNTER_START", 1084, "Onyxia", 9, 40)
    Check(events.events.CHAT_MSG_MONSTER_YELL, "and listens to the fight once it starts")
    now = 112.5
    Fire("CHAT_MSG_MONSTER_YELL", "Learn your place, mortals!", "Onyxia")
    Fire("UNIT_SPELLCAST_SUCCEEDED", "boss1", "guid", 18435)
    Fire("UNIT_SPELLCAST_SUCCEEDED", "raid3", "guid", 740)
    Fire("UNIT_SPELLCAST_START", "boss1", "guid", "secret")
    now = 160
    Fire("ENCOUNTER_END", 1084, "Onyxia", 9, 40, 0)
    local lines = {}
    for line in (RT.Probe.Text() .. "\n"):gmatch("(.-)\n") do lines[#lines + 1] = line end
    Check(#lines == 6 and lines[1]:find("ENCOUNTER_START id=1084 name=Onyxia difficulty=9 size=40 zone=Onyxia's Lair "
        .. "instance=249 client=1.16.1.70800", 1, true), "a fight starts with its encounter ID, name and zone: " .. lines[1])
    Check(lines[2] == "+0.0 boss boss1 Onyxia 65%" and lines[3] == "+12.5 yell Onyxia Learn your place, mortals! boss1 65%",
        "the bosses at the pull, then each yell timed from it")
    Check(lines[4] == "+12.5 cast boss1 Onyxia 18435 Flame Breath 65%"
        and lines[5] == "+12.5 cast start boss1 Onyxia <secret> <secret> 65%",
        "boss casts with their spell, a hidden one marked, and no one else's")
    Check(lines[6] == "+60.0 ENCOUNTER_END 1084 Onyxia wipe" and not events.events.CHAT_MSG_MONSTER_YELL,
        "the end, and nothing more is heard")
    RT.Settings.Set("probe", false)
    Check(next(events.events) == nil, "turned off, it listens to nothing")
    RT.Probe.Clear()
    Check(RT.Probe.Text() == "", "and Clear empties the log")
end

do
    local RT, env, frames = Fixture(false, { "NaowhForever_RaidTools/RaidList.lua" })
    local List, S = RT.RaidList, RT.Settings
    local raid, shown = false, 0
    env.UnitClass = function() return "Mage", "MAGE" end
    env.C_SpecializationInfo = { GetSpecialization = function() return 2 end,
        GetSpecializationInfo = function() return nil, nil, nil, nil, "DAMAGER" end }
    env.IsInRaid = function() return raid end
    local resting = false
    env.IsResting = function() return resting end
    List.Show = function() shown = shown + 1 end
    local boot = frames[#frames]
    boot.script(boot, "PLAYER_LOGIN")
    local made = #frames
    Check(S.Get("raidList") == false and #frames == made, "the Raid List is off by default and listens to nothing")
    S.Set("raidList", true)
    local events = frames[made + 1]
    Check(events.events.GROUP_ROSTER_UPDATE, "turned on, it waits to join a raid")
    raid = true
    events.script(events, "GROUP_ROSTER_UPDATE")
    events.script(events, "GROUP_ROSTER_UPDATE")
    Check(shown == 1, "and opens once on joining one")
    local entries = List.Entries()
    Check(entries[3].name == "Major Mana Potion" and entries[8].name == "Fire Power Elixir",
        "a fire mage's preset has mana potions and its school's elixir")
    local count = #entries
    List.Add(13457)
    Check(#List.Entries() == count, "an item already on the list is not added twice")
    List.Add(12345)
    Check(#List.Entries() == count + 1 and RT.Data().raidLists["Tester-Realm"].entries == List.Entries(),
        "a new one is, saved for this character")
    List.ResetToPreset()
    Check(#List.Entries() == count, "and Reset puts the preset back")
    S.Set("raidListOpen", "city")
    Check(events.events.PLAYER_UPDATE_RESTING and not events.events.GROUP_ROSTER_UPDATE,
        "in a city or town, it waits to start resting instead of for a raid")
    resting = true
    events.script(events, "PLAYER_UPDATE_RESTING")
    events.script(events, "PLAYER_ENTERING_WORLD")
    Check(shown == 2, "and opens once on arriving")
    resting = false
    events.script(events, "PLAYER_UPDATE_RESTING")
    resting = true
    events.script(events, "PLAYER_UPDATE_RESTING")
    Check(shown == 3, "and again on the next arrival")
    S.Set("raidListOpen", "time")
    Check(S.Get("raidListOpen") == "raid" and events.events.GROUP_ROSTER_UPDATE and shown == 3,
        "a saved day-and-time choice goes back to joining a raid")
    S.Set("raidList", false)
    Check(next(events.events) == nil, "turned off, it listens to nothing")
end

-- BigWigs messages and bars
do
    local pending, shown, handlers = {}, {}, {}
    local RT, env, frames = Fixture(false, { "NaowhForever_RaidTools/Engine.lua" })
    local Alerts = RT.Alerts
    env.BigWigsLoader = { RegisterMessage = function(_, message, fn) handlers[message] = fn end }
    env.wipe = function(t) for k in pairs(t) do t[k] = nil end end
    env.issecretvalue = function(v) return v == "secret" end
    env.C_Timer = { NewTimer = function(delay, fn)
        local timer = { delay = delay, fn = fn }
        function timer:Cancel() self.cancelled = true end
        pending[#pending + 1] = timer
        return timer
    end }
    env.GetInstanceInfo = function() return "The Barrow Deeps", "raid" end
    env.UnitClass = function() return "Mage", "MAGE" end
    env.UnitName = function() return "Tester" end
    env.UnitGroupRolesAssigned = function() return "DAMAGER" end
    env.C_SpecializationInfo = { GetSpecialization = function() return 2 end,
        GetSpecializationInfo = function() return 64 end }
    RT.Display = { Show = function(r, duration) shown[#shown + 1] = { r = r, duration = duration } end,
        Clear = none, Lock = none }
    local function Send(message, ...) handlers[message](message, ...) end
    local function Live()
        local delays = {}
        for _, timer in ipairs(pending) do
            if not timer.cancelled then delays[#delays + 1] = timer.delay end
        end
        table.sort(delays)
        return table.concat(delays, ",")
    end
    local function Due(delay)
        for _, timer in ipairs(pending) do
            if not timer.cancelled and timer.delay == delay then timer.cancelled = true; timer.fn() return true end
        end
    end

    -- Frigid Squall pulls for 10s: text at 3s left on its bar, and a circle on its message that stays 10s.
    local text = Alerts.New()
    text.boss, text.encounterID, text.trigger, text.spellID, text.barLeft, text.lead = "Chillhowl", 3491, "bwbar", 1302882, 3, 3
    Alerts.Add(text)
    local circle = Alerts.New()
    circle.boss, circle.encounterID, circle.trigger, circle.type = "Chillhowl", 3491, "bwmsg", "Circle"
    circle.bwKey, circle.lead, circle.casts = "1302882", 10, "2+"
    Alerts.Add(circle)
    local copy = Alerts.Parse(Alerts.Line(circle))
    Check(copy.trigger == "bwmsg" and copy.bwKey == "1302882" and copy.lead == 10, "a BigWigs reminder keeps its key through Export")
    local plain = Alerts.Parse(Alerts.Line(Alerts.New()))
    Check(plain.trigger == "bwbar" and plain.barLeft == 3 and plain.barIcon, "a new reminder starts on a BigWigs bar at 3s left")
    local hidden = Alerts.New()
    hidden.barIcon, hidden.barLeft = false, 5
    hidden = Alerts.Parse(Alerts.Line(hidden))
    Check(not hidden.barIcon and hidden.barLeft == 5, "the bar icon toggle and seconds left survive Export")
    local msgs, bars = Alerts.Watches(3491, "Chillhowl", ME)
    Check(#msgs["1302882"] == 1 and #bars["1302882"] == 1 and not bars["1302623"],
        "a fight watches each reminder under its BigWigs key, messages and bars apart")

    local boot = frames[#frames]
    boot.script(boot, "PLAYER_LOGIN")
    RT.Settings.Set("enabled", true)
    local events = frames[#frames]
    Check(handlers.BigWigs_Message and handlers.BigWigs_Timer and handlers.BigWigs_StopBar, "it listens to BigWigs' messages and bars")
    local chillhowl = { IsEncounterID = function(_, id) return id == 3491 end }
    local other = { IsEncounterID = function() return false end }
    Send("BigWigs_Timer", chillhowl, 1302882, 30, 30, "Frigid Squall")
    Check(Live() == "", "a bar outside a fight does nothing")

    events.script(events, "ENCOUNTER_START", 3491, "Chillhowl")
    Send("BigWigs_Timer", other, 1302882, 30, 30, "Frigid Squall")
    Check(Live() == "", "another boss's bar does nothing")
    Send("BigWigs_Timer", chillhowl, "secret", 30, 30, "Frigid Squall")
    Check(Live() == "", "a hidden key is skipped")
    Send("BigWigs_Timer", chillhowl, 1302882, 30, 30, "Frigid Squall")
    Check(Live() == "27", "a bar reminder waits until its bar has Fire At seconds left")
    Send("BigWigs_Timer", chillhowl, 1302882, 25, 25, "Frigid Squall")
    Check(Live() == "22", "a restarted bar replaces the wait")
    Send("BigWigs_StopBar", chillhowl, "Frigid Squall")
    Check(Live() == "", "a stopped bar takes its reminder with it")
    Send("BigWigs_Timer", chillhowl, 1302882, 20, 20, "Frigid Squall")
    Check(Due(17) and #shown == 1 and shown[1].duration == 3 and shown[1].r.display == "Text",
        "it comes up at 3s left and stays up for its time")
    Send("BigWigs_Timer", chillhowl, 1302882, 2, 2, "Frigid Squall")
    Check(#shown == 2 and Live() == "", "a bar already under Fire At shows at once")

    Send("BigWigs_Message", chillhowl, 1302882, "Frigid Squall")
    Check(#shown == 2, "the first message is not one picked")
    Send("BigWigs_Message", chillhowl, 1302882, "Frigid Squall")
    Check(#shown == 3 and shown[3].duration == 10 and shown[3].r.display == "Circle",
        "a message reminder fires on the ones picked and stays up for its time")
    Send("BigWigs_Message", chillhowl, "secret", "Frigid Squall")
    Check(#shown == 3, "a hidden message key is skipped")

    Send("BigWigs_Timer", chillhowl, 1302882, 30, 30, "Frigid Squall")
    events.script(events, "ENCOUNTER_END", 3491, "Chillhowl")
    Check(Live() == "", "the fight's end cancels waiting bar reminders")
    Send("BigWigs_Message", chillhowl, 1302882, "Frigid Squall")
    Check(#shown == 3, "and messages after it do nothing")
end


print(("test-raid-tools: %d checks passed"):format(checks))
