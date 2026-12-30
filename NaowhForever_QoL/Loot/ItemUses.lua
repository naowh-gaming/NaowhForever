-- ItemUses.lua: Item Uses, what an item in your bags is still for on its tooltip, or that no quest or recipe we know of needs it.
local ns = _G.NaowhForever

local IsOnQuest = C_QuestLog.IsOnQuest
local IsDone = C_QuestLog.IsQuestFlaggedCompleted
local IsComplete = C_QuestLog.IsComplete
local GetQuestObjectives = C_QuestLog.GetQuestObjectives
local GetTitle = C_QuestLog.GetTitleForQuestID

local S = ns.QoLSettings
local T = ns.THEME

local PAGE = "QoL/Loot & Items"
local ORDER = 18
local KEYS = { enabled = true, itemUses = true }
local BAG_GETTER = "GetBagItem"
local DATA_STEP = 3
local MAX_QUESTS = 3
local KEEP_TIME = 1
local LOG, OPEN, DONE, SHUT = 1, 2, 3, 4
local SHUT_STATES = { closed = true, unavailable = true, skill = true }
local CLASS = Enum.ItemClass
local REAGENT = Enum.ItemMiscellaneousSubclass.Reagent
local LOG_RGB = { r = 1, g = 0.82, b = 0 }
local NONE = {}

local TEXT_QUEST = ns.L("Quest: %s")
local TEXT_STATE = {
    [LOG] = ns.L(" (in your log)"),
    [OPEN] = ns.L(" (not in your log)"),
    [DONE] = ns.L(" (handed in)"),
    [SHUT] = ns.L(" (not open to you)"),
}
local TEXT_MORE = ns.L("and %d more")
local TEXT_YOU = ns.L("You craft %s with this")
local TEXT_ALT = ns.L("An alt crafts %s with this")
local TEXT_ALT_NAMED = ns.L("%s crafts %s with this")
local TEXT_RECIPE = ns.L("Used in 1 recipe: %s")
local TEXT_RECIPES = ns.L("Used in %d recipes: %s")
local TEXT_REAGENT = ns.L("Reagent for %s")
local TEXT_SET = ns.L("Gear set: %s")
local TEXT_BIS = ns.L("On your BiS list")
local TEXT_TOOL = ns.L("Profession tool")
local TEXT_UNKNOWN = ns.L("Quest item, but we don't know its quest")
local TEXT_NONE = ns.L("No quest or recipe we know of needs this")

local hooked = false
local lines, colors, count = {}, {}, 0
local quests, states, names = {}, {}, {}
local readID, readBag, readSlot, readAt

local function On()
    return S.Get("enabled") and S.Get("itemUses")
end

local function Add(text, color)
    count = count + 1
    lines[count], colors[count] = text, color
end

local function QuestData()
    local data = ns.CompletoQuestData
    local C = ns.Completo
    if data and C and next(data.Items) then return data, C.Quests end
end

local function State(questID, Q)
    if IsOnQuest(questID) then return LOG end
    local listed = Q and Q.Listed(questID)
    if IsDone(questID) and not (listed and Q.Repeatable(questID)) then return DONE end
    if listed and (not Q.Mine(questID) or SHUT_STATES[Q.State(questID)]) then return SHUT end
    return OPEN
end

local function Note(questID, name, Q)
    if not states[questID] then
        quests[#quests + 1] = questID
        states[questID] = State(questID, Q)
    end
    names[questID] = names[questID] or type(name) == "string" and name or nil
end

local function ByState(a, b)
    if states[a] ~= states[b] then return states[a] < states[b] end
    return a < b
end

local function ReadQuests(id, starts, data, Q)
    wipe(quests)
    wipe(states)
    wipe(names)
    if data then
        Q.Update()
        local list = data.Items[id] or NONE
        for i = 1, #list, DATA_STEP do
            local questID = list[i]
            if Q.Listed(questID) or IsOnQuest(questID) or IsDone(questID) then Note(questID, nil, Q) end
        end
    end
    local store = ns.QuestItems.Store()
    for questID, name in pairs(store.links[id] or NONE) do Note(questID, name, Q) end
    local start = store.starts[id]
    if type(start) == "table" and start[1] then Note(start[1], start[2], Q) end
    if starts then Note(starts, nil, Q) end
    table.sort(quests, ByState)
end

local function QuestListNames(id, questID, data)
    local C = ns.Completo
    if not (C and data and C.Settings.Get("enabled") and C.Settings.Get("unitTips")) then return false end
    if states[questID] ~= LOG or IsComplete(questID) or C.Quests.Hidden(questID) then return false end
    local list = data.Items[id] or NONE
    for i = 1, #list, DATA_STEP do
        if list[i] == questID then
            local _, finished = C.Objectives.Progress(GetQuestObjectives(questID) or NONE, list[i + 1], list[i + 2] == 1)
            if not finished then return true end
        end
    end
    return false
end

local function ShownElsewhere(id, questID, data)
    if S.Get("questItemInfo") then
        local store = ns.QuestItems.Store()
        local links, start = store.links[id], store.starts[id]
        if links and links[questID] or type(start) == "table" and start[1] == questID then return true end
    end
    return QuestListNames(id, questID, data)
end

local function QuestName(questID, Q)
    return GetTitle(questID) or Q and Q.Title(questID) or names[questID] or tostring(questID)
end

local function AddQuests(id, isQuest, data, Q)
    local needed = quests[1] ~= nil and states[quests[1]] <= OPEN
    if not (needed or isQuest) then return false end
    local last = needed and OPEN or SHUT
    local shown, more = 0, 0
    for _, questID in ipairs(quests) do
        local state = states[questID]
        if state <= last and not ShownElsewhere(id, questID, data) then
            if shown < MAX_QUESTS then
                shown = shown + 1
                Add(TEXT_QUEST:format(QuestName(questID, Q)) .. TEXT_STATE[state],
                    state == LOG and LOG_RGB or state == OPEN and T.fg or T.muted)
            else
                more = more + 1
            end
        end
    end
    if more > 0 then Add(TEXT_MORE:format(more), T.muted) end
    return needed
end

local function AltName(guid)
    for _, c in ipairs(ns.Characters.List()) do
        if c.guid == guid then return c.name end
    end
end

local function AddRecipe(id, P)
    local uses = P.ReagentUses
    local recipes, best, rank, alt = uses.Best(id)
    if not recipes then return false end
    local name = uses.Name(best) or C_Spell.GetSpellName(best.spell) or ""
    if rank == uses.YOU then
        Add(TEXT_YOU:format(name), T.fg)
    elseif rank == uses.ALT then
        local who = AltName(alt)
        Add(who and TEXT_ALT_NAMED:format(who, name) or TEXT_ALT:format(name), T.fg)
    elseif not (ns.Planning.On("lootInsights") and P.On()) then
        Add(recipes == 1 and TEXT_RECIPE:format(name) or TEXT_RECIPES:format(recipes, name), T.fg)
    end
    return true
end

local function Says(data, text)
    for _, line in ipairs(data.lines) do
        local left = line.leftText
        if left and not issecretvalue(left) and left:find(text, 1, true) then return true end
    end
    return false
end

local function AddKept(id, bag, slot, data)
    local used = false
    local spell = ns.Restock.ReagentFor(id)
    if spell then
        used = true
        Add(TEXT_REAGENT:format(C_Spell.GetSpellName(spell) or ""), T.fg)
    end
    if ns.BagSpace.Tools[id] then
        used = true
        Add(TEXT_TOOL, T.fg)
    end
    local inSet, sets = C_Container.GetContainerItemEquipmentSetInfo(bag, slot)
    if inSet then
        used = true
        if sets and not Says(data, sets) then Add(TEXT_SET:format(sets), T.fg) end
    end
    local BiS = ns.BiS
    if BiS and ns.OnBisLists and ns.OnBisLists(id) then
        used = true
        local main = ns.IsBisItem and ns.IsBisItem(id)
        if not (BiS.Settings.Get("bisTooltip") or main and ns.Planning.On("lootInsights")) then Add(TEXT_BIS, T.fg) end
    end
    return used
end

local function SpeaksForItself(id, info)
    return info.hasLoot or C_Item.GetItemSpell(id) or ns.LockboxSkills[id] or ns.WaylaidCrates[id]
        or ns.WritRequests[id] or ns.IsLibraryBook(id)
end

local function Collect(id, bag, slot, data)
    count = 0
    local info = C_Container.GetContainerItemInfo(bag, slot)
    if not info or info.itemID ~= id then return end
    local _, _, _, _, _, classID, subclassID = C_Item.GetItemInfoInstant(id)
    local quest = C_Container.GetContainerItemQuestInfo(bag, slot)
    local isQuest = ns.Shared.Bags.IsQuest(quest, classID)
    local questData, Q = QuestData()
    local P = ns.Professions
    local recipes = P and ns.RecipeData and next(ns.RecipeData)
    ReadQuests(id, quest and quest.questID, questData, Q)
    local used = AddQuests(id, isQuest, questData, Q)
    used = recipes and AddRecipe(id, P) or used
    used = AddKept(id, bag, slot, data) or used
    if used then return end
    if isQuest then
        if #quests == 0 then Add(TEXT_UNKNOWN, T.muted) end
    elseif questData and recipes and (classID == CLASS.Tradegoods or classID == CLASS.Miscellaneous and subclassID ~= REAGENT)
        and not SpeaksForItself(id, info) then
        Add(TEXT_NONE, T.muted)
    end
end

local function OnItemTooltip(tooltip, data)
    if not On() or tooltip.isShopping or InCombatLockdown() or tooltip:IsForbidden() then return end
    local source = tooltip:GetProcessingTooltipInfo()
    if not source or source.getterName ~= BAG_GETTER then return end
    local id = data and data.id
    if not id or issecretvalue(id) then return end
    local bag, slot, now = source.getterArgs[1], source.getterArgs[2], GetTime()
    if id ~= readID or bag ~= readBag or slot ~= readSlot or now - readAt >= KEEP_TIME then
        readID, readBag, readSlot, readAt = id, bag, slot, now
        Collect(id, bag, slot, data)
    end
    for i = 1, count do
        local c = colors[i]
        tooltip:AddLine(lines[i], c.r, c.g, c.b)
    end
end

local function Apply()
    if hooked or not On() then return end
    hooked = true
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, OnItemTooltip)
end

local function OnSettingChanged(key)
    if KEYS[key] then Apply() end
end

hooksecurefunc(S, "Set", OnSettingChanged)
ns.OnApply(Apply)

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", Apply)

ns.Shared.Settings.Page(PAGE, S):Card({
    id = "itemUses", name = "Item Uses", order = ORDER, into = "lootTrade",
    rows = {
        { key = "itemUses", label = "Item Uses", toggle = true,
          help = "Items in your bags say what still needs them: a quest, recipe or gear set, or none we know of." },
    },
})
