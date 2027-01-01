-- Insights.lua: compare selling outcomes with personal history and known recipes.
local ns = _G.NaowhForever
local Market = ns.Market
local Crafts, Sell, Resale = Market.Crafts, Market.Sell, Market.Resale
local Coins = ns.Shared.Parts.Coins
local MIN_SAMPLE, SLOW, PERCENT, PAGE_SIZE = 5, 0.5, 100, 40
local Insights = {}
Market.Insights = Insights
local report, margin, proven
local page, rows, visible = 1, {}, {}
local TEXT_ADVICE, TEXT_HOLD, TEXT_REVIEW, TEXT_SELL = ns.L("Advice"), ns.L("Hold"), ns.L("Review"), ns.L("Sell now")
local TEXT_VENDOR_NET = ns.L("Vendor pays as much as the suggested net price.")
local TEXT_SKIPS = ns.L("The suggestion skips unusually low listings.")
local TEXT_AGAINST = ns.L("Suggested price %+.1f%% vs 14-day median %s")
local TEXT_WAIT = ns.L("Wait for a price before reviewing advice.")
local TEXT_NET = ns.L("After cut   %s    Deposit   %s")
local TEXT_SUGGESTED = ns.L("Suggested each   %s    14 day average   %s")
local TEXT_SKIPPED = ns.L("Skipped unusually low stock   %d")
local TEXT_VENDOR = ns.L("Vendor pays at least as much.")
local TEXT_CRAFT_COST = ns.L("Craft cost each   %s    Profit   %s")
local TEXT_PAID = ns.L("Paid each   %s    Resale gain   %s")
local TEXT_SOLD = ns.L("Sold   %d    Average received   %s")
local TEXT_EXPIRED = ns.L("Expired   %d    Cancelled   %d")
local TEXT_RATE = ns.L("Your sell-through   %.0f%%")
local TEXT_NO_RATE = ns.L("Need 5 resolved units in Ledger for quantity advice.")
local TEXT_TRY, TEXT_REMEMBER = ns.L("Slow sales - try %d"), ns.L("Remember quantity %d")
local TEXT_DEFAULT = ns.L("Use category default")
local TEXT_NO_LIST = ns.L("Enable the Professions Shopping List.")
local TEXT_MARGIN, TEXT_PROFIT = ns.L("Return on cost"), ns.L("Net profit")
local TEXT_PROVEN, TEXT_ANY = ns.L("50% or more"), ns.L("Any")
local TEXT_YOU = ns.L("You")
local TEXT_RECIPE = ns.L("%s   Bags %d   Cost %s   Raw %s")
local TEXT_SOLD_RATE = ns.L("Sold %.0f%%")
local TEXT_QUEUE, TEXT_LIST, TEXT_ADD_TIP = ns.L("Queue"), ns.L("List"), ns.L("Add one craft and its missing materials")

local function Money(value)
    if not value then return "?" end
    return (value < 0 and "-" or "") .. Coins(math.abs(value))
end

local function Record(id)
    if Market.Ledger.On() then return Resale.Of(id) end
end

local function Rate(record)
    if record and record.sold + record.cancelled + record.expired >= MIN_SAMPLE then return Resale.Rate(record) end
end

function Insights.Quantity(count, record)
    local rate = Rate(record)
    if rate and rate < SLOW then return math.max(1, math.floor(count * rate)) end
    return count
end

function Insights.Timing(entry)
    if not entry.commodity or Market.Listings.state ~= "listed" then return TEXT_ADVICE end
    local price, why, _, skipped = Sell.Suggest(entry)
    if not price or price <= 0 or why == "held" or why == "unpriced" or why == "stale" then return TEXT_ADVICE end
    local base = Market.Decisions.Baseline(entry.itemID)
    local other = Market.Listings.Cheapest()
    if not base or not other then return TEXT_ADVICE end
    if entry.vendor >= Market.AfterCut(price) then return TEXT_HOLD, TEXT_VENDOR_NET end
    if skipped and skipped > 0 then return TEXT_REVIEW, TEXT_SKIPS end
    local delta = (price / base - 1) * PERCENT
    local detail = TEXT_AGAINST:format(delta, Coins(base))
    if price <= Market.Decisions.Target(base, 10) then return TEXT_HOLD, detail end
    if price >= base then return TEXT_SELL, detail end
    return TEXT_REVIEW, detail
end

function Insights.Advice(button, redraw)
    local entry = Sell.Focus()
    if not entry then return end
    local id, key = entry.itemID, entry.key
    local record = Record(id)
    local rate = Rate(record)
    local paid = record and Resale.BuyPrice(record)
    local recipe = Crafts.Cost(id)
    local cost = recipe and recipe.cost and math.ceil(recipe.cost / recipe.made)
    local count, price = Sell.Quantity(entry), Sell.Price(entry)
    if not price or price <= 0 then return ns.Print(TEXT_WAIT) end
    local net = Market.AfterCut(price * count)
    local amount = Insights.Quantity(count, record)
    local average = Market.History.Average(id, Market.C.HISTORY_DAYS)
    local suggested, _, _, ignored = Sell.Suggest(entry)
    local deposit = Market.Post.Deposit(entry, count, Sell.Duration())
    local function Same()
        local current = Sell.Focus()
        return current and current.key == key
    end
    local timing, reason = Insights.Timing(entry)
    ns.ContextMenu(button, function(_, root)
        if reason then root:CreateTitle(timing .. " - " .. reason) end
        root:CreateTitle(TEXT_NET:format(Money(net), Money(deposit)))
        root:CreateTitle(TEXT_SUGGESTED:format(Money(suggested), Money(average)))
        if ignored and ignored > 0 then root:CreateTitle(TEXT_SKIPPED:format(ignored)) end
        if entry.vendor * count >= net then root:CreateTitle(TEXT_VENDOR) end
        if cost then root:CreateTitle(TEXT_CRAFT_COST:format(Money(cost), Money(net - cost * count))) end
        if paid then root:CreateTitle(TEXT_PAID:format(Money(paid), Money(net - paid * count))) end
        if record then
            root:CreateTitle(TEXT_SOLD:format(record.sold, Money(Resale.SellPrice(record))))
            root:CreateTitle(TEXT_EXPIRED:format(record.expired, record.cancelled))
        end
        if rate then
            root:CreateTitle(TEXT_RATE:format(rate * PERCENT))
        else
            root:CreateTitle(TEXT_NO_RATE)
        end
        if amount < count then
            root:CreateButton(TEXT_TRY:format(amount), function()
                if Same() then Sell.SetQuantity(key, amount) redraw() end
            end)
        end
        root:CreateButton(TEXT_REMEMBER:format(count), function()
            Market.HouseData("marketQuantities", true)[id] = count
        end)
        root:CreateButton(TEXT_DEFAULT, function()
            Market.HouseData("marketQuantities", true)[id] = nil
            if Same() then Sell.SetQuantity(key, nil) redraw() end
        end)
    end, true)
end

local function Margin(row)
    return row.cost > 0 and row.profit / row.cost * PERCENT or 0
end

local function ByMargin(a, b)
    local x, y = Margin(a), Margin(b)
    if x == y then return a.output < b.output end
    return x > y
end

local function Add(id)
    local row = Crafts.Made(id)
    if not row then return end
    if Crafts.CanQueue(row) then return Crafts.Queue(row, 1) end
    local p = ns.Professions
    if not (p and p.On() and p.Settings.Get("shoppingList")) then return ns.Print(TEXT_NO_LIST) end
    p.Shopping.Add({ recipeID = row.recipe, need = row.need, name = ns.Shared.Items.Name(id) or tostring(id),
        icon = C_Item.GetItemIconByID(id) }, 1)
end

local function Draw(view)
    view:Clear()
    wipe(visible)
    Crafts.View(false, rows, "sell")
    for _, row in ipairs(rows) do
        local rate = Rate(Record(row.output))
        if row.profit and (not proven or rate and rate >= SLOW) then visible[#visible + 1] = row end
    end
    if margin then table.sort(visible, ByMargin) end
    local pages = math.max(1, math.ceil(#visible / PAGE_SIZE))
    page = math.min(page, pages)
    view:Add("metrics", "Sort", margin and TEXT_MARGIN or TEXT_PROFIT, "Personal sell-through",
        proven and TEXT_PROVEN or TEXT_ANY, "Page", page .. " / " .. pages)
    view:Note("Per craft after the auction cut. Raw compares crafting with selling the materials. Bag counts exclude vendor parts.")
    if #visible == 0 then view:Note("No matching recipes. Check Professions, scan prices or clear the sales filter.") end
    for i = (page - 1) * PAGE_SIZE + 1, math.min(#visible, page * PAGE_SIZE) do
        local row = visible[i]
        local rate = Rate(Record(row.output))
        local meta = TEXT_RECIPE:format(row.who or TEXT_YOU, row.can, Money(row.cost), Money(row.gain))
        if rate then meta = meta .. "   " .. TEXT_SOLD_RATE:format(rate * PERCENT) end
        local result = Money(row.profit) .. (row.cost > 0 and ("   %.0f%%"):format(Margin(row)) or "")
        local line = view:Add("item", row.output, meta, result, nil, nil, Crafts.CanQueue(row) and TEXT_QUEUE or TEXT_LIST,
            Add, TEXT_ADD_TIP)
        line.value:SetWidth(180)
    end
    view:Fit({})
end

function Insights.Open()
    if not report then
        report = ns.Shared.View.Report("marketProfits", "Crafting Profits", "Known recipes with auction sales as the best outlet",
            "The Market", Draw, {
                { "Refresh", function() Crafts.Read() report:Update() end },
                { "Profit / Return", function() margin = not margin page = 1 report:Update() end, 130 },
                { "Any / 50% sold", function() proven = not proven page = 1 report:Update() end, 140 },
                { "Previous", function() page = math.max(1, page - 1) report:Update() end },
                { "Next", function() page = page + 1 report:Update() end },
            }, nil, { width = 850, height = 540 })
    end
    Crafts.Read()
    report:Present()
end
