-- Unusable.lua: whether the game says you can't use an item or can't learn a recipe, read from its tooltip.
local ns = _G.NaowhForever

local GetHyperlink = C_TooltipInfo.GetHyperlink
local GetItemInfoInstant = C_Item.GetItemInfoInstant

local B = ns.Bags
local S = B.Settings

local GEAR = { [Enum.ItemClass.Weapon] = true, [Enum.ItemClass.Armor] = true }
local RECIPE, BOOK = Enum.ItemClass.Recipe, Enum.ItemRecipeSubclass.Book
local MADE_ITEM = Enum.TooltipDataLineType.NestedBlock
local SKILL_NEEDED = "^" .. ITEM_MIN_SKILL:gsub("%%%d%$", "%%"):gsub("[%(%)%.%+%-%*%?%[%]%^%$]", "%%%0")
    :gsub("%%s", ".+"):gsub("%%d", "%%d+") .. "$"
local RED_FROM, OTHERS_TO = 0.9, 0.2
local TIP_LOADED, REPUTATION = "TOOLTIP_DATA_UPDATE", "UPDATE_FACTION"
local EVENTS = { "SKILL_LINES_CHANGED", "NEW_RECIPE_LEARNED", "PLAYER_LEVEL_CHANGED", "LEARNED_SPELL_IN_SKILL_LINE",
    "NEW_MOUNT_ADDED", "NEW_PET_ADDED", REPUTATION }
local LOADING_FOR, REREAD_DELAY = 2, 0.2

local answers, loading, stale = {}, {}, {}
local events, watching, loadedBy, queued, redraw

local Unusable = {}
B.Unusable = Unusable

local function IsRed(color)
    return color ~= nil and color.r > RED_FROM and color.g < OTHERS_TO and color.b < OTHERS_TO
end

local function IsUseLine(text)
    return text ~= nil and text:find(ITEM_SPELL_TRIGGER_ONUSE, 1, true) == 1
end

local function Read(link)
    local data = GetHyperlink(link)
    if not data then return nil end
    loading[link] = data.dataInstanceID
    local _, _, _, _, _, classID, subclassID = GetItemInfoInstant(link)
    local gear, makes = GEAR[classID], classID == RECIPE and subclassID ~= BOOK
    local unusable, inMade = false, false
    for _, line in ipairs(data.lines) do
        local text = line.leftText
        if text == RETRIEVING_ITEM_INFO then return nil end
        if text == LOCKED then return false end
        inMade = inMade or line.type == MADE_ITEM
        if text == ITEM_SPELL_KNOWN and not inMade then return true end
        if makes and IsUseLine(text) then
            unusable = false
        elseif IsRed(line.leftColor) and (not gear or text and text:find(SKILL_NEEDED)) then
            unusable = true
        end
    end
    return unusable
end

local function Forget()
    wipe(answers)
    wipe(loading)
    wipe(stale)
end

local function Update()
    queued = false
    for link in pairs(stale) do
        local was = answers[link]
        answers[link] = Read(link)
        if answers[link] ~= was then redraw = true end
    end
    wipe(stale)
    if not redraw then return end
    redraw = false
    B.Grid.Remark()
end

local function OnEvent(_, event, id)
    if not (S.Get("enabled") and S.Get("markUnusable")) then
        watching = false
        events:UnregisterAllEvents()
        return Forget()
    end
    if event == TIP_LOADED then
        for link, instance in pairs(loading) do
            if id == nil or instance == id then stale[link] = true end
        end
        if not next(stale) then return end
    elseif event == REPUTATION then
        for link, unusable in pairs(answers) do
            if unusable then stale[link] = true end
        end
        if not next(stale) then return end
    else
        Forget()
        redraw = true
    end
    if queued then return end
    queued = true
    C_Timer.After(REREAD_DELAY, Update)
end

local function Watch()
    watching = true
    if not events then
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", OnEvent)
    end
    for _, name in ipairs(EVENTS) do events:RegisterEvent(name) end
end

local function StopLoading()
    local left = loadedBy - GetTime()
    if left > 0 then return C_Timer.After(left, StopLoading) end
    loadedBy = nil
    wipe(loading)
    events:UnregisterEvent(TIP_LOADED)
end

local function WatchLoading()
    events:RegisterEvent(TIP_LOADED)
    if not loadedBy then C_Timer.After(LOADING_FOR, StopLoading) end
    loadedBy = GetTime() + LOADING_FOR
end

function Unusable.Is(f)
    if not f.complete then return false end
    if not watching then Watch() end
    if answers[f.link] == nil then
        answers[f.link] = Read(f.link)
        WatchLoading()
    end
    return answers[f.link] == true
end
