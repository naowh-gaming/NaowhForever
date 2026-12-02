-- Run with Lua 5.1 from the repository root: the Quest List on a client in another language. The shipped
-- quest and rare data is English; Names.lua gives a quest's title in the client's language from Discovery
-- Data's translation for it, else the game's quest cache, and a creature's or object's name from that
-- translation. Search finds either language; the rows, the quest giver and Find's places show the
-- client's. On an English client nothing changes.
local function Read(path)
    local f = assert(io.open(path, "rb"))
    local s = f:read("*a"):gsub("\r\n", "\n"); f:close()
    return s
end

local checks = 0
local function Check(ok, label) assert(ok, label); checks = checks + 1 end

local SACRED_FLAME, THE_HUNT, UNCACHED = 1, 2, 3
local cache = { [SACRED_FLAME] = "Die heilige Flamme" }

local function Lower(text)
    -- Core's ns.Lower: ASCII and Latin-1's capitals (A, O and U with umlauts and the like).
    return (text:lower():gsub("\195([\128-\158])", function(b)
        if b:byte() == 151 then return nil end
        return "\195" .. string.char(b:byte() + 32)
    end))
end

local function Env(ns, locale)
    return setmetatable({
        _G = { NaowhForever = ns },
        GetLocale = function() return locale end,
        GetTime = function() return 0 end,
        issecretvalue = function() return false end,
        wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
        UnitFactionGroup = function() return "Horde" end,
        UnitRace = function() return "Tauren", "Tauren", 6 end,
        UnitClass = function() return "Warrior", "WARRIOR", 1 end,
        UnitLevel = function() return 30 end,
        GetProfessions = function() end,
        C_SpellBook = { IsSpellKnown = function() return false end },
        C_Reputation = { GetFactionDataByID = function() end },
        C_QuestLog = {
            GetAllCompletedQuestIDs = function() return {} end,
            GetLogIndexForQuestID = function() end,
            GetNumQuestLogEntries = function() return 0 end,
            GetQuestIDForLogIndex = function() end,
            GetTitleForQuestID = function(id) return cache[id] end,
        },
    }, { __index = _G })
end

local function Run(path, ns, locale)
    local chunk = assert(loadstring(Read(path), path))
    setfenv(chunk, Env(ns, locale))
    chunk()
end

local function Quest(name, giver) return { name, 30, 25, 0, 0, 0, 1440, 40.0, 50.0, giver } end

local function Load(locale, translation)
    local stub = setmetatable({}, { __index = function() return function() end end })
    local ns = {
        L = function(text) return text end, Lower = Lower, THEME = {}, AccountSettings = function() return {} end,
        Completo = { C = { PERCENT = 100, ROUND_HALF = 0.5 }, CharKey = function() return "Me-Realm" end,
            Holidays = { Read = function() end, On = function() return false end } },
        Shared = { Places = dofile("Tools/regression/shared_places.lua"), Style = stub,
            CharacterData = function() return {} end },
    }
    ns.CompletoQuestData = {
        Zones = { { map = 1440, name = "Ashenvale", quests = { SACRED_FLAME, THE_HUNT, UNCACHED } } },
        Quests = { [SACRED_FLAME] = Quest("The Sacred Flame", "Islen Waterseer"),
            [THE_HUNT] = Quest("The Hunt Begins", "Grull Hawkwind"),
            [UNCACHED] = Quest("Kill Grundig Darkcloud", "Brave Moonhorn") },
        Repeatable = {}, Dungeon = {}, Requires = {}, Chains = {}, Events = {}, Holidays = {}, FaireSpots = {},
        HandIns = { [SACRED_FLAME] = { "Islen Waterseer", 1440, 50, 50 } }, Objectives = {},
        Localized = translation,
    }
    ns.CompletoRareData = {
        Zones = { { map = 1440, name = "Ashenvale", rares = { 3735 } } },
        Rares = { [3735] = { "Apothecary Falthis", 22, 22, 1, 0, 0, 1440, { 50, 50 }, {} } },
    }
    ns.CompletoSettings = { Get = function(k) return k == "enabled" end }
    Run("NaowhForever_Discovery/QuestList/Names.lua", ns, locale)
    Run("NaowhForever_Discovery/QuestList/Quests.lua", ns, locale)
    Run("NaowhForever_Discovery/QuestList/Rares.lua", ns, locale)
    Run("NaowhForever_Discovery/QuestList/Find.lua", ns, locale)
    return ns
end

local function Found(search, text)
    local ids = {}
    for _, entry in ipairs((search(Lower(text), math.huge))) do
        for _, id in ipairs(entry.ids) do ids[#ids + 1] = id end
    end
    table.sort(ids)
    return table.concat(ids, ",")
end

local function Hits(ns, text)
    local hits = {}
    ns.FindQuestsAndRares(Lower(text), function(kind, name, detail)
        hits[#hits + 1] = kind .. ":" .. name .. (detail and ("|" .. detail) or "")
    end)
    return table.concat(hits, " ; ")
end

-- English client: the data's names, the cache never asked.
local ns = Load("enUS")
local Q, R = ns.Completo.Quests, ns.Completo.Rares
Check(Q.Title(SACRED_FLAME) == "The Sacred Flame", "English: the data's title")
Check(Found(Q.Search, "die heilige") == "", "English: a German title finds nothing")
Check(Found(Q.Search, "sacred flame") == "1", "English: the English title")
Check(Q.Giver(SACRED_FLAME) == "Islen Waterseer", "English: the data's giver")
Check(R.Name(3735) == "Apothecary Falthis", "English: the data's rare")

-- German client, no translation shipped yet: titles the game has cached.
ns = Load("deDE")
Q, R = ns.Completo.Quests, ns.Completo.Rares
Check(Q.Title(SACRED_FLAME) == "Die heilige Flamme", "German: the cached title")
Check(Q.Title(UNCACHED) == "Kill Grundig Darkcloud", "German: not cached yet, the English title")
Check(R.Name(3735) == "Apothecary Falthis", "German without a translation: the rare keeps its English name")
Check(Found(Q.Search, "Die heilige Flamme") == "1", "German: the screenshot's search finds its quest")
Check(Found(Q.Search, "sacred") == "1", "German: the English title still finds it")
cache[UNCACHED] = "T\195\182tet Grundig D\195\188sterwolke"
Check(Found(Q.Search, "T\195\150TET") == "3", "a title cached later is found next time, umlauts any case")
Check(Hits(ns, "heilige") == "quest:Die heilige Flamme|Islen Waterseer", "Find: the quest, titled in German")
Check(Hits(ns, "islen") == "quest:Die heilige Flamme|Islen Waterseer ; npc:Islen Waterseer|Takes Die heilige Flamme",
    "Find: its hand-in NPC, with the German title")

-- German client with Discovery Data's translation.
cache[UNCACHED] = nil
ns = Load("deDE", {
    locale = "deDE",
    Quests = { [THE_HUNT] = "Die Jagd beginnt", [SACRED_FLAME] = "Die heilige Flamme (\195\156bersetzung)" },
    Names = { ["Islen Waterseer"] = "Islen Wasserseher", ["Apothecary Falthis"] = "Apotheker Falthis" },
})
Q, R = ns.Completo.Quests, ns.Completo.Rares
Check(Q.Title(THE_HUNT) == "Die Jagd beginnt", "translation: an uncached title")
Check(Q.Title(SACRED_FLAME) == "Die heilige Flamme (\195\156bersetzung)", "translation before the cache")
Check(Found(Q.Search, "jagd") == "2", "translation: searched")
Check(Q.Giver(SACRED_FLAME) == "Islen Wasserseher" and Q.Giver(THE_HUNT) == "Grull Hawkwind",
    "the giver in German where translated, else English")
Check(Found(Q.Search, "wasserseher") == "1" and Found(Q.Search, "waterseer") == "1", "a quest by its giver, either language")
Check(R.Name(3735) == "Apotheker Falthis", "a rare's name translated")
Check(Found(R.Search, "apotheker") == "3735" and Found(R.Search, "apothecary") == "3735", "a rare, either language")
Check(#Q.GiverQuests("Islen Wasserseher", 1440) == 1, "the game's German name finds the giver's quests")
Check(Hits(ns, "wasserseher"):find("npc:Islen Wasserseher|", 1, true) ~= nil, "Find: a place shown and found in German")

-- A translation for another language is not used.
ns = Load("frFR", { locale = "deDE", Quests = { [THE_HUNT] = "Die Jagd beginnt" }, Names = {} })
Check(ns.Completo.Quests.Title(THE_HUNT) == "The Hunt Begins", "another language's translation is ignored")

-- The shipped German file: only a German client takes it.
local GERMAN = "NaowhForever_DiscoveryData/Locales/deDE.lua"
ns = { CompletoQuestData = {} }
Run(GERMAN, ns, "enUS")
Check(ns.CompletoQuestData.Localized == nil, "the German file leaves an English client alone")
Run(GERMAN, ns, "deDE")
local shipped = ns.CompletoQuestData.Localized
Check(shipped and shipped.locale == "deDE", "the German file fills D.Localized on a German client")
Check(shipped.Quests[2] == "Klaue von Scharfkralle", "a shipped quest title")
Check(shipped.Names["Wanted Poster"] == "Steckbrief", "a shipped giver name")

print(("test-completo-localized-names: %d checks passed"):format(checks))
