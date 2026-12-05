-- ObjectivePins.lua: the quests in your log on the world map: a mark where each unfinished objective is, and a ? where a done quest is handed in.
local ns = _G.NaowhForever

local GetTitle = C_QuestLog.GetTitleForQuestID

local Completo = ns.Completo
local S = Completo.Settings
local Q = Completo.Quests
local Objectives = Completo.Objectives
local Party = Completo.Party
local Style = Completo.Style
local OpenMap = ns.Shared.OpenMap

local TEMPLATE = "NaowhForeverQuestObjectivePinTemplate"
local OBJECTIVE_ATLAS, HAND_IN_ATLAS = "questobjective", "questturnin"
local PERCENT = Completo.C.PERCENT
local OBJECTIVE_PIN_SCALE = 0.5
local PATH_DOT_SCALE, PATH_DOT_ALPHA = 0.45, 0.8
local PIN_LEVEL, PATH_DOT_LEVEL = "PIN_FRAME_LEVEL_AREA_POI", "PIN_FRAME_LEVEL_DIG_SITE"
local OBJECT = 2
local EVENTS = { "QUEST_LOG_UPDATE", "QUEST_REMOVED", "QUEST_WATCH_LIST_CHANGED" }
local OWN_KEYS = { enabled = true, mapObjectives = true, mapObjectivesTracked = true, mapObjectivePinSize = true,
    mapObjectivePaths = true }
local TEXT_HAND_IN = ns.L("Hand in:")
local TEXT_DROPPED = ns.L("Dropped by %s")
local TEXT_FOUND = ns.L("Found in %s")
local TEXT_WAYPOINT = ns.L("Click for a waypoint (again to remove it).")
local TEXT_MEMBER = "  %s: %d/%d"

local provider = CreateFromMixins(MapCanvasDataProviderMixin)
local list = Objectives.List()
local menuQuests, inMenu = {}, {}
local added, events

local function ScaleObjectivePin(pin)
    ns.Shared.ScalePin(pin, OBJECTIVE_PIN_SCALE)
end

NaowhForeverQuestObjectivePinMixin = CreateFromMixins(MapCanvasPinMixin)
NaowhForeverQuestObjectivePinMixin.ApplyCurrentScale = ScaleObjectivePin

local function On()
    return S.Get("enabled") and S.Get("mapObjectives")
end

local function Redraw()
    if added and WorldMapFrame:IsShown() then provider:RefreshAllData() end
end

local function OnQuestEvent()
    if not (On() and added and OpenMap.UpdatePinData(provider)) then Redraw() end
end

local function AddMember(name, objective)
    GameTooltip:AddLine(TEXT_MEMBER:format(name, objective.numFulfilled, objective.numRequired), Style.Hint())
end

local function Title(spot)
    local line = spot.lines[1]
    if spot.handIn or line.item ~= true then return line.source end
    return (line.kind == OBJECT and TEXT_FOUND or TEXT_DROPPED):format(line.source)
end

function NaowhForeverQuestObjectivePinMixin:CheckMouseButtonPassthrough() end

function NaowhForeverQuestObjectivePinMixin:Paint(spot, size)
    self.target = spot
    if spot.path then size = size * PATH_DOT_SCALE end
    self:SetSize(size, size)
    self.Icon:SetAtlas(spot.handIn and HAND_IN_ATLAS or OBJECTIVE_ATLAS)
    self.Icon:SetAlpha(spot.path and PATH_DOT_ALPHA or 1)
end

function NaowhForeverQuestObjectivePinMixin:OnAcquired(spot, x, y)
    ns.Shared.PinClicks(self)
    self:Paint(spot, S.Get("mapObjectivePinSize"))
    self:UseFrameLevelType(spot.path and PATH_DOT_LEVEL or PIN_LEVEL)
    self:SetPosition(x, y)
    self:ApplyCurrentScale()
end

function provider:OpenMapPinKey(mapID, spot)
    return ("%s:%s:%s:%s:%s"):format(mapID, spot.x, spot.y, spot.handIn and 1 or 0, spot.path and 1 or 0)
end

function provider:UpdateOpenMapPin(pin, spot)
    local old = pin.target.lines
    local changed = #old ~= #spot.lines
    if not changed then
        for i, line in ipairs(spot.lines) do
            local was = old[i]
            if was.quest ~= line.quest or was.text ~= line.text or was.source ~= line.source
                or was.kind ~= line.kind or was.item ~= line.item or was.place ~= line.place then
                changed = true
                break
            end
        end
    end
    if not changed then return end
    pin.target = spot
    if GameTooltip:IsOwned(pin) then pin:OnMouseEnter() end
end

function NaowhForeverQuestObjectivePinMixin:OnMouseEnter()
    local spot = self.target
    local gold = Style.GOLD_RGB
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(Title(spot), 1, 1, 1)
    if spot.handIn then GameTooltip:AddLine(TEXT_HAND_IN, gold.r, gold.g, gold.b) end
    for _, line in ipairs(spot.lines) do
        GameTooltip:AddLine(GetTitle(line.quest) or "", gold.r, gold.g, gold.b)
        if line.text then GameTooltip:AddLine(line.text, 1, 1, 1, true) end
        if line.place then Party.Progress(line.quest, line.place, line.item == true, AddMember) end
    end
    GameTooltip:AddLine(TEXT_WAYPOINT, Style.Hint())
    GameTooltip:AddLine(Completo.TEXT_HIDE_HINT, Style.Hint())
    GameTooltip:Show()
end

function NaowhForeverQuestObjectivePinMixin:OnMouseLeave()
    GameTooltip:Hide()
end

function NaowhForeverQuestObjectivePinMixin:OnClick(button)
    local spot = self.target
    if button == "RightButton" then
        wipe(menuQuests)
        wipe(inMenu)
        for _, line in ipairs(spot.lines) do
            if not inMenu[line.quest] then
                inMenu[line.quest] = true
                menuQuests[#menuQuests + 1] = line.quest
            end
        end
        return Completo.HideMenu(self, menuQuests)
    end
    if button ~= "LeftButton" then return end
    ns.ToggleWaypoint(Title(spot), spot.map, spot.x, spot.y)
end

function provider:RemoveAllData()
    OpenMap.ForgetPins(self)
    self:GetMap():RemoveAllPinsByTemplate(TEMPLATE)
end

function provider:RefreshAllData(_, entering)
    if not entering then self:RemoveAllData() end
    if not On() then return end
    local map = self:GetMap()
    local maps, retained = OpenMap.PinMaps(self, entering)
    local current = retained and Objectives.List() or list
    for _, spot in ipairs(current:ForMaps(maps, S.Get("mapObjectivesTracked"), S.Get("mapObjectivePaths"))) do
        local x, y = OpenMap.Spot(map, spot.map, spot.x / PERCENT, spot.y / PERCENT)
        if x then OpenMap.PlacePin(self, map, spot.map, x, y, TEMPLATE, spot, x, y) end
    end
end

local function Apply()
    if On() then
        if not added then
            OpenMap.AddPinProvider(WorldMapFrame, provider, On)
            added = true
        end
        if not events then
            events = CreateFrame("Frame")
            events:SetScript("OnEvent", OnQuestEvent)
        end
        for _, event in ipairs(EVENTS) do events:RegisterEvent(event) end
    elseif events then
        events:UnregisterAllEvents()
    end
    Redraw()
end

local function OnSet(key)
    if OWN_KEYS[key] then Apply() end
end

local function OnLogin(self)
    self:UnregisterAllEvents()
    Apply()
end

hooksecurefunc(S, "Set", OnSet)
hooksecurefunc(Q, "SetHidden", OnQuestEvent)
hooksecurefunc(Q, "ShowHidden", OnQuestEvent)
ns.OnApply(Apply)

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", OnLogin)
