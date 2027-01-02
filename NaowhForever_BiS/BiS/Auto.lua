-- Auto.lua: the Auto list: your best gear for your level, from what you wear and the gear you can get (B.Auto).
local ns = _G.NaowhForever

local RequestLoadItemDataByID = C_Item.RequestLoadItemDataByID

local B = ns.BiS
local C = B.C
local R = B.Rankings
local L = B.Lists
local Items = ns.Shared.Items
local SW = ns.StatWeights
local Sets = SW.Sets
local S = B.Settings

local MAIN_HAND, OFF_HAND = C.MAIN_HAND, C.OFF_HAND
local PICKS = 3
local REFRESH_DELAY = 0.5
local HIT_STEPS = 7
local SAME = 1e-9
local PAIR = Items.PAIR
local AFTER = { [12] = 11, [14] = 13, [OFF_HAND] = MAIN_HAND }
local BEFORE = { [11] = 12, [13] = 14, [MAIN_HAND] = OFF_HAND }
local TRINKETS = { [13] = true, [14] = true }
local EVENTS = { "PLAYER_LEVEL_UP", "PLAYER_EQUIPMENT_CHANGED", "LEARNED_SPELL_IN_SKILL_LINE",
    "TRAIT_CONFIG_UPDATED", "ACTIVE_TALENT_GROUP_CHANGED" }
local LOADED = "GET_ITEM_INFO_RECEIVED"
local RESTRICTED = "ADDON_RESTRICTION_STATE_CHANGED"
local SKILLS_CHANGED = "SKILL_LINES_CHANGED"
local NONE = {}

local pool, pending = {}, {}
local base, worths, scores, ranked, chosen, current = {}, {}, {}, {}, {}, {}
local hits, ownHits, hitPrice = {}, {}, {}
local setPieces, setOrder, keptPieces = {}, {}, {}
local held, tried, piece, cost, cheapest = {}, {}, {}, {}, {}
local alone = {}
local pieces, bonus, pastCap = {}, {}, {}
local keeper, offHand
local scoredKey, scoredWeights, scoredTop, scoredDualWield, poolWaiting
local simRank = {}
local sortBy
local waiting = false
local watching
local queued = false
local events, OnEvent
local skillEvents

local function ByScore(a, b)
    if sortBy[a] ~= sortBy[b] then return sortBy[a] > sortBy[b] end
    return a < b
end

local function BySim(a, b)
    local ra, rb = simRank[a], simRank[b]
    if ra and rb then return ra < rb end
    if ra or rb then return ra ~= nil end
    return ByScore(a, b)
end

local function AddAll(ids)
    for i = 1, #ids do pool[ids[i]] = true end
end

local function Gather(spec)
    wipe(pool)
    wipe(simRank)
    for i, id in ipairs(spec.trinkets or NONE) do
        if not R.OtherSide(id) and not R.Hidden(id) then pool[id], simRank[id] = true, i end
    end
    for _, gear in ipairs(Items.GEAR_SLOTS) do
        AddAll(R.Candidates(gear[1], spec))
        AddAll(R.DungeonDrops(gear[1], NONE, true))
    end
    for _, level in ipairs(ns.BiSLeveling.levels) do
        for _, id in pairs(R.LevelPicks(spec.key, level) or NONE) do
            if not R.OtherClass(id) and not R.Hidden(id) then pool[id] = true end
        end
    end
end

local function Wait(id)
    waiting, pending[id] = true, true
    RequestLoadItemDataByID(id)
end

local function Hits(stats)
    local hit
    for _, kind in ipairs(SW.HIT_KINDS) do
        local percent = SW.HitOf(stats, kind)
        if percent > 0 then
            hit = hit or {}
            hit[kind] = percent
        end
    end
    return hit
end

local function Score(id, slot, weights, top)
    if not R.Wieldable(id, slot) then return nil end
    local required = R.ReqLevel(id)
    local usable = required and required <= top and SW.Usable(id)
    if required and (required > top or usable == false) then return nil end
    local stats = usable and SW.Stats(id)
    if not stats then return Wait(id) end
    hits[id] = Hits(stats)
    return SW.Worth(stats, weights, SW.DpsShare(slot))
end

local function ScorePool(weights, top)
    wipe(hits)
    for _, gear in ipairs(Items.GEAR_SLOTS) do base[gear[1]] = wipe(base[gear[1]] or {}) end
    for id in pairs(pool) do
        local slots = Items.SlotsFor(id) or NONE
        for i = 1, #slots do
            local worth = Score(id, slots[i], weights, top)
            if worth then base[slots[i]][id] = worth end
        end
    end
end

local function AddWorn(byID, from, slot, weights)
    local id = Items.WornID(from)
    if not id then return end
    local stats = SW.Stats(Items.WornLink(from))
    if not stats then return Wait(id) end
    local worth = SW.Worth(stats, weights, SW.DpsShare(slot))
    if not byID[id] or worth > byID[id] then byID[id], ownHits[id] = worth, Hits(stats) end
end

local function Weigh(slot, weights)
    local byID = wipe(worths[slot] or {})
    worths[slot] = byID
    if slot == OFF_HAND and not offHand then return end
    for id, worth in pairs(base[slot]) do byID[id] = worth end
    AddWorn(byID, slot, slot, weights)
    if PAIR[slot] then AddWorn(byID, PAIR[slot], slot, weights) end
end

local function Kept(slot)
    return keeper and keeper.kept and keeper.kept[slot]
end

local function KeptUsable(slot)
    local id = Kept(slot) and keeper.slots[slot]
    return id and (slot ~= OFF_HAND or offHand and R.Wieldable(id, slot)) and id or nil
end

local function WeighKept(weights)
    for _, gear in ipairs(Items.GEAR_SLOTS) do
        local slot = gear[1]
        local id = Kept(slot) and keeper.slots[slot]
        local stats = id and SW.Stats(id)
        if stats then
            ownHits[id] = ownHits[id] or Hits(stats)
            worths[slot][id] = worths[slot][id] or SW.Worth(stats, weights, SW.DpsShare(slot))
        elseif id then
            Wait(id)
        end
    end
end

local function Useful(set, weights)
    local slots = keptPieces[set] or 0
    for _ in pairs(setPieces[set]) do slots = slots + 1 end
    for _, step in ipairs(Sets.Bonuses(set)) do
        if step.stats and slots >= step.pieces and Sets.Worth(step.stats, weights) > 0 then return true end
    end
    return false
end

local function FindSets(weights)
    wipe(setPieces)
    wipe(setOrder)
    wipe(keptPieces)
    for _, gear in ipairs(Items.GEAR_SLOTS) do
        local slot = gear[1]
        if Kept(slot) then
            Sets.Count(keptPieces, KeptUsable(slot), 1)
        else
            local beside = KeptUsable(AFTER[slot] or BEFORE[slot])
            for id in pairs(worths[slot]) do
                local set = id ~= beside and Sets.Of(id)
                if set then
                    setPieces[set] = setPieces[set] or {}
                    setPieces[set][slot] = setPieces[set][slot] or {}
                    table.insert(setPieces[set][slot], id)
                end
            end
        end
    end
    for set in pairs(setPieces) do
        if Useful(set, weights) then setOrder[#setOrder + 1] = set end
    end
    table.sort(setOrder)
end

local function Hit(id, kind)
    local hit = ownHits[id] or hits[id]
    return hit and hit[kind] or 0
end

local function Rank(slot, weights)
    local byID = wipe(scores[slot] or {})
    scores[slot] = byID
    for id, worth in pairs(worths[slot]) do
        for kind, price in pairs(hitPrice) do worth = worth - (1 - price) * weights[kind] * Hit(id, kind) end
        byID[id] = worth
    end
    local order = wipe(ranked[slot] or {})
    ranked[slot] = order
    for id in pairs(byID) do order[#order + 1] = id end
    sortBy = byID
    table.sort(order, TRINKETS[slot] and BySim or ByScore)
end

local function PairWeapons()
    local main, off, offScores = ranked[MAIN_HAND], ranked[OFF_HAND], scores[OFF_HAND]
    local byID = scores[MAIN_HAND]
    local kept, yours = Kept(OFF_HAND), KeptUsable(OFF_HAND)
    for _, id in ipairs(main) do
        local other = off[1] == id and off[2] or off[1]
        if kept then other = yours end
        alone[id] = byID[id]
        if other and not Items.IsTwoHand(id) then byID[id] = byID[id] + (offScores[other] or 0) end
    end
    sortBy = byID
    table.sort(main, ByScore)
end

local function MainBeside(off)
    local best
    for _, id in ipairs(ranked[MAIN_HAND]) do
        if id ~= off and not Items.IsTwoHand(id) and (not best or alone[id] > alone[best]) then best = id end
    end
    return best
end

local function Take(order, skip, out, first)
    wipe(out)
    out[1] = first
    for i = 1, #order do
        if #out == PICKS then break end
        if order[i] ~= skip and order[i] ~= first then out[#out + 1] = order[i] end
    end
    return out
end

local function Fill()
    for _, gear in ipairs(Items.GEAR_SLOTS) do
        local slot = gear[1]
        if Kept(slot) then
            chosen[slot] = B.Picks(keeper, slot, chosen[slot])
        else
            local paired
            if AFTER[slot] then
                paired = chosen[AFTER[slot]][1]
            else
                paired = KeptUsable(BEFORE[slot])
            end
            local first = tried[slot]
            if slot == MAIN_HAND and not first and tried[OFF_HAND] then first = MainBeside(tried[OFF_HAND]) end
            chosen[slot] = Take(ranked[slot], paired, chosen[slot] or {}, first)
        end
    end
    local main = chosen[MAIN_HAND][1]
    if main and Items.IsTwoHand(main) or Kept(OFF_HAND) and not KeptUsable(OFF_HAND) then wipe(chosen[OFF_HAND]) end
    wipe(pieces)
    for _, gear in ipairs(Items.GEAR_SLOTS) do Sets.Count(pieces, chosen[gear[1]][1], 1) end
    Sets.Stats(pieces, bonus)
end

local function HitPastCap(kind)
    local hit = bonus[kind] or 0
    for _, gear in ipairs(Items.GEAR_SLOTS) do hit = hit + Hit(chosen[gear[1]][1], kind) end
    return math.max(hit - SW.HitRoom(kind, chosen[OFF_HAND][1]), 0)
end

local function NotePastCap()
    for _, kind in ipairs(SW.HIT_KINDS) do pastCap[kind] = math.max(pastCap[kind] or 0, HitPastCap(kind)) end
end

local function ChosenWorth(weights)
    local worth = Sets.Worth(bonus, weights)
    for _, gear in ipairs(Items.GEAR_SLOTS) do
        local slot = gear[1]
        worth = worth + (worths[slot][chosen[slot][1]] or 0)
    end
    for _, kind in ipairs(SW.HIT_KINDS) do worth = worth - (weights[kind] or 0) * HitPastCap(kind) end
    return worth
end

local function Copy(from, into)
    wipe(into)
    for slot, id in pairs(from) do into[slot] = id end
end

local function ByCost(a, b)
    if (tried[a] == nil) ~= (tried[b] == nil) then return tried[a] == nil end
    if cost[a] ~= cost[b] then return cost[a] < cost[b] end
    return a < b
end

local function Cost(slot, id)
    local byID, other = scores[slot], PAIR[slot]
    if slot == OFF_HAND and not Kept(MAIN_HAND) then
        local mains = scores[MAIN_HAND]
        return (mains[ranked[MAIN_HAND][1]] or 0) - (alone[MainBeside(id)] or 0) - byID[id]
    end
    local first = AFTER[slot] or slot
    if other and not Kept(other) and piece[first] ~= chosen[first][1] then slot = other end
    return (byID[chosen[slot][1]] or 0) - byID[id]
end

local function PricePieces(set)
    wipe(piece)
    wipe(cheapest)
    for _, gear in ipairs(Items.GEAR_SLOTS) do
        local slot = gear[1]
        local byID, best = scores[slot], nil
        for _, id in ipairs(setPieces[set][slot] or NONE) do
            if id ~= piece[AFTER[slot]] and (not best or byID[id] > byID[best] or byID[id] == byID[best] and id < best) then
                best = id
            end
        end
        if best then
            piece[slot] = best
            cost[slot] = Cost(slot, best)
            cheapest[#cheapest + 1] = slot
        end
    end
    table.sort(cheapest, ByCost)
end

local function TrySet(set, weights, worth)
    Copy(held, tried)
    for slot, id in pairs(held) do
        if Sets.Of(id) == set then tried[slot] = nil end
    end
    Fill()
    PricePieces(set)
    local kept = keptPieces[set] or 0
    if not chosen[OFF_HAND][1] and Sets.Of(KeptUsable(OFF_HAND)) == set then kept = kept - 1 end
    for _, step in ipairs(Sets.Bonuses(set)) do
        local need = step.pieces - kept
        if step.stats and need > 0 and need <= #cheapest then
            for i = 1, need do tried[cheapest[i]] = piece[cheapest[i]] end
            Fill()
            local now = ChosenWorth(weights)
            if now > worth + SAME then
                worth = now
                Copy(tried, held)
            end
        end
    end
    return worth
end

local function Choose(weights)
    for _, gear in ipairs(Items.GEAR_SLOTS) do Rank(gear[1], weights) end
    PairWeapons()
    wipe(held)
    wipe(tried)
    wipe(pastCap)
    Fill()
    NotePastCap()
    local worth, before = ChosenWorth(weights), nil
    while #setOrder > 0 and worth ~= before do
        before = worth
        for _, set in ipairs(setOrder) do worth = TrySet(set, weights, worth) end
    end
    if #setOrder > 0 then
        Copy(held, tried)
        Fill()
        NotePastCap()
    end
end

local function FitHit(kind, weights)
    if (weights[kind] or 0) == 0 or pastCap[kind] == 0 then return end
    local low, high, best, bestWorth = 0, 1, 1, ChosenWorth(weights)
    for _ = 1, HIT_STEPS do
        local price = (low + high) / 2
        hitPrice[kind] = price
        Choose(weights)
        local worth = ChosenWorth(weights)
        if worth > bestWorth then best, bestWorth = price, worth end
        if pastCap[kind] > 0 then high = price else low = price end
    end
    hitPrice[kind] = best
    Choose(weights)
end

local function Same(list, slot, picks)
    local old = B.Picks(list, slot, current)
    if #old ~= #picks then return false end
    for i = 1, #picks do
        if old[i] ~= picks[i] then return false end
    end
    return true
end

local function Frame()
    if not events then
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", OnEvent)
    end
    return events
end

local function Listen()
    if waiting then
        Frame():RegisterEvent(LOADED)
    elseif events then
        events:UnregisterEvent(LOADED)
    end
    if C_Secrets.ShouldUnitStatsBeSecret() then Frame():RegisterEvent(RESTRICTED) end
end

local Auto = {}
B.Auto = Auto

function Auto.Build(spec, list)
    local weights = SW.For(spec.key)
    keeper = list
    local main = KeptUsable(MAIN_HAND)
    offHand = spec.slots[OFF_HAND] and #spec.slots[OFF_HAND] > 0 and not (main and Items.IsTwoHand(main))
    if not weights then
        waiting = false
        return Listen()
    end
    local top = SW.Level() + S.Get("bisAutoAhead")
    local dualWield = SW.CanDualWield()
    if spec.key ~= scoredKey or weights ~= scoredWeights or top ~= scoredTop or dualWield ~= scoredDualWield then
        waiting = false
        wipe(pending)
        Gather(spec)
        ScorePool(weights, top)
        scoredKey, scoredWeights, scoredTop, scoredDualWield, poolWaiting = spec.key, weights, top, dualWield, waiting
    end
    waiting = poolWaiting
    wipe(ownHits)
    wipe(hitPrice)
    for _, gear in ipairs(Items.GEAR_SLOTS) do Weigh(gear[1], weights) end
    WeighKept(weights)
    FindSets(weights)
    Choose(weights)
    for _, kind in ipairs(SW.HIT_KINDS) do FitHit(kind, weights) end
    Listen()
    return chosen, waiting
end

function Auto.Fill(list)
    local picks = Auto.Build(L.CurrentSpec(), list)
    if not picks then return false end
    local changed = false
    for _, gear in ipairs(Items.GEAR_SLOTS) do
        local slot = gear[1]
        if not Kept(slot) and not Same(list, slot, picks[slot]) then
            B.Store(list, slot, picks[slot])
            changed = true
        end
    end
    return changed
end

local function RaidWorth(id, slot, weights, loading)
    if not R.Wieldable(id, slot) then return nil end
    local stats = SW.Stats(id)
    if stats then return SW.Worth(stats, weights, SW.DpsShare(slot)) end
    loading[#loading + 1] = id
    RequestLoadItemDataByID(id)
end

function Auto.Raid(key)
    local weights = SW.For(key)
    local pre, preExtra = R.PreRaid(key)
    if not (weights and pre) then return nil end
    local loading, worth, order = {}, {}, {}
    for _, gear in ipairs(Items.GEAR_SLOTS) do
        local slot = gear[1]
        local candidates, byID, ids = R.RaidDrops(slot), {}, {}
        for _, from in ipairs({ slot, PAIR[slot] }) do
            candidates[#candidates + 1] = pre[from]
            for _, id in ipairs(preExtra[from] or NONE) do candidates[#candidates + 1] = id end
        end
        for _, id in ipairs(candidates) do byID[id] = RaidWorth(id, slot, weights, loading) end
        for id in pairs(byID) do ids[#ids + 1] = id end
        sortBy = byID
        table.sort(ids, ByScore)
        worth[slot], order[slot] = byID, ids
    end
    local off = order[OFF_HAND]
    for _, id in ipairs(order[MAIN_HAND]) do
        local other = off[1]
        if other == id then other = off[2] end
        if other and not Items.IsTwoHand(id) then worth[MAIN_HAND][id] = worth[MAIN_HAND][id] + worth[OFF_HAND][other] end
    end
    sortBy = worth[MAIN_HAND]
    table.sort(order[MAIN_HAND], ByScore)
    local slots, extra = {}, {}
    for _, gear in ipairs(Items.GEAR_SLOTS) do
        local slot = gear[1]
        local picks = Take(order[slot], AFTER[slot] and slots[AFTER[slot]], {})
        slots[slot] = picks[1]
        if picks[2] then extra[slot] = { select(2, unpack(picks)) } end
    end
    for slot, partner in pairs(PAIR) do
        local backups = extra[slot] or NONE
        for i = #backups, 1, -1 do
            if backups[i] == slots[partner] then table.remove(backups, i) end
        end
        if extra[slot] and #extra[slot] == 0 then extra[slot] = nil end
    end
    if slots[MAIN_HAND] and Items.IsTwoHand(slots[MAIN_HAND]) then slots[OFF_HAND], extra[OFF_HAND] = nil, nil end
    return slots, extra, loading
end

local function Refresh()
    queued = false
    local list = watching and L.List()
    if list and list.auto and Auto.Fill(list) then L.Changed() end
end

local function Queue()
    if queued then return end
    queued = true
    C_Timer.After(REFRESH_DELAY, Refresh)
end

function OnEvent(_, event, itemID, success)
    if event == LOADED then
        if not (pending[itemID] and success) then return end
        scoredKey = nil
    elseif event == RESTRICTED then
        events:UnregisterEvent(RESTRICTED)
    end
    Queue()
end

local function Watch()
    local list = B.On() and L.List()
    local id = list and list.auto and list.id or nil
    if id == watching then return end
    watching = id
    for _, event in ipairs(EVENTS) do
        if id then Frame():RegisterEvent(event) elseif events then events:UnregisterEvent(event) end
    end
    if id then Queue() end
end

local function OnWeights()
    if watching then Queue() end
end

local function Rescore()
    scoredKey = nil
    if watching then Queue() end
end

local function OnSkillsChanged()
    if not R.ReadProfessions() then return end
    Rescore()
    B.ListChanged()
end

local function WatchSkills()
    local on = B.On() and S.Get("bisOtherProfessions")
    if on then
        if not skillEvents then
            skillEvents = CreateFrame("Frame")
            skillEvents:SetScript("OnEvent", OnSkillsChanged)
        end
        skillEvents:RegisterEvent(SKILLS_CHANGED)
        R.ReadProfessions()
    elseif skillEvents then
        skillEvents:UnregisterEvent(SKILLS_CHANGED)
    end
end

local function OnSetting(key)
    if key == "bis" then
        Watch()
        WatchSkills()
    elseif key == "bisPvP" then
        Rescore()
    elseif key == "bisOtherProfessions" then
        WatchSkills()
        Rescore()
    elseif key == "bisAutoAhead" and watching then
        Queue()
    end
end

local function OnApply()
    Watch()
    WatchSkills()
end

B.OnListChange(Watch)
SW.OnChange(OnWeights)
SW.OnPlan(function() scoredKey = nil end)
S.OnChange(OnSetting)
ns.OnApply(OnApply)
