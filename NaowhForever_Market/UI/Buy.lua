-- Buy.lua: the Buy page: your watch list with any item in your scans to add to it, your saved searches, the gear in your scans that beats yours, or what each Waylaid Crate and Craftsman's Writ costs to fill and per Favor or reputation, and in the full window the auction house's own search beside them.
local ns = _G.NaowhForever

local T = ns.THEME
local Market = ns.Market
local St = Market.Style
local Parts = ns.Shared.Parts
local Items = ns.Shared.Items
local Finder, Watch, Upgrades, Columns, Orders = Market.Finder, Market.Watch, Market.Upgrades, Market.Columns, Market.Orders

local HEAD_H, HEAD_ICON, NAME_SIZE, NAME_GAP, SUB_GAP, GAP = 40, 32, 15, 8, 3, 10
local BUTTON_W, BUTTON_H = 86, 24
local TEXT_LIST = ns.L("Watch List: %d, %d at or under your price")
local TEXT_EMPTY = ns.L("Nothing on your watch list. Search an item to watch it.")
local TEXT_SCAN_SUB = ns.L("Your last scan: %s each")
local TEXT_NO_SCAN_SUB = ns.L("Not in your scans yet")
local TEXT_UP_TO = ns.L("Up to This Price")
local TEXT_NO_UPGRADES = ns.L("No upgrades at or under your price in your scans.")
local TEXT_NO_WEIGHTS = ns.L("Turn on the BiS List to weigh gear for upgrades.")
local TEXT_GAIN = "%s  +%.1f%%  %s"
local TEXT_LEVEL = ns.L("Level %d")
local TEXT_SORT = ns.L("Sort By")
local TEXT_SORT_LEVEL = ns.L("Level")
local TEXT_SORT_GAIN = ns.L("Gain")
local TEXT_ORDERS_SEARCH = ns.L("Search by name")
local TEXT_FOUND = ns.L("%d found")
local TEXT_ORDERS_FOUND = ns.L("%d found; a click searches for the cheapest goods to fill one")
local TEXT_NO_ORDERS = ns.L("Turn on Quality of Life")
local TEXT_ORDER_NOTE = "%d/%d  %s"
local TEXT_ORDER_READY = ns.L("Ready")
local TEXT_ORDER_EACH = ns.L("%d Favor  %s each")
local TEXT_ORDER_EACH_REP = ns.L("%d rep  %s each")
local TEXT_GOAL = ns.L("Favor to Earn (you have %d)")
local TEXT_GOAL_REP = ns.L("Reputation to Earn")
local TEXT_ESTIMATE = ns.L("about %s")
local TEXT_SORT_COST = ns.L("Cost")
local TEXT_SORT_FAVOR = ns.L("Per Favor")
local TEXT_SORT_REP = ns.L("Per Rep")
local GOAL_W, GOAL_LETTERS = 70, 6
local SORT_EACH_W = 64
local MONEY_LABEL_H = 16
local SORT_W = 44
local WIDTH = St.DOCK_W - St.DOCK_PAD * 2
local VIEWS = {
    { key = "watch", label = "Watch List", tip = "Your watch list: the items you want, and when they are at or under your price." },
    { key = "searches", label = "Searches", tip = "Your saved searches, run in the auction house's own Buy tab." },
}
local UPGRADES_VIEW = { key = "upgrades", label = "Upgrades",
    tip = "Gear in your scans that beats what you wear, at or under your price." }
local ORDERS_VIEW = { key = "orders", label = "Orders",
    tip = "Waylaid Crates and Craftsman's Writs, best value first, from your scans." }
local KINDS = {
    { key = "crates", label = "Waylaid Crates" },
    { key = "writs", label = "Craftsman's Writs" },
}

local page, column, views, head, watch, finder, searches, upgrades, gear, sorter, orders, kinds, bags, orderSorter
local view = "watch"
local kind = "crates"
local watched = {}
local shownViews = {}
local stale = true
local tabsShown

local Page = {}
Market.Pages.buy = Page

local function FromList(found)
    wipe(found)
    for _, id in ipairs(Watch.Items(watched)) do found[#found + 1] = id end
    if #found == 0 then return TEXT_EMPTY end
    return TEXT_LIST:format(#found, Watch.UnderCount())
end

local function DrawHead(itemID)
    head:SetShown(itemID ~= nil)
    Finder.PaintWatch(watch, itemID)
    if not itemID then return end
    head.icon.texture:SetTexture(C_Item.GetItemIconByID(itemID))
    local color = Items.QualityColor(itemID) or T.fg
    head.name:SetTextColor(color.r, color.g, color.b)
    head.name:SetText(Items.Name(itemID))
    local scan = Finder.Scan(itemID)
    head.sub:SetText(scan and TEXT_SCAN_SUB:format(Parts.Coins(scan)) or TEXT_NO_SCAN_SUB)
end

local function GainNote(i)
    local id = upgrades.found[i]
    local price = Upgrades.Price(id)
    return TEXT_GAIN:format(TEXT_LEVEL:format(Upgrades.levels[id] or 0), Upgrades.gains[id] or 0,
        price and Parts.Coins(price) or "")
end

local function UpgradeOrder()
    local key, up = Columns.Current(sorter)
    local order = key == "level" and Upgrades.ByLevel or Upgrades.Order
    if not up then return order end
    return function(a, b) return order(b, a) end
end

local function DrawUpgrades()
    if stale then
        stale = false
        upgrades.none = Upgrades.Find(Page.Stale) == "weights" and TEXT_NO_WEIGHTS or TEXT_NO_UPGRADES
    end
    if not upgrades.money:HasFocus() then upgrades.money:SetAmount(Market.Settings.Get("upgradesMax")) end
    upgrades.order = UpgradeOrder()
    Finder.Draw(upgrades)
end

local function GoalKey()
    return kind == "writs" and "goalWrits" or "goalCrates"
end

local function DrawGoal(found)
    local box = orders.goal
    box.label:SetText(kind == "writs" and TEXT_GOAL_REP or TEXT_GOAL:format(Orders.Favor()))
    local goal = Market.Settings.Get(GoalKey())
    if not box:HasFocus() then box:SetText(goal > 0 and tostring(goal) or "") end
    local best = goal > 0 and Orders.Best(found)
    box.estimate:SetText(best and TEXT_ESTIMATE:format(Parts.Coins(math.ceil(goal * best))) or "")
end

local function FromOrders(found, text)
    local key, up = Columns.Current(orderSorter)
    local listed = Orders.Find(kind, found, orders.names, text, key, up)
    DrawGoal(found)
    if not listed then return TEXT_NO_ORDERS end
    if #found == 0 then return TEXT_FOUND:format(0) end
    return TEXT_ORDERS_FOUND:format(#found)
end

local function OrderNote(i)
    local id = orders.found[i]
    local cost = Orders.costs[id]
    if not cost then return TEXT_NO_SCAN_SUB end
    if cost == 0 then return TEXT_ORDER_READY end
    local each = Orders.each[id]
    if each and Columns.Current(orderSorter) == "each" then
        return (kind == "writs" and TEXT_ORDER_EACH_REP or TEXT_ORDER_EACH):format(Orders.rewards[id],
            Parts.Coins(math.ceil(each)))
    end
    return TEXT_ORDER_NOTE:format(Orders.have[id], Orders.need[id], Parts.Coins(cost))
end

function Page.Draw()
    if view == "upgrades" then return DrawUpgrades() end
    if view == "orders" then return Finder.Draw(orders) end
    if view ~= "watch" then return Market.SearchView.Draw() end
    Finder.Draw(finder)
    DrawHead(finder.picked)
end

function Page.Stale()
    stale = true
    if view == "upgrades" and page:IsShown() then Page.Draw() end
end

local function BuildHead()
    head = CreateFrame("Frame", nil, column)
    head:SetPoint("TOPLEFT", views, "BOTTOMLEFT", 0, -GAP)
    head:SetPoint("RIGHT")
    head:SetHeight(HEAD_H)
    head.icon = Parts.ItemIcon(head, HEAD_ICON)
    head.icon:SetPoint("LEFT")
    head.name = ns.Font(head, NAME_SIZE, nil, T.fg, true)
    head.name:SetPoint("TOPLEFT", head.icon, "TOPRIGHT", NAME_GAP, 0)
    head.name:SetPoint("RIGHT")
    head.name:SetJustifyH("LEFT")
    head.name:SetWordWrap(false)
    head.sub = ns.Font(head, St.SMALL_SIZE, nil, T.muted)
    head.sub:SetPoint("TOPLEFT", head.name, "BOTTOMLEFT", 0, -SUB_GAP)
    watch = Finder.Watch(column, BUTTON_W, BUTTON_H, Page.Draw)
    watch:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -GAP)
    watch:SetPoint("RIGHT")
end

local function Picked(itemID)
    if Market.Window.Covering() then return Market.Browse.PickItem(itemID) end
    local name = Items.Name(itemID)
    if name then Market.Searches.Run({ text = name }) end
end

local function MaxChanged(_, amount)
    if not (amount and amount > 0) then return end
    Market.Settings.Set("upgradesMax", amount)
    Page.Stale()
end

local function BuildUpgrades()
    local box = CreateFrame("Frame", nil, column)
    box:SetPoint("TOPLEFT", views, "BOTTOMLEFT", 0, -GAP)
    box:SetPoint("RIGHT")
    box:SetHeight(MONEY_LABEL_H + BUTTON_H)
    local label = ns.Font(box, St.SMALL_SIZE, nil, T.muted)
    label:SetPoint("TOPLEFT")
    label:SetText(TEXT_UP_TO)
    if ns.StatWeights then ns.StatWeights.PlanButton(box):SetPoint("LEFT", label, "RIGHT", GAP, 0) end
    upgrades = Finder.New(column, WIDTH, nil, Page.Draw)
    upgrades.box, upgrades.side, upgrades.onPick = box, GainNote, Picked
    upgrades.money = Parts.MoneyBox(box, MaxChanged)
    upgrades.money:SetPoint("TOPLEFT", 0, -MONEY_LABEL_H)
    local sortLabel = ns.Font(box, St.SMALL_SIZE, nil, T.muted)
    sortLabel:SetPoint("TOPRIGHT")
    sortLabel:SetText(TEXT_SORT)
    local sorts = CreateFrame("Frame", nil, box)
    sorts:SetPoint("BOTTOMLEFT")
    sorts:SetPoint("BOTTOMRIGHT")
    sorts:SetHeight(BUTTON_H)
    sorter = Columns.New(sorts, Market.Settings, "sortUpgrades", "gain", Page.Draw)
    Columns.Add(sorter, { key = "gain", text = TEXT_SORT_GAIN, right = 0, width = SORT_W })
    Columns.Add(sorter, { key = "level", text = TEXT_SORT_LEVEL, right = SORT_W + GAP, width = SORT_W })
    upgrades.only = Upgrades.gains
    upgrades.frame:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -GAP)
    upgrades.frame:SetPoint("BOTTOMRIGHT")
    gear = CreateFrame("Frame")
    gear:SetScript("OnEvent", Page.Stale)
    if ns.StatWeights then ns.StatWeights.OnChange(Page.Stale) end
end

local function OrderPicked(itemID)
    local item = Orders.goods[itemID]
    if item then Picked(item) end
end

local function ShowKind(key)
    kind = key
    Parts.PaintTabs(kinds, key)
    Columns.SetText(orderSorter, "each", key == "writs" and TEXT_SORT_REP or TEXT_SORT_FAVOR)
    orders.picked, orders.at = nil, nil
    orders.scroll:SetVerticalScroll(0)
    Page.Draw()
end

local function GoalTyped(box, typed)
    if not typed then return end
    Market.Settings.Set(GoalKey(), tonumber(box:GetText()) or 0)
    Page.Draw()
end

local function BuildGoal(box)
    local goal = ns.NewEditBox(box)
    goal:SetSize(GOAL_W, BUTTON_H)
    goal:SetPoint("TOPLEFT", 0, -MONEY_LABEL_H)
    goal:SetNumeric(true)
    goal:SetMaxLetters(GOAL_LETTERS)
    goal:SetScript("OnTextChanged", GoalTyped)
    goal:SetScript("OnEnterPressed", goal.ClearFocus)
    goal:SetScript("OnEscapePressed", goal.ClearFocus)
    goal.label = ns.Font(box, St.SMALL_SIZE, nil, T.muted)
    goal.label:SetPoint("TOPLEFT")
    goal.estimate = ns.Font(box, St.TEXT_SIZE, nil, T.fg)
    goal.estimate:SetPoint("LEFT", goal, "RIGHT", GAP, 0)
    return goal
end

local function BuildOrders()
    kinds = Parts.Tabs(column, WIDTH, KINDS, ShowKind, true)
    kinds:SetPoint("TOPLEFT", views, "BOTTOMLEFT", 0, -GAP)
    Parts.PaintTabs(kinds, kind)
    local box = CreateFrame("Frame", nil, column)
    box:SetPoint("TOPLEFT", kinds, "BOTTOMLEFT", 0, -GAP)
    box:SetPoint("RIGHT")
    box:SetHeight(MONEY_LABEL_H + BUTTON_H)
    local sortLabel = ns.Font(box, St.SMALL_SIZE, nil, T.muted)
    sortLabel:SetPoint("TOPRIGHT")
    sortLabel:SetText(TEXT_SORT)
    local sorts = CreateFrame("Frame", nil, box)
    sorts:SetPoint("BOTTOMLEFT")
    sorts:SetPoint("BOTTOMRIGHT")
    sorts:SetHeight(BUTTON_H)
    orderSorter = Columns.New(sorts, Market.Settings, "sortOrders", "each", Page.Draw)
    Columns.Add(orderSorter, { key = "each", text = TEXT_SORT_FAVOR, up = true, right = 0, width = SORT_EACH_W })
    Columns.Add(orderSorter, { key = "cost", text = TEXT_SORT_COST, up = true, right = SORT_EACH_W + GAP,
        width = SORT_W })
    orders = Finder.New(column, WIDTH, FromOrders, Page.Draw)
    orders.own, orders.side, orders.onPick, orders.box = true, OrderNote, OrderPicked, box
    orders.goal = BuildGoal(box)
    orders.search.hint:SetText(TEXT_ORDERS_SEARCH)
    orders.frame:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -GAP)
    orders.frame:SetPoint("BOTTOMRIGHT")
    bags = CreateFrame("Frame")
    bags:SetScript("OnEvent", Page.Draw)
end

local function ShowView(key)
    view = key
    Parts.PaintTabs(views, key)
    local watching, upgrading = key == "watch", key == "upgrades"
    if not watching then
        head:Hide()
        watch:Hide()
    end
    finder.frame:SetShown(watching)
    if key == "searches" and not searches then
        searches = Market.SearchView.Build(column, WIDTH)
        searches:SetPoint("TOPLEFT", views, "BOTTOMLEFT", 0, -GAP)
        searches:SetPoint("BOTTOMRIGHT")
    end
    if searches then searches:SetShown(key == "searches") end
    if upgrading and not upgrades then BuildUpgrades() end
    if upgrades then
        upgrades.box:SetShown(upgrading)
        upgrades.frame:SetShown(upgrading)
        if upgrading then
            stale = true
            gear:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
        else
            gear:UnregisterAllEvents()
        end
    end
    local ordering = key == "orders"
    if ordering and not orders then BuildOrders() end
    if orders then
        kinds:SetShown(ordering)
        orders.box:SetShown(ordering)
        orders.frame:SetShown(ordering)
        if ordering then
            bags:RegisterEvent("BAG_UPDATE_DELAYED")
            bags:RegisterEvent("CURRENCY_DISPLAY_UPDATE")
        else
            bags:UnregisterAllEvents()
        end
    end
    Page.Draw()
end

local function ViewList()
    wipe(shownViews)
    shownViews[1], shownViews[2] = VIEWS[1], VIEWS[2]
    if Upgrades.On() then shownViews[#shownViews + 1] = UPGRADES_VIEW end
    if Orders.On() then shownViews[#shownViews + 1] = ORDERS_VIEW end
    return shownViews
end

local function ViewsKey()
    return (Upgrades.On() and "u" or "") .. (Orders.On() and "o" or "")
end

local function SyncViews()
    local key = ViewsKey()
    if key == tabsShown then return end
    tabsShown = key
    Parts.SetTabs(views, ViewList())
    if (view == "upgrades" and not Upgrades.On()) or (view == "orders" and not Orders.On()) then ShowView("watch") end
end

function Page.Build(parent)
    page = CreateFrame("Frame", nil, parent)
    page:SetAllPoints()
    column = CreateFrame("Frame", nil, page)
    column:SetPoint("TOPLEFT")
    column:SetPoint("BOTTOMLEFT")
    column:SetWidth(WIDTH)
    tabsShown = ViewsKey()
    views = Parts.Tabs(column, WIDTH, ViewList(), ShowView, true)
    views:SetPoint("TOPLEFT")
    Parts.PaintTabs(views, view)
    BuildHead()
    finder = Finder.New(column, WIDTH, FromList, Page.Draw, true)
    finder.onPick = Picked
    finder.frame:SetPoint("TOPLEFT", watch, "BOTTOMLEFT", 0, -GAP)
    finder.frame:SetPoint("BOTTOMRIGHT")
    Market.Searches.Watch()
end

function Page.Show()
    page:Show()
    SyncViews()
    if view == "upgrades" then
        stale = true
        gear:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
    end
    if view == "orders" then
        bags:RegisterEvent("BAG_UPDATE_DELAYED")
        bags:RegisterEvent("CURRENCY_DISPLAY_UPDATE")
    end
    if Market.Window.Covering() then
        Market.Browse.Attach(page, column)
    else
        Market.Browse.Detach()
    end
    Page.Draw()
end

function Page.Refresh()
    SyncViews()
    stale = true
    Page.Draw()
end

function Page.ShowList()
    if not finder then return end
    if view ~= "watch" then ShowView("watch") end
    Finder.Reset(finder)
end

function Page.Hide()
    page:Hide()
    if gear then gear:UnregisterAllEvents() end
    if bags then bags:UnregisterAllEvents() end
    Market.Searches.Stop()
    Market.Browse.Detach()
end
