-- Loads the Bags module's rule model (NaowhForever_Bags/Rules/Rule.lua) with the search language and checks: a rule's
-- text reads as conditions and writes back to the same rule; brackets it can't list stay text; a term it can't read
-- says why; a condition still missing its value is left out; the words for a rule; the ready-made rules; and what a
-- rule finds in your bags, how many fit each condition, and which go to a section checked first.
-- Run from the repo root: lua Tools/regression/test-bags-rule.lua
local checks = 0
local function Check(label, ok) assert(ok, label); checks = checks + 1 end

local CLASSES = { [0] = "Consumable", [2] = "Weapon", [4] = "Armor", [7] = "Trade Goods", [9] = "Recipe", [12] = "Quest" }
local KINDS = { ["0:1"] = "Potion", ["0:5"] = "Food & Drink", ["7:9"] = "Herb", ["7:7"] = "Metal & Stone", ["7:5"] = "Cloth",
    ["2:0"] = "One-Handed Axes" }
local slots = {}
local class = "MAGE"
local ns = { Shared = {}, L = function(s) return s end,
    Bags = { C = { SOUL_SHARD = 6265 }, Items = { SetNames = function() return { "Tank", "Heal" } end,
        Facts = function(bag, slot) return slots[bag][slot] end } } }
local env = setmetatable({
    _G = { NaowhForever = ns, ITEM_QUALITY3_DESC = "Rare", ITEM_QUALITY0_DESC = "Poor", ITEM_QUALITY1_DESC = "Common",
        ITEM_QUALITY2_DESC = "Uncommon", ITEM_QUALITY4_DESC = "Epic", ITEM_QUALITY5_DESC = "Legendary",
        INVTYPE_TRINKET = "Trinket", INVTYPE_HEAD = "Head" },
    UnitClass = function() return class, class end,
    C_Item = { GetItemClassInfo = function(id) return CLASSES[id] end,
        GetItemSubClassInfo = function(id, sub) return KINDS[id .. ":" .. sub] end },
    C_Container = { GetContainerNumSlots = function(bag) return #slots[bag] end },
    Enum = { ItemClass = { Consumable = 0, Container = 1, Weapon = 2, Armor = 4, Reagent = 5, Projectile = 6,
        Tradegoods = 7, Recipe = 9, Quiver = 11, Questitem = 12, Key = 13, Miscellaneous = 15 } },
}, { __index = _G })
for _, path in ipairs({ "Shared/Game/Search.lua", "NaowhForever_Bags/Rules/Rule.lua" }) do
    local chunk = assert(loadfile(path))
    setfenv(chunk, env)
    chunk()
end
local Rule = ns.Bags.Rule

for _, text in ipairs({
    'type="trade goods > herb"', "gear & boe", "junk | quest", "!(junk | quest)", "!soulbound", "ilvl>=40", "ilvl:20-40",
    "rare", "quality>=rare", "price>1g50s", "price:1g-2g", 'name:"copper bar" & !tip:"unique"', 'set="tank"', 'set:"tank"',
    'slot="trinket"', "id=118", '"food & drink"', "count<=5",
}) do
    local draft, problem = Rule.Read(text)
    Check(text .. " reads as a list", draft and not problem and #draft > 0)
    Check(text .. " writes back the same, got " .. Rule.Write(draft), Rule.Write(draft) == text)
end
Check("over a whole number is at least the next", Rule.Write(Rule.Read("ilvl>40")) == "ilvl>=41"
    and Rule.Write(Rule.Read("level<10")) == "level<=9" and Rule.Write(Rule.Read("quality>green")) == "quality>=rare")
local all, any, none = Rule.Read("gear boe"), Rule.Read("gear | boe"), Rule.Read("!(gear | boe)")
Check("all, any and none are told apart", all.match == "all" and any.match == "any" and none.match == "none"
    and #all == 2 and #any == 2 and #none == 2)
for _, text in ipairs({ "!ilvl>=40", "!quality>=rare", "!price>1g", "!count:5-10" }) do
    local one = Rule.Read(text)
    Check(text .. " is none of one", one and one.match == "none" and #one == 1 and Rule.Write(one) == text)
end
Check("no rule is an empty list", #Rule.Read("") == 0 and Rule.Write(Rule.Read("")) == "")
for _, text in ipairs({ "(gear boe) | quest", "gear & (boe | quest)", "!(gear boe)", "quality>legendary",
    "a b c d e f g", "ilvl<0" }) do
    local draft, problem = Rule.Read(text)
    Check(text .. " stays text", draft == nil and problem == nil)
end
local draft, problem = Rule.Read("gear & ivl>40")
Check("a term it can't read says which", draft == nil and problem == "ivl>40 isn't something a rule can look at.")
Check("a price without a coin says so", select(2, Rule.Read("price>50")):find("^price>50 needs a price") ~= nil)

local new = { match = "all", Rule.New("type"), { field = "ilvl", how = "between", value = 10 },
    { field = "flag", how = "is", value = "boe" } }
Check("conditions missing a value are left out", Rule.Write(new) == "soulbound" or Rule.Write(new) == "boe")
new[2].high = 5
Check("a range typed backwards still works", Rule.Write(new) == "ilvl:5-10 & boe")
new.match = "none"
Check("none of several", Rule.Write(new) == "!(ilvl:5-10 | boe)")
Check("none of one that is left out already is that one", Rule.Write({ match = "none", { field = "flag", how = "isnt",
    value = "boe" } }) == "boe")

local quote = { match = "all", { field = "any", how = "has", value = '"' }, { field = "flag", how = "is", value = "gear" } }
Check("only a quote mark is no value yet", Rule.Write(quote) == "gear")
quote[1].value = '"copper'
Check("a word beside one still counts", Rule.Write(quote) == "copper & gear")

local type = Rule.New("type")
type.value = "weapon"
Check("a type is picked from the list", Rule.Input(type) == "choice")
Rule.SetHow(type, "isnt")
Check("is and isn't keep the pick", type.value == "weapon")
Rule.SetHow(type, "has")
Check("contains is typed, so the pick goes", Rule.Input(type) == "text" and type.value == nil)
local range = { field = "count", how = "between", value = 1, high = 5 }
Rule.SetHow(range, "min")
Check("only between has two numbers", range.value == 1 and range.high == nil)

local heading, lines = Rule.Lines('type="trade goods > herb" & quality>=rare & price:50s-1g & !boe & set="tank"')
Check("a rule in words", heading:find("all of these") and lines[1] == "Type is Trade Goods > Herb"
    and lines[2] == "Quality is at least Rare" and lines[3] == "Vendor Price is between 50s and 1g"
    and lines[4] == "Item isn't Bind on Equip" and lines[5] == "Gear Set is Tank")
heading, lines = Rule.Lines("(gear | boe) & quest")
Check("one with brackets is shown as text the game prints", heading == "Takes items that fit this rule:"
    and lines[1] == "(gear || boe) & quest")
Check("no rule has no words", Rule.Lines("") == nil)

local values, order = Rule.Choices("type")
Check("types list the game's names, only those it knows", values["trade goods > herb"] == "Trade Goods > Herb"
    and values["weapon"] == "Weapon" and values["key"] == nil and order[1] == "weapon")
Check("gear sets are your own", Rule.Choices("set").tank == "Tank")
Check("a set you pick is that set alone", Rule.Write({ match = "all", { field = "set", how = "is", value = "tank" } }) == 'set="tank"'
    and Rule.Read("set:tank")[1].how == "has")
for _, example in ipairs(Rule.Examples()) do
    local read = Rule.Read(example.text)
    Check(example.name .. " can be shown as a list", read and #read > 0 and Rule.Write(read) == example.text)
end
Check("the ready-made rules start with the game's own names", Rule.Examples()[1].name == "Potion"
    and Rule.Examples()[1].text == 'type="consumable > potion"')

local upgrade = Rule.Read("!upgrade")
Check("not an upgrade is picked from the list", #upgrade == 1 and upgrade[1].field == "flag" and upgrade[1].how == "isnt"
    and upgrade[1].value == "upgrade" and Rule.Choices("flag").upgrade == "An Upgrade")
local sell
for _, example in ipairs(Rule.Examples()) do if example.name == "Soulbound, Not an Upgrade" then sell = example.text end end
local old = { gear = true, bound = true }
local function Takes(with)
    local f = {}
    for k, v in pairs(old) do f[k] = v end
    for k, v in pairs(with) do f[k] = v end
    return ns.Shared.Search.Matcher(sell)(f)
end
Check("the ready-made rule takes old soulbound gear", Takes({}))
for _, key in ipairs({ "upgrade", "set", "bis", "tool" }) do
    Check("but nothing you'd want to keep: " .. key, not Takes({ [key] = key == "set" and "tank" or true }))
end
Check("nor what isn't bound, or isn't gear", not Takes({ bound = false }) and not Takes({ gear = false }))

local function Shards()
    setfenv(assert(loadfile("NaowhForever_Bags/Rules/Rule.lua")), env)()
    for _, example in ipairs(ns.Bags.Rule.Examples()) do if example.name == "Soul Shards" then return example.text end end
end
Check("a mage isn't offered a rule for soul shards", Shards() == nil)
class = "WARLOCK"
local shards = Shards()
Check("a warlock is, and it takes them in any language", shards == "id=6265" and Rule.Write(Rule.Read(shards)) == shards
    and ns.Shared.Search.Matcher(shards)({ id = 6265, name = "seelensplitter" }) and not ns.Shared.Search.Matcher(shards)({ id = 2447 }))

local herb = { id = 2447, link = "h", name = "peacebloom", type = "trade goods", subtype = "herb", count = 5, category = "bits" }
local rose = { id = 2447, link = "h", name = "peacebloom", type = "trade goods", subtype = "herb", count = 3 }
local bar = { id = 2840, link = "b", name = "copper bar", type = "trade goods", subtype = "metal & stone", count = 9 }
local axe = { id = 1, link = "a", name = "axe", type = "weapon", subtype = "one-handed axes", gear = true, count = 1 }
slots = { [0] = { herb, rose }, [1] = { bar, axe } }
local asked
local store = { Ahead = function(f, id, at)
    asked = id .. at
    return f.id == 2840 and "c9" or nil
end }
local text = "type:trade"
local found = Rule.Try(text, Rule.Read(text), { 0, 1 }, store, "c1", 2)
Check("stacks of one item show once with their total", found.stacks == 3 and #found.items == 2
    and found.items[1].count == 8 and found.items[1].other == nil)
Check("what another section takes first is known", asked == "c12" and found.items[2].other == "c9" and found.ahead.c9 == 1
    and found.ahead[1] == "c9")
local draft2 = Rule.Read("type:trade & name:copper")
draft2[3] = Rule.New("quality")
found = Rule.Try(Rule.Write(draft2), draft2, { 0, 1 }, store, "c1", 1)
Check("each condition is counted alone, one with no value isn't", found.stacks == 1 and found.counts[1] == 3
    and found.counts[2] == 1 and found.counts[3] == nil)
Check("a typed capital still counts", Rule.Try("", { match = "all", { field = "any", how = "has", value = "Copper" },
    { field = "name", how = "has", value = "Bar" } }, { 1 }, store, "c1", 1).counts[1] == 1)
Check("the name of the section an item is in never counts", Rule.Try("bits", nil, { 0 }, store, "c1", 1).stacks == 0
    and herb.category == "bits")
Check("no rule finds nothing", Rule.Try("", Rule.Read(""), { 0, 1 }, store, "c1", 1).stacks == 0)

print(("PASS bags rule: %d checks"):format(checks))
