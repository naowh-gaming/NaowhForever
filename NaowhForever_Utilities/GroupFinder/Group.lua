-- Group.lua: your group while it is listed in Forever's group finder: what Naowh Forever players are told about it, and its applicants invited or declined (ns.GroupFinder.Group).
local ns = _G.NaowhForever

local GF = ns.GroupFinder
if not GF then return end
local Card, Comms, Listings = GF.Card, GF.Comms, GF.Listings
local S = GF.Settings

local ACTIVE = "LFG_LIST_ACTIVE_ENTRY_UPDATE"
local EVENTS = { ACTIVE, "GROUP_ROSTER_UPDATE", "PARTY_LEADER_CHANGED" }
local PARTY_UNITS = 4
local ROLE_ORDER = { Card.TANK, Card.HEALER, Card.DAMAGE }
local NEED_KEY = { [Card.TANK] = "tanks", [Card.HEALER] = "healers", [Card.DAMAGE] = "damage" }
local PARTY_SIZE = 5
local SIZES = { 40, 20, 10, PARTY_SIZE }
local EXPECTED = {
    [PARTY_SIZE] = { [Card.TANK] = 1, [Card.HEALER] = 1, [Card.DAMAGE] = 3 },
    [10] = { [Card.TANK] = 2, [Card.HEALER] = 2, [Card.DAMAGE] = 6 },
    [20] = { [Card.TANK] = 2, [Card.HEALER] = 4, [Card.DAMAGE] = 14 },
    [40] = { [Card.TANK] = 4, [Card.HEALER] = 8, [Card.DAMAGE] = 28 },
}
local TEXT_DECLINE_LATER = ns.L("Too many whispers are waiting to be sent. Try Decline again in a moment.")

local Group = { min = 0, tanks = 1, healers = 1, damage = 3, note = "", size = PARTY_SIZE, NEED_KEY = NEED_KEY }
GF.Group = Group

local frame, on = nil, false
local party = {}

function Group.Listed()
    return C_LFGList.HasActiveEntryInfo()
end

function Group.CanEdit()
    return not IsInGroup(LE_PARTY_CATEGORY_HOME) or UnitIsGroupLeader("player", LE_PARTY_CATEGORY_HOME)
end

function Group.Answering()
    return Group.Listed() and Group.CanEdit()
end

function Group.Info()
    if Group.Listed() then return Group end
end

function Group.Changed()
    GF.Fire("group")
end

function Group.Needs(role)
    return Group[NEED_KEY[role]]
end

function Group.Expected(size, role)
    for _, at in ipairs(SIZES) do
        if (size or PARTY_SIZE) >= at then return EXPECTED[at][role] end
    end
    return EXPECTED[PARTY_SIZE][role]
end

local function ReadSize()
    local active = C_LFGList.GetActiveEntryInfo()
    local ids = active and active.activityIDs
    if issecretvalue(ids) or type(ids) ~= "table" or issecretvalue(ids[1]) then return end
    local activity = ids[1] and Listings.Activity(ids[1])
    if not activity then return end
    local size = math.max(activity.size, PARTY_SIZE)
    if size == Group.size then return end
    Group.size = size
    for _, role in ipairs(ROLE_ORDER) do Group[NEED_KEY[role]] = Group.Expected(size, role) end
end

function Group.Pick(record)
    local roles = record.card.roles
    if record.as and Card.Has(roles, record.as) then return record.as end
    for _, role in ipairs(ROLE_ORDER) do
        if Card.Has(roles, role) and Group.Open(role, record) > 0 then return role end
    end
    for _, role in ipairs(ROLE_ORDER) do
        if Card.Has(roles, role) then return role end
    end
end

function Group.Open(role, except)
    local open = Group.Needs(role)
    for _, record in ipairs(Comms.applicants) do
        if record ~= except and record.invited and record.as == role then open = open - 1 end
    end
    return open
end

function Group.Fits(record)
    local role = Group.Pick(record)
    return role ~= nil and Group.Open(role, record) > 0, role
end

function Group.Invite(record)
    if record.invited or not (Group.Answering() and Comms.HasApplicant(record)) then return false end
    local fits, role = Group.Fits(record)
    if not fits then return false end
    Comms.TellRole(record, role)
    C_PartyInfo.InviteUnit(record.name)
    record.invited, record.as = true, role
    GF.Fire("applicant", record)
    GF.Fire("group")
    return true
end

function Group.Decline(record)
    if not (Group.Answering() and Comms.HasApplicant(record)) then return false end
    if not Comms.Decline(record.name) then
        ns.Print(TEXT_DECLINE_LATER)
        return false
    end
    GF.Fire("applicant")
    return true
end

local function Joined()
    wipe(party)
    local raid = IsInRaid()
    local prefix = raid and "raid" or "party"
    for i = 1, raid and GetNumGroupMembers() or PARTY_UNITS do
        local name = GetUnitName(prefix .. i, true)
        if type(name) == "string" and not issecretvalue(name) then party[Comms.Key(name)] = true end
    end
    for i = #Comms.applicants, 1, -1 do
        local record = Comms.applicants[i]
        if record.invited and party[Comms.Key(record.name)] then
            local key = NEED_KEY[record.as]
            if Group[key] > 0 then Group[key] = Group[key] - 1 end
            Comms.Remove(record)
        end
    end
end

local function OnEvent(_, event)
    if event == "GROUP_ROSTER_UPDATE" then Joined() end
    if event == ACTIVE then ReadSize() end
    GF.Fire("group")
end

local function Sync()
    local want = GF.On()
    if want == on then return end
    on = want
    if want then
        if not frame then
            frame = CreateFrame("Frame")
            frame:SetScript("OnEvent", OnEvent)
        end
        for _, event in ipairs(EVENTS) do frame:RegisterEvent(event) end
        ReadSize()
    else
        frame:UnregisterAllEvents()
    end
end

S.OnChange(function(key)
    if key == "enabled" then Sync() end
end)
ns.OnApply(Sync)
