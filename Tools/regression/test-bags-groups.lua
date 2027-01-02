-- Loads the Bags module's groups and splits (NaowhForever_Bags/Rules/Groups.lua, Rules/Splits.lua) with its real
-- categories, layout and menus on stub bags and buttons, and checks: a group keeps its sections together under one
-- title, in every layout; moving a section stays inside its group and moving a group takes all of it; dragging one
-- section onto another, or onto a group's title, joins that group; a group folds to its title and count, closes with
-- a line before a section outside it, and goes away with its last section; grouping never changes what a rule takes;
-- a split shows a part per kind, slot or quality that folds on its own and pins to the whole section; gear sets
-- follow Gear Sets into its group; what a deleted section or group had doesn't pass to the next one; a pinned item
-- takes a new place only in its own part; and Reset undoes both. And New's title has a Clear link while something
-- under it is new, which clears what that title shows. And a title's menu moves everything under it, with the real
-- mover: only that section, part or group, to whatever is open, asking before it sells and never selling a gear set's
-- items. And Category Size sizes the titles: no title covers another or an item at any size, in any layout, and at
-- the default nothing moves. And with the bank's sections its own, its titles, menus, drops and folds are the bank's.
-- Run from the repo root: lua Tools/regression/test-bags-groups.lua
local checks = 0
local function Check(label, ok) assert(ok, label); checks = checks + 1 end
local function noop() end

local Widget = {}
Widget.__index = function(_, key)
    return Widget[key] or (type(key) == "string" and key:find("^%u") and noop or nil)
end
local function New(parent) return setmetatable({ parent = parent, shown = true, scripts = {}, text = "" }, Widget) end
function Widget:SetText(text) self.text = text end
function Widget:GetUnboundedStringWidth() return #self.text * 6 * (self.points or 11) / 11 end
function Widget:SetFont(_, points) self.points = points end
function Widget:SetTextColor(r, g, b) self.color = r .. "," .. g .. "," .. b end
function Widget:SetColorTexture(r, g, b, a) self.color = r .. "," .. g .. "," .. b .. "," .. a end
function Widget:SetWidth(width) self.width = width end
function Widget:SetHeight(height) self.height = height end
function Widget:SetScript(name, fn) self.scripts[name] = fn end
function Widget:Show() self.shown = true end
function Widget:Hide() self.shown = false end
function Widget:SetShown(on) self.shown = on end
function Widget:GetParent() return self.parent end
function Widget:IsShown() return self.shown end
function Widget:IsMouseOver() return self.over == true end
function Widget:SetPoint(_, _, _, x, y) self.x, self.y = x, y end
function Widget:CreateTexture() return New(self) end

local values, listeners, prompts, menus = {}, {}, {}, {}
local color = { r = 1, g = 1, b = 1 }
local function Entry()
    local entry = { rows = {} }
    function entry:CreateButton(name, fn)
        local row = Entry()
        row.click = fn
        self.rows[name] = row
        return row
    end
    entry.CreateRadio = function(self, name, on, fn)
        local row = self:CreateButton(name, fn)
        row.on = on
        return row
    end
    entry.CreateCheckbox = entry.CreateRadio
    entry.CreateTitle, entry.CreateDivider = noop, noop
    function entry:SetEnabled(on) self.enabled = on end
    function entry:SetTooltip(fill) self.tip = fill end
    return entry
end
local sets, account = {}, {}
local place, used, asked
local function At(name) return { IsShown = function() return place == name end, IsVisible = function() return place == name end } end
local ns = {
    Print = noop, Confirm = function(text, yes) asked = { text = text, yes = yes } end,
    L = function(s) return s end,
    AccountSettings = function() return account end,
    THEME = { accent = color, muted = color, fg = color },
    FEATURES = { bags = {} },
    Font = function(parent, points)
        local text = New(parent)
        text.points = points
        return text
    end,
    UIFontPath = function() return "font" end,
    Hairline = function(line) return line end,
    PromptText = function(_, _, _, fn) prompts[#prompts + 1] = fn end,
    ContextMenu = function(owner, fill)
        menus[#menus + 1] = Entry()
        fill(owner, menus[#menus])
    end,
    UI = { HideWidgetTooltip = noop, ModuleSettings = function(_, defaults)
        local S = {}
        function S.Get(k) if values[k] == nil then return defaults[k] end return values[k] end
        function S.Raw(k) return values[k] end
        function S.DB() return values end
        function S.Set(k, v) values[k] = v for _, fn in ipairs(listeners) do fn(k, v) end end
        function S.OnChange(fn) listeners[#listeners + 1] = fn end
        return S
    end },
    Shared = { Bags = {}, Style = { SMALL_SIZE = 11, TEXT_SIZE = 12 }, Parts = {
        Coins = function(copper) return copper .. "c" end,
        Link = function(parent, click)
            local link = New(parent)
            link.click = click
            return link
        end,
        SetLink = function(link, text) link.text = text end } },
}
local KINDS = { ["7:9"] = "Herb", ["7:7"] = "Metal & Stone", ["0:1"] = "Potion" }
local function Copy(t)
    local out = {}
    for k, v in pairs(t) do out[k] = type(v) == "table" and Copy(v) or v end
    return out
end
local env = setmetatable({
    CopyTable = Copy,
    _G = { NaowhForever = ns, INVTYPE_CHEST = "Chest", INVTYPE_ROBE = "Chest", INVTYPE_HEAD = "Head",
        ITEM_QUALITY1_DESC = "Common", ITEM_QUALITY2_DESC = "Uncommon" },
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    CreateFrame = function(_, _, parent) return New(parent) end,
    GetCursorInfo = noop, GameTooltip = New(), C_AddOns = { IsAddOnLoaded = noop }, InCombatLockdown = noop, HasSendMailItem = noop,
    MerchantFrame = At("vendor"), SendMailFrame = At("mail"), TradeFrame = At("trade"), C_Timer = { After = noop },
    ItemLocation = { CreateFromBagAndSlot = function(_, _, slot) return slot end },
    C_Item = { GetItemClassInfo = function(id) return id == 4 and "Armor" or nil end,
        GetItemSubClassInfo = function(id, sub) return KINDS[id .. ":" .. sub] end,
        GetItemGUID = function(slot) return slot end },
    C_Container = { GetContainerNumFreeSlots = function() return 0, 0 end },
    Enum = { BagIndex = setmetatable({}, { __index = function() return 0 end }),
        ItemClass = { Consumable = 0, Container = 1, Weapon = 2, Armor = 4, Reagent = 5, Projectile = 6,
            Tradegoods = 7, Recipe = 9, Quiver = 11, Questitem = 12, Key = 13 } },
}, { __index = _G })
local function Load(path)
    local chunk = assert(loadfile(path))
    setfenv(chunk, env)
    chunk()
end
Load("Shared/Game/Search.lua")
Load("NaowhForever_Bags/Bags.lua")
Load("NaowhForever_Bags/Constants.lua")
Load("Shared/Game/Bags.lua")
Load("NaowhForever_Bags/Rules/Lock.lua")
local B, C = ns.Bags, ns.Bags.C
for _, file in ipairs({ "Checks", "Groups", "Splits", "Categories", "Sections" }) do
    Load("NaowhForever_Bags/Rules/" .. file .. ".lua")
end
local Cat, Groups, Splits = B.Categories, B.Groups, B.Splits
B.Items = { SetNames = function() return sets end, Fresh = function(f) return f end, Facts = noop }

local STEP, GAP = 41, 4
local bag = {}
local function Item(facts)
    local button = New()
    button.facts, button.slot = facts, #bag + 1
    button.GetParent = function() return { GetID = function() return 0 end } end
    button.GetID = function() return button.slot end
    facts.count, facts.name = facts.count or 1, facts.name or "item"
    bag[#bag + 1] = button
    return button
end
local Dropped
B.Button = { Free = noop, Total = noop, Held = noop, Take = noop, OnDrop = function(fn) Dropped = fn end,
    OnMenu = noop, Draw = function(button) return button.facts ~= nil end }
env.C_Container.GetContainerNumSlots = function() return #bag end
env.C_Container.GetContainerItemInfo = function(_, slot) return {} end
env.C_Container.UseContainerItem = function(_, slot) used[#used + 1] = bag[slot].facts.name end
B.Items.Facts = function(_, slot) return bag[slot].facts end
Load("NaowhForever_Bags/Rules/Mover.lua")
local Mover = B.Mover
local cleared
B.News = { Clear = function(bags, ids) cleared = { bags = bags, ids = ids } end }
local retint
B.Themes = { Header = function() return values.categoryColor or color end, OnChange = function(fn) retint = fn end }
B.Haul, B.Sorter = {}, { Running = noop }
B.Grid = {
    Step = function() return STEP end, Holder = noop, Hide = noop, HideFrom = noop,
    Size = function() return #bag end, Free = function() return 0 end,
    Slot = function(_, slot) return bag[slot] end, At = function(_, slot) return bag[slot] end,
    Width = function(c) return c > 0 and c * STEP - GAP or 0 end,
    Height = function(r) return r > 0 and r * STEP - GAP or 0 end,
    Put = function(button, _, left, top) button.x, button.top, button.shown = left, top, true end,
    Each = function(fn) for i, button in ipairs(bag) do if button.shown then fn(button, 0, i) end end end,
}
Load("NaowhForever_Bags/View/Layout.lua")
B.RuleEditor, B.Share = {}, { Sections = function() return {} end }
B.Window = { Move = Mover.Run, Relayout = noop }
B.BankWindow = { IsOpen = function() return place == "bank" end }
Load("NaowhForever_Bags/UI/Menus.lua")
local Layout = B.Layout

local herb = Item({ id = 2447, classID = 7, subclassID = 9, type = "trade goods", subtype = "herb", quality = 1, count = 5 })
local bar = Item({ id = 2840, classID = 7, subclassID = 7, type = "trade goods", subtype = "metal & stone", quality = 1 })
local potion = Item({ id = 118, classID = 0, subclassID = 1, type = "consumable", subtype = "potion", quality = 1 })
local robe = Item({ id = 1, classID = 4, subclassID = 1, equipLoc = "INVTYPE_ROBE", type = "armor", quality = 2 })
local chest = Item({ id = 2, classID = 4, subclassID = 4, equipLoc = "INVTYPE_CHEST", type = "armor", quality = 2 })
local helm = Item({ id = 3, classID = 4, subclassID = 4, equipLoc = "INVTYPE_HEAD", type = "armor", quality = 1 })

local view = Layout.New(New(), "bags")
local function Draw(layout, combine)
    values.layout = layout or "rows"
    Layout.Reset(view)
    local height = Layout.Categories(view, { 0 }, 10, 0, nil, nil, combine)
    Layout.Done(view)
    return height
end
local function Head(key)
    local header = view.headers[key]
    return header and header.shown and header or nil
end
local function Y(key) return -Head(key).y end
local function Ids()
    local out = {}
    for i, c in ipairs(Cat.Ordered()) do out[i] = c.id end
    return table.concat(out, ",")
end
local function Menu(id, header)
    B.SectionMenu(header or { view = view }, id)
    return menus[#menus].rows
end
local ROW = C.LABEL_H + STEP - GAP + C.SECTION_GAP

local plain = Draw()
Check("three sections in three rows, with nothing grouped or split", Head("gear") and Head("consumable") and Head("trade")
    and plain == 3 * ROW - C.SECTION_GAP and values.catGroups == nil and values.catSplit == nil)

Menu("trade")["Group"].rows["New Group..."].click()
prompts[#prompts]("  Mats ")
local mats = Groups.Of("trade")
Check("New Group puts the section in it", mats and Groups.Name(mats) == "Mats" and #Groups.List() == 1)
Cat.SetGroup("consumable", mats)
Check("a section that joins goes after the others in it", Ids():find("trade,consumable", 1, true))
local height = Draw()
Check("the group's title is above both", Head("group:" .. mats).text.text == "Mats" and Y("group:" .. mats) < Y("trade")
    and Y("trade") < Y("consumable") and Y("gear") < Y("group:" .. mats))
Check("and takes one line", height == plain + C.LABEL_H and not Head("end:" .. mats))

Cat.MoveBy("consumable", -1)
Check("Move Up inside a group", Ids():find("consumable,trade", 1, true) and Groups.Of("consumable") == mats)
Cat.MoveBy("consumable", -1)
Check("stops at its top", Ids():find("consumable,trade", 1, true) and Groups.Of("consumable") == mats)
Cat.MoveTo(mats, 1)
Check("moving the group takes all of it", Ids():find("^consumable,trade,new,"))
Draw()
Check("a line closes the group before a section outside it", Head("end:" .. mats) and Y("trade") < Y("end:" .. mats)
    and Y("end:" .. mats) < Y("gear") and Head("end:" .. mats).cat == nil)
for _, layout in ipairs({ "flow", "columns" }) do
    Draw(layout)
    Check("the group stays together in " .. layout, Y("group:" .. mats) < Y("consumable") and Y("trade") < Y("gear")
        and potion.top < robe.top and herb.top < robe.top)
end

Cat.SetFolded(mats, true)
herb.shown, potion.shown = true, true
height = Draw()
Check("folded, only its title and count show", Head("group:" .. mats).text.text == "Mats (3)" and not Head("trade")
    and not herb.shown and not potion.shown and robe.shown)
Check("and it takes less room", height < plain)
Cat.SetFolded(mats, false)

local function Drag(from, onto)
    Draw()
    Head(onto).over = true
    Head(from).scripts.OnDragStart(Head(from))
    Head(from).scripts.OnDragStop(Head(from))
    view.headers[onto].over = nil
end
Drag("gear", "group:" .. mats)
Check("dragging a section onto the group's title adds it, last", Groups.Of("gear") == mats
    and Ids():find("^consumable,trade,gear,"))
Drag("gear", "consumable")
Check("dragging inside the group reorders it", Ids():find("^gear,consumable,trade,"))
Cat.SetGroup("gear", nil)
Check("leaving puts it right after the group", Groups.Of("gear") == nil and Ids():find("^consumable,trade,gear,"))
Drag("gear", "trade")
Check("dragging onto a section in a group joins it there", Groups.Of("gear") == mats and Ids():find("^consumable,gear,trade,"))
Cat.SetGroup("gear", nil)
Drag("trade", "gear")
Check("and dragging onto one outside leaves it", Groups.Of("trade") == nil and Groups.Of("consumable") == mats)
Cat.SetGroup("trade", mats)
Drag("group:" .. mats, "gear")
Check("a dragged group moves whole", Ids():find("gear,consumable,trade", 1, true))

local cheap = Cat.Add("Cheap", "type:trade")
local herbs = Cat.Add("Herbs", "type:herb")
Check("the newest rule is checked first", Cat.Of(herb.facts) == herbs and Cat.Of(bar.facts) == cheap)
Cat.SetGroup(herbs, mats)
Check("and still is once it is in a group below", Cat.Of(herb.facts) == herbs and Cat.Of(bar.facts) == cheap
    and Cat.Index(cheap) < Cat.Index(herbs))
Cat.Remove(cheap)
Cat.Remove(herbs)
Check("a deleted section leaves its group", values.catGroup[herbs] == nil and Groups.Exists(mats))

sets = { "Tank" }
values.splitSets = true
Cat.SetsChanged()
Cat.SetGroup("sets", mats)
Check("a gear set follows Gear Sets into its group", Groups.Of("set:Tank") == mats)
Cat.SetGroup("set:Tank", nil)
Check("until you take it out", Groups.Of("set:Tank") == nil and Groups.Of("sets") == mats)
Cat.SetGroup("sets", nil)
values.catGroup["set:Tank"] = nil
Cat.MoveTo("set:Tank", 1)
Cat.SetGroup("sets", mats)
Check("joining a group further down leaves the group where it is, with the sets at its end",
    Ids():find("^gear,consumable,trade,set:Tank,sets,"))
Cat.SetGroup("sets", nil)
Check("and leaving takes them out right after it", Ids():find("consumable,trade,set:Tank,sets", 1, true)
    and Groups.Of("set:Tank") == nil)
Cat.NewGroup("Outfits", "sets")
Check("a new group starts with them too, in place", Ids():find("consumable,trade,set:Tank,sets", 1, true)
    and Groups.Of("set:Tank") == Groups.Of("sets"))
Cat.SetGroup("sets", nil)
sets, values.splitSets = {}, nil
Cat.SetsChanged()

B.GroupMenu({ view = view }, mats)
menus[#menus].rows["Rename"].click()
prompts[#prompts]("Materials")
Check("a group renames", Groups.Name(mats) == "Materials")
menus[#menus].rows["Ungroup"].click()
Check("Ungroup keeps the sections and drops the group", #Groups.List() == 0 and Groups.Of("trade") == nil and Cat.Exists("trade"))
Cat.NewGroup("Solo", "trade")
Cat.SetGroup("trade", nil)
Check("a group goes away with its last section", #Groups.List() == 0)
Cat.NewGroup("Solo", "trade")
local solo = Groups.Of("trade")
Cat.SetFolded(solo, true)
Cat.SetGroup("trade", nil)
Cat.NewGroup("Next", "trade")
Check("the next group doesn't start folded", Groups.Of("trade") == solo and not Cat.Folded(solo))
Cat.SetGroup("trade", nil)
Cat.NewGroup("   ", "trade")
Check("a group needs a name", #Groups.List() == 0 and Groups.Of("trade") == nil)

Menu("trade")["Split Up"].rows["By Kind"].click()
Draw()
Check("split by kind, a part each", Head("trade>709").text.text == "Herb" and Head("trade>707").text.text == "Metal & Stone"
    and not Head("trade") and Y("trade>707") < Y("trade>709"))
Check("whose items still belong to the section", herb.cat == "trade" and bar.cat == "trade" and Cat.Of(herb.facts) == "trade")
Check("and whose title names both", Head("trade>709").store.Name(Head("trade>709")) == "Trade Goods: Herb")
Head("trade>709").scripts.OnClick(Head("trade>709"), "LeftButton")
herb.shown = true
Draw()
Check("a part folds on its own", Head("trade>709").text.text == "Herb (1)" and not herb.shown and bar.shown)
Cat.SetFolded("trade", true)
Draw()
Check("the section folds whole", Head("trade").text.text == "Trade Goods (2)" and not Head("trade>707"))
Cat.SetFolded("trade", false)
Draw()
Head("trade>707").store.Pin(Head("trade>707"), potion.facts.id)
Check("an item dropped on a part is pinned to the section", Cat.PinOf(118) == "trade")
Cat.Pin(118, nil)

B.Lock.Set(potion.facts.id, true)
Cat.Pin(potion.facts.id, "trade")
Splits.Set("trade", "kind")
Draw()
Dropped(potion, herb)
Check("a pinned item dropped in another part keeps its place", herb.spot == 1 and Cat.Spot(potion.facts.id) == nil)
Dropped(potion, potion)
Check("and takes one in its own", Cat.Spot(potion.facts.id) == 1)
B.Lock.Set(potion.facts.id, false)
Cat.Pin(potion.facts.id, nil)

local parted = Cat.Add("Parted", "type:trade")
Splits.Set(parted, "kind")
Cat.SetFolded(parted .. ">709", true)
Cat.Remove(parted)
Check("a new section isn't split like the deleted one whose id it takes", Cat.Add("Whole", "type:trade") == parted
    and Splits.Of(parted) == nil and not Cat.Folded(parted .. ">709"))
Cat.Remove(parted)
Splits.Set("gear", "slot")
Cat.SetFolded("gear>5", true)
Splits.Set("gear", "quality")
Check("a part folded in one split isn't folded in another", not Cat.Folded("gear>5"))

Splits.Set("gear", "slot")
Draw()
Check("split by slot, a robe goes with chests", Head("gear>5").text.text == "Chest" and Head("gear>1").text.text == "Head"
    and robe.top == chest.top and helm.top < robe.top)
Splits.Set("gear", "quality")
Draw("flow", true)
Check("split by quality, best first", Head("gear>5").text.text == "Uncommon" and Head("gear>6").text.text == "Common"
    and Head("gear>5").x < Head("gear>6").x)
values.catSplit.gear = "nonsense"
Draw()
Check("a split it doesn't know is no split", Splits.Of("gear") == nil and Head("gear"))
Splits.Set("gear", "slot")

Cat.NewGroup("All", "gear")
Cat.SetGroup("trade", Groups.Of("gear"))
Draw()
Check("a split section sits in a group in parts", Head("gear>5") and Head("trade>707")
    and Y("group:" .. Groups.Of("gear")) < Y("gear>1"))
Cat.Reset()
Draw()
Check("Reset undoes groups and splits", #Groups.List() == 0 and Splits.Of("trade") == nil and Head("trade") and Head("gear")
    and Ids():find("^new,quest,sets,gear,"))

Check("with nothing new there is no Clear link", not Head("new") and not (view.headers.gear.clear))
herb.facts.new, potion.facts.new = true, true
Cat.Pin(bar.facts.id, "new")
Draw("flow")
local new = Head("new")
Check("New has a Clear link beside its title", new.clear.shown and new.clear.text == "Clear")
new.clear.click(new.clear)
Check("which clears what is new under it, and nothing pinned there", cleared.bags == view.bags
    and cleared.ids[herb.facts.id] and cleared.ids[potion.facts.id] and not cleared.ids[bar.facts.id])
cleared = nil
Menu("new", new)["Clear New Items"].click()
Check("its menu does the same", cleared.ids[herb.facts.id] and not cleared.ids[bar.facts.id])
Check("no other section's menu has it", Menu("trade")["Clear New Items"] == nil)
bar.facts.new, potion.facts.new = nil, nil
Cat.Pin(bar.facts.id, nil)
Draw("flow")
Check("one new item still leaves room for the link", robe.top == herb.top and robe.x - herb.x == (C.MIN_SECTION + 1) * STEP)
Cat.Pin(bar.facts.id, "new")
herb.facts.new = nil
Draw("flow")
Check("with nothing new left the link goes, and what is pinned stays", Head("new") and not Head("new").clear.shown)
Cat.Pin(bar.facts.id, nil)

values.enabled = true
for name, item in pairs({ herb = herb, bar = bar, potion = potion, robe = robe, chest = chest, helm = helm }) do
    item.facts.name, item.facts.price, item.facts.complete = name, 10, true
end
local function Tip(row)
    local lines = {}
    row.tip({ SetText = noop, AddLine = function(_, text) lines[#lines + 1] = text end })
    return lines[1]
end
local function Click(row)
    used, asked = {}, nil
    row.click()
    return table.concat(used, " ")
end
Draw()
local row = Menu("trade", Head("trade"))["Move All"]
Check("with nothing open there is nowhere to move a section, and it says what to open", row.enabled == false
    and Tip(row):find("^Open a vendor"))
place = "bank"
row = Menu("trade", Head("trade"))["Deposit All"]
Check("at the bank it deposits the section and nothing else", row.enabled and Tip(row):find("Items  6    Slots  2")
    and Click(row) == "herb bar")
herb.facts.locked = true
Check("a protected item stays", Click(Menu("trade", Head("trade"))["Deposit All"]) == "bar")
bar.facts.locked = true
Check("a section with nothing to move has the row greyed", Menu("trade", Head("trade"))["Deposit All"].enabled == false)
herb.facts.locked, bar.facts.locked = nil, nil
view.kind = "bank"
Check("in the bank window it withdraws", Click(Menu("trade", Head("trade"))["Withdraw All"]) == "herb bar")
view.kind = "bags"
place = "mail"
bar.facts.soulbound = true
Check("mail leaves what is soulbound", Click(Menu("trade", Head("trade"))["Attach All"]) == "herb")
bar.facts.soulbound = nil

place, robe.facts.set = "vendor", "tank"
row = Menu("gear", Head("gear"))["Sell All"]
Check("selling asks first, with the count and the price", Click(row) == ""
    and asked.text == "Sell everything in Equipment (2) for 20c? Protected items and gear sets stay.")
asked.yes()
Check("then sells the section but not a gear set's items", table.concat(used, " ") == "chest helm")
place = nil
asked.yes()
Check("a question answered after the vendor closed sells nothing", #used == 2)
robe.facts.set, helm.facts.complete = nil, false
place = "vendor"
Click(Menu("gear", Head("gear"))["Sell All"])
Check("a price it doesn't know yet is left out", asked.text:find("(3)?", 1, true) and not asked.text:find("0c", 1, true))
helm.facts.complete = true

place = "bank"
Splits.Set("trade", "kind")
Draw()
Check("a part's menu moves the part and names it",
    Click(Menu("trade", Head("trade>709"))["Deposit All: Herb"]) == "herb")
Cat.SetFolded("trade", true)
Draw()
Check("folded whole, it moves the whole section", Click(Menu("trade", Head("trade"))["Deposit All"]) == "herb bar")
Cat.SetFolded("trade", false)
Cat.NewGroup("Mats", "trade")
Cat.SetGroup("consumable", Groups.Of("trade"))
Draw()
B.GroupMenu(Head("group:" .. Groups.Of("trade")), Groups.Of("trade"))
Check("a group moves every section in it", Click(menus[#menus].rows["Deposit All"]) == "herb bar potion")
local stuff = Cat.Add("Trade Goods", "trade")
for _, item in ipairs(bag) do item.facts.category = "trade goods" end
Check("a rule sees no item's section as text, as when it is drawn", Cat.Under(potion.facts) == "consumable"
    and Cat.Under(herb.facts) == stuff and potion.facts.category == "trade goods")
Cat.Remove(stuff)

values.categories = false
local mine = B.Sections.Add("bags", "Herbs", "type:herb")
B.BagSectionMenu({ view = view, kind = "bags" }, "bags", mine)
Check("a By Bag section moves the same way", Click(menus[#menus].rows["Deposit All"]) == "herb")
view.unseen[0] = true
B.BagSectionMenu({ view = view, kind = "bags" }, "bags", mine)
Check("but nothing from a bag the window hides", menus[#menus].rows["Deposit All"].enabled == false)

values.categories, view.unseen[0], place = nil, nil, nil
local BIG, COLUMNS = 18, 10
local EDGE = view.pad + COLUMNS * STEP
local TITLES = { "Ore", "Consumables and Food", "Reagents", "Things to Sell Later On" }
local function Shot()
    local out = {}
    for key, header in pairs(view.headers) do
        if header.shown then
            out[#out + 1] = ("%s %s %s %s %s %s"):format(key, header.x, header.y, header.width, header.height, header.text.points)
        end
    end
    for i, button in ipairs(bag) do
        if button.shown then out[#out + 1] = ("%d %s %s"):format(i, button.x, button.top) end
    end
    table.sort(out)
    return table.concat(out, ";")
end
local function Rects()
    local out = {}
    for key, header in pairs(view.headers) do
        if header.shown then
            out[#out + 1] = { key = key, l = header.x, r = header.x + header.width, t = -header.y, b = -header.y + header.height,
                title = true, line = key:find("^end:") }
        end
    end
    for i, button in ipairs(bag) do
        if button.shown then
            out[#out + 1] = { key = i, l = button.x, r = button.x + STEP - GAP, t = button.top, b = button.top + STEP - GAP }
        end
    end
    return out
end
local function Clash()
    local rects = Rects()
    for i, a in ipairs(rects) do
        for j = i + 1, #rects do
            local b = rects[j]
            if (a.title or b.title) and not (a.line and b.title or b.line and a.title) and a.l < b.r and b.l < a.r and a.t < b.b and b.t < a.b then
                return a.key .. " over " .. b.key
            end
        end
    end
end

for _, name in ipairs(TITLES) do Cat.Add(name, "id:" .. #name) end
local ids = Cat.Ordered()
math.randomseed(11)
for run = 1, 60 do
    for i, button in ipairs(bag) do button.facts.id = 5000 + run * 100 + i end
    for _, button in ipairs(bag) do Cat.Pin(button.facts.id, ids[math.random(#ids)].id) end
    for _, cat in ipairs(ids) do Cat.SetFolded(cat.id, math.random(4) == 1) end
    values.foldEmpty = math.random(2) == 1
    for _, layout in ipairs({ "flow", "columns", "rows" }) do
        values.categorySize = nil
        local usual = Draw(layout)
        local before = Shot()
        for _, points in ipairs({ 12, 15, BIG }) do
            values.categorySize = points
            local tall = Draw(layout)
            local clash = Clash()
            Check(("run %d, %s at %d: %s"):format(run, layout, points, clash or ""), not clash)
            Check("bigger titles take more room", layout ~= "rows" or tall > usual)
            for key, header in pairs(view.headers) do
                if header.shown and key:find("^end:") then
                    Check("a group's closing line stays off the title below", header.height == C.LABEL_H)
                elseif header.shown then
                    local step = key:find("^group:") and 1 or 0
                    Check("every title has the size", header.text.points == points + step and header.height == C.LABEL_H + points - 11)
                    Check("whole in Flow and Rows", layout == "columns"
                        or header.width >= header.text:GetUnboundedStringWidth())
                    Check("and inside the window", header.x + header.width <= EDGE)
                end
            end
        end
        values.categorySize = 8
        Check("smaller titles move nothing", Draw(layout) == usual)
        for _, header in pairs(view.headers) do
            Check("and keep their row", not header.shown or header.height == C.LABEL_H)
        end
        values.categorySize = nil
        Check("and back at the default it is as it was", Draw(layout) == usual and Shot() == before)
    end
end
values.categorySize = BIG
Check("a title outside the sections grows too", Layout.Section(view, "keyring", "Keyring", 0) == C.LABEL_H + BIG - 11)
values.categorySize = nil
Check("and is the usual height again", Layout.Section(view, "keyring", "Keyring", 0) == C.LABEL_H
    and view.headers.keyring.text.points == 11)

for _, cat in ipairs(ids) do Cat.SetFolded(cat.id, false) end
local left, right = Cat.Add("Leftovers From Fishing", "id:1"), Cat.Add("Right", "id:2")
for i, button in ipairs(bag) do
    button.facts.id = 9000 + i
    Cat.Pin(button.facts.id, i == 1 and right or left)
end
Cat.MoveTo(right, 1)
Cat.MoveTo(left, 1)
values.categorySize = BIG
local function Pair(name, items)
    Cat.Rename(left, name)
    for i, button in ipairs(bag) do Cat.Pin(button.facts.id, i <= items and left or right) end
    Draw("flow")
    return Head(right).x - Head(left).x, Head(left).text:GetUnboundedStringWidth() + 8
end
for letters = 1, 24 do
    local apart, need = Pair(("x"):rep(letters), 1)
    local steps = math.max(2, math.ceil(need / STEP))
    local fits = steps + #bag - 1 <= COLUMNS
    Check("a title of " .. letters .. " letters keeps the next just clear of it",
        apart == (fits and steps * STEP or 0) and (not fits or apart >= need))
end
values.categorySize = nil
Check("at the default the next section starts where it always did", Pair(("x"):rep(24), 1) == 2 * STEP)

for _, points in ipairs({ 11, BIG }) do
    values.categorySize = points
    for _, letters in ipairs({ 10, 20, 40 }) do
        Pair(("x"):rep(letters), 1)
        Draw("columns")
        local text = Head(left).text:GetUnboundedStringWidth()
        local room = (math.floor((COLUMNS + 1) / 2)) * STEP - 8
        local want = points == 11 and text or math.min(text, room)
        Check(("Columns, %d letters at %d: cut only at its column"):format(letters, points),
            Head(left).width == math.max(STEP - GAP, want))
    end
end
values.categorySize = nil

local group = Cat.NewGroup("Folded", left) or Groups.Of(left)
Cat.SetGroup(right, nil)
Cat.SetFolded(group, true)
for _, points in ipairs({ 11, BIG }) do
    values.categorySize = points
    Draw("rows")
    Check("a folded group leaves a gap under its title at " .. points,
        Y("end:" .. group) - Y("group:" .. group) >= C.LABEL_H + points - 11)
end
Cat.SetFolded(group, false)
values.categorySize = nil
for _, layout in ipairs({ "flow", "columns", "rows" }) do
    for _, button in ipairs(bag) do button.facts.new = true Cat.Pin(button.facts.id, nil) end
    Draw(layout)
    Check("New has its Clear link in " .. layout, Head("new") and Head("new").clear and Head("new").clear.shown)
    view.headers.new.clear:Hide()
end
for _, button in ipairs(bag) do button.facts.new = nil end

values.categoryColor = nil
Draw("rows")
local placed = Shot()
values.categoryColor = { r = 1, g = 0, b = 0.5 }
retint()
local tinted, lines = 0, 0
for _, header in pairs(view.headers) do
    Check("a new Category Color shows at once on every title", header.text.color == "1,0,0.5")
    tinted = tinted + 1
    if header.line then
        lines = lines + 1
        Check("and on a group's lines", header.line.color == "1,0,0.5,0.35")
    end
end
Check("without a new layout", tinted > 0 and lines > 0 and Shot() == placed)
Draw("rows")
Check("and stays when drawn again", Head("group:" .. group).text.color == "1,0,0.5")
for _, header in pairs(view.headers) do if header.line then header.line.color = nil end end
Draw("rows")
Check("a line is drawn in it too", Head("group:" .. group).line.color == "1,0,0.5,0.35")
Head("group:" .. group).scripts.OnDragStart(Head("group:" .. group))
color = { r = 0, g = 1, b = 0 }
ns.THEME.accent = color
retint()
Check("the title being dragged stays lit", Head("group:" .. group).text.color == "0,1,0")
Head("group:" .. group).scripts.OnDragStop(Head("group:" .. group))
Check("until it is let go", Head("group:" .. group).text.color == "1,0,0.5")
values.categoryColor = nil

local bags, bankView = view, Layout.New(New(), "bank")
for _, button in ipairs(bag) do Cat.Pin(button.facts.id, nil) end
B.Settings.Set("bankView", true)
local Bank = Cat.For("bank")
local vault = Bank.Add("Vault", "type:consumable | type:trade")
local function Show(v)
    view = v
    Draw("rows")
end
Show(bankView)
Check("the bank draws its own section", Head(vault) and Head(vault).text.text == "Vault" and not Head("trade")
    and potion.cat == vault and potion.facts.category == "vault")
local opened = {}
B.RuleEditor.Type = function(kind, id) opened[#opened + 1] = kind .. ":" .. tostring(id) end
local rows = Menu(vault, Head(vault))
rows["Edit Section..."].click()
rows["New Section..."].click()
Check("its menu edits the bank's and adds to them", table.concat(opened, ",") == "bank:" .. vault .. ",bank:nil")
rows["Split Up"].rows["By Quality"].click()
rows["Group"].rows["New Group..."].click()
prompts[#prompts]("Stores")
Check("splits and groups them", Bank.Splits.Of(vault) == "quality" and Bank.Groups.Name(Bank.Groups.Of(vault)) == "Stores")
Show(bankView)
local garage = Head("group:" .. Bank.Groups.Of(vault))
Check("the group's title shows there", garage and garage.text.text == "Stores")
garage.store.Fold(garage)
Check("and folds there only", Bank.Folded(Bank.Groups.Of(vault)) and not Cat.Folded(Bank.Groups.Of(vault)))
garage.store.Fold(garage)
garage.store.Menu(garage)
menus[#menus].rows["Ungroup"].click()
Show(bankView)
local gearHead = Head("gear")
gearHead.store.Pin(gearHead, potion.facts.id)
Check("an item dropped on the bank's title is pinned in the bank", Bank.PinOf(potion.facts.id) == "gear"
    and Cat.PinOf(potion.facts.id) == nil)
Show(bags)
Check("your bags still draw theirs", not (Head(vault) and Head(vault).text.text == "Vault") and potion.cat ~= vault
    and potion.cat ~= "gear")
rows = Menu("consumable")
rows["New Section..."].click()
Check("and their menu is theirs", opened[#opened] == "bags:nil")
B.Settings.Set("bankView", false)
Show(bankView)
Check("with the switch off the bank draws your bags' again", not (Head(vault) and Head(vault).text.text == "Vault"))

print(("PASS bags groups: %d checks"):format(checks))
