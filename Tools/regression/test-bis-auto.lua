-- BiS Auto list: each slot gets the items worth most to the spec's weights, from what you wear and
-- the pool, that need no more than Levels Ahead (default 5) levels over yours; a one-hander counts
-- the best off hand beside it; Ring 2 skips Ring 1's pick; an item not loaded yet is asked for and
-- waited on; a kept slot is never refilled; a gear change ranks against the pool already scored;
-- learning or dropping a profession scores the pool again while Hide Gear Needing Other Professions is on;
-- hit past the cap counts for nothing over the whole set, talents' hit included; a set's bonus counts
-- when it is stats, so its pieces are picked where the bonus is worth more than what they replace.
local Load = dofile("Tools/regression/load_files.lua")
local FILES = { "NaowhForever_BiS/BiS/BiS.lua", "NaowhForever_BiS/BiS/Constants.lua", "NaowhForever_BiS/BiS/Auto.lua" }

local EQUIP = {
    [1] = "head", [2] = "head", [3] = "head", [4] = "head", [5] = "head",
    [10] = "ring", [11] = "ring", [12] = "ring", [13] = "ring",
    [20] = "one", [21] = "two", [22] = "off", [24] = "one",
    [30] = "trinket", [31] = "trinket", [32] = "trinket", [33] = "trinket",
}
local SLOTS = { head = { 1 }, ring = { 11, 12 }, one = { 16, 17 }, two = { 16 }, off = { 17 }, trinket = { 13, 14 } }

local function Fixture(o)
    local requested, timers, frame, frames = {}, {}, { events = {} }, {}
    local list = o.list or { auto = true, slots = {}, extra = {} }
    local spec = { key = "arms-warrior", slots = o.ranked or {}, trinkets = o.trinkets }
    local ns = { LoadOnFirstUse = function() end, QoLSettings = {
        Get = function(key) if key == "bisAutoAhead" then return o.ahead or 5 end return true end,
        OnChange = function(fn) o.onSetting = fn end },
        BiSLeveling = { levels = { 30 } }, Apply = function() end }
    function ns.OnApply(fn) local was = ns.Apply ns.Apply = function(...) was(...) fn(...) end end
    ns.Shared = { Items = {
        GEAR_SLOTS = { { 1 }, { 11 }, { 12 }, { 13 }, { 14 }, { 16 }, { 17 } },
        SlotsFor = function(id) return SLOTS[EQUIP[id]] end,
        IsTwoHand = function(id) return EQUIP[id] == "two" end,
        PAIR = { [11] = 12, [12] = 11, [13] = 14, [14] = 13 },
        WornID = function(slot) return (o.worn or {})[slot] end,
        WornLink = function(slot) return (o.worn or {})[slot] and "worn:" .. o.worn[slot] end,
    } }
    ns.UI = {}
    local env = setmetatable({
        _G = { NaowhForever = ns },
        wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
        UnitLevel = function() return o.level or 20 end,
        CanDualWield = function() return o.dualWield == true end,
        C_Secrets = { ShouldUnitStatsBeSecret = function() return o.secret == true end },
        GetInventoryItemID = function(_, slot) return (o.worn or {})[slot] end,
        GetInventoryItemLink = function(_, slot) return (o.worn or {})[slot] and "worn:" .. o.worn[slot] end,
        C_Item = { RequestLoadItemDataByID = function(id) requested[id] = true end,
            GetItemInfoInstant = function(id) return id end },
        C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end },
        CreateFrame = function()
            local f = frames[1] and { events = {} } or frame
            frames[#frames + 1] = f
            function f.SetScript(_, _, fn) f.script = fn end
            function f.RegisterEvent(_, event) f.events[event] = true end
            function f.UnregisterEvent(_, event) f.events[event] = nil end
            return f
        end,
        hooksecurefunc = function() end,
        GetTime = function() return o.now or 0 end,
    }, { __index = _G })
    env.ns = ns
    Load({ FILES[1], FILES[2] }, env)
    local B = ns.BiS
    B.Rankings = {
        Candidates = function(slot, s) o.gathers = (o.gathers or 0) + 1 return s.slots[slot] or {} end,
        DungeonDrops = function(slot) return (o.drops or {})[slot] or {} end,
        LevelPicks = function() return o.levelPicks end,
        Wieldable = function(id, slot) return not (slot == 17 and EQUIP[id] == "one" and o.dualWield == false) end,
        ReqLevel = function(id) return (o.req or {})[id] or 1 end,
        OtherSide = function(id) return (o.otherSide or {})[id] == true end,
        OtherClass = function(id) return (o.otherClass or {})[id] == true end,
        Hidden = function(id) return (o.hidden or {})[id] == true end,
        ReadProfessions = function() o.reads = (o.reads or 0) + 1 return o.professionsChanged == true end,
        PreRaid = function() if o.preRaid then return o.preRaid, o.preExtra or {} end end,
        RaidDrops = function(slot) local ids = {} for i, id in ipairs((o.raidDrops or {})[slot] or {}) do ids[i] = id end return ids end,
    }
    B.Lists = { CurrentSpec = function() return spec end, List = function() return o.list or list end,
        Changed = function() end }
    local loading = o.loading or {}
    ns.StatWeights = {
        For = function(key) o.weightsFor = key return o.weights or { str = 1 } end,
        Usable = function(id) if loading[id] then return nil end return true end,
        Stats = function(item)
            local id = type(item) == "number" and item or tonumber(item:match("%d+"))
            if loading[id] then return nil end
            return { str = o.worth[id] or 0, agi = (o.agi or {})[id] or 0, hit = (o.hit or {})[id] or 0 }
        end,
        Worth = function(stats, weights)
            return stats.str * weights.str + stats.agi * (weights.agi or 0) + stats.hit * ((weights.hit or 0) + (weights.shit or 0))
        end,
        HIT_KINDS = { "hit", "shit" },
        HitOf = function(stats) return stats.hit end,
        HitRoom = function(_, off) return EQUIP[off] == "one" and o.dualRoom or o.room or 0 end,
        DpsShare = function() return 1 end,
        OnChange = function(fn) o.onWeights = fn end,
        OnPlan = function(fn) o.onPlan = fn end,
    }
    dofile("Tools/regression/plan_stub.lua")(env, ns.StatWeights)
    ns.StatWeightSets = o.sets or {}
    Load({ "NaowhForever_BiS/StatWeights/Sets.lua", FILES[3] }, env)
    return { Auto = B.Auto, list = list, spec = spec, requested = requested, B = B, timers = timers, frame = frame,
        frames = frames, weights = o.weights, worth = o.worth }
end

local count = 0
local function Case(name, fn) fn(); count = count + 1; print("PASS " .. name) end
local function Join(t) return table.concat(t, ",") end

Case("a slot's picks are best first, up to three, and none past Levels Ahead (default 5)", function()
    local m = Fixture({ level = 20, ranked = { [1] = { 1, 2, 3, 4, 5 } },
        req = { [5] = 26, [4] = 25 }, worth = { [1] = 1, [2] = 4, [3] = 3, [4] = 9, [5] = 20 } })
    local picks = m.Auto.Build(m.spec)
    assert(Join(picks[1]) == "4,2,3", Join(picks[1]))
end)

Case("picks follow the spec's own weights, and a level up lets the next items in", function()
    local o = { level = 20, ranked = { [1] = { 1, 2, 3 } }, req = { [3] = 26 },
        worth = { [1] = 5, [2] = 1, [3] = 9 }, agi = { [2] = 5 } }
    local m = Fixture(o)
    assert(Join(m.Auto.Build(m.spec)[1]) == "1,2", "level 20: 3 needs 26")
    assert(o.weightsFor == "arms-warrior", "weighed by the list's spec")
    o.weights = { str = 1, agi = 2 }
    assert(Join(m.Auto.Build(m.spec)[1]) == "2,1", "Agility weighed up: the Agility item first")
    o.level = 21
    assert(Join(m.Auto.Build(m.spec)[1]) == "2,3,1", "level 21: 3 is within 5 levels")
end)

Case("Levels Ahead sets how far over your level the picks reach, and a change refills the list", function()
    local o = { level = 20, ranked = { [1] = { 1, 2, 3 } }, req = { [2] = 21, [3] = 30 },
        worth = { [1] = 1, [2] = 2, [3] = 3 }, ahead = 0 }
    o.list = { id = 1, auto = true, slots = {}, extra = {} }
    local m = Fixture(o)
    assert(Join(m.Auto.Build(m.spec)[1]) == "1", "0 ahead: only what you can wear now")
    o.ahead = 10
    assert(Join(m.Auto.Build(m.spec)[1]) == "3,2,1", "10 ahead: up to level 30")
    m.B.ListChanged()
    m.timers[1]()
    o.ahead = 1
    o.onSetting("bisAutoAhead")
    assert(#m.timers == 2, "the change queues a refill")
    m.timers[2]()
    assert(o.list.slots[1] == 2 and o.list.extra[1][1] == 1, "refilled to level 21")
end)

Case("what you wear competes, so the list never asks you to wear worse", function()
    local m = Fixture({ worn = { [1] = 3 }, ranked = { [1] = { 1, 2 } }, worth = { [1] = 1, [2] = 2, [3] = 5 } })
    assert(m.Auto.Build(m.spec)[1][1] == 3)
end)

Case("the pool is the ranking, the dungeon drops and the leveling lists", function()
    local m = Fixture({ drops = { [1] = { 1 } }, levelPicks = { [1] = 2 }, worth = { [1] = 1, [2] = 2 } })
    assert(Join(m.Auto.Build(m.spec)[1]) == "2,1")
end)

Case("planning for another character gathers the pool again", function()
    local o = { levelPicks = { [1] = 2 }, ranked = { [1] = { 1 } }, worth = { [1] = 1, [2] = 9 } }
    local m = Fixture(o)
    assert(Join(m.Auto.Build(m.spec)[1]) == "2,1")
    o.otherClass = { [2] = true }
    o.onPlan()
    assert(Join(m.Auto.Build(m.spec)[1]) == "1", "its class's pool, not yours")
end)

Case("a leveling pick from a quest your class cannot take stays out of the pool", function()
    local m = Fixture({ levelPicks = { [1] = 2 }, otherClass = { [2] = true }, ranked = { [1] = { 1 } },
        worth = { [1] = 1, [2] = 9 } })
    assert(Join(m.Auto.Build(m.spec)[1]) == "1", Join(m.Auto.Build(m.spec)[1]))
end)

Case("PvP gear hidden by PvP Gear stays out of the pool, and turning it back on scores it again", function()
    local o = { levelPicks = { [1] = 2 }, trinkets = { 32, 31 }, hidden = { [2] = true, [32] = true },
        ranked = { [1] = { 1 } }, worth = { [1] = 1, [2] = 9, [31] = 1, [32] = 9 } }
    local m = Fixture(o)
    local picks = m.Auto.Build(m.spec)
    assert(Join(picks[1]) == "1" and Join(picks[13]) == "31", Join(picks[1]) .. " / " .. Join(picks[13]))
    o.hidden = {}
    o.onSetting("bisPvP")
    picks = m.Auto.Build(m.spec)
    assert(Join(picks[1]) == "2,1" and picks[13][1] == 32, Join(picks[1]) .. " / " .. Join(picks[13]))
end)

Case("gear needing a profession you lack stays out, and learning it scores the pool again", function()
    local o = { levelPicks = { [1] = 2 }, ranked = { [1] = { 1 } }, worth = { [1] = 1, [2] = 9 }, hidden = { [2] = true } }
    o.list = { id = 1, auto = true, slots = {}, extra = {} }
    local m = Fixture(o)
    m.B.ListChanged()
    m.timers[1]()
    assert(o.list.slots[1] == 1 and not o.list.extra[1], "the next best moves up")
    o.onSetting("bisOtherProfessions")
    local skills = m.frames[2]
    assert(skills and skills.events.SKILL_LINES_CHANGED and o.reads == 1, "listens while it is on")
    m.timers[2]()
    local queued = #m.timers
    skills.script(skills, "SKILL_LINES_CHANGED")
    assert(#m.timers == queued, "a skill-up that changes no profession refills nothing")
    o.hidden, o.professionsChanged = {}, true
    skills.script(skills, "SKILL_LINES_CHANGED")
    assert(#m.timers == queued + 1, "a new profession queues a refill")
    m.timers[#m.timers]()
    assert(o.list.slots[1] == 2 and o.list.extra[1][1] == 1, "the profession's gear is back on top")
end)

Case("Ring 2 skips Ring 1's pick, and a worn ring counts for either", function()
    local m = Fixture({ worn = { [12] = 12 }, ranked = { [11] = { 10, 11 } }, worth = { [10] = 2, [11] = 1, [12] = 5 } })
    local picks = m.Auto.Build(m.spec)
    assert(picks[11][1] == 12 and picks[12][1] == 10, Join(picks[11]) .. " / " .. Join(picks[12]))
end)

Case("trinkets go in sim order, those the sim did not rank after them by weights", function()
    local m = Fixture({ level = 20, trinkets = { 32, 31, 33 }, ranked = { [13] = { 30 } }, req = { [32] = 60 },
        worth = { [30] = 9, [31] = 1, [32] = 2, [33] = 0 } })
    local picks = m.Auto.Build(m.spec)
    assert(Join(picks[13]) == "31,33,30", Join(picks[13]))
    assert(picks[14][1] == 33, "Trinket 2 skips Trinket 1's pick")
    m = Fixture({ ranked = { [13] = { 30, 31 } }, worth = { [30] = 1, [31] = 2 } })
    assert(Join(m.Auto.Build(m.spec)[13]) == "31,30", "no sim order: by weights")
end)

Case("a sim trinket from the other side's quest is never picked", function()
    local m = Fixture({ trinkets = { 32, 31, 33 }, otherSide = { [32] = true },
        worth = { [31] = 1, [32] = 9, [33] = 0 } })
    local picks = m.Auto.Build(m.spec)
    assert(Join(picks[13]) == "31,33", Join(picks[13]))
end)

Case("a two-hander wins only when it beats a one-hander and the best off hand together", function()
    local m = Fixture({ ranked = { [16] = { 20, 21 }, [17] = { 22 } }, worth = { [20] = 3, [21] = 5, [22] = 3 } })
    local picks = m.Auto.Build(m.spec)
    assert(picks[16][1] == 20 and picks[17][1] == 22, Join(picks[16]))
    m = Fixture({ ranked = { [16] = { 20, 21 }, [17] = { 22 } }, worth = { [20] = 3, [21] = 7, [22] = 3 } })
    assert(m.Auto.Build(m.spec)[16][1] == 21)
end)

Case("a two-hander as the main hand's pick leaves the off hand empty", function()
    local m = Fixture({ ranked = { [16] = { 20, 21 }, [17] = { 22 } }, worth = { [20] = 3, [21] = 7, [22] = 3 } })
    local picks = m.Auto.Build(m.spec)
    assert(picks[16][1] == 21 and #picks[17] == 0, Join(picks[17]))
end)

Case("an item not loaded yet is asked for and waited on, not picked", function()
    local m = Fixture({ ranked = { [1] = { 1, 2 } }, worth = { [1] = 1, [2] = 9 }, loading = { [2] = true } })
    local picks, waiting = m.Auto.Build(m.spec)
    assert(waiting and m.requested[2] and Join(picks[1]) == "1")
end)

Case("filling leaves a kept slot as you set it, and says when nothing changed", function()
    local list = { auto = true, slots = { [1] = 1 }, extra = {}, kept = { [1] = true } }
    local m = Fixture({ list = list, ranked = { [1] = { 1, 2 }, [11] = { 10 } }, worth = { [1] = 1, [2] = 9, [10] = 1 } })
    assert(m.Auto.Fill(list) == true)
    assert(list.slots[1] == 1 and list.extra[1] == nil, "kept slot untouched")
    assert(list.slots[11] == 10)
    assert(m.Auto.Fill(list) == false, "the same picks again are no change")
end)

Case("a worn item not loaded yet is asked for and waited on too", function()
    local m = Fixture({ worn = { [1] = 3 }, ranked = { [1] = { 1 } }, worth = { [1] = 1, [3] = 5 }, loading = { [3] = true } })
    local _, waiting = m.Auto.Build(m.spec)
    assert(waiting and m.requested[3] and m.frame.events.GET_ITEM_INFO_RECEIVED)
end)

Case("only an awaited item the server sends wakes it; a refused one does not", function()
    local m = Fixture({ ranked = { [1] = { 1, 2 } }, worth = { [1] = 1, [2] = 9 }, loading = { [2] = true } })
    m.Auto.Build(m.spec)
    m.frame.script(m.frame, "GET_ITEM_INFO_RECEIVED", 2, false)
    m.frame.script(m.frame, "GET_ITEM_INFO_RECEIVED", 99, true)
    assert(#m.timers == 0, "refused or unawaited: nothing queued")
    m.frame.script(m.frame, "GET_ITEM_INFO_RECEIVED", 2, true)
    assert(#m.timers == 1)
end)

Case("a gear change ranks what you wear against the pool already scored; a level up or an item arriving scores it again", function()
    local o = { ranked = { [1] = { 1, 2 } }, worth = { [1] = 1, [2] = 2, [3] = 5, [4] = 9 },
        loading = { [4] = true }, weights = { str = 1 } }
    o.ranked[1][3] = 4
    local m = Fixture(o)
    m.Auto.Build(m.spec)
    local gathers = o.gathers
    o.worn = { [1] = 3 }
    assert(Join(m.Auto.Build(m.spec)[1]) == "3,2,1", "the worn item competes")
    o.worn = nil
    assert(Join(m.Auto.Build(m.spec)[1]) == "2,1", "taken off: gone from the picks")
    assert(o.gathers == gathers, "gear changes did not gather the pool again")
    o.loading[4] = nil
    m.frame.script(m.frame, "GET_ITEM_INFO_RECEIVED", 4, true)
    assert(Join(m.Auto.Build(m.spec)[1]) == "4,2,1", "the arrived item is scored")
    assert(o.gathers > gathers)
    gathers = o.gathers
    o.level = 21
    m.Auto.Build(m.spec)
    assert(o.gathers > gathers, "a level up gathers again")
    gathers = o.gathers
    o.dualWield = true
    m.Auto.Build(m.spec)
    assert(o.gathers > gathers, "learning to dual wield gathers again")
end)

Case("switching to another Auto list refills it", function()
    local o = { ranked = { [1] = { 1 } }, worth = { [1] = 1 } }
    o.list = { id = 1, auto = true, slots = {}, extra = {} }
    local m = Fixture(o)
    m.B.ListChanged()
    assert(#m.timers == 1 and m.frame.events.PLAYER_LEVEL_UP and m.frame.events.LEARNED_SPELL_IN_SKILL_LINE)
    m.timers[1]()
    o.list = { id = 2, auto = true, slots = {}, extra = {} }
    m.B.ListChanged()
    assert(#m.timers == 2, "a second Auto list is refilled")
    m.timers[2]()
    assert(o.list.slots[1] == 1)
    o.list = { id = 3, slots = {}, extra = {} }
    m.B.ListChanged()
    assert(not m.frame.events.PLAYER_LEVEL_UP, "an own list stops the listening")
end)

Case("with no raid list out, the raid drops and pre-raid picks are ranked by the weights, level aside", function()
    local m = Fixture({ level = 20, req = { [4] = 60 }, preRaid = { [1] = 1, [11] = 10, [16] = 20, [17] = 22 },
        preExtra = { [1] = { 2 } }, raidDrops = { [1] = { 4, 3 }, [12] = { 11 }, [16] = { 21 } },
        worth = { [1] = 2, [2] = 1, [3] = 3, [4] = 9, [10] = 1, [11] = 5, [20] = 3, [21] = 7, [22] = 3 } })
    local slots, extra, loading = m.Auto.Raid("holy-paladin")
    assert(slots[1] == 4 and Join(extra[1]) == "3,1" and #loading == 0, Join(extra[1]))
    assert(slots[11] == 10 and slots[12] == 11, "Ring 2 has the raid ring, Ring 1 the pre-raid one")
    assert(slots[16] == 21 and slots[17] == nil, "a two-hander that beats both hands leaves the off hand empty")
    m = Fixture({ preRaid = { [1] = 1 }, raidDrops = { [1] = { 4 } }, worth = { [1] = 2, [4] = 9 }, loading = { [4] = true } })
    local _
    slots, _, loading = m.Auto.Raid("holy-paladin")
    assert(slots[1] == 1 and loading[1] == 4 and m.requested[4], "an item not loaded yet is asked for, the rest shown")
    assert(Fixture({ worth = {} }).Auto.Raid("holy-paladin") == nil, "no pre-raid list, no raid list")
end)

-- Head 2 and rings 11 and 12 are worth the most each, and together carry 15% hit.
local function HitFixture(o)
    o.ranked, o.weights = { [1] = { 1, 2 }, [11] = { 10, 11, 12 } }, { str = 1, hit = 2 }
    o.ranked[12] = o.ranked[11]
    o.worth = { [1] = 10, [2] = 4, [10] = 8, [11] = 2, [12] = 1 }
    o.hit = { [2] = 5, [11] = 5, [12] = 5 }
    return Fixture(o)
end

Case("hit past the cap is not stacked: the set keeps what fits where it costs least", function()
    local m = HitFixture({ room = 15 })
    local picks = m.Auto.Build(m.spec)
    assert(Join(picks[1]) == "2,1" and Join(picks[11]) == "11,12,10" and picks[12][1] == 12, "under the cap: all of it")
    m = HitFixture({ room = 5 })
    picks = m.Auto.Build(m.spec)
    assert(Join(picks[1]) == "1,2", Join(picks[1]))
    assert(picks[11][1] == 10 and picks[12][1] == 11, "one hit ring fills it")
    m = HitFixture({ room = 0 })
    picks = m.Auto.Build(m.spec)
    assert(picks[1][1] == 1 and picks[11][1] == 10 and picks[12][1] == 11, "at the cap already: by the other stats")
    m = HitFixture({ room = 5 })
    m.weights.hit, m.weights.shit = nil, 2
    picks = m.Auto.Build(m.spec)
    assert(picks[1][1] == 1 and picks[11][1] == 10 and picks[12][1] == 11, "spell hit has its own cap")
end)

Case("a talent change moves the room under the cap, so the list is filled again", function()
    local o = { room = 15, list = { id = 1, auto = true, slots = {}, extra = {} } }
    local m = HitFixture(o)
    m.B.ListChanged()
    m.timers[1]()
    assert(o.list.slots[1] == 2)
    o.room = 5
    m.frame.script(m.frame, "TRAIT_CONFIG_UPDATED")
    m.timers[2]()
    assert(o.list.slots[1] == 1 and m.frame.events.TRAIT_CONFIG_UPDATED and m.frame.events.ACTIVE_TALENT_GROUP_CHANGED)
end)

Case("a worn item's hit fills the cap too", function()
    local o = { room = 5, worn = { [1] = 3 }, ranked = { [11] = { 10, 11, 13 }, [12] = { 10, 11, 13 } },
        weights = { str = 1, hit = 2 }, worth = { [3] = 20, [10] = 8, [11] = 2, [13] = 7 }, hit = { [3] = 5, [11] = 5 } }
    local m = Fixture(o)
    local picks = m.Auto.Build(m.spec)
    assert(picks[1][1] == 3 and picks[11][1] == 10 and picks[12][1] == 13, Join(picks[11]))
    o.worn = nil
    assert(m.Auto.Build(m.spec)[11][1] == 11, "taken off: the ring's hit counts again")
end)

Case("two weapons have their own cap, so a two-hander wins when their hit does not count", function()
    local o = { room = 8, dualRoom = 27, ranked = { [16] = { 20, 21, 24 }, [17] = { 20, 24 } },
        weights = { str = 1, hit = 1 }, worth = { [20] = 5, [24] = 5, [21] = 22 }, hit = { [20] = 10, [24] = 10 } }
    local m = Fixture(o)
    local picks = m.Auto.Build(m.spec)
    assert(picks[16][1] == 20 and picks[17][1] == 24, "20% hit is under 27%")
    o.dualRoom = 8
    picks = m.Auto.Build(m.spec)
    assert(picks[16][1] == 21 and #picks[17] == 0, Join(picks[16]))
end)

Case("a slot you changed yourself fills the cap with your item, not with the pick it replaced", function()
    local function List(id) return { auto = true, slots = { [1] = id }, extra = {}, kept = { [1] = true } } end
    local o = { room = 5, worth = { [10] = 8, [11] = 2, [13] = 7, [1] = 1, [2] = 1, [3] = 30 }, hit = { [2] = 5, [11] = 5, [3] = 5 },
        ranked = { [1] = { 3 }, [11] = { 10, 11, 13 }, [12] = { 10, 11, 13 } }, weights = { str = 1, hit = 2 } }
    o.list = List(2)
    local m = Fixture(o)
    m.Auto.Fill(o.list)
    assert(o.list.slots[1] == 2 and o.list.slots[11] == 10 and o.list.slots[12] == 13, "your 5% hit head fills it")
    o.list = List(1)
    m.Auto.Fill(o.list)
    assert(o.list.slots[1] == 1 and o.list.slots[11] == 11, "your head has no hit, so the ring's counts")
    o.loading, o.list = { [4] = true }, List(4)
    m = Fixture(o)
    m.Auto.Fill(o.list)
    assert(m.requested[4] and m.frame.events.GET_ITEM_INFO_RECEIVED, "yours not loaded yet: waited on")
end)

Case("a ring you keep in Ring 2 is not picked for Ring 1 too", function()
    local o = { room = 5, ranked = { [1] = { 1, 2 }, [11] = { 10, 11 }, [12] = { 10, 11 } }, weights = { str = 1, hit = 2 },
        worth = { [1] = 5, [2] = 4, [10] = 8, [11] = 9 }, hit = { [2] = 2, [11] = 3 } }
    o.list = { auto = true, slots = { [12] = 11 }, extra = {}, kept = { [12] = true } }
    local m = Fixture(o)
    m.Auto.Fill(o.list)
    assert(o.list.slots[11] == 10 and o.list.slots[12] == 11, tostring(o.list.slots[11]))
    assert(o.list.slots[1] == 2, "its 3% counts once, which leaves room for the head's 2%")
end)

Case("a main hand is weighed with the off hand you keep, none included", function()
    local function Filled(slots, worth)
        local o = { ranked = { [16] = { 20, 21 }, [17] = { 22 } }, worth = worth }
        o.list = { auto = true, slots = slots, extra = {}, kept = { [17] = true } }
        Fixture(o).Auto.Fill(o.list)
        return o.list.slots
    end
    assert(Filled({}, { [20] = 5, [21] = 8, [22] = 5 })[16] == 21, "you emptied it, so the best off hand is no help")
    assert(Filled({ [17] = 24 }, { [20] = 5, [21] = 8, [22] = 1, [24] = 4 })[16] == 20, "yours counts, ranked or not")
end)

Case("an off-hand weapon you keep counts only where it can be used", function()
    local function Filled(dualWield, offs)
        local o = { dualWield = dualWield, ranked = { [16] = { 20, 21 }, [17] = offs },
            worth = { [20] = 15, [21] = 30, [22] = 1, [24] = 20 } }
        o.list = { auto = true, slots = { [17] = 24 }, extra = {}, kept = { [17] = true } }
        Fixture(o).Auto.Fill(o.list)
        assert(o.list.slots[17] == 24, "yours stays on the list")
        return o.list.slots[16]
    end
    assert(Filled(true, { 22 }) == 20, "dual wielding: the pair beats the two-hander")
    assert(Filled(false, { 22 }) == 21, "no Dual Wield: the two-hander")
    assert(Filled(true, nil) == 21, "a spec with no off hand: the two-hander")
    local o = { dualWield = true, room = 5, dualRoom = 20, weights = { str = 1, hit = 1 },
        ranked = { [16] = { 20, 21 } }, worth = { [20] = 15, [21] = 12, [24] = 20 }, hit = { [21] = 18 } }
    o.list = { auto = true, slots = { [17] = 24 }, extra = {}, kept = { [17] = true } }
    Fixture(o).Auto.Fill(o.list)
    assert(o.list.slots[16] == 21, "a spec with no off hand, past the hit cap: still the two-hander")
    o = { dualWield = false, ranked = { [16] = { 20, 24 } }, worth = { [20] = 5, [24] = 9 } }
    o.list = { auto = true, slots = { [17] = 24 }, extra = {}, kept = { [17] = true } }
    Fixture(o).Auto.Fill(o.list)
    assert(o.list.slots[16] == 24, "no Dual Wield: the same weapon is free for the main hand")
end)

Case("an off-hand weapon you can't use neither fills nor raises the hit cap", function()
    local function Head(dualWield, worth, hit)
        local o = { dualWield = dualWield, room = 5, dualRoom = 20, weights = { str = 1, hit = 2 },
            ranked = { [1] = { 1, 2 }, [16] = { 20 }, [17] = { 22 } }, worth = worth, hit = hit }
        o.list = { auto = true, slots = { [17] = 24 }, extra = {}, kept = { [17] = true } }
        Fixture(o).Auto.Fill(o.list)
        return o.list.slots[1]
    end
    local worth, hit = { [1] = 20, [2] = 5, [20] = 5, [24] = 1 }, { [2] = 10 }
    assert(Head(true, worth, hit) == 2, "dual wielding: room for all 10%")
    assert(Head(false, worth, hit) == 1, "no Dual Wield: only 5% of it counts")
    worth, hit = { [1] = 10, [2] = 5, [20] = 5, [24] = 1 }, { [2] = 5, [24] = 5 }
    assert(Head(false, worth, hit) == 2, "its own 5% takes none of the room")
end)

Case("a two-hander you keep leaves the off hand empty", function()
    local o = { ranked = { [16] = { 20 }, [17] = { 22 } }, worth = { [20] = 5, [21] = 1, [22] = 5 } }
    o.list = { auto = true, slots = { [16] = 21, [17] = 22 }, extra = {}, kept = { [16] = true } }
    Fixture(o).Auto.Fill(o.list)
    assert(o.list.slots[16] == 21 and o.list.slots[17] == nil)
end)

Case("filled while your stats are secret, the list is filled again once that lifts", function()
    local o = { room = 15, secret = true, list = { id = 1, auto = true, slots = {}, extra = {} } }
    local m = HitFixture(o)
    m.B.ListChanged()
    m.timers[1]()
    assert(o.list.slots[1] == 2 and m.frame.events.ADDON_RESTRICTION_STATE_CHANGED)
    o.secret, o.room = false, 5
    m.frame.script(m.frame, "ADDON_RESTRICTION_STATE_CHANGED")
    m.timers[2]()
    assert(o.list.slots[1] == 1 and not m.frame.events.ADDON_RESTRICTION_STATE_CHANGED, "then no longer listened for")
end)

local function Set(items, ...) return { items = items, bonuses = { ... } } end
local function Bonus(pieces, str) return { pieces = pieces, stats = str and { str = str }, more = not str or nil } end

-- Heads 1 (10) and 2 (8), rings 10 (8), 11 (6) and 12 (5).
local function SetFixture(sets, o)
    o = o or {}
    o.sets = sets
    o.ranked = { [1] = { 1, 2 }, [11] = { 10, 11, 12 }, [12] = { 10, 11, 12 } }
    o.worth = { [1] = 10, [2] = 8, [3] = 9, [10] = 8, [11] = 6, [12] = 5 }
    return Fixture(o)
end

local function Rings(picks)
    return math.min(picks[11][1], picks[12][1]) .. "," .. math.max(picks[11][1], picks[12][1])
end

Case("a set is picked when its bonus is worth more than what its pieces replace", function()
    local m = SetFixture({ Set({ 2, 12 }, Bonus(2, 4)) })
    local picks = m.Auto.Build(m.spec)
    assert(Join(picks[1]) == "2,1", "the pieces first, the best without them as the backup: " .. Join(picks[1]))
    assert(Rings(picks) == "10,12", Rings(picks))
    m = SetFixture({ Set({ 2, 12 }, Bonus(2, 2)) })
    picks = m.Auto.Build(m.spec)
    assert(Join(picks[1]) == "1,2" and Rings(picks) == "10,11", "it costs 3 and gives 2")
end)

Case("a set's ring takes the place of the weaker ring", function()
    local m = SetFixture({ Set({ 2, 12, 20 }, Bonus(2, 3.5)) })
    m.spec.slots[16] = { 20, 24 }
    m.worth[20], m.worth[24] = 3, 5
    local picks = m.Auto.Build(m.spec)
    assert(Rings(picks) == "10,12" and picks[1][1] + picks[16][1] == 26, "the ring costs 1, the head or the weapon 2")
end)

Case("your best ring is a piece that costs nothing, and the other takes the weaker slot", function()
    local m = SetFixture({ Set({ 2, 10, 12 }, Bonus(2, 5)) })
    local picks = m.Auto.Build(m.spec)
    assert(Rings(picks) == "10,12" and picks[1][1] == 1, "the second ring costs 1, the head 2")
end)

Case("a bonus that is no stats picks nothing", function()
    local m = SetFixture({ Set({ 2, 12 }, Bonus(2)) })
    local picks = m.Auto.Build(m.spec)
    assert(Join(picks[1]) == "1,2" and Rings(picks) == "10,11")
end)

Case("a later bonus is reached past one that does not pay on its own", function()
    local m = SetFixture({ Set({ 2, 11, 12 }, Bonus(2, 1), Bonus(3, 9)) })
    local picks = m.Auto.Build(m.spec)
    assert(picks[1][1] == 2 and Rings(picks) == "11,12", "both rings are its pieces")
end)

Case("two sets are worn together, the second not in the first's slots", function()
    local m = Fixture({ sets = { Set({ 2, 11 }, Bonus(2, 5)), Set({ 3, 31, 20 }, Bonus(2, 5)) },
        ranked = { [1] = { 1, 2, 3 }, [11] = { 10, 11 }, [12] = { 10, 11 }, [13] = { 30, 31, 32 }, [16] = { 24, 20 } },
        worth = { [1] = 10, [2] = 8, [3] = 9.5, [10] = 8, [11] = 6, [30] = 9, [32] = 8, [31] = 7, [24] = 5, [20] = 4 } })
    local picks = m.Auto.Build(m.spec)
    assert(picks[1][1] == 2 and Rings(picks) == "10,11", "the first set: " .. picks[1][1])
    assert(picks[16][1] == 20 and (picks[13][1] == 31 or picks[14][1] == 31), "the second beside it")
end)

Case("a slot you changed yourself counts as a piece of its set", function()
    local sets = { Set({ 2, 12 }, Bonus(2, 4)) }
    local function Filled(head)
        local o = { list = { auto = true, slots = { [1] = head }, extra = {}, kept = { [1] = true } } }
        SetFixture(sets, o).Auto.Fill(o.list)
        return math.min(o.list.slots[11], o.list.slots[12]) .. "," .. math.max(o.list.slots[11], o.list.slots[12])
    end
    assert(Filled(2) == "10,12", "one piece kept, the ring completes it")
    assert(Filled(3) == "10,11", "your head is no piece, and one ring is no bonus")
end)

Case("a ring you keep is no piece for the other ring slot", function()
    local function Filled(slot, id, set)
        local o = { list = { auto = true, slots = { [slot] = id }, extra = {}, kept = { [slot] = true } } }
        SetFixture({ set }, o).Auto.Fill(o.list)
        return o.list.slots
    end
    local slots = Filled(11, 10, Set({ 10, 12 }, Bonus(2, 50)))
    assert(slots[11] == 10 and slots[12] == 12, "the set's other ring: " .. slots[12])
    slots = Filled(12, 10, Set({ 2, 10 }, Bonus(2, 50)))
    assert(slots[12] == 10 and slots[11] == 11 and slots[1] == 2, "its head, and the best ring left: " .. slots[11])
    slots = Filled(12, 12, Set({ 12, 13 }, Bonus(2, 50)))
    assert(slots[11] == 10, "no second piece to be had: " .. slots[11])
end)

Case("with one ring kept, a set's ring is priced against the other slot's best", function()
    local o = { list = { auto = true, slots = { [11] = 13 }, extra = {}, kept = { [11] = true } } }
    local m = SetFixture({ Set({ 2, 12, 20 }, Bonus(2, 4.5)) }, o)
    m.spec.slots[16] = { 20, 24 }
    m.worth[20], m.worth[24] = 3, 5
    m.Auto.Fill(o.list)
    local slots = o.list.slots
    assert(slots[1] == 2 and slots[16] == 20 and slots[12] == 10, "the head and the weapon cost 4, the ring 3 more")
end)

-- Beside SetFixture's: a one-hander (3) and an off hand (4) under a two-hander (12).
local function TwoHandFixture(set, o)
    local m = SetFixture({ set }, o)
    m.spec.slots[16], m.spec.slots[17] = { 20, 21 }, { 22 }
    m.worth[20], m.worth[21], m.worth[22] = 3, 12, 4
    return m
end

Case("under a two-hander, a set's off hand takes no place of its other pieces", function()
    local m = TwoHandFixture(Set({ 2, 12, 22 }, Bonus(2, 5)))
    local picks = m.Auto.Build(m.spec)
    assert(picks[1][1] == 2 and Rings(picks) == "10,12" and picks[16][1] == 21, "head and ring: " .. picks[1][1])
    m = TwoHandFixture(Set({ 2, 12, 20, 22 }, Bonus(3, 50)))
    picks = m.Auto.Build(m.spec)
    assert(picks[16][1] == 20 and picks[17][1] == 22, "both weapons where the bonus pays for them")
    m = TwoHandFixture(Set({ 2, 22 }, Bonus(2, 10)))
    picks = m.Auto.Build(m.spec)
    assert(picks[1][1] == 2 and picks[16][1] == 20 and picks[17][1] == 22, "the off hand beside the best one-hander")
    local o = { list = { auto = true, slots = { [16] = 21 }, extra = {}, kept = { [16] = true } } }
    TwoHandFixture(Set({ 2, 12, 22 }, Bonus(2, 5)), o).Auto.Fill(o.list)
    local slots = o.list.slots
    assert(slots[1] == 2 and (slots[11] == 12 or slots[12] == 12), "a two-hander you keep: no off hand to offer")
end)

Case("an off hand you keep is no piece while a two-hander is the pick", function()
    local o = { list = { auto = true, slots = { [17] = 22 }, extra = {}, kept = { [17] = true } } }
    local m = TwoHandFixture(Set({ 2, 12, 22 }, Bonus(2, 5)), o)
    m.Auto.Fill(o.list)
    local slots = o.list.slots
    assert(slots[16] == 21 and slots[1] == 2 and (slots[11] == 12 or slots[12] == 12), "head and ring: " .. slots[1])
end)

Case("a set you wear stays while it is worth more than the best single pieces", function()
    local o = { worn = { [1] = 3, [11] = 13 } }
    local m = SetFixture({ Set({ 3, 13 }, Bonus(2, 4)) }, o)
    o.worth[13] = 5
    local picks = m.Auto.Build(m.spec)
    assert(picks[1][1] == 3 and Rings(picks) == "10,13", Rings(picks))
    o.worn = nil
    picks = m.Auto.Build(m.spec)
    assert(picks[1][1] == 1 and Rings(picks) == "10,11", "taken off: gone from the picks")
end)

Case("a pair of weapons counts its bonus against a two-hander", function()
    local function Main(bonus)
        local m = Fixture({ sets = { Set({ 20, 24 }, Bonus(2, bonus)) }, ranked = { [16] = { 20, 21, 24 }, [17] = { 20, 24 } },
            worth = { [20] = 5, [24] = 4, [21] = 12 } })
        local picks = m.Auto.Build(m.spec)
        return picks[16][1], picks[17][1]
    end
    assert(Main(2) == 21, "9 and a bonus of 2 against 12")
    local main, off = Main(4)
    assert(main + off == 44, "9 and a bonus of 4")
end)

Case("a set's hit fills the cap, and only what fits under it counts", function()
    local function Head(room)
        local m = SetFixture({ { items = { 2, 12 }, bonuses = { { pieces = 2, stats = { hit = 3 } } } } },
            { room = room, weights = { str = 1, hit = 2 } })
        return m.Auto.Build(m.spec)[1][1]
    end
    assert(Head(3) == 2, "3% is worth 6 and costs 3")
    assert(Head(1) == 1, "only 1% of it fits")
end)

Case("past the hit cap, a set that only swaps hit away does not end the search", function()
    local o = { room = 5, sets = { Set({ 1, 13 }, Bonus(2, 1)) } }
    local m = HitFixture(o)
    table.insert(o.ranked[11], 13)
    o.worth[13] = 1
    local picks = m.Auto.Build(m.spec)
    assert(picks[1][1] == 1 and Rings(picks) == "10,11", Rings(picks))
end)

Case("a spec whose ranking has no off hand gets none, worn or not", function()
    local m = Fixture({ worn = { [17] = 24 }, ranked = { [16] = { 20, 21, 24 } }, worth = { [20] = 5, [21] = 7, [24] = 5 } })
    local picks = m.Auto.Build(m.spec)
    assert(picks[16][1] == 21 and #picks[17] == 0, Join(picks[16]))
end)

print(("bis auto: %d cases passed"):format(count))
