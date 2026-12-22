-- FarmShare.lua: the herbs and veins you gather, told to your party, and those they gathered in the last hour (Market.FarmShare).
local ns = _G.NaowhForever

local Market = ns.Market
local S = Market.Settings
local Runs, Respawn = Market.Runs, Market.Respawn

local PREFIX = "NaowhFarm"
local CHANNEL = "PARTY"
local GATHER = "1 G %s %d %d %d %d %d"
local GATHER_PATTERN = "^1 G (Player%-%d+%-%x+) (%d+) (%d+) (%d+) (%d+) (%d+)$"
local COORD_SCALE = 10000
local CLOCK_SLACK = 5
local QUEUE_MAX = 10
local GATHERS_MAX = 200
local EVENTS = { "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD" }
local PARTY_EVENTS = { "CHAT_MSG_ADDON", "PLAYER_REGEN_ENABLED" }

local frame
local queue, gathers = {}, {}

local Share = {}
Market.FarmShare = Share

local function On()
    return Market.On() and S.Get("farmShare")
end

local function InParty()
    return IsInGroup(LE_PARTY_CATEGORY_HOME) and not IsInRaid(LE_PARTY_CATEGORY_HOME)
end

function Share.List()
    return gathers
end

local function Flush()
    while queue[1] do
        if InCombatLockdown() or C_ChatInfo.InChatMessagingLockdown() then return end
        local result = C_ChatInfo.SendAddonMessage(PREFIX, queue[1], CHANNEL)
        if result ~= nil and result ~= Enum.SendAddonMessageResult.Success then return end
        table.remove(queue, 1)
    end
end

function Runs.onNode(id, map, x, y)
    if not On() or not InParty() then return end
    if #queue == QUEUE_MAX then table.remove(queue, 1) end
    queue[#queue + 1] = GATHER:format(UnitGUID("player"), map, id, x * COORD_SCALE, y * COORD_SCALE, GetServerTime())
    Flush()
end

local function OnMessage(text, channel, sender)
    local guid, map, id, x, y, at = text:match(GATHER_PATTERN)
    if not guid or guid == UnitGUID("player") or not ns.SenderIs(sender, channel, guid) then return end
    map, id, x, y = tonumber(map), tonumber(id), tonumber(x) / COORD_SCALE, tonumber(y) / COORD_SCALE
    local now = time()
    local when = tonumber(at) - GetServerTime() + now
    if not Runs.IsNode(id) or x > 1 or y > 1 or when > now + CLOCK_SLACK or when <= now - Respawn.SPAN then return end
    if #gathers == GATHERS_MAX then table.remove(gathers, 1) end
    local gather = { id = id, map = map, x = x, y = y, when = math.min(when, now), by = Ambiguate(sender, "short") }
    gathers[#gathers + 1] = gather
    if Share.OnGathered then Share.OnGathered(gather) end
end

local function Listen()
    local party = InParty()
    if not party then wipe(queue) end
    for _, event in ipairs(PARTY_EVENTS) do
        if party then frame:RegisterEvent(event) else frame:UnregisterEvent(event) end
    end
end

local function OnEvent(_, event, prefix, text, channel, sender)
    if event == "PLAYER_REGEN_ENABLED" then return Flush() end
    if event ~= "CHAT_MSG_ADDON" then return Listen() end
    if issecretvalue(prefix) or prefix ~= PREFIX then return end
    if issecretvalue(text) or issecretvalue(channel) or issecretvalue(sender) then return end
    if channel == CHANNEL then OnMessage(text, channel, sender) end
end

local function Sync()
    if not On() then
        if frame then frame:UnregisterAllEvents() end
        wipe(queue)
        wipe(gathers)
        return
    end
    if not frame then
        frame = CreateFrame("Frame")
        frame:SetScript("OnEvent", OnEvent)
        C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
    end
    for _, event in ipairs(EVENTS) do frame:RegisterEvent(event) end
    Listen()
end

S.OnChange(function(key)
    if key == "farmShare" or key == "enabled" then Sync() end
end)
ns.OnApply(Sync)
