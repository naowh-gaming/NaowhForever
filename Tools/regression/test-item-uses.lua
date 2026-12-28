-- Run with Lua 5.1 from the repository root: Item Uses (NaowhForever_QoL/Loot/ItemUses.lua), what an item in your
-- bags is still for on its tooltip, or that no quest or recipe we know of needs it.
local Load = dofile("Tools/regression/load_files.lua")

local checks = 0
local function check(label, value) assert(value, label); checks = checks + 1 end

local function Noop() end
local CONSUMABLE, WEAPON, TRADE, QUEST, MISC = 0, 2, 7, 12, 15
local settings = { enabled = true, itemUses = false, questItemInfo = false }
local listSettings, bisSettings = { enabled = false, unitTips = false }, { bisTooltip = false }
local on, done, complete, titles = {}, {}, {}, {}
local mine, listed, questState, repeatable, hidden, objectives = {}, {}, {}, {}, {}, {}
local store = { links = {}, starts = {} }
local classes, spells, known, bags, sets, quests, bis, books = {}, {}, {}, {}, {}, {}, {}, {}
local recipes, recipesOn, insights = {}, true, false
local characters = {}
local now, combat, updates, collected = 100, false, 0, 0
local hooks, tooltipHook, setHook, boot, card = 0, nil, nil, nil, nil
local secret = {}

local uses = { YOU = 1, ALT = 2, NEW = 3 }
function uses.Best(id)
    local r = recipes[id]
    if r then return r.count, r, r.rank, r.alt end
end
function uses.Name(r) return r.name end

local DATA = { Items = { [1] = { 900, 1, 1 } } }
local LISTS = { [1] = {} }
local ns = {
    QoLSettings = { Get = function(k) return settings[k] end, Set = Noop },
    THEME = { fg = { r = 1, g = 1, b = 1 }, muted = { r = 0.5, g = 0.5, b = 0.5 } },
    L = function(text) return text end,
    CompletoQuestData = DATA,
    Completo = {
        Settings = { Get = function(k) return listSettings[k] end },
        Quests = {
            Update = function() updates = updates + 1 end,
            Listed = function(q) return listed[q] ~= false end,
            Hidden = function(q) return hidden[q] == true end,
            Mine = function(q) return mine[q] ~= false end,
            State = function(q) return questState[q] or "open" end,
            Repeatable = function(q) return repeatable[q] == true end,
            Title = function(q) return listed[q] and "Listed " .. q or nil end,
        },
        Objectives = { Progress = function(list, place, item)
            local o = list[place]
            return o, item and o ~= nil and o.finished
        end },
    },
    QuestItems = { Store = function() return store end },
    Planning = { On = function(k) return k == "lootInsights" and insights end },
    Professions = { ReagentUses = uses, On = function() return recipesOn end },
    RecipeData = LISTS,
    Characters = { List = function() return characters end },
    Restock = { ReagentFor = function(id) return spells[id] end },
    BagSpace = { Tools = { [50] = true } },
    BiS = { Settings = { Get = function(k) return bisSettings[k] end } },
    OnBisLists = function(id) return bis[id] ~= nil end, IsBisItem = function(id) return bis[id] == 1 or nil end,
    LockboxSkills = { [60] = 1 }, WaylaidCrates = { [61] = {} }, WritRequests = { [62] = 1 },
    IsLibraryBook = function(id) return books[id] == true end,
    Shared = {
        Bags = { IsQuest = function(q, class) return (q and (q.isQuestItem or q.questID ~= nil)) or class == QUEST end },
        Settings = { Page = function(page)
            return { Card = function(_, spec) spec.page = page; card = spec end }
        end },
    },
}
local apply
function ns.OnApply(fn) apply = fn end

local env = setmetatable({
    NaowhForever = ns,
    CreateFrame = function()
        local f = {}
        function f.RegisterEvent() boot = f end
        function f.SetScript(_, _, fn) f.run = fn end
        return f
    end,
    issecretvalue = function(v) return v == secret end,
    InCombatLockdown = function() return combat end,
    GetTime = function() return now end,
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    hooksecurefunc = function(_, _, fn) setHook = fn end,
    Enum = { ItemClass = { Tradegoods = TRADE, Miscellaneous = MISC }, ItemMiscellaneousSubclass = { Reagent = 1 },
        TooltipDataType = { Item = 0 } },
    TooltipDataProcessor = { AddTooltipPostCall = function(_, fn) hooks = hooks + 1; tooltipHook = fn end },
    C_QuestLog = {
        IsOnQuest = function(q) return on[q] == true end,
        IsQuestFlaggedCompleted = function(q) return done[q] == true end,
        IsComplete = function(q) return complete[q] == true end,
        GetQuestObjectives = function(q) return objectives[q] end,
        GetTitleForQuestID = function(q) return titles[q] end,
    },
    C_Spell = { GetSpellName = function(id) return "Spell " .. id end },
    C_Item = {
        GetItemInfoInstant = function(id)
            local c = classes[id] or { TRADE, 0 }
            return id, nil, nil, nil, nil, c[1], c[2]
        end,
        GetItemSpell = function(id) return known[id] end,
    },
    C_Container = {
        GetContainerItemInfo = function(bag, slot) collected = collected + 1; return bags[bag .. ":" .. slot] end,
        GetContainerItemQuestInfo = function(_, slot) return quests[slot] or {} end,
        GetContainerItemEquipmentSetInfo = function(_, slot) return sets[slot] ~= nil, sets[slot] end,
    },
}, { __index = _G })
env._G = env
Load({ "NaowhForever_QoL/Loot/ItemUses.lua" }, env)

local tooltip = { lines = {} }
function tooltip.AddLine(self, text, r, g, b) self.lines[#self.lines + 1] = { text = text, r = r, g = g, b = b } end
function tooltip.IsForbidden(self) return self.forbidden end
function tooltip.GetProcessingTooltipInfo(self) return self.info end

local function Show(id, slot, getter, data)
    tooltip.lines = {}
    slot = slot or 1
    tooltip.info = { getterName = getter or "GetBagItem", getterArgs = { 0, slot } }
    if type(id) == "number" and not bags["0:" .. slot] then bags["0:" .. slot] = { itemID = id } end
    tooltipHook(tooltip, data or { id = id, lines = {} })
    local out = {}
    for i, line in ipairs(tooltip.lines) do out[i] = line.text end
    return table.concat(out, "|")
end

local function Reset()
    for _, t in ipairs({ on, done, complete, titles, mine, listed, questState, repeatable, hidden, objectives, classes, spells, known, bags,
        sets, quests, bis, books, recipes, characters, store.links, store.starts }) do env.wipe(t) end
    settings.questItemInfo, listSettings.enabled, listSettings.unitTips = false, false, false
    bisSettings.bisTooltip, insights, recipesOn, combat = false, false, true, false
    DATA.Items = { [1] = { 900, 1, 1 } }
    now = now + 10
end

local NOTHING = "No quest or recipe we know of needs this"
local LOG, OPEN, DONE, SHUT = " (in your log)", " (not in your log)", " (handed in)", " (not open to you)"

check("one toggle on the Loot page", card.page == "QoL/Loot & Items" and card.into == "lootTrade" and #card.rows == 1
    and card.rows[1].key == "itemUses" and card.rows[1].toggle)
boot.run()
apply()
setHook("itemUses")
check("off, it hooks no tooltip", hooks == 0)
settings.itemUses = true
setHook("lockboxSkill")
check("another setting does not hook it", hooks == 0)
setHook("itemUses")
apply()
boot.run()
check("on, it hooks the item tooltip once", hooks == 1)

check("a trade good nothing needs says so", Show(10) == NOTHING)
check("muted, not green", tooltip.lines[1].r == 0.5)
settings.itemUses = false
now = now + 10
check("off again, it adds nothing", Show(10) == "" and Show(11, 2) == "")
settings.itemUses = true

Reset()
combat = true
check("nothing in combat", Show(10) == "")
combat = false
check("nothing outside your bags", Show(10, 1, "GetHyperlink") == "")
tooltip.info = nil
tooltip.lines = {}
tooltipHook(tooltip, { id = 10, lines = {} })
check("nor on a tooltip with no source", #tooltip.lines == 0)
local reads = collected
check("nor for a secret item, which it never looks up", Show(secret) == "" and collected == reads)
tooltip.isShopping = true
check("nor on a comparison", Show(10) == "")
tooltip.isShopping = nil
tooltip.forbidden = true
check("nor on a forbidden tooltip", Show(10) == "")
tooltip.forbidden = nil
bags["0:3"] = { itemID = 99 }
check("nor when the slot holds something else", Show(10, 3) == "")

Reset()
DATA.Items[20] = { 100, 1, 1, 101, 1, 1, 102, 1, 1, 103, 1, 1, 104, 2, 1 }
for q = 100, 104 do titles[q] = "Q" .. q end
on[103], done[100] = true, true
check("quests in your log come first, then the ones you can take, and never the handed in ones",
    Show(20) == "Quest: Q103" .. LOG .. "|Quest: Q101" .. OPEN .. "|Quest: Q102" .. OPEN .. "|and 1 more")
check("the quest list is brought up to date first", updates > 0)
check("the one in your log is gold", tooltip.lines[1].g == 0.82)
now = now + 5
for q = 100, 104 do on[q], done[q] = nil, true end
check("every quest handed in: nothing needs it", Show(20) == NOTHING)

Reset()
DATA.Items[21] = { 110, 1, 1, 111, 1, 1, 112, 1, 1 }
for q = 110, 112 do listed[q] = true end
mine[110], questState[111], questState[112] = false, "closed", "skill"
check("another class's quest, a closed one and one for a profession you lack are no use", Show(21) == NOTHING)
now = now + 5
questState[112] = "low"
check("a quest above your level is", Show(21) == "Quest: Listed 112" .. OPEN)
now = now + 5
questState[111], questState[112] = "unavailable", "done"
done[112], repeatable[112] = true, true
check("and so is a repeatable one you have done", Show(21) == "Quest: Listed 112" .. OPEN)

Reset()
DATA.Items[26] = { 160, 1, 1, 161, 1, 1 }
listed[160], listed[161], titles[160] = false, false, "Gone"
check("a quest the Quest List leaves out as not in Forever is no use", Show(26) == NOTHING)
now = now + 5
on[160] = true
check("unless it is in your log after all", Show(26) == "Quest: Gone" .. LOG)
now = now + 5
on[160], done[160], classes[26] = nil, true, { QUEST, 0 }
check("or was handed in", Show(26) == "Quest: Gone" .. DONE)

Reset()
classes[22] = { QUEST, 0 }
check("a quest item with no known quest says so, and no more", Show(22) == "Quest item, but we don't know its quest")
now = now + 5
DATA.Items[22] = { 120, 1, 1, 121, 1, 1 }
done[120], listed[121], mine[121], titles[120] = true, true, false, "Old"
check("a quest item whose quests are done names them", Show(22) == "Quest: Old" .. DONE .. "|Quest: Listed 121" .. SHUT)
check("in grey", tooltip.lines[1].r == 0.5)

Reset()
quests[1] = { questID = 130 }
titles[130] = "Start"
check("an item that starts a quest names it", Show(23) == "Quest: Start" .. OPEN)
Reset()
store.links[24] = { [140] = "Learned" }
store.starts[24] = { 141, "Begun" }
check("so do the quests Quest Item Info learned", Show(24) == "Quest: Learned" .. OPEN .. "|Quest: Begun" .. OPEN)
now = now + 5
settings.questItemInfo = true
check("which it leaves to that feature's own lines while it is on", Show(24) == "")
Reset()
DATA.Items[25] = { 150, 1, 1 }
on[150], titles[150] = true, "Active"
listSettings.enabled, listSettings.unitTips = true, true
check("a quest the Quest List's tooltips already name is left out", Show(25) == "")
now = now + 5
objectives[150] = { { finished = true } }
check("until you have enough of the item, when they stop naming it", Show(25) == "Quest: Active" .. LOG)
now = now + 5
DATA.Items[25] = { 150, 1, 1, 151, 2, 1 }
mine[151] = false
check("whatever else needs it", Show(25) == "Quest: Active" .. LOG)
now = now + 5
objectives[150], hidden[150] = { { finished = false } }, true
check("or you hid the quest", Show(25) == "Quest: Active" .. LOG)
now = now + 5
hidden[150], DATA.Items[25], store.links[25] = nil, nil, { [150] = "Active" }
check("or only Quest Item Info knows it is for this item", Show(25) == "Quest: Active" .. LOG)
now = now + 5
local items = DATA.Items
DATA.Items = {}
check("or the quest data is missing", Show(25) == "Quest: Active" .. LOG)
DATA.Items = items
DATA.Items[25], store.links[25] = { 150, 1, 1 }, nil
now = now + 5
complete[150] = true
check("until it is ready to hand in, which they leave out", Show(25) == "Quest: Active" .. LOG)
now = now + 5
complete[150], listSettings.enabled = nil, false
check("or the Quest List is off", Show(25) == "Quest: Active" .. LOG)
now = now + 5
listSettings.enabled, listSettings.unitTips = true, false
check("or its tooltips are", Show(25) == "Quest: Active" .. LOG)
now = now + 5
on[150], listSettings.unitTips = nil, true
check("they never name one you have not taken", Show(25) == "Quest: Active" .. OPEN)
now = now + 5
store.links[25] = { [150] = "Active" }
check("a quest known from both places is named once", Show(25) == "Quest: Active" .. OPEN)

Reset()
recipes[30] = { count = 4, name = "Potion", rank = 1 }
check("a recipe you know", Show(30) == "You craft Potion with this")
now = now + 5
recipes[30] = { count = 4, name = "Potion", rank = 2, alt = "guid" }
check("one an alt knows", Show(30) == "An alt crafts Potion with this")
now = now + 5
characters[1], characters[2] = { guid = "other", name = "Bob" }, { guid = "guid", name = "Ann" }
check("by name when we know it", Show(30) == "Ann crafts Potion with this")
now = now + 5
recipes[30] = { count = 4, name = "Potion", rank = 3 }
check("or how many use it", Show(30) == "Used in 4 recipes: Potion")
now = now + 5
insights = true
check("which Loot Intelligence already says", Show(30) == "")
now = now + 5
recipesOn = false
check("but not while Professions is off", Show(30) == "Used in 4 recipes: Potion")
now = now + 5
recipes[30] = { count = 1, spell = 7, rank = 3 }
check("one recipe, by its spell when the item has no name yet", Show(30) == "Used in 1 recipe: Spell 7")

Reset()
spells[40], classes[40] = 8, { MISC, 1 }
check("a reagent for a spell you know", Show(40) == "Reagent for Spell 8")
now = now + 5
spells[40] = nil
check("another class's reagent gets no line", Show(40) == "")
check("a tool", Show(50, 2) == "Profession tool")
spells[49] = 8
check("a trade good a spell takes has a use", Show(49, 3) == "Reagent for Spell 8")
Reset()
classes[41], sets[1] = { WEAPON, 0 }, "Tank"
check("an item in a gear set", Show(41) == "Gear set: Tank")
now = now + 5
check("unless the game's own line names the set",
    Show(41, 1, nil, { id = 41, lines = { { leftText = secret }, {}, { leftText = "Equipment Sets: Tank" } } }) == "")
Reset()
classes[42], bis[42] = { WEAPON, 0 }, 1
check("an item on your BiS lists", Show(42) == "On your BiS list")
now = now + 5
bisSettings.bisTooltip = true
check("unless the BiS List says so", Show(42) == "")
now = now + 5
bisSettings.bisTooltip, insights = false, true
check("or Loot Intelligence does", Show(42) == "")
now = now + 5
bis[42] = 2
check("which only knows your main list", Show(42) == "On your BiS list")

Reset()
classes[43], classes[44], classes[45] = { WEAPON, 0 }, { CONSUMABLE, 0 }, { MISC, 0 }
check("gear with no known use gets no line", Show(43) == "")
check("nor does a consumable", Show(44, 2) == "")
check("junk does", Show(45, 3) == NOTHING)
known[46] = "Use"
check("an item you can use gets none", Show(46, 4) == "")
bags["0:5"] = { itemID = 47, hasLoot = true }
check("nor one you can open", Show(47, 5) == "")
check("nor a lockbox, a supply crate or a writ", Show(60, 6) == "" and Show(61, 7) == "" and Show(62, 8) == "")
books[48] = true
check("nor a library book", Show(48, 9) == "")

Reset()
DATA.Items = {}
check("without the quest data it never says nothing needs an item", Show(10) == "")
Reset()
LISTS[1] = nil
check("nor without the recipes", Show(10) == "")
LISTS[1] = {}
Reset()
ns.CompletoQuestData, ns.Professions, ns.BiS, ns.OnBisLists = nil, nil, nil, nil
store.links[24] = { [140] = "Learned" }
check("with Discovery, Professions and the BiS List gone, learned quests still show", Show(24) == "Quest: Learned" .. OPEN)
check("and nothing else is claimed", Show(10, 2) == "")
ns.CompletoQuestData, ns.Professions = DATA, { ReagentUses = uses, On = function() return true end }

Reset()
Show(10)
local before = collected
Show(10)
check("an open tooltip is not worked out again within a second", collected == before and #tooltip.lines == 1)
Show(10, 2)
check("another slot is", collected == before + 1)
bags["0:2"] = { itemID = 50 }
check("so is a new item in the same slot", Show(50, 2) == "Profession tool")
bags["0:2"] = { itemID = 10 }
Show(10, 2)
before = collected - 1
now = now + 1
Show(10, 2)
check("and so is the same one a second later", collected == before + 2)

local f = assert(io.open("Core/Features.lua", "rb"))
check("off by default", f:read("*a"):find("\n%s*itemUses = false,") ~= nil)
f:close()

print(("test-item-uses: %d checks passed"):format(checks))
