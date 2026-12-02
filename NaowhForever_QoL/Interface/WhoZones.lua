-- WhoZones.lua: Who Zones, the zone after a subzone in /who results, in chat and in the Who list.
local ns = _G.NaowhForever

local GetAreaInfo = C_Map.GetAreaInfo

local S = ns.QoLSettings

local FINDER = "Blizzard_GroupFinder_VanillaStyle"
local LINK = "|Hplayer:"
local AREA_TAIL = "%%%d*%$?[ds]([^%%]*)%%%d*%$?s$"
local TEXT_AREA = ns.L("%s (%s)")

local zoneOf
local seps
local hooked, filtering = false, false

local function On()
    return S.Get("enabled") and S.Get("whoZones")
end

local function Build()
    zoneOf = {}
    local zones = {}
    for sub, zone in pairs(ns.WhoZones) do
        local name = GetAreaInfo(sub)
        zones[zone] = zones[zone] or GetAreaInfo(zone)
        local zoneName = zones[zone]
        if name and name ~= "" and zoneName and zoneName ~= "" then
            local known = zoneOf[name]
            if known == nil then
                zoneOf[name] = zoneName
            elseif known ~= zoneName then
                zoneOf[name] = false
            end
        end
    end
    for _, zoneName in pairs(zones) do zoneOf[zoneName] = false end
end

local function WithZone(area)
    if not zoneOf then Build() end
    local zone = zoneOf[area]
    return zone and TEXT_AREA:format(area, zone)
end

local function Seps()
    local list = {}
    for _, fmt in ipairs({ WHO_LIST_FORMAT, WHO_LIST_GUILD_FORMAT }) do
        local sep = fmt:match(AREA_TAIL)
        if sep and sep ~= "" then list[#list + 1] = sep end
    end
    return list
end

local function Filter(_, _, msg, ...)
    if issecretvalue(msg) or not msg:find(LINK, 1, true) then return false end
    seps = seps or Seps()
    for _, sep in ipairs(seps) do
        local at = msg:find(sep, 1, true)
        while at do
            local cut = at + #sep
            local text = WithZone(msg:sub(cut))
            if text then return false, msg:sub(1, cut - 1) .. text, ... end
            at = msg:find(sep, at + 1, true)
        end
    end
    return false
end

local function OnInitButton(button, elementData)
    local info = elementData.info
    local area = info.area
    if not On() or issecretvalue(area) or button.Variable:GetText() ~= area then return end
    local text = WithZone(area)
    if not text then return end
    button.Variable:SetText(text)
    if button.tooltip3 or button.Variable:IsTruncated() then
        button.tooltip1 = info.fullName
        button.tooltip2 = WHO_LIST_LEVEL_TOOLTIP:format(info.level)
        button.tooltip3 = text
    end
end

local function HookList()
    if hooked then return end
    hooked = true
    hooksecurefunc(LFGWhoListButtonMixin, "InitButton", OnInitButton)
end

local function Apply()
    if not On() then
        if filtering then
            ChatFrameUtil.RemoveMessageEventFilter("CHAT_MSG_SYSTEM", Filter)
            filtering = false
        end
        return
    end
    if not filtering then
        ChatFrameUtil.AddMessageEventFilter("CHAT_MSG_SYSTEM", Filter)
        filtering = true
    end
    if not hooked then EventUtil.ContinueOnAddOnLoaded(FINDER, HookList) end
end

hooksecurefunc(S, "Set", function(key)
    if key == "enabled" or key == "whoZones" then Apply() end
end)
ns.OnApply(Apply)

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", Apply)

ns.Shared.Settings.Page("QoL/Interface", S):Card({
    id = "whoZones", name = "Who Zones", order = 61, switch = "whoZones",
    help = "Adds the zone after a subzone in Who results, such as Lakeshire (Redridge Mountains).",
})
