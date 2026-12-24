-- Guard.lua: a locked item isn't sold, traded, mailed, auctioned, disenchanted or deleted by a click (Bags.Guard).
local ns = _G.NaowhForever

local B = ns.Bags
local Lock, Mover = B.Lock, B.Mover

local DISENCHANT = 13262
local POOR = Enum.ItemQuality.Poor
local OPENED = { MERCHANT_SHOW = "vendor", TRADE_SHOW = "trade", MAIL_SHOW = "mail", AUCTION_HOUSE_SHOW = "auction" }
local CLOSED = { MERCHANT_CLOSED = "vendor", TRADE_CLOSED = "trade", MAIL_CLOSED = "mail", AUCTION_HOUSE_CLOSED = "auction" }
local PAD_DIALOGS = { "DELETE_ITEM", "DELETE_QUEST_ITEM", "DELETE_GOOD_ITEM_GAMEPAD", "DELETE_GOOD_QUEST_ITEM_GAMEPAD" }
local TEXT_LOCKED = ns.L("%s is locked. Ctrl-right-click it in your bags to unlock it.")
local TEXT_SELL = ns.L("Sell your junk, except the items you locked?")
local TEXT_COVER = ns.L("Sell Junk")
local TEXT_COVER_TIP = ns.L("Sells your grey items, except the ones you locked.")

local FRAMES = { vendor = "MerchantFrame", trade = "TradeFrame", mail = "MailFrame", auction = "AuctionHouseFrame" }
local at = {}
local events, cover, ignored, mode, active

local Guard = {}
B.Guard = Guard

function Guard.Mode()
    return mode
end

function Guard.Say(item)
    ns.Print(TEXT_LOCKED:format(item))
end

local function Grey(f)
    return f.quality == POOR
end

local function SellRest()
    local bags = {}
    for _, bag in ipairs(B.Window.Bags()) do
        if not ns.Shared.Bags.KeepsJunk(bag) then bags[#bags + 1] = bag end
    end
    Mover.Run("vendor", bags, Grey)
end

local function Cover()
    local on = at.vendor == true and ns.LockedJunk()
    if on and not cover then
        cover = CreateFrame("Button", nil, MerchantSellAllJunkButton)
        cover:SetAllPoints()
        cover:SetScript("OnClick", function() ns.Confirm(TEXT_SELL, SellRest) end)
        ns.Tooltip(cover, TEXT_COVER, TEXT_COVER_TIP)
    end
    if not cover then return end
    cover:SetShown(on)
    if on == (ignored == true) or (on and not InputUtil.IsGamepadUIEnabled()) then return end
    if InCombatLockdown() then
        events:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    ignored = on
    if on then
        SmartNavigation_MarkFrameIgnored(MerchantSellAllJunkButton, true)
    else
        SmartNavigation_ClearIgnoreStatus(MerchantSellAllJunkButton)
    end
end

local function Update()
    local now = next(at) and "use" or nil
    if active and SpellIsTargeting() and C_Spell.IsCurrentSpell(DISENCHANT) then now = "all" end
    if now == mode then return end
    mode = now
    B.Grid.Guard()
end

local function HidePadDialogs()
    for _, which in ipairs(PAD_DIALOGS) do StaticPopup_Hide(which) end
end

local function KeepFromDelete(name, guid)
    local id = guid and C_Item.GetItemIDByGUID(guid) or select(2, GetCursorInfo())
    if not Lock.Is(id) then return end
    ClearCursor()
    if InputUtil.IsGamepadUIEnabled() then C_Timer.After(0, HidePadDialogs) end
    Guard.Say(name)
end

local function OnEvent(_, event, ...)
    if event == "PLAYER_REGEN_ENABLED" then
        events:UnregisterEvent(event)
        return Cover()
    end
    if event == "DELETE_ITEM_CONFIRM" then
        local name, _, _, _, guid = ...
        return KeepFromDelete(name, guid)
    end
    if OPENED[event] then at[OPENED[event]] = true end
    if CLOSED[event] then
        at[CLOSED[event]] = nil
        Mover.Cancel(CLOSED[event])
    end
    if event == "MERCHANT_SHOW" or event == "MERCHANT_CLOSED" or event == "BAG_UPDATE_DELAYED" then Cover() end
    Update()
end

function Guard.Apply(on)
    active = on
    if on then
        if not events then
            events = CreateFrame("Frame")
            events:SetScript("OnEvent", OnEvent)
            Lock.OnChange(function()
                if not active then return end
                Cover()
                B.Grid.Guard()
            end)
        end
        for event in pairs(OPENED) do events:RegisterEvent(event) end
        for event in pairs(CLOSED) do events:RegisterEvent(event) end
        events:RegisterEvent("CURRENT_SPELL_CAST_CHANGED")
        events:RegisterEvent("DELETE_ITEM_CONFIRM")
        events:RegisterEvent("BAG_UPDATE_DELAYED")
        for key, name in pairs(FRAMES) do
            local frame = _G[name]
            local shown = frame and frame:IsShown()
            at[key] = ((issecretvalue and issecretvalue(shown)) or shown) and true or nil
        end
        Cover()
        Update()
    elseif events then
        events:UnregisterAllEvents()
        wipe(at)
        Cover()
        Update()
    end
end
