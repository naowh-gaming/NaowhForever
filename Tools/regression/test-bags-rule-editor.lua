-- Loads the Bags module's rule editor (NaowhForever_Bags/UI/RuleEditor.lua) and item menu (UI/Menus.lua) on stub widgets
-- with the real rules, and checks: a new section made from picked conditions, from typed text and from a ready-made
-- rule; Create waits for a name and a rule it can read; the bags light up what fits while it is open; an edit keeps
-- what isn't changed; the order it is checked in; typing keeps the keyboard; and the item menu says why it is there.
-- Run from the repo root: lua Tools/regression/test-bags-rule-editor.lua
local checks = 0
local function Check(label, ok) assert(ok, label); checks = checks + 1 end
local function noop() end

local Widget = {}
Widget.__index = function(_, key)
    return Widget[key] or (type(key) == "string" and key:find("^%u") and noop or nil)
end
local function New(parent)
    return setmetatable({ parent = parent, shown = true, scripts = {}, text = "", enabled = true, focus = false }, Widget)
end
function Widget:SetText(text)
    self.text = tostring(text)
    if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self, false) end
end
function Widget:GetText() return self.text end
function Widget:Type(text)
    self.focus, self.text = true, text
    self.scripts.OnTextChanged(self, true)
end
function Widget:SetScript(name, fn) self.scripts[name] = fn end
function Widget:HookScript(name, fn)
    local before = self.scripts[name]
    self.scripts[name] = function(...)
        if before then before(...) end
        fn(...)
    end
end
function Widget:Show()
    local was = self.shown
    self.shown = true
    if not was and self.scripts.OnShow then self.scripts.OnShow(self) end
end
function Widget:Hide()
    local was = self.shown
    self.shown, self.focus = false, false
    if was and self.scripts.OnHide then self.scripts.OnHide(self) end
end
function Widget:SetShown(on) if on then self:Show() else self:Hide() end end
function Widget:IsShown() return self.shown end
function Widget:HasFocus() return self.focus end
function Widget:SetFocus() self.focus = true end
function Widget:ClearFocus() self.focus = false end
function Widget:SetEnabled(on) self.enabled = on end
function Widget:CreateTexture() return New(self) end
function Widget:GetFrameLevel() return 1 end

local values, listeners = {}, {}
local dims, buttons, menus, tips, boxes, drops = 0, {}, {}, {}, {}, {}
local color = { r = 1, g = 1, b = 1 }
local slots = {}
local function Entry(text, click)
    local entry = { text = text, click = click, rows = {} }
    function entry:CreateButton(name, fn)
        local row = Entry(name, fn)
        self.rows[#self.rows + 1], self.rows[name] = row, row
        return row
    end
    entry.CreateRadio = function(self, name, _, fn) return self:CreateButton(name, fn) end
    entry.CreateCheckbox = entry.CreateRadio
    entry.CreateTitle, entry.CreateDivider, entry.SetTooltip = noop, noop, noop
    function entry:SetEnabled(on) self.enabled = on end
    return entry
end
local ns, applied
ns = {
    OnApply = function(fn) applied = fn end,
    L = function(s, ...) return select("#", ...) > 0 and s:format(...) or s end,
    AccountSettings = function() return {} end,
    THEME = { fg = color, muted = color, accent = color },
    FEATURES = { bags = {} },
    Font = New,
    UIScale = function() return 1 end,
    Button = function(parent, text, _, _, onClick)
        local button = New(parent)
        button.label, button.click = New(button), onClick
        button.label:SetText(text)
        buttons[#buttons + 1] = button
        return button
    end,
    SetButtonText = function(button, text) button.label:SetText(text) end,
    PrimaryButton = noop,
    Tooltip = function(frame, title, body) tips[frame] = { title = title, body = body } end,
    NewEditBox = function(parent)
        local box = New(parent)
        boxes[#boxes + 1] = box
        return box
    end,
    ContextMenu = function(owner, fill)
        local root = Entry()
        fill(owner, root)
        menus[#menus + 1] = root
    end,
    UI = {
        ModuleSettings = function(_, defaults)
            local S = {}
            function S.Get(k) if values[k] == nil then return defaults[k] end return values[k] end
            function S.Raw(k) return values[k] end
            function S.DB() return values end
            function S.Set(k, v) values[k] = v for _, fn in ipairs(listeners) do fn(k, v) end end
            function S.OnChange(fn) listeners[#listeners + 1] = fn end
            return S
        end,
        BuildDropdownControl = function(parent, _, _, list, order, get, set)
            local pick = New(parent)
            pick._values, pick._order, pick._get, pick._set = list, order, get, set
            pick._refreshLabel = function() pick.shows = pick._values[pick._get()] or tostring(pick._get() or "") end
            drops[#drops + 1] = pick
            return pick
        end,
    },
    Shared = { Bags = {}, Style = { WINDOW_HEADER = 52, WINDOW_FOOTER = 20, TEXT_SIZE = 12, SMALL_SIZE = 11,
        WARN_RGB = color, ON_ACCENT_RGB = color } },
}
local Parts = {}
ns.Shared.Parts = Parts
local window
function Parts.Window()
    window = New()
    window.shown, window.backdrop = false, New()
    return window
end
function Parts.TitleBar(frame) frame.title = New(frame) end
Parts.FooterBrand = noop
function Parts.Link(parent, onClick)
    local link = New(parent)
    link.click = onClick
    parent.links = parent.links or {}
    parent.links[#parent.links + 1] = link
    return link
end
Parts.SetLink = function(link, text) link.text = text end
function Parts.ItemIcon(parent)
    local icon = New(parent)
    icon.texture = New(icon)
    return icon
end
function Parts.MoneyBox(parent, onChange)
    local money = New(parent)
    money.boxes = { New(money), New(money), New(money) }
    function money:SetAmount(copper) self.copper = copper end
    function money:Type(copper) self.focus = true onChange(self, copper) end
    return money
end
local CLASSES = { [0] = "Consumable", [2] = "Weapon", [7] = "Trade Goods", [12] = "Quest" }
local KINDS = { ["0:1"] = "Potion", ["7:9"] = "Herb", ["7:7"] = "Metal & Stone" }
local env = setmetatable({
    UnitClass = function() return "Mage", "MAGE" end,
    _G = { NaowhForever = ns, ITEM_QUALITY2_DESC = "Uncommon", ITEM_QUALITY3_DESC = "Rare" },
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    CreateFrame = function(_, _, parent) return New(parent) end,
    GameTooltip = New(), GameTooltip_Hide = noop,
    C_Item = { GetItemClassInfo = function(id) return CLASSES[id] end, GetItemIconByID = function(id) return id end,
        GetItemSubClassInfo = function(id, sub) return KINDS[id .. ":" .. sub] end },
    C_Container = { GetContainerNumSlots = function(bag) return #(slots[bag] or {}) end },
    Enum = { ItemClass = { Consumable = 0, Container = 1, Weapon = 2, Armor = 4, Reagent = 5, Projectile = 6,
        Tradegoods = 7, Recipe = 9, Quiver = 11, Questitem = 12, Key = 13, Miscellaneous = 15 } },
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
ns.Bags.C = { SLOTS = {} }
Load("NaowhForever_Bags/Rules/Splits.lua")
Load("NaowhForever_Bags/Rules/Categories.lua")
Load("NaowhForever_Bags/Rules/Sections.lua")
local B = ns.Bags
B.C = { PAD = 12, MARK_IN = 2, SOUL_SHARD = 6265 }
B.Themes = { Paint = noop }
B.Items = { SetNames = function() return {} end, Facts = function(bag, slot) return slots[bag][slot] end }
B.Layout = { DimAll = function() dims = dims + 1 end }
B.Window = { Bags = function() return { 0 } end }
B.BankWindow = { Bags = function() return { 5 } end, IsOpen = function() return false end }
local itemMenu
B.Button = { OnMenu = function(fn) itemMenu = fn end }
Load("NaowhForever_Bags/Rules/Rule.lua")
Load("NaowhForever_Bags/UI/RuleEditor.lua")
B.Share = { Sections = function() return {} end }
Load("NaowhForever_Bags/UI/Menus.lua")
local Cat, Sec, Editor = B.Categories, B.Sections, B.RuleEditor

local herb = { id = 2447, link = "h", name = "peacebloom", type = "trade goods", subtype = "herb", classID = 7, count = 5, price = 10 }
local bar = { id = 2840, link = "b", name = "copper bar", type = "trade goods", subtype = "metal & stone", classID = 7, count = 9,
    price = 200, quality = 1 }
local potion = { id = 118, link = "p", name = "minor healing potion", type = "consumable", subtype = "potion", classID = 0, count = 2,
    price = 5000, quality = 1 }
slots[0], slots[5] = { herb, bar, potion }, { potion }

local function Button(text)
    for i = #buttons, 1, -1 do
        if buttons[i].label.text == text then return buttons[i] end
    end
end
local function Of(list, parent)
    local found = {}
    for _, frame in ipairs(list) do
        if frame.parent == parent then found[#found + 1] = frame end
    end
    return found
end
local function Row(n)
    local seen = {}
    for _, pick in ipairs(drops) do
        if pick.parent ~= window and not seen[pick.parent] then
            seen[pick.parent] = true
            seen[#seen + 1] = pick.parent
        end
    end
    local row = seen[n]
    local picks, typed = Of(drops, row), Of(boxes, row)
    return { frame = row, field = picks[1], how = picks[2], value = picks[3], words = typed[1], low = typed[2], high = typed[3],
        count = row.count.text }
end

Editor.Type("bags")
Check("New Section opens the window with an empty condition", window.shown and window.title.text == "New Section")
local name, rule = unpack(Of(boxes, window))
local create = Button("Create")
Check("Create waits for a name", create.enabled == false and tips[create].body() == "Give the section a name first.")
name:Type("Herbs")
Check("then is ready", create.enabled == true and tips[create].body() == nil)

Check("nothing is dimmed while there is no rule", B.trial == nil)
rule:Type("type:herb")
Check("the bags light up what fits as you type", B.trial and B.trial(herb) and not B.trial(bar) and dims > 0)
rule:Type("type:herb & ivl>4")
Check("a rule it can't read lights nothing and holds Create back", B.trial == nil and create.enabled == false
    and tips[create].body() == "Fix the rule's text first.")
rule:Type('type:herb')
create.click()
local herbs = Cat.Ordered()[1].id
Check("Create makes the section", not window.shown and Cat.Name(herbs) == "Herbs" and Cat.Rule(herbs) == "type:herb"
    and Cat.Of(herb) == herbs and Cat.Of(bar) == "trade")
Check("and the bags stop lighting it", B.trial == nil)

Editor.Type("bags")
local examples = Button("Start From...")
examples.scripts.OnClick(examples)
menus[#menus].rows["Metal & Stone"].click()
Check("a ready-made rule fills in the name and the rule", name.text == "Metal & Stone"
    and rule.text == 'type="trade goods > metal & stone"')
name:Type("Everything")
rule:Type("type:trade")
create.click()
local every = Cat.Ordered()[1].id
Check("a new section is checked first", Cat.Of(herb) == every and Cat.Of(bar) == every)

Editor.Type("bags", every)
Check("editing shows its name and rule", window.title.text == "Edit Section" and name.text == "Everything"
    and rule.text == "type:trade" and Button("Save") == create)
name:Type("Mats")
create.click()
Check("Save renames and leaves the rest", Cat.Name(every) == "Mats" and Cat.Rule(every) == "type:trade"
    and Cat.CheckAt(every) == 1)

Editor.Type("bags", every)
local one = Row(1)
Check("the rule shows as a condition", one.frame.shown and one.field._get() == "type" and one.how._get() == "has"
    and one.words.text == "trade" and one.count.text == "2")
one.how._set("is")
Check("is picks from a list instead", one.value.shown and not one.words.shown and one.value.shows == "Choose..." and rule.text == "")
one.field._set("name")
Check("another field starts empty", one.words.shown and not one.value.shown and rule.text == "")
one.words:Type("copper")
Check("typing in a condition writes the rule and keeps the keyboard", rule.text == 'name:"copper"' and one.words.focus
    and one.count.text == "1" and B.trial(bar) and not B.trial(herb))
local add = window.links[1]
add.click()
local two = Row(2)
Check("a second condition can be added", two.frame.shown and Row(1).words.text == "copper")
two.field._set("level")
two.how._set("between")
two.low:Type("4")
two.high:Type("9")
Check("a range reads from both boxes", rule.text == 'name:"copper" & level:4-9' and two.low.shown and two.high.shown)
local match, place = unpack(Of(drops, window))
match._set("any")
Check("any of them", rule.text == 'name:"copper" || level:4-9')
two.frame.remove.click()
Check("a condition can be taken out", not two.frame.shown and rule.text == 'name:"copper"')
rule:Type("gear || boe")
Check("a typed | is or", B.trial({ gear = true }) and B.trial({ boe = true }) and not B.trial({}))
rule:Type("(name:copper level:4) | boe")
Check("a rule with brackets stays as text", not Row(1).frame.shown and not match.shown and create.enabled)
place._set(2)
window:Hide()
Check("closing it changes nothing", Cat.Rule(every) == "type:trade" and B.trial == nil and Cat.CheckAt(every) == 1)
Editor.Type("bags", every)
Check("it can be checked after another section", place._get() == 1 and #place._order == 2
    and place._values[2] == "After Herbs")
place._set(2)
create.click()
Check("which then takes its items first", Cat.CheckAt(every) == 2 and Cat.Of(herb) == herbs and Cat.Of(bar) == every)
local extra = Cat.Add("Extra", "price>1")
Cat.SetCheck(extra, 2)
Editor.Type("bags", every)
Check("a place can be after a section in the middle", place._get() == 3 and place.shows == "After Extra")
Cat.Remove(extra)
Check("one deleted meanwhile leaves the place where it was", place._get() == 2 and place.shows == "After Herbs")
local first = Cat.Add("Extra", "price>1")
Check("so does one added in front", place._get() == 3 and place.shows == "After Herbs")
place._set(2)
Cat.SetCheck(first, 2)
Check("a place you pick stays after the section you picked", place._get() == 3 and place.shows == "After Extra")
Cat.Remove(first)
Check("and goes back to its own when that one is gone", place._get() == 2 and place.shows == "After Herbs")
Cat.Remove(every)
Check("deleting the section closes its editor", not window.shown)
Editor.Type("bags", herbs)
local open = window.shown
applied()
Check("so does a change of profile, where the same id is another section", open and not window.shown)

Editor.Bag("bags")
name:Type("Potions")
rule:Type("type:potion")
create.click()
local potions = Sec.Ordered("bags")[1].id
Editor.Bag("bags")
name:Type("Pricey")
rule:Type("price>1s")
create.click()
local pricey = Sec.Ordered("bags")[2].id
Check("a new By Bag section is checked first too, and shows last", Sec.Of("bags", potion) == pricey
    and Sec.CheckAt("bags", pricey) == 1 and not Sec.Any("bank"))

values.bankView, values.catBank = true, { catCustom = {} }
Editor.Type("bank")
name:Type("Vault")
rule:Type("type:potion")
create.click()
local Bank = Cat.For("bank")
local vault = Bank.Of(potion)
Check("a section made from the bank is the bank's", Bank.Name(vault) == "Vault" and Cat.Of(potion) ~= vault)
Editor.Type("bank", vault)
Check("and its editor shows it", name.text == "Vault" and window.shown)
B.Settings.Set("bankView", false)
Check("turning the bank's own view off closes it", not window.shown)
values.bankView, values.catBank = nil, nil

local function Menu(f, cat, kind)
    values.categories = kind == nil
    itemMenu({ facts = f, cat = cat, view = { kind = kind }, GetParent = function() return { GetID = function() return 0 end } end,
        GetID = function() return 1 end })
    return menus[#menus].rows
end
local why = Menu(herb, herbs)
Check("the item menu says its rule put it there, and opens it", why["Why in Herbs? Its Rule"]
    and why["Why in Herbs? Its Rule"].enabled)
why["Why in Herbs? Its Rule"].click()
Check("in the editor", window.shown and name.text == "Herbs")
window:Hide()
Check("or its type", Menu(bar, "trade")["Why in Trade Goods? Item Type"].enabled == false)
Cat.Pin(bar.id, herbs)
Check("or your pin", Menu(bar, herbs)["Why in Herbs? You Pinned It"].enabled == false)
Check("and By Bag asks its own sections", Menu(potion, pricey, "bags")["Why in Pricey? Its Rule"].enabled
    and Sec.Name("bags", potions) == "Potions")

print(("PASS bags rule editor: %d checks"):format(checks))
