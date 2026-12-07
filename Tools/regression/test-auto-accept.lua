-- Run with Lua 5.1 from the repository root: Auto Accept & Decline. Off, it listens to nothing; each toggle
-- registers only its own events. Summons wait for combat to end, resurrections wait the corpse delay and skip a
-- group caster in combat, strangers' invites and every duel are declined, and battlegrounds release unless a
-- self-resurrection is on offer.
local checks = 0
local function check(label, value) assert(value, label); checks = checks + 1 end

local function Read(path)
    local f = assert(io.open(path, "rb"))
    local s = f:read("*a"):gsub("\r\n", "\n"); f:close()
    return s
end

local values = { enabled = true, acceptSummons = false, acceptResurrects = false, acceptResurrectsAnyone = false,
    declineDuels = false, declineInvites = false, battlegroundRelease = false }
local S = {}
function S.Get(key) return values[key] end
function S.Set(key, value) values[key] = value end

local function Hook(owner, name, after)
    local before = owner[name]
    owner[name] = function(...)
        before(...)
        after(...)
    end
end

local card
local gamepad = false
local ns = {
    QoLSettings = S,
    Apply = function() end,
    GamepadStandDown = function() return gamepad end,
    GamepadFree = function() return not gamepad end,
    GamepadWhy = function() end,
    Shared = { Settings = { Page = function() return { Card = function(_, c) card = c end } end } },
}
function ns.OnApply(fn) Hook(ns, "Apply", fn) end

local SECRET = {}
local frame
local calls, hidden, timers = {}, {}, {}
local state = {
    combat = false, canTeleport = true, summonLeft = 0, skipStart = false, offerer = nil, delay = 0,
    party = {}, partyCombat = {}, friends = {}, guild = {}, applications = {}, instance = "none", noRelease = false,
    selfRes = {},
}
local function Call(name) return function() calls[name] = (calls[name] or 0) + 1 end end
local env = setmetatable({
    NaowhForever = ns,
    CreateFrame = function()
        local f = { events = {} }
        function f:RegisterEvent(e) self.events[e] = true end
        function f:UnregisterAllEvents() self.events = {} end
        function f:SetScript(_, fn) self.onEvent = fn end
        if not frame then frame = f end
        return f
    end,
    hooksecurefunc = Hook,
    issecretvalue = function(v) return v == SECRET end,
    Ambiguate = function(name) return (name:gsub("%-.*", "")) end,
    UnitAffectingCombat = function(unit)
        if unit == "player" then return state.combat end
        return state.partyCombat[unit]
    end,
    UnitInParty = function(name) return state.party[name] end,
    UnitInRaid = function() return nil end,
    IsInGuild = function() return true end,
    IsInInstance = function() return state.instance ~= "none", state.instance end,
    PlayerCanTeleport = function() return state.canTeleport end,
    C_SummonInfo = {
        GetSummonConfirmTimeLeft = function() return state.summonLeft end,
        IsSummonSkippingStartExperience = function() return state.skipStart end,
        ConfirmSummon = function() calls.summon = (calls.summon or 0) + 1; state.summonLeft = 0 end,
    },
    StaticPopup_Hide = function(which) hidden[which] = (hidden[which] or 0) + 1 end,
    ResurrectGetOfferer = function() return state.offerer end,
    GetCorpseRecoveryDelay = function() return state.delay end,
    AcceptResurrect = Call("resurrect"),
    C_Timer = { After = function(delay, fn) timers[#timers + 1] = { delay = delay, fn = fn } end },
    CancelDuel = Call("cancelDuel"),
    DeclineGroup = Call("declineGroup"),
    HasNoReleaseAura = function() return state.noRelease end,
    C_DeathInfo = { GetSelfResurrectOptions = function() return state.selfRes end },
    RepopMe = Call("release"),
    C_FriendList = { IsFriend = function(guid) return state.friends[guid] end },
    C_BattleNet = { GetGameAccountInfoByGUID = function() end },
    C_GuildInfo = { MemberExistsByName = function(name) return state.guild[name] end },
    C_LFGList = { GetApplications = function() return state.applications end },
}, { __index = _G })
env._G = env
local fn = assert(loadstring(Read("NaowhForever_QoL/Questing/AutoAccept.lua"), "AutoAccept"))
setfenv(fn, env)
fn()

local function Fire(event, ...) frame.onEvent(frame, event, ...) end
local function Count(name) return calls[name] or 0 end

check("the card lives on Questing & Group with a row per toggle", card.id == "autoAccept" and #card.rows == 6)
ns.Apply()
check("off, nothing is listened to", next(frame.events) == nil)

S.Set("acceptSummons", true)
check("Accept Summons listens to summons and leaving combat only",
    frame.events.CONFIRM_SUMMON and frame.events.PLAYER_REGEN_ENABLED and not frame.events.RESURRECT_REQUEST)
state.summonLeft = 120
Fire("CONFIRM_SUMMON", 0, false)
check("a summon out of combat is accepted and its popup hidden", Count("summon") == 1 and hidden.CONFIRM_SUMMON == 1)
state.summonLeft, state.combat = 120, true
Fire("CONFIRM_SUMMON", 0, false)
check("a summon in combat waits", Count("summon") == 1)
state.combat = false
Fire("PLAYER_REGEN_ENABLED")
check("and is accepted when combat ends", Count("summon") == 2)
Fire("PLAYER_REGEN_ENABLED")
check("leaving combat with no summon pending accepts nothing", Count("summon") == 2)
state.summonLeft, state.canTeleport = 120, false
Fire("CONFIRM_SUMMON", 0, false)
check("a summon the game will not let you take is left alone", Count("summon") == 2)
state.canTeleport, state.skipStart = true, true
Fire("CONFIRM_SUMMON", 0, true)
check("a summon that skips the starting area is left to you", Count("summon") == 2)
state.skipStart, state.summonLeft = false, 0
gamepad = true
ns.Apply()
check("under the gamepad style Accept Summons stands down", not frame.events.CONFIRM_SUMMON)
gamepad = false
S.Set("acceptSummons", false)

S.Set("acceptResurrects", true)
check("Accept Resurrections listens to resurrection requests", frame.events.RESURRECT_REQUEST and not frame.events.CONFIRM_SUMMON)
state.party.Healer, state.offerer = true, "Healer"
Fire("RESURRECT_REQUEST", "Healer")
check("a resurrection from the group is accepted", Count("resurrect") == 1)
state.partyCombat.Healer = true
Fire("RESURRECT_REQUEST", "Healer")
check("but not while the caster is in combat", Count("resurrect") == 1)
state.partyCombat.Healer = SECRET
Fire("RESURRECT_REQUEST", "Healer")
check("nor when their combat state is secret", Count("resurrect") == 1)
state.partyCombat.Healer = nil
state.offerer = "Stranger"
Fire("RESURRECT_REQUEST", "Stranger")
check("a stranger's resurrection is left alone", Count("resurrect") == 1)
S.Set("acceptResurrectsAnyone", true)
Fire("RESURRECT_REQUEST", "Stranger")
check("unless From Anyone is on", Count("resurrect") == 2)
state.offerer = SECRET
Fire("RESURRECT_REQUEST", "x")
check("a secret caster is left alone", Count("resurrect") == 2)
state.offerer, state.delay = "Healer", 30
Fire("RESURRECT_REQUEST", "Healer")
check("a corpse delay waits before accepting", Count("resurrect") == 2 and timers[1].delay == 30)
timers[1].fn()
check("and accepts after it", Count("resurrect") == 3)
Fire("RESURRECT_REQUEST", "Healer")
state.offerer = nil
timers[2].fn()
check("an offer gone by the end of the delay is not taken", Count("resurrect") == 3)
Fire("RESURRECT_REQUEST", "Healer")
state.offerer = "Healer"
S.Set("acceptResurrects", false)
timers[3].fn()
check("nor one when the toggle went off meanwhile", Count("resurrect") == 3)
state.delay = 0

S.Set("declineDuels", true)
Fire("DUEL_REQUESTED", "Rogue")
check("a duel is declined and its popup hidden", Count("cancelDuel") == 1 and hidden.DUEL_REQUESTED == 1)
S.Set("declineDuels", false)
check("turning it off stops listening for duels", not frame.events.DUEL_REQUESTED)

S.Set("declineInvites", true)
local function Invite(name, guid) Fire("PARTY_INVITE_REQUEST", name, false, false, false, true, false, false, guid) end
Invite("Stranger-Realm", "Player-1")
check("a stranger's invite is declined and its popup hidden", Count("declineGroup") == 1 and hidden.PARTY_INVITE == 1)
state.friends["Player-2"] = true
Invite("Pal-Realm", "Player-2")
check("a friend's invite is kept", Count("declineGroup") == 1)
state.guild.Mate = true
Invite("Mate-Realm", "Player-3")
check("a guild member's invite is kept", Count("declineGroup") == 1)
Invite(SECRET, "Player-1")
check("a secret inviter is left alone", Count("declineGroup") == 1)
Invite("Stranger-Realm", SECRET)
check("a secret GUID still declines a stranger", Count("declineGroup") == 2)
state.applications = { 7 }
Invite("Leader-Realm", "Player-4")
check("an invite while you have a Group Finder application is kept", Count("declineGroup") == 2)
state.applications = {}
S.Set("declineInvites", false)

S.Set("battlegroundRelease", true)
Fire("PLAYER_DEAD")
check("dying outside a battleground does not release", Count("release") == 0)
state.instance = "pvp"
Fire("PLAYER_DEAD")
check("dying in a battleground releases", Count("release") == 1)
state.selfRes = { {} }
Fire("PLAYER_DEAD")
check("but not with a soulstone on offer", Count("release") == 1)
state.selfRes, state.noRelease = {}, true
Fire("PLAYER_DEAD")
check("nor while something stops releasing", Count("release") == 1)
S.Set("battlegroundRelease", false)

check("everything off listens to nothing again", next(frame.events) == nil)
S.Set("acceptSummons", true)
S.Set("enabled", false)
check("QoL off listens to nothing", next(frame.events) == nil)

print(("auto accept: %d checks passed"):format(checks))
