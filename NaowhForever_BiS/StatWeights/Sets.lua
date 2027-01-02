-- Sets.lua: item sets' bonuses as stats: what a list of pieces gives, and what a swap gives or breaks (SW.Sets).
local ns = _G.NaowhForever

local GetItemInfoInstant = C_Item.GetItemInfoInstant

local SW = ns.StatWeights
local Items = ns.Shared.Items

local EMPTY = {}
local SKILLS_CHANGED = "SKILL_LINES_CHANGED"

local setOf
local ranks, watcher
local worn, wornStats = {}, {}
local moved, change = {}, {}

local function Index()
    setOf = {}
    for set, data in pairs(ns.StatWeightSets) do
        for i = 1, #data.items do setOf[data.items[i]] = set end
    end
end

local function ForgetRanks() ranks = nil end

local function Rank(skill)
    if SW.Planned() then return 0 end
    if not watcher then
        watcher = CreateFrame("Frame")
        watcher:SetScript("OnEvent", ForgetRanks)
        watcher:RegisterEvent(SKILLS_CHANGED)
    end
    if not ranks then
        ranks = {}
        for _, index in pairs({ GetProfessions() }) do
            local _, _, rank, _, _, _, line = GetProfessionInfo(index)
            ranks[line] = rank
        end
    end
    return ranks[skill] or 0
end

local function AddStats(out, stats, by)
    for stat, value in pairs(stats or EMPTY) do out[stat] = (out[stat] or 0) + value * by end
end

local Sets = {}
SW.Sets = Sets

function Sets.Of(itemID)
    if not setOf then Index() end
    return setOf[itemID]
end

function Sets.Bonuses(set)
    local data = ns.StatWeightSets[set]
    if data.skill and Rank(data.skill) < data.rank then return EMPTY end
    return data.bonuses
end

function Sets.Count(counts, itemID, by)
    local set = itemID and Sets.Of(itemID)
    if set then counts[set] = (counts[set] or 0) + by end
end

function Sets.Stats(counts, out)
    wipe(out)
    for set, pieces in pairs(counts) do
        for _, bonus in ipairs(Sets.Bonuses(set)) do
            if pieces >= bonus.pieces then AddStats(out, bonus.stats, 1) end
        end
    end
    return out
end

function Sets.Worth(stats, weights, skip)
    local worth = 0
    for stat, value in pairs(stats) do
        if not (skip and skip[stat]) then worth = worth + (weights[stat] or 0) * value end
    end
    return worth
end

local function CountWorn()
    wipe(worn)
    for _, gear in ipairs(Items.GEAR_SLOTS) do Sets.Count(worn, Items.WornID(gear[1]), 1) end
end

function Sets.Worn()
    CountWorn()
    return Sets.Stats(worn, wornStats)
end

function Sets.Change(item, slot, also, partner)
    wipe(moved)
    Sets.Count(moved, (GetItemInfoInstant(item)), 1)
    Sets.Count(moved, Items.WornID(slot), -1)
    if also then Sets.Count(moved, Items.WornID(also), -1) end
    if partner then Sets.Count(moved, (GetItemInfoInstant(partner)), 1) end
    if next(moved) == nil then return nil end
    wipe(change)
    CountWorn()
    local uncounted = false
    for set, by in pairs(moved) do
        local before = worn[set] or 0
        for _, bonus in ipairs(Sets.Bonuses(set)) do
            local had, has = before >= bonus.pieces, before + by >= bonus.pieces
            if had ~= has then
                AddStats(change, bonus.stats, has and 1 or -1)
                uncounted = uncounted or bonus.more == true
            end
        end
    end
    return change, uncounted
end
