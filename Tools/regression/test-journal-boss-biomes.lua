-- Run with Lua 5.1 from the repository root: the Journal's dungeons have their areas for Boss Biomes, every
-- room is one of its raid's, and a boss's biomes are its room's with its raid's.
local checks = 0
local function check(label, value) assert(value, label); checks = checks + 1 end

local dungeons = {}
local ns = { L = function(s) return s end, ZoneInfo = { Plain = function() return true end },
    Journal = { AddDungeon = function(key, dungeon) dungeon.key = key; dungeons[#dungeons + 1] = dungeon end } }
local env = setmetatable({ wipe = function(t) for k in pairs(t) do t[k] = nil end return t end }, { __index = _G })
env._G = { NaowhForever = ns }
local files = {}
for line in io.lines("NaowhForever_DungeonJournal/DungeonJournal.xml") do
    local file = line:match('file="(Data\\Dungeons\\[^"]+)"') or line:match('file="(Data\\Areas%.lua)"')
    if file then files[#files + 1] = "NaowhForever_DungeonJournal/" .. file:gsub("\\", "/") end
end
files[#files + 1] = "NaowhForever_QoL/Interface/BiomesData.lua"
files[#files + 1] = "NaowhForever_QoL/Interface/ZoneInfo/Biomes.lua"
dofile("Tools/regression/load_files.lua")(files, env)

local J, Z = ns.Journal, ns.ZoneInfo
local unplaced, placed = {}, 0
for npc in pairs(J.BossAreas) do unplaced[npc] = true end
check("the dungeons are read", #dungeons > 30)
for _, dungeon in ipairs(dungeons) do
    local area = ns.BiomeInstances[dungeon.instance]
    if area then placed = placed + 1 end
    for _, wing in ipairs(dungeon.wings) do
        for _, boss in ipairs(wing.bosses) do
            local room = boss.npc and J.BossAreas[boss.npc]
            if room then
                unplaced[boss.npc] = nil
                check(boss.name .. "'s room has biomes, and is in its raid", ns.BiomeAreas[room]
                    and ns.BiomeAreas[room][1] == area)
            end
        end
    end
end
check("their instances have areas", placed > 30)
check("every boss with a room is in the Journal", next(unplaced) == nil)

local CHILLHOWL, OLD_GLOOMLURKER, BARROW_DEEPS = 259867, 250070, 3052
local function Has(area, ...)
    local text = Z.AreaBiomeText(area)
    for _, name in ipairs({ ... }) do
        if not text:find(name, 1, true) then return false end
    end
    return true
end
check("a room's biomes", Has(J.BossAreas[CHILLHOWL], "Cavernous or Underground", "Snowy"))
check("joined with its raid's", Has(J.BossAreas[OLD_GLOOMLURKER], "Haunted", "Swamp", "Mountainous"))
check("an instance has its own", Has(ns.BiomeInstances[BARROW_DEEPS], "Cavernous or Underground")
    and not Has(ns.BiomeInstances[BARROW_DEEPS], "Snowy"))
check("an unknown area has none", Z.AreaBiomeText(nil) == "" and Z.AreaBiomeText(1e6) == "")

print("test-journal-boss-biomes: " .. checks .. " checks passed")
