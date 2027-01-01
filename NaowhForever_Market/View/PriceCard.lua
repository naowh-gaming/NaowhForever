-- PriceCard.lua: live commodity prices and price alerts for the Buy page.
local ns = _G.NaowhForever
local Market, T = ns.Market, ns.THEME
local Parts, St = ns.Shared.Parts, Market.Style
local Card = {}
Market.PriceCard = Card

local HEIGHT, EDGE, GAP, ICON = 152, 10, 6, 26
local BUTTON_H, PLOT_W, PLOT_H = 24, 144, 44
local PRICE_Y, MEDIAN_Y, STOCK_Y = 43, 66, 96
local VALUE_X, NAME_W = 76, 164
local TEXT_LOADING, TEXT_WAITING = ns.L("Loading item..."), ns.L("Waiting...")
local TEXT_NO_SCAN, TEXT_SCANNED = ns.L("No scan"), ns.L("%d/14 days scanned")
local TEXT_MEDIAN_AT = ns.L("Median   %s")
local TEXT_TOO_LOW, TEXT_FULL = ns.L("Target is below one copper."), ns.L("Watch list is full.")
local TEXT_WATCHING = ns.L("Watching %s at or below %s")
local TEXT_DISCOUNT = ns.L("%d%% below median   %s")
local TEXT_CUSTOM = ns.L("Custom price / manage watch")
local TEXT_CRAFT, TEXT_FARM = ns.L("Craft   %s"), ns.L("Farm   %s")
local TEXT_LOWEST = ns.L("Lowest estimated cost   %s")
local TEXT_BELOW, TEXT_ABOVE = ns.L("Below median by %s per item"), ns.L("Above median by %s per item")
local TEXT_RANGE = ns.L("14-day range   %s - %s")
local TEXT_NO_COSTS = ns.L("No other costs recorded for this item.")
local TEXT_TOTAL = ns.L("Total %s    Save %s vs median")
local TEXT_ADD = ns.L("Add %d to Cart   (%d available at this price)")
local TEXT_CURRENT, TEXT_MEDIAN = ns.L("Current"), ns.L("Median")
local TEXT_BUILDING = ns.L("Building history")

local known, knownCount = {}, 0
local MAX_NAMES = 64

local function ItemName(id)
    local name = C_Item.GetItemNameByID(id)
    if name then return name end
    local info = C_AuctionHouse.GetItemKeyInfo(C_AuctionHouse.MakeItemKey(id))
    return info and info.itemName
end

local function Identify(f)
    local id = f.id
    local name = ItemName(id)
    if name then
        local key = ns.Lower(name)
        if not known[key] then
            if knownCount >= MAX_NAMES then wipe(known); knownCount = 0 end
            knownCount = knownCount + 1
        end
        known[key] = id
    end
    if f.requested ~= id and not C_Item.IsItemDataCachedByID(id) then
        f.requested = id
        ns.Shared.Items.OnLoaded({ id }, function()
            if f.id == id then f.redraw() end
        end)
    end
    f.namedID = name and id
    f.itemName = name or TEXT_LOADING
    f.name:SetText(f.itemName)
end

function Card.Match(f, text)
    local key = ns.Lower(text)
    if f.id and f.id == f.namedID and ns.Lower(f.itemName) == key then return f.id, f.price end
    local id = known[key] or C_Item.GetItemInfoInstant(text)
    if id and ns.Lower(ItemName(id) or "") == key then return id end
end

local function Label(frame, x, y, width, color, size)
    local label = ns.Font(frame, size or St.SMALL_SIZE, nil, color)
    label:SetPoint("TOPLEFT", x, -y)
    label:SetWidth(width)
    label:SetJustifyH("LEFT")
    label:SetWordWrap(false)
    return label
end

local ACTION_Y = 118
local ROW, ACTION, BULK_H = 18, 30, 50
local DISCOUNTS = { 10, 15, 20 }

local function Hover(plot)
    if not plot.today then return end
    local x = GetCursorPosition() / plot:GetEffectiveScale() - plot:GetLeft()
    local count = Market.C.HISTORY_DAYS
    local index = math.floor(x / plot:GetWidth() * (count - 1) + 1.5)
    index = math.min(count, math.max(1, index))
    if plot.hoverDay == index then return end
    plot.hoverDay = index
    GameTooltip:SetOwner(plot, "ANCHOR_CURSOR")
    GameTooltip:SetText(date("!%b %d, %Y", (plot.today - count + index) * Market.C.SECONDS_PER_DAY))
    local price = plot.series[index]
    GameTooltip:AddLine(price and Parts.Coins(price) or TEXT_NO_SCAN, 1, 1, 1)
    GameTooltip:AddLine(TEXT_SCANNED:format(plot.days))
    if plot.median then GameTooltip:AddLine(TEXT_MEDIAN_AT:format(Parts.Coins(plot.median))) end
    GameTooltip:Show()
end

local function Enter(plot)
    plot:SetScript("OnUpdate", Hover)
    Hover(plot)
end

local function Leave(plot)
    plot:SetScript("OnUpdate", nil)
    plot.hoverDay = nil
    if GameTooltip:IsOwned(plot) then GameTooltip:Hide() end
end

local function Alert(f, discount)
    local base = Market.Decisions.Baseline(f.id)
    if not base then return end
    local target = Market.Decisions.Target(base, discount)
    if target < 1 then return ns.Print(TEXT_TOO_LOW) end
    if not Market.Watch.Set(f.id, target) then return ns.Print(TEXT_FULL) end
    f.editing = false
    ns.Print(TEXT_WATCHING:format(f.itemName, Parts.Coins(target)))
    Market.Dock.Refresh()
end

local function BuildActions(f, width, redraw)
    local inner = width - EDGE * 2
    local buttonW = (inner - GAP * 2) / 3
    f.compare = ns.Button(f, "Compare", buttonW, BUTTON_H, function()
        f.expanded, f.editing = not f.expanded, false
        redraw()
    end)
    f.compare:SetPoint("BOTTOMLEFT", EDGE, EDGE)
    f.plan = ns.Button(f, "Plan Quantity", buttonW, BUTTON_H, function() Market.Cart.Plan(f.id) end)
    f.plan:SetPoint("LEFT", f.compare, "RIGHT", GAP, 0)
    f.watch = ns.Button(f, "Watch Price v", buttonW, BUTTON_H, function()
        if f.editing then f.editing = false; redraw(); return end
        local id = f.id
        local base = Market.Decisions.Baseline(id)
        ns.ContextMenu(f.watch, function(_, root)
            root:CreateTitle(f.itemName)
            if base then
                for _, discount in ipairs(DISCOUNTS) do
                    local amount = Market.Decisions.Target(base, discount)
                    if amount > 0 then
                        root:CreateButton(TEXT_DISCOUNT:format(discount, Parts.Coins(amount)), function()
                            if id == f.id then Alert(f, discount) end
                        end)
                    end
                end
            end
            root:CreateButton(TEXT_CUSTOM, function()
                if id == f.id then f.editing, f.expanded = true, false; redraw() end
            end)
        end, true)
    end)
    f.watch:SetPoint("BOTTOMRIGHT", -EDGE, EDGE)
    f.bulk = CreateFrame("Frame", nil, f)
    f.bulk:SetSize(inner, BULK_H)
    f.bulk:SetPoint("TOPLEFT", EDGE, -ACTION_Y)
    f.summary = Label(f.bulk, 0, 0, inner, St.HAVE_RGB)
    f.add = ns.Button(f.bulk, "", inner, BUTTON_H, function()
        Market.Cart.AddDeal(f.id, f.price, f.quantity)
    end)
    f.add:SetPoint("TOPLEFT", 0, -ROW)
    ns.PrimaryButton(f.add)
    f.options = CreateFrame("Frame", nil, f)
    f.options:SetWidth(inner)
    f.options:SetPoint("BOTTOMLEFT", f.compare, "TOPLEFT", 0, GAP)
    f.lines = {}
    for i = 1, 3 do f.lines[i] = Label(f.options, 0, (i - 1) * ROW, inner, T.fg) end
    f.rate = ns.Button(f.options, "Set gold per hour", inner, BUTTON_H, function()
        Market.Decisions.SetRate(redraw)
    end)
    f.rate:SetPoint("BOTTOMLEFT", 0, GAP)
end

local function Compare(f, base)
    local best, craft, farm, hourly = Market.Decisions.Compare(f.id, 1, f.price)
    local n = 0
    local function Line(text)
        n = n + 1
        f.lines[n]:SetText(text)
    end
    if craft then Line(TEXT_CRAFT:format(craft)) end
    if farm then Line(TEXT_FARM:format(farm)) end
    if best and (craft or (farm and hourly)) then Line(TEXT_LOWEST:format(best)) end
    if not craft and not farm then
        if f.price and base then
            local diff = base - f.price
            Line((diff >= 0 and TEXT_BELOW or TEXT_ABOVE):format(Parts.Coins(math.abs(diff))))
        end
        if f.spark.today and f.daysFound > 1 then
            local low, high
            for _, p in ipairs(f.spark.series) do
                if p then low, high = math.min(low or p, p), math.max(high or p, p) end
            end
            if low then Line(TEXT_RANGE:format(Parts.Coins(low), Parts.Coins(high))) end
        end
        if n == 0 then Line(TEXT_NO_COSTS) end
    end
    for i = n + 1, #f.lines do f.lines[i]:SetText("") end
    f.rate:SetShown(farm ~= nil)
    local height = n * ROW + (farm and ACTION or 0)
    f.options:SetHeight(height)
    return height
end

local function Actions(f, base)
    local height = HEIGHT
    local prof = ns.Professions
    local quantity = prof and prof.Shopping and prof.Shopping.AddToQuantity and f.units
    if quantity then quantity = math.min(quantity, prof.C.MAX_ITEMS) end
    local cost, savings = Market.Decisions.Bulk(base, f.price, quantity)
    local bulk = cost ~= nil and not f.warning
    f.bulk:SetShown(bulk)
    if bulk then
        height = height + BULK_H
        f.quantity = quantity
        f.summary:SetText(TEXT_TOTAL:format(Parts.Coins(cost), Parts.Coins(savings)))
        ns.SetButtonText(f.add, TEXT_ADD:format(quantity, f.units))
    end
    f.options:SetShown(f.expanded == true)
    if f.expanded then height = height + Compare(f, base) end
    ns.SetButtonText(f.compare, f.expanded and "Close" or "Compare")
    f:SetHeight(height)
end

function Card.New(parent, width, redraw)
    local f = CreateFrame("Frame", nil, parent)
    f.redraw = redraw
    f:SetSize(width, HEIGHT)
    ns.Solid(f, "BACKGROUND", T.fg, St.PANEL_FILL):SetAllPoints()
    ns.Border(f, St.BORDER_RGB)
    f.icon = Parts.ItemIcon(f, ICON)
    f.icon:SetPoint("TOPLEFT", EDGE, -EDGE)
    local x = EDGE + ICON + GAP
    f.name = Label(f, x, EDGE + GAP, NAME_W, T.fg, St.TEXT_SIZE)
    f.verdict = Label(f, x + NAME_W, EDGE + GAP, width - x - NAME_W - EDGE, T.fg)
    f.verdict:SetJustifyH("RIGHT")
    local plot = width - EDGE - PLOT_W
    Label(f, EDGE, PRICE_Y, VALUE_X - EDGE, T.muted):SetText(TEXT_CURRENT)
    Label(f, EDGE, MEDIAN_Y, VALUE_X - EDGE, T.muted):SetText(TEXT_MEDIAN)
    f.current = Label(f, VALUE_X, PRICE_Y, plot - VALUE_X - GAP, T.fg, St.TEXT_SIZE)
    f.median = Label(f, VALUE_X, MEDIAN_Y, plot - VALUE_X - GAP, T.fg)
    f.stock = Label(f, EDGE, STOCK_Y, width - EDGE * 2, T.muted)
    f.spark = Market.Spark.New(f, PLOT_W, PLOT_H, true)
    f.spark:SetPoint("TOPLEFT", plot, -PRICE_Y)
    f.spark:EnableMouse(true)
    f.spark:SetScript("OnEnter", Enter)
    f.spark:SetScript("OnLeave", Leave)
    f.spark:SetScript("OnHide", Leave)
    BuildActions(f, width, redraw)
    f:Hide()
    return f
end

function Card.Paint(f)
    local id = f.id
    local verdict, base, warning, days, tone = Market.Decisions.Assess(id, f.price, f.units, f.second, f.total)
    f.warning, f.daysFound = warning, days
    local color = (warning or tone == "high") and St.RED_RGB or tone == "good" and St.HAVE_RGB or T.fg
    f.icon.texture:SetTexture(C_Item.GetItemIconByID(id))
    Identify(f)
    f.verdict:SetTextColor(color.r, color.g, color.b)
    local bait = Market.Decisions.BAIT
    f.verdict:SetText(warning and warning:find(bait, 1, true) and bait or verdict)
    f.current:SetText(f.price and Parts.Coins(f.price) or TEXT_WAITING)
    f.median:SetText(base and Parts.Coins(base) or TEXT_BUILDING)
    f.stock:SetText(Market.Cart.StockText(id))
    f.spark:SetShown(days > 1)
    if days > 1 and (f.plotted ~= id or f.revision ~= Market.Decisions.revision) then
        f.spark.median = base
        f.spark:Paint(id)
        f.plotted, f.revision = id, Market.Decisions.revision
    end
    f.spark.days = days
    Actions(f, base)
    ns.SetButtonText(f.watch, f.editing and "Close Editor" or Market.Watch.Target(id) and "Edit Watch v" or "Watch Price v")
end
