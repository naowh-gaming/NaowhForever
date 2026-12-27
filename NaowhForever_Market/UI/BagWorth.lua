-- BagWorth.lua: Bag Worth, a card on your bags, or a line and tooltip for NF Bags, with what they and, if you ask, your bank would fetch and their most valuable items, numbered on their slots.
local ns = _G.NaowhForever

local T = ns.THEME
local Market = ns.Market
local S = Market.Settings
local St = Market.Style
local C = Market.C
local Parts = ns.Shared.Parts
local Bags = ns.Shared.Bags
local Worth = Market.Worth
local Bank = Market.Bank

local CARD_W, PAD, HEAD_H, ROW_H, ICON, GAP, CARD_GAP = 260, 8, 20, 22, 18, 6, 4
local BADGE, BADGE_OUT, BADGE_LEVEL, BADGE_SIZE = 15, 3, 5, 10
local REFRESH_DELAY = 0.2
local OVERLAY = "NaowhForeverMarketWorth"
local ITEM_LOADED = "GET_ITEM_INFO_RECEIVED"
local TEXT_TITLE = ns.L("Most Valuable")
local TEXT_TOTAL = ns.L("Bags worth %s")
local TEXT_SCANNED = ns.L("At your scan %s ago, after the auction house's cut")
local TEXT_NO_SCAN = ns.L("At vendor prices: no auction house scan yet")
local TEXT_SELL = ns.L("Click to sell it")
local TEXT_COUNT = "%s |cff808080x%d|r"
local TEXT_BANK = ns.L("Bank as of %s")
local TEXT_BANK_UNSEEN = ns.L("Bank not seen yet: open it once")
local TEXT_RANK = "%d. %s"
local TEXT_BOTH = ns.L("Bags and bank")
local TEXT_BOTH_TOTAL = ns.L("Bags and bank worth %s")
local TEXT_NAME = ns.L("Bag Worth")
local TEXT_BAGS = ns.L("Bags")

local card, title, total, note, bank, both
local bankWorth, bankAt
local rows, badges = {}, {}
local dirty, pending, registered = true, false, false
local listeners = {}
local events, pointed

local function On()
    return Market.PanelsOn() and S.Get("bagWorth")
end

local function OnNFBags()
    return ns.Bags ~= nil and ns.Bags.On()
end

local function Read()
    if dirty then
        Worth.Read()
        bankWorth, bankAt = nil, nil
        if S.Get("bagWorthBank") then bankWorth, bankAt = Bank.Worth() end
        dirty = false
        if events and On() then
            if next(Worth.unloaded) then
                events:RegisterEvent(ITEM_LOADED)
            else
                events:UnregisterEvent(ITEM_LOADED)
            end
        end
    end
end

local function Host()
    if OnNFBags() then return end
    local eui = registered and _G.EUI_Bags
    if eui and eui:IsVisible() then return eui, true end
    local combined = ContainerFrameCombinedBags
    if combined and combined:IsShown() then return combined, true end
    local list = ContainerFrameContainer and ContainerFrameContainer.ContainerFrames
    for i = 1, list and #list or 0 do
        if list[i]:IsShown() and list[i]:GetID() == BACKPACK_CONTAINER then return list[i], false end
    end
end

local function RowEnter(row)
    row.hover:Show()
    GameTooltip:SetOwner(row, "ANCHOR_LEFT")
    GameTooltip_SuppressAutomaticCompareItem(GameTooltip)
    GameTooltip:SetBagItem(row.entry.bag, row.entry.slot)
    if Market.Dock.AtAuction() then
        local c = T.accentSoft
        GameTooltip:AddLine(TEXT_SELL, c.r, c.g, c.b)
    end
    GameTooltip:Show()
end

local function RowLeave(row)
    row.hover:Hide()
    GameTooltip:Hide()
end

local function RowClick(row)
    Market.Dock.Pick(ItemLocation:CreateFromBagAndSlot(row.entry.bag, row.entry.slot))
end

local function NewRow(i)
    local row = CreateFrame("Button", nil, card)
    row:SetHeight(ROW_H)
    row:SetPoint("TOPLEFT", PAD, -(PAD + HEAD_H + (i - 1) * ROW_H))
    row:SetPoint("RIGHT", -PAD, 0)
    row.hover = ns.Solid(row, "BACKGROUND", T.fg, St.PANEL_FILL)
    row.hover:SetAllPoints()
    row.hover:Hide()
    row.rank = CreateFrame("Frame", nil, row)
    row.rank:SetSize(BADGE, BADGE)
    row.rank:SetPoint("LEFT")
    row.rank.dot = row.rank:CreateTexture(nil, "ARTWORK")
    row.rank.dot:SetAllPoints()
    row.rank.dot:SetTexture(St.ROUND)
    row.rank.dot:SetVertexColor(St.GOLD_RGB.r, St.GOLD_RGB.g, St.GOLD_RGB.b)
    row.rank.text = ns.Font(row.rank, BADGE_SIZE, nil, St.BADGE_TEXT_RGB, true)
    row.rank.text:SetPoint("CENTER")
    row.icon = Parts.ItemIcon(row, ICON)
    row.icon:SetPoint("LEFT", row.rank, "RIGHT", GAP, 0)
    row.worth = ns.Font(row, St.TEXT_SIZE, nil, T.fg)
    row.worth:SetPoint("RIGHT")
    row.name = ns.Font(row, St.TEXT_SIZE, nil, T.fg)
    row.name:SetPoint("LEFT", row.icon, "RIGHT", GAP, 0)
    row.name:SetPoint("RIGHT", row.worth, "LEFT", -GAP, 0)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)
    row:SetScript("OnEnter", RowEnter)
    row:SetScript("OnLeave", RowLeave)
    row:SetScript("OnClick", RowClick)
    rows[i] = row
    return row
end

local function NewLine()
    local line = CreateFrame("Frame", nil, card)
    line:SetHeight(ROW_H)
    line:SetPoint("RIGHT", -PAD, 0)
    line.label = ns.Font(line, St.TEXT_SIZE, nil, T.muted)
    line.label:SetPoint("LEFT")
    line.worth = ns.Font(line, St.TEXT_SIZE, nil, T.fg)
    line.worth:SetPoint("RIGHT")
    return line
end

local function PlaceLine(line, index)
    line:SetPoint("TOPLEFT", PAD, -(PAD + HEAD_H + index * ROW_H))
    line:Show()
end

local function DrawBank(shown)
    if not S.Get("bagWorthBank") then
        if bank then
            bank:Hide()
            both:Hide()
        end
        return 0
    end
    if not bank then
        bank, both = NewLine(), NewLine()
        both.label:SetText(TEXT_BOTH)
    end
    PlaceLine(bank, shown)
    bank.label:SetText(bankAt and TEXT_BANK:format(ns.Shared.Ago(bankAt)) or TEXT_BANK_UNSEEN)
    bank.worth:SetText(bankAt and Parts.Coins(bankWorth) or "")
    both:SetShown(bankAt ~= nil)
    if not bankAt then return 1 end
    PlaceLine(both, shown + 1)
    both.worth:SetText(Parts.Coins(Worth.total + bankWorth))
    return 2
end

local function Build()
    card = CreateFrame("Frame", nil, UIParent)
    card:SetWidth(CARD_W)
    card.backdrop = Parts.Backdrop(card)
    ns.Border(card, St.BORDER_RGB)
    title = ns.Font(card, St.TEXT_SIZE, nil, T.fg, true)
    title:SetPoint("TOPLEFT", PAD, -PAD)
    title:SetText(TEXT_TITLE)
    total = ns.Font(card, St.TEXT_SIZE, nil, T.fg)
    total:SetPoint("TOPRIGHT", -PAD, -PAD)
    note = ns.Font(card, St.SMALL_SIZE, nil, T.muted)
    note:SetPoint("BOTTOMLEFT", PAD, PAD)
    note:SetPoint("RIGHT", -PAD, 0)
    note:SetJustifyH("LEFT")
end

local function Name(entry)
    local name = C_Item.GetItemNameByID(entry.itemID) or ""
    return entry.count > 1 and TEXT_COUNT:format(name, entry.count) or name
end

local function PaintRow(row, entry, i)
    row.entry = entry
    row.rank.text:SetText(i)
    row.icon.texture:SetTexture(entry.icon)
    local color = ITEM_QUALITY_COLORS[entry.quality] or T.fg
    row.name:SetTextColor(color.r, color.g, color.b)
    row.name:SetText(Name(entry))
    row.worth:SetText(Parts.Coins(entry.worth))
    row:Show()
end

local function Note()
    local at = ns.AuctionScanTime and ns.AuctionScanTime()
    local age = ns.AuctionAge
    return at and age and TEXT_SCANNED:format(age(GetServerTime() - at)) or TEXT_NO_SCAN
end

local function Text()
    Read()
    if bankWorth then return TEXT_BOTH_TOTAL:format(Parts.Coins(Worth.total + bankWorth)) end
    return TEXT_TOTAL:format(Parts.Coins(Worth.total))
end

local function TipSplit()
    local muted, fg = T.muted, T.fg
    GameTooltip:SetText(TEXT_NAME)
    GameTooltip:AddDoubleLine(TEXT_BAGS, Parts.Coins(Worth.total), muted.r, muted.g, muted.b, fg.r, fg.g, fg.b)
    if bankAt then
        GameTooltip:AddDoubleLine(TEXT_BANK:format(ns.Shared.Ago(bankAt)), Parts.Coins(bankWorth),
            muted.r, muted.g, muted.b, fg.r, fg.g, fg.b)
    else
        GameTooltip:AddLine(TEXT_BANK_UNSEEN, muted.r, muted.g, muted.b)
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(TEXT_TITLE)
end

local function Tip(owner, anchor, x)
    Read()
    GameTooltip:SetOwner(owner, anchor, x, 0)
    if S.Get("bagWorthBank") then TipSplit() else GameTooltip:SetText(TEXT_TITLE) end
    for i = 1, math.min(C.WORTH_TOP, #Worth.items) do
        local entry = Worth.items[i]
        local color = ITEM_QUALITY_COLORS[entry.quality] or T.fg
        GameTooltip:AddDoubleLine(TEXT_RANK:format(i, Name(entry)), Parts.Coins(entry.worth), color.r, color.g, color.b,
            T.fg.r, T.fg.g, T.fg.b)
    end
    GameTooltip:AddLine(Note(), T.muted.r, T.muted.g, T.muted.b)
    GameTooltip:Show()
end

local function Tell()
    for _, fn in ipairs(listeners) do fn() end
end

local function Draw()
    local host, above = Host()
    if not (On() and host) then
        if card then card:Hide() end
        return
    end
    if not card then Build() end
    Read()
    local shown = math.min(C.WORTH_TOP, #Worth.items)
    for i = 1, shown do PaintRow(rows[i] or NewRow(i), Worth.items[i], i) end
    for i = shown + 1, #rows do rows[i]:Hide() end
    total:SetText(TEXT_TOTAL:format(Parts.Coins(Worth.total)))
    note:SetText(Note())
    local lines = shown + DrawBank(shown)
    card:SetHeight(PAD + HEAD_H + lines * ROW_H + GAP + St.SMALL_SIZE + PAD)
    card:SetParent(host)
    card:SetFrameStrata(host:GetFrameStrata())
    card:ClearAllPoints()
    if above then
        card:SetPoint("BOTTOMRIGHT", host, "TOPRIGHT", 0, CARD_GAP)
    else
        card:SetPoint("TOPRIGHT", host, "TOPLEFT", -CARD_GAP, 0)
    end
    card.backdrop:Paint(1)
    card:Show()
end

local function Badge(button)
    local badge = CreateFrame("Frame", nil, button)
    badge:SetSize(BADGE, BADGE)
    badge:SetPoint("TOPLEFT", -BADGE_OUT, BADGE_OUT)
    badge:SetFrameLevel(button:GetFrameLevel() + BADGE_LEVEL)
    badge.dot = badge:CreateTexture(nil, "ARTWORK")
    badge.dot:SetAllPoints()
    badge.dot:SetTexture(St.ROUND)
    badge.dot:SetVertexColor(St.GOLD_RGB.r, St.GOLD_RGB.g, St.GOLD_RGB.b)
    badge.text = ns.Font(badge, BADGE_SIZE, nil, St.BADGE_TEXT_RGB, true)
    badge.text:SetPoint("CENTER")
    badges[button] = badge
    return badge
end

local function Leads(button, itemID, bag, slot, fronts)
    return Worth.First(itemID, bag, slot) or (fronts and fronts(button, Worth.Slot(itemID)))
end

local function Mark(button, itemID, bag, slot, fronts)
    local rank = On() and (pointed or not OnNFBags()) and itemID and Leads(button, itemID, bag, slot, fronts)
        and Worth.Rank(itemID)
    local badge = badges[button]
    if not rank then
        if badge then badge:Hide() end
        return
    end
    badge = badge or Badge(button)
    badge.text:SetText(rank)
    badge:Show()
end

local function MarkGame(frame)
    Read()
    for _, button in frame:EnumerateValidItems() do
        local bag, slot = button:GetBagID(), button:GetID()
        Mark(button, C_Container.GetContainerItemID(bag, slot), bag, slot, frame.Fronts)
    end
end

local function Point(owner, anchor, x)
    Tip(owner, anchor, x)
    if pointed then return end
    pointed = true
    Bags.RepaintGame(MarkGame)
end

local function Leave()
    if not pointed then return end
    pointed = false
    GameTooltip:Hide()
    Bags.RepaintGame(MarkGame)
end

local function Ran()
    pending = false
    if dirty and On() then
        Read()
        Bags.RepaintGame(MarkGame)
        if registered then Bags.RefreshEllesmere() end
    end
    Draw()
    Tell()
end

local function Soon()
    if pending then return end
    pending = true
    C_Timer.After(REFRESH_DELAY, Ran)
end

local function GameBag(frame)
    if not On() then return end
    MarkGame(frame)
    Soon()
end

local function EllesmereSlot(button, data)
    Read()
    local info = data.info
    Mark(button, info and info.itemID, data.bag, data.slot)
    Soon()
end

local function Changed()
    dirty = true
    Soon()
end

local function OnEvent(_, event, itemID)
    if event ~= ITEM_LOADED or Worth.Loaded(itemID) then Changed() end
end

local function Apply()
    local on = On()
    if on and not events then
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", OnEvent)
        Bags.OnGameUpdate(GameBag)
    end
    if events then
        if on then events:RegisterEvent("BAG_UPDATE_DELAYED") else events:UnregisterAllEvents() end
    end
    local bags = Bags.Ellesmere()
    if bags and on ~= registered then
        registered = on
        if on then
            bags.RegisterItemOverlayIcon(OVERLAY, EllesmereSlot)
        else
            bags.UnregisterItemOverlayIcon(OVERLAY)
        end
    end
    if not on then
        for _, badge in pairs(badges) do badge:Hide() end
    end
    dirty = true
    if events then Bags.RepaintGame(MarkGame) end
    Draw()
    Tell()
end

Market.BagWorth = { Changed = Changed, On = On, Text = Text, Point = Point, Leave = Leave,
    OnChange = function(fn) listeners[#listeners + 1] = fn end }
Bank.onChange = Changed

S.OnChange(function(key)
    if key == "enabled" or key == "bagWorth" or key == "bagWorthBank" then Apply() end
end)
ns.OnApply(Apply)
