-- Run with Lua 5.1 from the repository root: Leftover Quest Items lists a quest item only when it is
-- quest-bound and every quest it is known for, or that the quest data says needs it, is handed in.
local f = assert(io.open(arg[1] or "NaowhForever_QoL/Questing/LeftoverQuests.lua", "rb"))
local source = f:read("*a"):gsub("\r\n", "\n"); f:close()
local first = assert(source:find("local function Done(", 1, true))
local code = source:sub(first, assert(source:find("\nlocal function ByName(", first, true)) - 1)

local QUEST_CLASS, QUEST_BIND = 12, 4
local function Fixture(world)
    local env = setmetatable({
        NONE = {}, DATA_STEP = 3, BIND_TYPE = 14,
        TEXT = { LIST_JOIN = ", " },
        IsDone = function(q) return world.done[q] == true end,
        IsOnQuest = function(q) return world.log[q] == true end,
        GetTitle = function(q) return world.titles[q] end,
        ns = { CompletoQuestData = world.data },
        Enum = { ItemClass = { Questitem = QUEST_CLASS }, ItemBind = { Quest = QUEST_BIND } },
        C_Item = {
            GetItemInfoInstant = function(id) return id, nil, nil, nil, nil, world.class[id] end,
            GetItemInfo = function(id)
                local bind = world.bind[id]
                if bind == nil then return end
                return "x", nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, bind
            end,
        },
        C_Container = { GetContainerItemQuestInfo = function(_, slot) return world.starter[slot] or {} end },
    }, { __index = _G })
    local chunk = assert(loadstring(code .. "\nreturn SpentQuests, QuestBound, StartsOpenQuest"))
    setfenv(chunk, env)
    return chunk()
end

local function World()
    return { done = {}, log = {}, titles = {}, class = {}, bind = {}, starter = {} }
end

local count = 0
local function Case(name, fn) fn(); count = count + 1; print("PASS " .. name) end

Case("every linked quest handed in lists the item with its quest names", function()
    local w = World()
    w.done[10], w.done[11] = true, true
    w.titles[10] = "Bravo"
    local Spent = Fixture(w)
    local store = { links = { [500] = { [10] = true, [11] = "Alpha" } }, starts = {} }
    assert(Spent(store, 500) == "Alpha, Bravo")
end)
Case("an unknown item, a quest still in the log, or one not handed in keeps it off", function()
    local w = World()
    w.done[10] = true
    local Spent = Fixture(w)
    assert(Spent({ links = {}, starts = {} }, 500) == nil)
    assert(Spent({ links = { [500] = { [10] = true, [12] = true } }, starts = {} }, 500) == nil)
    w.log[10] = true
    assert(Spent({ links = { [500] = { [10] = true } }, starts = {} }, 500) == nil)
end)
Case("an item that starts an unfinished quest is kept", function()
    local w = World()
    w.done[10] = true
    local Spent = Fixture(w)
    assert(Spent({ links = { [500] = { [10] = true } }, starts = { [500] = { 20, "Next" } } }, 500) == nil)
    w.done[20] = true
    assert(Spent({ links = { [500] = { [10] = true } }, starts = { [500] = { 20, "Next" } } }, 500) == "10, Next")
end)
Case("another quest in the quest data that needs it, not yet handed in, keeps it", function()
    local w = World()
    w.done[10] = true
    w.data = { Items = { [500] = { 10, 1, 1, 30, 2, 1 } } }
    local Spent = Fixture(w)
    local store = { links = { [500] = { [10] = true } }, starts = {} }
    assert(Spent(store, 500) == nil)
    w.done[30] = true
    assert(Spent(store, 500) == "10")
end)
Case("only quest-class, quest-bound items, and never one whose data is not loaded", function()
    local w = World()
    local _, QuestBound = Fixture(w)
    w.class[1], w.bind[1] = QUEST_CLASS, QUEST_BIND
    w.class[2], w.bind[2] = QUEST_CLASS, 1
    w.class[3], w.bind[3] = 7, QUEST_BIND
    w.class[4] = QUEST_CLASS
    assert(QuestBound(1) and not QuestBound(2) and not QuestBound(3) and not QuestBound(4))
end)
Case("a bag item that starts a quest not yet done counts as open", function()
    local w = World()
    w.starter[1] = { questID = 40 }
    local _, _, StartsOpenQuest = Fixture(w)
    assert(StartsOpenQuest(0, 1))
    assert(not StartsOpenQuest(0, 2))
    w.done[40] = true
    assert(not StartsOpenQuest(0, 1))
end)
Case("a lock or stack replacement between quest clicks prevents pickup", function()
    local info = { itemID = 500, stackCount = 1, hyperlink = "link" }
    local locked, guid = false, "first"
    local env = setmetatable({
        ns = { ItemLocked = function() return locked end },
        BagGUID = function() return guid end, StartsOpenQuest = function() return false end,
        QuestItems = { Store = function() end }, SpentQuests = function() return true end,
        C_Container = { GetContainerItemInfo = function() return info end },
    }, { __index = _G })
    local i = assert(source:find("local function StillThere", 1, true))
    local validCode = source:sub(i, assert(source:find("local function Delete(", i, true)) - 1)
    local valid = setfenv(assert(loadstring(validCode .. "return StillThere")), env)()
    local e = { id = 500, count = 1, link = "link", guid = guid }
    assert(valid(e))
    locked = true
    assert(not valid(e))
    locked, guid = false, "replacement"
    assert(not valid(e))
end)
Case("Delete takes a second click on the same stack within the window", function()
    local deleted, printed, now = {}, 0, 100
    local env = setmetatable({
        armedUntil = 0, CONFIRM_WINDOW = 5, TEXT = { ASK = "%d %s %s" },
        GetTime = function() return now end,
        ns = { Print = function() printed = printed + 1 end },
        Delete = function(e) deleted[#deleted + 1] = e end,
    }, { __index = _G })
    local armStart = assert(source:find("local function Armed(", 1, true))
    local armCode = source:sub(armStart, assert(source:find("\nlocal function RowEnter(", armStart, true)) - 1)
    local chunk = assert(loadstring(armCode .. "\nreturn OnDeleteClick"))
    setfenv(chunk, env)
    local OnDeleteClick = chunk()
    local function Row(slot, n) return { entry = { bag = 0, slot = slot, id = 500, count = n, link = "x", quests = "q" } } end
    OnDeleteClick(Row(1, 1))
    assert(#deleted == 0 and printed == 1)
    OnDeleteClick(Row(2, 1))
    assert(#deleted == 0 and printed == 2)
    OnDeleteClick(Row(2, 3))
    assert(#deleted == 0 and printed == 3)
    now = now + 6
    OnDeleteClick(Row(2, 3))
    assert(#deleted == 0 and printed == 4)
    OnDeleteClick(Row(2, 3))
    assert(#deleted == 1 and deleted[1].slot == 2)
    OnDeleteClick(Row(2, 3))
    assert(#deleted == 1 and printed == 5)
end)
print(count .. " total leftover quest item regressions passed")
