-- OpenContainers.lua: Open Containers, the clams, crates and coin purses in your bags opened for you, one at a time and only while you are doing nothing else.
local ns = _G.NaowhForever

local GetContainerItemInfo = C_Container.GetContainerItemInfo
local GetContainerNumSlots = C_Container.GetContainerNumSlots
local GetContainerNumFreeSlots = C_Container.GetContainerNumFreeSlots
local GetItemCount = C_Item.GetItemCount
local IsInteracting = C_PlayerInteractionManager.IsInteractingWithNpcOfType

local S = ns.QoLSettings

local PAGE = "QoL/Loot & Items"
local ORDER = 14
local KEYS = { enabled = true, openContainers = true, openContainersFree = true }
local LAST_BAG = NUM_BAG_SLOTS
local SETTLE, GIVE_UP = 0.5, 2
local MAX_TRIES = 2
local CLASS_INDEX = 6
local FREE_RANGE = { 1, 20, 1 }
local EVENTS = { "BAG_UPDATE_DELAYED", "PLAYER_REGEN_ENABLED", "LOOT_OPENED" }
local WAKES = { "LOOT_CLOSED", "PLAYER_INTERACTION_MANAGER_FRAME_HIDE", "TRADE_CLOSED", "CURSOR_CHANGED", "UPDATE_STEALTH",
    "PLAYER_ALIVE", "PLAYER_UNGHOST", "PLAYER_CONTROL_GAINED" }
local CAST_WAKES = { "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_CHANNEL_STOP" }
local WINDOWS = { "MerchantFrame", "MailFrame", "TradeFrame", "AuctionHouseFrame", "BankFrame", "GuildBankFrame" }
local With = Enum.PlayerInteractionType
local TALKS = { With.Merchant, With.MailInfo, With.TradePartner, With.Auctioneer, With.Banker, With.CharacterBanker,
    With.AccountBanker, With.GuildBanker, With.Gossip, With.QuestGiver, With.Trainer, With.TaxiNode }

local events, timer, waiting, opening, openedAt, before
local tries = {}

local function On()
    return S.Get("enabled") and S.Get("openContainers")
end

local function AtWindow()
    for _, name in ipairs(WINDOWS) do
        local window = _G[name]
        if window and window:IsShown() then return true end
    end
    for _, kind in ipairs(TALKS) do
        if IsInteracting(kind) then return true end
    end
    return false
end

local function Busy()
    return UnitIsDeadOrGhost("player") or UnitOnTaxi("player") or IsStealthed()
        or GetCursorInfo() ~= nil or SpellIsTargeting() or GetNumLootItems() > 0
        or UnitCastingInfo("player") or UnitChannelInfo("player") or AtWindow()
end

local function Wait(on)
    if waiting == on then return end
    waiting = on
    for _, name in ipairs(WAKES) do
        if on then events:RegisterEvent(name) else events:UnregisterEvent(name) end
    end
    for _, name in ipairs(CAST_WAKES) do
        if on then events:RegisterUnitEvent(name, "player") else events:UnregisterEvent(name) end
    end
end

local function Free()
    local free = 0
    for bag = BACKPACK_CONTAINER, LAST_BAG do
        local slots, family = GetContainerNumFreeSlots(bag)
        if family == 0 then free = free + slots end
    end
    return free
end

local function StillLocked(bag, slot)
    local data = C_TooltipInfo.GetBagItem(bag, slot)
    for _, line in ipairs(data and data.lines or {}) do
        if line.leftText == LOCKED then return true end
    end
    return false
end

local function Opens(bag, slot)
    local info = GetContainerItemInfo(bag, slot)
    if not (info and info.hasLoot) or info.isLocked then return nil end
    local id = info.itemID
    if (tries[id] or 0) >= MAX_TRIES or ns.ItemLocked(id) or ns.ScrapMarker.IsScrap(id) then return nil end
    local quest, classID = C_Container.GetContainerItemQuestInfo(bag, slot), select(CLASS_INDEX, C_Item.GetItemInfoInstant(id))
    if ns.Shared.Bags.IsQuest(quest, classID) or StillLocked(bag, slot) then return nil end
    return id
end

local function Next()
    for bag = BACKPACK_CONTAINER, LAST_BAG do
        for slot = 1, GetContainerNumSlots(bag) do
            local id = Opens(bag, slot)
            if id then return bag, slot, id end
        end
    end
end

local Open

local function Soon(delay)
    if timer then timer:Cancel() end
    timer = C_Timer.NewTimer(delay, Open)
end

function Open()
    timer = nil
    if InCombatLockdown() or Busy() then return Wait(true) end
    Wait(false)
    if opening and GetItemCount(opening) ~= before then tries[opening] = nil end
    opening = nil
    if Free() < S.Get("openContainersFree") then return end
    local bag, slot, id = Next()
    if not id then return end
    opening, openedAt, before = id, GetTime(), GetItemCount(id)
    tries[id] = (tries[id] or 0) + 1
    C_Container.UseContainerItem(bag, slot)
    Soon(GIVE_UP)
end

local function TakeAll()
    for i = GetNumLootItems(), 1, -1 do LootSlot(i) end
end

local function OnEvent(_, event, autoLoot, isFromItem)
    if event == "LOOT_OPENED" then
        if opening and GetTime() - openedAt < GIVE_UP and isFromItem and not autoLoot then TakeAll() end
        return
    end
    if opening and GetItemCount(opening) < before then tries[opening], opening = nil, nil end
    if not InCombatLockdown() then Soon(SETTLE) end
end

local function Apply()
    if timer then timer:Cancel() end
    timer, opening = nil, nil
    wipe(tries)
    if events then
        Wait(false)
        events:UnregisterAllEvents()
    end
    if not On() then return end
    if not events then
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", OnEvent)
    end
    for _, name in ipairs(EVENTS) do events:RegisterEvent(name) end
    Soon(SETTLE)
end

local function OnSettingChanged(key)
    if KEYS[key] then Apply() end
end

hooksecurefunc(S, "Set", OnSettingChanged)
ns.OnApply(Apply)

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", Apply)

ns.Shared.Settings.Page(PAGE, S):Card({
    id = "containers", name = "Containers", order = ORDER, into = "lootTrade",
    rows = {
        { key = "openContainers", label = "Open Containers", toggle = true,
          help = "Opens the clams, crates and coin purses in your bags for you, once you are out of combat." },
        { key = "openContainersFree", label = "Free Slots Needed", slider = FREE_RANGE, needs = "openContainers",
          help = "Leaves containers closed while you have fewer free bag slots than this." },
    },
})
