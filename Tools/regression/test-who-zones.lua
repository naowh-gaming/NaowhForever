-- Run with Lua 5.1 from the repository root: Who Zones adds a subzone's zone to /who results, in chat
-- and in the Who list. The subzone to zone lookup is made from area IDs through the client's own
-- area names, so a German client gets German names. The Russian text is transliterated to ASCII.
local checks = 0
local function check(label, value) assert(value, label); checks = checks + 1 end

local function Read(path)
    local f = assert(io.open(path, "rb"))
    local s = f:read("*a"):gsub("\r\n", "\n"); f:close()
    return s
end

local data = Read("NaowhForever_QoL/Interface/WhoZonesData.lua")
local source = Read("NaowhForever_QoL/Interface/WhoZones.lua")

local function Load(names, whoFormat, guildFormat)
    local values = { enabled = true, whoZones = true }
    local S = {}
    function S.Get(key) return values[key] end
    function S.Set(key, value) values[key] = value end
    local ns = {
        QoLSettings = S,
        L = function(s) return s end,
        Apply = function() end,
        Shared = { Settings = { Page = function() return { Card = function() end } end } },
    }
    function ns.OnApply(fn) local was = ns.Apply ns.Apply = function(...) was(...) fn(...) end end

    local filters, hooks, lookups = {}, {}, 0
    local env = setmetatable({
        NaowhForever = ns,
        WHO_LIST_FORMAT = whoFormat,
        WHO_LIST_GUILD_FORMAT = guildFormat,
        WHO_LIST_LEVEL_TOOLTIP = "Level %d",
        LFGWhoListButtonMixin = {},
        C_Map = { GetAreaInfo = function(id) lookups = lookups + 1 return names[id] end },
        CreateFrame = function()
            return { RegisterEvent = function() end, SetScript = function() end }
        end,
        hooksecurefunc = function(t, key, fn)
            if type(t) == "table" and t == ns.QoLSettings then return end
            hooks[key] = fn
        end,
        issecretvalue = function() return false end,
        ChatFrameUtil = {
            AddMessageEventFilter = function(event, fn) filters[event] = fn end,
            RemoveMessageEventFilter = function(event) filters[event] = nil end,
        },
        EventUtil = { ContinueOnAddOnLoaded = function(_, fn) fn() end },
    }, { __index = _G })
    env._G = env
    for _, chunk in ipairs({ assert(loadstring(data, "WhoZonesData")), assert(loadstring(source, "WhoZones")) }) do
        setfenv(chunk, env)
        chunk()
    end
    ns.Apply()

    local function Chat(msg)
        local _, out = filters.CHAT_MSG_SYSTEM(nil, "CHAT_MSG_SYSTEM", msg)
        return out
    end
    local function Row(area, shown, tooltip)
        local text = shown or area
        local button = { tooltip3 = tooltip, Variable = {
            GetText = function() return text end,
            SetText = function(_, t) text = t end,
            IsTruncated = function() return false end,
        } }
        hooks.InitButton(button, { info = { area = area, fullName = "Anna", level = 42 } })
        return text, button.tooltip3
    end
    return Chat, Row, function() return lookups end, ns
end

local REDRIDGE, LAKESHIRE, ELWYNN, GOLDSHIRE = 44, 69, 12, 87

local Chat, Row, Lookups, ns = Load({
    [REDRIDGE] = "Redridge Mountains", [LAKESHIRE] = "Lakeshire",
    [ELWYNN] = "Elwynn Forest", [GOLDSHIRE] = "Goldshire",
}, "|Hplayer:%s|h[%s]|h: Level %d %s %s - %s", "|Hplayer:%s|h[%s]|h: Level %d %s %s <%s> - %s")

check("the data maps Lakeshire to Redridge Mountains and Goldshire to Elwynn Forest",
    ns.WhoZones[LAKESHIRE] == REDRIDGE and ns.WhoZones[GOLDSHIRE] == ELWYNN)
check("no zone is listed as a subzone", ns.WhoZones[REDRIDGE] == nil and ns.WhoZones[ELWYNN] == nil)
local count, whole = 0, true
for sub, zone in pairs(ns.WhoZones) do
    count = count + 1
    whole = whole and sub % 1 == 0 and zone % 1 == 0 and ns.WhoZones[zone] == nil
end
check("every subzone maps to a zone that is not itself a subzone", whole)
check("the data lists hundreds of subzones", count > 500)
check("nothing is looked up before the first /who", Lookups() == 0)

check("an enUS who line in a subzone gets its zone",
    Chat("|Hplayer:Anna|h[Anna]|h: Level 42 Human Mage - Lakeshire")
        == "|Hplayer:Anna|h[Anna]|h: Level 42 Human Mage - Lakeshire (Redridge Mountains)")
local afterFirst = Lookups()
check("the lookup is built once, on the first /who", afterFirst > 0)
check("an enUS guild who line does too",
    Chat("|Hplayer:Bram|h[Bram]|h: Level 17 Dwarf Hunter <Red - Lakeshire> - Goldshire")
        == "|Hplayer:Bram|h[Bram]|h: Level 17 Dwarf Hunter <Red - Lakeshire> - Goldshire (Elwynn Forest)")
check("and the lookup is not built again", Lookups() == afterFirst)
check("a who line already in a zone is left alone",
    Chat("|Hplayer:Cara|h[Cara]|h: Level 20 Human Rogue - Redridge Mountains") == nil)
check("an area the data does not know is left alone",
    Chat("|Hplayer:Dain|h[Dain]|h: Level 60 Dwarf Priest - Molten Core") == nil)
check("a system line without a player link is left alone", Chat("You are now Away: AFK - Lakeshire") == nil)

check("the Who list row gets the zone after a subzone", Row("Lakeshire") == "Lakeshire (Redridge Mountains)")
check("a row already in a zone is left alone", Row("Elwynn Forest") == "Elwynn Forest")
check("a row whose tooltip Blizzard set for a truncated name gets the zone in it",
    select(2, Row("Lakeshire", nil, "Lakeshire")) == "Lakeshire (Redridge Mountains)")
check("a row showing the guild column is left alone", Row("Lakeshire", "Lakeshire Guard") == "Lakeshire Guard")
ns.QoLSettings.Set("whoZones", false)
check("off, the Who list row is left alone", Row("Lakeshire") == "Lakeshire")
ns.Apply()
check("off, the chat filter is gone", not pcall(Chat, "|Hplayer:Anna|h[Anna]|h: Level 42 Human Mage - Lakeshire"))

Chat = Load({
    [REDRIDGE] = "Rotkammgebirge", [LAKESHIRE] = "Seenhain", [ELWYNN] = "Wald von Elwynn", [GOLDSHIRE] = "Goldhain",
}, "|Hplayer:%s|h[%s]|h: Stufe %d %s %s - %s", "|Hplayer:%s|h[%s]|h: Stufe %d %s %s <%s> - %s")
check("a German client gets German names",
    Chat("|Hplayer:Anna|h[Anna]|h: Stufe 42 Mensch Magier - Seenhain")
        == "|Hplayer:Anna|h[Anna]|h: Stufe 42 Mensch Magier - Seenhain (Rotkammgebirge)")

Chat = Load({
    [REDRIDGE] = "Krasnogor'e", [LAKESHIRE] = "Ozernyy", [ELWYNN] = "Elvinnskiy les", [GOLDSHIRE] = "Ozernyy",
}, "|Hplayer:%1$s|h[%2$s]|h:  |3-6(%4$s), |3-6(%5$s) %3$d-go urovnya - %6$s",
    "|Hplayer:%1$s|h[%2$s]|h: |3-6(%4$s), |3-6(%5$s) %3$d-go urovnya <%6$s> - %7$s")
check("a name two zones share in this language is left alone",
    Chat("|Hplayer:Igor|h[Igor]|h:  |3-6(Chelovek), |3-6(Mag) 42-go urovnya - Ozernyy") == nil)

Chat = Load({ [REDRIDGE] = "Krasnogor'e", [LAKESHIRE] = "Ozernyy" },
    "|Hplayer:%1$s|h[%2$s]|h:  |3-6(%4$s), |3-6(%5$s) %3$d-go urovnya - %6$s",
    "|Hplayer:%1$s|h[%2$s]|h: |3-6(%4$s), |3-6(%5$s) %3$d-go urovnya <%6$s> - %7$s")
check("a ruRU who line, with positional specifiers, gets its zone",
    Chat("|Hplayer:Igor|h[Igor]|h:  |3-6(Chelovek), |3-6(Mag) 42-go urovnya - Ozernyy")
        == "|Hplayer:Igor|h[Igor]|h:  |3-6(Chelovek), |3-6(Mag) 42-go urovnya - Ozernyy (Krasnogor'e)")
check("a ruRU guild who line does too",
    Chat("|Hplayer:Oleg|h[Oleg]|h: |3-6(Dvorf), |3-6(Okhotnik) 17-go urovnya <Strelki> - Ozernyy")
        == "|Hplayer:Oleg|h[Oleg]|h: |3-6(Dvorf), |3-6(Okhotnik) 17-go urovnya <Strelki> - Ozernyy (Krasnogor'e)")

print(("who zones: %d checks passed"):format(checks))
