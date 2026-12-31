-- AuctionHouse.lua: whether the auction house is open, the edge its side panels sit beside, searching it for an item, and Shift- or Ctrl-click on an item.
local ns = _G.NaowhForever

local P = ns.Professions
local S = P.Settings
local ItemName = P.Recipes.ItemName

local TEXT_BUY_TAB = ns.L("Click Blizzard's Buy tab to see what the search found.")
local TEXT_BACK = ns.L("Press Back in Blizzard's window to see what the search found.")
local TEXT_CATEGORY = ns.L("Pick another category in Blizzard's window to see what the search found.")
local FILTER = Enum.AuctionHouseFilter
local ALL_QUALITIES = { FILTER.PoorQuality, FILTER.CommonQuality, FILTER.UncommonQuality, FILTER.RareQuality,
    FILTER.EpicQuality, FILTER.LegendaryQuality }

local edge, pending, events
local sides = {}

local function PointEdge()
    local window = ns.MarketAuctionWindow and ns.MarketAuctionWindow() or _G.AuctionHouseFrame
    edge:ClearAllPoints()
    edge:SetPoint("TOPLEFT", window, "TOPRIGHT")
end

local function Edge(panel)
    if not edge then
        edge = CreateFrame("Frame", nil, UIParent)
        edge:SetSize(1, 1)
    end
    PointEdge()
    if panel then sides[panel] = true end
    return edge
end

function ns.AuctionWindowChanged()
    if edge then PointEdge() end
end

function ns.AuctionSideRight()
    local right
    for panel in pairs(sides) do
        local _, relativeTo = panel:GetPoint()
        if panel:IsShown() and relativeTo == edge then
            local x = panel:GetRight() * panel:GetEffectiveScale()
            if not right or x > right then right = x end
        end
    end
    return right
end

local function AuctionHouseOpen()
    return ns.AuctionHouseShown() and _G.AuctionHouseFrame.SearchBar ~= nil
end

local function Send(name)
    local ah = _G.AuctionHouseFrame
    C_AuctionHouse.SendBrowseQuery({ searchString = name, filters = ALL_QUALITIES,
        sorts = ah:GetSortsForContext(ah:GetBrowseSearchContext()) })
    local market = ns.Market
    if market and market.On() then market.Searches.Note({ text = name }) end
    local mode, modes = ah:GetDisplayMode(), AuctionHouseFrameDisplayMode
    if mode == modes.Buy or ah:GetAlpha() == 0 then return end
    if ah:GetCategoriesList():IsWoWTokenCategorySelected() then return ns.Print(TEXT_CATEGORY) end
    ns.Print((mode == modes.ItemBuy or mode == modes.CommoditiesBuy) and TEXT_BACK or TEXT_BUY_TAB)
end

local function OnEvent(_, event)
    local ready = event == "AUCTION_HOUSE_THROTTLED_SYSTEM_READY"
    if ready and not C_AuctionHouse.IsThrottledMessageSystemReady() then return end
    events:UnregisterAllEvents()
    if ready and AuctionHouseOpen() then Send(pending) end
end

local function SearchAuctionHouse(name)
    if not (name and AuctionHouseOpen()) then return end
    if events then events:UnregisterAllEvents() end
    if C_AuctionHouse.IsThrottledMessageSystemReady() then return Send(name) end
    pending = name
    if not events then
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", OnEvent)
    end
    events:RegisterEvent("AUCTION_HOUSE_THROTTLED_SYSTEM_READY")
    events:RegisterEvent("AUCTION_HOUSE_CLOSED")
end

local function TypingInChat()
    local box = ChatFrameUtil.GetActiveWindow()
    return box ~= nil and box:HasFocus()
end

local function ModifiedClick(itemID, link)
    if IsModifiedClick("CHATLINK") and S.Get("ahShiftClick") and AuctionHouseOpen() and not TypingInChat() then
        local name = ItemName(itemID)
        if name then return SearchAuctionHouse(name) end
    end
    HandleModifiedItemClick(link)
end

P.AH = {
    Open = AuctionHouseOpen,
    Edge = Edge,
    Search = SearchAuctionHouse,
    ModifiedClick = ModifiedClick,
}
