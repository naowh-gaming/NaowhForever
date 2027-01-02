-- Loads the Bags module's By Type rules (NaowhForever_Bags/Rules) and section sharing on stub settings and checks the
-- bank's own By Type sections, which it has while Separate From Your Bags is on: with the switch off both windows use one
-- set and nothing more is saved; on, the bank starts with a copy of your bags' sections, pins, groups, splits and order;
-- from then on a change in one window never reaches the other; the bank's are kept while the switch is off and come back
-- with it; a profile that had the switch on already gets its copy once; a locked item's spot goes from both when it
-- unlocks; gear sets reach both; a section can be sent from one window to the other as a code; and a bank question
-- answered after a change to a profile without the bank's own sections changes the ones both windows show.
-- Run from the repo root: lua Tools/regression/test-bags-bank-types.lua
strmatch = string.match
dofile("Libs/LibStub/LibStub.lua")
dofile("Libs/LibDeflate/LibDeflate.lua")
dofile("Libs/LibSerialize/LibSerialize.lua")
local checks = 0
local function Check(label, ok) assert(ok, label); checks = checks + 1 end

local function Copy(t)
    local out = {}
    for k, v in pairs(t) do out[k] = type(v) == "table" and Copy(v) or v end
    return out
end

local values, listeners, account, sets, changed = {}, {}, {}, {}, {}
local ns = {
    L = function(s) return s end,
    AccountSettings = function() return account end,
    PlainText = dofile("Tools/regression/plain_text.lua")(),
    FEATURES = { bags = { bankView = false, splitSets = false } },
    UI = { ModuleSettings = function(_, defaults)
        local S = {}
        function S.Get(k) if values[k] == nil then return defaults[k] end return values[k] end
        function S.Raw(k) return values[k] end
        function S.DB() return values end
        function S.Set(k, v)
            values[k], changed[#changed + 1] = v, k
            for _, fn in ipairs(listeners) do fn(k, v) end
        end
        function S.OnChange(fn) listeners[#listeners + 1] = fn end
        return S
    end },
    Shared = { Bags = {}, Style = {}, Parts = {} },
}
local env = setmetatable({
    _G = { NaowhForever = ns },
    CopyTable = Copy,
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end,
    GetLocale = function() return "enUS" end,
    C_Container = {},
    C_Item = { GetItemClassInfo = function() end, GetItemSubClassInfo = function() end },
    Enum = { BagIndex = setmetatable({}, { __index = function() return 0 end }),
        ItemClass = { Consumable = 0, Container = 1, Weapon = 2, Armor = 4, Reagent = 5, Projectile = 6,
            Tradegoods = 7, Recipe = 9, Quiver = 11, Questitem = 12, Key = 13, Miscellaneous = 15 } },
}, { __index = _G })
for _, path in ipairs({ "Shared/Encode", "Shared/Decode", "Shared/Game/Search", "NaowhForever_Bags/Bags",
    "NaowhForever_Bags/Constants", "Shared/Game/Bags", "NaowhForever_Bags/Rules/Lock", "NaowhForever_Bags/Rules/Checks",
    "NaowhForever_Bags/Rules/Groups", "NaowhForever_Bags/Rules/Splits", "NaowhForever_Bags/Rules/Categories",
    "NaowhForever_Bags/Rules/Sections", "NaowhForever_Bags/Rules/Rule", "NaowhForever_Bags/UI/Share" }) do
    setfenv(assert(loadfile(path .. ".lua")), env)()
end
local B = ns.Bags
B.Items = { SetNames = function() return sets end }
local S, Cat = B.Settings, B.Categories

local function Names(types)
    local out = {}
    for _, cat in ipairs(types.Ordered()) do
        if types.IsCustom(cat.id) then out[#out + 1] = types.Name(cat.id) end
    end
    return table.concat(out, ",")
end
local function First(types) return types.Ordered()[1].id end

local herb = { id = 2447, classID = 7, name = "peacebloom", type = "trade goods", subtype = "herb" }
local bar = { id = 2840, classID = 7, name = "copper bar", type = "trade goods", subtype = "metal & stone" }
local potion = { id = 118, classID = 0, name = "minor healing potion", type = "consumable" }

local herbs = Cat.Add("Herbs", "type:herb")
local mine = Cat.Add("Mine", "")
Cat.Pin(bar.id, mine)
Cat.NewGroup("Mats", herbs)
Cat.Splits.Set("trade", "quality")
Cat.SetFolded("junk", true)
Cat.MoveTo("quest", 1)
Check("with the switch off the bank shows your bags' sections", Cat.For("bank") == Cat and Cat.For("bags") == Cat
    and Cat.For(nil) == Cat)
Check("and nothing is saved for it", values.catBank == nil)
B.SplitTypes()
Check("not even at login", values.catBank == nil)

changed = {}
S.Set("bankView", true)
local Bank = Cat.For("bank")
Check("switched on, the bank has its own and your bags keep theirs", Bank ~= Cat and Cat.For("bags") == Cat)
Check("they start the same: sections, order, pins and rules", Names(Bank) == Names(Cat) and First(Bank) == "quest"
    and Bank.Of(bar) == mine and Bank.Of(herb) == herbs)
Check("groups, splits and folds too", Bank.Groups.Name(Bank.Groups.Of(herbs)) == "Mats"
    and Bank.Splits.Of("trade") == "quality" and Bank.Folded("junk"))
Check("with one change told", #changed == 1)

local raid = Bank.Add("Raid Supplies", "type:consumable")
Check("a section made in the bank is only in the bank", Names(Bank):find("Raid Supplies", 1, true)
    and not Names(Cat):find("Raid Supplies", 1, true) and Bank.Of(potion) == raid and Cat.Of(potion) == "consumable")
local food = Cat.Add("Food", "name:potion")
Check("and one made in your bags only there, even under the same id", Cat.Of(potion) == food and food == raid
    and Bank.Name(raid) == "Raid Supplies" and not Names(Bank):find("Food", 1, true))
changed = {}
Bank.Rename(herbs, "Flowers")
Bank.SetRule(herbs, "name:bloom")
Bank.Pin(bar.id, nil)
Bank.SetHidden("trade", true)
Bank.SetFolded("junk", false)
Bank.SetBreak("gear", true)
Bank.Splits.Set("trade", nil)
Bank.Groups.Rename(Bank.Groups.Of(herbs), "Garden")
Bank.MoveTo("junk", 1)
Bank.SetCheck(raid, 2)
for _, key in ipairs(changed) do Check("every change in the bank is saved as the bank's: " .. key, key == "catBank") end
Check("your bags keep their names, rules and pins", Cat.Name(herbs) == "Herbs" and Cat.Rule(herbs) == "type:herb"
    and Cat.PinOf(bar.id) == mine)
Check("what they hide, fold and break", not Cat.Hidden("trade") and Cat.Folded("junk") and not Cat.Breaks("gear"))
Check("their splits, groups, order and checks", Cat.Splits.Of("trade") == "quality"
    and Cat.Groups.Name(Cat.Groups.Of(herbs)) == "Mats" and Cat.Ordered()[1].id ~= "junk" and Cat.CheckAt(food) == 1)
Check("and the bank has all of it", Bank.Name(herbs) == "Flowers" and Bank.Of(bar) == "other" and First(Bank) == "junk"
    and Bank.Breaks("gear") and Bank.Splits.Of("trade") == nil and Bank.CheckAt(raid) == 2
    and Bank.Groups.Name(Bank.Groups.Of(herbs)) == "Garden")
Cat.SetGroup(herbs, nil)
Cat.Remove(mine)
Check("a group or section gone from your bags stays in the bank", #Cat.Groups.List() == 0 and not Cat.Exists(mine)
    and #Bank.Groups.List() == 1 and Bank.Exists(mine))

sets = { "Tank" }
S.Set("splitSets", true)
Check("Separate Gear Sets reaches both", Cat.Index("set:Tank") and Bank.Index("set:Tank"))
sets = { "Tank", "Healer" }
Cat.SetsChanged()
Check("and so does a new set", Cat.Index("set:Healer") and Bank.Index("set:Healer"))
S.Set("splitSets", false)

B.Lock.Pin(herb.id, true)
Cat.SetSpot(herb.id, 2)
Bank.SetSpot(herb.id, 5)
Check("a locked item has its own spot in each", Cat.Spot(herb.id) == 2 and Bank.Spot(herb.id) == 5)
B.Lock.Pin(herb.id, false)
Check("and loses both when it unlocks", Cat.Spot(herb.id) == nil and Bank.Spot(herb.id) == nil)

local before = Names(Bank)
S.Set("bankView", false)
Check("switched off, the bank follows your bags again", Cat.For("bank") == Cat)
Cat.Add("Later", "junk")
B.Lock.Pin(herb.id, true)
B.Lock.Pin(herb.id, false)
S.Set("bankView", true)
Check("and on again it has its own back, as you left them", Names(Cat.For("bank")) == before)

local code = B.Share.Code(Cat, { food })
local missing = B.Share.Missing(Bank, B.Share.Read(code))
B.Share.Add(Bank, missing)
Check("a section can be sent from one to the other", #missing == 1 and Names(Bank):find("Food", 1, true))

local bagNames = Names(Cat)
Bank.Reset()
Check("Reset puts back only the bank's", First(Bank) ~= "junk" and not Bank.Hidden("trade") and Cat.Folded("junk")
    and Names(Cat) == bagNames)

values = { bankView = true, catCustom = { { id = "c1", name = "Old", rule = "junk" } }, catHidden = { new = true } }
Cat.SetsChanged()
Check("before its copy is made the bank still shows your bags'", Cat.For("bank") == Cat)
B.SplitTypes()
Bank = Cat.For("bank")
Check("a profile that had the switch on already gets its copy", Bank ~= Cat and Names(Bank) == "Old" and Bank.Hidden("new"))
Bank.Remove("c1")
B.SplitTypes()
Check("once", Names(Bank) == "" and Names(Cat) == "Old")
values = { bankView = true, catBank = "broken" }
Cat.SetsChanged()
Check("a broken copy is never read", Cat.For("bank") == Cat)
B.SplitTypes()
Check("and is made again", type(values.catBank) == "table" and Cat.For("bank") ~= Cat)

values = {}
Cat.SetsChanged()
changed = {}
local cloth = Bank.Add("Cloth", "type:cloth")
Bank.Rename(cloth, "Linen")
Bank.NewGroup("Mats", cloth)
Bank.Splits.Set("trade", "quality")
Check("without its own, an answer meant for the bank reaches the set both show", Cat.For("bank") == Cat
    and Cat.Name(cloth) == "Linen" and Cat.Groups.Name(Cat.Groups.Of(cloth)) == "Mats"
    and Cat.Splits.Of("trade") == "quality" and values.catBank == nil)
for _, key in ipairs(changed) do Check("and is told as your bags': " .. key, key ~= "catBank") end
Bank.Remove(cloth)
Bank.Reset()
Check("Delete and Reset too", not Cat.Exists(cloth) and #Cat.Groups.List() == 0 and Cat.Splits.Of("trade") == nil)

print(("PASS bags bank types: %d checks"):format(checks))
