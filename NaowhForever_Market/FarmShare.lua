-- FarmShare.lua: the herbs and veins you gather and the stop you ride to, told to your party, and theirs (Market.FarmShare).
local ns = _G.NaowhForever

local Market = ns.Market
local C = Market.C
local S = Market.Settings
local Runs, Respawn = Market.Runs, Market.Respawn

local PREFIX = "NaowhFarm"
local CHANNEL = "PARTY"
local GATHER = "1 G %s %d %d %d %d %d"
local GATHER_PATTERN = "^1 G (Player%-%d+%-%x+) (%d+) (%d+) (%d+) (%d+) (%d+)$"
local CLAIM = "1 N %s %d %d %d %d"
local CLAIM_PATTERN = "^1 N (Player%-%d+%-%x+) (%d+) (%d+) (%d+) (%d+)$"
local RELEASE = "1 E %s"
local RELEASE_PATTERN = "^1 E (Player%-%d+%-%x+)$"
local CLAIM_LASTS = 300
local PARTY = { "party1", "party2", "party3", "party4" }
local COORD_SCALE = 10000
local CLOCK_SLACK = 5
local QUEUE_MAX = 10
local GATHERS_MAX = 200
local EVENTS = { "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD" }
local PARTY_EVENTS = { "CHAT_MSG_ADDON", "PLAYER_REGEN_ENABLED" }

local frame
local queue, gathers = {}, {}
local claims, members = {}, {}
local mine, unsaid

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

local function Said(text)
    if InCombatLockdown() or C_ChatInfo.InChatMessagingLockdown() then return false end
    local result = C_ChatInfo.SendAddonMessage(PREFIX, text, CHANNEL)
    return result == nil or result == Enum.SendAddonMessageResult.Success
end

local function Flush()
    while queue[1] do
        if not Said(queue[1]) then return end
        table.remove(queue, 1)
    end
    if unsaid and Said(unsaid) then unsaid = nil end
end

local function SayClaim()
    if not InParty() then return end
    local me = UnitGUID("player")
    unsaid = mine and CLAIM:format(me, mine.map, mine.x * COORD_SCALE, mine.y * COORD_SCALE, mine.at) or RELEASE:format(me)
    Flush()
end

function Share.Claim(map, x, y)
    if not On() or mine and mine.map == map and mine.x == x and mine.y == y then return end
    mine = { map = map, x = x, y = y, at = GetServerTime() }
    SayClaim()
end

function Share.Release()
    if not mine then return end
    mine = nil
    SayClaim()
end

local function Near(claim, map, x, y)
    if claim.map ~= map then return false end
    local width, height = C_Map.GetMapWorldSize(map)
    local dx, dy = (claim.x - x) * width, (claim.y - y) * height
    return dx * dx + dy * dy <= C.LOOP_GATHER_NEAR * C.LOOP_GATHER_NEAR
end

local function MineFirst(guid, claim)
    return mine.at < claim.at or mine.at == claim.at and UnitGUID("player") < guid
end

function Share.Claimed(map, x, y)
    local now = GetServerTime()
    local held = mine and mine.map == map and mine.x == x and mine.y == y
    for guid, claim in pairs(claims) do
        if now - claim.at < CLAIM_LASTS and Near(claim, map, x, y) and not (held and MineFirst(guid, claim)) then
            return true
        end
    end
    return false
end

function Runs.onNode(id, map, x, y)
    if not On() or not InParty() then return end
    if #queue == QUEUE_MAX then table.remove(queue, 1) end
    queue[#queue + 1] = GATHER:format(UnitGUID("player"), map, id, x * COORD_SCALE, y * COORD_SCALE, GetServerTime())
    Flush()
end

local function FromMember(guid, channel, sender)
    return guid and guid ~= UnitGUID("player") and ns.SenderIs(sender, channel, guid)
end

local function OnClaim(guid, map, x, y, at)
    map, x, y, at = tonumber(map), tonumber(x) / COORD_SCALE, tonumber(y) / COORD_SCALE, tonumber(at)
    if x > 1 or y > 1 or at > GetServerTime() + CLOCK_SLACK then return end
    local claim = { map = map, x = x, y = y, at = at }
    claims[guid] = claim
    if mine and Near(claim, mine.map, mine.x, mine.y) and MineFirst(guid, claim) then SayClaim() end
    if Share.OnClaimed then Share.OnClaimed() end
end

local function OnGather(sender, map, id, x, y, at)
    map, id, x, y = tonumber(map), tonumber(id), tonumber(x) / COORD_SCALE, tonumber(y) / COORD_SCALE
    local now = time()
    local when = tonumber(at) - GetServerTime() + now
    if not Runs.IsNode(id) or x > 1 or y > 1 or when > now + CLOCK_SLACK or when <= now - Respawn.SPAN then return end
    if #gathers == GATHERS_MAX then table.remove(gathers, 1) end
    local gather = { id = id, map = map, x = x, y = y, when = math.min(when, now), by = Ambiguate(sender, "short") }
    gathers[#gathers + 1] = gather
    if Share.OnGathered then Share.OnGathered(gather) end
end

local function OnMessage(text, channel, sender)
    local guid, map, id, x, y, at = text:match(GATHER_PATTERN)
    if FromMember(guid, channel, sender) then return OnGather(sender, map, id, x, y, at) end
    guid, map, x, y, at = text:match(CLAIM_PATTERN)
    if FromMember(guid, channel, sender) then return OnClaim(guid, map, x, y, at) end
    guid = text:match(RELEASE_PATTERN)
    if FromMember(guid, channel, sender) then claims[guid] = nil end
end

local function ReadMembers(party)
    local joined = false
    for guid in pairs(members) do members[guid] = false end
    for _, unit in ipairs(party and PARTY or {}) do
        local guid = UnitGUID(unit)
        if guid and not issecretvalue(guid) then
            joined = joined or members[guid] == nil
            members[guid] = true
        end
    end
    for guid, present in pairs(members) do
        if not present then members[guid], claims[guid] = nil, nil end
    end
    return joined
end

local function Listen()
    local party = InParty()
    if not party then
        wipe(queue)
        unsaid = nil
    end
    for _, event in ipairs(PARTY_EVENTS) do
        if party then frame:RegisterEvent(event) else frame:UnregisterEvent(event) end
    end
    if ReadMembers(party) and mine then SayClaim() end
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
        Share.Release()
        unsaid = nil
        wipe(queue)
        wipe(gathers)
        wipe(claims)
        wipe(members)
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
