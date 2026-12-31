-- Run with Lua 5.1 from the repository root: the bag window (NaowhForever_Bags/UI/Window.lua) and a button for
-- every slot (NaowhForever_Bags/View/Grid.lua) are ready before a fight. The game blocks item use on a button an
-- addon made in combat until a reload, so bags first opened in a fight must find every button already made.
local checks = 0
local function check(label, ok) assert(ok, label); checks = checks + 1 end
local function noop() end

local BACKPACK, FIRST_BAG, REAGENT, KEYRING = 0, 1, 5, -2
local sizes = { [BACKPACK] = 20, [FIRST_BAG] = 16, [REAGENT] = 14, [KEYRING] = 4 }
local settings = { categories = false, reagentSection = true, keyringSection = true, columns = 10, scale = 1,
    barMode = "always", font = "", goldSize = 12, slotSize = 37, spacing = 4 }
local fighting, sorting, holding, behind, quiver = false, false, nil, nil, nil
local sorted, frozen
local pouch = { key = "ammoBag" }
local fresh, held = {}, {}
local note, repaint, gold = nil, nil, { r = 1, g = 1, b = 1 }
local box
local frames, timers, made = {}, {}, {}
local B, changed, shown
local avoided = 0

local function Region()
    local r = setmetatable({ scripts = {}, events = {}, shown = true },
        { __index = function(_, key) return key:find("^%u") and noop or nil end })
    function r:SetScript(name, fn) self.scripts[name] = fn end
    r.HookScript = r.SetScript
    function r:RegisterEvent(event) self.events[event] = true end
    function r:UnregisterEvent(event) self.events[event] = nil end
    function r:UnregisterAllEvents() self.events = {} end
    function r:Show()
        self.shown = true
        if self.scripts.OnShow then self.scripts.OnShow(self) end
    end
    function r:Hide()
        self.shown = false
        if self.scripts.OnHide then self.scripts.OnHide(self) end
    end
    function r:SetShown(on) self.shown = on == true end
    function r:IsShown() return self.shown end
    function r:GetStringWidth() return 10 end
    return r
end
local function With(...)
    local r = Region()
    for _, key in ipairs({ ... }) do r[key] = Region() end
    return r
end
local function Window()
    local w = With("backdrop", "title", "subtitle", "resizeGrip")
    w.shown = false
    return w
end
local function Labelled() return With("label") end
local function Note()
    note = With("text")
    note.text.SetTextColor = function(self, r, g, b) self.color = r .. "," .. g .. "," .. b end
    return note
end
local function NewButton(_, bag, slot)
    local button = Region()
    button.bag, button.slot, button.blocked = bag, slot, fighting
    made[#made + 1] = button
    return button
end

local function DrawBags(v, bags)
    for _, bag in ipairs(bags) do
        B.Grid.Holder(v.content, bag)
        for slot = 1, B.Grid.Size(bag) do B.Grid.Slot(bag, slot):Show() end
    end
    return 100
end
local draws = 0
local function DrawByBag(v, bags, _, _, _, tail)
    draws = draws + 1
    DrawBags(v, bags)
    if tail then DrawBags(v, tail) end
    return 100
end

B = { C = setmetatable({ BAGS = { BACKPACK, FIRST_BAG }, REAGENT_BAG = REAGENT, KEYRING = KEYRING, BANK_BAGS = {},
    ACCOUNT_BAGS = {} },
        { __index = function() return 1 end }),
    Settings = { Get = function(key) return settings[key] end, OnChange = function(fn) changed = fn end },
    Button = { New = NewButton, Locked = function(button) button.locked = true end }, Items = { SetsChanged = noop, QuestsChanged = noop, LooksChanged = noop }, Sorter = { Blocked = noop, Running = function() return sorting end,
        Run = function(_, _, done) sorting, sorted = true, done end }, Lock = { OnChange = noop },
    Themes = { Paint = noop, OnChange = function(fn) repaint = fn end, FooterColors = noop, Gold = function() return gold end },
    Layout = { Freeze = function(_, on) frozen = on end, New = function(content, kind)
        local v = { content = content }
        shown = kind and v or shown
        return v
    end, Reset = noop, Dim = noop, Forget = noop, Rerank = noop, Settle = noop, Loaded = noop, Catch = noop,
        EachBehind = function(_, fn) if behind then fn(behind, behind.bag, behind.slot) end end,
        Done = noop, Placed = function() return {} end, Section = function() return 0 end,
        AnyJoined = function() return settings.ammoStacks == "joined" end,
        PouchOf = function(bag) return bag == quiver and pouch or nil end, Stacks = function(f) return (f.stack or 1) > 1 end, Plain = DrawBags, ByBag = DrawByBag },
    BagBar = { New = Region, Arrow = Labelled, AlignTitle = noop, Set = noop, Paint = noop, Width = function() return 100 end },
    Mover = { Where = noop, Busy = noop }, QuickBar = { Update = function() return 0 end, Hold = function(height) return height end, Reset = noop }, Tray = { Avoid = function() avoided = avoided + 1 end }, WorthBar = { Update = function() return 0 end }, Takeover = {}, Sections = { Any = noop } }
local rereads = 0
local ns = { Bags = B, UI = {}, L = function(text) return text end, Button = Labelled, Tooltip = noop, Border = noop,
    UIScale = function() return 1 end,
    Shared = { Inventory = { Mine = function() return held end },
        Style = setmetatable({}, { __index = function() return 1 end }), Bags = { AddOwn = noop, OwnUpdated = noop },
        Search = { TipsChanged = function() rereads = rereads + 1 end },
        Parts = setmetatable({ BarButton = Region, Window = Window, TitleBar = Region, FooterBrand = Region, FooterNote = Note, SearchBox = function() box = Region() return box end,
            Backdrop = Region, Coins = tostring }, { __index = function() return noop end }) } }
local env = setmetatable({
    Enum = { ItemClass = { Weapon = 2, Armor = 4 } },
    NaowhForever = ns, wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    CreateFrame = function()
        local f = Region()
        frames[#frames + 1] = f
        return f
    end,
    C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }, GetMoney = function() return 0 end,
    InCombatLockdown = function() return fighting end, GetCursorInfo = function() return holding end,
    C_NewItems = { IsNewItem = function(bag, slot) return fresh[bag .. ":" .. slot] end,
        RemoveNewItem = function(bag, slot) fresh[bag .. ":" .. slot] = nil end },
    C_Item = { GetItemGUID = function(spot) return spot.at end },
    ItemLocation = { CreateEmpty = function()
        return { SetBagAndSlot = function(self, bag, slot) self.at = bag .. ":" .. slot end }
    end },
    C_Container = { GetContainerNumSlots = function(bag) return sizes[bag] or 0 end,
        GetContainerItemID = function() return 118 end,
        GetContainerNumFreeSlots = function() return 0 end },
}, { __index = _G })
env._G = env
for _, path in ipairs({ "NaowhForever_Bags/Rules/News.lua", "NaowhForever_Bags/View/Grid.lua", "NaowhForever_Bags/UI/Window.lua" }) do
    setfenv(assert(loadfile(path)), env)()
end

local function Fire(event, ...)
    for _, f in ipairs(frames) do
        if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
    end
    local due = timers
    timers = {}
    for _, fn in ipairs(due) do fn() end
end
local function Slots()
    local total = 0
    for _, size in pairs(sizes) do total = total + size end
    return total
end
local function Blocked()
    local count = 0
    for _, button in ipairs(made) do if button.blocked then count = count + 1 end end
    return count
end

B.Window.Apply(false)
check("off, nothing is made or listened for", #frames == 0 and #made == 0)

B.Window.Apply(true)
check("on, every slot has its button at login", #made == Slots())
check("the strip of empty sections keeps clear of the window and its keyring", avoided == 2)
check("and the window stays closed", not B.Window.IsShown())
local anyShown = false
for _, button in ipairs(made) do anyShown = anyShown or button:IsShown() end
check("with its buttons hidden until they are placed", not anyShown)

fighting = true
B.Window.Open()
check("first opened in a fight, no button is made", B.Window.IsShown() and #made == Slots())
check("so every item can be used", Blocked() == 0)
check("and tooltip text is read again", rereads == 1)
B.Window.Close()
fighting = false

sizes[FIRST_BAG] = 18
Fire("BAG_UPDATE_DELAYED")
check("a bigger bag gets its buttons with the bags closed", #made == Slots())

fighting = true
sizes[FIRST_BAG] = 20
Fire("BAG_UPDATE_DELAYED")
check("one equipped in a fight waits", #made == Slots() - 2)
fighting = false
Fire("PLAYER_REGEN_ENABLED")
check("and has them when the fight ends", #made == Slots() and Blocked() == 0)

settings.reagentSection = false
local reagents = B.Grid.Holder({}, REAGENT)
B.Window.Open()
Fire("BAG_UPDATE_DELAYED")
check("a bag the window leaves out stays hidden", not reagents:IsShown())

draws = 0
Fire("BAG_UPDATE_DELAYED")
check("with no ammo bag, a bag update doesn't lay the window out again", draws == 0)
quiver = REAGENT
Fire("BAG_UPDATE_DELAYED")
check("a quiver swapped in for a bag of the same size does", draws == 1)
settings.ammoBag = true
B.Window.Relayout()
Fire("BAG_UPDATE_DELAYED")
check("a quiver in the reagent slot follows Show Ammo Bag", reagents:IsShown())
settings.ammoBag, settings.reagentSection = false, true
B.Window.Relayout()
Fire("BAG_UPDATE_DELAYED")
check("and not Show Reagent Bag", not reagents:IsShown())
pouch = { key = "soulBag" }
Fire("BAG_UPDATE_DELAYED")
check("a soul bag there follows Show Soul Bag", not reagents:IsShown())
settings.soulBag = true
changed("soulBag")
Fire("BAG_UPDATE_DELAYED")
check("and shows with it on", reagents:IsShown())
settings.soulBag, pouch, quiver = nil, { key = "ammoBag" }, nil
Fire("BAG_UPDATE_DELAYED")
check("a reagent bag back in its place shows again", reagents:IsShown())

local remarked = {}
B.Button.Remark = function(button) remarked[button] = true end
B.Grid.At(BACKPACK, 2):Hide()
B.Grid.Remark()
check("the marks of a slot out of sight are looked at too", remarked[B.Grid.At(BACKPACK, 1)] and remarked[B.Grid.At(BACKPACK, 2)])
B.Grid.At(BACKPACK, 2):Show()

-- Combine Stacks: an item locked or let go of can move its tile, so the window lays out again.
local laid, placing = 0, B.Layout.ByBag
B.Layout.ByBag = function(...)
    laid = laid + 1
    return placing(...)
end
local potion = B.Grid.At(BACKPACK, 1)
potion.facts = { id = 118, stack = 5 }
local function Lays(event, ...)
    laid = 0
    Fire(event, ...)
    return laid
end
check("without Combine Stacks a lock only grays the item", Lays("ITEM_LOCK_CHANGED", BACKPACK, 1) == 0 and potion.locked)
holding = "item"
Lays("CURSOR_CHANGED")
holding = nil
check("and the cursor isn't followed", Lays("CURSOR_CHANGED") == 0)
settings.combineStacks = true
B.Window.Refresh()
Fire("NONE")
check("with it, a lock lays the window out again", Lays("ITEM_LOCK_CHANGED", BACKPACK, 1) == 1)
check("but not for an item that doesn't stack", Lays("ITEM_LOCK_CHANGED", BACKPACK, 2) == 0)
sorting = true
check("nor while a sort moves things", Lays("ITEM_LOCK_CHANGED", BACKPACK, 1) == 0)
sorting, holding = false, "item"
check("nor when an item is picked up", Lays("CURSOR_CHANGED") == 0)
holding = nil
check("letting go of it lays it out, as one put in a mail stays locked", Lays("CURSOR_CHANGED") == 1)
check("any other cursor change doesn't", Lays("CURSOR_CHANGED") == 0)
settings.combineStacks = false
B.Window.Refresh()
Fire("NONE")
holding = "item"
Lays("CURSOR_CHANGED")
holding = nil
check("turned off, it stops following the cursor", Lays("CURSOR_CHANGED") == 0)
quiver, settings.ammoBag = FIRST_BAG, true
B.Window.Refresh()
Fire("NONE")
check("ammo with a slot each doesn't need it", Lays("ITEM_LOCK_CHANGED", BACKPACK, 1) == 0)
settings.ammoFolded = true
B.Window.Refresh()
Fire("NONE")
check("nor does folded ammo", Lays("ITEM_LOCK_CHANGED", BACKPACK, 1) == 0)
settings.ammoFolded, settings.ammoStacks = false, "joined"
B.Window.Refresh()
Fire("NONE")
check("ammo combined on its own does, as each kind is one tile", Lays("ITEM_LOCK_CHANGED", BACKPACK, 1) == 1)
for _, key in ipairs({ "ammoSign", "ammoStacks", "soulFolded", "soulSign", "soulStacks" }) do
    laid = 0
    changed(key)
    Fire("NONE")
    check(key .. " lays the window out", laid == 1)
end
settings.ammoStacks = nil
quiver, settings.ammoBag, settings.ammoFolded = nil, false, false
B.Window.Refresh()
Fire("NONE")

-- Hide Empty Sections: the strip follows the cursor, and the wait for the mouse starts with every draw.
local strip, waits, closed = 0, 0, 0
B.Tray = { Update = function() strip = strip + 1 end }
B.Layout.Leave = function() waits = waits + 1 end
B.Layout.Closed = function() closed = closed + 1 end
Fire("BAG_UPDATE_DELAYED")
check("off, there is no strip and no wait", strip == 0 and waits == 0)
settings.hideEmpty = true
B.Window.Refresh()
Fire("NONE")
check("on, a draw checks both", strip == 1 and waits == 1)
Fire("BAG_UPDATE_DELAYED")
check("and so does an update that moves nothing", strip == 2 and waits == 2)
holding = "item"
check("picking an item up shows the strip and lays nothing out", Lays("CURSOR_CHANGED") == 0 and strip == 3)
holding = nil
check("letting go doesn't either", Lays("CURSOR_CHANGED") == 0 and strip == 4)
laid = 0
shown.Redraw()
Fire("NONE")
check("the wait ends in one update", laid == 0 and strip == 5 and waits == 3)
settings.hideEmpty = false
changed("hideEmpty")
Fire("NONE")
settings.hideEmpty = true
changed("hideEmpty")
laid = 0
Fire("NONE")
check("the switch lays the window out", laid == 1 and strip == 6)
local catches = 0
B.Layout.Catch = function() catches = catches + 1 end
Fire("CURSOR_CHANGED")
check("and a held stack still finds its tile", catches == 1 and strip == 7)
strip = 4
B.Window.Close()
check("closing the window forgets what was waiting", closed == 1)
holding = "item"
Fire("CURSOR_CHANGED")
check("and the cursor isn't followed", strip == 4)
holding = nil
B.Window.Open()
settings.hideEmpty = false
B.Window.Refresh()
Fire("NONE")
strip, holding = 0, "item"
Fire("CURSOR_CHANGED")
holding = nil
check("turned off, nothing is left of it", strip == 0)

behind = B.Grid.At(BACKPACK, 3)
behind:Hide()
fresh["0:2"], fresh["0:3"] = true, true
B.Window.Close()
check("closing clears New on the stacks behind a tile too", next(fresh) == nil)

-- Sort When You Close: a window opened again before the sort is done draws once, held, and again when it ends.
settings.autoSort = true
if not B.Window.IsShown() then B.Window.Open() end
B.Window.Close()
check("closing the bags sorts them", sorting and frozen)
laid = 0
B.Window.Open()
check("opened again, they show as they are", laid == 1 and frozen)
laid = 0
for _ = 1, 3 do Fire("BAG_UPDATE", BACKPACK) Fire("BAG_UPDATE_DELAYED") end
check("and hold still while the sort moves things", laid == 0)
sorting = false
sorted()
Fire("NONE")
check("then show the sorted bags once", laid == 1 and not frozen)
settings.autoSort = nil

B.Window.Apply(false)
sizes[FIRST_BAG] = 24
B.Window.Close()
Fire("BAG_UPDATE_DELAYED")
check("turned off, it stops listening", #made == Slots() - 4)

local remembered
B.News.Remember = function(bags) remembered = bags end
if not B.Window.IsShown() then B.Window.Open() end
check("open, what you carry isn't noted yet", remembered == nil)
B.Window.Close()
check("closing the bags notes what you carry, in every bag", remembered[BACKPACK] and remembered[FIRST_BAG] and remembered[REAGENT])

if not B.Window.IsShown() then B.Window.Open() end
local drawn = draws
check("the gold has its color", note.text.color == "1,1,1")
gold = { r = 1, g = 0, b = 0.5 }
repaint()
check("a new Gold Color shows at once, without a new layout", note.text.color == "1,0,0.5" and draws == drawn)

-- The search key: opens the bags, or finds them open, and moves to the box once the key has gone down.
do
    local typing, on, other, said = false, true, nil, nil
    box.SetFocus = function() typing = true end
    box.HighlightText = function() typing = typing and "over" end
    B.On, B.Other = function() return on end, function() return other end
    ns.Print = function(text) said = text end
    B.Window.Close()
    env.NaowhForever_BagSearch()
    check("the search key opens your bags", B.Window.IsShown() and not typing)
    Fire("NONE")
    check("and types over the last search from the next frame on", typing == "over")
    typing = false
    env.NaowhForever_BagSearch()
    Fire("NONE")
    check("open already, they stay open", B.Window.IsShown() and typing == "over")
    B.Window.Close()
    typing, on = false, false
    env.NaowhForever_BagSearch()
    Fire("NONE")
    check("off, it says so", not B.Window.IsShown() and not typing and said:find("Bags is switched off", 1, true))
    other = "Bagnon"
    env.NaowhForever_BagSearch()
    check("and stepping aside, for whom", not B.Window.IsShown() and said:find("Bagnon", 1, true))
end

print(("test-bags-combat-open: %d checks passed"):format(checks))
