-- Run with Lua 5.1 from the repository root: The Market's Accept and Hand In. Only while on: a writ's quest is
-- accepted when it opens, a writ or sealed crate quest is completed and rewarded when it has no reward to pick, and
-- talking to who takes them picks the finished one or the crate quest offered; any other quest is left alone.
local checks = 0
local function check(label, value) assert(value, label); checks = checks + 1 end

local settings = { ordersHandIn = true }
local ordersOn = true
local calls, applies, changed = {}, {}, nil
local questID, choices, completable = 9501, 0, true
local active, available = {}, {}
local greetActive, greetAvailable = {}, {}
local frame

local function Call(name) return function(...) calls[#calls + 1] = { name, ... } end end

local ns = {
    OnApply = function(fn) applies[#applies + 1] = fn end,
    Market = {
        WRIT_QUEST = { [501] = 9501 },
        CRATE_QUEST = { [601] = 9601 },
        Orders = { On = function() return ordersOn end },
        Settings = { Get = function(key) return settings[key] end, OnChange = function(fn) changed = fn end },
    },
}

local env = setmetatable({
    _G = { NaowhForever = ns },
    CreateFrame = function()
        frame = { events = {} }
        function frame:RegisterEvent(e) self.events[e] = true end
        function frame:UnregisterAllEvents() self.events = {} end
        function frame:SetScript(_, fn) self.onEvent = fn end
        return frame
    end,
    GetQuestID = function() return questID end,
    QuestGetAutoAccept = function() return false end,
    AcceptQuest = Call("AcceptQuest"),
    CloseQuest = Call("CloseQuest"),
    IsQuestCompletable = function() return completable end,
    CompleteQuest = Call("CompleteQuest"),
    GetNumQuestChoices = function() return choices end,
    GetQuestReward = Call("GetQuestReward"),
    GetNumActiveQuests = function() return #greetActive end,
    GetActiveTitle = function(i) return "", greetActive[i].done end,
    GetActiveQuestID = function(i) return greetActive[i].id end,
    SelectActiveQuest = Call("GreetActive"),
    GetNumAvailableQuests = function() return #greetAvailable end,
    GetAvailableQuestInfo = function(i) return false, 0, false, false, greetAvailable[i] end,
    SelectAvailableQuest = Call("GreetAvailable"),
    C_GossipInfo = {
        GetActiveQuests = function() return active end,
        GetAvailableQuests = function() return available end,
        SelectActiveQuest = Call("SelectActiveQuest"),
        SelectAvailableQuest = Call("SelectAvailableQuest"),
    },
}, { __index = _G })
local fn = assert(loadfile("NaowhForever_Market/Handin.lua"))
setfenv(fn, env)
fn()
local function Fire(event) calls = {}; frame.onEvent(frame, event) end
local function Last() return calls[#calls] and calls[#calls][1] end

applies[1]()
check("on, it listens for quests and gossip", frame.events.QUEST_DETAIL and frame.events.GOSSIP_SHOW)
Fire("QUEST_DETAIL")
check("a writ's quest is accepted when it opens", Last() == "AcceptQuest")
questID = 1234
Fire("QUEST_DETAIL")
check("any other quest is left alone", #calls == 0)
questID = 9601
Fire("QUEST_PROGRESS")
check("a sealed crate quest is completed", Last() == "CompleteQuest")
completable = false
Fire("QUEST_PROGRESS")
check("not while it cannot be", #calls == 0)
Fire("QUEST_COMPLETE")
check("and rewarded when there is nothing to pick", Last() == "GetQuestReward" and calls[1][2] == 0)
choices = 2
Fire("QUEST_COMPLETE")
check("but not with a reward to pick", #calls == 0)

active = { { questID = 1234, isComplete = true }, { questID = 9501, isComplete = false },
    { questID = 9601, isComplete = true } }
Fire("GOSSIP_SHOW")
check("talking to who takes them picks the finished one", Last() == "SelectActiveQuest" and calls[1][2] == 9601)
active, available = {}, { { questID = 1234 }, { questID = 9601 } }
Fire("GOSSIP_SHOW")
check("or the crate quest offered", Last() == "SelectAvailableQuest" and calls[1][2] == 9601)
available = { { questID = 1234 } }
Fire("GOSSIP_SHOW")
check("and nothing else", #calls == 0)

greetActive = { { id = 1234, done = true }, { id = 9501, done = true } }
Fire("QUEST_GREETING")
check("the older greeting frame picks the finished one too", Last() == "GreetActive" and calls[1][2] == 2)
greetActive, greetAvailable = {}, { 1234, 9601 }
Fire("QUEST_GREETING")
check("and the crate quest it offers", Last() == "GreetAvailable" and calls[1][2] == 2)
greetAvailable = { 1234 }
Fire("QUEST_GREETING")
check("and nothing else there", #calls == 0)

settings.ordersHandIn = false
changed("ordersHandIn")
check("off, it listens for nothing", next(frame.events) == nil)
settings.ordersHandIn, ordersOn = true, false
changed("cratesWrits")
check("nor with Crates & Writs off", next(frame.events) == nil)

print(("test-market-handin: %d checks passed"):format(checks))
