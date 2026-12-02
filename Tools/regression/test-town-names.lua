-- Run with Lua 5.1 from the repository root: town NPCs in the player's language. Every town NPC
-- carries its NPC ID, which the generated NaowhForever_Locales/Towns files translate by; ns.TownName
-- and ns.TownTitle show the translation, else the English through ns.L.
local function Read(path)
    local f = assert(io.open(path, "rb"))
    local s = f:read("*a"):gsub("\r\n", "\n"); f:close()
    return s
end

local checks = 0
local function Check(ok, label) assert(ok, label); checks = checks + 1 end

local function Towns(locale, file)
    local ns = { L = dofile("Tools/regression/locale_stub.lua").L, LOCALE = locale }
    local env = { _G = { NaowhForever = ns }, NaowhForever = ns }
    if file then
        local names = assert(loadstring(Read("NaowhForever_Locales/Towns/" .. file .. ".lua")))
        setfenv(names, env)
        names()
    end
    local chunk = assert(loadstring(Read("Shared/Game/Towns.lua")))
    setfenv(chunk, env)
    chunk()
    return ns
end

local ns = Towns()
for map, list in pairs(ns.TownNPCs) do
    for _, npc in ipairs(list) do
        Check(type(npc[8]) == "number" or npc[3] == "flight" and npc[5] == "Flight Master",
            "a town NPC with no NPC ID: " .. npc[4] .. " on " .. map)
    end
end

local pala, spirit = nil, { 0, 0, "spirit", "Spirit Healer", "Graveyard", nil, "AH" }
for _, npc in ipairs(ns.TownNPCs[1456]) do
    if npc[8] == 6746 then pala = npc end
end
Check(pala ~= nil, "Innkeeper Pala stands in Thunder Bluff")
Check(ns.TownName(pala) == "Innkeeper Pala" and ns.TownTitle(pala) == "Innkeeper", "in English, her own name and title")
Check(ns.TownName(spirit) == "Spirit Healer", "a row with no ID shows its English name")

ns = Towns("deDE", "deDE")
Check(ns.TownName(pala) == "Gastwirtin Pala" and ns.TownTitle(pala) == "Gastwirtin", "in German, Wowhead's German")
Check(ns.TownName(spirit) == ns.L("Spirit Healer"), "a row with no ID goes through ns.L")
Check(Towns("frFR", "deDE").TownNames == nil, "the German file does nothing in French")

print(("test-town-names: %d checks passed"):format(checks))
