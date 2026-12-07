-- AutoAccept.lua: Auto Accept & Decline, answering summons, resurrections, duels and group invites for you, and releasing in battlegrounds.
local ns = _G.NaowhForever

local S = ns.QoLSettings

local BATTLEGROUND = "pvp"
local SUMMON_POPUPS = { "CONFIRM_SUMMON", "CONFIRM_SUMMON_SCENARIO" }
local EVENTS = {
    acceptSummons = { "CONFIRM_SUMMON", "PLAYER_REGEN_ENABLED" },
    acceptResurrects = { "RESURRECT_REQUEST" },
    declineDuels = { "DUEL_REQUESTED" },
    declineInvites = { "PARTY_INVITE_REQUEST" },
    battlegroundRelease = { "PLAYER_DEAD" },
}
local POPUPS = { acceptSummons = true, declineDuels = true, declineInvites = true }
local KEYS = { enabled = true, acceptResurrectsAnyone = true }
for key in pairs(EVENTS) do KEYS[key] = true end

local events = CreateFrame("Frame")
local HANDLERS = {}

local function On(key)
    return S.Get("enabled") and S.Get(key) and not (POPUPS[key] and ns.GamepadStandDown())
end

local function Readable(value)
    return type(value) == "string" and value ~= "" and not issecretvalue(value)
end

local function Known(name, guid)
    if Readable(guid) and (C_FriendList.IsFriend(guid) or C_BattleNet.GetGameAccountInfoByGUID(guid)) then
        return true
    end
    return IsInGuild() and C_GuildInfo.MemberExistsByName(name)
end

local function Summon()
    if UnitAffectingCombat("player") or not PlayerCanTeleport() then return end
    if C_SummonInfo.GetSummonConfirmTimeLeft() <= 0 or C_SummonInfo.IsSummonSkippingStartExperience() then return end
    C_SummonInfo.ConfirmSummon()
    for _, which in ipairs(SUMMON_POPUPS) do StaticPopup_Hide(which) end
end

local function Resurrect()
    local name = ResurrectGetOfferer()
    if not (On("acceptResurrects") and Readable(name)) then return end
    if UnitInParty(name) or UnitInRaid(name) then
        local fighting = UnitAffectingCombat(name)
        if issecretvalue(fighting) or fighting then return end
    elseif not S.Get("acceptResurrectsAnyone") then
        return
    end
    AcceptResurrect()
end

HANDLERS.CONFIRM_SUMMON = Summon
HANDLERS.PLAYER_REGEN_ENABLED = Summon

function HANDLERS.RESURRECT_REQUEST()
    local delay = GetCorpseRecoveryDelay()
    if delay > 0 then
        C_Timer.After(delay, Resurrect)
    else
        Resurrect()
    end
end

function HANDLERS.DUEL_REQUESTED()
    CancelDuel()
    StaticPopup_Hide("DUEL_REQUESTED")
end

function HANDLERS.PARTY_INVITE_REQUEST(name, _, _, _, _, _, _, guid)
    if not Readable(name) or #C_LFGList.GetApplications() > 0 or Known(Ambiguate(name, "none"), guid) then return end
    DeclineGroup()
    StaticPopup_Hide("PARTY_INVITE")
end

function HANDLERS.PLAYER_DEAD()
    local _, kind = IsInInstance()
    if kind ~= BATTLEGROUND or HasNoReleaseAura() or #C_DeathInfo.GetSelfResurrectOptions() > 0 then return end
    RepopMe()
end

local function OnEvent(_, event, ...)
    HANDLERS[event](...)
end

local function Apply()
    events:UnregisterAllEvents()
    for key, list in pairs(EVENTS) do
        if On(key) then
            for _, event in ipairs(list) do events:RegisterEvent(event) end
        end
    end
end

events:SetScript("OnEvent", OnEvent)

hooksecurefunc(S, "Set", function(key)
    if KEYS[key] then Apply() end
end)
ns.OnApply(Apply)

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", Apply)

ns.Shared.Settings.Page("QoL/Questing & Group", S):Card({
    id = "autoAccept", name = "Auto Accept & Decline", order = 28,
    help = "Answers summons, resurrections, duels and group invites for you.",
    rows = {
        { key = "acceptSummons", label = "Accept Summons", toggle = true, needs = ns.GamepadFree, why = ns.GamepadWhy,
          help = "Accepts summons, waiting until you leave combat." },
        { key = "acceptResurrects", label = "Accept Resurrections", toggle = true,
          help = "Accepts a resurrection from your group, unless the caster is still in combat." },
        { key = "acceptResurrectsAnyone", label = "From Anyone", toggle = true, needs = "acceptResurrects",
          help = "Also accepts resurrections from players outside your group." },
        { key = "declineDuels", label = "Decline Duels", toggle = true, needs = ns.GamepadFree, why = ns.GamepadWhy,
          help = "Declines every duel request." },
        { key = "declineInvites", label = "Decline Strangers' Invites", toggle = true, needs = ns.GamepadFree,
          why = ns.GamepadWhy,
          help = "Declines group invites from anyone who is not a friend or in your guild." },
        { key = "battlegroundRelease", label = "Release in Battlegrounds", toggle = true,
          help = "Releases your spirit when you die in a battleground, unless you can resurrect yourself." },
    },
})
