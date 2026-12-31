-- Loads the Bags module's categories (NaowhForever_Bags/Rules/Categories.lua) against stubbed settings and
-- checks: built-in sections in their first order; moving a section to the top, up, down and before another;
-- hiding a section sends its items to the next one that fits; your own sections by search rule come first,
-- and a pinned item beats every rule; renames, folds and Reset; a locked item's spot, cleared when it unlocks;
-- Separate Gear Sets: a section per set, shared pieces in Gear Sets, and another character's sets kept in the order.
-- The order rules are checked in stays when a section moves, and changes only when you change it.
-- Run from the repo root: lua Tools/regression/test-bags-categories.lua
local checks = 0
local function Check(label, ok) assert(ok, label); checks = checks + 1 end

local values, listeners, account = {}, {}, {}
local ns = {
    AccountSettings = function() return account end,
    L = function(s) return s end,
    UI = { ModuleSettings = function(_, defaults)
        local S = {}
        function S.Get(k) if values[k] == nil then return defaults[k] end return values[k] end
        function S.Raw(k) return values[k] end
        function S.DB() return values end
        function S.Set(k, v) values[k] = v for _, fn in ipairs(listeners) do fn(k, v) end end
        function S.OnChange(fn) listeners[#listeners + 1] = fn end
        return S
    end },
    FEATURES = { bags = { enabled = false, splitSets = false } },
    Shared = { Bags = {} },
}
local env = setmetatable({
    _G = { NaowhForever = ns },
    C_Item = {},
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    Enum = { ItemClass = { Consumable = 0, Container = 1, Weapon = 2, Armor = 4, Reagent = 5, Projectile = 6,
        Tradegoods = 7, Recipe = 9, Quiver = 11, Questitem = 12, Key = 13 } },
}, { __index = _G })
local function Load(path)
    local chunk = assert(loadfile(path))
    setfenv(chunk, env)
    chunk()
end
Load("Shared/Game/Search.lua")
Load("NaowhForever_Bags/Bags.lua")
Load("Shared/Game/Bags.lua")
Load("NaowhForever_Bags/Rules/Lock.lua")
Load("NaowhForever_Bags/Rules/Checks.lua")
Load("NaowhForever_Bags/Rules/Groups.lua")
ns.Bags.C = { SLOTS = {}, SOUL_SHARD = 6265 }
Load("NaowhForever_Bags/Rules/Splits.lua")
Load("NaowhForever_Bags/Rules/Categories.lua")
local Cat = ns.Bags.Categories

local function Ids()
    local out = {}
    for i, c in ipairs(Cat.Ordered()) do out[i] = c.id end
    return table.concat(out, ",")
end

local potion = { id = 118, classID = 0, name = "minor healing potion", type = "consumable" }
local herb = { id = 2447, classID = 7, name = "peacebloom", type = "trade goods", subtype = "herb" }
local shard = { id = 6265, classID = 15, name = "soul shard" }
local grey = { id = 4865, classID = 15, name = "ruined pelt", junk = true }
local sword = { id = 2488, classID = 2, name = "gladius", gear = true }

Check("built-in sections in their first order", Ids():find("^new,quest,sets,gear,tools,consumable,trade") ~= nil
    and Ids():find("other,junk$") ~= nil)
Check("items land by class, junk first", Cat.Of(potion) == "consumable" and Cat.Of(herb) == "trade"
    and Cat.Of(grey) == "junk" and Cat.Of(sword) == "gear")

Check("soul shards have a section of their own, after Ammo", Cat.Of(shard) == "soul"
    and Cat.Index("soul") == Cat.Index("ammo") + 1)
Cat.SetHidden("soul", true)
Check("and go where they went before with it hidden", Cat.Of(shard) == "other")
Cat.SetHidden("soul", false)
Cat.MoveTo("ammo", 1)
for i, id in ipairs(values.catOrder) do
    if id == "soul" then table.remove(values.catOrder, i) break end
end
listeners[1]("catOrder")
Check("an order saved before there was one keeps it after Ammo", Cat.Index("ammo") == 1 and Cat.Index("soul") == 2)
values.catOrder = nil
listeners[1]("catOrder")

Cat.MoveTo("other", 1)
Check("Other moves to the top", Ids():find("^other,new,") ~= nil and Cat.Index("other") == 1)
Cat.MoveBy("other", 1)
Check("and down one", Cat.Index("other") == 2)
Cat.MoveBy("other", -1)
Check("and back up", Cat.Index("other") == 1)
Cat.MoveTo("junk", Cat.Index("trade"))
Check("dropped onto another section, it takes that place", Cat.Index("junk") < Cat.Index("trade"))
Check("the order is saved", type(values.catOrder) == "table" and values.catOrder[1] == "other")

Cat.SetHidden("junk", true)
Check("a hidden section's items go to the next that fits", Cat.Of(grey) == "other" and Cat.Hidden("junk"))
Cat.SetHidden("junk", false)

local looted = { id = 118, classID = 0, name = "minor healing potion", type = "consumable", new = true }
Check("a new item lands in New", Cat.Of(looted) == "new")
Cat.SetHidden("new", true)
Check("and in its usual section with New hidden", Cat.Of(looted) == "consumable")
Cat.SetHidden("new", false)

local id = Cat.Add("Herbs", "trade goods & herb")
Check("your own section is added at the top", Cat.Index(id) == 1 and Cat.Name(id) == "Herbs" and Cat.IsCustom(id))
Check("and takes what its rule matches", Cat.Of(herb) == id and Cat.Of(potion) == "consumable")

Cat.Pin(potion.id, id)
Check("a pinned item beats every rule", Cat.Of(potion) == id and Cat.Pins(id) == 1)
Cat.ClearPins(id)
Check("pins clear", Cat.Of(potion) == "consumable")

Cat.Rename("trade", "Mats")
Check("a section can be renamed", Cat.Name("trade") == "Mats")
Cat.SetFolded("trade", true)
Check("and folded", Cat.Folded("trade"))

Cat.SetFolded(id, true)
Cat.SetBreak(id, true)
Cat.Remove(id)
Check("your own section can be deleted", Cat.Of(herb) == "trade" and not Cat.Exists(id))
local again = Cat.Add("Ores", "ore")
Check("a new section taking a deleted one's id starts unfolded, on no new row", again == id and not Cat.Folded(again)
    and not Cat.Breaks(again))
Cat.Remove(again)

local mats = Cat.Add("Mats", "trade goods")
local herbs = Cat.Add("Herbs", "herb")
Check("the newest section is checked first", Cat.Of(herb) == herbs and Cat.CheckAt(herbs) == 1 and Cat.CheckAt(mats) == 2)
Cat.MoveTo(mats, 1)
Check("moving a section above it doesn't change what either takes", Cat.Index(mats) < Cat.Index(herbs)
    and Cat.Of(herb) == herbs)
Cat.Reset()
Check("nor does Reset Sections", Cat.Of(herb) == herbs)
Cat.SetCheck(mats, 1)
Check("checking it first does", Cat.Of(herb) == mats and Cat.CheckAt(mats) == 1 and Cat.CheckAt(herbs) == 2)
Check("the section ahead of another is known, for the place asked about", Cat.Ahead(herb, herbs, 2) == mats
    and Cat.Ahead(herb, herbs, 1) == nil and Cat.Ahead(herb, mats, 1) == nil and Cat.Ahead(potion, herbs, 2) == nil)
Cat.Pin(herb.id, "trade")
Check("and so is a pin elsewhere", Cat.Ahead(herb, herbs, 1) == "trade")
Cat.Pin(herb.id, nil)
Cat.SetHidden(mats, true)
Check("a hidden section is ahead of nothing", Cat.Ahead(herb, herbs, 2) == nil and #Cat.CheckOthers(herbs) == 0)
Cat.SetHidden(mats, false)
local late = Cat.Add("Late", "peacebloom")
Check("a new section still starts first once the order is kept", Cat.CheckAt(late) == 1 and Cat.Of(herb) == late)
Cat.SetCheck(late, 3)
Check("and can be checked last", Cat.CheckAt(late) == 3 and Cat.Of(herb) == mats)
for _, gone in ipairs({ late, mats, herbs }) do Cat.Remove(gone) end
Check("a deleted section leaves the order", #values.catChecks == 0 and Cat.Of(herb) == "trade")
values.catChecks = nil
local below = Cat.Add("Below", "herb")
local above = Cat.Add("Above", "peacebloom")
Cat.SetHidden(above, true)
Cat.MoveTo(below, 1)
Cat.SetHidden(above, false)
Check("moving a section past a hidden one doesn't change what either takes", Cat.Index(below) < Cat.Index(above)
    and Cat.Of(herb) == above)
Cat.Remove(below)
Cat.Remove(above)
values.catChecks = nil

Cat.Reset()
Check("Reset puts the built-ins back", Cat.Name("trade") == "Trade Goods" and not Cat.Folded("trade")
    and Ids():find("^new,quest,") ~= nil)

ns.Bags.Lock.Set(118, true)
Cat.SetSpot(118, 3)
Check("a locked item keeps its spot", Cat.Spot(118) == 3)
ns.Bags.Lock.Set(118, false)
Check("unlocking it clears the spot", Cat.Spot(118) == nil)

local setNames = { "Tank", "Heal" }
ns.Bags.Items = { SetNames = function() return setNames end }
local function Sets(...)
    setNames = { ... }
    Cat.SetsChanged()
end
local helm = { id = 1, classID = 4, set = "tank", onlySet = "Tank" }
local ring = { id = 2, classID = 4, set = "tank heal", onlySet = false }
Cat.SetsChanged()
Check("without the option every set piece is in Gear Sets", Cat.Of(helm) == "sets" and Cat.Of(ring) == "sets"
    and not Ids():find("set:"))
ns.Bags.Settings.Set("splitSets", true)
Check("with it each set has a section before Gear Sets", Ids():find("quest,set:Tank,set:Heal,sets,gear") ~= nil)
Check("named after the set, and not one of your own", Cat.Name("set:Tank") == "Tank" and not Cat.IsCustom("set:Tank")
    and Cat.Exists("set:Tank"))
Check("a set's own piece goes there, a shared one to Gear Sets", Cat.Of(helm) == "set:Tank" and Cat.Of(ring) == "sets")
helm.new = true
Check("a new one waits in New", Cat.Of(helm) == "new")
helm.new = nil
Check("a drop in no set stays in Equipment", Cat.Of(sword) == "gear")
Cat.SetHidden("set:Tank", true)
Check("a hidden set's pieces go to Gear Sets", Cat.Of(helm) == "sets")
Cat.SetHidden("sets", true)
Check("and past it when that is hidden too", Cat.Of(helm) == "gear")
Cat.SetHidden("set:Tank", false)
Cat.SetHidden("sets", false)
Cat.Pin(potion.id, "set:Heal")
Check("an item can be pinned to a set", Cat.Of(potion) == "set:Heal")

Cat.MoveTo("set:Heal", 1)
Check("a set's section moves", Ids():find("^set:Heal,new,quest,set:Tank,sets") ~= nil)
Sets("Fury")
Check("another character sees only its own sets", Ids():find("^new,quest,set:Fury,sets") ~= nil
    and not Cat.Exists("set:Heal") and Cat.Of(potion) == "consumable")
Cat.MoveTo("junk", 1)
Sets("Tank", "Heal")
Check("and moving a section there keeps this one's order", Ids():find("set:Heal,new,quest,set:Tank,sets") ~= nil
    and Cat.Index("junk") == 1)
Sets("Fury")
Cat.MoveTo("new", 99)
Sets("Tank", "Heal")
Check("even when the section moved there was the one after a set", Cat.Index("set:Heal") == 2
    and Cat.Index("new") > Cat.Index("sets"))
Sets("Tank", "Heal", "Frost")
Check("a set made later joins them before Gear Sets", Ids():find("quest,set:Tank,set:Frost,sets") ~= nil)
Sets("Heal")
Check("a deleted set's section goes", not Ids():find("set:Tank"))
ns.Bags.Settings.Set("splitSets", false)
Cat.MoveTo("junk", 2)
ns.Bags.Settings.Set("splitSets", true)
Check("moving sections with the option off keeps the sets' places", Cat.Index("set:Heal") < Cat.Index("quest"))

print(("PASS bags categories: %d checks"):format(checks))
