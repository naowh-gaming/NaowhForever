-- Loads the Bags module's real layout, categories and splits on stub bags and buttons, and checks Hold Places: with it
-- on, an item that leaves By Type leaves a gap, so nothing after it moves, not in its section, its part or the sections
-- beside and below; a section whose last item left keeps its title; an item that only changed slots, or came back, is
-- where it was; a new one takes a gap in its section or goes at its end; the next stack of a combined item takes the
-- place of the one sold; and the gaps close when the bags open again, are sorted, a setting changes or a bulk move is
-- done, once nothing is on its way. What arrives goes to its own section, not New, and Empty keeps its size. Off, By Type
-- closes up as it always has.
-- Run from the repo root: lua Tools/regression/test-bags-hold-places.lua
local checks = 0
local function Check(label, ok) assert(ok, label); checks = checks + 1 end
local function noop() end

local Widget = {}
Widget.__index = function(_, key)
    return Widget[key] or (type(key) == "string" and key:find("^%u") and noop or nil)
end
local function New(parent) return setmetatable({ parent = parent, shown = true, text = "" }, Widget) end
function Widget:SetText(text) self.text = text end
function Widget:GetUnboundedStringWidth() return 10 end
function Widget:Show() self.shown = true end
function Widget:Hide() self.shown = false end
function Widget:SetShown(on) self.shown = on end
function Widget:SetPoint(_, _, _, x, y) self.x, self.y = x, y end
function Widget:CreateTexture() return New(self) end

local values, listeners = { holdPlaces = true }, {}
local color = { r = 1, g = 1, b = 1 }
local ns = {
    L = function(s) return s end, AccountSettings = function() return {} end, THEME = { accent = color },
    FEATURES = { bags = {} }, Font = New, Hairline = function(line) return line end,
    UI = { ModuleSettings = function(_, defaults)
        local S = {}
        function S.Get(k) if values[k] == nil then return defaults[k] end return values[k] end
        function S.Raw(k) return values[k] end
        function S.DB() return values end
        function S.Set(k, v) values[k] = v for _, fn in ipairs(listeners) do fn(k, v) end end
        function S.OnChange(fn) listeners[#listeners + 1] = fn end
        return S
    end },
    Shared = { Bags = {}, Style = { SMALL_SIZE = 11, TEXT_SIZE = 12 },
        Parts = { Link = function(parent, click)
            local link = New()
            link.click = click
            function link.GetParent() return parent end
            return link
        end, SetLink = function(link, text) link.sign = text end } },
}
local env = setmetatable({
    _G = { NaowhForever = ns, INVTYPE_CHEST = "Chest", INVTYPE_HEAD = "Head" },
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    CreateFrame = function(_, _, parent) return New(parent) end,
    GetCursorInfo = noop, GameTooltip = New(), C_AddOns = { IsAddOnLoaded = noop },
    C_Item = { GetItemClassInfo = noop, GetItemSubClassInfo = noop },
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
Load("NaowhForever_Bags/Rules/Lock.lua")
local B = ns.Bags
for _, file in ipairs({ "Checks", "Groups", "Splits", "Categories", "Sections" }) do
    Load("NaowhForever_Bags/Rules/" .. file .. ".lua")
end
B.Items = { SetNames = function() return {} end, Fresh = function(f) return f end }

local SLOTS, STEP, GAP = 14, 41, 4
local bag, room = {}, 0
for slot = 1, SLOTS do
    local button = New()
    button.shown, button.GetParent = false, function() return { GetID = function() return 0 end } end
    button.GetID = function() return slot end
    bag[slot] = button
end
B.Button = { Free = noop, Total = noop, OnDrop = noop, Held = noop,
    Draw = function(button) return button.facts ~= nil end }
B.News, B.Haul, B.Sorter = {}, {}, { Running = noop }
B.Themes = { OnChange = function() end, Header = function() return color end }
B.Grid = {
    Step = function() return STEP end, Holder = noop, Hide = noop, HideFrom = noop,
    Size = function() return SLOTS end, Free = function() return room end,
    Slot = function(_, slot) return bag[slot] end, At = function(_, slot) return bag[slot] end,
    Width = function(c) return c > 0 and c * STEP - GAP or 0 end,
    Height = function(r) return r > 0 and r * STEP - GAP or 0 end,
    Put = function(button, _, left, top) button.x, button.top, button.shown = left, top, true end,
    Each = function(fn) for i, button in ipairs(bag) do if button.shown then fn(button, 0, i) end end end,
}
Load("NaowhForever_Bags/View/Layout.lua")
local Layout, Cat = B.Layout, B.Categories

local ITEMS = {
    axe = { id = 1, classID = 4, equipLoc = "INVTYPE_CHEST" }, bow = { id = 2, classID = 4, equipLoc = "INVTYPE_CHEST" },
    cap = { id = 3, classID = 4, equipLoc = "INVTYPE_HEAD" }, dirk = { id = 4, classID = 4, equipLoc = "INVTYPE_CHEST" },
    ale = { id = 11, classID = 0, stack = 20 }, bun = { id = 12, classID = 0, stack = 20 },
    ore = { id = 21, classID = 7, stack = 20 },
    arrow = { id = 31, classID = 6, stack = 200 }, shot = { id = 32, classID = 6, stack = 200 },
    shard = { id = 6265, classID = 15 },
}
local function Put(slot, name)
    if not name then
        bag[slot].facts = nil
        return
    end
    local f = { name = name, quality = 1, count = 1, subclassID = 1 }
    for k, v in pairs(ITEMS[name]) do f[k] = v end
    bag[slot].facts = f
end
local view = Layout.New(New(), "bags")
local combine, only
local shownBag = 0
local function Draw()
    Layout.Reset(view)
    local height = Layout.Categories(view, { shownBag }, 10, 0, only, nil, combine)
    Layout.Done(view)
    return height
end
local function Fill(names)
    for slot = 1, SLOTS do
        Put(slot, names[slot])
        bag[slot].busy = nil
    end
    Layout.Rerank(view)
    return Draw()
end
local function At(slot) return bag[slot].x .. "," .. bag[slot].top end
local function Title(key)
    local header = view.headers[key]
    return header and header.shown and header.text.text or nil
end
local START = { "axe", "bow", "cap", "dirk", "ale", "bun", "ore" }
local function Spots()
    local out = {}
    for slot = 1, SLOTS do out[slot] = bag[slot].facts and At(slot) or "" end
    return out
end
local function Same(was, but)
    for slot = 1, SLOTS do
        if bag[slot].facts and was[slot] ~= "" and slot ~= but and At(slot) ~= was[slot] then return false end
    end
    return true
end

for _, layout in ipairs({ "flow", "columns", "rows" }) do
    values.layout = layout
    values.holdPlaces = false
    Fill(START)
    local was = Spots()
    Put(1)
    Draw()
    Check(layout .. ": off, what is left closes up", not Same(was) and At(2) == was[1])
    values.holdPlaces = true
    local height = Fill(START)
    was = Spots()
    Put(1)
    Check(layout .. ": on, nothing moves when an item leaves", Draw() == height and Same(was))
    Put(5)
    Put(6)
    Check(layout .. ": nor when a section's last one does, and its title counts none", Draw() == height and Same(was)
        and Title("consumable") == "Consumables (0)")
    Check(layout .. ": it stays that way however often it draws", Draw() == height and Same(was))
    Layout.Rerank(view)
    Draw()
    Check(layout .. ": the gaps close when the bags open again", At(2) == was[1] and Title("consumable") == nil)
end

values.layout = "rows"
Fill(START)
local was = Spots()
Put(2)
Put(9, "bow")
Draw()
Check("an item that only changed slots is where it was", At(9) == was[2] and Same(was))
Put(9)
Draw()
Put(10, "bow")
Draw()
Check("one bought back is too", At(10) == was[2] and Same(was))
Put(10)
Put(1, "bow")
Put(3, "axe")
Draw()
Check("two that swapped slots don't trade places on screen", At(1) == was[2] and At(3) == was[1] and At(4) == was[4])

Fill({ "axe", "bow", nil, "dirk", "ale", "bun", "ore" })
was = Spots()
Put(3, "cap")
Draw()
Check("a new item goes at the end of its section, though it sorts before others", bag[3].x > bag[4].x and Same(was, 3))
Put(1)
Put(2)
Draw()
Put(8, "axe")
Put(2, "ore")
Put(9, "dirk")
Draw()
Check("one like an item that left takes its place, and any other the first gap left", At(8) == was[1] and At(9) == was[2])
Put(3)
Put(8)
Draw()
Put(3, "bow")
Draw()
Check("a new item in the slot one left goes in that one's place, not the first gap", bag[3].x > bag[4].x)

Fill({ "ale", "ale", "bun", "cap" })
was = Spots()
Put(1)
Draw()
Check("sell one of two stacks and the other stays put", At(2) == was[2] and At(3) == was[3])
Put(1)
Put(9, "dirk")
Put(10, "axe")
Draw()
Check("items that come together are in order among themselves", bag[10].x < bag[9].x)

Fill(START)
bag[5].facts.new, bag[6].facts.new = true, true
Layout.Rerank(view)
Draw()
was = Spots()
Check("what is new when the bags open is in New", Title("new") ~= nil and Title("consumable") == nil)
Put(5)
Draw()
Check("New holds its places too", Title("new") ~= nil and At(6) == was[6])
Put(9, "ale")
bag[9].facts.new = true
Draw()
Check("an item bought back into New returns to it", At(9) == was[5] and At(6) == was[6])

Fill(START)
was = Spots()
Put(2)
Draw()
Put(9, "bow")
Put(10, "cap")
bag[9].facts.new, bag[10].facts.new = true, true
Draw()
Check("an item that comes back marked new returns to its place, and no New opens above", At(9) == was[2] and Same(was)
    and Title("new") == nil)
Draw()
Check("and stays there", At(9) == was[2] and Same(was) and Title("new") == nil)
Check("the menu on its section's title takes it along, and New's does not", Cat.Under(bag[9].facts) == "gear"
    and Cat.Under(bag[10].facts) == "gear")
Layout.Rerank(view)
Draw()
Check("both are in New once the bags open again", Title("new") ~= nil and bag[9].top == bag[10].top and bag[9].top < bag[1].top)

Check("and under its title", Cat.Under(bag[9].facts) == "new")

values.layout = "flow"
Fill(START)
bag[5].facts.new = true
Layout.Rerank(view)
Draw()
was = Spots()
Put(5)
Draw()
Check("New keeps its width when its last item leaves", Same(was) and Title("new") == "New (0)")
values.layout = "rows"

Fill(START)
was = Spots()
Put(9, "bow")
bag[9].facts.new, bag[9].facts.name = true, "zzz"
Draw()
bag[9].facts.name = "aaa"
Layout.Loaded(view)
Draw()
Check("an item that arrives before its data is not sorted in, or moved to New, when that comes", Same(was, 9)
    and Title("new") == nil)
Fill({ "axe", "bow" })
was = Spots()
Put(3, "ore")
Draw()
Layout.Loaded(view)
bag[1].facts.name = "zzz"
Draw()
Check("nor is one that opens a section", Same(was))

local group = B.Groups.New("Mine")
B.Groups.Set("new", group)
Cat.SetFolded(group, true)
Fill(START)
bag[1].facts.new = true
Layout.Rerank(view)
Draw()
Put(3)
Draw()
Draw()
Check("what is new in a folded group stays in it", Cat.Under(bag[1].facts) == "new" and not bag[1].shown)
Cat.SetFolded(group, false)
B.Groups.Remove(group)

for _, fold in ipairs({ true, false }) do
    local how = fold and "folded" or "not folded"
    values.foldEmpty, room = fold, 0
    local names = {}
    for slot = 1, SLOTS do names[slot] = START[(slot - 1) % #START + 1] end
    local full = Fill(names)
    was = Spots()
    Check("full bags keep room for Empty, " .. how, Title("free") == "Empty (0)")
    Put(1)
    room = 1
    Check("so the first item sold moves nothing, " .. how, Draw() == full and Same(was) and Title("free") == "Empty")
    for slot = 2, 12 do Put(slot) end
    room = 12
    Check("nor do the ones that would add a row to it, " .. how, Draw() == full and Same(was))
    room = 14
    local open = Fill({})
    Put(1, "axe")
    room = 13
    Draw()
    Put(1)
    room = 14
    Check("and it keeps the room it had as items come, " .. how, Title("free") == "Empty"
        and view.cells == (fold and 1 or SLOTS) and open > 0)
    values.holdPlaces, room = false, 0
    Fill(names)
    Check("off, full bags show no Empty, " .. how, Title("free") == nil)
    values.holdPlaces = true
end
values.foldEmpty = nil

Fill(START)
Put(1)
Draw()
Check("a place to pin an item to is counted without the gaps", bag[2].spot == 1 and bag[4].spot == 3)

B.Splits.Set("gear", "slot")
Fill(START)
was = Spots()
Put(3)
Draw()
Check("a part whose only item left keeps its title", Title("gear>1") == "Head (0)" and Title("gear>5") == "Chest" and Same(was))
Put(1)
Draw()
Check("and a part with some left holds the place in it", Same(was))
B.Splits.Set("gear", nil)

Cat.SetFolded("consumable", true)
Fill(START)
was = Spots()
Put(5)
Draw()
Check("a folded title counts only what is there", Title("consumable") == "Consumables (1)")
Put(6)
Draw()
Check("and stays when nothing is", Title("consumable") == "Consumables (0)" and At(7) == was[7])
Cat.SetFolded("consumable", false)

combine = true
Fill({ "axe", "ale", "ale", "bun", "ore" })
Check("combined, each item shows once", bag[2].shown and not bag[3].shown)
was = Spots()
Put(2)
Draw()
Check("sell the stack that shows and the next takes its place", bag[3].shown and At(3) == was[2] and At(4) == was[4])
combine = nil

Fill(START)
was = Spots()
Put(1)
bag[2].busy = true
Layout.Settle()
Draw()
Check("a settled view closes up", At(2) == was[1])
Put(2)
Draw()
Check("and goes on closing up for what was on its way", At(3) == was[1])
Put(3)
Draw()
Check("then holds places again", At(4) ~= was[1] and Title("gear") == "Equipment")

Fill(START)
was = Spots()
bag[1].busy = true
Draw()
Put(1)
bag[1].busy = nil
Draw()
Check("an item on its way out of settled bags still leaves a gap", Same(was))

Fill(START)
bag[1].facts.name = "zzz"
Layout.Loaded(view)
Draw()
Check("an item whose data came late is put in order", bag[1].x > bag[4].x)
Put(2)
Draw()
was = Spots()
bag[1].facts.name = "aaa"
Layout.Loaded(view)
Draw()
Check("unless that would move what is after a gap", Same(was))

only = 0
Draw()
Check("looking at one bag starts over", At(1) ~= was[1])
only = nil

Fill(START)
Put(1)
Put(5)
Put(6)
Draw()
shownBag = 5
Draw()
Check("so does the window turned to another bank", Title("consumable") == nil and Title("gear") == "Equipment")

-- By Type's Ammo: every stack or each kind once, as Combine Stacks says, and a folded title counts kinds either way.
shownBag = 0
for run = 1, 4 do
    values.holdPlaces, values.layout = run % 2 == 0, run > 2 and "columns" or "flow"
    combine = false
    Fill({ "arrow", "arrow", "shot", "arrow", "ale", "ale", "axe", "axe" })
    local function Tiles(first, last)
        local n = 0
        for slot = first, last do if bag[slot].shown and bag[slot].stamp == view.stamp then n = n + 1 end end
        return n
    end
    for _, on in ipairs({ false, true }) do
        local how = (", Combine Stacks %s, run %d"):format(tostring(on), run)
        combine = on
        Layout.Rerank(view)
        Draw()
        Check("open, By Type's Ammo has no count" .. how, Title("ammo") == "Ammo" and Tiles(1, 4) == (on and 2 or 4))
        for _, id in ipairs({ "ammo", "consumable", "gear" }) do Cat.SetFolded(id, true) end
        Draw()
        Check("folded, a title counts kinds" .. how, Title("ammo") == "Ammo (2)" and Title("consumable") == "Consumables (1)"
            and Title("gear") == "Equipment (2)" and Tiles(1, 8) == 0)
        for _, id in ipairs({ "ammo", "consumable", "gear" }) do Cat.SetFolded(id, false) end
        Draw()
        Check("there is no sign until you ask for one" .. how, view.headers.ammo.sign == nil or not view.headers.ammo.sign.shown)
        values.ammoSign, values.ammoStacks = true, ""
        local function Ammo(what, joined)
            Draw()
            local sign, other = view.headers.ammo.sign, view.headers.consumable.sign
            Check(what .. how, Tiles(1, 4) == (joined and 2 or 4) and sign.shown and sign.sign == (joined and "+" or "-")
                and Title("ammo") == "Ammo")
            Check("and nothing else changes, or has a sign" .. how, Tiles(5, 6) == (on and 1 or 2) and not (other and other.shown))
        end
        local function Flip() view.headers.ammo.sign.click(view.headers.ammo.sign) end
        Ammo("By Type's Ammo starts as Combine Stacks is", on)
        Flip()
        Ammo("the sign turns just your ammo the other way", not on)
        if not on then
            Check("with no gaps left behind" .. how, math.abs(bag[3].x - bag[1].x) == STEP and bag[3].top == bag[1].top)
        end
        Cat.SetFolded("ammo", true)
        Draw()
        Check("folded, it counts kinds with no sign" .. how, Title("ammo") == "Ammo (2)" and not view.headers.ammo.sign.shown)
        Cat.SetFolded("ammo", false)
        Flip()
        Ammo("and turns it back", on)
        values.ammoSign, values.ammoStacks = nil, nil
        Draw()
    end
end

-- By Type's Soul Shards: its own section and sign, and folded it says how many you carry.
for run = 1, 4 do
    values.holdPlaces, values.layout = run % 2 == 0, run > 2 and "columns" or "flow"
    combine = false
    Fill({ "shard", "shard", "shard", "arrow", "arrow", "ale" })
    for _, on in ipairs({ false, true }) do
        local how = (", Combine Stacks %s, run %d"):format(tostring(on), run)
        combine, values.soulSign, values.soulStacks = on, true, ""
        values.ammoSign, values.ammoStacks = true, ""
        local function Shards(what, joined)
            Draw()
            local sign, ammo, n = view.headers.soul.sign, view.headers.ammo.sign, 0
            for slot = 1, 3 do if bag[slot].shown and bag[slot].stamp == view.stamp then n = n + 1 end end
            Check(what .. how, Title("soul") == "Soul Shards" and n == (joined and 1 or 3) and sign.shown
                and sign.sign == (joined and "+" or "-"))
            Check("and your ammo stays as it was" .. how, ammo.shown and ammo.sign == (on and "+" or "-"))
        end
        Shards("soul shards start as Combine Stacks is", on)
        view.headers.soul.sign.click(view.headers.soul.sign)
        Shards("their sign turns just them the other way", not on)
        for _, joined in ipairs({ "joined", "apart" }) do
            values.soulStacks = joined
            Cat.SetFolded("soul", true)
            Draw()
            Check("folded, the title counts your shards, " .. joined .. how, Title("soul") == "Soul Shards (3)"
                and not view.headers.soul.sign.shown)
            Cat.SetFolded("soul", false)
        end
        values.soulSign, values.soulStacks, values.ammoSign, values.ammoStacks = nil, nil, nil, nil
        Draw()
        Check("turned off, there is no sign" .. how, not view.headers.soul.sign.shown)
    end
end

print(("PASS bags hold places: %d checks"):format(checks))
