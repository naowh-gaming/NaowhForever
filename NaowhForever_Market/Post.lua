-- Post.lua: putting an item up on the auction house from a click or key press, and the game's answer (ns.Market.Post).
local ns = _G.NaowhForever

local Market = ns.Market
local C = Market.C

local POPUPS = { "AUCTION_HOUSE_POST_WARNING", "AUCTION_HOUSE_POST_ERROR" }
local EVENTS = { "AUCTION_HOUSE_AUCTION_CREATED", "AUCTION_MULTISELL_UPDATE", "AUCTION_MULTISELL_FAILURE",
    "AUCTION_HOUSE_POST_ERROR" }
local COMMODITY_RESULTS = { "COMMODITY_SEARCH_RESULTS_UPDATED" }
local ITEM_RESULTS = { "ITEM_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_ADDED" }

local sent = {}
local waiting = false
local confirm
local events, itemHooked
local quiet, quietItem, quietEvents
local gen = 0

local Post = {}
Market.Post = Post

local function Done(ok)
    if not waiting then return end
    waiting, confirm = false, nil
    gen = gen + 1
    if Post.onDone then Post.onDone(sent.key, sent.quantity, sent.price, ok, sent.itemID, sent.duration) end
end

local function TimedOut(postGen)
    if postGen == gen then Done(false) end
end

local function Wait()
    gen = gen + 1
    local postGen = gen
    C_Timer.After(C.POST_TIMEOUT, function() TimedOut(postGen) end)
end

local function WithoutPopups(call, ...)
    local ah = _G.AuctionHouseFrame
    for _, event in ipairs(POPUPS) do ah:UnregisterEvent(event) end
    local needsConfirm = call(...)
    for _, event in ipairs(POPUPS) do ah:RegisterEvent(event) end
    return needsConfirm
end

function Post.Confirm()
    local args = confirm
    if not args then return end
    confirm = nil
    local valid, count = Market.Bags.CanPost(args, args.bag, args.slot, args.quantity, args.location)
    if not valid or count ~= args.count or (args.guid and C_Item.GetItemGUID(args.location) ~= args.guid) then
        return Done(false)
    end
    if args.commodity then
        WithoutPopups(C_AuctionHouse.ConfirmPostCommodity, args.location, args.duration, args.quantity, args.price)
    else
        WithoutPopups(C_AuctionHouse.ConfirmPostItem, args.location, args.duration, args.quantity, args.bid, args.price)
    end
    if waiting then Wait() end
end

function Post.Asking()
    return confirm ~= nil
end

function Post.Drop()
    if confirm then Done(false) end
end

local function OnEvent(_, event, created, total)
    if not waiting then return end
    if event == "AUCTION_HOUSE_POST_ERROR" or event == "AUCTION_MULTISELL_FAILURE" then return Done(false) end
    if confirm then return end
    if event == "AUCTION_HOUSE_AUCTION_CREATED" then
        if sent.multisell then Wait() else Done(true) end
    elseif created >= total then
        Done(true)
    else
        Wait()
    end
end

local function ShowQuiet()
    local on = quiet ~= nil and quiet:IsShown()
    if on then
        for _, event in ipairs(quietEvents) do quiet:UnregisterEvent(event) end
    end
    if Post.onQuiet then Post.onQuiet(on and quiet or nil) end
end

local function BlizzardTookItem(frame)
    if frame ~= quiet or quiet:GetItem() == quietItem then return end
    if quiet:IsShown() then
        for _, event in ipairs(quietEvents) do quiet:RegisterEvent(event) end
    end
    quiet, quietItem = nil, nil
    ShowQuiet()
end

local function QuietBlizzardItem(entry)
    local ah = _G.AuctionHouseFrame
    local frame = entry.commodity and ah.CommoditiesSellFrame or ah.ItemSellFrame
    local held = frame:GetItem()
    if not (held and held:IsValid() and C_Item.GetItemID(held) == entry.itemID) then return end
    quiet, quietItem, quietEvents = frame, held, entry.commodity and COMMODITY_RESULTS or ITEM_RESULTS
    frame.QuantityInput:SetQuantity(1)
    ShowQuiet()
    if itemHooked then return end
    itemHooked = true
    for _, sell in ipairs({ ah.CommoditiesSellFrame, ah.ItemSellFrame }) do
        hooksecurefunc(sell, "SetItem", BlizzardTookItem)
        sell:HookScript("OnShow", ShowQuiet)
        sell:HookScript("OnHide", ShowQuiet)
    end
end

function Post.Ready()
    return not waiting and C_AuctionHouse.IsThrottledMessageSystemReady()
end

function Post.Waiting()
    return waiting
end

function Post.Deposit(entry, quantity, duration)
    local deposit
    if entry.commodity then
        deposit = C_AuctionHouse.CalculateCommodityDeposit(entry.itemID, duration, quantity)
    else
        local location = Market.Bags.Location(entry)
        deposit = location and C_AuctionHouse.CalculateItemDeposit(location, duration, quantity)
    end
    if deposit and not C_AuctionHouse.SupportsCopperValues() then
        deposit = math.ceil(deposit / C.SILVER) * C.SILVER
    end
    return deposit
end

function Post.Send(entry, quantity, price, duration, bid)
    if not Post.Ready() then return false end
    local location, bag, slot = Market.Bags.Location(entry, true)
    if not location or quantity <= 0 then return false end
    local valid, count = Market.Bags.CanPost(entry, bag, slot, quantity, location)
    if not valid then return false end
    local guid = C_Item.GetItemGUID and C_Item.GetItemGUID(location)
    if C_Item.GetItemGUID and not guid then return false end
    sent.key, sent.quantity, sent.price = entry.key, quantity, price
    sent.itemID, sent.duration = entry.itemID, duration
    sent.multisell = not entry.commodity and quantity > 1
    waiting = true
    local needsConfirm
    if entry.commodity then
        needsConfirm = WithoutPopups(C_AuctionHouse.PostCommodity, location, duration, quantity, price)
    else
        needsConfirm = WithoutPopups(C_AuctionHouse.PostItem, location, duration, quantity, bid, price)
    end
    if not waiting then return true end
    QuietBlizzardItem(entry)
    if needsConfirm then
        confirm = { commodity = entry.commodity, location = location, duration = duration, quantity = quantity,
            price = price, bid = bid, bag = bag, slot = slot, guid = guid, count = count,
            link = entry.link, itemID = entry.itemID }
        if Post.onAsk then Post.onAsk() end
    else
        Wait()
    end
    return true
end

function Post.Start()
    if not events then
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", OnEvent)
    end
    for _, event in ipairs(EVENTS) do events:RegisterEvent(event) end
end

function Post.Stop()
    if events then events:UnregisterAllEvents() end
    waiting, confirm = false, nil
    gen = gen + 1
end
