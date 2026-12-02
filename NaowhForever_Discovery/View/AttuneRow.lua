-- AttuneRow.lua: a quest of an attunement: its number or tick, its name, who gives it and where, where it stands, a waypoint pin.
local ns = _G.NaowhForever

local T = ns.THEME
local Discovery = ns.Discovery
local Parts = ns.Shared.Parts
local Items = ns.Shared.Items
local Style = Discovery.Style
local Attune = Discovery.Attune
local V = Discovery.View

local WORDS = { done = ns.L("Done"), log = ns.L("In your log"), now = ns.L("Next"), later = ns.L("Later"),
    low = ns.L("Needs level %d"), unavailable = ns.L("Not offered on Forever yet") }
local STATE_RGB = { log = Style.HAVE_RGB, now = Style.HAVE_RGB, low = Style.MISSING_RGB }
local TEXT_SHARE = ns.L("Share where it is")
local TEXT_HINT = ns.L("Pin: waypoint    Right-click it: Share")
local TEXT_LEVEL = ns.L("Level")
local TEXT_REQUIRES = ns.L("Requires level")
local TEXT_NEEDS_QUEST = ns.L("Requires quest")
local TEXT_REWARDS = ns.L("Rewards")
local TEXT_CHOOSE = ns.L("Choose one of these:")
local TEXT_ALSO = ns.L("And also:")
local TEXT_REWARD_LINE = "|T%d:0|t %s%s|r"
local TEXT_BLANK = " "
local EMPTY = {}

local asked, waiting = {}, {}
local tipRow

local function QuestPin(button, mouse)
    local id = button:GetParent().quest
    if mouse == "RightButton" then
        local Q = ns.Completo.Quests
        local map, x, y = Q.Spot(id)
        return Parts.SharePlace(button, TEXT_SHARE, Attune.Name(id), map, x, y, Q.Giver(id))
    end
    Attune.Waypoint(id)
end

local function RewardLine(id)
    GameTooltip:AddLine(TEXT_REWARD_LINE:format(C_Item.GetItemIconByID(id) or Discovery.C.FALLBACK_ICON,
        Items.QualityHex(id), Items.Name(id)))
end

local function RedrawTip()
    if tipRow and GameTooltip:IsOwned(tipRow) then tipRow:GetScript("OnEnter")(tipRow) end
end

local function AddUncached(list)
    for _, id in ipairs(list) do
        if not asked[id] and not C_Item.IsItemDataCachedByID(id) then
            asked[id] = true
            waiting[#waiting + 1] = id
        end
    end
end

local function WaitForItems(row, choose, get)
    tipRow = row
    wipe(waiting)
    AddUncached(choose)
    AddUncached(get)
    if #waiting > 0 then Items.OnLoaded(waiting, RedrawTip) end
end

local function AddRewards(row, id)
    local rewards = Attune.Rewards(id)
    if not rewards then return end
    local choose, get = rewards.choose or EMPTY, rewards.get or EMPTY
    local accent = T.accentSoft
    GameTooltip:AddLine(TEXT_BLANK)
    GameTooltip:AddLine(#choose > 1 and TEXT_CHOOSE or TEXT_REWARDS, accent.r, accent.g, accent.b)
    for _, item in ipairs(choose) do RewardLine(item) end
    if #choose > 0 and #get > 0 then GameTooltip:AddLine(TEXT_ALSO, accent.r, accent.g, accent.b) end
    for _, item in ipairs(get) do RewardLine(item) end
    WaitForItems(row, choose, get)
end

local function QuestEnter(row)
    row.hover:Show()
    if not Parts.Tip(row, "ANCHOR_RIGHT") then return end
    local Q, id, m = ns.Completo.Quests, row.quest, T.muted
    GameTooltip:SetText(Attune.Name(id), 1, 1, 1)
    GameTooltip:AddLine(Attune.Where(id), m.r, m.g, m.b, true)
    GameTooltip:AddDoubleLine(TEXT_LEVEL, Q.Level(id), m.r, m.g, m.b, 1, 1, 1)
    if Q.RequiredLevel(id) > 0 then
        GameTooltip:AddDoubleLine(TEXT_REQUIRES, Q.RequiredLevel(id), m.r, m.g, m.b, 1, 1, 1)
    end
    if row.state ~= "done" then
        for _, blocker in ipairs(Q.Blocking(id)) do
            GameTooltip:AddDoubleLine(TEXT_NEEDS_QUEST, Q.Title(blocker) or blocker, m.r, m.g, m.b, 1, 1, 1)
        end
    end
    local note = Attune.Note(id)
    if note then GameTooltip:AddLine(note, 1, 1, 1, true) end
    AddRewards(row, id)
    if row.pin:IsShown() then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(TEXT_HINT, V.Soft())
    end
    GameTooltip:Show()
end

local function NewQuest(parent)
    return V.NewRow(parent, QuestPin, QuestEnter)
end

local function Status(id, state)
    if state == "low" then return WORDS.low:format(ns.Completo.Quests.RequiredLevel(id)) end
    return WORDS[state]
end

local function SetQuest(row, id, number, state, stripe)
    row.quest, row.state = id, state
    V.Reset(row, stripe)
    local done = state == "done"
    row.pin:SetShown(not done and ns.Completo.Quests.Spot(id) ~= nil)
    row.tick:SetShown(done)
    row.level:SetShown(not done)
    row.level:SetText(number)
    V.Paint(row.level, T.muted)
    row.status:SetText(Status(id, state))
    V.Paint(row.status, STATE_RGB[state] or T.muted)
    row.bag:Hide()
    local textW = V.TextWidth(row)
    row.title:SetWidth(textW)
    row.title:SetText(Attune.Name(id))
    V.Paint(row.title, done and T.muted or T.fg)
    row.where:SetWidth(textW)
    row.where:SetText(Attune.Where(id))
    return V.Height(row)
end

V.Kinds.attune = { New = NewQuest, Set = SetQuest }
