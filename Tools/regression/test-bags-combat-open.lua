-- Run with Lua 5.1 from the repository root: the bag window (NaowhForever_Bags/UI/Window.lua) and a button for
-- every slot (NaowhForever_Bags/View/Grid.lua) are ready before a fight. The game blocks item use on a button an
-- addon made in combat until a reload, so bags first opened in a fight must find every button already made.
local checks = 0
local function check(label, ok) assert(ok, label); checks = checks + 1 end
local function noop() end

local BRAND_X, GRIP_W = 14, 22
local BACKPACK, FIRST_BAG, REAGENT, KEYRING = 0, 1, 5, -2
local sizes = { [BACKPACK] = 20, [FIRST_BAG] = 16, [REAGENT] = 14, [KEYRING] = 4 }
local settings = { categories = false, reagentSection = true, keyringSection = true, columns = 10, scale = 1,
    barMode = "always", font = "", goldSize = 12, slotSize = 37, spacing = 4 }
local fighting, sorting, holding, behind, quiver = false, false, nil, nil, nil
local fresh, held = {}, {}
local line, worthAt, brand, note, changed, coins = 15, nil, nil, nil, nil, 10
local repaint, gold = nil, { r = 1, g = 1, b = 1 }
local frames, timers, made = {}, {}, {}
local B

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
    function r:SetWidth(width) self.width = width end
    function r:SetHeight(height) self.height = height end
    function r:SetSize(width, height) self.width, self.height = width, height end
    function r:GetWidth() return self.width or 0 end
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
    note.text.GetStringWidth = function() return coins end
    note.text.SetTextColor = function(self, r, g, b) self.color = r .. "," .. g .. "," .. b end
    return note
end
local function Brand()
    brand = Region()
    brand.width = 100
    return brand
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
    Button = { New = NewButton, Locked = function(button) button.locked = true end }, Items = { SetsChanged = noop, QuestsChanged = noop, LooksChanged = noop }, Sorter = { Blocked = noop, Running = function() return sorting end }, Lock = { OnChange = noop },
    Themes = { Paint = noop, OnChange = function(fn) repaint = fn end, FooterColors = noop, Gold = function() return gold end },
    Layout = { New = function(content) return { content = content } end, Reset = noop, Dim = noop, Forget = noop, Rerank = noop, Settle = noop, Loaded = noop, Catch = noop,
        EachBehind = function(_, fn) if behind then fn(behind, behind.bag, behind.slot) end end,
        Done = noop, Placed = function() return {} end, Section = function() return 0 end,
        IsAmmoBag = function(bag) return bag == quiver end, Plain = DrawBags, ByBag = DrawByBag },
    BagBar = { New = Region, Arrow = Labelled, AlignTitle = noop, Set = noop, Paint = noop, Width = function() return 100 end },
    Mover = { Where = noop, Busy = noop }, QuickBar = { Update = function() return 0 end, Hold = function(height) return height end, Reset = noop }, WorthBar = { Update = function(_, bottom) worthAt = bottom return 0 end, Line = function() return line end }, Takeover = {}, Sections = { Any = noop } }
local rereads = 0
local ns = { Bags = B, UI = {}, L = function(text) return text end, Button = Labelled, Tooltip = noop, Border = noop,
    UIScale = function() return 1 end,
    Shared = { Inventory = { Mine = function() return held end },
        Style = setmetatable({ WINDOW_FOOTER = 20 }, { __index = function() return 1 end }), Bags = { AddOwn = noop, OwnUpdated = noop },
        Search = { TipsChanged = function() rereads = rereads + 1 end },
        Parts = setmetatable({ BarButton = Region, Window = Window, TitleBar = Region, FooterBrand = Brand, FooterNote = Note, SearchBox = Region,
            Backdrop = Region, Coins = tostring }, { __index = function() return noop end }) } }
local env = setmetatable({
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
quiver = nil
Fire("BAG_UPDATE_DELAYED")
check("a reagent bag back in its place shows again", reagents:IsShown())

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
check("folded ammo does, as each kind is one tile", Lays("ITEM_LOCK_CHANGED", BACKPACK, 1) == 1)
quiver, settings.ammoBag, settings.ammoFolded = nil, false, false
B.Window.Refresh()
Fire("NONE")

behind = B.Grid.At(BACKPACK, 3)
behind:Hide()
fresh["0:2"], fresh["0:3"] = true, true
B.Window.Close()
check("closing clears New on the stacks behind a tile too", next(fresh) == nil)

B.Window.Apply(false)
sizes[FIRST_BAG] = 24
B.Window.Close()
Fire("BAG_UPDATE_DELAYED")
check("turned off, it stops listening", #made == Slots() - 4)

local window = B.Window.Frame()
local function Sized(points)
    line = points
    changed("goldSize")
    for _, fn in ipairs(timers) do fn() end
    timers = {}
    return window.height
end
settings.categories, settings.goldPosition = false, "bottom"
if not B.Window.IsShown() then B.Window.Open() end
Sized(15)
local footer, height, width = worthAt, window.height, window.width
check("small gold takes the footer it always had", Sized(17) == height and Sized(9) == height and worthAt == footer)
check("bigger gold makes the footer and the window taller by as much", Sized(34) == height + 37 - footer and worthAt == 37)
check("and its text and the brand share that line", note.height == 34 and brand.height == 34)
coins = 900
Sized(34)
check("a long sum widens the window rather than run into the brand", window.width > width
    and window.width >= brand.width + note.width)
coins = 1200
Fire("PLAYER_MONEY")
check("also when the sum grows", window.width >= brand.width + 1200)
settings.goldPosition = "header"
Sized(34)
check("in the header it takes no footer", worthAt == 0)
settings.goldPosition, coins = "bottom", 10
check("and back at the default all of it is as before", Sized(15) == height and worthAt == footer and window.width == width)

coins = 900
Sized(34)
check("the window is just wide enough for the brand, a gap, the gold and the grip", window.width == BRAND_X + brand.width + 1 + coins + GRIP_W)
settings.goldPosition = "header"
Sized(34)
check("in the header the brand takes no width", window.width < BRAND_X + brand.width + coins and not brand.shown)
settings.goldPosition, coins = "bottom", 10

local drawn = draws
check("the gold has its color", note.text.color == "1,1,1")
gold = { r = 1, g = 0, b = 0.5 }
repaint()
check("a new Currency Color shows at once, without a new layout", note.text.color == "1,0,0.5" and draws == drawn)

print(("test-bags-combat-open: %d checks passed"):format(checks))
