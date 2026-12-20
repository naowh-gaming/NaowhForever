-- History.lua: optional per-character samples and a bounded, local session journal.
local ns = _G.NaowhForever
local Jy = ns.Journeys
local H = {}
Jy.History = H
local KEEP, MAX_SAMPLES, INTERVAL, MAX_GAP = 30, 100, 5, 30
local NONE = {}
local data, session, ticker, last, previous, previousMax, lastTime, observed, started, focus
local events = CreateFrame("Frame")
local seen, worn = {}, {}

local function Sample(key, value)
    local old = data[key]
    data[key] = old and (old * 4 + value) / 5 or value
end

function H.Speed()
    return data and data.speed or Jy.C.RUN_SPEED
end

function H.Work(id)
    if not data or not C_QuestLog.IsOnQuest(id) then return end
    local lines = C_QuestLog.GetQuestObjectives(id)
    local seconds = 0
    for _, line in ipairs(lines or NONE) do
        if not line.finished then
            local pace = line.type == "monster" and data.kill or data.collect
            if not pace then return end
            if not line.numRequired or not line.numFulfilled then return end
            seconds = seconds + pace * math.max(1, line.numRequired - line.numFulfilled)
        end
    end
    return seconds > 0 and seconds or nil
end

function H.Sessions()
    return Jy.CharStore("journeyHistory").sessions or NONE
end

function H.Summary(row)
    return ns.L("Level %d to %d - %d quests - %d XP - %d min - %d XP/h"):format(row.level, row.last,
        row.quests, row.xp, math.floor(row.seconds / 60), math.floor(row.xp * 3600 / math.max(1, row.seconds)))
end

local function Record(label)
    local timeline = session.timeline
    timeline[#timeline + 1] = date("%H:%M") .. "  " .. label
    if #timeline > MAX_SAMPLES then table.remove(timeline, 1) end
end

function H.Route(journey, destination, seconds)
    if not session or journey.measuredAt == journey.at or not seconds then return end
    local from = Jy.World.Player()
    if not from or from.c ~= destination.c then return end
    journey.measuredAt = journey.at
    local yards = math.sqrt((from.x - destination.x)^2 + (from.y - destination.y)^2)
    journey.saving = math.max(0, yards / Jy.C.RUN_SPEED - seconds)
end

function H.Arrive(journey)
    if not session or not journey.saving then return end
    session.saved = (session.saved or 0) + journey.saving
    journey.saving = nil
end

local function XP()
    local xp, cap = UnitXP("player"), UnitXPMax("player")
    if issecretvalue(xp) or issecretvalue(cap) or not xp or not cap then return end
    if previous then
        local gain = xp - previous
        if gain < 0 then gain = gain + previousMax end
        session.xp = session.xp + math.max(0, gain)
    end
    previous, previousMax = xp, cap
end

local function Tick()
    if not session then return end
    local now = GetTime()
    local delta = now - lastTime
    lastTime = now
    if delta <= 0 or delta > MAX_GAP then last = nil; return end
    session.seconds = session.seconds + delta
    if InCombatLockdown() then last = nil; return end
    XP()
    local here = Jy.World.Player()
    if here and last and here.c == last.c then
        local yards = math.sqrt((here.x - last.x)^2 + (here.y - last.y)^2)
        local speed = yards / delta
        if speed < 50 then session.distance = session.distance + yards end
        if speed > 4 and speed < 16 and not UnitOnTaxi("player") then Sample("speed", speed) end
    end
    last = here
    local current = Jy.Guide.Current()
    local task = current and current.atCamp and current.batch and current.batch.group.tasks[1]
    if not task or task.waiting or type(task.index) ~= "number" then focus = nil; return end
    local line = (C_QuestLog.GetQuestObjectives(task.id) or NONE)[task.index]
    if not line or not line.numFulfilled then return end
    if focus ~= task.key then
        focus, started, observed = task.key, now, line.numFulfilled
    elseif line.numFulfilled > observed then
        local elapsed = (now - started) / (line.numFulfilled - observed)
        if elapsed <= 180 then Sample(line.type == "monster" and "kill" or "collect", elapsed) end
        started, observed = now, line.numFulfilled
    end
end

function H.Drop(item, source)
    local sample = data and data.loot[item .. "/" .. source]
    if sample then return sample.hits, sample.total end
end

-- A source is counted once per corpse, even when several loot slots point at it.
local function Loot()
    local current = Jy.Guide.Current()
    local rares = ns.Completo and ns.Completo.Rares
    if not current or not current.batch or not rares then return end
    local corpses = {}
    for slot = 1, GetNumLootItems() do
        local link = GetLootSlotLink(slot)
        local item = not issecretvalue(link) and type(link) == "string" and tonumber(link:match("item:(%d+)"))
        local sources = { GetLootSourceInfo(slot) }
        for i = 1, #sources, 2 do
            local guid = sources[i]
            local npc = not issecretvalue(guid) and rares.NpcOf(guid)
            if npc and not seen[guid] then
                corpses[guid] = corpses[guid] or { npc = npc }
                if item then corpses[guid][item] = true end
            end
        end
    end
    for guid, corpse in pairs(corpses) do
        if #seen >= MAX_SAMPLES then seen[table.remove(seen, 1)] = nil end
        seen[#seen + 1], seen[guid] = guid, true
        local counted = {}
        for _, task in ipairs(current.batch.group.tasks) do
            if task.item and task.spot.source == corpse.npc and not counted[task.item] then
                counted[task.item] = true
                local key = task.item .. "/" .. corpse.npc
                if not data.loot[key] then
                    local order = data.lootOrder
                    if #order >= MAX_SAMPLES then data.loot[table.remove(order, 1)] = nil end
                    order[#order + 1] = key
                end
                local sample = data.loot[key] or { hits = 0, total = 0 }
                sample.total = sample.total + 1
                if corpse[task.item] then sample.hits = sample.hits + 1 end
                data.loot[key] = sample
            end
        end
    end
end

local function Zone()
    local map = C_Map.GetBestMapForUnit("player")
    if map and not session.zones[map] then
        session.zones[map] = true
        session.visited = session.visited + 1
        local info = C_Map.GetMapInfo(map)
        if info then Record(info.name) end
    end
end

local function OnEvent(_, event, id)
    if not session or issecretvalue(id) then return end
    if event == "LOOT_READY" then return Loot() end
    if event == "PLAYER_LOGOUT" then return Tick() end
    if event == "PLAYER_XP_UPDATE" then return XP() end
    if event == "PLAYER_LEVEL_UP" then
        session.last = id
        Record(ns.L("Level %d"):format(id))
    elseif event == "QUEST_TURNED_IN" then
        session.quests = session.quests + 1
        Record(C_QuestLog.GetTitleForQuestID(id) or ("#" .. id))
    elseif event == "PLAYER_EQUIPMENT_CHANGED" then
        local item = GetInventoryItemID("player", id)
        if not issecretvalue(item) and item and worn[id] ~= item then
            worn[id] = item
            Record(C_Item.GetItemNameByID(item) or ("#" .. item))
        end
    elseif not InCombatLockdown() then Zone() end
end

local function Apply()
    if not Jy.On() or not Jy.Settings.Get("journal") then
        if not session then return end
        events:UnregisterAllEvents()
        if ticker then ticker:Cancel() end
        ticker, data, session, last, previous, focus = nil, nil, nil, nil, nil, nil
        wipe(seen)
        wipe(worn)
        return
    end
    if session or not IsLoggedIn() then return end
    data = Jy.CharStore("journeyHistory")
    data.sessions, data.loot = data.sessions or {}, data.loot or {}
    if not data.lootOrder then
        data.lootOrder = {}
        for key in pairs(data.loot) do
            if #data.lootOrder < MAX_SAMPLES then data.lootOrder[#data.lootOrder + 1] = key
            else data.loot[key] = nil end
        end
    end
    local level = UnitLevel("player")
    session = { level = level, last = level, start = time(), seconds = 0, xp = 0, quests = 0, distance = 0,
        visited = 0, zones = {}, timeline = {}, rares = 0 }
    table.insert(data.sessions, 1, session)
    if #data.sessions > KEEP then table.remove(data.sessions) end
    lastTime = GetTime()
    XP()
    Zone()
    for _, event in ipairs({ "QUEST_TURNED_IN", "PLAYER_LEVEL_UP", "PLAYER_XP_UPDATE", "PLAYER_EQUIPMENT_CHANGED",
        "PLAYER_LOGOUT", "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD", "LOOT_READY" }) do
        events:RegisterEvent(event)
    end
    ticker = C_Timer.NewTicker(INTERVAL, Tick)
end

local function Watch()
    local rares = ns.Completo and ns.Completo.Rares
    if rares then
        rares.OnChange(function(npc)
            if session and npc and rares.Killed(npc) then
                session.rares = session.rares + 1
                Record(rares.Name(npc))
            end
        end)
    end
    Apply()
end

events:SetScript("OnEvent", OnEvent)
local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", Watch)
Jy.Settings.OnChange(Apply)
ns.OnApply(Apply)
