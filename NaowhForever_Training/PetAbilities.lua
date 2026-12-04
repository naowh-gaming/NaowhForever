-- PetAbilities.lua: Pet Abilities: what a hunter buys at a pet trainer, and which of them it knows, read at the trainer windows.
local ns = _G.NaowhForever

local CharacterData = ns.Shared.CharacterData

local Training = ns.Training
local S = Training.Settings
local Changed = Training.Changed

local LEVEL, SPELL = Training.C.ENTRY_LEVEL, Training.C.ENTRY_SPELL
local SOON = Training.SOON
local HUNTER = "HUNTER"
local KNOWN = "trainingPetAbilities"
local SPELL_LINK = "|Hspell:(%d+)"
local LEARNED_TEXT = ERR_LEARN_SPELL_S:match("^(.-)%%s")
local TRAINER_EVENTS = { "TRAINER_SHOW", "TRAINER_UPDATE", "TRAINER_CLOSED" }

local byID, after
local events

local function Hunter()
    return select(2, UnitClass("player")) == HUNTER
end

local function On()
    return Training.On() and S.Get("petAbilities") and Hunter()
end

local function Index()
    if byID then return end
    byID, after = {}, {}
    for _, entry in ipairs(ns.TrainingPetAbilities) do
        byID[entry[SPELL]] = entry
        if entry.needs then after[entry.needs] = entry[SPELL] end
    end
end

local function Knows(saved, spell)
    if not spell then return false end
    return saved[spell] == true or Knows(saved, after[spell])
end

local function ServiceSpell(i)
    local data = C_TooltipInfo.GetTrainerService(i)
    local id = data and data.id
    if not id or issecretvalue(id) or not byID[id] then return nil end
    return id
end

local function ListsAll(beast)
    if not GetTrainerServiceTypeFilter("used") then return false end
    return not beast or GetTrainerServiceTypeFilter("available") and GetTrainerServiceTypeFilter("unavailable")
end

local function ScanTrainer()
    if IsTradeskillTrainer() then return end
    local beast = C_Trainer.GetTrainerType() == Enum.TrainerType.Pet
    local whole = ListsAll(beast)
    local saved = CharacterData(KNOWN)
    local prices
    local changed = beast and whole and not saved
    if changed then saved = CharacterData(KNOWN, true) end
    for i = 1, GetNumTrainerServices() do
        local spell = ServiceSpell(i)
        if spell then
            local _, kind = Training.ServiceInfo(i)
            if not saved and whole then
                saved = CharacterData(KNOWN, true)
                changed = true
            end
            if saved and (beast or kind == "used") and not saved[spell] then
                saved[spell] = true
                changed = true
            end
            local cost = not beast and kind ~= "used" and GetTrainerServiceCost(i)
            if cost then
                prices = prices or Training.Prices(true)
                if prices[spell] ~= cost then
                    prices[spell] = cost
                    changed = true
                end
            end
        end
    end
    if changed then Changed() end
end

local function OnChat(text)
    if issecretvalue(text) or not text:find(LEARNED_TEXT, 1, true) then return end
    local spell = tonumber(text:match(SPELL_LINK))
    if not spell or not byID[spell] then return end
    local saved = CharacterData(KNOWN)
    if not saved or saved[spell] then return end
    saved[spell] = true
    Changed()
end

local function OnEvent(_, event, text)
    if event == "CHAT_MSG_SYSTEM" then
        OnChat(text)
    elseif event == "TRAINER_CLOSED" then
        events:UnregisterEvent("CHAT_MSG_SYSTEM")
    else
        events:RegisterEvent("CHAT_MSG_SYSTEM")
        ScanTrainer()
    end
end

local PetAbilities = { On = On, Hunter = Hunter }
Training.PetAbilities = PetAbilities

function PetAbilities.List()
    Index()
    return ns.TrainingPetAbilities
end

function PetAbilities.Seen()
    return CharacterData(KNOWN) ~= nil
end

function PetAbilities.State(entry, level)
    Index()
    local saved, spell = CharacterData(KNOWN), entry[SPELL]
    if saved and Knows(saved, spell) then return "learned" end
    if Training.Skipped(spell) then return "ignored" end
    if entry[LEVEL] > level + SOON then return "later" end
    if entry[LEVEL] > level then return "soon" end
    if not saved then return "unknown" end
    if entry.needs and not Knows(saved, entry.needs) then return "rank" end
    return "now"
end

local function Apply()
    if not On() then
        if events then events:UnregisterAllEvents() end
        return
    end
    Index()
    if not events then
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", OnEvent)
    end
    for _, event in ipairs(TRAINER_EVENTS) do events:RegisterEvent(event) end
end

local function OnSettingChanged(key)
    if key == "enabled" then
        Apply()
    elseif key == "petAbilities" then
        Apply()
        Changed()
    end
end

local function OnLogin(self)
    self:UnregisterAllEvents()
    Apply()
end

S.OnChange(OnSettingChanged)
ns.OnApply(Apply)

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", OnLogin)
