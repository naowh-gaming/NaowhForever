-- Plan.lua: Plan for Other Characters: each character's gear, level, spec and stats kept to weigh gear for it, and the pick of who is planned for (SW.PlanFor).
local ns = _G.NaowhForever

local GetItemInfoInstant = C_Item.GetItemInfoInstant

local SW = ns.StatWeights
local S = SW.Settings
local Items = ns.Shared.Items

local STORE = "characters"
local ALTS = "alts"
local NAME = "^[^-]+"
local REALM_JOIN = "-"
local FIRST_SLOT, LAST_SLOT = 1, 19
local SHIRT, TABARD = 4, 19
local PRIMARY_STATS = 5
local SETTLE = 1
local WORN = "worn"
local EVENTS = { "PLAYER_ENTERING_WORLD", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP", "TRAIT_CONFIG_UPDATED",
    "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_LOGOUT" }
local TEXT_PLAN_FOR = ns.L("Plan Gear For")
local TEXT_YOU = ns.L("%s (you)")
local TEXT_LEVEL = ns.L("%s, level %d")

local events, queued
local choices = {}

local function On()
    return S.Get("planAlts") == true
end

local function ReadGear(c)
    local gear = type(c.gear) == "table" and wipe(c.gear) or {}
    c.gear = gear
    for slot = FIRST_SLOT, LAST_SLOT do
        if slot ~= SHIRT and slot ~= TABARD then gear[slot] = GetInventoryItemLink("player", slot) end
    end
end

local function Read()
    queued = false
    local c = ns.Shared.CharacterData(STORE, true)
    if not c then return end
    local _, class, classID = UnitClass("player")
    c.guid, c.name = UnitGUID("player"), GetUnitName("player", true):match(NAME)
    c.realm, c.faction, c.class, c.level = ns.RealmName(), UnitFactionGroup("player"), class, UnitLevel("player")
    ReadGear(c)
    local plan = type(c.plan) == "table" and c.plan or {}
    c.plan = plan
    plan.classID, plan.raceID, plan.charKey = classID, select(3, UnitRace("player")), ns.CharKey()
    plan.talentSpec, plan.dualWield = SW.OwnTalentSpec(), CanDualWield()
    if C_Secrets.ShouldUnitStatsBeSecret() then return end
    plan.stats = plan.stats or {}
    for i = 1, PRIMARY_STATS do plan.stats[i] = select(2, UnitStat("player", i)) end
    plan.hit, plan.spellHit = SW.OwnHit()
    plan.mainSpeed, plan.offSpeed = UnitAttackSpeed("player")
end

local function OnEvent(_, event)
    if event == "PLAYER_LOGOUT" then return Read() end
    if queued then return end
    queued = true
    C_Timer.After(SETTLE, Read)
end

local function Apply()
    if not On() then
        if events then events:UnregisterAllEvents() end
        SW.PlanFor(nil)
        return
    end
    if not events then
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", OnEvent)
    end
    for _, event in ipairs(EVENTS) do events:RegisterEvent(event) end
    if IsLoggedIn() then OnEvent(events, "PLAYER_ENTERING_WORLD") end
end

local function Mark(owned, counts, where)
    for id, count in pairs(type(counts) == "table" and counts or {}) do
        if count > 0 and not owned[id] then owned[id] = where end
    end
end

function SW.Owned(char)
    local owned = {}
    for _, link in pairs(char.gear or {}) do
        local id = GetItemInfoInstant(link)
        if id then owned[id] = WORN end
    end
    local realm = (ns.AccountSettings()[ALTS] or {})[(char.realm or "") .. REALM_JOIN .. (char.faction or "")]
    local roster = realm and realm[char.name]
    if roster then
        Mark(owned, roster.bags, Items.KEPT_BAG)
        Mark(owned, roster.bank, Items.KEPT_BANK)
        Mark(owned, roster.mail, Items.KEPT_BANK)
    end
    return owned
end

local function ByName(a, b)
    if a.name ~= b.name then return a.name < b.name end
    return (a.realm or "") < (b.realm or "")
end

function SW.PlanChoices()
    wipe(choices)
    if not On() then return choices end
    local all = ns.AccountSettings()[STORE]
    local mine = UnitGUID("player")
    for guid, c in pairs(type(all) == "table" and all or {}) do
        if guid ~= mine and type(c) == "table" and c.name and c.class and type(c.plan) == "table" and c.plan.stats then
            choices[#choices + 1] = c
        end
    end
    table.sort(choices, ByName)
    return choices
end

function SW.CanPlan()
    return #SW.PlanChoices() > 0
end

function SW.PlanName()
    local planned = SW.Planned()
    return planned and planned.name or UnitName("player")
end

local function ClassName(name, class)
    local color = class and C_ClassColor.GetClassColor(class)
    return color and color:WrapTextInColorCode(name) or name
end

local function IsPlanned(char) return SW.Planned() == char end
local function PickChar(char) SW.PlanFor(char) end
local function IsYou() return SW.Planned() == nil end
local function PickYou() SW.PlanFor(nil) end

function SW.PlanMenu(owner)
    ns.ContextMenu(owner, function(_, root)
        root:CreateTitle(TEXT_PLAN_FOR)
        root:CreateRadio(TEXT_YOU:format(ClassName(UnitName("player"), select(2, UnitClass("player")))),
            IsYou, PickYou)
        for _, c in ipairs(SW.PlanChoices()) do
            root:CreateRadio(TEXT_LEVEL:format(ClassName(c.name, c.class), c.level or 0), IsPlanned,
                PickChar, c)
        end
    end)
end

function ns.PlanGearFor(guid)
    local all = ns.AccountSettings()[STORE]
    local c = type(all) == "table" and all[guid]
    if not (c and On() and type(c.plan) == "table" and c.plan.stats and guid ~= UnitGUID("player")) then return false end
    SW.PlanFor(c)
    if ns.OpenBisWindow then ns.OpenBisWindow() end
    return true
end

S.OnChange(function(key)
    if key == "planAlts" then Apply() end
end)
ns.OnApply(Apply)
