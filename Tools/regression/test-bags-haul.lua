-- Loads the Bags module's sorter, layout and Haul.lua against fake bags whose moves land a moment later, as the
-- server's do, and checks Combine Stacks between bags: a stack dropped on a full stack of the same item is added
-- beside it instead of swapping; one still on its way holds the rest back; a tile dragged to another bag takes every stack that fits and the rest stays where
-- the tile was; within one bag area it moves one stack; and a move that fails, a closed window, something on the
-- cursor or a sort ends it. Then a few thousand random drags, after each of which nothing is lost, hidden, doubled
-- or out of place. Run from the repo root: lua Tools/regression/test-bags-haul.lua
local checks = 0
local function Check(label, ok, detail)
    assert(ok, label .. (detail and " (" .. tostring(detail) .. ")" or ""))
    checks = checks + 1
end

local POUCH, REAGENTS, BANK, ACCOUNT = 1, 5, 6, 20
local SHOT, PELLET, SWORD, HERB, SHARD = 2512, 2519, 2488, 2447, 6265
local ITEMS = { [SHOT] = { stack = 200, class = 6, ammo = true }, [PELLET] = { stack = 200, class = 6, ammo = true },
    [SWORD] = { stack = 1, class = 2 }, [HERB] = { stack = 20, class = 7, reagent = true },
    [SHARD] = { stack = 1, class = 15 } }
local STEP = 41

local bags, pending, timers, frames = {}, {}, {}, {}
local cursor, refuse, modifier, sorting, gap, clash
local function Size(bag) return bags[bag] and bags[bag].size or 0 end
local function Fire(event, ...)
    for _, f in ipairs(frames) do
        if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
    end
end
local function Lock(bag, slot, on)
    if bags[bag][slot] then bags[bag][slot].locked = on end
    Fire("ITEM_LOCK_CHANGED", bag, slot)
end
local function Pickup(bag, slot)
    local here = bags[bag][slot]
    if not cursor then
        if here and not here.locked then
            cursor = { bag = bag, slot = slot, id = here.id }
            Lock(bag, slot, true)
        end
        return
    end
    local from = cursor
    if refuse == bag then return end
    cursor = nil
    if from.bag == bag and from.slot == slot then return Lock(bag, slot, nil) end
    pending[#pending + 1] = { from = from, bag = bag, slot = slot }
end
local function Land()
    local list = pending
    pending = {}
    for _, p in ipairs(list) do
        local f, item = p.from, p.item or bags[p.from.bag][p.from.slot]
        local here = bags[p.bag][p.slot]
        local fits = not here or (here.id == item.id and here.count + item.count <= ITEMS[item.id].stack)
        if p.item and not fits then clash = true end
        item.locked = nil
        if gap and fits and not p.item then
            p.item, bags[f.bag][f.slot] = item, nil
            pending[#pending + 1] = p
        elseif p.item and fits then
            if here then here.count = here.count + item.count else bags[p.bag][p.slot] = item end
        elseif here and here.id == item.id and here.count + item.count <= ITEMS[item.id].stack then
            here.count, bags[f.bag][f.slot] = here.count + item.count, nil
        else
            bags[p.bag][p.slot], bags[f.bag][f.slot] = item, here
        end
    end
    if #list > 0 then Fire("BAG_UPDATE_DELAYED") end
    return #list
end

local Frame = {}
Frame.__index = function(_, key)
    if Frame[key] then return Frame[key] end
    if key:find("^%u") then return function() end end
end
local function NewFrame(parent)
    return setmetatable({ shown = true, events = {}, scripts = {}, parent = parent }, Frame)
end
function Frame:Show() self.shown = true end
function Frame:Hide() self.shown = false end
function Frame:IsShown() return self.shown end
function Frame:IsVisible() return self.shown end
function Frame:GetParent() return self.parent end
function Frame:SetParent(parent) self.parent = parent end
function Frame:GetFrameLevel() return 1 end
function Frame:SetScript(name, fn) self.scripts[name] = fn end
function Frame:RegisterEvent(name) self.events[name] = true end
function Frame:UnregisterAllEvents() self.events = {} end
function Frame:GetUnboundedStringWidth() return 0 end

local values = { ammoSection = true, ammoBag = true, ammoStacks = "", fillTopDown = true, categorySize = 11 }
local ns = {
    L = function(s) return s end, Print = function() end, THEME = { accent = { r = 0, g = 0, b = 1 } },
    Font = function() return NewFrame() end, AccountSettings = function() return {} end,
    Shared = { Bags = {}, Style = { SMALL_SIZE = 11, TEXT_SIZE = 12 }, CharacterData = function() return {} end,
        Parts = { Link = function(parent) return NewFrame(parent) end, SetLink = function() end } },
    Bags = {},
}
local B = ns.Bags
B.Settings = { Get = function(k) return values[k] end, Set = function(k, v) values[k] = v end }
B.ViewSetting = function(_, key) return values[key] end
B.On = function() return true end
B.Lock = { Pinned = function() return false end }
B.Themes = { OnChange = function() end, Header = function() return { r = 1, g = 1, b = 1 } end }
B.Items = { Fresh = function(f) return f end }
local sections, pins = {}, {}
B.Sections = {
    Any = function() return #sections > 0 end, Ordered = function() return sections end,
    Of = function(_, f) return pins[f.id] end, Holds = function() return false end, Name = function(_, id) return id end,
    Folded = function() return false end, PinOf = function(_, id) return pins[id] end,
    Pin = function(_, id, to) pins[id] = to end,
}
B.Categories = {
    Of = function() return "all" end, Name = function() return "All" end,
    Blocks = function() return { { id = "all", sections = { { id = "all" } } } } end,
    Folded = function() return false end, IsCustom = function() return false end, Breaks = function() return false end,
}
B.Categories.Splits = { Of = function() end }
function B.Categories.For() return B.Categories end
local env = setmetatable({
    _G = { NaowhForever = ns },
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    bit = { band = function(a, b) return (a % 2 == 1 and b % 2 == 1) and 1 or 0 end },
    C_Container = {
        GetContainerNumSlots = Size,
        GetContainerNumFreeSlots = function(bag)
            local free = 0
            for slot = 1, Size(bag) do if not bags[bag][slot] then free = free + 1 end end
            return free, bags[bag] and bags[bag].family or 0
        end,
        GetContainerItemInfo = function(bag, slot)
            local item = bags[bag] and bags[bag][slot]
            return item and { itemID = item.id, stackCount = item.count, isLocked = item.locked or false }
        end,
        PickupContainerItem = Pickup, SplitContainerItem = function() end,
    },
    C_Item = {
        GetItemInfo = function(id)
            local item = ITEMS[id]
            return "", "", 1, 1, 1, "", "", item.stack, "", 0, 1, 0, 0, 0, 0, nil, item.reagent == true
        end,
        GetItemInfoInstant = function(id) return id, "", "", "", 0, ITEMS[id].class, 0 end,
        GetItemFamily = function(id) return ITEMS[id].ammo and 1 or 0 end,
    },
    C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end },
    CreateFrame = function(_, _, parent)
        local f = NewFrame(parent)
        frames[#frames + 1] = f
        return f
    end,
    GetCursorInfo = function() if cursor then return "item", cursor.id end end,
    ClearCursor = function()
        local held = cursor
        cursor = nil
        if held then Lock(held.bag, held.slot, nil) end
    end,
    IsModifierKeyDown = function() return modifier end,
    Enum = {
        BagIndex = setmetatable({ Backpack = 0, Bag_1 = 1, Bag_2 = 2, Bag_3 = 3, Bag_4 = 4, ReagentBag = REAGENTS,
            Keyring = -2, CharacterBankTab_1 = BANK, AccountBankTab_1 = ACCOUNT }, { __index = function() return 99 end }),
        ItemClass = { Container = 1, Weapon = 2, Armor = 4, Quiver = 11 },
    },
}, { __index = _G })
local function Load(path)
    local chunk = assert(loadfile(path))
    setfenv(chunk, env)
    chunk()
end

local buttons, held, Dropped, totals = {}, nil, nil, {}
B.Button = {
    Free = function() end, OnDrop = function(fn) Dropped = fn end, Held = function() return held end,
    Take = function() local from = held held = nil return from end, Total = function(b, n) totals[b] = n end,
    Draw = function(b)
        local item = bags[b.bag][b.slot]
        b.facts = item and { id = item.id, count = item.count, stack = ITEMS[item.id].stack } or nil
        b.busy = item ~= nil and item.locked == true
        return item ~= nil
    end,
}
B.Grid = {
    Step = function() return STEP end, Gap = function() return 4 end, Size = Size, Free = function() return 1 end,
    Holder = function() end, Hide = function() end, HideFrom = function() end, Each = function() end,
    Width = function() return 0 end, Height = function(r) return r * STEP end,
    At = function(bag, slot) return buttons[bag] and buttons[bag][slot] end,
    Put = function(b, _, left, top) b.x, b.y, b.shown = left, top, true end,
}
function B.Grid.Slot(bag, slot)
    buttons[bag] = buttons[bag] or {}
    if not buttons[bag][slot] then
        local b, holder = NewFrame(), { GetID = function() return bag end }
        b.bag, b.slot, b.GetParent, b.GetID = bag, slot, function() return holder end, function() return slot end
        buttons[bag][slot] = b
    end
    return buttons[bag][slot]
end
Load("NaowhForever_Bags/Constants.lua")
Load("NaowhForever_Bags/Rules/Sorter.lua")
Load("NaowhForever_Bags/Rules/Haul.lua")
Load("NaowhForever_Bags/View/Layout.lua")
B.Sorter.Running = function() return sorting == true end
local Layout, C = B.Layout, B.C

local view, content, typed, separate
local function Draw()
    env.wipe(totals)
    Layout.Reset(view)
    if typed then
        Layout.Categories(view, { 0, 1, 2, REAGENTS }, 8, C.PAD, nil, nil, true)
    else
        Layout.ByBag(view, C.BAGS, 8, C.PAD, nil, Size(REAGENTS) > 0 and { REAGENTS } or nil, not separate)
    end
    Layout.Done(view)
    Layout.Catch(view)
end
local function Settle() repeat Draw() until Land() == 0 end
local function Special(bag) return bag == POUCH or bag == REAGENTS end
local function Tile(id, special)
    local tile, n = nil, 0
    for bag, list in pairs(buttons) do
        for _, b in pairs(list) do
            if b.stamp == view.stamp and b:IsShown() and b.facts and b.facts.id == id and Special(bag) == (special or false) then
                tile, n = b, n + 1
            end
        end
    end
    return tile, n
end
local function Count(id, special)
    local n = 0
    for bag, list in pairs(bags) do
        for slot = 1, list.size do
            local item = list[slot]
            if item and item.id == id and Special(bag) == (special or false) then n = n + item.count end
        end
    end
    return n
end
local function Items(id, ...)
    local out = {}
    for _, count in ipairs({ ... }) do out[#out + 1] = count > 0 and { id = id, count = count } or false end
    return out
end
local function Reset(main, pouch, reagents)
    Settle()
    B.Haul.Stop()
    env.wipe(bags)
    cursor, held, refuse, modifier, sorting, typed = nil, nil, nil, nil, nil, false
    bags[0] = { size = 8 }
    bags[2] = { size = 4 }
    bags[POUCH] = { size = 6, family = 1 }
    if reagents then bags[REAGENTS] = { size = 4 } end
    for bag, list in pairs({ [0] = main, [POUCH] = pouch, [REAGENTS] = reagents }) do
        for slot, item in ipairs(list) do bags[bag][slot] = item or nil end
    end
    content = NewFrame()
    view = Layout.New(content, "bags")
    Draw()
end
bags = { [0] = { size = 0 } }
content = NewFrame()
view = Layout.New(content, "bags")

local function Drag(from, to)
    Pickup(from.bag, from.slot)
    held = from
    Draw()
    local catch
    for _, c in ipairs(view.catches) do if c:IsShown() and c.tile == to then catch = c end end
    if catch then
        catch.scripts.OnReceiveDrag(catch)
        return true
    end
    Pickup(to.bag, to.slot)
    held = nil
    if not modifier then Dropped(from, to) end
    return false
end
local function At(bag, slot) return B.Grid.At(bag, slot) end

-- Dropped on a full stack of the same item: added, where the game would swap them.
Reset(Items(SHOT, 0, 0, 200), Items(SHOT, 200))
local tile = Tile(SHOT)
local x, y = tile.x, tile.y
Check("the tile takes the drop itself", Drag(At(POUCH, 1), tile))
Settle()
local now, n = Tile(SHOT)
Check("a stack dropped on a full one is added to it", Count(SHOT) == 400 and Count(SHOT, true) == 0, Count(SHOT))
Check("shown as one tile, in the same place", n == 1 and totals[now] == 400 and now.x == x and now.y == y)
bags[0][1].count = 50
for slot, count in ipairs({ 200, 200, 118 }) do bags[POUCH][slot] = { id = SHOT, count = count } end
Settle()
tile, n = Tile(SHOT, true)
Check("the ammo bag's stacks are one tile too", n == 1 and totals[tile] == 518)
Drag(tile, Tile(SHOT))
Settle()
Check("and all of them come along, with parts", Count(SHOT, true) == 0 and Count(SHOT) == 768 and select(2, Tile(SHOT)) == 1)

Reset(Items(SHOT, 200, 82), Items(SHOT, 118))
Drag(At(POUCH, 1), Tile(SHOT))
Settle()
Check("one that fits goes on a stack with room, not a new slot", bags[0][2].count == 200 and not bags[0][3])

local full = {}
for i = 1, 8 do full[i] = { id = i == 1 and SHOT or SWORD, count = i == 1 and 200 or 1 } end
Reset(full, Items(SHOT, 200))
for slot = 1, 4 do bags[2][slot] = { id = SWORD, count = 1 } end
Draw()
Drag(At(POUCH, 1), Tile(SHOT))
Settle()
Check("with no room anywhere nothing is lost, and nothing is left on the cursor", Count(SHOT) == 200
    and Count(SHOT, true) == 200 and not cursor)

-- Your own tile, picked up and put back, or split, is left to the game.
Reset(Items(SHOT, 200, 200), Items(SHOT, 0))
tile = Tile(SHOT)
Check("a tile put back on itself isn't caught", not Drag(tile, tile))
Settle()
Check("and nothing moved", bags[0][1].count == 200 and bags[0][2].count == 200 and not cursor)
Pickup(0, 1)
held = nil
Draw()
Check("nor is a split from it", not (view.catches[1] and view.catches[1]:IsShown()))
env.ClearCursor()
Draw()
Pickup(0, 1)
held = nil
bags[0][1].locked = nil
bags[POUCH][2] = { id = SHOT, count = 200, locked = true }
cursor = { bag = POUCH, slot = 2, id = SHOT }
Draw()
local catch = view.catches[1]
Check("a split from another bag is", catch and catch:IsShown())
catch.scripts.OnClick(catch, "RightButton")
Check("and a right-click lets go of it", not cursor and not catch:IsShown())

-- Dragged to another bag: every stack that fits.
Reset(Items(SHOT, 200, 0, 200, 143), Items(PELLET, 25))
Drag(Tile(SHOT), At(POUCH, 4))
Settle()
Check("a tile dragged to the ammo bag takes every stack", Count(SHOT) == 0 and Count(SHOT, true) == 543, Count(SHOT, true))
Check("the one dragged lands where it was dropped", bags[POUCH][4] and bags[POUCH][4].id == SHOT)
Check("and it stops listening", not cursor and #pending == 0)
Settle()
Drag(At(POUCH, 4), At(0, 6))
Settle()
Check("dragged back out, they all come back", Count(SHOT) == 543 and Count(SHOT, true) == 0)

Reset(Items(SHOT, 200, 200, 200, 143), Items(PELLET, 25, 25, 25, 25))
tile = Tile(SHOT)
x, y = tile.x, tile.y
Drag(tile, At(POUCH, 5))
Settle()
now, n = Tile(SHOT)
Check("with two slots free, two stacks go", Count(SHOT, true) == 400 or Count(SHOT, true) == 343, Count(SHOT, true))
Check("the rest stays as one tile", n == 1 and totals[now] == Count(SHOT))
Check("where the tile was", now.x == x and now.y == y, now.x .. "," .. now.y)
Layout.Rerank(view)
Settle()
now = Tile(SHOT)
Check("and still there when the bags open again", now.x == x and now.y == y)
local seen = {}
for _, bag in ipairs({ 0, 2 }) do
    for slot = 1, bags[bag].size do
        local b = At(bag, slot)
        if b.stamp == view.stamp and b:IsShown() then
            local at = b.x .. "," .. b.y
            Check("no two slots share a place", not seen[at], at)
            seen[at] = true
        end
    end
end
Layout.Forget(view)
Settle()
Check("a sort puts the slots back in order", At(0, 1).x < At(0, 2).x or not At(0, 2):IsShown())

Reset(Items(SHOT, 200, 200), Items(SHOT, 200))
Drag(Tile(SHOT), At(POUCH, 1))
Settle()
Check("dropped on a full stack in the ammo bag, all of it still goes in", Count(SHOT, true) == 600 and Count(SHOT) == 0)

Reset(Items(HERB, 20, 20, 7), {}, Items(HERB, 0))
Drag(Tile(HERB), At(REAGENTS, 2))
Settle()
Check("the reagent bag works the same", Count(HERB, true) == 47)
now, n = Tile(HERB, true)
Check("with its tile where you dropped it", n == 1 and now == At(REAGENTS, 2) and totals[now] == 47)
Drag(now, At(0, 5))
Settle()
now, n = Tile(HERB)
Check("and back out again", Count(HERB) == 47 and n == 1 and now == At(0, 5) and totals[now] == 47)

Reset(Items(HERB, 0, 20), {}, Items(HERB, 20, 20, 7))
Drag(Tile(HERB, true), Tile(HERB))
Settle()
now, n = Tile(HERB)
Check("a tile dropped on another bag's tile adds every stack", Count(HERB) == 67 and n == 1 and totals[now] == 67, Count(HERB))
-- The ammo row's tile takes a stack when it is full, and its heading every stack that fits, folded or not.
Reset(Items(SHOT, 200, 200), Items(SHOT, 200, 200))
Check("a stack dropped on the ammo tile when it is full is added to it", Drag(At(0, 1), Tile(SHOT, true)))
Settle()
Check("and stays in the ammo bag", Count(SHOT, true) >= 600 and totals[Tile(SHOT, true)] == Count(SHOT, true))
Reset(Items(SHOT, 0, 0, 200), Items(SHOT, 200, 118))
separate = true
Settle()
Drag(At(POUCH, 1), At(0, 1))
Settle()
Check("with Combine Stacks off, its stacks go one at a time", Count(SHOT, true) == 118 and Count(SHOT) == 400)
values.ammoSign, values.ammoStacks = true, "joined"
Reset(Items(SHOT, 0, 0, 200), Items(SHOT, 200, 118))
Drag(Tile(SHOT, true), At(0, 1))
Settle()
Check("with only your ammo combined, its tile takes every stack along", Count(SHOT, true) == 0 and Count(SHOT) == 518)
separate, values.ammoStacks = false, "apart"
Reset(Items(SHOT, 0, 0, 200), Items(SHOT, 200, 118))
Drag(At(POUCH, 1), At(0, 1))
Settle()
Check("with only your ammo apart, its stacks go one at a time", Count(SHOT, true) == 118 and Count(SHOT) == 400)
values.ammoSign, values.ammoStacks = nil, ""
separate, values.ammoFolded = false, true
Reset(Items(SHOT, 200, 200, 143), Items(PELLET, 5))
tile = Tile(SHOT)
Pickup(tile.bag, tile.slot)
held = tile
view.headers.ammoBag.scripts.OnReceiveDrag(view.headers.ammoBag)
Settle()
Check("dropped on the Ammo heading, every stack goes in", Count(SHOT) == 0 and Count(SHOT, true) == 543 and not held)
Reset(Items(SHOT, 200), {})
Pickup(0, 1)
view.headers.ammoBag.scripts.OnReceiveDrag(view.headers.ammoBag)
Settle()
Check("and one stack picked up elsewhere goes on its own", Count(SHOT, true) == 200 and not cursor)
values.ammoFolded = nil

-- What is left stays put when the tile's stack is used up, too, and when a section holds it.
Reset(Items(SHOT, 200, 0, 0, 200), {})
tile = Tile(SHOT)
x, y = tile.x, tile.y
bags[0][1] = nil
Settle()
now = Tile(SHOT)
Check("its stack used up, the tile doesn't move", now == At(0, 4) and now.x == x and now.y == y)
sections, pins = { { id = "mine" } }, { [SHOT] = "mine", [HERB] = "mine" }
Reset(Items(SHOT, 200, 0, 0, 200), {})
bags[0][2] = { id = HERB, count = 5 }
Settle()
tile = Tile(SHOT)
x, y = tile.x, tile.y
bags[0][1] = nil
Settle()
now = Tile(SHOT)
Check("nor in a section of yours", now == At(0, 4) and now.x == x and now.y == y)
sections, pins = {}, {}

-- Nothing you can see moves when a stack joins a tile or leaves it, and looting leaves no gaps.
local function Places()
    local at = {}
    for _, bag in ipairs({ 0, 2 }) do
        for slot = 1, bags[bag].size do
            local b = At(bag, slot)
            if b.stamp == view.stamp and b:IsShown() and b.facts then at[b.facts.id] = b.x .. "," .. b.y end
        end
    end
    return at
end
local function Same(a, b)
    for id, place in pairs(a) do if b[id] ~= place then return false end end
    return true
end
Reset({ false, { id = SWORD, count = 1 }, { id = SHOT, count = 200 }, false, { id = HERB, count = 3 } }, {})
local before = Places()
bags[0][1] = { id = SHOT, count = 200 }
Settle()
Check("a stack that joins from an earlier slot moves nothing", Same(before, Places()) and totals[Tile(SHOT)] == 400)
bags[0][1] = nil
Settle()
Check("nor does it when it goes", Same(before, Places()) and totals[Tile(SHOT)] == 200)
Reset(Items(SHOT, 200), {})
bags[0][2] = { id = SHOT, count = 5 }
Settle()
bags[0][3] = { id = HERB, count = 5 }
Settle()
Check("the next item looted takes the next place", (At(0, 3).x - At(0, 1).x) / STEP == 1 and At(0, 3).y == At(0, 1).y)

-- One stack only: within the same bags, with a modifier held, and in By Type.
Reset(Items(SHOT, 200, 200), {})
Drag(Tile(SHOT), At(2, 2))
Settle()
Check("within your bags only the stack you dragged moves", bags[0][2] and bags[2][2] and not bags[0][1])
Reset(Items(SHOT, 200, 200), {})
modifier = true
Drag(Tile(SHOT), At(POUCH, 1))
Settle()
Check("with a modifier key held, one stack goes", Count(SHOT, true) == 200 and Count(SHOT) == 200)
Reset(Items(HERB, 20, 20), {}, Items(HERB, 20))
typed, values.categories = true, true
Settle()
Drag(Tile(HERB), At(REAGENTS, 3))
Settle()
Check("in By Type, where bags don't show, one stack goes", Count(HERB, true) == 40 and Count(HERB) == 20)

values.categories = nil

-- Between the bank and your bags a stack can be in neither for a moment. The rest wait for it, so none is sent to the
-- slot it is on its way to.
gap = true
for _, icon in ipairs({ false, true }) do
    local how = icon and " (dropped on the bag's button)" or ""
    Reset(Items(SHOT, 200, 200, 200, 143), {})
    if icon then
        local from = Tile(SHOT)
        Pickup(from.bag, from.slot)
        Draw()
        Pickup(POUCH, 1)
        Layout.Rest(from, nil, { POUCH })
    else
        Drag(Tile(SHOT), At(POUCH, 1))
    end
    Settle()
    Check("no stack is sent to a slot that is about to be filled" .. how, not clash)
    Check("and every stack arrives" .. how, Count(SHOT, true) == 743 and Count(SHOT) == 0, Count(SHOT, true))
end
Reset(Items(SHOT, 200, 150), Items(SHOT, 30, 0))
Drag(Tile(SHOT), At(POUCH, 2))
Settle()
Check("nor with a stack there already", not clash and Count(SHOT, true) == 380, Count(SHOT, true))
gap = nil

-- Soul shards never stack, but show as one tile with how many you have, and go as one.
Reset(Items(SHARD, 1, 1, 0, 1, 1), {}, Items(HERB, 0))
now, n = Tile(SHARD)
Check("soul shards show as one tile with their count", n == 1 and totals[now] == 4)
x, y = now.x, now.y
bags[0][3] = { id = SHARD, count = 1 }
Settle()
now, n = Tile(SHARD)
Check("one more only raises it", n == 1 and totals[now] == 5 and now.x == x and now.y == y)
bags[now.bag][now.slot] = nil
Settle()
now, n = Tile(SHARD)
Check("one used only lowers it", n == 1 and totals[now] == 4 and now.x == x and now.y == y)
bags[BANK] = { size = 6 }
B.Grid.Slot(BANK, 2)
Drag(now, At(BANK, 2))
Settle()
local banked = 0
for slot = 1, 6 do if bags[BANK][slot] then banked = banked + 1 end end
Check("dragged to the bank, all of them go, each to a slot of its own", banked == 4 and Count(SHARD) == 4 and not Tile(SHARD), banked)
Reset(Items(SHARD, 1, 1), {}, Items(SWORD, 1))
Check("two swords are still two tiles", select(2, Tile(SHARD)) == 1)
bags[2][1], bags[2][2] = { id = SWORD, count = 1 }, { id = SWORD, count = 1 }
Settle()
Check("as nothing else that doesn't stack is combined", select(2, Tile(SWORD)) == 2)
Reset(Items(SHARD, 1, 1), {}, Items(SHARD, 1))
Drag(Tile(SHARD, true), Tile(SHARD))
Settle()
Check("one dropped on the tile joins it instead of swapping", Count(SHARD) == 3 and totals[Tile(SHARD)] == 3 and not cursor)
for _, bag in ipairs({ 0, 2 }) do for slot = 1, bags[bag].size do bags[bag][slot] = { id = SHARD, count = 1 } end end
bags[REAGENTS][1] = { id = SHARD, count = 1 }
Settle()
Drag(Tile(SHARD, true), Tile(SHARD))
Settle()
Check("with no slot free, none is lost", Count(SHARD) == 12 and Count(SHARD, true) == 1 and not cursor)

-- What ends it.
Reset(Items(SHOT, 200, 200, 200), {})
Drag(Tile(SHOT), At(POUCH, 1))
content:Hide()
Settle()
Check("closing the window stops the rest", Count(SHOT, true) == 200)
Reset(Items(SHOT, 200, 200, 200), {})
Drag(Tile(SHOT), At(POUCH, 1))
sorting = true
Settle()
Check("so does a sort", Count(SHOT, true) == 200)
Reset(Items(SHOT, 200, 200, 200), {})
bags[0][5] = { id = SWORD, count = 1 }
Drag(Tile(SHOT), At(POUCH, 1))
Pickup(0, 5)
Settle()
Check("and picking something up, which stays on your cursor", Count(SHOT, true) == 200 and cursor and cursor.id == SWORD)
Reset(Items(SHOT, 200, 200, 200), {})
bags[0][3].locked = true
Drag(Tile(SHOT), At(POUCH, 1))
Settle()
Check("a stack in a mail stays behind", Count(SHOT, true) == 400 and bags[0][3])
timers[#timers]()
bags[0][3].locked = nil
Fire("ITEM_LOCK_CHANGED", 0, 3)
Settle()
Check("and isn't moved once it gives up waiting", Count(SHOT, true) == 400)
Reset(Items(SHOT, 200, 200, 200), {})
Drag(Tile(SHOT), At(POUCH, 1))
refuse = POUCH
Settle()
Check("a bag that refuses leaves nothing on the cursor", Count(SHOT, true) == 200 and Count(SHOT) == 400 and not cursor)

-- Random drags. Slots: 8 + 6 + 4. A stack carried between bags must not move any other tile, unless more go
-- behind one than there are empty slots after your last item: the grid is then shorter. Every other run has a section of
-- yours, as the grid then keeps an order of its own while it is open.
local SLOTS, SEEDS, STEPS = 18, 60, 25
local IDS = { SHOT, PELLET, HERB, SWORD, SHARD }
for seed = 1, SEEDS do
    math.randomseed(seed)
    sections = seed % 2 == 0 and { { id = "none" } } or {}
    values.ammoFolded = seed % 3 == 0
    values.ammoSign, values.ammoStacks = seed % 4 > 0, ({ "joined", "apart", "" })[seed % 4] or ""
    gap = seed % 5 < 2
    Reset({}, {})
    for _, bag in ipairs({ 0, 1, 2 }) do
        for slot = 1, bags[bag].size do
            if math.random() < 0.55 then
                local id = IDS[math.random(bag == POUCH and 2 or 5)]
                local most = ITEMS[id].stack
                bags[bag][slot] = { id = id, count = math.random() < 0.4 and most or math.random(most) }
            end
        end
    end
    Settle()
    local want = {}
    for _, id in ipairs(IDS) do want[id] = Count(id) + Count(id, true) end
    for step = 1, STEPS do
        local where = ("seed %d, step %d"):format(seed, step)
        local from, shown = {}, {}
        for _, b in ipairs(view.placed) do
            if b:IsShown() then
                shown[#shown + 1] = b
                if b.facts then from[#from + 1] = b end
            end
        end
        if #from == 0 then break end
        local a, b = from[math.random(#from)], shown[math.random(#shown)]
        local id, other = a.facts.id, b.facts and b.facts.id
        local fits = (b.bag ~= POUCH or ITEMS[id].ammo) and (a.bag ~= POUCH or not other or ITEMS[other].ammo)
        if a ~= b and fits then
            local was, last, moving, after = Places(), nil, 1, 0
            local function Later(p, q) return p.y > q.y or (p.y == q.y and p.x > q.x) end
            for _, button in ipairs(shown) do
                if not Special(button.bag) and button.facts and (not last or Later(button, last)) then last = button end
            end
            for _, button in ipairs(shown) do
                if not Special(button.bag) and button ~= b and (not last or Later(button, last)) then after = after + 1 end
            end
            for _, button in ipairs(view.behind) do if button.tile == a then moving = moving + 1 end end
            local spare = Special(b.bag) or after >= moving
            Drag(a, b)
            Settle()
            local is = Places()
            if spare and Special(a.bag) ~= Special(b.bag) and (not other or other == id) then
                for item, place in pairs(was) do
                    if item ~= SWORD and is[item] then Check("no other tile moves, " .. where, is[item] == place, item) end
                end
            end
        end
        Check("nothing is on the cursor, " .. where, not cursor)
        Check("no stack is sent to a slot that is about to be filled, " .. where, not clash)
        for _, item in ipairs(IDS) do
            Check("nothing is lost, " .. where, Count(item) + Count(item, true) == want[item], item)
            if item ~= SWORD then
                local one, tiles = Tile(item)
                Check("one tile each, with the total, " .. where, tiles == (Count(item) > 0 and 1 or 0)
                    and (not one or totals[one] == Count(item)), item)
            end
        end
        local used, count = {}, 0
        for _, button in ipairs(view.placed) do
            if button:IsShown() then
                local place = button.x .. "," .. button.y
                Check("no two slots share a place, " .. where, not used[place], place)
                used[place], count = true, count + 1
            end
        end
        Check("every slot is shown or behind a tile, " .. where, values.ammoFolded or count + #view.behind == SLOTS, count)
        local steady = Places()
        if step % 5 == 0 then Layout.Rerank(view) end
        Draw()
        Check("drawing again, or opening again, moves nothing, " .. where, Same(steady, Places()))
    end
end

print(("PASS bags haul: %d checks"):format(checks))
