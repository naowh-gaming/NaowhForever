-- Run with Lua 5.1 from the repository root: Skip Repeatable Quests. While it is on, Hand In Quests and Pick Quests
-- From NPCs leave repeatable quests to the player, and Accept Quests still takes one the player opens. While it is off,
-- or Hand In Quests is, nothing changes and the repeatable flag is never asked for.
local checks = 0
local function check(label, value) assert(value, label); checks = checks + 1 end

local function Read(path)
    local f = assert(io.open(path, "rb"))
    local s = f:read("*a"):gsub("\r\n", "\n"); f:close()
    return s
end

local features = { L = dofile("Tools/regression/locale_stub.lua").L }
_G.NaowhForever = features
assert(loadstring(Read("Core/Features.lua"), "Features"))()
check("Skip Repeatable Quests is on by default", features.FEATURES.qol.questSkipRepeatable == true)

local settings = {
    enabled = true, questAccept = true, questTurnIn = true, questGossip = true, questShare = false,
    questRewardPicks = false, questSkipGrey = false, questSkipRepeatable = false,
    questSkipModifier = "ALT", questModifierMode = "SKIP", gossipAuto = false,
}
local calls, asked
local activeQuests, availableQuests, greeting, greetingActive = {}, {}, {}, {}
local questID, repeatableIDs = 1, {}

local frames = {}
local function Frame()
    local f = { events = {} }
    function f:RegisterEvent(event) self.events[event] = true end
    function f:UnregisterAllEvents() self.events = {} end
    function f:SetScript(_, fn) self.onEvent = fn end
    frames[#frames + 1] = f
    return f
end

local S = { Get = function(key) return settings[key] end, DB = function() return {} end }
local function Log(name) return function(...) calls[#calls + 1] = { name, ... } end end
local ns = { L = features.L, Upper = string.upper, Lower = string.lower, QoLSettings = S, Print = function() end, cards = {} }
function ns.OnApply() end
ns.Shared = { Settings = { Page = function()
    return { Card = function(_, card) ns.cards[#ns.cards + 1] = card end }
end } }

local env = setmetatable({
    NaowhForever = ns,
    CreateFrame = Frame,
    hooksecurefunc = function() end,
    IsAltKeyDown = function() return false end,
    IsControlKeyDown = function() return false end,
    IsShiftKeyDown = function() return false end,
    InCombatLockdown = function() return false end,
    IsInGroup = function() return false end,
    UnitIsPlayer = function() return false end,
    UnitClass = function() return "Druid", "DRUID" end,
    GetQuestID = function() return questID end,
    QuestGetAutoAccept = function() return false end,
    AcceptQuest = Log("AcceptQuest"),
    CloseQuest = Log("CloseQuest"),
    ConfirmAcceptQuest = Log("ConfirmAcceptQuest"),
    StaticPopup_Hide = function() end,
    IsQuestCompletable = function() return true end,
    GetQuestMoneyToGet = function() return 0 end,
    CompleteQuest = Log("CompleteQuest"),
    GetNumQuestChoices = function() return 0 end,
    GetQuestReward = Log("GetQuestReward"),
    GetNumActiveQuests = function() return #greetingActive end,
    GetActiveTitle = function(i) return "Active " .. i, true end,
    GetActiveQuestID = function(i) return greetingActive[i] end,
    SelectActiveQuest = Log("SelectActiveQuest"),
    GetNumAvailableQuests = function() return #greeting end,
    GetAvailableQuestInfo = function(i)
        asked = asked + 1
        return false, 0, repeatableIDs[greeting[i]] == true, false, greeting[i]
    end,
    SelectAvailableQuest = Log("SelectAvailableQuest"),
    C_QuestLog = { IsRepeatableQuest = function(id)
        asked = asked + 1
        return repeatableIDs[id] == true
    end },
    C_GossipInfo = {
        GetActiveQuests = function() return activeQuests end,
        GetAvailableQuests = function() return availableQuests end,
        GetOptions = function() return {} end,
        SelectActiveQuest = Log("GossipActive"),
        SelectAvailableQuest = Log("GossipAvailable"),
    },
}, { __index = _G })
env._G = env
local chunk = assert(loadfile("NaowhForever_QoL/Questing/QuestAutomation.lua"))
setfenv(chunk, env)
chunk()

local events = frames[1]
local function Fire(event, ...)
    calls, asked = {}, 0
    events.onEvent(events, event, ...)
    return calls
end
local function Only(name)
    return #calls == 1 and calls[1][1] == name and (calls[1][2] or true)
end

repeatableIDs = { [11] = true }
activeQuests = { { questID = 11, isComplete = true }, { questID = 12, isComplete = true } }
greetingActive = { 11, 12 }
questID = 11

Fire("GOSSIP_SHOW")
check("off: the first finished gossip quest is opened, repeatable or not", Only("GossipActive") == 11)
Fire("QUEST_GREETING")
check("off: and the first finished greeting quest", Only("SelectActiveQuest") == 1)
Fire("QUEST_PROGRESS")
check("off: a repeatable quest's progress step continues", Only("CompleteQuest"))
Fire("QUEST_COMPLETE")
check("off: and its reward is taken", Only("GetQuestReward"))
check("off: the repeatable flag is never asked for", asked == 0)

settings.questSkipRepeatable = true
Fire("GOSSIP_SHOW")
check("on: the first finished gossip quest that is not repeatable is opened", Only("GossipActive") == 12)
Fire("QUEST_GREETING")
check("on: and the first finished greeting quest that is not", Only("SelectActiveQuest") == 2)
Fire("QUEST_PROGRESS")
check("on: a repeatable quest waits on its progress step", #calls == 0)
Fire("QUEST_COMPLETE")
check("on: and on its reward step", #calls == 0)
Fire("QUEST_DETAIL")
check("on: one the player opens is still accepted", Only("AcceptQuest"))
questID = 12
Fire("QUEST_PROGRESS")
check("on: any other quest's progress step still continues", Only("CompleteQuest"))
Fire("QUEST_COMPLETE")
check("on: and its reward is still taken", Only("GetQuestReward"))

activeQuests, greetingActive = {}, {}
availableQuests = { { questID = 11 }, { questID = 12 } }
greeting = { 11, 12 }
Fire("GOSSIP_SHOW")
check("on: a repeatable quest on offer is passed over in gossip", Only("GossipAvailable") == 12)
Fire("QUEST_GREETING")
check("on: and in a greeting", Only("SelectAvailableQuest") == 2)
availableQuests, greeting = { { questID = 11 } }, { 11 }
Fire("GOSSIP_SHOW")
check("on: an NPC with only a repeatable quest is left alone", #calls == 0)
Fire("QUEST_GREETING")
check("on: and so is a greeting", #calls == 0)
repeatableIDs = {}
availableQuests = { { questID = 11, repeatable = true }, { questID = 12 } }
activeQuests = { { questID = 13, isComplete = true, repeatable = true } }
Fire("GOSSIP_SHOW")
check("on: a quest not loaded yet goes by the flag in the NPC's list", Only("GossipAvailable") == 12)
repeatableIDs, activeQuests, availableQuests = { [11] = true }, {}, { { questID = 11 } }

settings.questTurnIn = false
Fire("GOSSIP_SHOW")
check("Hand In Quests off: a repeatable quest on offer is opened as before", Only("GossipAvailable") == 11 and asked == 0)
settings.questTurnIn = true

local row, before
for _, card in ipairs(ns.cards) do
    for i, r in ipairs(card.rows) do
        if r.key == "questSkipRepeatable" then row, before = r, card.rows[i - 1] end
    end
end
check("the Quests card has the Skip Repeatable Quests toggle", row and row.toggle and row.label == "Skip Repeatable Quests")
check("it sits beside Skip Grey Quests", before and before.key == "questSkipGrey")
check("it waits for Hand In Quests", row.needs == "questTurnIn")
check("its help is one short sentence", #row.help < 100 and not row.help:find("%. %u"))

print(("quest skip repeatable: %d checks passed"):format(checks))
