-- Run with Lua 5.1 from the repository root: the open bag window (NaowhForever_Bags/UI/Window.lua) redraws for late
-- item data only when it is for an item in your bags that was drawn without it (Items.Waiting in
-- NaowhForever_Bags/Rules/Items.lua). The game sends that event for every item any window or addon asks about.
local checks = 0
local function check(label, ok) assert(ok, label); checks = checks + 1 end
local function noop() end

local CACHED, UNCACHED, ELSEWHERE = 100, 200, 300
local BAG, SLOTS = 0, { CACHED, UNCACHED }
local names = { [CACHED] = "Linen Cloth" }
local gearSets, quest, questReads = {}, nil, 0
local settings = { categories = true, columns = 10, scale = 1, barMode = "always", font = "", goldSize = 12 }

local bars, search, brand, changed = {}
local function Region()
    local r = setmetatable({ scripts = {}, events = {}, shown = false },
        { __index = function(_, key) return key:find("^%u") and noop or nil end })
    function r:SetScript(name, fn) self.scripts[name] = fn end
    r.HookScript = r.SetScript
    function r:RegisterEvent(event) self.events[event] = true end
    function r:Show()
        self.shown = true
        if self.scripts.OnShow then self.scripts.OnShow(self) end
    end
    function r:Hide() self.shown = false end
    function r:SetShown(on) self.shown = on == true end
    function r:IsShown() return self.shown end
    function r:SetText(text) self.value = text end
    function r:SetSize(w, h) self.w, self.h = w, h end
    function r:SetPoint(point, relative, _, x, y)
        self.point, self.relative, self.x, self.y = point, relative, x, y
    end
    function r:GetScript(key) return self.scripts[key] end
    function r:UnregisterEvent(key) self.events[key] = nil end
    function r:GetStringWidth() return self.value and #self.value * 10 or 10 end
    function r:SetWidth(w) self.w = w end
    function r:SetEnabled(on) self.enabled = on end
    function r:SetAlpha(alpha) self.alpha = alpha end
    return r
end

local frames, timers, draws, money, settles, loads = {}, {}, 0, 0, 0, 0
local newsChanged
local B
local Layout = { New = Region, Reset = noop, Dim = noop, Forget = noop, Rerank = noop, Catch = noop, DimAll = noop, PouchOf = noop, AnyJoined = noop, Placed = function() return {} end,
    Categories = function() for slot = 1, #SLOTS do B.Items.Facts(BAG, slot) end return 100 end,
    Done = function() draws = draws + 1 end,
    Settle = function() settles = settles + 1 end, Loaded = function() loads = loads + 1 end }
B = { On = function() return true end, C = setmetatable({ BAGS = { 0, 1 }, BAG_PAD = 8, REAGENT_BAG = 5, KEYRING = -2, TOOLS = {} }, { __index = function() return 1 end }),
    Settings = { Get = function(key) return settings[key] end, Set = function(key, v) settings[key] = v end, OnChange = function(fn) changed = fn end },
    Grid = { Size = function(bag) return bag == BAG and #SLOTS or 0 end, Width = function() return 300 end, Hide = noop,
        Free = function() return 0 end },
    News = { Is = function() return false end, Age = noop, OnChange = function(fn) newsChanged = fn end },
    Button = {}, Tray = { Avoid = noop }, Categories = { SetsChanged = noop }, Layout = Layout, Sorter = { Running = noop }, Lock = { OnChange = noop, Is = noop }, Themes = { Paint = noop, OnChange = noop, FooterColors = noop, Gold = function() return { r = 1, g = 1, b = 1 } end },
    BagBar = { New = function()
        local bar = Region()
        bars[#bars + 1] = bar
        return bar
    end, Set = function(bar, bags) bar.bags = bags end, Paint = noop, Width = function() return 100 end },
    QuickBar = { Update = function() return 0 end, Hold = function(height) return height end, Reset = noop }, WorthBar = { Update = function() return 0 end }, Takeover = {}, Sections = { Any = function() return false end } }
local buttons, reads, moved = {}, 0, 0
local function Labelled(_, title, _, _, click)
    local b = Region()
    b.label = Region()
    b.click = click
    if title then buttons[title] = b end
    return b
end
B.BagBar.AlignTitle = noop
B.BagBar.Arrow = function(_, _, click)
    local arrow = Labelled()
    arrow:SetScript("OnClick", click)
    return arrow
end
local function Window()
    local w = Region()
    w.resizeGrip = Region()
    w.backdrop, w.title, w.subtitle, w.logo = Region(), Region(), Region(), Region()
    return w
end
local function Note()
    local n = Region()
    n.text = Region()
    return n
end
local ns = { Bags = B, L = function(text) return text end, Button = Labelled, Border = noop, Font = Region,
    Tooltip = function(b, title, body) b.tipTitle, b.tip = title, body end,
    UI = { HideWidgetTooltip = noop }, Print = noop, UIScale = function() return 1 end,
    Shared = { Style = setmetatable({}, { __index = function() return 1 end }), Bags = { AddOwn = noop, OwnUpdated = noop },
        Parts = setmetatable({ BarButton = function(_, _, tip, _, click)
                local b = Region()
                b:SetScript("OnClick", click)
                buttons[tip] = b
                return b
            end, Window = Window, TitleBar = Region, FooterNote = Note,
            FooterBrand = function() brand = Region() return brand end,
            SearchBox = function() search = Region() return search end,
            Backdrop = Region, Coins = tostring }, { __index = function() return noop end }) } }
local bind, stack = nil, 1
local env = setmetatable({
    NaowhForever = ns, wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    CreateFrame = function()
        local f = Region()
        frames[#frames + 1] = f
        return f
    end,
    C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }, GetMoney = function() return money end,
    Enum = { ItemQuality = { Poor = 0 }, ItemClass = { Weapon = 2, Armor = 4, Questitem = 12 } },
    InCombatLockdown = function() return false end, GetCursorInfo = noop,
    C_Container = { GetContainerNumSlots = function(bag) return bag == BAG and #SLOTS or 0 end,
        GetContainerNumFreeSlots = function() return 0 end, GetContainerItemQuestInfo = function(_, slot)
            questReads = questReads + 1
            if slot == 1 and quest then return { questID = quest } end
        end,
        UseContainerItem = function(bag, slot) assert(bag == BAG and slot == 1); moved = moved + 1 end,
        GetContainerItemInfo = function(bag, slot)
            reads = reads + 1
            local id = bag == BAG and SLOTS[slot]
            return id and { itemID = id, hyperlink = "item:" .. id, stackCount = stack, quality = 1, isBound = bind ~= nil }
        end },
    ItemLocation = { CreateFromBagAndSlot = function(_, _, slot) return slot end },
    C_Item = { GetItemGUID = function(slot) return tostring(slot) end, GetItemInfoInstant = function(id) return id, "Trade Goods", "Cloth", "", 1, 7, 5 end,
        GetItemInfo = function(link)
            local name = names[tonumber(link:match("%d+"))]
            return name, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, name and bind
        end, GetDetailedItemLevelInfo = noop },
    C_EquipmentSet = {
        GetEquipmentSetIDs = function()
            local ids = {}
            for i in ipairs(gearSets) do ids[i] = i end
            return ids
        end,
        GetEquipmentSetInfo = function(i) return gearSets[i].name end, GetItemIDs = function(i) return gearSets[i].ids end },
}, { __index = _G })
env._G = env
local ownBags = ns.Shared.Bags
setfenv(assert(loadfile("Shared/Game/Bags.lua")), env)()
ownBags.IsQuest = ns.Shared.Bags.IsQuest
ns.Shared.Bags = ownBags
for _, path in ipairs({ "Shared/Game/Search.lua", "NaowhForever_Bags/Rules/Items.lua",
    "NaowhForever_Bags/Rules/Mover.lua", "NaowhForever_Bags/UI/Window.lua" }) do
    setfenv(assert(loadfile(path)), env)()
end

local function NextFrame()
    local due = timers
    timers = {}
    for _, fn in ipairs(due) do fn() end
end
local function Drawn(id, success)
    local events
    for _, f in ipairs(frames) do if f.events.GET_ITEM_INFO_RECEIVED then events = f end end
    draws = 0
    events.scripts.OnEvent(events, "GET_ITEM_INFO_RECEIVED", id, success)
    NextFrame()
    return draws
end

B.Window.Open()
NextFrame()
check("the window is open and drawn by category", B.Window.IsShown() and draws > 0)
check("one item came without its data", B.Items.Facts(BAG, 1).complete and not B.Items.Facts(BAG, 2).complete)
check("an item another window asked for redraws nothing", Drawn(ELSEWHERE, true) == 0)
check("nor does a bag item already drawn with its data", Drawn(CACHED, true) == 0)
check("nor data the game could not get", Drawn(UNCACHED, false) == 0)
names[UNCACHED] = "Frostweave Cloth"
check("no data is late yet", loads == 0)
check("late data for a bag item redraws the window once", Drawn(UNCACHED, true) == 1)
check("and may put it in order", loads == 1)
check("and its facts are read again", B.Items.Facts(BAG, 2).name == "frostweave cloth")
check("after which it waits for nothing", not B.Items.Waiting(UNCACHED) and Drawn(UNCACHED, true) == 0)

local function QuestChange(id)
    quest = id
    local event = id and "QUEST_ACCEPTED" or "QUEST_REMOVED"
    for _, f in ipairs(frames) do if f.events[event] then f.scripts.OnEvent(f, event) end end
    NextFrame()
    return B.Items.Facts(BAG, 1)
end
local cached = B.Items.Facts(BAG, 1)
check("ordinary item before quest", not cached.quest)
local accepted = QuestChange(123)
check("same stack is now a quest item", accepted == cached and accepted.quest and accepted.questID == 123)
local before = questReads
B.Items.Facts(BAG, 1)
check("unchanged facts reuse quest data", before == questReads)
local removed = QuestChange(nil)
check("same stack after quest removal", not removed.quest and not removed.questID)

local LooksChanged, lookChanges = B.Items.LooksChanged, 0
B.Items.LooksChanged = function() lookChanges = lookChanges + 1; LooksChanged() end
draws = 0
for _, event in ipairs({ "TRANSMOG_COLLECTION_SOURCE_ADDED", "TRANSMOG_COLLECTION_SOURCE_REMOVED" }) do
    for _, f in ipairs(frames) do if f.events[event] then f.scripts.OnEvent(f, event, 7) end end
    NextFrame()
end
check("learning or losing a look looks again and redraws", lookChanges == 2 and draws == 2)
B.Items.LooksChanged = LooksChanged

draws = 0
for _, f in ipairs(frames) do
    if f.events.PLAYER_LEVEL_CHANGED then f.scripts.OnEvent(f, "PLAYER_LEVEL_CHANGED", 39, 40, true) end
end
NextFrame()
check("a level change repaints the open bags", draws == 1)

settles, draws = 0, 0
B.Window.Refresh()
NextFrame()
check("a redraw alone leaves the gaps of Hold Places", settles == 0 and draws == 1)
for i, close in ipairs({ function() changed("holdPlaces") end, function() changed("catBank") end, newsChanged,
    B.Window.Relayout }) do
    close()
    NextFrame()
    check("a setting, a change to the bank's sections, Clear beside New and a finished move close them", settles == i and draws == i + 1)
end

local window = B.Window.Frame()
local height = window.h
local summary, slots = bars[1], bars[2]
local arrow = slots.relative
check("gold starts at bottom right without free space", window.note.point == "BOTTOMRIGHT" and window.note.text.value == "0")
check("the summary is beside the bag slots", summary.bags[1] == B.C.BAG_TOGGLE and summary.free() == 0)
check("expanded slots shorten search", slots.shown and search.relative == slots)
arrow.scripts.OnClick()
check("the arrow collapses the bags and widens search", not slots.shown and search.relative == arrow)
settings.goldPosition = "header"
changed("goldPosition")
NextFrame()
check("the resize grip stays in the corner", window.resizeGrip.w == 8 and window.resizeGrip.relative == nil)
check("header gold removes the footer", not brand.shown and window.h < height and window.note.point == "RIGHT")
money, draws = 123456, 0
for _, f in ipairs(frames) do
    if f.events.PLAYER_MONEY then f.scripts.OnEvent(f, "PLAYER_MONEY") end
end
check("a wider balance updates without repainting the grid", window.note.text.value == "123456" and draws == 0)
settings.goldPosition, settings.barMode = "bottom", "hover"
changed("barMode")
NextFrame()
check("bottom gold restores the footer", brand.shown and window.h == height)
summary.enter()
check("hover shows all bags", slots.shown)
slots.leave()
slots.leave()
check("hover transitions queue a single collapse", #timers == 1)
NextFrame()
check("leaving collapses them", not slots.shown)
settings.barMode = "hidden"
B.Window.Relayout()
NextFrame()
summary.enter()
check("collapsed waits for a click", not slots.shown)
arrow.scripts.OnClick()
check("arrow opens the collapsed row", slots.shown)

gearSets = { { name = "Tank", ids = { [1] = CACHED, [2] = UNCACHED, [11] = CACHED } }, { name = "Heal", ids = { [2] = UNCACHED, [3] = -1 } } }
for _, f in ipairs(frames) do
    if f.events.EQUIPMENT_SETS_CHANGED then f.scripts.OnEvent(f, "EQUIPMENT_SETS_CHANGED") end
end
NextFrame()
local first, second = B.Items.Facts(BAG, 1), B.Items.Facts(BAG, 2)
check("sets are named in the game's order", table.concat(B.Items.SetNames(), ",") == "Tank,Heal")
check("an item worn twice in one set belongs to that set", first.set and first.onlySet == "Tank")
check("one in two sets belongs to neither alone", second.set == "tank\nheal" and not second.onlySet)
window:Hide()
quest = 456
gearSets = { { name = "Heal", ids = { CACHED } } }
window:Show()
NextFrame()
check("opening catches a missed quest change", B.Items.Facts(BAG, 1).questID == 456)
QuestChange(nil)
check("a set changed while the bags were closed is read on opening", B.Items.Facts(BAG, 1).onlySet == "Heal"
    and B.Items.Facts(BAG, 2).set == nil)
gearSets = {}

settings.barMode = "hover"
B.Window.Relayout()
NextFrame()
check("profile changes restore the new mode", not slots.shown)

B.BankWindow = { IsOpen = function() return true end, Searched = noop }
B.GuildBank = { Searched = noop }
B.Window.Refresh()
NextFrame()
local button, bankHeight = buttons["Sell Matches"], B.Window.Frame().h
check("the bank action waits for a search", button.tipTitle == "Deposit Matches" and not button.enabled and button.alpha < 1)
draws = 0
B.Window.Search("cloth")
check("the current query selects both stacks", button.enabled and button.alpha == 1 and button.tip() == "Items  2    Slots  2")
B.Window.Search("linen")
check("changing the query changes the preview", button.tip() == "Items  1    Slots  1")
B.Window.Search("")
check("clearing search disables the action", not button.enabled and button.alpha < 1)
check("typing and clearing keep the window height and grid stable", draws == 0 and B.Window.Frame().h == bankHeight)

env.MerchantFrame = { IsShown = function() return true end }
B.Window.Refresh()
NextFrame()
reads, draws = 0, 0
B.Window.Search("lin")
B.Window.Search("linen")
check("typing at a vendor does not rescan junk", reads == 0 and draws == 0)
check("the button now previews selling", button.tipTitle == "Sell Matches" and button.tip():find("Vendor Price"))
button.click()
check("click uses the preview's query", moved == 1)
NextFrame()

local account = { bagsWindow = { "CENTER", "CENTER", 5, 6 } }
ns.AccountSettings = function() return account end
ns.Shared.Style.WINDOW_HEADER = 52
settings.showSort, settings.showCharacters, settings.showView = true, true, true
settings.quickShortcut = true
changed("quickShortcut")
NextFrame()
check("the cog is there with every other header button showing", buttons.More.shown and buttons.Sort.shown)
local full = window.h
settings.compactHeader, settings.showSort = true, false
settings.bagCorner, settings.bagX, settings.bagY = "TOPRIGHT", 35, 65
changed("compactHeader")
NextFrame()
check("compact mode removes 18 pixels", window.h == full - 18)
check("fixed corner insets", window.point == "TOPRIGHT" and window.x == -35 and window.y == -65)
check("hidden sort still reachable", buttons.More.shown and not buttons.Sort.shown and buttons.Quick.shown)
local choices = {}
ns.ContextMenu = function(owner, fn)
    assert(owner == buttons.More)
    fn(owner, { CreateButton = function(_, label, click)
        choices[label] = click
        return { SetEnabled = function(_, on) choices[label .. " on"] = on end }
    end })
end
B.Sorter.CanUndo = function() return true end
B.ViewOptions = function(root) root:CreateButton("view options", noop) end
B.HeaderOptions = function(root) root:CreateButton("header buttons", noop) end
local cleared
B.News.Any = function(bags) return bags[BAG] and not bags[6] end
B.News.Clear = function(bags, ids) cleared = bags[BAG] and ids == nil end
buttons.More.scripts.OnClick(buttons.More)
choices["Clear New Items"]()
check("Clear New Items is there while something is new, for all your bags", choices["Clear New Items on"] and cleared)
check("menu has sort, undo, the view's options, settings", choices.Sort and choices["view options"] and choices["header buttons"] and choices["Undo Sort"] and choices["Bag Settings"])
buttons.Quick.click()
check("header toggles the existing Quick Actions row", settings.quickActions)
settings.bagCorner = "auto"
changed("bagCorner")
NextFrame()
check("return to saved position", window.point == "CENTER" and window.x == 5 and window.y == 6)
local reals, carried = 21, 4
env.C_CurrencyInfo = { GetCurrencyInfo = function(id)
    if id == 3469 and reals then return { name = "Reals", quantity = reals } end
end }
env.C_Item.GetItemCount = function(id, bank) assert(not bank) return id == 226404 and 32 or carried end
env.C_Item.GetItemNameByID = function() return "Rune" end
env.C_Item.GetItemIconByID = noop
settings.showReals, settings.balanceIDs = true, "3469,invalid,item:20 item:20"
settings.goldPosition = "header"
B.Grid.Width = function() return 1000 end
changed("balanceIDs")
NextFrame()
local events
for _, f in ipairs(frames) do if f.events.CURRENCY_DISPLAY_UPDATE then events = f end end
check("use currency once, count only carried items", events and window.note.text.value == "Reals 21  Rune 4  123456")
reals = nil
events.scripts.OnEvent(events, "CURRENCY_DISPLAY_UPDATE")
check("fall back to carried Reals", window.note.text.value:find("Reals 32", 1, true))
carried = 6
events.scripts.OnEvent(events, "BAG_UPDATE_DELAYED")
NextFrame()
check("bag balance refreshes", window.note.text.value:find("Rune 6", 1, true))
B.Grid.Width = function() return 100 end
changed("columns")
NextFrame()
check("overflow keeps gold visible", window.note.text.value == "...  123456")
B.Grid.Width = function() return 1000 end
local printed
ns.Print = function(text) printed = text end
ns.ContextMenu = function(owner, fn)
    fn(owner, { CreateTitle = noop, CreateButton = function(_, label, click) choices[label] = click end })
end
B.Window.Track(118, true)
check("an item is tracked from its menu, what you typed kept", settings.balanceIDs == "3469 invalid item:20 item:20 item:118"
    and B.Window.Tracks(118) and not B.Window.Tracks(11))
B.Window.Track(118, false)
check("and stopped there", settings.balanceIDs == "3469 invalid item:20 item:20" and not B.Window.Tracks(118))
NextFrame()
choices = {}
window.note.scripts.OnMouseUp(window.note, "LeftButton")
check("a left click on the gold opens nothing", next(choices) == nil)
window.note.scripts.OnMouseUp(window.note, "RightButton")
check("a right click lists what is tracked", choices.Reals or choices["Tarnished Undermine Reals"])
choices.Rune()
check("and a pick stops it, however often it was typed", settings.balanceIDs == "3469 invalid" and settings.showReals)
NextFrame();
(choices.Reals or choices["Tarnished Undermine Reals"])()
check("the Reals' own switch is turned off", settings.showReals == false and settings.balanceIDs == "3469 invalid")
settings.balanceIDs = ""
for id = 1, 24 do settings.balanceIDs = settings.balanceIDs .. " item:" .. id end
changed("balanceIDs")
NextFrame()
B.Window.Track(118, true)
check("a full list says so", printed and not B.Window.Tracks(118))
settings.showReals, settings.balanceIDs = false, ""
changed("balanceIDs")
NextFrame()
check("tracking disabled", not events.events.CURRENCY_DISPLAY_UPDATE and window.note.text.value == "123456")

local function Soulbound(kind)
    bind, stack = kind, stack + 1
    return B.Items.Facts(BAG, 1).soulbound
end
check("an item bound to you is soulbound", Soulbound(1) and Soulbound(2) and Soulbound(4))
check("one bound to your account is not", not Soulbound(7) and not Soulbound(8) and not Soulbound(9))
check("nor one that isn't bound", not Soulbound(nil))

print(("test-bags-item-data: %d checks passed"):format(checks))
