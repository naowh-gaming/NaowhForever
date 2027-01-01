-- Whispers.lua: whispering players from the Group Finder: Ask to Join to a group's leader, a line with an invite, the reply to whispers while you are listed, your loot rules posted to your group, the whispers you receive kept as a list, and a line in your chat when someone applies (ns.GroupFinder.Whispers).
local ns = _G.NaowhForever

local GF = ns.GroupFinder
if not GF then return end
local Card, Comms, Filter, Listings, Group = GF.Card, GF.Comms, GF.Filter, GF.Listings, GF.Group
local S = GF.Settings

local gsub, lower = string.gsub, string.lower
local remove = table.remove

local WHISPER = "WHISPER"
local EVENT = "CHAT_MSG_WHISPER"
local LINE_MAX = 255
local LOG_MAX = 100
local ASKED_MAX = 100
local REPLIED_MAX = 200
local GUID_ARG = 12
local FLAGS_ARG = 6
local GM_FLAG = "GM"
local SCORE_FORMAT = "%.1f"
local TEXT_LOCKED = ns.L("Group Finder: whispers cannot be sent right now. Try again after the encounter.")
local TEXT_TOO_LONG = ns.L("Group Finder: that whisper is longer than 255 letters, so it was not sent.")
local TEXT_REPLY_LONG = ns.L("Group Finder: your auto-reply is longer than 255 letters once filled in, so it is not sent.")
local TEXT_NO_LOOT = ns.L("Group Finder: write your loot rules first.")
local TEXT_NO_GROUP = ns.L("Group Finder: you are not in a group, so there is no one to post the loot rules to.")
local TEXT_LOOT_LONG = ns.L("Group Finder: your loot rules are longer than 255 letters, so they were not posted.")
local TEXT_APPLIED = ns.L("Group Finder: %s applied to your group. Level %d %s, %s.")
local TEXT_NO_ROLE = ns.L("no role picked")
local TEXT_OR = ns.L(" or ")
local TEXT_AND = ns.L(" and ")
local TEXT_LIST = ns.L(", ")
local TEXT_NOBODY = ns.L("no one")
local ROLE_WORD = { [Card.TANK] = ns.L("tank"), [Card.HEALER] = ns.L("healer"), [Card.DAMAGE] = ns.L("dps") }
local NEED_ONE = { [Card.TANK] = ns.L("%d tank"), [Card.HEALER] = ns.L("%d healer"), [Card.DAMAGE] = ns.L("%d dps") }
local NEED_MANY = { [Card.TANK] = ns.L("%d tanks"), [Card.HEALER] = ns.L("%d healers"), [Card.DAMAGE] = ns.L("%d dps") }
local ROLE_ORDER = { Card.TANK, Card.HEALER, Card.DAMAGE }

local Whispers = { log = {}, unread = 0, LOG_MAX = LOG_MAX,
    PLACEHOLDERS = { "%class%", "%level%", "%spec%", "%role%", "%score%", "%dungeon%", "%need%", "%loot%" } }
GF.Whispers = Whispers

local log = Whispers.log
local asked, nAsked = {}, 0
local replied, nReplied = {}, 0
local warnedLong = false
local values, words, needs = {}, {}, {}
local frame, on = nil, false

local function Roles(roles)
    wipe(words)
    for _, role in ipairs(ROLE_ORDER) do
        if Card.Has(roles, role) then words[#words + 1] = ROLE_WORD[role] end
    end
    return table.concat(words, TEXT_OR)
end

local function Spec()
    local BiS = ns.BiS
    local spec = BiS and BiS.On() and BiS.Lists.CurrentSpec()
    return spec and lower(BiS.Lists.SpecShort(spec)) or ""
end

local function Score()
    local score = not ns.CHINA and ns.NaowhScore.Unit("player")
    return score and SCORE_FORMAT:format(score) or ""
end

function Whispers.Needs()
    wipe(needs)
    for _, role in ipairs(ROLE_ORDER) do
        local n = Group.Open(role)
        if n > 0 then needs[#needs + 1] = (n == 1 and NEED_ONE[role] or NEED_MANY[role]):format(n) end
    end
    if #needs == 0 then return TEXT_NOBODY end
    if #needs == 1 then return needs[1] end
    local last = remove(needs)
    return table.concat(needs, TEXT_LIST) .. TEXT_AND .. last
end

local function Fill(text, dungeon)
    local className = UnitClass("player")
    values["%class%"] = className and lower(className) or ""
    values["%level%"] = tostring(UnitLevel("player"))
    values["%spec%"] = Spec()
    values["%role%"] = Roles(Filter.MyRoles())
    values["%score%"] = Score()
    values["%dungeon%"] = dungeon or ""
    values["%need%"] = Whispers.Needs()
    values["%loot%"] = strtrim(S.Get("lootRules"))
    text = gsub(text, "%%%a+%%", function(word) return values[lower(word)] end)
    return (gsub(gsub(gsub(text, "%s+", " "), "^ ", ""), " $", ""))
end
Whispers.Fill = Fill

local function Send(target, text)
    if text == "" then return false end
    if C_ChatInfo.InChatMessagingLockdown() then
        ns.Print(TEXT_LOCKED)
        return false
    end
    if #text > LINE_MAX then
        ns.Print(TEXT_TOO_LONG)
        return false
    end
    C_ChatInfo.SendChatMessage(text, WHISPER, nil, target)
    return true
end

local function DungeonOf(entry)
    local activity = entry and entry.activity and Listings.Activity(entry.activity)
    return activity and activity.name
end

function Whispers.Ask(entry)
    if not (entry and entry.leader) then return false end
    if not Send(entry.leader, Fill(S.Get("askMessage"), DungeonOf(entry))) then return false end
    local key = Comms.Key(entry.leader)
    if not asked[key] then
        if nAsked >= ASKED_MAX then
            wipe(asked)
            nAsked = 0
        end
        nAsked = nAsked + 1
    end
    asked[key] = GetTime()
    GF.Fire("asked", entry)
    return true
end

function Whispers.AskedAt(name)
    return asked[Comms.Key(name)]
end

local function ListedDungeons()
    local active = C_LFGList.GetActiveEntryInfo()
    if not active then return nil end
    wipe(words)
    for _, id in ipairs(active.activityIDs) do
        local activity = Listings.Activity(id)
        if activity then words[#words + 1] = activity.name end
    end
    if #words == 0 then return nil end
    return table.concat(words, TEXT_OR)
end

function Whispers.Invited(name)
    if not S.Get("inviteWhisper") then return false end
    if IsInGroup() and not (UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")) then return false end
    local dungeon = ListedDungeons()
    if not dungeon then return false end
    return Send(name, Fill(S.Get("inviteMessage"), dungeon))
end

local function ForgetReplies()
    wipe(replied)
    nReplied, warnedLong = 0, false
end

local function InGroup(name)
    local short = Ambiguate(name, "none")
    return UnitInParty(short) or UnitInRaid(short) ~= nil
end

function Whispers.ReplyText()
    return Fill(S.Get("replyMessage"), ListedDungeons())
end

local function Reply(sender, flags)
    if not (S.Get("autoReply") and Group.Answering()) or flags == GM_FLAG then return end
    if Comms.IsMe(sender) or InGroup(sender) or C_ChatInfo.InChatMessagingLockdown() then return end
    local key = Comms.Key(sender)
    if replied[key] then return end
    local text = Whispers.ReplyText()
    if text == "" then return end
    if nReplied >= REPLIED_MAX then ForgetReplies() end
    replied[key], nReplied = true, nReplied + 1
    if #text > LINE_MAX then
        if not warnedLong then ns.Print(TEXT_REPLY_LONG) end
        warnedLong = true
        return
    end
    C_ChatInfo.SendChatMessage(text, WHISPER, nil, sender)
end

function Whispers.PostLoot()
    local text = strtrim(S.Get("lootRules"))
    if text == "" then
        ns.Print(TEXT_NO_LOOT)
        return false
    end
    if not IsInGroup() then
        ns.Print(TEXT_NO_GROUP)
        return false
    end
    if C_ChatInfo.InChatMessagingLockdown() then
        ns.Print(TEXT_LOCKED)
        return false
    end
    if #text > LINE_MAX then
        ns.Print(TEXT_LOOT_LONG)
        return false
    end
    C_ChatInfo.SendChatMessage(text, IsInRaid() and "RAID" or "PARTY")
    return true
end

function Whispers.Remove(record)
    for i = 1, #log do
        if log[i] == record then
            remove(log, i)
            GF.Fire("whispers")
            return
        end
    end
end

function Whispers.Clear()
    wipe(log)
    Whispers.unread = 0
    GF.Fire("whispers")
end

function Whispers.Seen()
    Whispers.unread = 0
end

local function OnWhisper(_, _, text, sender, ...)
    if issecretvalue(text) or issecretvalue(sender) or type(text) ~= "string" or type(sender) ~= "string" then return end
    local guid = select(GUID_ARG - 2, ...)
    local class
    if type(guid) == "string" and not issecretvalue(guid) and guid ~= "" then
        local _, classFile = GetPlayerInfoByGUID(guid)
        class = classFile
    end
    if #log >= LOG_MAX then remove(log) end
    table.insert(log, 1, { name = sender, text = text, at = time(), class = class })
    Whispers.unread = Whispers.unread + 1
    Reply(sender, select(FLAGS_ARG - 2, ...))
    GF.Fire("whispers")
end

local function Sync()
    local want = GF.On()
    if want == on then return end
    on = want
    if want then
        if not frame then
            frame = CreateFrame("Frame")
            frame:SetScript("OnEvent", OnWhisper)
        end
        frame:RegisterEvent(EVENT)
    else
        frame:UnregisterAllEvents()
        wipe(log)
        Whispers.unread = 0
        ForgetReplies()
    end
end

S.OnChange(function(key)
    if key == "enabled" then
        Sync()
    elseif key == "autoReply" or key == "replyMessage" or key == "lootRules" then
        ForgetReplies()
    end
end)
GF.Listen("newApplicant", function(record)
    if not S.Get("applyChat") then return end
    local card = record.card
    ns.Print(TEXT_APPLIED:format(Ambiguate(record.name, "none"), card.level, GetClassInfo(card.class) or "",
        card.roles > 0 and Roles(card.roles) or TEXT_NO_ROLE))
end)
GF.Listen("group", function()
    if nReplied > 0 and not Group.Listed() then ForgetReplies() end
end)
ns.OnApply(Sync)
