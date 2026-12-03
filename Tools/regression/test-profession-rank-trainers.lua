-- Run with Lua 5.1 from the repository root: every profession rank in RecipeData has a trainer, book seller or
-- quest giver for each faction, so the rank banner never says "No teacher recorded for your faction." for a
-- rank the game lets that faction learn. Artisan Leatherworking listed only Hahrana Ironhide (Horde), and an
-- Alliance leatherworker at 200 had nowhere to go; Drakk Stonehand (Aerie Peak) teaches it for the Alliance.
local checks = 0
local function Check(ok, label) assert(ok, label); checks = checks + 1 end

_G.NaowhForever = {}
dofile("NaowhForever_Professions/Data/RecipeData.lua")
local D = _G.NaowhForever.RecipeData

local SIDES = { "A", "H" }

local function Rows(data, list)
    local rows = {}
    for i, entry in ipairs(list or {}) do
        rows[i] = type(entry) == "number" and data.trainers[entry] or entry
    end
    return rows
end

local function Serves(rows, side)
    for _, npc in ipairs(rows) do
        if npc[3] == "AH" or npc[3]:find(side, 1, true) then return true end
    end
    return false
end

for line, data in pairs(D) do
    for _, rank in ipairs(data.ranks or {}) do
        local rows
        if rank.item then
            rows = rank.vendors or {}
        elseif rank.quest then
            rows = rank.teachers or {}
        else
            rows = rank.t and Rows(data, rank.t) or data.trainers or {}
        end
        for _, side in ipairs(SIDES) do
            Check(Serves(rows, side), ("%s (%d) has a teacher for %s"):format(rank.name or rank.cap, line, side))
        end
    end
end

local lw = D[165]
local artisan = Rows(lw, lw.ranks[3].t)
local names = {}
for _, npc in ipairs(artisan) do names[npc[2]] = npc end
Check(names["Drakk Stonehand"] and names["Drakk Stonehand"][4] == 1425, "Drakk Stonehand, The Hinterlands")
Check(names["Hahrana Ironhide"] ~= nil, "Hahrana Ironhide still listed")

print(("test-profession-rank-trainers: %d checks passed"):format(checks))
