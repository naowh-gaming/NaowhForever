-- QuestPlan.lua: match live objectives to sources and group nearby work into player-selected stops.
local ns = _G.NaowhForever
local Jy = ns.Journeys
local World, Guide, Walk = Jy.World, Jy.Guide, Jy.Walk
local Log = C_QuestLog
local SameMap = ns.Shared.Places.SameMap
local Plan = {}
Jy.QuestPlan = Plan

local NONE = {}
local PERCENT, CAMP, SHORTLIST = 100, 90, 4
local SOURCE, FIRST_X = 4, 6
local FAR, SHARE_SECONDS = 1000000, 45
local TEXT_HAND = ns.L("Turn in")
local TEXT_DOOR = ns.L("Dungeon entrance")
local TEXT_AREA = ns.L("Objective area")
local TEXT_GAME = ns.L("Quest marker")
local TEXT_UNKNOWN = ns.L("Location uncertain")
local TEXT_ITEM = ns.L("Loot %s")
local TEXT_OBJECT = ns.L("Use %s")
local TEXT_KILL = ns.L("Find %s")

local function Distance(a, b)
    if not a or not b or a.c ~= b.c then return FAR end
    return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2)
end

local function Match(live, entry)
    local count, index = 0, nil
    for i, objective in ipairs(live) do
        if (objective.type == "item") == (entry[2] == 1) then
            count = count + 1
            if count == entry[1] then return i end
            index = i
        end
    end
    if entry[1] == 0 and count == 1 then return index end
end

local function Add(task, map, x, y, label, chance, id)
    if not map or not x or not y or x < 0 or x > PERCENT or y < 0 or y > PERCENT then return end
    local point = World.FromMap(map, x, y)
    if not point or not Jy.C.CONTINENTS[point.c] or not C_Map.CanSetUserWaypointOnMap(map) then return end
    local key = ("%d/%.2f/%.2f"):format(map, x, y)
    for _, spot in ipairs(task.spots) do
        if spot.key == key then return end
    end
    task.spots[#task.spots + 1] = { map = map, x = x, y = y, point = point, key = key, label = label,
        chance = chance, source = id, origin = label == TEXT_GAME and "marker" or label == TEXT_DOOR and "entrance"
            or label == TEXT_AREA and "area" or id and "source" or task.pickup and "giver" or "reference" }
end

local function Task(id, index, objective, hand)
    local title = Log.GetTitleForQuestID(id) or tostring(id)
    return { id = id, title = title, key = id .. "/" .. index, index = index, hand = hand,
        text = objective and objective.text or (hand and TEXT_HAND or title), spots = {} }
end

local function Sources(task, entry)
    if entry[3] > 0 then task.item = entry[3] end
    task.kind = entry[2] == 1 and "loot" or entry[SOURCE][1] == 2 and "object" or "kill"
    for i = SOURCE, #entry do
        local s = entry[i]
        local format = s[1] == 2 and TEXT_OBJECT or entry[2] == 1 and TEXT_ITEM or TEXT_KILL
        local label = s[2] ~= "" and format:format(s[2]) or TEXT_AREA
        for k = FIRST_X, #s, 2 do Add(task, s[3], s[k], s[k + 1], label, s[5], s[4]) end
    end
end

local function Mark(task, map, x, y)
    if map and x and y then Add(task, map, x * PERCENT, y * PERCENT, TEXT_GAME) end
end

local function Tasks(id, preferMarker, fallback, waiting)
    local data = ns.JourneyQuestSpots and ns.JourneyQuestSpots[id] or NONE
    local entries = ns.JourneyObjectives and ns.JourneyObjectives[id]
    local hint = ns.JourneyHints and ns.JourneyHints[id] or NONE
    local done = not waiting and Log.IsComplete(id)
    local task = Task(id, done and "end" or "area", nil, done)
    if preferMarker then
        Mark(task, Jy.QuestMarker(id))
        if #task.spots > 0 then
            if not done then
                for index, objective in ipairs(Log.GetQuestObjectives(id) or NONE) do
                    if not objective.finished then
                        task.index, task.text = index, objective.text or task.title
                        break
                    end
                end
            end
            return { task }
        end
    end
    if done or hint.delivery and not next(Log.GetQuestObjectives(id) or NONE) then
        local hand = data[1]
        if hand then Add(task, hand[1], hand[2], hand[3], hint.npc or TEXT_HAND) end
        for _, choice in ipairs(data[4] or NONE) do
            if choice[4] and choice[4]:find(World.Faction(), 1, true) then
                Add(task, choice[1], choice[2], choice[3], TEXT_HAND)
            end
        end
    elseif hint.approach then
        task.escort = hint.escort
        task.approach = true
        task.text = hint.approach[4]
        Add(task, unpack(hint.approach))
    else
        local live = waiting or Log.GetQuestObjectives(id) or NONE
        local result, matched = {}, {}
        for _, entry in ipairs(entries or NONE) do
            local index = Match(live, entry)
            if index and not live[index].finished then
                local line = matched[index]
                if not line then
                    line = Task(id, index, live[index])
                    matched[index], result[#result + 1] = line, line
                end
                Sources(line, entry)
            end
        end
        local usable = false
        for _, line in ipairs(result) do if #line.spots > 0 then usable = true; break end end
        if usable then
            for index, objective in ipairs(live) do
                if not matched[index] and not objective.finished then
                    result[#result + 1] = Task(id, index, objective)
                end
            end
            return result
        end
        if not entries then
            for _, camp in ipairs(data[2] or NONE) do Add(task, camp[1], camp[2], camp[3], TEXT_AREA) end
        end
        if #task.spots == 0 then
            for _, door in ipairs(data[3] or NONE) do Add(task, door[1], door[2], door[3], TEXT_DOOR) end
            if #task.spots == 0 then
                local map, x, y = Jy.QuestEntrance(id)
                if map then Add(task, map, x * PERCENT, y * PERCENT, TEXT_DOOR) end
            end
        end
    end
    if #task.spots == 0 and not waiting and not preferMarker and not fallback then Mark(task, Jy.QuestMarker(id)) end
    if #task.spots == 0 and not waiting and not fallback then Mark(task, Log.GetNextWaypoint(id)) end
    if #task.spots == 0 then task.text = TEXT_UNKNOWN end
    return { task }
end

function Plan.New(ids, auto)
    return { ids = ids, auto = auto, order = {}, skip = {}, choices = {} }
end

function Plan.Copy(spec)
    local copy = Plan.New({}, spec.auto)
    copy.visited = spec.visited
    copy.zone, copy.party, copy.finish = spec.zone, spec.party, spec.finish
    if spec.targets then copy.targets = { unpack(spec.targets) } end
    for _, key in ipairs({ "ids", "order", "skip", "choices" }) do
        for k, v in pairs(spec[key]) do copy[key][k] = v end
    end
    return copy
end

local function Rank(order, key)
    for i, value in ipairs(order) do if value == key then return i end end
    return math.huge
end

local function Near(a, b)
    if a.map ~= b.map or a.point.c ~= b.point.c then return false end
    local dx = a.point.x - b.point.x
    if dx > CAMP or dx < -CAMP then return false end
    local dy = a.point.y - b.point.y
    return dx * dx + dy * dy <= CAMP * CAMP
end

local function Sort(a, b)
    if a.rank ~= b.rank then return a.rank < b.rank end
    if a.score ~= b.score then return a.score < b.score end
    return a.key < b.key
end

-- A build only removes tasks. Reuse each spot's matches until that build ends.
local function FindNeighbours(spot, task, tasks)
    local matches = {}
    spot.neighbours = matches
    for _, other in ipairs(tasks) do
        if other ~= task and task.pickup == other.pickup and not other.escort and task.hand == other.hand then
            for _, alt in ipairs(other.spots) do
                if (not other.choice or other.choice == alt.key) and Near(spot, alt)
                    and (not (task.hand or task.pickup) or spot.key == alt.key) then
                    matches[#matches + 1] = other
                    break
                end
            end
        end
    end
end

local function Candidates(tasks, from, spec, measure)
    local list = {}
    local force = math.huge
    for _, task in ipairs(tasks) do
        task.rank = Rank(spec.order, task.key)
        force = math.min(force, task.rank)
    end
    for _, task in ipairs(tasks) do
        if measure then Walk.Pause() end
        for _, spot in ipairs(task.spots) do
            if task.rank == force and (not task.choice or task.choice == spot.key) then
                local group = spot.candidate
                if not group then
                    group = { key = task.key .. spot.key, spot = spot, tasks = { task }, rank = task.rank }
                    spot.candidate = group
                    if not task.escort then FindNeighbours(spot, task, tasks) end
                end
                if spot.neighbours then
                    local n = 1
                    for _, other in ipairs(spot.neighbours) do
                        if not other.assigned then
                            n = n + 1
                            group.tasks[n] = other
                        end
                    end
                    for i = #group.tasks, n + 1, -1 do group.tasks[i] = nil end
                end
                group.seconds = nil
                group.bonus = (#group.tasks - 1) * SHARE_SECONDS
                group.score = Distance(from, spot.point) / Jy.C.RUN_SPEED - group.bonus
                if measure then
                    list[#list + 1] = group
                elseif not list[1] or Sort(group, list[1]) then
                    list[1] = group
                end
            end
        end
    end
    if measure then table.sort(list, Sort) end
    return list
end

local function Best(tasks, from, spec, estimate)
    local list = Candidates(tasks, from, spec, estimate)
    if not estimate then return list[1] end
    local best, score
    local seen, tried = {}, 0
    for _, group in ipairs(list) do
        if group.rank ~= list[1].rank or tried >= SHORTLIST then break end
        if not seen[group.spot.key] then
            seen[group.spot.key], tried = true, tried + 1
            local seconds = estimate(group.spot.point)
            if seconds and (not best or seconds - group.bonus < score) then
                best, score, group.seconds = group, seconds - group.bonus, seconds
            end
        end
    end
    return best or list[1]
end

local function Assign(group, tasks)
    for _, task in ipairs(group.tasks) do
        for i, entry in ipairs(tasks) do
            if entry == task then table.remove(tasks, i); break end
        end
        task.assigned = true
        task.spot = group.spot
        for _, alt in ipairs(task.spots) do
            if (not task.choice or task.choice == alt.key) and Near(group.spot, alt) then
                task.spot = alt
                if alt.key == group.spot.key then break end
            end
        end
    end
end

local function Work(id, spec, peers)
    if not Log.IsOnQuest(id) then
        if not spec.targets then return end
        local title, map, x, y, giver = Jy.Goals.Pickup(id)
        if not title then return end
        local task = Task(id, "pick")
        task.pickup, task.title = true, title
        task.text = ns.L("Pick up %s"):format(title)
        Add(task, map, x, y, giver or title)
        return { task }
    end
    if Log.IsFailed(id) then return end
    local waiting, names, pending
    if peers then waiting, names, pending = Jy.Goals.Waiting(id, peers) end
    local tasks = Tasks(id, spec.auto, false, waiting)
    if names then
        for _, task in ipairs(tasks) do
            if pending[task.index] or type(task.index) ~= "number" then
                task.waiting = true
                task.text = ns.L("Waiting for %s"):format(names)
            end
        end
    end
    return tasks
end

function Plan.Build(spec, measure)
    local from = World.Player()
    local plan = { groups = {}, missing = {}, skipped = {}, spec = spec }
    if not from or InCombatLockdown() then return plan end
    Walk.Ready()
    local tasks = {}
    local peers = spec.party and Jy.Goals.Peers()
    for _, id in ipairs(spec.ids) do
        local entries = Work(id, spec, peers)
        if entries then
            if measure then Walk.Pause() end
            for _, task in ipairs(entries) do
                if spec.zone then
                    for i = #task.spots, 1, -1 do
                        if SameMap(task.spots[i].map) ~= spec.zone then table.remove(task.spots, i) end
                    end
                end
                for _, spot in ipairs(task.spots) do
                    if spot.key == spec.choices[task.key] then task.choice = spot.key end
                end
                local set = spec.skip[task.key] and plan.skipped or #task.spots == 0 and plan.missing or tasks
                if not spec.zone or #task.spots > 0 then set[#set + 1] = task end
            end
        end
    end
    while #tasks > 0 do
        local group = Best(tasks, from, spec, measure and Guide.Estimator(from, #plan.groups == 0, plan.seconds or 0))
        Assign(group, tasks)
        plan.groups[#plan.groups + 1] = group
        if group.seconds then plan.seconds = (plan.seconds or 0) + group.seconds else plan.partial = true end
        from = group.spot.point
        if measure then Walk.Pause() end
    end
    for _, group in ipairs(plan.groups) do
        for _, task in ipairs(group.tasks) do
            for _, spot in ipairs(task.spots) do spot.neighbours, spot.candidate = nil, nil end
        end
    end
    if measure and spec.finish and #plan.groups > 0 then
        local stop = spec.finish
        local dest = World.FromMap(stop[2], stop[3], stop[4])
        local leg = dest and Guide.Estimator(from, false, plan.seconds or 0)(dest)
        if leg then plan.seconds = (plan.seconds or 0) + leg else plan.partial = true end
    end
    return plan
end

function Plan.Fallback(id)
    local best, distance
    local from = World.Player()
    for _, task in ipairs(Tasks(id, false, true)) do
        for _, spot in ipairs(task.spots) do
            local d = Distance(from, spot.point)
            if not best or d < distance then best, distance = spot, d end
        end
    end
    if best then return best.map, best.x / PERCENT, best.y / PERCENT end
end
