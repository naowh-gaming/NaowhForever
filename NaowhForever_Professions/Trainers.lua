-- Trainers.lua: a profession's trainers of your faction, grouped by the highest rank each teaches (P.Trainers).
local ns = _G.NaowhForever

local P = ns.Professions

local APPRENTICE = 0

local Trainers = {}
P.Trainers = Trainers

local function Highest(data)
    local best = {}
    for _, npc in ipairs(data.trainers) do best[npc] = APPRENTICE end
    for i, rank in ipairs(data.ranks) do
        if not (rank.item or rank.quest) then
            for _, npc in ipairs(rank.t and ns.RecipeFinder.Rows(rank.t, data) or data.trainers) do best[npc] = i end
        end
    end
    return best
end

function Trainers.Groups(data)
    local best, groups = Highest(data), {}
    for i = #data.ranks, APPRENTICE, -1 do
        local npcs = {}
        for npc, top in pairs(best) do
            if top == i then npcs[#npcs + 1] = npc end
        end
        npcs = ns.RecipeFinder.Nearest(npcs)
        if #npcs > 0 then groups[#groups + 1] = { rank = data.ranks[i], npcs = npcs } end
    end
    return groups
end
