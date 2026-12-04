-- Players.lua: players you marked Liked or Avoid, with a note, kept for your whole account, the players you grouped with lately, and a line in chat when one you avoid joins your group (ns.GroupFinder.Players).
local ns = _G.NaowhForever

local GF = ns.GroupFinder
if not GF then return end
local Comms = GF.Comms
local S = GF.Settings

local gsub, sub, gmatch = string.gsub, string.sub, string.gmatch

local KEY = "groupFinderPlayers"
local LIKED, AVOID = 1, -1
local MARKS_MAX = 500
local RECENT_MAX = 50
local NOTE_MAX = 60
local EVENT = "GROUP_ROSTER_UPDATE"
local NO_INSTANCE = "none"
local TEXT_JOINED = ns.L("Group Finder: %s joined your group. You marked them Avoid.")
local TEXT_JOINED_NOTE = ns.L("Group Finder: %s joined your group. You marked them Avoid: %s")
local TEXT_FULL = ns.L("Group Finder: you have %d marked players. Clear some marks to add more.")

local Players = { LIKED = LIKED, AVOID = AVOID, NOTE_MAX = NOTE_MAX, RECENT_MAX = RECENT_MAX }
GF.Players = Players

local empty = {}
local present, seen = {}, {}
local seeded = false
local frame, on = nil, false

local function Store()
    local account = ns.AccountSettings()
    local store = account[KEY]
    if type(store) ~= "table" then
        store = {}
        account[KEY] = store
    end
    if type(store.marks) ~= "table" then store.marks = {} end
    if type(store.recent) ~= "table" then store.recent = {} end
    return store
end

local function Count(marks)
    local n = 0
    for _ in pairs(marks) do n = n + 1 end
    return n
end

local function Record(name, class)
    local marks = Store().marks
    local key = Comms.Key(name)
    local record = marks[key]
    if record then
        record.class = class or record.class
        return record
    end
    if Count(marks) >= MARKS_MAX then
        ns.Print(TEXT_FULL:format(MARKS_MAX))
        return nil
    end
    record = { name = Ambiguate(name, "none"), class = class }
    marks[key] = record
    return record
end

local function Tidy(name)
    local marks = Store().marks
    local key = Comms.Key(name)
    local record = marks[key]
    if record and not record.mark and not record.note then marks[key] = nil end
end

function Players.Get(name)
    if type(name) ~= "string" then return nil end
    return Store().marks[Comms.Key(name)]
end

function Players.Mark(name)
    local record = Players.Get(name)
    return record and record.mark
end

function Players.SetMark(name, mark, class)
    local record = Record(name, class)
    if not record then return false end
    if record.mark == mark then record.mark = nil else record.mark = mark end
    Tidy(name)
    GF.Fire("players")
    return true
end

function Players.CleanNote(text)
    text = gsub(gsub(gsub(text or "", "%c", " "), "|", ""), "^%s+", "")
    local n, cut = 0, #text
    for at in gmatch(text, "()[^\128-\191]") do
        n = n + 1
        if n > NOTE_MAX then
            cut = at - 1
            break
        end
    end
    return (gsub(sub(text, 1, cut), "%s+$", ""))
end

function Players.SetNote(name, text, class)
    local note = Players.CleanNote(text)
    local record = note ~= "" and Record(name, class) or Players.Get(name)
    if not record then return false end
    record.note = note ~= "" and note or nil
    Tidy(name)
    GF.Fire("players")
    return true
end

local function ByName(a, b)
    return a.name < b.name
end

function Players.Marked(out)
    wipe(out)
    for _, record in pairs(Store().marks) do out[#out + 1] = record end
    table.sort(out, ByName)
    return out
end

function Players.Recent()
    local account = ns.AccountSettings()
    local store = account[KEY]
    return type(store) == "table" and type(store.recent) == "table" and store.recent or empty
end

function Players.Count(entry, mark)
    local n = 0
    for m = 1, entry.nMembers do
        if Players.Mark(entry.members[m].name) == mark then n = n + 1 end
    end
    if n == 0 and entry.nMembers == 0 and entry.leader and Players.Mark(entry.leader) == mark then n = 1 end
    return n
end

function Players.Worst(entry)
    for m = 1, entry.nMembers do
        local name = entry.members[m].name
        if Players.Mark(name) == AVOID then return AVOID, Players.Get(name) end
    end
    if entry.nMembers == 0 and entry.leader and Players.Mark(entry.leader) == AVOID then
        return AVOID, Players.Get(entry.leader)
    end
    for m = 1, entry.nMembers do
        local name = entry.members[m].name
        if Players.Mark(name) == LIKED then return LIKED, Players.Get(name) end
    end
    if entry.nMembers == 0 and entry.leader and Players.Mark(entry.leader) == LIKED then
        return LIKED, Players.Get(entry.leader)
    end
end

local function Where()
    local name, kind = GetInstanceInfo()
    if kind ~= NO_INSTANCE and type(name) == "string" and name ~= "" then return name end
    return GetRealZoneText()
end

local function Remember(unit, name, key, where)
    local recent = Store().recent
    for i = #recent, 1, -1 do
        if Comms.Key(recent[i].name) == key then table.remove(recent, i) end
    end
    local _, class = UnitClass(unit)
    local level = UnitLevel(unit)
    table.insert(recent, 1, { name = Ambiguate(name, "none"), class = not issecretvalue(class) and class or nil,
        level = not issecretvalue(level) and level or nil, where = where, at = time() })
    for i = #recent, RECENT_MAX + 1, -1 do recent[i] = nil end
    local record = seeded and S.Get("warnAvoided") and Players.Get(name)
    if record and record.mark == AVOID then
        ns.Print(record.note and TEXT_JOINED_NOTE:format(record.name, record.note) or TEXT_JOINED:format(record.name))
    end
end

local function OnRoster()
    wipe(seen)
    local raid = IsInRaid()
    local n = raid and GetNumGroupMembers() or GetNumSubgroupMembers()
    local prefix = raid and "raid" or "party"
    local where, joined = nil, false
    for i = 1, n do
        local unit = prefix .. i
        local name = GetUnitName(unit, true)
        if type(name) == "string" and not issecretvalue(name) and name ~= UNKNOWNOBJECT and not Comms.IsMe(name) then
            local key = Comms.Key(name)
            seen[key] = true
            if seeded and not present[key] then
                where = where or Where()
                Remember(unit, name, key, where)
                joined = true
            end
        end
    end
    present, seen = seen, present
    seeded = true
    if joined then GF.Fire("players") end
end

local function Sync()
    local want = GF.On()
    if want == on then return end
    on = want
    if want then
        if not frame then
            frame = CreateFrame("Frame")
            frame:SetScript("OnEvent", OnRoster)
        end
        frame:RegisterEvent(EVENT)
        OnRoster()
    else
        frame:UnregisterAllEvents()
        wipe(present)
        seeded = false
    end
end

S.OnChange(function(key)
    if key == "enabled" then Sync() end
end)
ns.OnApply(Sync)
