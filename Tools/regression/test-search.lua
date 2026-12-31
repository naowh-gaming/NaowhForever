-- Loads the item search language (Shared/Game/Search.lua) and checks names, types, quality words, flags, number
-- comparisons, section and set names, & and | and !, and that an empty search matches nothing to filter; brackets,
-- quotes, ranges, prices, a named field and tooltip text; a term it can't read matches nothing, even left out, and
-- says why; and a search written back out finds the same items.
-- Run from the repo root: lua Tools/regression/test-search.lua
local checks = 0
local function Check(label, ok) assert(ok, label); checks = checks + 1 end

local ns = { Shared = {} }
local tipReads = 0
local env = setmetatable({ _G = { NaowhForever = ns }, wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    C_TooltipInfo = { GetHyperlink = function(link)
    tipReads = tipReads + 1
    if link ~= "item:118" then return nil end
    return { lines = { { leftText = "Minor Healing Potion" }, { leftText = "Use: Restores 70 to 90 health." },
        { leftText = "Unique", rightText = "Rank 1" } } }
end } }, { __index = _G })
local chunk = assert(loadfile("Shared/Game/Search.lua"))
setfenv(chunk, env)
chunk()
local Search = ns.Shared.Search

local sword = { name = "copper shortsword", type = "weapon", subtype = "one-handed swords", slot = "one-hand",
    quality = 2, ilvl = 12, level = 7, boe = true, bound = false, gear = true, count = 1 }
local potion = { name = "minor healing potion", type = "consumable", subtype = "potion", quality = 1, level = 1,
    bound = false, count = 5 }
local grey = { name = "broken fang", type = "junk", quality = 0, junk = true, count = 3, category = "junk" }
local herb = { name = "peacebloom", type = "trade goods", category = "my herbs", set = "tank", locked = true }

local function M(text, item) return Search.Matcher(text)(item) end

Check("an empty search filters nothing", Search.Matcher("") == nil and Search.Matcher("   ") == nil)
Check("a word matches part of a name, any case", M("SHORT", sword) and not M("short", potion))
Check("or the item's type", M("consumable", potion) and not M("consumable", sword))
Check("quality words", M("green", sword) and M("uncommon", sword) and not M("epic", sword))
Check("flags", M("boe", sword) and M("junk", grey) and not M("junk", potion))
Check("number comparisons", M("ilvl>10", sword) and not M("ilvl>20", sword) and M("count>=5", potion))
Check("an item without the number never matches it", not M("ilvl>0", potion))
Check("spaces and & both mean and", M("copper sword", sword) and M("copper & boe", sword)
    and not M("copper & epic", sword))
Check("| means or", M("potion | fang", potion) and M("potion | fang", grey) and not M("potion | fang", sword))
Check("! leaves out", M("!junk", sword) and not M("!junk", grey) and M("weapon !epic", sword))
Check("section and set names, and the locked flag", M("herbs", herb) and M("tank", herb) and M("locked", herb)
    and not M("locked", potion))
local setHelm = { name = "iron helm", type = "armor", gear = true, set = "tank", category = "tank" }
Check("set finds what is in a gear set, whatever its section is called", M("set", setHelm) and M("sets", setHelm)
    and not M("gear & !set", setHelm) and not M("gear & !sets", setHelm) and M("gear & !set", sword))
Check("an edit box's escaped | still means or", M("junk || sword", grey) and M("junk || sword", sword)
    and not M("junk || sword", herb))
Check("the same text gives the same test", Search.Matcher("boe") == Search.Matcher(" BOE "))

Check("brackets group", M("(copper | broken) & (green | poor)", sword) and M("(copper | broken) & (green | poor)", grey)
    and not M("(copper | broken) & epic", sword) and M("!(junk | potion)", sword) and not M("!(junk | potion)", grey))
Check("a bracket still open while you type counts as closed", M("(copper | broken", sword) and M("!(junk", sword))
Check("quotes find a phrase, and a word that is otherwise a filter", M('"healing potion"', potion)
    and not M('"potion healing"', potion) and not M('"green"', sword)
    and M('"green"', { name = "green iron boots", quality = 1 }))
Check("a range takes both its ends", M("ilvl:10-12", sword) and M("ilvl=12-20", sword) and not M("ilvl:13-20", sword)
    and M("ilvl:20-10", sword))
Check("spaces round the sign are fine", M("ilvl > 10", sword) and M("ilvl : 10 - 12", sword))
local bar = { name = "gold bar", type = "trade goods", subtype = "metal & stone", quality = 1, price = 12050, count = 3,
    id = 3577 }
Check("a price reads gold, silver and copper", M("price>1g", bar) and M("price=1g20s50c", bar) and M("price>1g 20s", bar)
    and M("value:50s-2g", bar) and not M("price<1g", bar))
Check("an item no vendor buys has no price", not M("price<1g", { name = "key", price = 0 }) and not M("price<1g", sword))
Check("quality compares", M("quality>=uncommon", sword) and M("quality<rare", sword) and not M("quality>green", sword))
Check("type looks at the type and the kind inside it", M("type:trade", bar) and M('type="metal & stone"', bar)
    and M('type="trade goods > metal & stone"', bar) and not M('type="metal"', bar) and M("type:metal", bar)
    and not M('type="weapon > metal & stone"', bar))
Check("a named field looks nowhere else", M("name:gold", bar) and not M("name:trade", bar) and M('slot="one-hand"', sword)
    and not M("slot=hand", sword) and M("slot:hand", sword) and M("id=3577", bar))
Check("set= is one whole set name, set: a part of one", M('set="tank"', herb) and M("set=tank", { set = "heal\ntank" })
    and not M('set="tank"', { set = "tank pvp" }) and M("set:tank", { set = "tank pvp" }) and not M("set=tank", sword))
Check("a colon in a name is not a field", M("pattern:", { name = "pattern: red vest" }))
potion.link, potion.complete = "item:118", true
Check("tooltip text, from either side", M("tip:restores", potion) and M('tooltip:"rank 1"', potion)
    and not M("tip:mana", potion))
Check("read once for the same item, in another slot or window too", tipReads == 1
    and M("tip:unique", { link = potion.link, complete = true }) and tipReads == 1)
potion.link = "item:858"
Check("and again when the slot holds another", not M("tip:restores", potion) and tipReads == 2)
Search.TipsChanged()
Check("and again once the bags reopen", M("tip:minor", { link = "item:118", complete = true }) and tipReads == 3)
Check("an item with no link has no tooltip", not M("tip:restores", sword))

local function Problem(text)
    local _, wrong = Search.Parse(text)
    return wrong[1] and wrong[1].code, wrong[1] and wrong[1].text
end
local function Says(text, code, what)
    local c, t = Problem(text)
    return c == code and t == what
end
Check("a term it can't read says which and why", Says("boe ivl>40", "key", "ivl>40") and Says("ilvl>high", "number", "ilvl>high")
    and Says("ilvl>", "number", "ilvl>") and Says("price>50", "money", "price>50")
    and Says("quality>=shiny", "quality", "quality>=shiny") and Says("name:", "text", "name:")
    and Says("(boe", "bracket", "(") and Problem("boe & ilvl>40") == nil)
for _, text in ipairs({ "ivl>40", "!ivl>40", "boe | ivl>40", "!ilvl>", "price>50", "!price>50" }) do
    Check(text .. " matches nothing, even left out", not M(text, sword) and not M(text, bar))
end
Check("a search of signs alone filters nothing", Search.Matcher("!") == nil and Search.Matcher(" & | ") == nil
    and Search.Matcher("()") == nil and Search.Matcher('""') == nil)

potion.link = "item:118"
local all = { sword, potion, grey, herb, setHelm, bar }
for text, written in pairs({
    ["trade goods & herb"] = "trade & goods & herb",
    ["trade goods | green !boe"] = "(trade & goods) | (uncommon & !boe)",
    ["!(junk | potion) ilvl > 5"] = "!(junk | potion) & ilvl>5",
    ['name:"copper short" | slot=one-hand'] = 'name:"copper short" | slot="one-hand"',
    ["lvl:1-5 | price:50s-2g | quality>=blue"] = "level:1-5 | price:50s-2g | quality>=rare",
    ['"green" "a b" "x"'] = '"green" & "a b" & x',
    ["tip:restores soulbound"] = 'tip:"restores" & soulbound',
}) do
    local out = Search.Write((Search.Parse(text)))
    Check(text .. " is written " .. written .. ", got " .. out, out == written)
    Check("and written again it stays the same", Search.Write((Search.Parse(out))) == out)
    for _, item in ipairs(all) do Check("and finds the same items: " .. text, M(text, item) == M(out, item)) end
end
Search.Derive("look", function(item) return item.look end)
Check("upgrade is a word of its own", Search.Write((Search.Parse("gear !upgrade"))) == "gear & !upgrade"
    and M("upgrade", { upgrade = true }) and not M("upgrade", sword) and M("!upgrade", sword))
Check("a word worked out as it is asked", M("newlook", { look = "alt" }) and not M("newlook", sword) and M("!newlook", sword)
    and Search.Write((Search.Parse("newlook boe"))) == "newlook & boe")
Check("nothing is written as nothing", Search.Write(nil) == "")

print(("PASS search: %d checks"):format(checks))
