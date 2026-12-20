-- Goals.lua: choose eligible work using Discovery's character rules and the active gear profile.
local ns = _G.NaowhForever
local Jy = ns.Journeys
local G = {}
Jy.Goals = G
local Log = C_QuestLog
local NONE = {}
local MINUTE, FAR, DEFAULT_WORK = 60, 900, 240
local WEAPON = { [16] = true, [17] = true, [18] = true }
local MAX_LEVEL_GAP, MAX_RESULTS = 5, 10
local function Rules()
    return ns.Completo and ns.Completo.Quests
end

function G.Party()
    return ns.Completo and ns.Completo.Party
end

function G.Peers()
    local peers = {}
    local party = G.Party()
    if party then
        party.Visit(function(name, quests)
            peers[#peers + 1] = { name = name, quests = quests }
        end)
    end
    table.sort(peers, function(a, b) return a.name < b.name end)
    return peers
end

-- The party snapshot is read-only. Never mark our own log incomplete for another player.
function G.Waiting(id, peers)
    local live = Log.GetQuestObjectives(id) or NONE
    local pending, names = {}, {}
    for _, peer in ipairs(peers) do
        for i, line in ipairs(peer.quests[id] or NONE) do
            if not line.finished and live[i] and live[i].finished and line.numRequired > 0 then
                pending[i] = true
                names[#names + 1] = peer.name .. " " .. line.numFulfilled .. "/" .. line.numRequired
            end
        end
    end
    if not next(pending) then return end
    local copy = {}
    for i, line in ipairs(live) do
        copy[i] = { type = line.type, finished = line.finished and not pending[i], text = line.text }
    end
    return copy, table.concat(names, ", "), pending
end

local function Point(q, id)
    local map, x, y = q.Spot(id)
    if map and x and y then return map, x, y, q.Giver(id) end
end

-- Q.Blocking returns a shared scratch list. Copy it before descending into another chain.
local function Steps(q, id, list, seen)
    if seen[id] or not q.Listed(id) or not q.Mine(id) or q.Done(id) then return end
    seen[id] = true
    local state = q.State(id)
    if state == "later" then
        local needs = { unpack(q.Blocking(id)) }
        for _, other in ipairs(needs) do Steps(q, other, list, seen) end
    elseif state == "log" or state == "open" and not q.Hidden(id) then
        list[#list + 1] = id
    end
end

function G.Resolve(spec)
    local q = Rules()
    if not spec.targets then return end
    if not q then spec.ids = {}; return end
    q.Refresh()
    local list, seen = {}, {}
    for _, id in ipairs(spec.targets) do Steps(q, id, list, seen) end
    spec.ids = list
end

function G.Pickup(id)
    local q = Rules()
    if not q or not q.Listed(id) or not q.Available(id) then return end
    local map, x, y, giver = Point(q, id)
    return q.Title(id), map, x, y, giver
end

function G.Spec(rows, party, finish)
    local spec = Jy.QuestPlan.New({})
    spec.targets, spec.party, spec.finish = {}, party, finish
    for _, row in ipairs(rows) do spec.targets[#spec.targets + 1] = row.id end
    G.Resolve(spec)
    return spec
end

local function GearContext()
    local sw = ns.StatWeights
    if not sw or sw.Planned() or C_Secrets.ShouldUnitStatsBeSecret() then return {} end
    local key = sw.ActiveSpec()
    local weights = key and sw.For(key)
    return { weights = weights, power = weights and sw.Power(weights) }
end

local function Upgrade(ctx, item, mode, choice)
    if not ns.StatWeights and not ns.IsBisItem then return end
    local slots = ns.Shared.Items.SlotsFor(item)
    if not slots or mode == "weapon" and not WEAPON[slots[1]] then return end
    local bis = ns.IsBisItem and ns.IsBisItem(item)
    if mode == "bis" and not bis then return end
    if ctx.pause then ctx.pause() end
    local name, link = C_Item.GetItemInfo(item)
    if not link then ctx.loading = true end
    local gain, partner
    if ns.StatWeights and link and ctx.power and ctx.power > 0 then
        gain, partner = ns.StatWeights.BestGain(item, link, ctx.weights, ctx.power)
    end
    if not gain and not bis then return end
    for _, slot in ipairs(slots) do
        if GetInventoryItemID("player", slot) == item then return end
    end
    return { item = item, name = name or ("#" .. item), gain = gain, bis = bis, partner = partner, choice = choice }
end

local function Reward(ctx, id, mode)
    local hint = ns.JourneyHints and ns.JourneyHints[id] or NONE
    local best
    for _, key in ipairs({ "rewards", "choices" }) do
        for _, item in ipairs(hint[key] or NONE) do
            local gear = (mode ~= "fixed" or key == "rewards") and Upgrade(ctx, item, mode, key == "choices")
            if gear and (not best or (gear.gain or 0) > (best.gain or 0)) then best = gear end
        end
    end
    return best
end

local function Travel(from, map, x, y)
    local to = map and x and y and Jy.World.FromMap(map, x, y)
    if not from or not to or from.c ~= to.c then return FAR end
    local speed = Jy.History.Speed()
    return math.sqrt((to.x - from.x)^2 + (to.y - from.y)^2) / speed
end

local function DistanceToWork(q, id, from)
    local map, x, y = Point(q, id)
    local inLog = Log.IsOnQuest(id)
    local pickup = inLog and 0 or Travel(from, map, x, y)
    local start = not inLog and map and Jy.World.FromMap(map, x, y) or from
    local spots = ns.JourneyQuestSpots and ns.JourneyQuestSpots[id] or NONE
    local hand = spots[1]
    if inLog and Log.IsComplete(id) then return hand and Travel(from, unpack(hand)) or FAR, 0 end
    local difficulty = math.max(0, q.Level(id) - UnitLevel("player"))
    local work = Jy.History.Work(id) or DEFAULT_WORK * (1 + difficulty / 4)
    local trip
    for _, camp in ipairs(spots[2] or NONE) do
        local seconds = Travel(start, unpack(camp))
        if hand then seconds = seconds + Travel(Jy.World.FromMap(unpack(camp)), unpack(hand)) end
        trip = math.min(trip or seconds, seconds)
    end
    if not trip and hand then trip = Travel(start, unpack(hand)) end
    return pickup + (trip or MINUTE), work
end

local function Rep(gains, faction)
    for i = 3, #gains, 2 do
        if gains[i] == faction then return gains[i + 1] end
    end
    return 0
end

local function Consider(ctx, id)
    local q, mode = ctx.q, ctx.mode
    if not q.Listed(id) or not q.Mine(id) or q.Done(id) or q.Hidden(id) or q.Battleground(id) then return end
    if Log.IsOnQuest(id) and Log.IsFailed(id) then return end
    local state, level = q.State(id), q.Level(id)
    if mode == "complete" and (q.Dungeon(id) or q.Repeatable(id) or q.Elsewhere(id)) then return end
    local hint = ns.JourneyHints and ns.JourneyHints[id]
    local group = hint and hint.group or q.Dungeon(id)
    local dungeon = mode == "dungeon"
    local gear = mode == "gear" or mode == "weapon" or mode == "bis" or mode == "fixed"
    if state ~= "log" and state ~= "open" and state ~= "later" then
        if dungeon then ctx.blocked[#ctx.blocked + 1] = q.Title(id) .. " (" .. state .. ")" end
        return
    end
    if not dungeon and not gear and mode ~= "party" and mode ~= "rep" then
        if state == "later" or level > ctx.level + MAX_LEVEL_GAP and mode ~= "complete" then return end
        if mode == "solo" and (group or level > ctx.level + 1) then return end
        if (mode == "xp" or mode == "next") and group then return end
    end
    local shared = 0
    for _, peer in ipairs(ctx.peers) do if peer.quests[id] then shared = shared + 1 end end
    if mode == "party" and shared == 0 and state ~= "log" then return end
    local gains = q.Gains(id) or NONE
    local xp = gains[1] and q.XPAtLevel(gains[1], level) or 0
    local rep = mode == "rep" and Rep(gains, ctx.faction) or 0
    if mode == "rep" and rep <= 0 or mode == "xp" and xp <= 0 then return end
    local reward = (gear or dungeon or mode == "next") and Reward(ctx, id, mode)
    if gear and not reward then return end
    local steps = {}
    Steps(q, id, steps, {})
    if #steps == 0 then
        ctx.blocked[#ctx.blocked + 1] = q.Title(id)
        return
    end
    local seconds = 0
    for _, step in ipairs(steps) do
        local travel, work = DistanceToWork(q, step, ctx.from)
        seconds = seconds + travel + work + 20
    end
    local rate = xp * 3600 / seconds
    local score = -seconds
    local chain = q.Chain(id)
    local ready = state == "log" and Log.IsComplete(id)
    if mode == "next" then
        -- Rank time and quest XP relative to the player level. A verified upgrade,
        -- work in progress and a ready hand-in each merit a detour.
        local value = 1 + xp / math.max(1, ctx.level * 100)
        if reward then value = value + 2 end
        if state == "log" then value = value + 1 end
        if ready then value = value + 1 end
        if chain then value = value + 0.5 end
        score = value / seconds
    elseif mode == "xp" then score = rate
    elseif mode == "party" then score = shared * 10000 - seconds
    elseif mode == "rep" then score = rep / seconds
    elseif gear then score = (reward.gain or 0) + 1 / seconds
    elseif mode == "complete" then score = (chain and 10000 or 0) - seconds end
    ctx.rows[#ctx.rows + 1] = { id = id, title = q.Title(id), state = state, steps = steps, shared = shared,
        seconds = seconds, xp = xp, rep = rep, score = score, level = level, reward = reward, rate = rate,
        ready = ready, chain = chain and true or false, group = group }
end

local function Dungeon(ctx, dungeon)
    local seen = {}
    local function Include(id)
        if not id or seen[id] then return end
        seen[id] = true
        Consider(ctx, id)
    end
    for _, row in ipairs(dungeon.quests and dungeon.quests.quests or NONE) do
        Include(row[1])
        for _, step in ipairs(row.steps or NONE) do
            if type(step) == "table" then
                for _, id in ipairs(step) do Include(id) end
            else Include(step) end
        end
    end
    for _, entry in ipairs(ns.Attunements and ns.Attunements.list or NONE) do
        if entry.dungeon == dungeon.name then
            local id = entry.quest
            if type(id) == "table" then id = id[Jy.World.Faction()] end
            if type(id) == "number" then
                ctx.key = ctx.q.Title(id)
                Include(id)
            end
        end
    end
    for _, wing in ipairs(dungeon.wings or NONE) do
        for _, boss in ipairs(wing.bosses or NONE) do
            for _, item in ipairs(boss.loot or NONE) do
                if ctx.pause then ctx.pause() end
                local gear = Upgrade(ctx, item)
                if gear then
                    gear.boss = boss.name
                    ctx.drops[#ctx.drops + 1] = gear
                end
            end
        end
    end
end

function G.Inn(from)
    local best, time
    for map, list in pairs(ns.TownNPCs or NONE) do
        for _, npc in ipairs(list) do
            if npc[3] == "inn" and (not npc[7] or npc[7]:find(Jy.World.Faction(), 1, true)) then
                local point = Jy.World.FromMap(map, npc[1], npc[2])
                if point and point.c == from.c then
                    local seconds = Travel(from, map, npc[1], npc[2])
                    if not time or seconds < time then
                        best, time = { npc[4], map, npc[1], npc[2] }, seconds
                    end
                end
            end
        end
    end
    return best, time
end

function G.Recommend(mode, budget, dungeon, faction, inn, pause)
    local q = Rules()
    if not q or InCombatLockdown() then return end
    Jy.Walk.Ready()
    q.Refresh()
    local gear = mode == "gear" or mode == "weapon" or mode == "bis" or mode == "fixed"
    local ctx = (gear or dungeon or mode == "next") and GearContext() or {}
    ctx.mode, ctx.q, ctx.from, ctx.level = mode, q, Jy.World.Player(), UnitLevel("player")
    ctx.pause = pause
    ctx.rows, ctx.blocked, ctx.drops, ctx.peers = {}, {}, {}, mode == "party" and G.Peers() or {}
    ctx.faction, ctx.zone, ctx.selected = faction, q.CurrentZone(), {}
    if dungeon then
        Dungeon(ctx, dungeon)
    elseif mode == "party" then
        local seen = {}
        for _, peer in ipairs(ctx.peers) do
            for id in pairs(peer.quests) do
                if not seen[id] then Consider(ctx, id); seen[id] = true end
            end
        end
        for i = 1, Log.GetNumQuestLogEntries() do
            local id = Log.GetQuestIDForLogIndex(i)
            if id and id > 0 and not seen[id] then Consider(ctx, id) end
        end
    else
        local all = gear or mode == "rep"
        local listed = mode == "next" and {}
        for _, zone in ipairs(all and q.Zones() or { ctx.zone }) do
            for _, id in ipairs(zone.quests) do
                if pause then pause() end
                if listed then listed[id] = true end
                local hint = ns.JourneyHints and ns.JourneyHints[id]
                if not gear or hint and (hint.rewards or hint.choices) then Consider(ctx, id) end
            end
        end
        if mode == "next" then
            for i = 1, Log.GetNumQuestLogEntries() do
                local id = Log.GetQuestIDForLogIndex(i)
                if id and id > 0 and not listed[id] and Log.IsOnQuest(id) then Consider(ctx, id) end
            end
        end
    end
    table.sort(ctx.rows, function(a, b)
        if a.score ~= b.score then return a.score > b.score end
        return a.id < b.id
    end)
    local limit = mode == "next" and 1 or mode == "casual" and 3 or MAX_RESULTS
    ctx.seconds, ctx.xp = 0, 0
    if inn and ctx.from then
        local stop, seconds = G.Inn(ctx.from)
        ctx.inn, ctx.seconds = stop, seconds or 0
    end
    for _, row in ipairs(ctx.rows) do
        if #ctx.selected < limit and (not budget or ctx.seconds + row.seconds <= budget * MINUTE)
            and (mode ~= "party" or row.shared > 0)
            and (not dungeon or row.state ~= "log" or Log.IsComplete(row.id)) then
            ctx.selected[#ctx.selected + 1] = row
            ctx.seconds = ctx.seconds + row.seconds
            if row.state ~= "later" then ctx.xp = ctx.xp + row.xp end
            row.selected = true
        end
    end
    return ctx
end
