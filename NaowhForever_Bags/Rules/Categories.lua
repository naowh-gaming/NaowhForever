-- Categories.lua: which built-in category an item lands in, and the order the categories are shown in.
local ns = _G.NaowhForever

local B = ns.Bags
local Class = Enum.ItemClass

local CATEGORIES = {
    { id = "new", name = ns.L("New") },
    { id = "quest", name = ns.L("Quest") },
    { id = "gear", name = ns.L("Equipment") },
    { id = "consumable", name = ns.L("Consumables") },
    { id = "trade", name = ns.L("Trade Goods") },
    { id = "recipe", name = ns.L("Recipes") },
    { id = "ammo", name = ns.L("Ammo") },
    { id = "container", name = ns.L("Bags") },
    { id = "key", name = ns.L("Keys") },
    { id = "other", name = ns.L("Other") },
    { id = "junk", name = ns.L("Junk") },
}
local BY_CLASS = {
    [Class.Weapon] = "gear", [Class.Armor] = "gear", [Class.Consumable] = "consumable",
    [Class.Tradegoods] = "trade", [Class.Reagent] = "trade", [Class.Recipe] = "recipe",
    [Class.Projectile] = "ammo", [Class.Quiver] = "container", [Class.Container] = "container",
    [Class.Questitem] = "quest", [Class.Key] = "key",
}

local Categories = { LIST = CATEGORIES }
B.Categories = Categories

function Categories.Of(f)
    if f.new then return "new" end
    if f.junk then return "junk" end
    if f.quest then return "quest" end
    return BY_CLASS[f.classID] or "other"
end
