-- Loads the Bags module's real layout, categories, sections and tray on stub bags, buttons and a stub mouse, and checks
-- Hide Empty Sections: off, every title is where it was; on, a section you made has no title while nothing is in it, in
-- By Type, By Bag and the bank, and the layout is the one you would have without it; a built-in one is never touched; it
-- is back as soon as an item its rule or pin takes arrives, and a folded one with items stays; one that empties while you
-- look waits until the mouse is off the window, nothing is held and no sort runs; one you just made shows until the window
-- closes; with Hold Places its gap keeps it; and while an item is held the hidden ones are on a strip outside the window
-- that takes the drop, moves no tile, and stays where it is until you let go. The strip is never over a window, the logo that
-- sticks out of it in the Forever skin, the keyring, Bag Space or the other strip while there is room, and is drawn above them.
-- Run from the repo root: lua Tools/regression/test-bags-hide-empty.lua
local checks = 0
local function Check(label, ok) assert(ok, label); checks = checks + 1 end
local function noop() end

local mouse, cursor, sorting, timers, window, trays = nil, nil, false, {}, nil, {}
local screen
local Widget = {}
Widget.__index = function(_, key)
    return Widget[key] or (type(key) == "string" and key:find("^%u") and noop or nil)
end
local function New(parent)
    return setmetatable({ parent = parent, shown = true, text = "", scripts = {}, w = 0, h = 0 }, Widget)
end
function Widget:SetText(text) self.text = text end
function Widget:GetUnboundedStringWidth() return 7 * #self.text end
function Widget:Show() self.shown = true end
function Widget:Hide() self.shown = false end
function Widget:SetShown(on) self.shown = on end
function Widget:IsShown() return self.shown end
function Widget:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
function Widget:SetPoint(point, a, b, x, y)
    if type(a) ~= "table" then x, y = a, b end
    self.point, self.x, self.y = point, x, y
end
function Widget:SetScript(name, fn) self.scripts[name] = fn end
function Widget:SetSize(w, h) self.w, self.h = w, h end
function Widget:SetWidth(w) self.w = w end
function Widget:SetHeight(h) self.h = h end
function Widget:GetWidth() return self.w end
function Widget:GetHeight() return self.h end
function Widget:GetEffectiveScale() return self.scale or self.parent and self.parent:GetEffectiveScale() or 1 end
function Widget:SetFrameStrata(strata) self.strata = strata end
function Widget:GetScaledRect()
    local scale, left, bottom, w, h = self:GetEffectiveScale(), self.left, self.bottom, self.w, self.h
    if self.top and bottom then h = self.top - bottom end
    if self.point == "BOTTOMLEFT" then
        local at = screen:GetEffectiveScale() / scale
        left, bottom = self.x + screen.left * at, self.y + screen.bottom * at
    end
    if not (left and bottom) then return nil end
    return left * scale, bottom * scale, w * scale, h * scale
end
function Widget:GetFrameLevel() return 1 end
function Widget:GetParent() return self.parent end
function Widget:GetLeft() return self.left end
function Widget:GetRight() return self.left and self.left + self.w end
function Widget:GetTop() return self.top end
function Widget:GetBottom() return self.bottom end
function Widget:IsMouseOver() return mouse ~= nil and mouse == self end
function Widget:CreateTexture() return New(self) end

local values, listeners = {}, {}
local color = { r = 1, g = 1, b = 1 }
local ns = {
    L = function(s) return s end, AccountSettings = function() return {} end,
    THEME = { accent = color, muted = color, panel = color, line = color }, FEATURES = { bags = { hideEmpty = false } },
    Font = New, Hairline = function(line) return line end, Border = noop, Solid = New,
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
        Parts = { Link = function() return New() end, SetLink = noop, Backdrop = New, WindowEdge = noop } },
}
local tooltip, told = New(), {}
screen = New()
function tooltip.AddLine(_, text) told[#told + 1] = text end
screen.h, screen.w, screen.left, screen.bottom = 1000, 1600, 0, 0
local env = setmetatable({
    _G = { NaowhForever = ns }, UIParent = screen, unpack = unpack,
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    CreateFrame = function(_, _, parent)
        local frame = New(parent)
        if parent == window then trays[#trays + 1] = frame end
        return frame
    end,
    GetCursorInfo = function() if cursor then return "item", cursor end end,
    ClearCursor = function() cursor = nil end, IsModifierKeyDown = noop,
    GameTooltip = tooltip, C_AddOns = { IsAddOnLoaded = noop }, bit = { band = function() return 0 end },
    C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end },
    C_Item = { GetItemClassInfo = noop, GetItemSubClassInfo = noop, GetItemInfo = noop },
    C_Container = { GetContainerNumFreeSlots = function() return 0, 0 end, PickupContainerItem = noop },
    Enum = { BagIndex = setmetatable({ Backpack = 0 }, { __index = function() return 99 end }),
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
Check("it is off until you switch it on", ns.BagsSettings.Get("hideEmpty") == false)
Load("NaowhForever_Bags/Constants.lua")
Load("NaowhForever_Bags/Rules/Lock.lua")
local B = ns.Bags
for _, file in ipairs({ "Checks", "Groups", "Splits", "Categories", "Sections" }) do
    Load("NaowhForever_Bags/Rules/" .. file .. ".lua")
end

local SLOTS, STEP, GAP = 20, 41, 4
local bag = {}
B.Items = { SetNames = function() return {} end, Fresh = function(f) return f end,
    Facts = function(_, slot) return bag[slot].facts end }
for slot = 1, SLOTS do
    local button = New()
    button.shown, button.GetParent = false, function() return { GetID = function() return 0 end } end
    button.GetID = function() return slot end
    bag[slot] = button
end
local held
B.Button = { Free = noop, Total = noop, OnDrop = noop, Held = function() return held end,
    Take = function()
        local from = held
        held = nil
        return from
    end,
    Draw = function(button) return button.facts ~= nil end }
B.Rule = { Lines = noop }
B.News, B.Haul, B.Sorter = {}, { Together = function() return true end }, { Running = function() return sorting end }
B.Themes = { Header = function() return color end, Paint = noop, OnChange = noop }
B.Grid = {
    Step = function() return STEP end, Holder = noop, Hide = noop, HideFrom = noop,
    Size = function() return SLOTS end, Free = function() return 0 end,
    Slot = function(_, slot) return bag[slot] end, At = function(_, slot) return bag[slot] end,
    Width = function(c) return c > 0 and c * STEP - GAP or 0 end,
    Height = function(r) return r > 0 and r * STEP - GAP or 0 end,
    Put = function(button, _, left, top) button.x, button.top, button.shown = left, top, true end,
    Each = function(fn) for i, button in ipairs(bag) do if button.shown then fn(button, 0, i) end end end,
}
Load("NaowhForever_Bags/View/Layout.lua")
Load("NaowhForever_Bags/View/Tray.lua")
local Layout, Cat, Sec, Tray = B.Layout, B.Categories, B.Sections, B.Tray

local ITEMS = { axe = { id = 1, classID = 4 }, bow = { id = 2, classID = 4 }, ale = { id = 11, classID = 0, stack = 20 },
    bun = { id = 12, classID = 0, stack = 20 }, ore = { id = 21, classID = 7, stack = 20 } }
local function Put(slot, name)
    if not name then
        bag[slot].facts = nil
        return
    end
    local f = { name = name, quality = 1, count = 1, subclassID = 1 }
    for k, v in pairs(ITEMS[name]) do f[k] = v end
    bag[slot].facts = f
end
local function Fill(names) for slot = 1, SLOTS do Put(slot, names[slot]) end end

window = New()
window.left, window.top, window.bottom, window.w = 600, 700, 100, 400
local LOGO, HEADER = 24, 46
local function Inside(logo)
    function logo.GetScaledRect()
        if not window.left then return nil end
        return window.left + 9, window.top - (HEADER + LOGO) / 2, LOGO, LOGO
    end
    return logo
end
window.logo = Inside(New(window))
if Tray.Avoid then Tray.Avoid(window) end
local function View(kind)
    local v = Layout.New(New(window), kind)
    v.Redraw = function() v.redrawn = true end
    return v
end
local view = View("bags")
local combine, only
local function Draw(v)
    v = v or view
    Layout.Reset(v)
    v.height = values.byBag and Layout.ByBag(v, { 0 }, 10, 0, nil, nil, combine)
        or Layout.Categories(v, { 0 }, 10, 0, only, nil, combine)
    Layout.Done(v)
    Layout.Leave(v)
    return v.height
end
local function Reopen(v)
    Layout.Closed(v or view)
    Layout.Rerank(v or view)
    return Draw(v)
end
local function Tick()
    local due = timers
    timers = {}
    for _, fn in ipairs(due) do fn() end
    if view.redrawn then
        view.redrawn = nil
        Check("a wait that ends asks for the layout", Layout.NeedsPlace(view, {}))
        Draw()
    end
end
local function Title(id, v)
    local header = (v or view).headers[(values.byBag and "bag:" or "") .. id]
    return header and header.shown and header.text.text or nil
end
local function Shot(v)
    v = v or view
    local out = { "h" .. v.height }
    for key, header in pairs(v.headers) do
        if header.shown then out[#out + 1] = ("%s@%d,%d %s"):format(key, header.x, header.y, header.text.text) end
    end
    for slot, button in ipairs(bag) do
        if button.shown then out[#out + 1] = ("%d@%d,%d"):format(slot, button.x, button.top) end
    end
    table.sort(out)
    return table.concat(out, " ")
end
local function Same(a, b) return a == b or error("expected\n" .. a .. "\ngot\n" .. b, 2) end

-- Both views, and the bank, which has its own By Bag sections.
for _, case in ipairs({ { "By Type", false, "bags" }, { "By Bag", true, "bags" }, { "the bank By Bag", true, "bank" } }) do
    local name, byBag, kind = case[1], case[2], case[3]
    local how = " (" .. name .. ")"
    local store = byBag and Sec.For(kind) or Cat
    values = { byBag = byBag }
    for _, fn in ipairs(listeners) do fn(byBag and "bagSections" or "catCustom") end
    view, mouse, timers = View(kind), nil, {}
    Fill({ "axe", "ore", "ale" })
    Reopen()
    local without = Shot()
    local bows = store.Add("Bows", "bow")
    Draw()
    local off = Shot()
    Check("off, an empty section shows with its count" .. how, Title(bows) == "Bows (0)" and off ~= without
        and #Layout.Out(view) == 0 and #timers == 0)
    if byBag then
        local C = B.C
        Check("and takes its own room above your items" .. how, view.headers["bag:" .. bows].y == 2
            and bag[1].top == C.LABEL_H + C.SECTION_GAP)
    end

    values.hideEmpty = true
    Draw()
    Check("on, it has no title, and all is as if you had not made it" .. how, Title(bows) == nil
        and Same(without, Shot()))
    Check("and it is listed as out of sight" .. how, table.concat(Layout.Out(view), ",") == bows)
    values.hideEmpty = false
    Draw()
    Check("off again, everything is where it was" .. how, Same(off, Shot()) and #Layout.Out(view) == 0)
    values.hideEmpty = true
    Draw()

    Put(5, "bow")
    Draw()
    Check("an item its rule takes brings it back" .. how, Title(bows) == "Bows" and bag[5].cat == bows)
    store.SetFolded(bows, true)
    Draw()
    Check("folded with an item in it, it stays" .. how, Title(bows) == "Bows (1)" and #timers == 0)
    store.SetFolded(bows, false)
    Draw()

    mouse = window
    Put(5)
    if byBag then
        Check("a used-up item leaves its slot where it is" .. how, not Layout.NeedsPlace(view, { [0] = true }))
        Layout.Leave(view)
        Tick()
        Check("so the title waits too while the mouse is there" .. how, Title(bows) == "Bows")
    else
        Draw()
    end
    Draw()
    Check("emptied under the mouse, its title waits" .. how, Title(bows) == "Bows (0)" and #timers == 1)
    Draw()
    Check("with one timer however often it draws" .. how, #timers == 1)
    Tick()
    Check("and goes on waiting" .. how, Title(bows) == "Bows (0)" and #timers == 1)
    mouse, cursor = nil, 1
    Tick()
    Check("while an item is held" .. how, Title(bows) == "Bows (0)" and #timers == 1)
    cursor, sorting = nil, true
    Tick()
    Check("or a sort runs" .. how, Title(bows) == "Bows (0)" and #timers == 1)
    sorting = false
    Tick()
    Check("then it goes, and no timer is left" .. how, Title(bows) == nil and #timers == 0)
    Reopen()
    Check("and opened again all is as if you had not made it" .. how, Same(without, Shot()))

    Put(5, "bow")
    mouse = window
    Draw()
    Put(5)
    Draw()
    Put(6, "bow")
    Draw()
    Check("a moved item that was in no slot for a moment never costs the title" .. how, Title(bows) == "Bows")
    Tick()
    Check("and the wait ends there" .. how, #timers == 0 and Title(bows) == "Bows")
    if byBag then
        mouse = nil
        Put(6)
        Layout.Leave(view)
        Tick()
        Check("a slot used up in place goes once the mouse is away" .. how, Title(bows) == nil)
        Put(6, "bow")
        Put(7, "bow")
        Draw()
        Put(6)
        Layout.Leave(view)
        Check("but not while another is left in the section" .. how, #timers == 0)
        Put(7)
        mouse = window
    else
        Put(6)
    end
    Draw()
    window.shown = false
    Tick()
    Check("a closed window waits for nothing" .. how, #timers == 0 and not view.redrawn)
    window.shown, mouse = true, nil
    Put(6, "bow")
    Draw()
    Put(6)
    Reopen()
    Check("opened again, what emptied is out of sight at once" .. how, Title(bows) == nil and #timers == 0)
    Put(6, "bow")
    Draw()
    Put(6)
    mouse = window
    Draw()
    Check("closed while a title waits" .. how, Title(bows) == "Bows (0)")
    Reopen()
    Check("it is gone when the window opens, mouse there or not" .. how, Title(bows) == nil)
    Tick()
    mouse = nil
    Check("and the wait with it" .. how, #timers == 0 and Title(bows) == nil)

    local keep = store.Add("Keep", "nothing like this")
    Draw()
    Check("one you just made shows while empty" .. how, Title(keep) == "Keep (0)" and Title(bows) == nil)
    Tick()
    Draw()
    Check("for as long as the window is open" .. how, Title(keep) == "Keep (0)")
    store.Remove(keep)
    Draw()
    keep = store.Add("Again", "nothing like this")
    Draw()
    Check("so does one made in place of one you deleted" .. how, Title(keep) == "Again (0)")
    Reopen()
    Check("and it is out of sight once the window opens again" .. how, Title(keep) == nil
        and table.concat(Layout.Out(view), ",") ~= "" and #Layout.Out(view) == 2)
    store.Remove(keep)
    Reopen()

    -- The strip: what you can still drop on.
    local seen = Shot()
    Tray.Update(view)
    local first = #timers
    cursor, held = 1, bag[1]
    Tray.Update(view)
    local tray = trays[#trays]
    Check("holding an item, the strip shows" .. how, tray and tray:IsShown() and tray.chips[1].text.text == "Bows")
    local chip = tray.chips[1]
    Check("and not a tile or title moves" .. how, Same(seen, Shot()) and #timers == first)
    Check("above the window, outside it" .. how, tray.x == window.left and tray.y > window.top)
    local x, y = tray.x, tray.y
    window.bottom = 60
    local more = store.Add("More", "nothing like this")
    Reopen()
    Tray.Update(view)
    Check("while you hold it the strip stays put as the window grows beside it" .. how, tray.x == x and tray.y == y
        and tray.chips[2] == nil)
    window.top, window.bottom = 760, 100
    Tray.Update(view)
    Check("but not when the window grows over it" .. how, tray.x == x and tray.y > window.top)
    window.top = 700
    chip.scripts.OnReceiveDrag(chip)
    Check("a drop pins the item to the section" .. how, store.PinOf(1) == bows and cursor == nil)
    Tray.Update(view)
    Check("and the strip goes" .. how, not tray:IsShown())
    Draw()
    Check("with the section back in its place" .. how, Title(bows) == "Bows" and bag[1].cat == bows)
    cursor = 1
    Tray.Update(view)
    Check("the next hold has the ones hidden by then" .. how, tray:IsShown() and tray.chips[1].text.text == "More"
        and (tray.chips[2] == nil or not tray.chips[2].shown))
    told = {}
    chip.scripts.OnEnter(chip)
    Check("pointed at, a title says what a drop does" .. how, told[1] == "Drop an item here to pin it to this section."
        and #told == 1 and chip.parent == tray)
    tooltip.shown, tooltip.IsOwned = true, function(_, owner) return owner == tray.chips[2] end
    chip.scripts.OnHide(chip)
    Check("another tip is left alone as a title goes" .. how, tooltip.shown)
    tooltip.IsOwned = function(_, owner) return owner == chip end
    chip.scripts.OnHide(chip)
    Check("and its own is taken along" .. how, not tooltip.shown)
    chip.scripts.OnClick(chip, "LeftButton")
    Check("a click with it held drops it too" .. how, store.PinOf(1) == more and cursor == nil)
    cursor, sorting = 1, true
    Tray.Update(view)
    Check("a sort's own moves don't bring it up" .. how, not tray:IsShown())
    sorting = false
    store.Remove(more)
    store.Pin(1, nil)
    store.Pin(2, bows)
    Reopen()

    window.top, window.bottom = 990, 300
    Tray.Update(view)
    Check("with no room above, it is below" .. how, tray:IsShown() and tray.y + tray.h < window.bottom)
    Tray.Update(view)
    cursor = nil
    Tray.Update(view)
    window.bottom, cursor = 10, 1
    Tray.Update(view)
    local across = tray.y + tray.h == window.top
    Check("with none there either, it is on the left" .. how, across and tray.x + tray.w < window.left)
    cursor, window.left = nil, 5
    Tray.Update(view)
    cursor = 1
    Tray.Update(view)
    Check("or the right" .. how, tray.y + tray.h == window.top and tray.x > window.left + window.w)
    cursor, screen.w = nil, 420
    Tray.Update(view)
    cursor = 1
    Tray.Update(view)
    Check("and on a window that fills the screen, at its top, beside the logo" .. how, tray.y + tray.h == screen.h
        and tray.x > window.left + 9 + LOGO and tray.x + tray.w <= window.left + window.w)
    window.left, screen.w = 600, 1600
    window.top, window.bottom = 700, 100
    ns.BagsSettings.Set("hideEmpty", false)
    Check("switched off, it goes" .. how, not tray:IsShown())
    Tray.Update(view)
    Check("and stays away" .. how, not tray:IsShown())
    values.hideEmpty, cursor = true, nil

    for i = 1, 30 do store.Add("Long Section Name " .. i, "nothing like this") end
    Reopen()
    cursor = 1
    Tray.Update(view)
    Check("many fit beside the logo" .. how, tray.w <= window.w - (9 + LOGO) - 4)
    local pad, tall, lines, fits, apart = B.C.BAG_PAD, 24, {}, true, true
    for i, c in ipairs(tray.chips) do
        lines[c.y] = (lines[c.y] or 0) + 1
        fits = fits and c.shown and c.w > 7 * #c.text.text and c.x >= pad and c.x + c.w <= tray.w - pad
            and -c.y >= pad + B.C.LABEL_H and -c.y + tall <= tray.h - pad
        for j = 1, i - 1 do
            local d = tray.chips[j]
            apart = apart and (c.y ~= d.y and math.abs(c.y - d.y) > tall or c.y == d.y and c.x > d.x + d.w)
        end
    end
    local rows, most = 0, 0
    for _, n in pairs(lines) do rows, most = rows + 1, math.max(most, n) end
    Check("many wrap inside the window's width" .. how, #tray.chips == 31 and rows > 5 and most > 1 and tray.w <= window.w)
    Check("each inside the strip, under its heading, and none on another" .. how, fits and apart)
    for _, s in ipairs(byBag and { unpack(values.bagSections[kind]) } or { unpack(values.catCustom) }) do
        if s.id ~= bows then store.Remove(s.id) end
    end
    cursor = nil
    Tray.Update(view)
    Reopen()
    cursor = 1
    Tray.Update(view)
    local left = 0
    for _, c in ipairs(tray.chips) do if c.shown then left = left + 1 end end
    Check("and with fewer the next time, only those" .. how, left == 1 and tray.w < 200
        and tray.head.text == "Empty Sections")
    store.Add("One More", "nothing like this")
    cursor = nil
    Tray.Update(view)
    Reopen()
    cursor = 1
    Tray.Update(view)
    Check("and with more again, all of them" .. how, tray.chips[1].shown and tray.chips[2].shown and not tray.chips[3].shown)
    window.left = nil
    cursor = nil
    Tray.Update(view)
    cursor = 1
    Tray.Update(view)
    Check("a window with no place yet has no strip" .. how, not tray:IsShown())
    window.left = 600
    cursor = nil
    Tray.Update(view)
end

-- By Type only: built-in sections, groups, hidden ones, splits, one bag, Hold Places, Combine Stacks.
values = { hideEmpty = true }
for _, fn in ipairs(listeners) do fn("catCustom") end
view = View("bags")
Fill({ "axe", "ore" })
Reopen()
local built = Title("gear")
local bows, buns = Cat.Add("Bows", "bow"), Cat.Add("Buns", "bun")
Reopen()
Check("a built-in section is never listed", built == "Equipment" and #Layout.Out(view) == 2)
local group = B.Groups.New("Mine")
Cat.SetGroup(bows, group)
Cat.SetGroup(buns, group)
Cat.SetBreak(bows, true)
Draw()
Check("a group of nothing but hidden sections has no title", view.headers["group:" .. group] == nil
    or not view.headers["group:" .. group].shown)
Put(5, "bun")
Draw()
Check("it is back with the first item, and only that section", view.headers["group:" .. group].shown
    and Title(buns) == "Buns" and Title(bows) == nil)
Cat.SetFolded(group, true)
Draw()
Check("folded, it counts what is there", view.headers["group:" .. group].text.text == "Mine (1)")
Cat.SetFolded(group, false)
Draw()
Cat.SetHidden(bows, true)
Draw()
Check("one you hid yourself is not listed as empty", #Layout.Out(view) == 0)
Cat.SetHidden(bows, false)
Draw()
Check("unhidden, it shows, or the click would seem to do nothing", Title(bows) == "Bows (0)")
Reopen()
Check("until the window closes", Title(bows) == nil)
B.Splits.Set(buns, "quality")
Draw()
Put(5)
mouse = window
Draw()
Check("a section in parts waits as one title", Title(buns) == "Buns (0)")
mouse = nil
Tick()
Check("and goes", Title(buns) == nil)
B.Splits.Set(buns, nil)

Put(5, "bun")
Draw()
only = 7
Draw()
Check("looking at another bag, its title goes at once", Title(buns) == nil and #timers == 0)
only = nil
mouse = window
Put(5)
Draw()
Put(5, "bun")
Draw()
Put(5)
Draw()
Check("one that waits", Title(buns) == "Buns (0)")
only = 7
Draw()
Check("does not in another bag", Title(buns) == nil)
only, mouse = nil, nil
Tick()
Put(5, "bun")
Draw()
Check("and is back with all of them", Title(buns) == "Buns")
values.byBag = true
Draw()
values.byBag = nil
Put(5)
Draw()
Check("so does turning to the other view", Title(buns) == nil and #timers == 0)

values.holdPlaces = true
Put(5, "bun")
Reopen()
Put(5)
Draw()
local kept = Shot()
Tick()
Check("Hold Places keeps an emptied section and its gap", Title(buns) == "Buns (0)" and Same(kept, Shot()))
Reopen()
Check("until the bags open again", Title(buns) == nil)
values.holdPlaces = false

combine = true
Fill({ "axe", "bun", "bun" })
Reopen()
Check("combined stacks count as one item in it", Title(buns) == "Buns" and Title(bows) == nil)
Put(2)
Put(3)
Draw()
Tick()
Check("and none leaves it empty", Title(buns) == nil)
combine = nil

-- Random bags, sections, folds and groups: on, the layout is always the one with the empty sections deleted.
local NAMES = { "axe", "bow", "ale", "bun", "ore" }
for seed = 1, tonumber(arg and arg[1]) or 60 do
    math.randomseed(seed)
    local byBag = seed % 2 == 0
    values = { byBag = byBag, layout = ({ "flow", "columns", "rows" })[seed % 3 + 1], foldEmpty = seed % 5 ~= 0 }
    for _, fn in ipairs(listeners) do fn(byBag and "bagSections" or "catCustom") end
    view, combine, timers = View("bags"), seed % 4 > 1, {}
    local store = byBag and Sec.For("bags") or Cat
    local mine = {}
    for i = 1, math.random(1, 6) do
        local id = store.Add("S" .. i, NAMES[math.random(#NAMES)])
        mine[#mine + 1] = id
        if math.random(4) == 1 then store.SetFolded(id, true) end
        if not byBag and math.random(3) == 1 then Cat.SetBreak(id, true) end
    end
    if not byBag and #mine > 2 then
        local g = B.Groups.New("G")
        Cat.SetGroup(mine[1], g)
        Cat.SetGroup(mine[2], g)
    end
    for _ = 1, 12 do
        for _ = 1, 4 do Put(math.random(SLOTS), math.random(3) > 1 and NAMES[math.random(#NAMES)] or nil) end
        values.hideEmpty = true
        Draw()
        Tick()
        Reopen()
        local got, out = Shot(), Layout.Out(view)
        local filled = {}
        for slot = 1, SLOTS do
            local id = bag[slot].facts and (byBag and Sec.Of("bags", bag[slot].facts) or not byBag and Cat.Of(bag[slot].facts))
            if id then filled[id] = true end
        end
        local listed = {}
        for _, id in ipairs(out) do listed[id] = true end
        for _, id in ipairs(mine) do
            Check("seed " .. seed .. ": a section is listed exactly when nothing is in it", (listed[id] == true) == not filled[id])
        end
        local saved = {}
        for k, v in pairs(values) do saved[k] = v end
        local key = byBag and "bagSections" or "catCustom"
        local list, left = byBag and values.bagSections.bags or values.catCustom, {}
        for _, s in ipairs(list) do if filled[s.id] then left[#left + 1] = s end end
        values.hideEmpty = false
        values[key] = byBag and { bags = left } or left
        for _, fn in ipairs(listeners) do fn(key) end
        Reopen()
        Check("seed " .. seed .. ": the layout is the one without the empty sections", Same(Shot(), got))
        values[key] = saved[key]
        for _, fn in ipairs(listeners) do fn(key) end
    end
end

-- Random things while the window stays open: a section with items always has its title, one that never had any never does,
-- and once the mouse is off and nothing is held every empty one goes and nothing is left waiting.
for seed = 1, tonumber(arg and arg[1]) or 60 do
    math.randomseed(seed)
    local byBag = seed % 2 == 0
    values = { byBag = byBag, hideEmpty = true, holdPlaces = seed % 5 == 0 }
    for _, fn in ipairs(listeners) do fn(byBag and "bagSections" or "catCustom") end
    view, combine, timers, cursor, mouse, sorting = View("bags"), seed % 4 > 1, {}, nil, nil, false
    local store = byBag and Sec.For("bags") or Cat
    local mine, had = {}, {}
    for _, name in ipairs(NAMES) do mine[store.Add(name, name)] = name end
    Fill({})
    Reopen()
    for _ = 1, 40 do
        local what = math.random(6)
        if what <= 3 then
            Put(math.random(6), math.random(2) == 1 and NAMES[math.random(#NAMES)] or nil)
        elseif what == 4 then
            mouse = mouse == nil and window or nil
        elseif what == 5 then
            cursor = cursor == nil and 1 or nil
        else
            sorting = not sorting
        end
        if byBag and not Layout.NeedsPlace(view, { [0] = true }) then Layout.Leave(view) else Draw() end
        Tray.Update(view)
        if math.random(3) == 1 then Tick() end
        for id, name in pairs(mine) do
            local any = false
            for slot = 1, SLOTS do any = any or (bag[slot].facts ~= nil and bag[slot].facts.name == name) end
            had[id] = had[id] or any
            Check("seed " .. seed .. ": one with items has a title", not any or Title(id) ~= nil)
            Check("seed " .. seed .. ": one that never had any has none", had[id] or Title(id) == nil)
        end
        Check("seed " .. seed .. ": one wait at a time", #timers <= 1)
    end
    mouse, cursor, sorting = nil, nil, false
    Tray.Update(view)
    Tick()
    Tick()
    if values.holdPlaces and not byBag then Reopen() end
    for id, name in pairs(mine) do
        local any = false
        for slot = 1, SLOTS do any = any or (bag[slot].facts ~= nil and bag[slot].facts.name == name) end
        Check("seed " .. seed .. ": left alone, only those with items have a title", (Title(id) ~= nil) == any)
    end
    Check("seed " .. seed .. ": and nothing waits", #timers == 0)
end

-- The strip and all that sticks out: the logo and title bar of the Forever skin, the keyring, Bag Space, the bank and its
-- strip. Sizes are the ones the skin draws; the ring's art is wider than the logo's own frame.
local SIDE, TITLE_H, RING, RING_X, RING_TOP = 2, 21, 78, -15, 38
local function Box(region)
    local left, bottom, w, h = region:GetScaledRect()
    return { left, bottom, left + w, bottom + h }
end
local function Over(a, b) return a[1] < b[3] - 0.01 and a[3] > b[1] + 0.01 and a[2] < b[4] - 0.01 and a[4] > b[2] + 0.01 end
local function Skinned(frame, on)
    frame.forever = nil
    if not on then return end
    local chrome, ring = New(frame), New(frame)
    function chrome.GetScaledRect()
        local s = frame:GetEffectiveScale()
        return (frame.left - SIDE) * s, (frame.bottom - SIDE) * s, (frame.w + 2 * SIDE) * s,
            (frame.top - frame.bottom + TITLE_H + SIDE) * s
    end
    function ring.GetScaledRect()
        local s = frame:GetEffectiveScale()
        return (frame.left + RING_X) * s, (frame.top + RING_TOP - RING) * s, RING * s, RING * s
    end
    chrome.portrait = { [math.random(2) == 1 and "ringArt" or "ring"] = ring }
    frame.forever = chrome
end
local function Logo(frame)
    local portrait = frame.forever and frame.forever.portrait
    return portrait and (portrait.ringArt or portrait.ring) or frame.logo
end

values = { hideEmpty = true, byBag = true }
for _, fn in ipairs(listeners) do fn("bagSections") end
view, mouse, cursor, sorting, timers, combine = View("bags"), nil, nil, false, {}, nil
Fill({ "axe", "ore" })
for _, name in ipairs({ "Camping Gear", "Consumes", "Vendor" }) do Sec.Add("bags", name, "nothing like this") end
Reopen()
window.left, window.top, window.bottom, window.w = 600, 700, 100, 400
Skinned(window, true)
cursor = 1
Tray.Update(view)
local strip = trays[#trays]
Check("the strip is clear of the NF logo", strip:IsShown() and not Over(Box(strip), Box(Logo(window))))
Check("and of the title bar the logo is on", not Over(Box(strip), Box(window.forever)))
Check("close above it, inside the window's width", strip.y - (window.top + TITLE_H) <= 10 and strip.x > window.left
    and strip.x + strip.w <= window.left + window.w)
Check("and drawn above every bag window, raised or not", strip.strata == "DIALOG")
cursor = nil
Tray.Update(view)

window.top = 990
cursor = 1
Tray.Update(view)
local wasX, wasY = strip.x, strip.y
Check("with no room above, it is below", wasY + strip.h < window.bottom)
window.top = 700
Tray.Update(view)
Check("where it stays, though there is room above by now", strip.x == wasX and strip.y == wasY)
cursor = nil
Tray.Update(view)
window.top, window.bottom, cursor = 990, 10, 1
Tray.Update(view)
wasX, wasY = strip.x, strip.y
Check("left of the window, clear of the logo there", wasX + strip.w < window.left + RING_X)
window.top, window.bottom = 800, 100
Tray.Update(view)
Check("where it stays too", strip.x == wasX and strip.y == wasY)
cursor = nil
Tray.Update(view)
window.left, window.top, window.bottom, cursor = -120, 700, 100, 1
Tray.Update(view)
Check("a window half off the screen has it on the screen, above", strip.x == 0
    and strip.y > window.top + TITLE_H)
cursor, window.left = nil, 600
Tray.Update(view)

local bank, flyout, card = New(), New(), New()
bank.logo = New(bank)
Tray.Avoid(bank)
Tray.Avoid(flyout)
env._G.NaowhForeverBagSpace = { card = card }
local bankView = Layout.New(New(bank), "bank")
local clear, tight, bankStrip, both = 0, 0, nil, 0
env.CreateFrame = function(_, _, parent)
    local frame = New(parent)
    if parent == bank then bankStrip = bankStrip or frame end
    return frame
end
for seed = 1, tonumber(arg and arg[1]) or 300 do
    math.randomseed(seed)
    local R = math.random
    screen.w, screen.h, screen.scale = R(1000, 2400), R(700, 1200), R(50, 110) / 100
    screen.left, screen.bottom = R(0, 1) * 20, R(0, 1) * 20
    local wide, tall = (screen.left + screen.w) * screen.scale, (screen.bottom + screen.h) * screen.scale
    local leftmost, lowest = screen.left * screen.scale, screen.bottom * screen.scale
    window.scale = screen.scale * R(70, 130) / 100
    bank.scale = window.scale
    local function Move(frame, side)
        frame.w = R(300, 480)
        local h = math.min(R(150, 900), tall / frame.scale - 60)
        local x = side == 1 and R(-20, 80) or R(-20, math.max(0, math.floor(wide / frame.scale - frame.w + 20)))
        frame.left, frame.bottom = x, R(0, math.max(0, math.floor(tall / frame.scale - h)))
        frame.top = frame.bottom + h
    end
    Move(window, R(2))
    Move(bank, 1)
    bank.shown = R(2) == 1
    local skin = R(3) > 1
    Skinned(window, skin)
    Skinned(bank, skin)
    for _, frame in ipairs({ window, bank }) do
        if not skin then
            function frame.logo.GetScaledRect()
                local s = frame:GetEffectiveScale()
                return (frame.left + 9) * s, (frame.top - (HEADER + LOGO) / 2) * s, LOGO * s, LOGO * s
            end
        end
    end
    flyout.shown, flyout.scale, flyout.w, flyout.h = R(3) == 1, window.scale, 180, R(60, 300)
    flyout.left = R(2) == 1 and window.left - flyout.w - 4 or window.left + window.w + 4
    flyout.bottom = window.top - flyout.h
    card.shown, card.scale, card.w, card.h = R(3) == 1, screen.scale, R(80, 260), R(50, 120)
    card.left = window.left * window.scale / card.scale
    card.bottom = R(2) == 1 and (window.top * window.scale) / card.scale + 4 or (window.bottom * window.scale) / card.scale - card.h - 4
    values.bagSections = nil
    for _, fn in ipairs(listeners) do fn("bagSections") end
    for i = 1, R(1, 12) do Sec.Add("bags", ("Section "):rep(R(2)) .. i, "nothing like this") end
    if R(2) == 1 then Sec.Add("bank", "Stuff", "nothing like this") end
    Reopen()
    Draw(bankView)
    Reopen(bankView)
    cursor = nil
    Tray.Update(view)
    Tray.Update(bankView)
    local function Strips()
        return bank.shown and bankStrip and { strip, bankStrip } or { strip }
    end
    local function Judge(what)
        for _, s in ipairs(Strips()) do
            if s:IsVisible() then
                local at, own, walls = Box(s), s:GetParent(), {}
                local how = ("seed %d, %s: "):format(seed, what)
                Check(how .. "it is on the screen", at[1] >= leftmost - 0.01 and at[2] >= lowest - 0.01 and at[3] <= wide + 0.01 and at[4] <= tall + 0.01)
                Check(how .. "it is drawn above", s.strata == "DIALOG")
                for _, frame in ipairs({ window, bank, flyout, card }) do
                    if frame:IsShown() then
                        walls[#walls + 1] = Box(frame.forever or frame)
                        if frame.forever then walls[#walls + 1] = Box(Logo(frame)) end
                    end
                end
                for _, other in ipairs(Strips()) do
                    if other ~= s and other:IsVisible() then walls[#walls + 1] = Box(other) end
                end
                local hit, most = false, { wide, tall, 0, 0 }
                for _, wall in ipairs(walls) do
                    hit = hit or Over(at, wall)
                    for i = 1, 2 do most[i], most[i + 2] = math.min(most[i], wall[i]), math.max(most[i + 2], wall[i + 2]) end
                end
                local w, h, gap = at[3] - at[1], at[4] - at[2], 5 * window.scale
                local room = tall - most[4] >= h + gap or most[2] - lowest >= h + gap or most[1] - leftmost >= w + gap or wide - most[3] >= w + gap
                Check(how .. "with room for it, it covers nothing", not (hit and room))
                local inside = own.left * own.scale >= leftmost and (own.left + own.w) * own.scale <= wide
                Check(how .. "it never covers its own logo", not inside or not Over(at, Box(Logo(own))))
                if hit then tight = tight + 1 else clear = clear + 1 end
            end
        end
    end
    cursor = 1
    Tray.Update(view)
    if bank.shown then Tray.Update(bankView) end
    Judge("picked up")
    if bank.shown and bankStrip and bankStrip:IsShown() and strip:IsShown() then both = both + 1 end
    local spots = {}
    for i, s in ipairs(Strips()) do spots[i] = table.concat(Box(s), ",") end
    Tray.Update(view)
    for i, s in ipairs(Strips()) do
        Check("seed " .. seed .. ": nothing changed, nothing moves", spots[i] == table.concat(Box(s), ","))
    end
    window.top = math.min(window.top + R(0, 120), tall / window.scale)
    window.bottom = math.max(0, window.bottom - R(0, 120))
    if not bank.shown and R(2) == 1 then
        bank.shown = true
        Tray.Update(bankView)
    end
    Tray.Update(view)
    Judge("the windows changed while it is held")
end
Check("the random windows have both room and none", clear > 3 * tight and tight > 0
    and both > 0)

print(("PASS bags hide empty: %d checks"):format(checks))
