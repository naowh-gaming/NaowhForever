-- Alerts.lua: boss reminders: stored per boss (by encounter ID, or by boss name until the raid data has its encounter), turned into reminders for the players they load for, matched to BigWigs' messages and bars, and read or written as text.
local ns = _G.NaowhForever

local RT = ns.RaidTools

local TYPES = { text = "Text", bar = "Bar", icon = "Icon", circle = "Circle" }
local TRIGGERS = { bwmsg = "msgs", bwbar = "bars" }
local DEFAULT_TRIGGER = "bwbar"
local BAR_LEFT = 3
local NEW_NAME = "New reminder"
local COPY_SUFFIX = " copy"
-- Fields older reminders kept for pull timing, phases, boss casts and emotes, debuff sounds, glows, taunts,
-- list icons, bar ticks and Naowh's presets, all since removed.
local RETIRED = { "phase", "phases", "times", "ownTimes", "phaseTimes", "castID", "emote", "castLen", "auraSound",
    "glow", "glowColour", "taunt", "listIcon", "ticks", "preset" }

local encounterOf, renamed = {}, {}
local upgraded = false
for _, raid in ipairs(RT.Raids) do
    for _, boss in ipairs(raid.bosses) do
        if boss.encounter > 0 then encounterOf[boss.name] = boss.encounter end
        if boss.was then renamed[boss.was] = boss.name end
    end
end

local Alerts = {}
RT.Alerts = Alerts

local function Trim(s)
    return (s:match("^%s*(.-)%s*$"))
end

local function Clean(value)
    return Trim((tostring(value):gsub("[;\r\n]", " ")))
end

local function Set(text)
    local set = {}
    for word in (text or ""):gmatch("[^,%s]+") do set[word] = true end
    return set
end

local function SetText(set)
    local words = {}
    for word in pairs(set) do words[#words + 1] = word end
    table.sort(words)
    return table.concat(words, ",")
end

local function Colour(text)
    local parts = {}
    for n in (text or ""):gmatch("%S+") do parts[#parts + 1] = tonumber(n) end
    if #parts < 3 then return nil end
    return { r = parts[1], g = parts[2], b = parts[3] }
end

local function ColourText(c)
    return c and ("%s %s %s"):format(c.r, c.g, c.b) or ""
end

function Alerts.New()
    return {
        name = NEW_NAME, group = "", enabled = true, encounterID = 0, boss = "",
        type = "Text", text = "", lead = 8, sticky = 0, hideTimer = false, hideSwipe = false, barIcon = true,
        tts = true, say = "", ttsTimer = 5, countdown = 0, sound = "",
        roles = {}, classes = {}, specs = {}, names = "",
        trigger = DEFAULT_TRIGGER, bwKey = "", barLeft = BAR_LEFT, casts = "",
    }
end

-- An older reminder (timed from the pull, or set off by a boss cast or emote) becomes a BigWigs bar
-- reminder for its spell, coming up as early before the ability as it used to.
function Alerts.Upgrade(alert)
    if not TRIGGERS[alert.trigger or ""] then
        if alert.trigger == nil or alert.trigger == "pull" then alert.barLeft = alert.lead end
        alert.trigger = DEFAULT_TRIGGER
    end
    for _, key in ipairs(RETIRED) do alert[key] = nil end
    alert.boss = renamed[alert.boss] or alert.boss
    for key, value in pairs(Alerts.New()) do
        if alert[key] == nil then alert[key] = value end
    end
end

function Alerts.Line(alert)
    local parts = {
        "alert:" .. Clean(alert.name),
        "enc:" .. alert.encounterID,
        "boss:" .. Clean(alert.boss or ""),
        "on:" .. (alert.enabled and 1 or 0),
        "group:" .. Clean(alert.group),
        "type:" .. alert.type,
        "text:" .. Clean(alert.text),
        "spell:" .. (alert.spellID or ""),
        "lead:" .. alert.lead,
        "colour:" .. ColourText(alert.colour),
        "ink:" .. ColourText(alert.ink),
        "sticky:" .. alert.sticky,
        "notimer:" .. (alert.hideTimer and 1 or 0),
        "noswipe:" .. (alert.hideSwipe and 1 or 0),
        "baricon:" .. (alert.barIcon and 1 or 0),
        "tts:" .. (alert.tts and 1 or 0),
        "say:" .. Clean(alert.say),
        "ttsat:" .. alert.ttsTimer,
        "count:" .. alert.countdown,
        "sound:" .. Clean(alert.sound),
        "roles:" .. SetText(alert.roles),
        "classes:" .. SetText(alert.classes),
        "specs:" .. SetText(alert.specs),
        "names:" .. Clean(alert.names),
        "when:" .. alert.trigger,
        "bwkey:" .. Clean(alert.bwKey),
        "barleft:" .. alert.barLeft,
        "casts:" .. Clean(alert.casts),
    }
    return table.concat(parts, ";") .. ";"
end

-- Reads lines from before the BigWigs triggers too: those go through Upgrade like a saved reminder.
function Alerts.Parse(line)
    if not line:find("^%s*alert:") then return nil end
    local fields = {}
    for part in line:gmatch("[^;]+") do
        local key, value = part:match("^%s*(%a+)%s*:%s*(.-)%s*$")
        if key then fields[key] = value end
    end
    local alert = Alerts.New()
    alert.name = fields.alert ~= "" and fields.alert or NEW_NAME
    alert.group = fields.group or ""
    alert.enabled = fields.on ~= "0"
    alert.encounterID = tonumber(fields.enc) or 0
    alert.boss = renamed[fields.boss] or fields.boss or ""
    alert.type = TYPES[(fields.type or ""):lower()] or "Text"
    alert.text = fields.text or ""
    alert.spellID = tonumber(fields.spell)
    alert.lead = tonumber(fields.lead) or alert.lead
    alert.colour = Colour(fields.colour)
    alert.ink = Colour(fields.ink)
    alert.sticky = tonumber(fields.sticky) or 0
    alert.hideTimer = fields.notimer == "1"
    alert.hideSwipe = fields.noswipe == "1"
    alert.barIcon = fields.baricon ~= "0"
    alert.tts = fields.tts ~= "0"
    alert.say = fields.say or ""
    alert.ttsTimer = tonumber(fields.ttsat) or alert.ttsTimer
    alert.countdown = tonumber(fields.count) or 0
    alert.sound = fields.sound or ""
    alert.roles = Set(fields.roles)
    alert.classes = Set(fields.classes)
    alert.specs = Set(fields.specs)
    alert.names = fields.names or ""
    alert.trigger = fields.when
    alert.bwKey = fields.bwkey or ""
    alert.barLeft = tonumber(fields.barleft) or alert.barLeft
    alert.casts = fields.casts or ""
    Alerts.Upgrade(alert)
    return alert
end

function Alerts.Loads(alert, me)
    if next(alert.roles) then
        local role = me.role == "damager" and "dps" or me.role
        if not (alert.roles[role or ""] or alert.roles[me.range or ""]) then return false end
    end
    if next(alert.classes) and not alert.classes[me.class or ""] then return false end
    if next(alert.specs) and not alert.specs[me.specID or ""] then return false end
    if alert.names:find("%S") then
        local found = false
        for name in alert.names:gmatch("[^,%s]+") do
            if name:lower() == me.name then found = true end
        end
        if not found then return false end
    end
    return true
end

function Alerts.Encounter(alert)
    if alert.encounterID ~= 0 then return alert.encounterID end
    return encounterOf[alert.boss or ""] or 0
end

function Alerts.IsFor(alert, boss)
    if alert.boss ~= nil and alert.boss ~= "" then return alert.boss == boss.name end
    return boss.encounter > 0 and alert.encounterID == boss.encounter
end

function Alerts.Reminder(alert)
    local text = alert.text ~= "" and alert.text or nil
    if not (text or alert.spellID) then text = alert.name end
    return {
        text = text,
        spellID = alert.spellID,
        sticky = alert.sticky,
        hideTimer = alert.hideTimer,
        hideSwipe = alert.hideSwipe,
        tts = alert.tts and (alert.say ~= "" and alert.say or true) or false,
        ttsTimer = alert.ttsTimer,
        countdown = alert.countdown,
        sound = alert.sound ~= "" and alert.sound or nil,
        colour = alert.colour,
        ink = alert.ink,
        display = alert.type,
        barIcon = alert.barIcon,
    }
end

-- Naowh's presets are gone: the copies they seeded into a player's reminders (their keys are in
-- raidTools.presets) leave with them, once.
local function DropPresets(db)
    local seeded = db.presets
    db.presets = nil
    if type(seeded) ~= "table" then return end
    for i = #db.alerts, 1, -1 do
        local key = db.alerts[i].preset
        if key and seeded[key] then table.remove(db.alerts, i) end
    end
end

function Alerts.List()
    local db = RT.Data()
    if not upgraded then
        upgraded = true
        DropPresets(db)
        for _, alert in ipairs(db.alerts) do Alerts.Upgrade(alert) end
    end
    return db.alerts
end

function Alerts.Add(alert)
    local db = RT.Data()
    alert.id = db.nextID
    db.nextID = db.nextID + 1
    table.insert(db.alerts, alert)
    return alert
end

function Alerts.Duplicate(alert)
    local copy = Alerts.Parse(Alerts.Line(alert))
    copy.name = alert.name .. COPY_SUFFIX
    return Alerts.Add(copy)
end

function Alerts.Remove(alert)
    local list = Alerts.List()
    for i = 1, #list do
        if list[i] == alert then
            table.remove(list, i)
            return
        end
    end
end

-- The BigWigs option key a reminder listens for: the one typed in, else the ability's spell ID.
function Alerts.BossModKey(alert)
    local key = Trim(alert.bwKey or "")
    if key ~= "" then return key end
    return alert.spellID and tostring(alert.spellID) or nil
end

-- A fight's reminders for this player, by BigWigs key: those on its messages, and those on its bars.
function Alerts.Watches(encounterID, name, me)
    local watched = { msgs = {}, bars = {} }
    local list = Alerts.List()
    for i = 1, #list do
        local alert = list[i]
        local match = encounterID ~= 0 and Alerts.Encounter(alert) == encounterID or alert.boss == name
        local key = Alerts.BossModKey(alert)
        if alert.enabled and match and key and Alerts.Loads(alert, me) then
            local byKey = watched[TRIGGERS[alert.trigger]]
            byKey[key] = byKey[key] or {}
            table.insert(byKey[key], alert)
        end
    end
    return watched.msgs, watched.bars
end

function Alerts.CastMatches(rule, n)
    rule = Trim(rule or ""):lower()
    if rule == "" then return true end
    if rule == "odd" then return n % 2 == 1 end
    if rule == "even" then return n % 2 == 0 end
    for item in rule:gmatch("[^,%s]+") do
        local from = tonumber(item:match("^(%d+)%+$"))
        local low, high = item:match("^(%d+)%-(%d+)$")
        if from and n >= from then return true end
        if low and n >= tonumber(low) and n <= tonumber(high) then return true end
        if tonumber(item) == n then return true end
    end
    return false
end

function Alerts.Export(list)
    local lines = {}
    for i = 1, #list do lines[i] = Alerts.Line(list[i]) end
    return table.concat(lines, "\n")
end

function Alerts.Import(text)
    local count, last = 0, nil
    for line in (text .. "\n"):gmatch("(.-)\r?\n") do
        local alert = Alerts.Parse(line)
        if alert then
            last = Alerts.Add(alert)
            count = count + 1
        end
    end
    return count, last
end
