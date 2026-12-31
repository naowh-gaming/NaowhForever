-- Loads the Bags settings page (NaowhForever_Bags/UI/SettingsPage.lua) on the real settings pages and categories, and
-- checks Show New Section: on until you turn it off; off, a new item goes to its usual section; it is the same switch
-- as Hide on the New title; it counts as changed; and putting it back leaves your other hidden sections alone.
-- Run from the repo root: lua Tools/regression/test-bags-new-section.lua
local checks = 0
local function Check(label, ok) assert(ok, label); checks = checks + 1 end

local values, listeners, told = { enabled = true }, {}, {}
local ns = {
    L = function(s) return s end,
    AccountSettings = function() return {} end,
    UI = { ModuleSettings = function(_, defaults)
        local S = {}
        function S.Get(k) if values[k] == nil then return defaults[k] end return values[k] end
        function S.Raw(k) return values[k] end
        function S.Default(k) return defaults[k] end
        function S.DB() return values end
        function S.Set(k, v)
            values[k], told[#told + 1] = v, k
            for _, fn in ipairs(listeners) do fn(k, v) end
        end
        function S.OnChange(fn) listeners[#listeners + 1] = fn end
        return S
    end },
    FEATURES = { bags = { enabled = false, splitSets = false } },
    Shared = { Bags = {}, Style = { ALPHA_RANGE = { 0, 100, 1 }, PERCENT_SCALE = 0.01 }, Parts = {} },
}
local env = setmetatable({
    _G = { NaowhForever = ns },
    C_Item = {},
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    Enum = { ItemClass = { Consumable = 0, Container = 1, Weapon = 2, Armor = 4, Reagent = 5, Projectile = 6,
        Tradegoods = 7, Recipe = 9, Quiver = 11, Questitem = 12, Key = 13 } },
}, { __index = _G })
local function Load(path) setfenv(assert(loadfile(path)), env)() end

Load("Shared/Game/Search.lua")
Load("NaowhForever_Bags/Bags.lua")
Load("Shared/Game/Bags.lua")
Load("NaowhForever_Bags/Rules/Lock.lua")
Load("NaowhForever_Bags/Rules/Checks.lua")
Load("NaowhForever_Bags/Rules/Groups.lua")
local B = ns.Bags
B.C = { SLOTS = {}, MIN_COLUMNS = 1, MAX_COLUMNS = 2 }
Load("NaowhForever_Bags/Rules/Splits.lua")
Load("NaowhForever_Bags/Rules/Categories.lua")
B.Themes = { Gold = function() end, Header = function() end, Choice = function() return { {}, {} } end }
B.C.SCALE_RANGE, B.C.SLOT_RANGE, B.C.SPACING_RANGE = { 1, 2, 1 }, { 1, 2, 1 }, { 1, 2, 1 }
B.Other = function() end
Load("Shared/Settings/Settings.lua")
Load("NaowhForever_Bags/UI/SettingsPage.lua")

local Settings, Cat = ns.Shared.Settings, B.Categories
local card = Settings.CardOf("Bags/Settings:window")
local row
for _, r in ipairs(card.rows) do
    if r.label == "Show New Section" then row = r end
end
local potion = { id = 118, classID = 0, name = "minor healing potion", type = "consumable", new = true }

Check("on until you turn it off", row.get() == true and Cat.Of(potion) == "new")
Check("and not marked as changed", not Settings.Changed(row) and Settings.ChangedCount(card) == 0)

row.set(false)
Check("off, a new item goes to its usual section", row.get() == false and Cat.Of(potion) == "consumable")
Check("the bags are told to lay out again", told[#told] == "catHidden")
Check("and it counts as changed", Settings.Changed(row) and Settings.ChangedCount(card) == 1)

Cat.SetHidden("new", false)
Check("bringing New back from Hidden Sections turns it on", row.get() == true and not Settings.Changed(row))
Cat.SetHidden("new", true)
Check("Hide on the New title turns it off", row.get() == false and Settings.Changed(row))

Cat.SetHidden("junk", true)
Settings.ResetRow(row)
Check("its reset shows New again, leaving your other hidden sections", row.get() == true and Cat.Hidden("junk")
    and Cat.Of(potion) == "new")
row.set(false)
Settings.Reset(card)
Check("and so does the card's", row.get() == true and Cat.Hidden("junk"))
Check("which can be undone", Settings.UndoReset(card) and row.get() == false and Cat.Hidden("junk"))

values.categories = false
Check("without Group by Type it says what it needs", select(2, Settings.Off(row)) == "Turn on Group by Type")
values.bankView, values.bankCategories = true, true
Check("unless the bank has it", not Settings.Off(row))
values.categories, values.bankView, values.bankCategories = nil, nil, nil
Check("with it, it can be used", not Settings.Off(row))

print(("PASS bags new section: %d checks"):format(checks))
