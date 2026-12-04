-- Run with Lua 5.1 from the repository root: the Training Planner's Pet Abilities (Data/TrainingPetAbilities.lua,
-- PetAbilities.lua) against stubs: the data's shape, off and free by default, what Beast Training, a pet trainer
-- and the learned message record, and each ability's state.
local Load = dofile("Tools/regression/load_files.lua")

local checks = 0
local function check(label, value) assert(value, label); checks = checks + 1 end

local SECRET = {}
local GENERAL, PET = 0, 3
local LEARNED = "You have learned a new spell: %s."

local STAMINA_1, STAMINA_2, STAMINA_3, STAMINA_4 = 4187, 4188, 4189, 4190
local ARMOR_1, ARMOR_2, ARMOR_3 = 24545, 24549, 24550
local FIRE_1 = 23992
local BITE = 17253
local FIREBALL = 133

local function Link(spell)
    return ("|cff71d5ff|Hspell:%d:0|h[Spell]|h|r"):format(spell)
end

-- A hunter (or `class`) of `level`, with `settings` saved. `state.trainer` is the open trainer window:
-- { type, services = { { spell, kind, cost } } }. Every file loads as the game would; Login fires
-- PLAYER_LOGIN on the boot frames.
local function Fixture(o)
    local state = { level = o.level or 20, guid = "Player-1-Me", settings = o.settings or {} }
    local frames, listeners = {}, {}
    local changes = 0
    local account = {}
    local S = {}
    function S.Get(key)
        local v = state.settings[key]
        if v == nil then return S.defaults[key] end
        return v
    end
    function S.Set(key, v)
        state.settings[key] = v
        for _, fn in ipairs(listeners) do fn(key) end
    end
    function S.OnChange(fn) listeners[#listeners + 1] = fn end
    local ns = {
        L = dofile("Tools/regression/locale_stub.lua").L, TrainingData = {},
        AccountSettings = function() return account end,
        CharKey = function() return "Me-Realm" end, RealmName = function() return "Realm" end,
        Apply = function() end,
        UI = {
            ModuleSettings = function(_, defaults) S.defaults = defaults; return S end,
            RefreshPage = function() changes = changes + 1 end,
        },
    }
    function ns.OnApply(fn) local was = ns.Apply ns.Apply = function(...) was(...) fn(...) end end
    local function Service(i) return state.trainer.services[i] end
    local env = setmetatable({
        NaowhForever = ns,
        CreateFrame = function()
            local f = { scripts = {}, events = {} }
            function f:SetScript(k, fn) self.scripts[k] = fn end
            function f:RegisterEvent(e) self.events[e] = true end
            function f:UnregisterEvent(e) self.events[e] = nil end
            function f:UnregisterAllEvents() self.events = {} end
            frames[#frames + 1] = f
            return f
        end,
        Enum = { TrainerType = { General = GENERAL, Pet = PET } },
        ERR_LEARN_SPELL_S = LEARNED,
        issecretvalue = function(v) return v == SECRET end,
        UnitClass = function() return "Hunter", o.class or "HUNTER", 3 end,
        UnitLevel = function() return state.level end,
        UnitName = function() return "Me" end,
        UnitGUID = function() return state.guid end,
        UNKNOWNOBJECT = "Unknown",
        C_Spell = { GetSpellName = function(spell) return spell end },
        IsTradeskillTrainer = function() return state.trainer.tradeskill == true end,
        C_Trainer = { GetTrainerType = function() return state.trainer.type end },
        GetNumTrainerServices = function() return #state.trainer.services end,
        C_TooltipInfo = { GetTrainerService = function(i) return { id = Service(i)[1] } end },
        GetTrainerServiceCost = function(i) return Service(i)[3] end,
        GetTrainerServiceTypeFilter = function(kind) return not (state.trainer.hidden or {})[kind] end,
    }, { __index = _G })
    env._G = env
    Load({ "Core/Features.lua", "Shared/Shared.lua" }, env)
    local dir = "NaowhForever_Training/"
    Load({ dir .. "Training.lua", dir .. "Constants.lua", dir .. "Data/TrainingPetAbilities.lua", dir .. "Plan.lua" }, env)
    local Training = ns.Training
    Training.Followed = function() return nil end
    Training.ServiceInfo = function(i) return "Service", Service(i)[2] end
    Load({ dir .. "PetAbilities.lua" }, env)
    Training.OnChange(function() changes = changes + 1 end)
    local t = { ns = ns, Training = Training, P = Training.PetAbilities, state = state, account = account, S = S }
    function t.Login()
        for _, f in ipairs(frames) do
            if f.events.PLAYER_LOGIN then f.scripts.OnEvent(f, "PLAYER_LOGIN") end
        end
    end
    function t.Fire(event, ...)
        for _, f in ipairs(frames) do
            if f.events[event] then f.scripts.OnEvent(f, event, ...) end
        end
    end
    function t.Open(trainer)
        state.trainer = trainer
        t.Fire("TRAINER_SHOW")
    end
    function t.Listening()
        local out = {}
        for _, f in ipairs(frames) do
            for e in pairs(f.events) do out[#out + 1] = e end
        end
        table.sort(out)
        return table.concat(out, " ")
    end
    function t.Changes() return changes end
    function t.State(spell)
        for _, entry in ipairs(t.P.List()) do
            if entry[2] == spell then return t.P.State(entry, state.level) end
        end
    end
    function t.Price(spell)
        local prices = Training.Prices()
        return prices and prices[spell]
    end
    return t
end

-------------------------------------------------------------------------------
--  The data
-------------------------------------------------------------------------------
do
    local ns = {}
    local env = setmetatable({ NaowhForever = ns }, { __index = _G })
    env._G = env
    Load({ "NaowhForever_Training/Data/TrainingPetAbilities.lua" }, env)
    local spells, last = {}, 0
    for _, entry in ipairs(ns.TrainingPetAbilities) do
        local level, spell, cost = entry[1], entry[2], entry[3]
        check(("ability %d: a level from 1 to 60"):format(spell), level >= 1 and level <= 60)
        check(("ability %d: a price"):format(spell), cost > 0)
        check("the abilities are in level order", level >= last)
        check(("ability %d is listed once"):format(spell), not spells[spell])
        check(("ability %d: the rank before is an earlier one"):format(spell), entry.needs == nil or spells[entry.needs])
        spells[spell], last = true, level
    end
    check("every rank a pet trainer sells is listed", #ns.TrainingPetAbilities == 45)
end

-------------------------------------------------------------------------------
--  Off and free by default
-------------------------------------------------------------------------------
do
    local t = Fixture({})
    t.Login()
    check("off by default", t.S.Get("petAbilities") == false and not t.P.On())
    check("off: nothing listens", t.Listening() == "")

    t = Fixture({ class = "MAGE", settings = { petAbilities = true } })
    t.Login()
    check("on for a mage: nothing listens", t.Listening() == "")
end

-------------------------------------------------------------------------------
--  What the trainer windows and the learned message record
-------------------------------------------------------------------------------
do
    local t = Fixture({ settings = { petAbilities = true } })
    t.Login()
    check("on: it listens for trainer windows only", t.Listening() == "TRAINER_CLOSED TRAINER_SHOW TRAINER_UPDATE")
    check("nothing is recorded yet", not t.P.Seen())
    check("an ability you are old enough for reads unknown", t.State(STAMINA_1) == "unknown")
    t.state.level = 18
    check("one two levels up is soon", t.State(FIRE_1) == "soon")
    check("one further up is later", t.State(STAMINA_4) == "later")
    t.state.level = 20

    t.Open({ type = GENERAL, services = { { FIREBALL, "available", 100 } } })
    check("a trainer window listens for the learned message", t.Listening():find("CHAT_MSG_SYSTEM", 1, true))
    check("a class trainer records nothing", not t.P.Seen() and t.Price(FIREBALL) == nil)
    t.Fire("TRAINER_CLOSED")
    check("closing it stops listening for the message", not t.Listening():find("CHAT_MSG_SYSTEM", 1, true))

    t.Open({ type = PET, tradeskill = true, services = { { STAMINA_1, "available", 1 } } })
    check("a profession trainer records nothing", not t.P.Seen())

    t.Open({ type = PET, hidden = { used = true }, services = { { STAMINA_1, "available", 1 } } })
    check("a Beast Training hiding the used ones is not a check", not t.P.Seen())
    t.Open({ type = GENERAL, hidden = { used = true }, services = { { STAMINA_2, "available", 120 } } })
    t.Fire("CHAT_MSG_SYSTEM", LEARNED:format(Link(STAMINA_2)))
    check("nor is a pet trainer hiding them, or a learned message", not t.P.Seen() and t.Price(STAMINA_2) == 120)
    t.Fire("TRAINER_CLOSED")
    t.Training.Prices(true)[STAMINA_2] = nil

    local before = t.Changes()
    t.Open({ type = PET, services = {} })
    check("an empty Beast Training still counts as checked", t.P.Seen() and t.Changes() > before)
    check("then an ability you are old enough for is ready", t.State(STAMINA_1) == "now")
    check("and a rank whose rank before is unknown waits on it", t.State(STAMINA_2) == "rank")

    t.Open({ type = PET, services = { { STAMINA_2, "used", 5 }, { BITE, "available", 1 }, { SECRET, "used", 1 } } })
    check("an ability at Beast Training is known", t.State(STAMINA_2) == "learned")
    check("and so is the rank before it", t.State(STAMINA_1) == "learned")
    check("the next rank is ready", t.State(STAMINA_3) == "now")
    check("Beast Training's training points are not prices", t.Price(STAMINA_2) == nil)

    before = t.Changes()
    t.Fire("TRAINER_UPDATE")
    check("the same window again changes nothing", t.Changes() == before)

    t.Open({ type = GENERAL, services = { { ARMOR_1, "used", 10 }, { ARMOR_2, "available", 108 },
        { ARMOR_3, "unavailable", 360 } } })
    check("at a pet trainer the used ones are known", t.State(ARMOR_1) == "learned")
    check("the others are not", t.State(ARMOR_2) == "now" and t.State(ARMOR_3) == "rank")
    check("and its prices are kept", t.Price(ARMOR_2) == 108 and t.Price(ARMOR_3) == 360 and t.Price(ARMOR_1) == nil)

    t.Fire("CHAT_MSG_SYSTEM", SECRET)
    t.Fire("CHAT_MSG_SYSTEM", "You have unlearned " .. Link(ARMOR_2) .. ".")
    t.Fire("CHAT_MSG_SYSTEM", LEARNED:format(Link(FIREBALL)))
    check("other messages record nothing", t.State(ARMOR_2) == "now")
    t.Fire("CHAT_MSG_SYSTEM", LEARNED:format(Link(ARMOR_2)))
    check("the learned message records the ability", t.State(ARMOR_2) == "learned" and t.State(ARMOR_3) == "now")
    t.Fire("TRAINER_CLOSED")

    t.Training.SetIgnored(ARMOR_3, false, true)
    check("skipping an ability skips it", t.State(ARMOR_3) == "ignored")
    t.Training.SetIgnored(ARMOR_3, false, false)
    check("and restoring brings it back", t.State(ARMOR_3) == "now")

    t.state.guid = "Player-1-Alt"
    check("each character keeps its own", not t.P.Seen() and t.State(ARMOR_1) == "unknown")
    t.state.guid = "Player-1-Me"

    t.S.Set("petAbilities", false)
    check("off again: nothing listens", t.Listening() == "")
end

print(("test-training-pet-abilities: %d checks passed"):format(checks))
