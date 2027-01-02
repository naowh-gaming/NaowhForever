-- Loads the view's part of the bag window's More menu (NaowhForever_Bags/UI/Menus.lua) against stub settings and a
-- stub menu, and checks: New Section opens the editor for the view you are in, Share Sections and Import Sections act on
-- that view, and sharing waits until you have made a section; each switch writes the same setting as the
-- settings page, and a switch that does nothing in this view isn't offered;
-- and Bag Worth's switches write The Market's own settings, and can't be used while its panels are off.
-- Run from the repo root: lua Tools/regression/test-bags-more-menu.lua
local checks = 0
local function check(label, ok) assert(ok, label); checks = checks + 1 end
local function noop() end

local values = { categories = true, combineStacks = false, foldEmpty = true, splitSets = false, reagentSection = true }
local opened, root = {}, nil
local shared, own = {}, { type = {}, bags = { "b1", "b2" } }
local itemMenu, apart

local function Row(kind, text, isOn, click)
    local row = { kind = kind, text = text, isOn = isOn, click = click }
    function row:SetTooltip(fn) self.tooltip = fn end
    function row:SetNested() self.nested = true end
    function row:SetEnabled(on) self.enabled = on end
    function row:SetFlyout() self.flyout = true end
    for _, name in ipairs({ "CreateTitle", "CreateDivider", "CreateButton", "CreateRadio" }) do
        row[name] = function(self, sub, a, b)
            local child = Row("sub", sub, a, b)
            table.remove(root)
            child.click = name == "CreateButton" and a or b
            self.rows = self.rows or {}
            self.rows[sub or "-"] = child
            return child
        end
    end
    function row:CreateCheckbox(name, get, set)
        self.inside = self.inside or {}
        self.inside[name] = { isOn = get, click = set, SetEnabled = noop, SetTooltip = noop }
        return self.inside[name]
    end
    root[#root + 1] = row
    return row
end
local Root = {
    CreateTitle = function(_, text) return Row("title", text) end,
    CreateDivider = function() return Row("divider") end,
    CreateButton = function(_, text, click) return Row("button", text, nil, click) end,
    CreateRadio = function(_, text, isOn, click) return Row("radio", text, isOn, click) end,
    CreateCheckbox = function(_, text, isOn, click) return Row("checkbox", text, isOn, click) end,
}
local B = {
    Settings = { Get = function(key) return values[key] end, Set = function(key, value) values[key] = value end },
    Categories = { kind = "type", Groups = { List = function() return {} end, Of = noop }, Splits = { ORDER = {}, Of = noop } },
    Sections = { For = function(kind) return { kind = kind } end },
    TypeKind = function(kind) return apart and kind or "bags" end,
    Share = { Sections = function(store) return own[store.kind] end,
        Copy = function(store, ids) shared[#shared + 1] = store.kind .. #ids end,
        Paste = function(store) shared[#shared + 1] = "paste " .. store.kind end },
    RuleEditor = { Type = function(kind, id) opened[#opened + 1] = "type " .. kind .. ":" .. tostring(id) end,
        Bag = function(kind, id) opened[#opened + 1] = kind .. ":" .. tostring(id) end },
    Lock = {}, Button = { OnMenu = function(fn) itemMenu = fn end },
}
function B.Categories.For() return B.Categories end
function B.ViewSetting(kind, key)
    if kind == "bank" and values.bank then return values.bank[key] end
    return values[key]
end
local ns = { Bags = B, L = function(text) return text end }
local class = "MAGE"
setfenv(assert(loadfile("NaowhForever_Bags/UI/Menus.lua")), setmetatable({ _G = { NaowhForever = ns },
    UnitClass = function() return class, class end }, { __index = _G }))()

local function Open()
    root = {}
    B.ViewOptions(Root)
    local rows = {}
    for _, row in ipairs(root) do if row.text then rows[row.text] = row end end
    return rows
end

local rows = Open()
rows["New Section..."].click()
check("New Section opens a new By Type section there", #opened == 1 and opened[1] == "type bags:nil")
check("sharing waits until you have made a section", rows["Share Sections..."].enabled == false)
rows["Import Sections..."].click()
check("importing adds to the view you are in", shared[1] == "paste type")
check("only By Type's switches are offered", rows["Fold Empty Slots"] and rows["Separate Gear Sets"]
    and not rows["Show Reagent Bag"] and not rows["Show Ammo Bag"])
check("a switch shows its setting", rows["Fold Empty Slots"].isOn() and not rows["Separate Gear Sets"].isOn())
rows["Separate Gear Sets"].click()
check("and writes it", values.splitSets == true and rows["Separate Gear Sets"].isOn())

check("without The Market there is no Bag Worth switch", rows["Bag Worth"] == nil)

local worth, panels = { bagWorth = false, bagWorthBank = false }, true
local market = true
ns.GamepadWhy = function() return "Gamepad" end
ns.Market = { On = function() return market end, PanelsOn = function() return market and panels end,
    Settings = { Get = function(key) return worth[key] end, Set = function(key, value) worth[key] = value end },
    BagWorth = { On = function() return market and panels and worth.bagWorth end } }
rows = Open()
check("Include Bank reads as an option of Bag Worth", rows["Include Bank"].nested and not rows["Bag Worth"].nested)
check("Include Bank waits for Bag Worth", rows["Bag Worth"].enabled() and not rows["Include Bank"].enabled())
rows["Bag Worth"].click()
check("Bag Worth writes The Market's setting", worth.bagWorth == true and values.bagWorth == nil
    and rows["Include Bank"].enabled())
rows["Include Bank"].click()
check("and so does Include Bank", worth.bagWorthBank == true)
panels = false
check("both wait for The Market's panels", not rows["Bag Worth"].enabled() and not rows["Include Bank"].enabled())
local said
local tip = { SetText = noop, AddLine = function(_, text) said = text end }
rows["Bag Worth"].tooltip(tip)
check("and say it is the gamepad's doing", said == "Gamepad")
market = false
rows["Include Bank"].tooltip(tip)
check("or that The Market is off", said == "Needs The Market on.")
market, panels, worth.bagWorth = true, true, false
rows["Include Bank"].tooltip(tip)
check("or that Bag Worth is", said == "Needs Bag Worth on.")
ns.Market = nil

-- Hide Empty Sections: what is out of sight can be reached from here, with the whole menu its title has.
check("Hide Empty Sections is offered, and off nothing is listed", not rows["Hide Empty Sections"].isOn()
    and rows["Empty Sections"] == nil)
rows["Hide Empty Sections"].click()
check("and it writes the setting", values.hideEmpty == true)
local did = {}
local function Note(name) return function(...) did[#did + 1] = table.concat({ name, ... }, " ") end end
local function Named(_, id) return "Name " .. (id or _) end
local out = { ["bags"] = { "c1", "c2" }, ["bank"] = { "b9" } }
B.Layout = { Out = function(v) return out[v.kind] end }
B.BankWindow = { View = function() return { kind = "bank" } end, Account = noop }
for _, store in ipairs({ B.Categories, B.Sections }) do
    store.Name, store.Pins = Named, function() return 0 end
    store.MoveTo, store.MoveBy, store.Rename, store.Remove = Note("to"), Note("by"), Note("rename"), Note("remove")
    store.Folded, store.IsCustom, store.Ordered = noop, function() return true end, function() return {} end
    store.Breaks, store.NoSort = noop, noop
end
ns.PromptText = function(_, _, _, fn) fn("Better") end
ns.Confirm = function(_, fn) fn() end
root = {}
B.ViewOptions(Root, { kind = "bags" })
local function List(name)
    for _, row in ipairs(root) do if row.text == name then return row.rows end end
end
local listed = List("Empty Sections")
check("each hidden section is in the menu", listed["Name c1"] and listed["Name c2"] and not List("Empty Bank Sections"))
local one = listed["Name c2"].rows
one["Edit Section..."].click()
one["Rename"].click()
one["Move Up"].click()
one["Delete Section"].click()
check("under its name, with nothing to unpin", one["Name c2"] and one["Unpin 0 Items"] == nil and one["Group"]
    and one["Clear New Items"] == nil)
check("and can be edited, renamed, moved and deleted there", opened[#opened] == "type bags:c2"
    and table.concat(did, ", ") == "rename c2 Better, by c2 -1, remove c2")
check("with nothing in it there is nothing to move", one["Move All"] == nil and one["Hide (items go to the next section)"])
values.categories, did = false, {}
root = {}
B.ViewOptions(Root, { kind = "bags" })
local bank = List("Empty Bank Sections")
values.bank = { categories = true }
root = {}
B.ViewOptions(Root, { kind = "bags" })
check("with a view of its own, the bank's are the kind it shows", bank["Name b9"]
    and List("Empty Bank Sections")["Name b9"].rows["Hide (items go to the next section)"]
    and not bank["Name b9"].rows["Hide (items go to the next section)"])
local both = {}
for _, row in ipairs(root) do both[row.text or ""] = true end
check("and By Type's switches, which the bank follows, are beside By Bag's", both["Fold Empty Slots"]
    and both["Separate Gear Sets"] and both["Hold Places"] and both["Show Reagent Bag"])
for bankLayout, bagLayout in pairs({ flow = "rows", rows = "flow" }) do
    values.layout, values.bank.layout, root = bagLayout, bankLayout, {}
    B.ViewOptions(Root, { kind = "bags" })
    local inside = List("Empty Bank Sections")["Name b9"].inside
    check("starting a new row is offered by the bank's layout, not the bags'", (inside["Start a New Row"] ~= nil) == (bankLayout == "flow"))
end
values.layout = nil
values.categories, values.bank = true, { categories = false }
root = {}
B.ViewOptions(Root, { kind = "bags" })
check("and are listed while your bags are By Type", List("Empty Bank Sections")["Name b9"]
    and List("Empty Sections")["Name c1"].rows["Hide (items go to the next section)"])
values.bank = { categories = true }
root = {}
B.ViewOptions(Root, { kind = "bags" })
check("both By Type, one list has them all", not List("Empty Bank Sections"))
apart, root = true, {}
B.ViewOptions(Root, { kind = "bags" })
check("unless the bank has sections of its own, which are edited as its own", List("Empty Bank Sections")["Name b9"])
List("Empty Bank Sections")["Name b9"].rows["Edit Section..."].click()
check("in the bank", opened[#opened] == "type bank:b9")
apart = false
values.categories, values.bank = false, nil
root = {}
B.ViewOptions(Root, { kind = "bags" })
check("By Bag lists its own, and the open bank's", List("Empty Sections")["Name c1"] and bank["Name b9"])
one = bank["Name b9"].rows
one["Edit Section..."].click()
one["Rename"].click()
one["Move Down"].click()
one["Delete Section"].click()
check("each with its own menu", opened[#opened] == "bank:b9"
    and table.concat(did, ", ") == "rename bank b9 Better, by bank b9 1, remove bank b9")
did = {}
one["Move to Top"].click()
one["Move Up"].click()
one["Move to Bottom"].click()
one["Share..."].click()
check("and the rest of it", table.concat(did, ", ") == "to bank b9 1, by bank b9 -1, to bank b9 0"
    and shared[#shared] == "bank1" and one["Name b9"].kind == "sub" and one["Unpin 0 Items"] == nil)
shared[#shared] = nil
B.BankWindow.View = noop
root = {}
B.ViewOptions(Root, { kind = "bags" })
check("a closed bank lists none", List("Empty Sections") and not List("Empty Bank Sections"))
values.hideEmpty, values.categories, opened = false, true, { "type bags:nil" }

local typed = rows["Combine Stacks"] ~= nil
values.categories = false
rows = Open()
check("By Bag has its own switches", rows["Show Reagent Bag"] and rows["Show Ammo Bag"] and not rows["Fold Empty Slots"])
check("the soul bag's are for warlocks", not rows["Show Soul Bag"] and not rows["Combine Soul Shards Separately"])
class = "WARLOCK"
rows = Open()
check("who have them", rows["Show Soul Bag"] and rows["Combine Soul Shards Separately"])
class = "MAGE"
check("Combine Stacks is offered in both", rows["Combine Stacks"] and typed)
check("and so is Hide Empty Sections", rows["Hide Empty Sections"])
rows["New Section..."].click()
check("New Section opens a new By Bag section there", #opened == 2 and opened[2] == "bags:nil")
rows["Share Sections..."].click()
rows["Import Sections..."].click()
check("sharing and importing use By Bag's sections there", rows["Share Sections..."].enabled and shared[2] == "bags2"
    and shared[3] == "paste bags")

root = {}
values.showCharacters, values.showView, values.showSort, values.quickShortcut = true, false, true, false
B.HeaderOptions(Root)
local header = root[1]
check("the header's buttons are in one row that opens to the side", #root == 1 and header.text == "Header Buttons"
    and header.flyout)
for name, key in pairs({ Characters = "showCharacters", ["By Type"] = "showView", Sort = "showSort",
    ["Quick Actions"] = "quickShortcut" }) do
    local was = values[key]
    check(name .. " shows its setting", header.inside[name].isOn() == was)
    header.inside[name].click()
    check(name .. " flips it", values[key] == not was)
end

local following = {}
B.Window = { Tracks = function(id) return following[id] == true end, Track = function(id, on) following[id] = on end }
B.Lock.Is, B.Lock.Pinned = noop, noop
B.Sections.Of, B.Sections.PinOf, B.Sections.Ordered = noop, noop, function() return {} end
ns.ContextMenu = function(owner, build) build(owner, Root) end
root, values.categories = {}, false
itemMenu({ facts = { id = 118, link = "Potion" }, GetParent = function() return { GetID = noop } end, GetID = noop })
local track
for _, row in ipairs(root) do if row.text == "Track Beside Gold" then track = row end end
check("an item's menu can track it", track and not track.isOn())
track.click()
check("and shows that it does", following[118] and track.isOn())
track.click()
check("and stops it", not following[118])

print("PASS bags more menu (" .. checks .. " checks)")
