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
local itemMenu

local function Row(kind, text, isOn, click)
    local row = { kind = kind, text = text, isOn = isOn, click = click }
    function row:SetTooltip(fn) self.tooltip = fn end
    function row:SetNested() self.nested = true end
    function row:SetEnabled(on) self.enabled = on end
    function row:SetFlyout() self.flyout = true end
    function row:CreateCheckbox(name, get, set)
        self.inside = self.inside or {}
        self.inside[name] = { isOn = get, click = set }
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
    Categories = {}, Sections = {},
    Share = { Sections = function(kind) return own[kind or "type"] end,
        Copy = function(kind, ids) shared[#shared + 1] = (kind or "type") .. #ids end,
        Paste = function(kind) shared[#shared + 1] = "paste " .. (kind or "type") end },
    RuleEditor = { Type = function(id) opened[#opened + 1] = "type:" .. tostring(id) end,
        Bag = function(kind, id) opened[#opened + 1] = kind .. ":" .. tostring(id) end },
    Lock = {}, Button = { OnMenu = function(fn) itemMenu = fn end },
}
local ns = { Bags = B, L = function(text) return text end }
setfenv(assert(loadfile("NaowhForever_Bags/UI/Menus.lua")), setmetatable({ _G = { NaowhForever = ns } }, { __index = _G }))()

local function Open()
    root = {}
    B.ViewOptions(Root)
    local rows = {}
    for _, row in ipairs(root) do if row.text then rows[row.text] = row end end
    return rows
end

local rows = Open()
rows["New Section..."].click()
check("New Section opens a new By Type section there", #opened == 1 and opened[1] == "type:nil")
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

local typed = rows["Combine Stacks"] ~= nil
values.categories = false
rows = Open()
check("By Bag has its own switches", rows["Show Reagent Bag"] and rows["Show Ammo Bag"] and not rows["Fold Empty Slots"])
check("Combine Stacks is offered in both", rows["Combine Stacks"] and typed)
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
