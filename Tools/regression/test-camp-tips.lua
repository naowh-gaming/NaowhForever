-- Run with Lua 5.1 from the repository root: Camp Tooltips. Off, they add no tooltip hook, and turned off again they
-- add no line. On, every object a camp item places lists what it gives at your level and the class buff that
-- overrides it. The amounts are checked at every level against the brackets in the spells' own descriptions.
-- An object that only shares a name, a secret GUID, a player and another tooltip get nothing. The game can leave an
-- object's ID out of its tooltip: then its name decides, only at a campfire and only while auras can be read.
local checks = 0
local function Check(ok, label) assert(ok, label); checks = checks + 1 end

local function Read(path)
    local f = assert(io.open(path, "rb"))
    local s = f:read("*a"):gsub("\r\n", "\n"); f:close()
    return s
end

local OBJECT, UNIT, MAX_LEVEL, LONG = 4, 2, 60, 42
local SECRET = "SECRET"
local NAMES = { [8075] = "Strength of Earth Totem", [1243] = "Power Word: Fortitude", [1459] = "Arcane Intellect",
    [14752] = "Divine Spirit", [20217] = "Blessing of Kings", [1126] = "Mark of the Wild", [19740] = "Blessing of Might",
    [24907] = "Moonkin Aura", [24932] = "Leader of the Pack", [19742] = "Blessing of Wisdom" }

local PLACED = { [1307230] = "Camp Tent", [1307395] = "Tanning Rack", [1307391] = "Sewing Machine",
    [1307392] = "Sharpening Wheel", [1307175] = "Anvil", [1307261] = "Master Forge", [1307244] = "First Aid Kit",
    [1307396] = "Toxin Study", [1307265] = "Plague Doctor's Laboratory", [1307251] = "Incense Candle",
    [1307248] = "Greenhouse", [1307239] = "Faction Banner", [1307393] = "Spinning Wheel", [1307255] = "Loom",
    [1307245] = "Fish Bowl", [1307247] = "Fishing Rack", [1307246] = "Fishing Hut", [1307234] = "Enchanted Lute",
    [1307223] = "Arcane Salvager", [1307176] = "Arcane Forge", [1307254] = "Lodestone", [1307386] = "Rock Garden",
    [1307264] = "Molten Foundry", [1307229] = "Camp Chair", [1307397] = "Trapper's Workbench",
    [1307243] = "Field Guide", [1307259] = "Mana Well", [1307242] = "Fermenter", [1307172] = "Alchemy Laboratory" }
for id, name in pairs(PLACED) do NAMES[id] = name end

local settings = { enabled = true }
local camp, combat, secretAuras = nil, false, false
local level, faction, named = MAX_LEVEL, "Alliance", true
local lines, shown, posts, hooks = {}, 0, {}, 0
local S = { Get = function(key) return settings[key] end, Set = function(key, v) settings[key] = v end }
local color = { r = 1, g = 1, b = 1 }
local ns = { L = function(s) return s end, THEME = { fg = color, muted = color }, AuraBuffs = { Settings = S } }
function ns.OnApply(fn) ns.Apply = fn end
local function NewTip(forbidden)
    return { IsForbidden = function() return forbidden end, AddLine = function(_, text, _, _, _, wrap)
        lines[#lines + 1] = text
        Check(wrap == true or #text < LONG, "a long line wraps: " .. text)
    end,
        Show = function() shown = shown + 1 end }
end
local tooltip = NewTip(false)
local boot, loginEvent
local env = setmetatable({
    _G = { NaowhForever = ns }, GameTooltip = tooltip,
    Enum = { TooltipDataType = { Unit = UNIT, Object = OBJECT } },
    TooltipDataProcessor = { AddTooltipPostCall = function(kind, fn) posts[kind] = fn; hooks = hooks + 1 end },
    issecretvalue = function(v) return v == SECRET end,
    strsplit = function(sep, text)
        local out = {}
        for part in (text .. sep):gmatch("(.-)" .. sep) do out[#out + 1] = part end
        return unpack(out)
    end,
    InCombatLockdown = function() return combat end,
    C_Secrets = { ShouldAurasBeSecret = function() return secretAuras end },
    C_UnitAuras = { GetPlayerAuraBySpellID = function(id)
        assert(not combat and not secretAuras, "auras are read only while they can be")
        return id == camp and {} or nil
    end },
    UnitLevel = function() return level end,
    UnitFactionGroup = function() return faction end,
    C_Spell = { GetSpellName = function(id) return named and assert(NAMES[id], id) or nil end },
    hooksecurefunc = function(t, key, fn)
        local was = t[key]
        t[key] = function(...) was(...); fn(...) end
    end,
    CreateFrame = function()
        boot = { RegisterEvent = function(_, event) loginEvent = event end, SetScript = function(self, _, fn) self.OnEvent = fn end }
        return boot
    end,
}, { __index = _G })
for _, path in ipairs({ "Data/Campfire.lua", "UI/CampTips.lua" }) do
    local chunk = assert(loadstring(Read("NaowhForever_Combat/AuraBuffs/" .. path), "@NaowhForever_Combat/AuraBuffs/" .. path))
    setfenv(chunk, env)
    chunk()
end

local features = { }
setfenv(assert(loadstring(Read("Core/Features.lua"))), setmetatable({ _G = { NaowhForever = features } },
    { __index = _G }))("NaowhForever", features)
Check(features.FEATURES.auraBuffs.campTips == false, "off by default")

boot.OnEvent(boot)
ns.Apply()
Check(hooks == 0 and loginEvent == "PLAYER_LOGIN", "off: no tooltip hook at login")
settings.enabled = false
S.Set("campTips", true)
Check(hooks == 0, "nor with Buff Reminders off")
S.Set("enabled", true)
Check(hooks == 2 and posts[OBJECT] and posts[UNIT], "on: an object hook and a unit hook")
S.Set("campTips", true)
ns.Apply()
Check(hooks == 2, "hooked once")

local function Show(kind, data, tip)
    lines, shown = {}, 0
    posts[kind](tip or tooltip, data)
    return table.concat(lines, "\n")
end
local function Object(id) return Show(OBJECT, { guid = "GameObject-0-1-0-12-" .. id .. "-0000000001" }) end
local function Creature(id, kind) return Show(UNIT, { guid = (kind or "Creature") .. "-0-1-0-12-" .. id .. "-0000000001" }) end

-- From the client's spell descriptions, build 1.60.1.71619: "below this level, this much", then the full amount.
local NONE = {}
local TRUTH = {
    { objects = { 651950, 612125, 612136 }, text = "+%d Strength", { 24, 6, 38, 11, 52, 20, full = 34 },
        blocked = "Strength of Earth Totem" },
    { objects = { 651953, 612091, 612110 }, text = "+%d Stamina",
        { 12, 3, 24, 8, 36, 21, 48, 34, 60, 45, full = 56 }, blocked = "Power Word: Fortitude" },
    { objects = { 651955, 612087 }, creatures = { 260078, 260105 }, text = "+%d Intellect",
        { 14, 2, 28, 6, 42, 12, 56, 18, full = 25 }, blocked = "Arcane Intellect" },
    { objects = { 612351, 612123, 612142 }, text = "+%d Spirit", { 40, 14, 50, 19, 60, 27, full = 32 },
        blocked = "Divine Spirit" },
    { objects = { 651954, 612090, 612092 }, text = "+%d%% all stats", { full = 8 }, blocked = "Blessing of Kings" },
    { objects = { 651952, 612143 }, text = "+%d Armor\n+%d all stats\n+%d all resistances",
        { 10, 28, 20, 71, 30, 114, 40, 163, 50, 211, 60, 260, full = 308 },
        { 10, false, 20, 2, 30, 4, 40, 7, 50, 9, 60, 12, full = 13 }, { 30, false, 40, 6, 50, 12, 60, 16, full = 22 },
        blocked = "Mark of the Wild" },
    { objects = { 651956, 573385, 654285, 612134 }, creatures = { 259224 }, text = "+%d melee Attack Power",
        { 12, 12, 22, 20, 32, 32, 42, 49, 52, 67, full = 90 }, blocked = "Blessing of Might" },
    { objects = { 612275, 612082, 612088 }, text = "+%d%% critical strike chance", { full = 2 },
        blocked = "Moonkin Aura or Leader of the Pack" },
    { objects = { 651948, 612120, 612139 }, text = "+%d Mana every 5 sec",
        { 24, 10, 34, 15, 44, 20, 54, 24, full = 29 }, blocked = "Blessing of Wisdom" },
}
local function At(brackets, at)
    for i = 1, #brackets, 2 do
        if at < brackets[i] then return brackets[i + 1] end
    end
    return brackets.full
end
local function Expected(truth, at)
    local out, i = {}, 0
    for line in truth.text:gmatch("[^\n]+") do
        i = i + 1
        local amount = At(truth[i], at)
        if amount then out[#out + 1] = line:format(amount) end
    end
    out[#out + 1] = "No effect while you have " .. truth.blocked .. "."
    return table.concat(out, "\n")
end
local seen = { [612350] = true, [612130] = true }
for _, truth in ipairs(TRUTH) do
    for at = 1, MAX_LEVEL do
        level = at
        local want = Expected(truth, at)
        for _, id in ipairs(truth.objects) do
            seen[id] = true
            local got = Object(id)
            Check(got == want and shown == 1, ("object %d at level %d: %s"):format(id, at, got))
        end
        for _, id in ipairs(truth.creatures or NONE) do
            Check(Creature(id) == want, ("creature %d at level %d"):format(id, at))
        end
    end
end
level = MAX_LEVEL
setmetatable(ns.AuraBuffs.CampData.OBJECTS, { __index = function(_, key)
    assert(key ~= SECRET, "a secret ID is never looked up")
end })

for _, id in ipairs({ 528996, 706458, 612122, 612140 }) do
    seen[id] = true
    Check(Object(id) == "Rested experience, up to 5% of a level", "a tent's rest has no class buff against it")
end
for id in pairs(ns.AuraBuffs.CampData.OBJECTS) do Check(seen[id], "object " .. id .. " is checked here") end
Check(Object(612130) == "+308 Armor\n+13 all stats\n+22 all resistances\nBetter disenchanting\n"
    .. "No effect while you have Mark of the Wild.", "the Arcane Salvager adds better disenchanting to the Lute's buff")

Check(Object(612350) == "+32 Spirit\nOnly works for the Horde.", "the Horde's banner says so to an Alliance player")
faction = "Horde"
Check(Object(612350) == "+32 Spirit\nNo effect while you have Divine Spirit.", "and is a plain banner to the Horde")
Check(Object(612351) == "+32 Spirit\nOnly works for the Alliance.", "whose players see the Alliance's marked")
faction = "Alliance"

Check(Show(OBJECT, { id = 651954 }) == Object(651954), "an object with no GUID goes by its ID")
Check(Object(147042) == "", "a plain Anvil in a town gets nothing")
Check(Creature(651954) == "" and Creature(259224, "Player") == "", "nor a creature or player with a matching number")
Check(Show(OBJECT, { guid = SECRET, id = SECRET }) == "" and Show(UNIT, { guid = SECRET }) == "", "nor a secret one")
Check(Show(OBJECT, {}) == "" and Show(OBJECT, nil) == "" and Show(UNIT, {}) == "", "nor a tooltip with no data")
Check(Show(OBJECT, { id = 651954 }, NewTip(false)) == "", "nor another tooltip")
env.GameTooltip = NewTip(true)
Check(Show(OBJECT, { id = 651954 }, env.GameTooltip) == "", "nor a forbidden one")
env.GameTooltip = tooltip

local NEARBY, SITTING, SITTING_CRAFT = 1283391, 1229739, 1289723
local function Named(name, data)
    data = data or {}
    data.lines = { { leftText = name } }
    return Show(OBJECT, data)
end
named = false
camp = NEARBY
Check(Named("First Aid Kit") == "", "no ID, and the client has no spell names yet: nothing")
named, camp = true, nil
Check(Named("First Aid Kit") == "" and Named("Anvil") == "", "no ID away from a campfire: nothing, so a town's Anvil is plain")
for _, aura in ipairs({ NEARBY, SITTING, SITTING_CRAFT }) do
    camp = aura
    Check(Named("First Aid Kit") == Object(651953), "no ID at a campfire: its name decides")
end
local SAME = { ["Camp Tent"] = 528996, ["Tanning Rack"] = 612122, ["Sewing Machine"] = 612140,
    ["Sharpening Wheel"] = 651950, Anvil = 612125, ["Master Forge"] = 612136, ["Toxin Study"] = 612091,
    ["Plague Doctor's Laboratory"] = 612110, ["Incense Candle"] = 651955, Greenhouse = 612087,
    ["Faction Banner"] = 612123, ["Spinning Wheel"] = 612123, Loom = 612142, ["Fish Bowl"] = 651954,
    ["Fishing Rack"] = 612090, ["Fishing Hut"] = 612092, ["Enchanted Lute"] = 651952, ["Arcane Salvager"] = 612130,
    ["Arcane Forge"] = 612143, Lodestone = 651956, ["Rock Garden"] = 654285, ["Molten Foundry"] = 612134,
    ["Camp Chair"] = 612275, Chair = 612275, ["Trapper's Workbench"] = 612082, ["Field Guide"] = 612088,
    ["Mana Well"] = 651948, Fermenter = 612120, ["Alchemy Laboratory"] = 612139 }
for name, id in pairs(SAME) do Check(Named(name) == Object(id) and shown == 1, name .. " by its name") end
for _, name in ipairs({ "Stuhl", "Silla", "Chaise", "Cadeira", "\208\161\209\130\209\131\208\187", "\236\157\152\236\158\144", "\230\164\133\229\173\144" }) do
    Check(Named(name) == Object(612275), name .. " is the Camp Chair")
end
for _, name in ipairs({ "Sanit\195\164tskasten", "\230\128\165\230\149\145\229\140\133" }) do Check(Named(name) == Object(651953), name .. " is the First Aid Kit") end
Check(Named("Fish Bowl", { guid = SECRET, id = SECRET }) == Object(651954), "a secret ID leaves it to the name")
Check(Named("Fish Bowl", { id = 0 }) == Object(651954), "so does an ID that is no camp object's")
Check(Named("Anvil", { guid = "GameObject-0-1-0-12-147042-0000000001" }) == "", "a town's Anvil by a campfire, by its GUID")
Check(Named("Mailbox") == "" and Named(SECRET) == "" and Named(nil) == "", "another object, a secret name or none: nothing")
Check(Show(OBJECT, { lines = {} }) == "" and Show(OBJECT, { lines = SECRET }) == "", "nor with no lines to read")
combat = true
Check(Named("Fish Bowl") == "" and Object(651954) ~= "", "in combat only an ID will do")
combat, secretAuras = false, true
Check(Named("Fish Bowl") == "", "and while auras are secret")
secretAuras, camp = false, nil

named = false
Check(Object(651954) == "+8% all stats", "a class buff the client has no name for yet is left out")
named = true

S.Set("campTips", false)
Check(Object(651954) == "" and Creature(259224) == "" and shown == 0, "turned off again: nothing")

-- Every language has each of the feature's strings, with the English one's placeholders in it.
local source = Read("NaowhForever_Combat/AuraBuffs/UI/CampTips.lua")
    .. Read("NaowhForever_Combat/AuraBuffs/Data/Campfire.lua"):match("D%.TIPS.*")
local strings = { "Camp Tooltips",
    "Hover an object at a campfire to see what it gives you and which class buff overrides it." }
for text in source:gmatch('ns%.L%("(.-)"%)') do strings[#strings + 1] = text end
Check(#strings == 19, "found the feature's strings: " .. #strings)
local cards = Read("NaowhForever_Combat/AuraBuffs/UI/CampfireCards.lua")
Check(cards:find(strings[1], 1, true) and cards:find(strings[2], 1, true), "the card's name and help are the ones checked")
for _, code in ipairs({ "deDE", "esES", "esMX", "frFR", "itIT", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }) do
    local language = setmetatable({ NaowhForever = { LOCALE = code } }, { __index = _G })
    setfenv(assert(loadstring(Read("NaowhForever_Locales/" .. code .. ".lua"), code)), language)()
    for _, text in ipairs(strings) do
        local translated = language.NaowhForeverTranslation[text]
        Check(translated and translated ~= "", code .. " has: " .. text)
        if text:find("%s", 1, true) then
            local _, want = text:gsub("%%s", "")
            local _, got = translated:gsub("%%s", "")
            Check(want == got and pcall(string.format, translated, "1", "2"), code .. " formats: " .. text)
            Check(select(2, text:gsub("%%%%", "")) == select(2, translated:gsub("%%%%", "")), code .. " percent: " .. text)
        end
    end
end

print("camp tips: " .. checks .. " checks passed")
