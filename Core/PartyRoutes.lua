-- PartyRoutes.lua: explicitly offered, session-only copies. The recipient decides whether to load and start.
local ns = _G.NaowhForever
local N = ns.Navigation
-- The client allows a prefix a burst of 10 addon messages, then one a second.
local PREFIX, TIMEOUT, BURST, INTERVAL = "NFRoute1", 90, 8, 1.05
local pending, outgoing, registered = {}, nil, false
local events = CreateFrame("Frame")

local function Channel()
    if IsInRaid() then return end
    if IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
    if IsInGroup() then return "PARTY" end
end

local function Register()
    if not registered then registered = C_ChatInfo.RegisterAddonMessagePrefix(PREFIX) end
    return registered
end

local function Stop()
    outgoing = nil
    if not N.listening then events:UnregisterAllEvents() end
end

function N.Offer()
    local channel = Channel()
    if not channel or InCombatLockdown() or C_ChatInfo.InChatMessagingLockdown() or not Register() then
        return ns.Print(ns.L("Party route sharing unavailable."))
    end
    if outgoing then return end
    local list = N.Visible()
    if #list == 0 then return ns.Print(ns.L("Add a waypoint first.")) end
    local guid = UnitGUID("player")
    if issecretvalue(guid) or not guid then return end
    local queue = {}
    local token = math.floor(GetTime() * 1000)
    for i, stop in ipairs(list) do
        queue[i] = ("%s %d %d %d %s"):format(guid, token, i, #list, N.Line(stop))
        if #queue[i] > 250 then return ns.Print(ns.L("Shorten the waypoint name.")) end
    end
    events:RegisterEvent("GROUP_ROSTER_UPDATE")
    outgoing = queue
    local i = 1
    local function Send()
        if outgoing ~= queue then return end
        if InCombatLockdown() or channel ~= Channel() or C_ChatInfo.InChatMessagingLockdown() then return Stop() end
        local result = C_ChatInfo.SendAddonMessage(PREFIX, queue[i], channel)
        if result == Enum.SendAddonMessageResult.AddonMessageThrottle
            or result == Enum.SendAddonMessageResult.ChannelThrottle then
            return C_Timer.After(INTERVAL, Send)
        end
        if result and result ~= Enum.SendAddonMessageResult.Success then
            Stop()
            return ns.Print(ns.L("Party route sharing unavailable."))
        end
        i = i + 1
        if i <= #queue then C_Timer.After(i <= BURST and 0.1 or INTERVAL, Send) else Stop() end
    end
    Send()
end

function N.Listen(on)
    N.listening = on and Register() and true or false
    if N.listening then
        events:RegisterEvent("CHAT_MSG_ADDON")
        events:RegisterEvent("GROUP_ROSTER_UPDATE")
    else
        events:UnregisterEvent("CHAT_MSG_ADDON")
        if not outgoing then events:UnregisterAllEvents() end
        wipe(pending)
        N.offer = nil
    end
end

local function Receive(_, event, prefix, msg, channel, sender)
    if event == "GROUP_ROSTER_UPDATE" then
        if Channel() then return end
        Stop()
        wipe(pending)
        N.offer = nil
        N.Refresh()
        return
    end
    if not N.listening or InCombatLockdown() or issecretvalue(prefix) or issecretvalue(msg)
        or issecretvalue(channel) or issecretvalue(sender) or prefix ~= PREFIX or not channel
        or channel ~= Channel() or type(msg) ~= "string" or #msg > 250 then return end
    local guid, token, index, total, line = msg:match("^(Player%-%d+%-%x+) (%d+) (%d+) (%d+) (/way #.+)$")
    local player = UnitGUID("player")
    if not guid or issecretvalue(player) or guid == player or not ns.SenderIs(sender, channel, guid) then return end
    index, total = tonumber(index), tonumber(total)
    if total < 1 or total > N.limit or index < 1 or index > total or line:find("[|%c]") then return end
    local row = pending[guid]
    if index == 1 then
        if row and GetTime() - row.start < 3 then return end
        row = { start = GetTime(), token = token, total = total, lines = {} }
        pending[guid] = row
    end
    if not row or row.token ~= token or row.total ~= total or index ~= #row.lines + 1
        or GetTime() - row.start > TIMEOUT then return end
    row.lines[index] = line
    if index == total then
        local stops, _, count = N.Parse(table.concat(row.lines, "\n"))
        if not stops or #stops + count ~= total then return end
        N.offer = { stops = stops, count = count, sender = sender }
        ns.Print(ns.L("%s offered a route. Review it in /nf way list."):format(sender))
        N.Refresh()
    end
end

events:SetScript("OnEvent", Receive)
