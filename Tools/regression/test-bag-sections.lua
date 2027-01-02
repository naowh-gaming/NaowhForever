-- Loads the Bags module's By Bag sections (NaowhForever_Bags/Rules/Sections.lua) with its categories, sorter and
-- layout against stubbed settings, fake bags and stub buttons, and checks: a By Bag pin never moves an item's By
-- Type category, and the reverse; the bag window's and the bank's sections and pins are separate; a pin beats every
-- rule, rules go in section order, no match means the main grid, and deleting a section drops its pins; a section
-- claims a matching item from the reagent bag, whose own area no longer shows it; Sort leaves an Ignore
-- Sort section's items where they are and sorts the rest, for the bags and the bank, and sorts a section with it
-- off; Undo restores around those slots; with no sections By Bag lays out as one grid, as before, in both windows;
-- a profile with the old bagSplits saved still loads; and the bank window follows a bag that changes size and ends a
-- sort in bag order; and with Combine Stacks on, every layout shows a stackable item once with its total.
-- Run from the repo root: lua Tools/regression/test-bag-sections.lua
local checks = 0
local function Check(label, ok) assert(ok, label); checks = checks + 1 end

local REAGENT_BAG, KEYRING = 5, -2
local BANK_1, BANK_2 = 6, 7
local ITEMS = {
    [118] = { name = "Minor Healing Potion", stack = 5, class = 0, quality = 1 },
    [858] = { name = "Lesser Healing Potion", stack = 5, class = 0, quality = 1 },
    [2447] = { name = "Peacebloom", stack = 20, class = 7, quality = 1, reagent = true },
    [2488] = { name = "Gladius", stack = 1, class = 2, quality = 2 },
    [4865] = { name = "Ruined Pelt", stack = 10, class = 15, quality = 0, reagent = true },
}
local bags = {}
local function Reset(sizes)
    for bag in pairs(bags) do bags[bag] = nil end
    for bag, size in pairs(sizes) do bags[bag] = { size = size } end
end
local function Put(bag, slot, id, count) bags[bag][slot] = id and { id = id, count = count or 1 } or nil end
local function At(bag, slot)
    local item = bags[bag] and bags[bag][slot]
    return item and item.id
end
local function Link(id) return "item:" .. id end
local function IdOf(link) return tonumber(link:match("item:(%d+)")) end

local cursor
local function Pickup(bag, slot)
    local here = bags[bag][slot]
    if not cursor then
        if here then cursor, bags[bag][slot] = { id = here.id, count = here.count, bag = bag, slot = slot }, nil end
        return
    end
    local held = cursor
    cursor = nil
    if here and here.id == held.id and here.count + held.count <= ITEMS[held.id].stack then
        here.count = here.count + held.count
        return
    end
    bags[bag][slot] = { id = held.id, count = held.count }
    if here then Put(held.bag, held.slot, here.id, here.count) end
end

-- Stub frames: any method (a capitalised key) is a no-op unless named here.
local Frame = {}
Frame.__index = function(_, key)
    if Frame[key] then return Frame[key] end
    if key:find("^%u") then return function() end end
end
function Frame:Show() self.shown = true end
function Frame:Hide() self.shown = false end
function Frame:IsShown() return self.shown == true end
function Frame:SetPoint(_, relative, _, x, y) self.relative, self.x, self.y = relative, x, y end
function Frame:SetShown(v) self.shown = v end
function Frame:SetText(text) self.text = text end
function Frame:SetHeight(height) self.height = height end
function Frame:SetAlpha(alpha) self.alpha = alpha end
function Frame:GetFrameLevel() return 1 end
function Frame:GetUnboundedStringWidth() return 0 end
local function NewFrame() return setmetatable({}, Frame) end
local function Copy(t)
    local out = {}
    for k, v in pairs(t) do out[k] = type(v) == "table" and Copy(v) or v end
    return out
end

local values, listeners, account, charData = {}, {}, {}, {}
local ticker, frame
local ns = {
    L = function(s) return s end,
    AccountSettings = function() return account end,
    Print = function() end,
    THEME = { accent = { r = 0, g = 0, b = 1 } },
    Font = function() return NewFrame() end, UIFontPath = function() return "font" end,
    UI = { ModuleSettings = function(_, defaults)
        local S = {}
        function S.Get(k) if values[k] == nil then return defaults[k] end return values[k] end
        function S.Raw(k) return values[k] end
        function S.DB() return values end
        function S.Set(k, v) values[k] = v for _, fn in ipairs(listeners) do fn(k, v) end end
        function S.OnChange(fn) listeners[#listeners + 1] = fn end
        return S
    end },
    FEATURES = { bags = { enabled = true } },
    Shared = { Bags = {}, Style = { SMALL_SIZE = 11, TEXT_SIZE = 12 }, CharacterData = function() return charData end,
        Parts = { Link = function(parent, click)
            local f = NewFrame()
            f.scripts, f.click, f.underline = {}, click, NewFrame()
            function f.GetParent() return parent end
            function f.SetPoint(self, _, left) self.left = left end
            function f.SetHitRectInsets(self, left) self.reach = left end
            function f.HookScript(self, name, fn) self.scripts[name] = fn end
            return f
        end, SetLink = function(link, text) link.sign = text end } },
}
local env = setmetatable({
    _G = { NaowhForever = ns },
    CopyTable = Copy,
    GameTooltip = { SetOwner = function(self, owner) self.owner, self.shown = owner, false end,
        SetText = function(self, text) self.text = text end, AddLine = function() end,
        Show = function(self) self.shown = self.owner ~= nil end, Hide = function(self) self.owner, self.shown = nil, false end },
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    bit = { band = function(a, b) return (a % (2 * b) >= b) and b or 0 end },
    C_Container = {
        GetContainerNumSlots = function(bag) return bags[bag] and bags[bag].size or 0 end,
        GetContainerNumFreeSlots = function(bag)
            local free = 0
            for slot = 1, bags[bag] and bags[bag].size or 0 do
                if not bags[bag][slot] then free = free + 1 end
            end
            return free, bags[bag] and bags[bag].family or 0
        end,
        GetContainerItemInfo = function(bag, slot)
            local item = bags[bag] and bags[bag][slot]
            return item and { itemID = item.id, hyperlink = Link(item.id), stackCount = item.count,
                quality = ITEMS[item.id].quality, itemName = ITEMS[item.id].name }
        end,
        GetContainerItemID = At,
        PickupContainerItem = Pickup,
        SplitContainerItem = function() end,
        SortBags = function() end,
        SortBank = function() end,
    },
    C_Item = {
        GetItemInfo = function(link)
            local item = ITEMS[tonumber(link) or IdOf(link)]
            return item.name, link, item.quality, 1, 1, "", "", item.stack, "", 0, 1, 0, 0, 0, 0, nil, item.reagent == true
        end,
        GetItemInfoInstant = function(id) return id, "", "", "", 0, ITEMS[id].class, 0 end,
        GetItemFamily = function(id) return ITEMS[id].family or 0 end,
        GetDetailedItemLevelInfo = function() return 1 end,
    },
    C_Timer = { NewTicker = function(_, fn)
        ticker = { fn = fn, Cancel = function(self) self.cancelled = true end }
        return ticker
    end },
    CreateFrame = function()
        frame = NewFrame()
        function frame.SetScript(self, name, fn)
            if name == "OnEvent" then self.onEvent = fn end
            self.scripts = self.scripts or {}
            self.scripts[name] = fn
        end
        return frame
    end,
    InCombatLockdown = function() return false end,
    GetCursorInfo = function() if cursor then return "item", cursor.id end end,
    ClearCursor = function() cursor = nil end,
    geterrorhandler = function() return error end,
    GetTime = function() return 0 end,
    IsModifierKeyDown = function() return false end,
    Enum = {
        BagIndex = { Backpack = 0, Bag_1 = 1, Bag_2 = 2, Bag_3 = 3, Bag_4 = 4, ReagentBag = REAGENT_BAG,
            Keyring = KEYRING },
        ItemClass = { Consumable = 0, Container = 1, Weapon = 2, Armor = 4, Reagent = 5, Projectile = 6,
            Tradegoods = 7, Recipe = 9, Quiver = 11, Questitem = 12, Key = 13 },
    },
}, { __index = _G })
local function Load(path)
    local chunk = assert(loadfile(path))
    setfenv(chunk, env)
    chunk()
end

values.bagSplits = true
Load("Shared/Game/Search.lua")
Load("NaowhForever_Bags/Bags.lua")
Load("NaowhForever_Bags/Constants.lua")
Load("Shared/Game/Bags.lua")
Load("NaowhForever_Bags/Rules/Lock.lua")

-- Item facts and buttons as the game's would read them, from the fake bags.
local B = ns.Bags
B.Items = {}
function B.Items.Facts(bag, slot)
    local id = At(bag, slot)
    if not id then return nil end
    local item = ITEMS[id]
    return { id = id, count = bags[bag][slot].count, name = item.name:lower(), classID = item.class,
        quality = item.quality, type = "",
        stack = item.stack }
end
function B.Items.Fresh(f) return f end
local setReads = 0
function B.Items.SetsChanged() setReads = setReads + 1 end
local questChanges = 0
function B.Items.QuestsChanged() questChanges = questChanges + 1 end
local lookChanges = 0
function B.Items.LooksChanged() lookChanges = lookChanges + 1 end

Load("NaowhForever_Bags/Rules/Checks.lua")
Load("NaowhForever_Bags/Rules/Groups.lua")
Load("NaowhForever_Bags/Rules/Splits.lua")
Load("NaowhForever_Bags/Rules/Categories.lua")
Load("NaowhForever_Bags/Rules/Sections.lua")
Load("NaowhForever_Bags/Rules/Sorter.lua")
Load("NaowhForever_Bags/Rules/Haul.lua")
local Cat, Sec, Sorter = B.Categories, B.Sections, B.Sorter

Check("an old profile with bagSplits saved loads, with no sections", not Sec.Any("bags") and not Sec.Any("bank"))

-- The store: separate from By Type, and the bags separate from the bank.
local potion = { id = 118, classID = 0, name = "minor healing potion", type = "consumable" }
local herb = { id = 2447, classID = 7, name = "peacebloom", type = "trade goods", subtype = "herb" }
local sword = { id = 2488, classID = 2, name = "gladius", gear = true }

local healing = Sec.Add("bags", "Healing", "healing")
local herbs = Sec.Add("bags", "Herbs", "peacebloom")
Check("a section is added after the others", Sec.Index("bags", healing) == 1 and Sec.Index("bags", herbs) == 2)
Check("a rule claims what it matches", Sec.Of("bags", potion) == healing and Sec.Of("bags", herb) == herbs)
Check("no match means the main grid", Sec.Of("bags", sword) == nil)

Sec.Pin("bags", 118, herbs)
Check("a pin beats every rule", Sec.Of("bags", potion) == herbs and Sec.Pins("bags", herbs) == 1)
Check("a By Bag pin leaves the item's By Type category alone", Cat.Of(potion) == "consumable"
    and Cat.PinOf(118) == nil)
Cat.Pin(2447, "consumable")
Check("a By Type pin leaves its By Bag section alone", Sec.Of("bags", herb) == herbs and Sec.PinOf("bags", 2447) == nil
    and Cat.Of(herb) == "consumable")
Cat.Pin(2447, nil)
Sec.Pin("bags", 118, nil)

local both = Sec.Add("bags", "Both", "potion | peacebloom")
Check("rules go in section order", Sec.Of("bags", potion) == healing and Sec.Of("bags", herb) == herbs)
Sec.MoveTo("bags", both, 1)
Check("and moving a section leaves what each takes alone", Sec.Index("bags", both) == 1
    and Sec.Of("bags", potion) == healing and Sec.Of("bags", herb) == herbs)
Sec.SetCheck("bags", both, 1)
Check("checking it first gives it both", Sec.Of("bags", potion) == both and Sec.Of("bags", herb) == both
    and Sec.CheckAt("bags", healing) == 2 and Sec.CheckAt("bags", both) == 1)
local Bags = Sec.For("bags")
Check("a store for one window takes the same calls without it", Bags.Name(both) == "Both" and Bags.Of(potion) == both
    and Bags.Ahead(potion, healing, 2) == both and Bags.Ahead(potion, healing, 1) == nil and Bags == Sec.For("bags"))
Check("the bank keeps its own order", Sec.CheckAt("bank", nil) == 1 and #Sec.CheckOthers("bank", nil) == 0)
Sec.Pin("bags", 2488, both)
Sec.Remove("bags", both)
Check("deleting a section drops its pins", Sec.PinOf("bags", 2488) == nil and Sec.Of("bags", sword) == nil
    and not Sec.Exists("bags", both) and Sec.Of("bags", potion) == healing)

Sec.Pin("bags", 2488, healing)
Check("the bank has none of the bag window's sections or pins", not Sec.Any("bank")
    and Sec.Of("bank", potion) == nil and Sec.PinOf("bank", 2488) == nil)
local vault = Sec.Add("bank", "Vault", "gladius")
local function Named(kind, name)
    for _, section in ipairs(Sec.Ordered(kind)) do
        if section.name == name then return true end
    end
    return false
end
Check("and its own don't show in the bag window", Sec.Of("bank", sword) == vault and Sec.Of("bags", sword) == healing
    and Named("bank", "Vault") and not Named("bags", "Vault") and #Sec.Ordered("bank") == 1)
Sec.Pin("bags", 2488, nil)

local stray = {}
for key in pairs(values) do
    if key:find("^cat") and key ~= "catPins" then stray[#stray + 1] = key end
end
Check("sections never write a By Type key", #stray == 0 and type(values.bagSections) == "table"
    and type(values.bagSections.bags) == "table" and type(values.bagPins) == "table")

Sec.Rename("bags", healing, "  Heals ")
Sec.SetFolded("bags", healing, true)
Check("a section can be renamed and folded", Sec.Name("bags", healing) == "Heals" and Sec.Folded("bags", healing))
Sec.SetFolded("bags", healing, false)

-- Sort: an Ignore Sort section's slots are left out, for the bags and for the bank.
local function Run()
    for _ = 1, 200 do
        if not ticker or ticker.cancelled then return end
        ticker.fn()
        frame.onEvent(frame, "BAG_UPDATE_DELAYED")
    end
end

Reset({ [0] = 4, [1] = 4 })
Put(0, 1, 2488); Put(0, 3, 118, 2); Put(1, 2, 858, 3); Put(1, 4, 4865, 2)
Sec.SetNoSort("bags", healing, true)
Check("Holds names the slots of an Ignore Sort section", Sec.Holds("bags", 0, 3) and Sec.Holds("bags", 1, 2)
    and not Sec.Holds("bags", 0, 1) and not Sec.Holds("bank", 0, 3))
Sorter.Run("bags", { 0, 1 })
local sortEvents = frame
Run()
Check("Sort leaves an Ignore Sort section's items where they are", At(0, 3) == 118 and At(1, 2) == 858
    and bags[0][3].count == 2 and bags[1][2].count == 3)
Check("and sorts everything else around them", At(0, 1) == 2488 and At(0, 2) == 4865 and At(0, 4) == nil
    and At(1, 1) == nil and At(1, 4) == nil)

Sorter.Undo("bags")
Run()
Check("Undo restores around those slots without touching them", At(1, 4) == 4865 and At(0, 2) == nil
    and At(0, 3) == 118 and At(1, 2) == 858)

Sec.SetNoSort("bags", healing, false)
Sorter.Run("bags", { 0, 1 })
Run()
Check("a section with Ignore Sort off is sorted normally", At(0, 1) == 858 and At(0, 2) == 118 and At(0, 3) == 2488
    and At(0, 4) == 4865 and At(1, 2) == nil)

Reset({ [BANK_1] = 3, [BANK_2] = 3 })
Put(BANK_1, 3, 2488); Put(BANK_2, 3, 118, 1); Put(BANK_2, 1, 4865, 1)
Sec.SetNoSort("bank", vault, true)
Sec.SetNoSort("bags", healing, true)
Sorter.Run("bank", { BANK_1, BANK_2 })
Run()
Check("the bank's Ignore Sort section stays, the bag window's doesn't apply", At(BANK_1, 3) == 2488
    and At(BANK_1, 1) == 118 and At(BANK_1, 2) == 4865 and At(BANK_2, 3) == nil)
Sec.SetNoSort("bank", vault, false)
Sec.SetNoSort("bags", healing, false)

values.sorter = "blizzard"
Sec.SetNoSort("bags", healing, true)
Reset({ [0] = 2 })
Put(0, 2, 118, 1)
Sorter.Run("bags", { 0 })
Check("with the game's sort every slot is kept for Undo", charData.undo.bags.at["0:2"] == Link(118)
    and charData.undo.bags.keep == nil)
values.sorter = nil
Sec.SetNoSort("bags", healing, false)

-- Layout: stub buttons in place of the game's.
local buttons = {}
local STEP, GAP = 41, 4
B.Themes = { OnChange = function() end, Header = function() return { r = 1, g = 1, b = 1 } end }
local Dropped, taking
B.Button = { Free = function() end, Held = function() return taking end, OnDrop = function(fn) Dropped = fn end }
function B.Button.Total() end
function B.Button.Take()
    local from = taking
    taking = nil
    return from
end
function B.Button.Draw(button)
    button.facts = B.Items.Facts(button.bag, button.slot)
    return button.facts ~= nil
end
B.Grid = {
    Step = function() return STEP end,
    Gap = function() return GAP end,
    Size = function(bag) return bags[bag] and bags[bag].size or 0 end,
    Free = function(bag) return (env.C_Container.GetContainerNumFreeSlots(bag)) end,
    Holder = function() end,
    Hide = function() end,
    HideFrom = function() end,
    Width = function(c) return c > 0 and c * STEP - GAP or 0 end,
    Height = function(r) return r > 0 and r * STEP - GAP or 0 end,
    Each = function() end,
    At = function(bag, slot) return buttons[bag] and buttons[bag][slot] end,
}
function B.Grid.Slot(bag, slot)
    buttons[bag] = buttons[bag] or {}
    local button = buttons[bag][slot]
    if not button then
        button = NewFrame()
        button.bag, button.slot = bag, slot
        function button.GetParent() return { GetID = function() return bag end } end
        function button.GetID() return slot end
        buttons[bag][slot] = button
    end
    return button
end
function B.Grid.Put(button, _, left, top) button.x, button.y, button.shown = left, top, true end
Load("NaowhForever_Bags/View/Layout.lua")
local Layout = B.Layout
local C = B.C
local REAGENT_TAIL = { REAGENT_BAG }
local function Label(header) return header.text.text end
local function Top(header) return -header.y end

local function Snapshot(v, h)
    local out = { "h=" .. h }
    for bag, list in pairs(buttons) do
        for slot, button in pairs(list) do
            if v.bags[bag] then
                out[#out + 1] = ("%d:%d=%s,%s,%s"):format(bag, slot, tostring(button.x), tostring(button.y),
                    tostring(button.shown))
            end
        end
    end
    for key, header in pairs(v.headers) do
        if v.used[key] then out[#out + 1] = ("%s@%s,%s:%s"):format(key, header.x, header.y, header.text.text) end
    end
    table.sort(out)
    return table.concat(out, " ")
end

local function Before(v, columns)
    Layout.Reset(v)
    local top = C.PAD
    top = top + Layout.Plain(v, C.BAGS, columns, top)
    top = Layout.Section(v, "reagent", "Reagent Bag", top + C.SECTION_GAP)
    top = top + Layout.Plain(v, { REAGENT_BAG }, columns, top)
    Layout.Done(v)
    return Snapshot(v, top - C.PAD)
end

local function After(v, columns)
    Layout.Reset(v)
    local h = Layout.ByBag(v, C.BAGS, columns, C.PAD, nil, REAGENT_TAIL)
    Layout.Done(v)
    return Snapshot(v, h)
end

-- With Category Size up, every By Bag title takes that much more room, and nothing is left behind at the default.
local function Taller(label, v, draw)
    local function Shown()
        Layout.Reset(v)
        local h, titles = draw(), 0
        Layout.Done(v)
        for key in pairs(v.used) do
            titles = titles + 1
            Check(label .. ": its row fits it", v.headers[key].height == C.LABEL_H + math.max(0, (values.categorySize or 11) - 11))
        end
        return Snapshot(v, h), h, titles
    end
    local usual, h, titles = Shown()
    values.categorySize = 18
    local _, tall = Shown()
    Check(label .. ": bigger titles move what is under them down", titles > 0 and tall == h + 7 * titles)
    values.categorySize = nil
    Check(label .. ": and back at the default it is as it was", Shown() == usual)
end

-- With no sections: By Bag as it was, in both windows.
values.bagSections, values.bagPins = nil, nil
Reset({ [0] = 6, [1] = 4, [2] = 0, [3] = 0, [4] = 0, [REAGENT_BAG] = 3 })
Put(0, 1, 2488); Put(0, 4, 118, 2); Put(1, 2, 858, 1); Put(REAGENT_BAG, 1, 4865, 3); Put(REAGENT_BAG, 2, 2447, 5)
local bagView = Layout.New(NewFrame(), "bags")
for _, down in ipairs({ true, false }) do
    values.fillTopDown = down
    Check("no sections: the bag window lays out as before" .. (down and "" or ", filled from the bottom"),
        Before(bagView, 4) == After(bagView, 4))
end
values.fillTopDown = nil

local oldBand = env.bit.band
env.bit.band = function(a, b)
    if b == 3 then return a % 4 end
    return oldBand(a, b)
end
values.ammoBag, bags[1].family = true, 1
After(bagView, 4)
local ammo = bagView.headers.ammoBag
Check("ammo row uses real slots", ammo and #Layout.Placed(bagView) == 13)
ammo.scripts.OnClick(ammo, "LeftButton")
After(bagView, 4)
Check("ammo folds away, and keeps normal and reagent slots", values.ammoFolded and #Layout.Placed(bagView) == 9)
ammo.scripts.OnClick(ammo, "LeftButton")
After(bagView, 4)
Check("ammo expands", not values.ammoFolded and #Layout.Placed(bagView) == 13)
bags[1].family, bags[REAGENT_BAG].family = 32, 2
values.ammoFolded = true
After(bagView, 4)
Check("ammo in reagent slot folds, herb bag remains", #Layout.Placed(bagView) == 10
    and Label(ammo) == "Ammo (2/3)")
values.ammoBag, bags[1].family = false, 1
After(bagView, 4)
Check("a hidden ammo bag is left out of what a title moves, but still takes ammo you drop",
    table.concat(Layout.Bags(bagView, true), ",") == "0,2,3,4" and #Layout.Bags(bagView) == 6)
Layout.Reset(bagView)
Layout.Categories(bagView, { 0, 1 }, 4, C.PAD)
Check("By Type shows its ammo, so a title moves it", #Layout.Bags(bagView, true) == 2)
values.ammoBag = true
After(bagView, 4)
Check("and so does By Bag once it is shown", #Layout.Bags(bagView, true) == 6)
bags[1].family = 32
for _, folded in ipairs({ true, false }) do
    values.ammoFolded = folded
    Taller("ammo" .. (folded and ", folded" or ""), bagView, function()
        return Layout.ByBag(bagView, C.BAGS, 4, C.PAD, nil, REAGENT_TAIL)
    end)
end
values.ammoBag, values.ammoFolded, env.bit.band = nil, nil, oldBand

Reset({ [BANK_1] = 5, [BANK_2] = 5 })
Put(BANK_1, 2, 2488); Put(BANK_2, 5, 118, 1)
local bankView = Layout.New(NewFrame(), "bank")
Layout.Reset(bankView)
local plainH = Layout.Plain(bankView, { BANK_1, BANK_2 }, 4, C.PAD)
local plain = Snapshot(bankView, plainH)
Layout.Reset(bankView)
local byBag = Snapshot(bankView, Layout.ByBag(bankView, { BANK_1, BANK_2 }, 4, C.PAD))
Check("no sections: the bank lays out as before", plain == byBag)

-- With sections: above the main grid, in order, claiming from the reagent bag too.
Reset({ [0] = 4, [1] = 0, [2] = 0, [3] = 0, [4] = 0, [REAGENT_BAG] = 3 })
Put(0, 1, 2488); Put(0, 2, 118, 1); Put(0, 3, 858, 1); Put(REAGENT_BAG, 1, 4865, 3); Put(REAGENT_BAG, 2, 2447, 5)
local heals = Sec.Add("bags", "Heals", "healing")
local mats = Sec.Add("bags", "Mats", "peacebloom")
Layout.Reset(bagView)
Taller("your sections", bagView, function() return Layout.ByBag(bagView, C.BAGS, 4, C.PAD, nil, REAGENT_TAIL) end)
Layout.Reset(bagView)
local h = Layout.ByBag(bagView, C.BAGS, 4, C.PAD, nil, REAGENT_TAIL)
Layout.Done(bagView)
local herbButton, gladius = buttons[REAGENT_BAG][2], buttons[0][1]
local healsHeader, matsHeader = bagView.headers["bag:" .. heals], bagView.headers["bag:" .. mats]
Check("each section has a header, in your order", Top(healsHeader) < Top(matsHeader)
    and Top(matsHeader) < gladius.y and Label(healsHeader) == "Heals")
Check("a section's items sit under its header, in bag and slot order", buttons[0][2].cat == heals
    and buttons[0][3].cat == heals and buttons[0][2].x < buttons[0][3].x and buttons[0][2].y > Top(healsHeader))
Check("a section claims a matching item from the reagent bag", herbButton.cat == mats
    and herbButton.y < gladius.y and herbButton.y > Top(matsHeader))
local inReagents = 0
for slot = 1, 3 do
    local button = buttons[REAGENT_BAG][slot]
    if button.cat == nil and button.y > Top(bagView.headers.reagent) then inReagents = inReagents + 1 end
end
Check("and the reagent bag, under its own name below the main grid, doesn't show it too", inReagents == 2 and h > 0
    and Label(bagView.headers.reagent) == "Reagent Bag" and Top(bagView.headers.reagent) > gladius.y)
Check("the main grid has no header and holds the rest", gladius.cat == nil and buttons[0][4].cat == nil)

Sec.SetFolded("bags", heals, true)
Layout.Reset(bagView)
Layout.ByBag(bagView, C.BAGS, 4, C.PAD, nil, REAGENT_TAIL)
Check("a folded section shows its name and count, no grid", Label(healsHeader) == "Heals (2)"
    and not buttons[0][2].shown and buttons[0][2].cat == heals)
Sec.Remove("bags", mats)
Sec.SetFolded("bags", heals, false)
Layout.Reset(bagView)
Layout.ByBag(bagView, C.BAGS, 4, C.PAD, nil, REAGENT_TAIL)
Check("an empty section still shows as Name (0)", (function()
    local empty = Sec.Add("bags", "Empty", "nothing here")
    Layout.Reset(bagView)
    Layout.ByBag(bagView, C.BAGS, 4, C.PAD, nil, REAGENT_TAIL)
    local header = bagView.headers["bag:" .. empty]
    Sec.Remove("bags", empty)
    return Label(header) == "Empty (0)" and header.shown
end)())

Layout.Reset(bagView)
Layout.ByBag(bagView, C.BAGS, 4, C.PAD, nil, REAGENT_TAIL)
Check("nothing to place when nothing changed", not Layout.NeedsPlace(bagView, { [0] = true }))
Put(0, 4, 118, 1)
Check("a new item that belongs to a section relayouts", Layout.NeedsPlace(bagView, { [0] = true }))
Put(0, 4, nil)
Put(0, 2, nil)
Check("a used-up item leaves its slot where it is", not Layout.NeedsPlace(bagView, { [0] = true }))

-- Dragging an item out of the section it's pinned to unpins it.
local function Relayout()
    Layout.Reset(bagView)
    Layout.ByBag(bagView, C.BAGS, 4, C.PAD, nil, REAGENT_TAIL)
end
Put(0, 2, 2447, 1)
local junk = Sec.Add("bags", "Junk", "")
Sec.Pin("bags", 2488, heals)
Sec.Pin("bags", 2447, junk)
Relayout()
Dropped(buttons[0][1], buttons[0][3])
Check("a pinned item moved within its section stays pinned", Sec.PinOf("bags", 2488) == heals)
Check("and the layout stays still", not Layout.NeedsPlace(bagView, {}))
Dropped(buttons[0][1], buttons[0][4])
Check("a pinned item dragged to the main grid is unpinned", Sec.PinOf("bags", 2488) == nil)
Check("and the section closes up its slot straight away", Layout.NeedsPlace(bagView, {}))
Sec.Pin("bags", 2488, heals)
Relayout()
Dropped(buttons[0][1], buttons[0][2])
Check("and so is one dragged into another section", Sec.PinOf("bags", 2488) == nil
    and Sec.PinOf("bags", 2447) == junk)
Dropped(buttons[0][3], buttons[0][4])
Check("an item there by its search rule stays in its section", Sec.Of("bags", B.Items.Facts(0, 3)) == heals)
Sec.Remove("bags", junk)

-- Dropping an item from the other window on a section's name pins it and moves it over.
Reset({ [0] = 4, [1] = 0, [2] = 0, [3] = 0, [4] = 0, [REAGENT_BAG] = 3, [BANK_1] = 4, [BANK_2] = 0 })
Put(0, 1, 2488); Put(BANK_1, 1, 4865, 3)
local pelts = Sec.Add("bank", "Pelts", "pelt")
Relayout()
Layout.Reset(bankView)
Layout.ByBag(bankView, { BANK_1, BANK_2 }, 4, C.PAD)
local healsName = bagView.headers["bag:" .. heals]
Pickup(BANK_1, 1)
taking = buttons[BANK_1][1]
healsName.scripts.OnReceiveDrag(healsName)
Check("the bank closes up the slot it left", Layout.NeedsPlace(bankView, {}))
Check("an item dropped from the bank on a bag section's name is pinned and moved into the bags",
    Sec.PinOf("bags", 4865) == heals and At(BANK_1, 1) == nil and At(0, 2) == 4865 and cursor == nil)
Pickup(0, 1)
taking = buttons[0][1]
healsName.scripts.OnReceiveDrag(healsName)
Sec.Remove("bank", pelts)
Check("one dropped from the same window is pinned and left where it was", Sec.PinOf("bags", 2488) == heals
    and At(0, 3) == nil and At(0, 4) == nil and cursor == nil)

-- An item dragged out of a section onto the main grid stays in the slot it was dropped on.
for _, down in ipairs({ true, false }) do
    values.fillTopDown = down
    Reset({ [0] = 6, [1] = 0, [2] = 0, [3] = 0, [4] = 0, [REAGENT_BAG] = 0 })
    Put(0, 1, 4865, 1); Put(0, 2, 2488); Put(0, 6, 118, 1)
    Sec.Pin("bags", 4865, heals)
    Sec.Pin("bags", 2488, nil)
    Layout.Forget(bagView)
    Relayout()
    local x, y = buttons[0][4].x, buttons[0][4].y
    Dropped(buttons[0][1], buttons[0][4])
    Put(0, 4, 4865, 1); Put(0, 1, nil)
    Relayout()
    local tail = buttons[0][1]
    local last = true
    for slot = 2, 5 do
        local b = buttons[0][slot]
        if b.y > tail.y or (b.y == tail.y and b.x > tail.x) then last = false end
    end
    Check("the dropped item keeps its spot in the main grid" .. (down and "" or ", filled from the bottom"),
        buttons[0][4].x == x and buttons[0][4].y == y)
    Check("and the slot it left joins at the end" .. (down and "" or ", filled from the bottom"),
        tail.cat == nil and last)
end
values.fillTopDown = nil
Layout.Forget(bagView)
Relayout()
Check("opening the window again puts the main grid back in bag order", buttons[0][1].y < buttons[0][2].y
    or (buttons[0][1].y == buttons[0][2].y and buttons[0][1].x < buttons[0][2].x))

-- Two stacks of a pinned item leave the section together: the other lands beside the one you moved.
local function Cell(a, b) return (b.y - a.y) / STEP * 4 + (b.x - a.x) / STEP end
for _, case in ipairs({ { true, true }, { false, true }, { true, false }, { false, false } }) do
    local down, early = case[1], case[2]
    values.fillTopDown = down
    Reset({ [0] = 8, [1] = 0, [2] = 0, [3] = 0, [4] = 0, [REAGENT_BAG] = 0 })
    Put(0, 1, 4865, 10); Put(0, 3, 4865, 3); Put(0, 6, 118, 1)
    Sec.Pin("bags", 4865, heals)
    Layout.Forget(bagView)
    Relayout()
    local was = {}
    for slot = 1, 8 do was[slot] = { x = buttons[0][slot].x, y = buttons[0][slot].y } end
    Dropped(buttons[0][1], buttons[0][4])
    if early then Relayout() end
    Put(0, 4, 4865, 10); Put(0, 1, nil)
    if early then
        Check("the move landing needs no second layout", not Layout.NeedsPlace(bagView, { [0] = true }))
    else
        Relayout()
    end
    local still = true
    for _, slot in ipairs({ 4, 7, 8 }) do
        if buttons[0][slot].x ~= was[slot].x or buttons[0][slot].y ~= was[slot].y then still = false end
    end
    local label = (down and "" or ", filled from the bottom") .. (early and ", laid out before the move lands" or "")
    Check("the moved stack and the main grid stay put" .. label, still and buttons[0][3].cat == nil)
    Check("the other stack lands right after it" .. label, Cell(buttons[0][4], buttons[0][3]) == 1)
end
values.fillTopDown = nil

-- A key dropped from the keyring flyout is pinned and left on the keyring.
Reset({ [0] = 4, [1] = 0, [2] = 0, [3] = 0, [4] = 0, [REAGENT_BAG] = 0, [KEYRING] = 2 })
Put(KEYRING, 1, 2488)
Layout.Forget(bagView)
Relayout()
local keyView = Layout.New(NewFrame())
Layout.Reset(keyView)
Layout.Plain(keyView, { KEYRING }, 4, C.PAD)
Pickup(KEYRING, 1)
taking = buttons[KEYRING][1]
healsName.scripts.OnReceiveDrag(healsName)
Check("a key dropped on a section's name isn't moved into the bags", Sec.PinOf("bags", 2488) == heals
    and At(0, 1) == nil and cursor == nil)
Sec.Pin("bags", 2488, nil)

-- A folded section's count follows its items.
Put(0, 1, 118, 1); Put(0, 2, 858, 1)
Sec.SetFolded("bags", heals, true)
Relayout()
Put(0, 1, nil)
Check("using up an item in a folded section redraws its count", Layout.NeedsPlace(bagView, { [0] = true }))
Relayout()
Check("and only once", Label(healsName) == "Heals (1)" and not Layout.NeedsPlace(bagView, { [0] = true }))
Sec.SetFolded("bags", heals, false)

-- The folded Empty tile counts slots any item fits in, or those of the one bag shown.
do
    local GridFree, ButtonFree, tile = B.Grid.Free, B.Button.Free, nil
    B.Grid.Free = function(bag) return bag == 1 and 0 or 2 end
    B.Button.Free = function(button, count) if count then tile = { bag = button.bag, count = count } end end
    values.foldEmpty = true
    Reset({ [0] = 3, [1] = 4 })
    local view = Layout.New(NewFrame(), "bags")
    local function Draw(only)
        tile = nil
        Layout.Reset(view)
        Layout.Categories(view, { 1, 0 }, 8, 0, only)
        Layout.Done(view)
    end
    Draw()
    Check("a special bag's empty slots are left out of the folded Empty count", tile.bag == 0 and tile.count == 3)
    Draw(1)
    Check("with only that bag shown, its own empty slots are counted", tile and tile.bag == 1 and tile.count == 4)
    values.foldEmpty = nil
    B.Grid.Free, B.Button.Free = GridFree, ButtonFree
end

-- An ammo bag shown apart: under the main grid, open or folded away, with or without Combine Stacks.
do
    local ARROW, BULLET, QUIVER = 2512, 2516, 2
    ITEMS[ARROW] = { name = "Rough Arrow", stack = 200, class = 6, family = 1, quality = 1 }
    ITEMS[BULLET] = { name = "Light Shot", stack = 200, class = 6, family = 1, quality = 1 }
    local ButtonFree, ButtonTotal, free, totals = B.Button.Free, B.Button.Total, {}, {}
    B.Button.Free = function(button, count) free[button] = count end
    B.Button.Total = function(button, count) totals[button] = count end
    Reset({ [0] = 4, [1] = 0, [QUIVER] = 8, [3] = 0, [4] = 0, [REAGENT_BAG] = 0 })
    Put(0, 1, 2488); Put(0, 2, ARROW, 50)
    Put(QUIVER, 1, ARROW, 200); Put(QUIVER, 2, BULLET, 150); Put(QUIVER, 3, ARROW, 120); Put(QUIVER, 5, ARROW, 30)
    local view = Layout.New(NewFrame(), "bags")
    local band = env.bit.band
    env.bit.band = function(a, c)
        if c == 3 then return a % 4 end
        return band(a, c)
    end
    bags[QUIVER].family, values.ammoBag, values.ammoFolded = 1, true, nil
    local slots, name
    local function Draw(combine)
        Layout.Reset(view)
        for _, list in pairs(buttons) do for _, button in pairs(list) do button.shown = false end end
        local tall = Layout.ByBag(view, C.BAGS, 4, 0, nil, nil, combine)
        Layout.Done(view)
        return tall
    end
    local function Shown()
        local n = 0
        for slot = 1, 8 do if buttons[QUIVER][slot].shown then n = n + 1 end end
        return n
    end
    local function Tiles() return totals[slots[1]] == 350 and totals[slots[2]] == 150 and not slots[3].shown and not slots[5].shown end
    local open = Draw()
    slots, name = buttons[QUIVER], view.headers.ammoBag
    Check("an ammo bag's name has its slots used, and no sign, like any other title", Label(name) == "Ammo (4/8)")
    Check("with Combine Stacks off, every slot shows", Shown() == 8 and free[slots[4]] == nil)
    Check("it sits under the main grid", Top(name) > buttons[0][4].y and slots[1].y > Top(name))
    Check("ammo in another bag stays there, uncounted", buttons[0][2].shown and buttons[0][2].y == buttons[0][1].y)
    Draw(true)
    Check("with it on, each kind shows once with its total, and every empty slot", Tiles() and Shown() == 6 and slots[4].shown
        and free[slots[4]] == nil and Label(name) == "Ammo (4/8)")
    Put(QUIVER, 1, nil)
    Draw(true)
    Check("when the tile's stack is used up, the next one stands in its place, and nothing moves", slots[3].shown
        and totals[slots[3]] == 150 and slots[3].x < slots[2].x and slots[3].y == slots[2].y)
    Put(QUIVER, 1, ARROW, 200)
    Layout.Forget(view)
    for _, combine in ipairs({ false, true }) do
        local how = combine and ", Combine Stacks on" or ", Combine Stacks off"
        Draw(combine)
        name.scripts.OnClick(name, "LeftButton")
        local shut = Draw(combine)
        Check("a click on its name folds it away" .. how, values.ammoFolded == true and Shown() == 0 and shut < open)
        Check("and leaves its name as it was" .. how, name.shown and Label(name) == "Ammo (4/8)")
        name.scripts.OnClick(name, "LeftButton")
        Draw(combine)
        Check("another brings it back" .. how, values.ammoFolded == false and Shown() == (combine and 6 or 8))
    end
    Check("there is no sign until you ask for one", name.sign == nil)
    values.ammoSign = true
    for _, combine in ipairs({ false, true }) do
        local how = combine and ", Combine Stacks on" or ", Combine Stacks off"
        local function Ammo(what, joined)
            Draw(combine)
            Check(what .. how, Shown() == (joined and 6 or 8) and Tiles() == joined and name.sign.shown
                and name.sign.sign == (joined and "+" or "-") and Label(name) == "Ammo (4/8)")
        end
        values.ammoStacks = ""
        Ammo("your ammo starts as Combine Stacks is", combine)
        name.sign.scripts.OnEnter(name.sign)
        name.sign.click(name.sign)
        Ammo("the sign turns just your ammo the other way", not combine)
        local tip = env.GameTooltip
        Check("the sign's tip goes when you click it" .. how, not tip.shown)
        name.sign.underline.shown = true
        name.sign.scripts.OnEnter(name.sign)
        Check("pointed at, it has no line under it" .. how, not name.sign.underline.shown)
        Check("pointed at, it says what it does" .. how, tip.shown and tip.owner == name.sign
            and tip.text == (combine and "Show each kind of ammo once" or "Show every stack of ammo"))
        name.sign.scripts.OnLeave(name.sign)
        Check("until you leave it" .. how, not tip.shown)
        Check("it stands after the name, and is easy to hit" .. how, name.sign.left == 8 and name.sign.reach < 0)
        name.scripts.OnClick(name, "LeftButton")
        Draw(combine)
        Check("folded, it has no sign" .. how, Shown() == 0 and not name.sign.shown)
        name.scripts.OnClick(name, "LeftButton")
        Ammo("unfolded, it is as you left it", not combine)
        name.sign.click(name.sign)
        Ammo("and the sign turns it back", combine)
        Pickup(0, 1)
        name.sign.click(name.sign)
        Check("a click with an item in hand drops it, and turns nothing" .. how, values.ammoStacks == (combine and "joined" or "apart"))
        Pickup(0, 1)
        values.ammoSign = false
        name.sign.click(name.sign)
        Draw(combine)
        Check("turned off, your ammo is as Combine Stacks is, with no sign" .. how, Shown() == (combine and 6 or 8)
            and not name.sign.shown)
        values.ammoSign = true
    end
    values.ammoSign, values.ammoStacks = nil, nil
    values.ammoBag = false
    local without = Draw()
    Check("turned off, the ammo bag is hidden and leaves no gap", Shown() == 0 and without < open
        and #Layout.Placed(view) == 4 and buttons[0][2].shown)
    values.ammoBag = true
    Draw()
    Check("turned on, it is back", Shown() == 8)
    Draw()
    Pickup(0, 1)
    name.scripts.OnReceiveDrag(name)
    Check("an item the bag refuses stays on the cursor", cursor and cursor.id == 2488)
    Pickup(0, 1)
    Pickup(0, 2)
    name.scripts.OnReceiveDrag(name)
    Check("ammo dropped on its name goes in its first free slot", cursor == nil and At(QUIVER, 4) == ARROW
        and At(0, 2) == nil)
    -- Your own By Bag sections claim ammo, and dropping it on the bag's name takes it back.
    local shots = Sec.Add("bags", "Shots", "")
    Sec.Pin("bags", BULLET, shots)
    Draw()
    Check("a section claims its ammo out of the bag's area", slots[2].cat == shots and slots[1].cat == nil
        and slots[2].y < Top(name))
    Pickup(QUIVER, 2)
    taking = slots[2]
    name.scripts.OnReceiveDrag(name)
    Check("dropped on the bag's name, it leaves the section", Sec.PinOf("bags", BULLET) == nil and cursor == nil
        and Layout.NeedsPlace(view, {}))
    Sec.Remove("bags", shots)

    values.fillTopDown, values.ammoFolded = false, false
    Draw()
    Check("filled from the bottom, the area fills the same way", Shown() == 8 and slots[1].y > slots[8].y
        and slots[1].x > slots[2].x)
    values.fillTopDown, values.ammoFolded = nil, nil

    for slot = 1, 8 do Put(QUIVER, slot, nil) end
    Draw()
    Check("an empty ammo bag still shows its free slots", Label(name) == "Ammo (0/8)" and Shown() == 8)
    values.ammoSign = true
    Draw()
    Check("and has nothing to combine, so no sign", not name.sign.shown)
    values.ammoSign = nil
    values.ammoBag, values.ammoFolded, bags[QUIVER].family, env.bit.band = nil, nil, nil, band

    -- A soul bag has an area of its own under the ammo, with its own sign.
    local SOUL, SHARD = 3, 6265
    ITEMS[SHARD] = { name = "Soul Shard", stack = 1, class = 15, family = 4, quality = 1 }
    bags[QUIVER].family, bags[SOUL].size, bags[SOUL].family = 1, 6, 4
    env.bit.band = function(a, c)
        if c == 3 then return a % 4 end
        if c == 4 then return a % 8 - a % 4 end
        return band(a, c)
    end
    Put(QUIVER, 1, ARROW, 200); Put(QUIVER, 2, ARROW, 200); Put(0, 2, SHARD)
    for slot = 1, 4 do Put(SOUL, slot, SHARD) end
    local whole = Draw()
    local souls = view.headers.soulBag
    local function Shards()
        local n = 0
        for slot = 1, 6 do if buttons[SOUL][slot].shown then n = n + 1 end end
        return n
    end
    Check("a soul bag has its own area, under the ammo, with its slots used", Label(souls) == "Soul Shards (4/6)"
        and Top(souls) > buttons[QUIVER][8].y and buttons[SOUL][1].y > Top(souls) and Shards() == 6)
    Check("a shard in another bag stays there, uncounted", buttons[0][2].shown and buttons[0][2].y == buttons[0][1].y)
    Check("and it has no sign until you ask for one", souls.sign == nil)
    values.soulSign = true
    Draw()
    souls.sign.click(souls.sign)
    Draw()
    Check("its sign shows your shards as one, and leaves your ammo", Shards() == 3 and totals[buttons[SOUL][1]] == 4
        and Shown() == 8 and souls.sign.sign == "+")
    Check("and is what Layout.AnyJoined says", Layout.AnyJoined())
    values.soulSign, values.soulStacks = nil, nil
    Check("off, nothing is joined", not Layout.AnyJoined())
    souls.scripts.OnClick(souls, "LeftButton")
    Check("a click on its name folds it away, and not your ammo", values.soulFolded and Draw() < whole and Shards() == 0
        and Shown() == 8)
    souls.scripts.OnClick(souls, "LeftButton")
    Draw()
    Pickup(0, 1)
    souls.scripts.OnReceiveDrag(souls)
    Check("a sword stays on the cursor", cursor and cursor.id == 2488)
    Pickup(0, 1)
    Pickup(0, 2)
    souls.scripts.OnReceiveDrag(souls)
    Check("a shard dropped on its name goes in the soul bag, not the quiver", cursor == nil and At(SOUL, 5) == SHARD
        and At(0, 2) == nil and At(QUIVER, 3) == nil)
    values.soulBag = false
    Check("turned off, the soul bag is hidden", Draw() < whole and Shards() == 0 and Shown() == 8)
    values.soulBag, values.soulFolded, bags[QUIVER].family, env.bit.band = nil, nil, nil, band
    for slot = 1, 6 do Put(SOUL, slot, nil) end
    bags[SOUL].size, bags[SOUL].family = 0, nil
    B.Button.Free, B.Button.Total = ButtonFree, ButtonTotal
end

-- The bank window itself: a bag that changes size is laid out again, and a sort ends in bag order.
local hidden, timers, made = {}, {}, {}
local newFrame = env.CreateFrame
env.CreateFrame = function(...)
    local f = newFrame(...)
    function f.HookScript(self, name, fn) self.scripts = self.scripts or {}; self.scripts[name] = fn end
    made[#made + 1] = f
    return f
end
local function Part()
    local f = env.CreateFrame()
    f.text, f.title, f.subtitle, f.backdrop, f.label = NewFrame(), NewFrame(), NewFrame(), NewFrame(), NewFrame()
    function f.text.GetStringWidth() return 0 end
    return f
end
local bankWindow, bankSearch, bankArrow
local bankBars = {}
local buttonsBy = {}
ns.Button = function(_, text, _, _, click)
    local b = Part()
    buttonsBy[text], b.click = b, click
    return b
end
ns.Tooltip = function(button, _, body) button.tip = body end
ns.UIScale = function() return 1 end
ns.Shared.Bags = { AddOwn = function() end, OwnUpdated = function() end }
ns.Shared.Style.SEARCH_H, ns.Shared.Style.BAR_GAP = 20, 4
ns.Shared.Parts = { Window = function() bankWindow = Part() return bankWindow end, TitleBar = Part,
    FooterBrand = function() end, FooterNote = Part, FooterText = function() end, SearchBox = function() bankSearch = Part() return bankSearch end, HudFont = function() end }
setmetatable(ns.Shared.Style, { __index = function() return 20 end })
B.BuySlots = { Wire = function() end }
B.BagBar = { New = function(_, pick)
    local b = Part()
    b.pick = pick
    bankBars[#bankBars + 1] = b
    return b
end, AlignTitle = function() end, Arrow = function(_, _, click)
    bankArrow = Part()
    bankArrow.click = click
    return bankArrow
end, Set = function(b, list) b.list = list end, Paint = function() end, Width = function() return 0 end }
Load("NaowhForever_Bags/Rules/Mover.lua")
B.Window = { Bags = function() return { 0 } end, UpdateMatches = function() end }
B.Themes.Paint = function() end
B.Themes.OnChange, B.Themes.FooterColors = function() end, function() end
B.Grid.Holder = function(_, bag) hidden[bag] = false end
B.Grid.Hide = function(bag) hidden[bag] = true end
B.Grid.Redraw = function(bag) for _, b in pairs(buttons[bag] or {}) do B.Button.Draw(b) end end
B.Button.Locked = function() end
C.BANK_BAGS, C.ACCOUNT_BAGS = { BANK_1, BANK_2 }, {}
env.Enum.BankType = { Character = 0, Account = 2 }
env.Enum.BagIndex.CharacterBankTab_1 = BANK_1
env.C_Bank = { CanViewBank = function() return false end, CloseBankFrame = function() end,
    FetchPurchasedBankTabData = function() return {} end, FetchMaxNumBankTabs = function() return 2 end }
env.C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
env.GameTooltip_Hide = function() end
B.News = { OnChange = function() end }
local avoided = 0
B.Tray = { Avoid = function() avoided = avoided + 1 end }
Load("NaowhForever_Bags/UI/BankWindow.lua")

values.bagSections, values.bagPins, values.categories = nil, nil, false
Reset({ [BANK_1] = 8, [BANK_2] = 0 })
Put(BANK_1, 2, 2488); Put(BANK_1, 3, 4865, 2); Put(BANK_1, 6, 118, 2); Put(BANK_1, 8, 858, 3)
Sec.Add("bank", "Heals", "healing")
B.BankWindow.Apply(true)
local listener = made[#made]
listener.scripts.OnEvent(listener, "BANKFRAME_OPENED")
Check("the strip of empty sections keeps clear of the bank", avoided == 1)
local bankEvents
for _, f in ipairs(made) do
    if f ~= listener and f.scripts and f.scripts.OnEvent then bankEvents = f end
end
bankWindow.scripts.OnShow()
Check("the bank reads your gear sets when it opens", setReads == 1)
local loads, Loaded, Waiting = 0, B.Layout.Loaded, B.Items.Waiting
B.Layout.Loaded, B.Items.Waiting = function() loads = loads + 1 end, function(id) return id == 118 end
bankEvents.scripts.OnEvent(bankEvents, "GET_ITEM_INFO_RECEIVED", 2488, true)
bankEvents.scripts.OnEvent(bankEvents, "GET_ITEM_INFO_RECEIVED", 118, true)
Check("late data may put the bank's items in order too", loads == 1)
B.Layout.Loaded, B.Items.Waiting = Loaded, Waiting
Check("opening the bank invalidates quest flags", questChanges == 1)
B.matcher = ns.Shared.Search.Matcher("potion")
Check("withdraw preview uses the open bank", buttonsBy["Withdraw Matches"].tip() == "Items  5    Slots  2")
bags[0] = { size = 1 }
Put(0, 1, 2447, 11)
Check("trade deposit preview reads the bags", buttonsBy["Deposit Trade Goods"].tip() == "Items  11    Slots  1")
bags[0] = { size = 6 }
Put(0, 1, 2447, 11); Put(0, 2, 118, 3); Put(0, 3, 858, 4); Put(0, 4, 4865, 6); Put(0, 5, 2488)
local topUp, facts = buttonsBy["Top Up Bank"], B.Items.Facts
Check("Top Up Bank takes what the bank already has", topUp.shown and topUp.tip():find("Items  14    Slots  4", 1, true))
B.Items.Facts = function(...)
    local f = facts(...)
    if f and f.id == 118 then f.quest = true elseif f and f.id == 2488 then f.set = "Tank" end
    return f
end
Check("but no quest items or gear sets", topUp.tip():find("Items  10    Slots  2", 1, true))
B.Items.Facts = facts
B.Items.QuestsChanged()
bags[0].family = 1
Check("nor anything in a quiver", topUp.tip():find("Items  0    Slots  0", 1, true))
bags[0].family = 32
Check("a herb bag is not one", topUp.tip():find("Items  14    Slots  4", 1, true))
questChanges = questChanges - 1
bags[0] = nil
B.matcher = nil
local function Flush()
    while #timers > 0 do table.remove(timers, 1)() end
end
bankEvents.scripts.OnEvent(bankEvents, "QUEST_ACCEPTED")
Flush()
bankEvents.scripts.OnEvent(bankEvents, "QUEST_REMOVED")
Flush()
Check("open bank refreshes quest flags", questChanges == 3)
bankEvents.scripts.OnEvent(bankEvents, "TRANSMOG_COLLECTION_SOURCE_ADDED")
Flush()
Check("and looks, as it opens and as you learn one", lookChanges == 2)
local function Update(...)
    for _, bag in ipairs({ ... }) do bankEvents.scripts.OnEvent(bankEvents, "BAG_UPDATE", bag) end
    bankEvents.scripts.OnEvent(bankEvents, "BAG_UPDATE_DELAYED")
    Flush()
end
do
    local summary, row = bankBars[1], bankBars[2]
    local buy, sort, switch = buttonsBy["Buy Slots"], buttonsBy["Sort"], buttonsBy["Account"]
    local free, total = summary.free()
    Check("bank starts collapsed with free and total slots", free == 4 and total == 8 and not row.shown
        and summary.list[1] == C.BAG_TOGGLE and bankSearch.relative == bankArrow)
    Check("no missing account button gap", buy.shown and buy.relative == sort)
    bankSearch:SetText("linen")
    bankArrow.click()
    Check("arrow exposes bank slots to the left and preserves search", row.shown and #row.list == 2
        and row.relative == bankArrow and bankSearch.relative == row and bankSearch.text == "linen")
    row.pick(BANK_2, "bank")
    Check("an empty bag cannot filter away the entire bank", not row.only)
    row.pick(BANK_1, "bank")
    Check("equipped bank bag can be selected", row.only == BANK_1)
    summary.pick(C.BAG_TOGGLE, "toggle")
    Check("summary collapses and clears the bag filter", not row.shown and not row.only and bankSearch.relative == bankArrow)
    env.C_Bank.CanViewBank = function() return true end
    B.BankWindow.Relayout()
    Check("buy sits beside the account switch when available", switch.shown and buy.relative == switch)
    switch.click()
    Check("account bank counts only purchased tabs", B.BankWindow.Account() and select(2, summary.free()) == 0)
    Check("the account bank has no Top Up", not buttonsBy["Top Up Bank"].shown)
    Check("no empty expander with zero account tabs", not bankArrow.shown and bankSearch.relative == summary)
    env.C_Bank.CanViewBank = function() return false end
    B.BankWindow.Relayout()
    Check("losing account access returns to the character bank", not B.BankWindow.Account()
        and buy.relative == sort and bankArrow.shown and select(2, summary.free()) == 8)
    env.C_Bank.FetchPurchasedBankTabData = function() return { { ID = BANK_1 }, { ID = BANK_2 } } end
    bankEvents.scripts.OnEvent(bankEvents, "BANK_TABS_CHANGED")
    Flush()
    Check("all slots bought hides the purchase button", not buy.shown and not switch.shown)
end
do
    local stamp = buttons[BANK_1][1].stamp
    bankEvents.scripts.OnEvent(bankEvents, "EQUIPMENT_SETS_CHANGED")
    Flush()
    Check("and is laid out again when one changes", setReads == 2 and buttons[BANK_1][1].stamp ~= stamp)
end
buttons[BANK_2] = nil
bags[BANK_2].size = 4
Update(BANK_2)
Check("bag changes refresh capacity", select(2, bankBars[1].free()) == 12)
Check("a bank bag put in an empty slot is drawn", buttons[BANK_2] ~= nil and #buttons[BANK_2] == 4
    and hidden[BANK_2] == false)
local tall = buttons[BANK_2] and buttons[BANK_2][1].stamp
bags[BANK_2].size = 2
Update(BANK_2)
Check("a smaller bank bag is laid out again", tall ~= nil and buttons[BANK_2][1].stamp ~= tall)
bankArrow.click()
bankBars[2].pick(BANK_2, "bank")
bags[BANK_2].size = 0
Update(BANK_2)
Check("removing a selected bag clears the filter", not bankBars[2].only)
Check("and one taken out is hidden", hidden[BANK_2] == true)

local function InBagOrder()
    local last
    for slot = 1, 8 do
        local b = buttons[BANK_1][slot]
        if b.cat == nil then
            if last and (b.y < last.y or (b.y == last.y and b.x < last.x)) then return false end
            last = b
        end
    end
    return true
end
do
    local strip, follow = 0, nil
    bankEvents.RegisterEvent = function(_, event) if event == "CURSOR_CHANGED" then follow = true end end
    bankEvents.UnregisterEvent = function(_, event) if event == "CURSOR_CHANGED" then follow = nil end end
    B.Tray = { Update = function() strip = strip + 1 end }
    local leave, waits = Layout.Leave, 0
    Layout.Leave = function() waits = waits + 1 end
    local spare = Sec.Add("bank", "Spare", "gladius")
    Put(BANK_1, 2, nil)
    B.BankWindow.Relayout()
    local bank = B.BankWindow.View()
    local header = bank.headers["bag:" .. spare]
    Check("off, the bank follows no cursor and shows an empty section", not follow and strip == 0 and waits == 0
        and header:IsShown())
    values.hideEmpty = true
    B.BankWindow.Relayout()
    Check("on, it does, and hides it", follow and strip == 1 and waits == 1 and not header:IsShown()
        and Layout.Out(bank)[1] == spare)
    bankEvents.scripts.OnEvent(bankEvents, "CURSOR_CHANGED")
    Check("an item picked up shows the strip", strip == 2)
    Update(BANK_1)
    Check("and an update that moves nothing checks both", strip == 3 and waits == 2)
    bank.Redraw()
    Flush()
    Check("the wait ends in one update", strip == 4 and waits == 3)
    strip = 3
    Put(BANK_1, 2, 2488)
    Update(BANK_1)
    Check("an item it takes brings the section back", header:IsShown())
    values.hideEmpty = nil
    B.BankWindow.Relayout()
    Check("off again, it lets go of the cursor", not follow and strip == 4)
    Layout.Leave = leave
    Sec.Remove("bank", spare)
    B.BankWindow.Relayout()
end
-- Bank View: off, one button and one set of choices for both windows; on, the bank's follow the bags' until changed.
do
    local flip, sortTitle, columns, mode = buttonsBy["By Type"], buttonsBy["Sort"], nil, nil
    local byBagWas, byTypeWas = Layout.ByBag, Layout.Categories
    Layout.ByBag = function(_, _, wide) columns, mode = wide, "bag" return 0 end
    Layout.Categories = function(_, _, wide) columns, mode = wide, "type" return 0 end
    values.columns, values.bankColumns, values.bankCategories = 12, 8, true
    B.BankWindow.Relayout()
    Check("off, the bank shows what your bags do", mode == "bag" and columns == 12 and not flip.shown)
    values.bankView, values.bankColumns, values.bankCategories = true, nil, nil
    B.BankWindow.Relayout()
    Check("on, it still does until you change it, and has its own button", mode == "bag" and columns == 12 and flip.shown
        and flip.label.text == "By Type" and buttonsBy["Account"].relative == flip)
    flip.click()
    Check("the button is the bank's alone", mode == "type" and values.categories == false and values.bankCategories == true
        and flip.label.text == "By Bag")
    values.categories = true
    flip.click()
    Check("and works the other way round", mode == "bag" and values.categories == true and values.bankCategories == false)
    values.bankColumns, values.layout, values.bankLayout = 8, "flow", "rows"
    B.BankWindow.Relayout()
    Check("its columns and sections are its own too", columns == 8 and B.ViewSetting("bank", "layout") == "rows"
        and B.ViewSetting("bags", "layout") == "flow" and B.ViewSetting("bags", "columns") == 12)
    Layout.ByBag, Layout.Categories = byBagWas, byTypeWas
    for _, key in ipairs({ "columns", "bankColumns", "bankCategories", "bankView", "layout", "bankLayout" }) do values[key] = nil end
    values.categories = false
    B.BankWindow.Relayout()
    Check("off again, Account sits by Sort", not flip.shown and buttonsBy["Account"].relative == sortTitle)
end
-- The bank's own By Type sections with Hide Empty Sections: the switch brings the other set in, not new sections.
do
    local bank, tray = B.BankWindow.View(), B.Tray
    B.Tray = { Update = function() end }
    values.categories, values.hideEmpty = true, true
    B.Settings.Set("bankView", true)
    local own = B.Categories.For("bank").Add("Spare", "nothing like this")
    local function Shown()
        local header = bank.headers[own]
        return header ~= nil and header:IsShown()
    end
    Check("one just made in the bank shows while empty", Shown())
    Layout.Closed(bank)
    B.BankWindow.Relayout()
    Check("and is hidden when the bank opens again", not Shown())
    B.Settings.Set("bankView", false)
    Check("with the switch off the bank hasn't got it", not B.Categories.Exists(own))
    B.Settings.Set("bankView", true)
    Check("back on, it isn't taken for a new one", B.Categories.For("bank").Exists(own) and not Shown())
    for _, key in ipairs({ "hideEmpty", "bankView", "catBank" }) do values[key] = nil end
    values.categories, B.Tray = false, tray
    B.Categories.SetsChanged()
    B.BankWindow.Relayout()
end
values.fillTopDown = true
local sort = buttonsBy["Sort"]
do
    local bank, byBagWas, draws = B.BankWindow.View(), Layout.ByBag, 0
    Layout.ByBag = function(...)
        draws = draws + 1
        return byBagWas(...)
    end
    sort.scripts.OnClick(sort, "LeftButton")
    Check("a sort dims the bank and keeps the mouse off its items", bank.cover:IsShown() and bank.content.alpha < 1
        and bank.content.padSkip)
    for _ = 1, 200 do
        if ticker.cancelled then break end
        Check("nothing is drawn while it runs", draws == 0)
        ticker.fn()
        sortEvents.onEvent(sortEvents, "BAG_UPDATE_DELAYED")
        Update(BANK_1)
    end
    Check("a sort ends with the main grid in bag order", ticker.cancelled and InBagOrder())
    Check("drawn once", draws == 1)
    Check("and lit again", not bank.cover:IsShown() and bank.content.alpha == 1 and not bank.content.padSkip)
    Layout.ByBag = byBagWas
end

values.sorter = "blizzard"
Reset({ [BANK_1] = 8, [BANK_2] = 0 })
Put(BANK_1, 2, 2488); Put(BANK_1, 6, 118, 2); Put(BANK_1, 8, 858, 3)
B.BankWindow.Relayout()
sort.scripts.OnClick(sort, "LeftButton")
local settle = table.remove(timers)
Put(BANK_1, 6, nil); Put(BANK_1, 1, 118, 2)
Update(BANK_1)
Put(BANK_1, 1, nil); Put(BANK_1, 4, 118, 2)
Update(BANK_1)
settle()
Flush()
Check("and so does the game's sort", InBagOrder())
values.sorter, values.fillTopDown, values.categories = nil, nil, nil

-- Combine Stacks: By Type shows a stackable item once, on its first stack, with the count of all its stacks.
local totals = {}
B.Button.Total = function(button, n) totals[button] = n end
Reset({ [0] = 6 })
Put(0, 1, 118, 5); Put(0, 2, 2488); Put(0, 3, 118, 2); Put(0, 4, 2488); Put(0, 5, 2447, 20)
local typed = Layout.New(NewFrame(), "bags")
local function Tiles(combine)
    env.wipe(totals)
    Layout.Reset(typed)
    Layout.Categories(typed, { 0 }, 10, C.PAD, nil, nil, combine)
    Layout.Done(typed)
    local shown = {}
    for _, button in ipairs(Layout.Placed(typed)) do
        if button.facts then shown[#shown + 1] = button end
    end
    return shown
end
Check("with Combine Stacks off every stack has its own tile", #Tiles(false) == 5 and next(totals) == nil)
local shown = Tiles(true)
local potionTile = buttons[0][1]
Check("on, two stacks of an item show as one tile with their total", #shown == 4 and totals[potionTile] == 7
    and potionTile.stamp == typed.stamp and buttons[0][3].stamp ~= typed.stamp)
Check("items that don't stack keep a tile each", buttons[0][2].stamp == typed.stamp
    and buttons[0][4].stamp == typed.stamp)
Check("a single stack shows its own count", totals[buttons[0][5]] == 20)
local lit, each = {}, B.Grid.Each
B.Grid.Each = function(fn, only)
    for bag, list in pairs(buttons) do
        for _, button in pairs(only[bag] and list or {}) do fn(button, bag) end
    end
end
B.Button.Dim = function(button, dim) lit[button] = not dim end
B.trial = ns.Shared.Search.Matcher("consumables")
Layout.Dim(typed)
Check("a rule being written lights nothing by the name of its section", not lit[potionTile]
    and potionTile.facts.category == "consumables")
B.trial, B.matcher = nil, B.trial
Layout.Dim(typed)
Check("which a search still finds", lit[potionTile] and not lit[buttons[0][2]])
B.matcher, B.Grid.Each = nil, each
Put(0, 1, nil)
Tiles(true)
Check("when the first stack is used up the next one takes its place", buttons[0][3].stamp == typed.stamp
    and totals[buttons[0][3]] == 2)

Put(0, 1, 118, 5)
local bagged = Layout.New(NewFrame(), "bags")
local function Slots(how)
    env.wipe(totals)
    Layout.Reset(bagged)
    if how == "plain" then
        Layout.Plain(bagged, { 0 }, 10, C.PAD, 0, nil, true)
    else
        Layout.ByBag(bagged, { 0 }, 10, C.PAD, nil, nil, true)
    end
    Layout.Done(bagged)
    return buttons[0][3].stamp ~= bagged.stamp and not buttons[0][3]:IsShown() and totals[buttons[0][1]] == 7
end
Check("in By Bag, two stacks of an item show as one tile with their total", Slots("bybag"))
Check("the empty slot after them still has its tile", buttons[0][6].stamp == bagged.stamp)
Check("and so does a single bag's view", Slots("plain"))

-- With sections, a combined item dragged to an empty slot in the main grid shows in that slot, not at the end.
Reset({ [0] = 6 })
Put(0, 1, 2447, 5); Put(0, 2, 2447, 2); Put(0, 3, 2488); Put(0, 5, 4865, 1)
local pinned = Sec.Add("bags", "Herbs", "")
Sec.Pin("bags", 2447, pinned)
local steady = Layout.New(NewFrame(), "bags")
local function Steady()
    env.wipe(totals)
    Layout.Reset(steady)
    Layout.ByBag(steady, { 0 }, 4, C.PAD, nil, nil, true)
    Layout.Done(steady)
end
Steady()
local function Col(slot)
    local button, first = buttons[0][slot], buttons[0][3]
    return button.y == first.y and (button.x - first.x) / STEP
end
Dropped(buttons[0][1], buttons[0][4])
Put(0, 4, 2447, 5); Put(0, 1, nil)
Steady()
Check("a combined item dragged to an empty slot shows in that slot", buttons[0][4].stamp == steady.stamp
    and Col(4) == 1 and totals[buttons[0][4]] == 7)
Check("and its other stack stays hidden", not buttons[0][2]:IsShown())
Put(0, 4, 4865, 1); Put(0, 5, 2447, 5)
Steady()
Check("swapped with the last item, the two trade places", Col(4) == 1 and Col(5) == 2
    and totals[buttons[0][5]] == 7 and buttons[0][4].facts.id == 4865)
Sec.Remove("bags", pinned)

-- A split dropped in another slot leaves the tile where it was, and the tile then goes where it is dragged.
for _, named in ipairs({ false, true }) do
    local how = named and ", with sections" or ""
    local other = named and Sec.Add("bags", "Other", "")
    Reset({ [0] = 6 })
    Put(0, 3, 118, 10)
    local view = Layout.New(NewFrame(), "bags")
    local function Tile()
        env.wipe(totals)
        Layout.Reset(view)
        Layout.ByBag(view, { 0 }, 6, C.PAD, nil, nil, true)
        Layout.Done(view)
        local at
        for slot = 1, 6 do
            local b = buttons[0][slot]
            if b.facts and b.facts.id == 118 and b.stamp == view.stamp then at = at and "two tiles" or slot end
        end
        return at, at and totals[buttons[0][at]]
    end
    local function Drag(from, to)
        Dropped(buttons[0][from], buttons[0][to])
        local at = Tile()
        Check("the tile waits for the bags to show the move" .. how, at == from)
        bags[0][from], bags[0][to] = bags[0][to], bags[0][from]
        return Tile()
    end
    Tile()
    for _, split in ipairs({ 1, 5 }) do
        Put(0, 3, 118, 7); Put(0, split, 118, 3)
        local at, total = Tile()
        Check("a split in slot " .. split .. " leaves the tile in place" .. how, at == 3 and total == 10)
        Put(0, 3, 118, 10); Put(0, split, nil)
        Tile()
    end
    Put(0, 3, 118, 7); Put(0, 5, 118, 3)
    Tile()
    for _, move in ipairs({ { 3, 6 }, { 6, 1 }, { 1, 4 } }) do
        local at, total = Drag(move[1], move[2])
        Check("dragged to slot " .. move[2] .. " the tile shows there" .. how, at == move[2] and total == 10)
    end
    Put(0, 2, 2447, 5); Put(0, 6, 2447, 1)
    Layout.Forget(view)
    Tile()
    local at, total = Drag(4, 2)
    Check("swapped with another combined item, both trade places" .. how, at == 2 and total == 10
        and buttons[0][4].stamp == view.stamp and totals[buttons[0][4]] == 6)
    Put(0, 2, nil)
    at, total = Tile()
    Check("when its stack is used up the next one shows" .. how, at == 5 and total == 3)
    if other then Sec.Remove("bags", other) end
end

-- A tile moves off a stack that is locked, in a mail or a trade, and stays on one that is only being moved.
Reset({ [0] = 8 })
Put(0, 1, 2488); Put(0, 2, 118, 5); Put(0, 4, 118, 4); Put(0, 5, 2447, 20); Put(0, 6, 118, 3)
local mail = Layout.New(NewFrame(), "bags")
local byType = false
local function Lock(...)
    for slot = 1, 8 do if buttons[0][slot] then buttons[0][slot].busy = false end end
    for _, slot in ipairs({ ... }) do buttons[0][slot].busy = true end
end
local function Tile()
    env.wipe(totals)
    Layout.Reset(mail)
    if byType then
        Layout.Categories(mail, { 0 }, 8, C.PAD, nil, nil, true)
    else
        Layout.ByBag(mail, { 0 }, 8, C.PAD, nil, nil, true)
    end
    Layout.Done(mail)
    local at
    for slot = 1, 8 do
        local b = buttons[0][slot]
        if b.facts and b.facts.id == 118 and b.stamp == mail.stamp then at = at and "two tiles" or slot end
    end
    return at, at and totals[buttons[0][at]], at and buttons[0][at]
end
for _, flag in ipairs({ false, true }) do
    byType = flag
    local how = byType and " (By Type)" or " (By Bag)"
    Layout.Forget(mail)
    Lock()
    local at, total, tile = Tile()
    local x, y = tile.x, tile.y
    Check("the tile starts on the first stack" .. how, at == 2 and total == 12)
    Lock(2)
    at, total, tile = Tile()
    Check("that stack attached, the tile is the next one" .. how, at == 4 and total == 12)
    Check("in the same place, so another click attaches that" .. how, tile.x == x and tile.y == y)
    Lock(2, 4)
    at, total, tile = Tile()
    Check("and then the third" .. how, at == 6 and total == 12 and tile.x == x and tile.y == y and not buttons[0][2]:IsShown())
    Lock(2, 4, 6)
    Check("with all of them attached it stays" .. how, Tile() == 6)
    Lock()
    Check("taken out again, it is back on its own stack" .. how, Tile() == 2)

    cursor = { id = 118 }
    Lock(2)
    Check("a stack picked up keeps its tile" .. how, Tile() == 2)
    cursor = nil
    Check("dropped in a mail, the tile moves on" .. how, Tile() == 4)
    cursor = { id = 118 }
    Lock(2, 4)
    Check("and that one keeps it while picked up" .. how, Tile() == 4)
    cursor = nil
    Lock()
    Tile()

    Dropped(buttons[0][2], buttons[0][4])
    Lock(2, 4)
    Check("on its way to another slot, the tile waits" .. how, Tile() == 2)
    Lock()
    Tile()
    Lock(2)
    Check("a move that came to nothing doesn't hold it later" .. how, Tile() == 4)
    Lock()

    Lock(2)
    Tile()
    Put(0, 2, nil)
    Lock()
    at, total = Tile()
    Check("once its stack is sent, the tile stays on the one it moved to" .. how, at == 4 and total == 7)
    Put(0, 2, 118, 5)
    Layout.Rerank(mail)
    Check("closing and opening the bags keeps it there" .. how, Tile() == 4)
    Layout.Forget(mail)
    Check("a sort starts over" .. how, Tile() == 2)

    local seen = {}
    Layout.EachBehind(mail, function(_, bag, slot) seen[#seen + 1] = bag .. ":" .. slot end)
    table.sort(seen)
    Check("the stacks behind the tile can be reached" .. how, table.concat(seen, " ") == "0:4 0:6")
    Check("and the tile stands in for them only" .. how, Layout.Fronts(buttons[0][2], 0, 4)
        and not Layout.Fronts(buttons[0][5], 0, 4) and not Layout.Fronts(buttons[0][2], 0, 5))
    buttons[0][2]:Hide()
    seen = {}
    Layout.EachBehind(mail, function() seen[1] = true end)
    Check("but not when the tile is folded away" .. how, #seen == 0)
end
Layout.Reset(mail)
Layout.ByBag(mail, { 0 }, 8, C.PAD, nil, nil, false)
Check("turned off, nothing is behind anything", not Layout.Fronts(buttons[0][2], 0, 4) and buttons[0][4]:IsShown())

print(("PASS bag sections: %d checks"):format(checks))
