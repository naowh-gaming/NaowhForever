-- CampTips.lua: Camp Tooltips, what an object at a campfire gives you and the class buff that keeps it from working.
local ns = _G.NaowhForever

local A = ns.AuraBuffs
local S = A.Settings
local D = A.CampData
local T = ns.THEME

local OBJECT, CREATURE = "GameObject", "Creature"
local TEXT_BLOCKED = ns.L("No effect while you have %s.")
local TEXT_EITHER = ns.L("%s or %s")
local TEXT_FACTION = { Alliance = ns.L("Only works for the Alliance."), Horde = ns.L("Only works for the Horde.") }

local AT_CAMP = { D.CAMPFIRE_NEARBY, D.WELCOMING_CAMPFIRE, D.WELCOMING_CAMPFIRE_CRAFT }

local hooked = false
local objectByName

local function On()
    return S.Get("enabled") and S.Get("campTips")
end

local function EntryID(guid, kind)
    if issecretvalue(guid) or type(guid) ~= "string" then return nil end
    local found, _, _, _, _, entry = strsplit("-", guid)
    return found == kind and tonumber(entry) or nil
end

local function PlainID(id)
    if issecretvalue(id) or type(id) ~= "number" then return nil end
    return id
end

local function AtCamp()
    if InCombatLockdown() or C_Secrets.ShouldAurasBeSecret() then return false end
    for _, id in ipairs(AT_CAMP) do
        if C_UnitAuras.GetPlayerAuraBySpellID(id) then return true end
    end
    return false
end

local function Names()
    if objectByName then return objectByName end
    local names, all = {}, true
    for name, object in pairs(D.OBJECT_NAMES) do names[name] = object end
    for spell, object in pairs(D.PLACED_BY) do
        local name = C_Spell.GetSpellName(spell)
        if name then names[name] = object else all = false end
    end
    if all then objectByName = names end
    return names
end

local function NamedObject(lines)
    if issecretvalue(lines) or type(lines) ~= "table" or not lines[1] then return nil end
    local name = lines[1].leftText
    if issecretvalue(name) or type(name) ~= "string" or not AtCamp() then return nil end
    return Names()[name]
end

local function ObjectID(data)
    local object = EntryID(data.guid, OBJECT)
    if object then return object end
    object = PlainID(data.id)
    if object and D.OBJECTS[object] then return object end
    return NamedObject(data.lines)
end

local function Amounts(tip)
    local best
    local level = UnitLevel("player")
    for _, step in ipairs(tip.steps) do
        if level >= step[1] then best = step end
    end
    return best
end

local function Blockers(tip)
    local text
    for _, id in ipairs(tip.blockers or {}) do
        local name = C_Spell.GetSpellName(id)
        if name then text = text and TEXT_EITHER:format(text, name) or name end
    end
    return text
end

local function Add(tooltip, tip, object)
    local amounts = tip.steps and Amounts(tip)
    for i, line in ipairs(tip.lines) do
        local amount = amounts and amounts[i + 1]
        if amount or not amounts then
            tooltip:AddLine(amount and line:format(amount) or line, T.fg.r, T.fg.g, T.fg.b)
        end
    end
    local extra = D.EXTRAS[object]
    if extra then tooltip:AddLine(extra, T.fg.r, T.fg.g, T.fg.b) end
    local faction = D.BANNER_FACTION[object]
    local blocked = Blockers(tip)
    if faction and faction ~= UnitFactionGroup("player") then
        tooltip:AddLine(TEXT_FACTION[faction], T.muted.r, T.muted.g, T.muted.b, true)
    elseif blocked then
        tooltip:AddLine(TEXT_BLOCKED:format(blocked), T.muted.r, T.muted.g, T.muted.b, true)
    end
    tooltip:Show()
end

local function Ready(tooltip, data)
    return tooltip == GameTooltip and not tooltip:IsForbidden() and data and On()
end

local function OnObject(tooltip, data)
    if not Ready(tooltip, data) then return end
    local object = ObjectID(data)
    local tip = object and D.TIPS[D.OBJECTS[object]]
    if tip then Add(tooltip, tip, object) end
end

local function OnUnit(tooltip, data)
    if not Ready(tooltip, data) then return end
    local creature = EntryID(data.guid, CREATURE)
    local tip = creature and D.TIPS[D.CREATURES[creature]]
    if tip then Add(tooltip, tip) end
end

local function Apply()
    if hooked or not On() then return end
    hooked = true
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Object, OnObject)
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, OnUnit)
end

hooksecurefunc(S, "Set", function(key)
    if key == "enabled" or key == "campTips" then Apply() end
end)
ns.OnApply(Apply)

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", Apply)
