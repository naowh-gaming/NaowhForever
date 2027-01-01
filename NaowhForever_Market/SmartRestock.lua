-- SmartRestock.lua: compare supply targets with owned stock and the cost of buying or crafting the remainder.
local ns = _G.NaowhForever
local Market = ns.Market
local Inventory, Coins = ns.Shared.Inventory, ns.Shared.Parts.Coins
local Smart = { alts = true }
Market.SmartRestock = Smart

local PERCENT, VALUE_W = 100, 174
local PLACES = { "bags", "bank", "mail" }
local held = {}
local TRACK = { bags = true, bank = true }
local TEXT_ALT, TEXT_YOU = ns.L("Alt"), ns.L("You")
local TEXT_STOCK = ns.L("Target %d   Bags %d   Bank %d   Mail %d   Alts %d")
local TEXT_INCOMING = ns.L("Incoming %d")
local TEXT_REVIEW, TEXT_PACKED, TEXT_COLLECT = ns.L("Review"), ns.L("Packed"), ns.L("Collect %d")
local TEXT_NEEDED, TEXT_UNPRICED = ns.L("%d needed"), ns.L("Unpriced")
local TEXT_ASIDE, TEXT_BUY, TEXT_CRAFT = ns.L("Set aside x%d"), ns.L("Buy instead"), ns.L("I'll craft")
local TEXT_TOGGLE_TIP = ns.L("Toggle this item in the purchase list. Crafting is manual.")
local TEXT_FROM_ALTS = ns.L("Collect %d from alts. Last seen on %s")
local TEXT_WARNING = ns.L("Price warning - %s against recent scans.")
local TEXT_CRAFT_WITH = ns.L("Craft with %s, %d batches for %s")
local TEXT_CRAFT_SAVES, TEXT_BUY_SAVES, TEXT_SAME = ns.L("Craft to save %s"), ns.L("Buy to save %s"), ns.L("Same cost")
local TEXT_TITLE = ns.L("Smart Restock - %s")
local TEXT_COUNTING, TEXT_IGNORING = ns.L("Counting alts"), ns.L("Ignoring alts")
local TEXT_TOTALS = ns.L("%d/%d in bags. %d to collect or in transit. %d missing. %d set aside for crafting.")
local TEXT_EXCLUDED = ns.L("%d unpriced and %d flagged rows excluded from estimates. Flagged items stay out of the cart.")
local JOIN = "   "

local function Track()
    Inventory.Want("marketRestock", Market.PanelsOn() and Market.Tools() and TRACK or nil)
end

ns.OnApply(Track)
Market.Settings.OnChange(function(key)
    if key == "enabled" or key == "marketTools" then Track() end
end)

Inventory.OnChange(function()
    if Market.Restock.smart and Market.Cart then Market.Cart.Changed() end
end)

function Smart.Reset()
    wipe(held)
    Smart.compare = false
end

local function AltStock(id)
    local mine, total, names = Inventory.Mine(), 0, {}
    for _, rec in pairs(Inventory.Chars()) do
        if rec ~= mine and Inventory.SameRealm(rec) then
            local count = 0
            for _, place in ipairs(PLACES) do
                local bound = rec.bound and rec.bound[place]
                count = count + math.max(0, Inventory.Count(rec, place, id) - (bound and bound[id] or 0))
            end
            if count > 0 then
                total = total + count
                names[#names + 1] = (rec.name or TEXT_ALT) .. " x" .. count
            end
        end
    end
    table.sort(names)
    return { left = total, names = table.concat(names, ", ") }
end

local function Allocate(row, stock)
    local stored = row.collect and row.collect[1]
    local id = row.id or row.buy == 0 and (row.bagItem or stored and stored.id or row.ids and row.ids[1]) or nil
    row.item, row.alts, row.missing = id, 0, row.buy
    if row.buy == 0 or not id or row.warning or not Smart.alts then return end
    local pool = stock[id] or AltStock(id)
    stock[id] = pool
    row.alts = math.min(pool.left, row.buy)
    pool.left = pool.left - row.alts
    row.missing = row.buy - row.alts
    if row.alts > 0 then row.from = pool.names end
end

function Smart.Build(rows)
    local plan = { rows = rows, entries = {}, total = 0, packed = 0, covered = 0, review = 0, collect = 0 }
    local stock = {}
    for _, row in ipairs(rows) do
        Allocate(row, stock)
        plan.total = plan.total + row.need
        plan.packed = plan.packed + math.min(row.bags, row.need)
        plan.covered = plan.covered + row.need - row.missing
        if row.warning or not row.item then
            plan.review = plan.review + 1
        elseif row.missing > 0 and not held[row.item] then
            plan.entries[#plan.entries + 1] = { item = row.item, qty = row.missing, entry = row.entry }
        end
    end
    plan.collect = plan.covered - plan.packed
    return plan
end

function Smart.Estimate(plan)
    plan.cost, plan.savings, plan.unknown, plan.deferred = 0, 0, 0, 0
    for _, row in ipairs(plan.rows) do
        local id, need = row.item, row.missing
        if id and need > 0 and not row.warning then
            local price = ns.AuctionPrice and ns.AuctionPrice(id)
            row.cost = price and price > 0 and math.ceil(price * need) or nil
            row.alert, row.craft, row.maker, row.batches = nil, nil, nil, nil
            if row.cost then
                local verdict, _, warning, _, tone = Market.Decisions.Assess(id, price)
                if warning or tone == "high" then row.alert = verdict end
            end
            local recipe = Market.Crafts.Made(id)
            if recipe and recipe.cost and recipe.made > 0 then
                row.batches = math.ceil(need / recipe.made)
                row.craft, row.maker = math.ceil(recipe.cost * row.batches), recipe.who or TEXT_YOU
            end
            if held[id] then
                plan.deferred = plan.deferred + need
            elseif row.cost then
                plan.cost = plan.cost + row.cost
                if row.craft and row.craft < row.cost then plan.savings = plan.savings + row.cost - row.craft end
            else
                plan.unknown = plan.unknown + 1
            end
        end
    end
end

local function Toggle(id)
    held[id] = not held[id] or nil
    Market.Cart.Changed()
end

local function Line(view, row)
    if not row.item then return view:Note("Check the item selection in Raid Ready.") end
    local meta = TEXT_STOCK:format(row.need, row.bags, row.bank, row.mail, row.alts)
    if row.transit > 0 then meta = meta .. JOIN .. TEXT_INCOMING:format(row.transit) end
    local value, tag
    if row.warning then
        value = TEXT_REVIEW
    elseif row.missing == 0 then
        value = row.bags >= row.need and TEXT_PACKED or TEXT_COLLECT:format(row.need - row.bags)
    else
        value = TEXT_NEEDED:format(row.missing) .. JOIN .. (row.cost and Coins(row.cost) or TEXT_UNPRICED)
        if held[row.item] then
            value, tag = TEXT_ASIDE:format(row.missing), TEXT_BUY
        elseif row.craft then
            tag = TEXT_CRAFT
        end
    end
    local item = view:Add("item", row.item, meta, value, nil, nil, tag, Toggle, TEXT_TOGGLE_TIP)
    item.value:SetWidth(VALUE_W)
    if row.warning then view:Note(row.warning) end
    if row.from then view:Note(TEXT_FROM_ALTS:format(row.alts, row.from)) end
    if row.alert then view:Note(TEXT_WARNING:format(row.alert)) end
    if row.craft and not row.warning then
        local gain = row.cost and row.cost - row.craft
        if Smart.compare or held[row.item] or gain and gain > 0 then
            local note = TEXT_CRAFT_WITH:format(row.maker, row.batches, Coins(row.craft))
            if gain then
                note = note .. JOIN .. (gain > 0 and TEXT_CRAFT_SAVES:format(Coins(gain))
                    or gain < 0 and TEXT_BUY_SAVES:format(Coins(-gain)) or TEXT_SAME)
            end
            view:Note(note)
        end
    end
end

local function ToggleAlts()
    Smart.alts = not Smart.alts
    Market.Cart.Changed()
end

function Smart.Draw(view, plan)
    view:Clear()
    if not plan or plan.total == 0 then
        view:Section("Smart Restock")
        view:Note("Choose a profile, save your Shopping List as a profile, or set up supplies in Raid Ready.")
        view:Fit({})
        return
    end
    view:SectionLink(TEXT_TITLE:format(Market.Restock.Source()), Smart.alts and TEXT_COUNTING or TEXT_IGNORING, ToggleAlts)
    local ready = math.floor(plan.packed * PERCENT / plan.total)
    view:Add("metrics", "Packed", ready .. "%", "Estimated purchases", Coins(plan.cost), "Potential crafting savings", Coins(plan.savings))
    view:Note(TEXT_TOTALS:format(
        plan.packed, plan.total, plan.collect, plan.total - plan.covered, plan.deferred))
    if plan.unknown > 0 or plan.review > 0 then
        view:Note(TEXT_EXCLUDED:format(plan.unknown, plan.review))
    end
    view:Note("Estimates use scan prices. Verify saved bank, mail and alt counts. Restock Missing checks live prices before you buy.")
    if Smart.compare then view:Note("Crafting estimates use known recipes and whole batches. I'll craft leaves that supply out of the cart.") end
    view:Section("Still needed")
    for _, row in ipairs(plan.rows) do if row.missing > 0 or row.warning then Line(view, row) end end
    if plan.covered == plan.total and plan.review == 0 then view:Note("All targets are covered.") end
    if plan.covered > 0 then
        view:Section("Packed or available to collect")
        for _, row in ipairs(plan.rows) do if row.missing == 0 and not row.warning then Line(view, row) end end
    end
    view:Fit({})
end
