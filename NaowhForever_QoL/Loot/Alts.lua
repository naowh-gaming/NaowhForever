-- Alts.lua: your characters per realm and faction, kept for the mail features and Alt Item Counts.
local ns = _G.NaowhForever

local S = ns.QoLSettings
local Inventory = ns.Shared.Inventory

local MAIL_ATTACHMENTS = 16
local MAX_TOOLTIP_ROWS = 8
local SECONDS_PER_DAY = ns.QoLConstants.SECONDS_PER_DAY
local MAIL_SCAN_DELAY = 1
local AUCTION_DELAY = 2
local AUCTION_LASTS = 48 * 3600
local OWNED_SORT = { { sortOrder = Enum.AuctionHouseSortOrder.Price, reverseSort = false } }
local FIRST_WORN, LAST_WORN = INVSLOT_FIRST_EQUIPPED or 1, INVSLOT_LAST_EQUIPPED or 19
local REALM_JOIN = "-"
local GUILD_NAME = "^[^-]+"
local GREY_CODE = "|cff808080"
local WHITE = ns.QoLConstants.WHITE_RGB
local PLACE_RGB = { r = 0.8, g = 0.8, b = 0.8 }
local LIST_JOIN, INDENT = ", ", "  "
local TEXT_BAGS, TEXT_BANK, TEXT_MAIL = ns.L(" bags"), ns.L(" bank"), ns.L(" mail")
local TEXT_WORN, TEXT_AUCTIONS, TEXT_GUILD = ns.L(" worn"), ns.L(" at auction"), ns.L(" guild bank")
local TEXT_OWNED = ns.L("Total owned")
local TEXT_FORGET_TITLE = ns.L("Forget a character")
local TEXT_NONE = ns.L("No characters recorded yet.")
local TEXT_FORGET = ns.L("Forget %s on %s? It comes back the next time you log in on it with a Mail & Alts option on.")
local APPLY_KEYS = { enabled = true, altCounts = true, mailAlts = true, mailExpiry = true, taskList = true,
    mailGroups = true, lootFeed = true, lootFeedBank = true, watchList = true }
local READER = "alts"
local BAGS_AND_BANK, BANK_ONLY = { bags = true, bank = true }, { bank = true }
local COUNT_EVENTS = { "PLAYER_EQUIPMENT_CHANGED", "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED",
    "AUCTION_HOUSE_AUCTION_CREATED", "AUCTION_CANCELED", "OWNED_AUCTIONS_UPDATED",
    "AUCTION_HOUSE_THROTTLED_SYSTEM_READY" }

local realmKey, me, mailPending
local auctionsAsk, auctionsWanted = 0, false

local function CountsOn()
    return S.Get("enabled") and S.Get("altCounts")
end

local function RosterOn()
    return S.Get("enabled") and (S.Get("altCounts") or S.Get("mailAlts") or S.Get("mailExpiry") or S.Get("taskList")
        or S.Get("mailGroups"))
end

local function BankOn()
    return S.Get("enabled") and (S.Get("altCounts") or S.Get("lootFeed") and S.Get("lootFeedBank") or S.Get("watchList"))
end

function ns.AltRealm()
    local account = ns.AccountSettings()
    account.alts = account.alts or {}
    realmKey = realmKey or ns.RealmName() .. REALM_JOIN .. (UnitFactionGroup("player") or "")
    account.alts[realmKey] = account.alts[realmKey] or {}
    return account.alts[realmKey], realmKey
end

function ns.AltName()
    me = me or (GetUnitName("player", true)):match("^[^-]+")
    return me
end

local function Me()
    local realm = ns.AltRealm()
    local name = ns.AltName()
    local first = UnitName("player")
    local old = first ~= name and realm[first]
    if not realm[name] and old and old.class == select(2, UnitClass("player")) then
        realm[name], realm[first] = old, nil
    end
    realm[name] = realm[name] or {}
    realm[name].full = true
    realm[name].other = nil
    return realm[name]
end

function ns.ClassColoredName(name, class)
    local color = class and C_ClassColor.GetClassColor(class)
    return color and color:WrapTextInColorCode(name) or name
end

local function AskForget(all, realm, chars, name)
    ns.Confirm(TEXT_FORGET:format(name, realm), function()
        chars[name] = nil
        if not next(chars) then all[realm] = nil end
        Inventory.Forget(realm, name)
        if ns.ForgetAltProfessions then ns.ForgetAltProfessions(realm, name) end
        ns.Characters.Forget(realm, name)
    end)
end

local function FillForgetMenu(root, all)
    root:CreateTitle(TEXT_FORGET_TITLE)
    local any = false
    for realm, chars in pairs(all) do
        for name, c in pairs(chars) do
            any = true
            root:CreateButton(ns.ClassColoredName(name, c.class) .. INDENT .. GREY_CODE .. realm .. "|r", function()
                AskForget(all, realm, chars, name)
            end)
        end
    end
    if not any then root:CreateTitle(TEXT_NONE, WHITE_FONT_COLOR) end
end

function ns.OpenForgetAltMenu(owner)
    local all = ns.AccountSettings().alts or {}
    ns.ContextMenu(owner, function(_, root) FillForgetMenu(root, all) end)
end

local function UpdateRoster()
    local c = Me()
    c.class = select(2, UnitClass("player"))
    c.level = UnitLevel("player")
    c.money = GetMoney()
end

function ns.BankCount(itemID)
    return Inventory.Count(Inventory.Mine(), "bank", itemID)
end

function ns.AltItems(name)
    local rec = Inventory.Find(name)
    if not rec then return end
    return rec.counts.bags, rec.counts.bank, rec.counts.mail
end

local function CountAttachments(items, letter)
    for a = 1, MAIL_ATTACHMENTS do
        local _, itemID, _, count = GetInboxItem(letter, a)
        if itemID then items[itemID] = (items[itemID] or 0) + (count or 1) end
    end
end

local function ScanMail()
    mailPending = nil
    if not RosterOn() then return end
    local shown, total = GetInboxNumItems()
    local items, soonest, waiting, now = {}, nil, 0, time()
    for i = 1, shown do
        local _, _, _, _, money, _, daysLeft, itemCount, wasRead = GetInboxHeaderInfo(i)
        if daysLeft then
            local expires = now + math.floor(daysLeft * SECONDS_PER_DAY)
            if not soonest or expires < soonest then soonest = expires end
        end
        if itemCount and itemCount > 0 then CountAttachments(items, i) end
        if not wasRead or (money or 0) > 0 or (itemCount or 0) > 0 then waiting = waiting + 1 end
    end
    local c = Me()
    c.mailCount, c.mailWaiting, c.mailExpires = total or shown, waiting, soonest
    Inventory.Put("mail", items)
    if ns.TaskListRefresh then ns.TaskListRefresh() end
end

local function ScanWorn()
    local items = {}
    for slot = FIRST_WORN, LAST_WORN do
        local itemID = GetInventoryItemID("player", slot)
        if itemID then items[itemID] = (items[itemID] or 0) + 1 end
    end
    Inventory.Put("worn", items)
end

local function ScanAuctions()
    local rec = Inventory.Mine()
    if not rec then return end
    local items, ends, now = {}, {}, time()
    for i = 1, C_AuctionHouse.GetNumOwnedAuctions() do
        local info = C_AuctionHouse.GetOwnedAuctionInfo(i)
        if info and info.status == Enum.AuctionStatus.Active then
            local itemID = info.itemKey.itemID
            items[itemID] = (items[itemID] or 0) + info.quantity
            ends[itemID] = math.max(ends[itemID] or 0, now + (info.timeLeftSeconds or AUCTION_LASTS))
        end
    end
    rec.auctionEnds = ends
    Inventory.Put("auctions", items)
end

local function AskAuctions()
    if not (auctionsWanted and C_AuctionHouse.IsThrottledMessageSystemReady()) then return end
    auctionsWanted = false
    C_AuctionHouse.QueryOwnedAuctions(OWNED_SORT)
end

local function ForgetAsk()
    auctionsAsk, auctionsWanted = auctionsAsk + 1, false
end

local function AskAuctionsLater()
    ForgetAsk()
    local ask = auctionsAsk
    C_Timer.After(AUCTION_DELAY, function()
        if ask ~= auctionsAsk then return end
        auctionsWanted = true
        AskAuctions()
    end)
end

local function OnCountEvent(_, event)
    if event == "PLAYER_EQUIPMENT_CHANGED" then
        ScanWorn()
    elseif event == "OWNED_AUCTIONS_UPDATED" then
        ForgetAsk()
        ScanAuctions()
    elseif event == "AUCTION_HOUSE_THROTTLED_SYSTEM_READY" then
        AskAuctions()
    elseif event == "AUCTION_HOUSE_CLOSED" then
        ForgetAsk()
    else
        AskAuctionsLater()
    end
end

local function OnEvent(_, event, arg)
    if event == "MAIL_INBOX_UPDATE" then
        if not mailPending then
            mailPending = true
            C_Timer.After(MAIL_SCAN_DELAY, ScanMail)
        end
    elseif event == "PLAYER_LEVEL_UP" then
        Me().level = arg
    else
        UpdateRoster()
    end
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", OnEvent)
local countEvents = CreateFrame("Frame")
countEvents:SetScript("OnEvent", OnCountEvent)

local function Apply()
    events:UnregisterAllEvents()
    if RosterOn() then
        UpdateRoster()
        events:RegisterEvent("PLAYER_MONEY")
        events:RegisterEvent("PLAYER_LEVEL_UP")
        events:RegisterEvent("MAIL_INBOX_UPDATE")
    end
    countEvents:UnregisterAllEvents()
    ForgetAsk()
    if CountsOn() then
        for _, name in ipairs(COUNT_EVENTS) do countEvents:RegisterEvent(name) end
        ScanWorn()
    end
    Inventory.Want(READER, CountsOn() and BAGS_AND_BANK or BankOn() and BANK_ONLY or nil)
end

local function OnStore(place)
    if place ~= "mail" and RosterOn() then Me() end
end

local function OnSettingChanged(key)
    if APPLY_KEYS[key] then Apply() end
end

hooksecurefunc(S, "Set", OnSettingChanged)
Inventory.OnChange(OnStore)
ns.OnApply(Apply)

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", Apply)

local function ByLevelThenName(a, b)
    if a.level ~= b.level then return a.level > b.level end
    return a.name < b.name
end

function ns.AltList()
    local list, mine = {}, ns.AltName()
    for name, c in pairs(ns.AltRealm()) do
        if name ~= mine then
            list[#list + 1] = { name = name, class = c.class, level = c.level or 0, money = c.money or 0,
                full = c.full == true, other = c.other == true }
        end
    end
    table.sort(list, ByLevelThenName)
    return list
end

local rows, rowPool, guilds = {}, {}, {}

local function Listed(text, count, place)
    if count == 0 then return text end
    return (text and text .. LIST_JOIN or "") .. count .. place
end

local function Auctions(rec, id)
    local ends = rec.auctionEnds and rec.auctionEnds[id]
    return ends and ends > time() and Inventory.Count(rec, "auctions", id) or 0
end

local function Where(rec, id)
    local bags, bank = Inventory.Count(rec, "bags", id), Inventory.Count(rec, "bank", id)
    local mail, worn, auctions = Inventory.Count(rec, "mail", id), Inventory.Count(rec, "worn", id), Auctions(rec, id)
    local text = Listed(nil, bags, TEXT_BAGS)
    text = Listed(text, bank, TEXT_BANK)
    text = Listed(text, mail, TEXT_MAIL)
    text = Listed(text, worn, TEXT_WORN)
    text = Listed(text, auctions, TEXT_AUCTIONS)
    return bags + bank + mail + worn + auctions, text, bank + mail + auctions > 0
end

local function MostFirst(a, b)
    return a.count > b.count
end

local function AddRow(name, class, count, text)
    local n = #rows + 1
    local r = rowPool[n] or {}
    rowPool[n], rows[n] = r, r
    r.name, r.class, r.count, r.text = name, class, count, text
end

local function Gather(id)
    local mine, total, elsewhere = ns.AltName(), 0, false
    wipe(rows)
    wipe(guilds)
    for _, rec in pairs(Inventory.Chars()) do
        local count, text, away = 0, nil, nil
        if Inventory.SameRealm(rec) then
            count, text, away = Where(rec, id)
            if rec.guild then guilds[rec.guild] = true end
        end
        if count > 0 then
            total = total + count
            if rec.name ~= mine or away then elsewhere = true end
            AddRow(rec.name, rec.class, count, text)
        end
    end
    for key in pairs(guilds) do
        local count = Inventory.GuildCount(key, id)
        if count > 0 then
            elsewhere = true
            AddRow(key:match(GUILD_NAME), nil, count, count .. TEXT_GUILD)
        end
    end
    return total, elsewhere
end

local function OnItemTooltip(tooltip, data)
    if not CountsOn() then return end
    local id = data and data.id
    if not id or (issecretvalue and issecretvalue(id)) then return end
    local total, elsewhere = Gather(id)
    if not elsewhere then return end
    table.sort(rows, MostFirst)
    tooltip:AddDoubleLine(TEXT_OWNED, total, WHITE.r, WHITE.g, WHITE.b, WHITE.r, WHITE.g, WHITE.b)
    for i = 1, math.min(#rows, MAX_TOOLTIP_ROWS) do
        local r = rows[i]
        tooltip:AddDoubleLine(INDENT .. ns.ClassColoredName(r.name, r.class), r.text, WHITE.r, WHITE.g, WHITE.b,
            PLACE_RGB.r, PLACE_RGB.g, PLACE_RGB.b)
    end
end

TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, OnItemTooltip)
