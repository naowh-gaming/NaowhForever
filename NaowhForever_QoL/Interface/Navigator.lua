-- Navigator.lua: presentation for the shared Quest, Journey and map-pin navigator.
local ns = _G.NaowhForever
local S, T, Parts = ns.QoLSettings, ns.THEME, ns.Shared.Parts
local HUD = {}
ns.WaypointHUD = HUD
local MEDIA = "Interface\\AddOns\\NaowhForever_Utilities\\Journeys\\Media\\"
local ICON = {
    pickup = "Interface\\GossipFrame\\AvailableQuestIcon", turn = "Interface\\GossipFrame\\ActiveQuestIcon",
    loot = "Interface\\Icons\\INV_Misc_Bag_10", escort = "Interface\\Icons\\Ability_Warrior_DefensiveStance",
    entrance = "Interface\\Icons\\INV_Misc_Map_01", kill = "Interface\\Icons\\Ability_DualWield",
    object = "Interface\\Icons\\INV_Misc_Gear_01", goal = MEDIA .. "goal",
}
local SEGMENTS, TAU = 28, 2 * math.pi
local SIZE = { compact = { 276, 38 }, standard = { 346, 46 }, detailed = { 388, 68 } }
local TEXT_AT = ns.L("At objective")
local TEXT_STOP = ns.L("Stop %d of %d")
local TEXT_NEXT = ns.L("Next - %s")
local TEXT_AWAY = ns.L("Moving away")
local TEXT_PASSED = ns.L("You may have passed the stop")
local TEXT_STUCK = ns.L("Check the entrance or review the route")
local TEXT_DEPART = ns.L("Departs in %s")
local function Clock(seconds)
    local n = math.max(0, math.floor(seconds + 0.5))
    return ("%d:%02d"):format(math.floor(n / 60), n % 60)
end

local function Menu(button)
    if InCombatLockdown() then return end
    local n = ns.Navigation
    ns.DropdownMenu(button, function(root)
        root:CreateButton(ns.L("Waypoint Manager"), function() n.Open() end)
        if ns.JourneyNavigator and ns.JourneyNavigator() then
            if ns.ToggleJourneyCard then root:CreateButton(ns.L("Toggle Journey card"), ns.ToggleJourneyCard) end
            if ns.PlanMyQuests then root:CreateButton(ns.L("Plan My Quests"), ns.PlanMyQuests) end
            root:CreateButton(ns.L("Pause"), n.Pause)
        elseif ns.ActiveWaypointRoute() then
            root:CreateButton(ns.L("Pause"), n.Pause)
        end
        root:CreateButton(ns.L("Resume"), n.Resume)
        root:CreateButton(ns.L("Save favorite"), function() n.Command("favorite") end)
        root:CreateButton(ns.L("Copy waypoint"), function() n.Command("share") end)
    end)
end

function HUD.Build(nav)
    nav.more = CreateFrame("Button", nil, nav)
    nav.more:SetAllPoints(nav.fill)
    nav.more:SetScript("OnClick", Menu)
    nav.progress = ns.Solid(nav, "OVERLAY", T.accent, 1)
    nav.progress:SetPoint("BOTTOMLEFT")
    nav.footer = Parts.HudText(ns.Font(nav, 11, nil, T.muted))
    nav.footer:SetPoint("BOTTOMLEFT", 10, 7)
    nav.footer:SetPoint("BOTTOMRIGHT", -10, 7)
    nav.footer:SetWordWrap(false)
    nav.footer:SetJustifyH("LEFT")
    nav.compass = nav:CreateTexture(nil, "OVERLAY")
    nav.compass:SetPoint("CENTER", nav.fill)
    nav.compass:SetTexture(ns.MEDIA .. "chevron")
    nav.compass:SetSize(21, 21)
    nav.compass:Hide()
end

local function Ring(nav, value)
    if not nav.dots then
        nav.dots = {}
        for i = 1, SEGMENTS do
            local angle = TAU * (i - 1) / SEGMENTS
            local dot = ns.Solid(nav, "OVERLAY", T.accent, 1)
            dot:SetSize(2, 2)
            dot:SetPoint("CENTER", nav.fill, "CENTER", 15 * math.sin(angle), 15 * math.cos(angle))
            nav.dots[i] = dot
        end
    end
    for i, dot in ipairs(nav.dots) do dot:SetAlpha(i <= value * SEGMENTS and 1 or 0.24); dot:Show() end
end

function HUD.Context(o, placed, quest)
    local info = ns.JourneyNavigator and ns.JourneyNavigator()
    if not info or not (placed or info.camp and quest and quest == info.quest) then info = nil end
    o.journey = info
    if info then
        if info.kind and info.kind ~= "walk" then o.icon = ICON[info.kind] or MEDIA .. info.kind end
        if info.objectives and S.Get("waypointObjectives") then o.objectives = info.objectives end
        if info.camp then o.note = TEXT_AT end
        if info.first and info.batch then o.sub = info.first end
        if info.at and info.count > 1 and not info.first then o.sub = TEXT_STOP:format(info.at, info.count) end
        o.canSkip = ns.WaypointRouteCanSkip()
    end
    local key = quest or (not issecretvalue(o.name) and o.name) or ""
    if key ~= o.targetKey or o.owner ~= ns.placedWaypoint then
        o.targetKey, o.owner = key, ns.placedWaypoint
        o.nearest = nil
        o.maxYards, o.away, o.stalled, o.still, o.heading = nil, nil, nil, nil, nil
    end
    o.smooth = S.Get("waypointSmooth")
    o.fadeCombat = S.Get("waypointCombatFade")
end

function HUD.Heading(o, angle, elapsed, yards)
    if not o.smooth or not elapsed then return angle end
    local old = o.heading
    if old and yards < 4 then return old end
    if old then
        local delta = angle - old
        angle = old + math.atan2(math.sin(delta), math.cos(delta)) * (1 - math.exp(-elapsed * 16))
        if math.abs(angle) > TAU then angle = angle % TAU end
    end
    o.heading = angle
    return angle
end

function HUD.Sample(o, rate, yards)
    o.nearest = math.min(o.nearest or yards, yards)
    if yards < 20 or o.journey and (o.journey.camp or o.journey.departs) then
        o.away, o.stalled, o.still = nil, nil, nil
        return
    end
    o.away = rate < -2 and (o.away or 0) + 1 or 0
    local speed = GetUnitSpeed("player")
    o.still = not issecretvalue(speed) and speed > 1 and math.abs(rate) < 0.5 and (o.still or 0) + 1 or 0
    o.stalled = o.still >= 10
end

function HUD.Turn(nav, angle)
    if nav.compass:IsShown() then nav.compass:SetRotation(angle or 0) end
end

function HUD.Paint(nav, o)
    local layout = S.Get("waypointLayout") or "standard"
    local style = S.Get("waypointArrow") or "classic"
    local minimal, ring = style == "minimal", style == "compass"
    local detailed = layout == "detailed" or style == "navigator"
    local size = SIZE[detailed and "detailed" or layout] or SIZE.standard
    if nav.layout ~= size then
        nav.layout = size
        nav:SetSize(size[1], size[2])
        nav.fill:ClearAllPoints()
        nav.fill:SetPoint("LEFT", 11, detailed and 10 or 0)
    end
    nav:SetScale(S.Get("waypointNavScale") or 1)
    local info = o.journey
    local camp = info and info.camp
    local arrived = o.mode == "arrived"
    local yards = o.yards or 0
    o.maxYards = math.max(1, o.maxYards or 0, yards)
    local progress = (arrived or camp) and 1 or 1 - yards / o.maxYards
    local compass = (minimal or ring) and not arrived and not camp and o.angle ~= nil
    if compass then
        nav.fill:Hide()
        nav.ring:Hide()
        nav.icon:Hide()
        nav.arrow:Hide()
        if nav.game then nav.game.arrow:Hide() end
    end
    nav.compass:SetShown(compass)
    HUD.Turn(nav, o.angle)
    if compass and ring then Ring(nav, progress)
    elseif nav.dots then for _, dot in ipairs(nav.dots) do dot:Hide() end end
    local warning = (o.away or 0) >= 3 and (o.nearest and o.nearest < 20 and TEXT_PASSED or TEXT_AWAY)
        or o.stalled and TEXT_STUCK
    local color = warning and ns.Shared.Style.WARN_RGB or T.accent
    nav.compass:SetVertexColor(color.r, color.g, color.b)
    nav.arrow:SetVertexColor(color.r, color.g, color.b)
    nav.progress:SetSize(math.max(1, size[1] * progress), 2)
    nav.progress:SetShown(not minimal and layout ~= "compact" and progress > 0)
    local sub = o.sub or ""
    if warning and not camp then sub = warning
    elseif camp then
        nav.dist:SetText(TEXT_AT)
        nav.arrow:Hide()
        if nav.game then nav.game.arrow:Hide() end
    elseif info and info.departs and info.departs > GetServerTime() then
        sub = TEXT_DEPART:format(Clock(info.departs - GetServerTime()))
    elseif not detailed and o.seconds and not arrived then
        sub = Clock(o.seconds) .. (sub ~= "" and "   " .. sub or "")
    end
    nav.sub:SetText(sub)
    nav.footer:SetShown(detailed)
    if detailed then
        local parts = {}
        if info then
            parts[1] = TEXT_STOP:format(info.at, info.count)
            if info.seconds and o.walk then parts[#parts + 1] = Clock(info.seconds) end
            if info.next then parts[#parts + 1] = TEXT_NEXT:format(info.next) end
        elseif o.seconds then parts[1] = Clock(o.seconds) end
        if #parts == 0 then parts[1] = o.note or o.name end
        nav.footer:SetText(table.concat(parts, "    "))
    end
end

local coord, mapCoord, ticker, moving
local function Format(map, x, y)
    local precision = S.Get("waypointDecimals") or 1
    return (("%." .. precision .. "f, %." .. precision .. "f   #%d")):format(x, y, map)
end

local function Update()
    if not (coord and coord:IsShown()) and not (mapCoord and mapCoord:IsShown() and WorldMapFrame:IsVisible()) then return end
    local point = ns.Navigation.Here()
    local label = point and Format(point[2], point[3], point[4]) or "--"
    if coord and coord:IsShown() then coord.text:SetText(label) end
    if not mapCoord or not mapCoord:IsShown() or not WorldMapFrame:IsVisible() then return end
    local x, y = WorldMapFrame:GetNormalizedCursorPosition()
    local map = WorldMapFrame:GetMapID()
    local cursor = map and x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1 and Format(map, x * 100, y * 100)
    mapCoord.text:SetText(ns.L("Player") .. "  " .. label .. "     " .. ns.L("Cursor") .. "  " .. (cursor or "--"))
end

local function Coordinate(parent, width)
    local widget = CreateFrame("Button", nil, parent)
    widget:SetSize(width, 24)
    Parts.HudBackdrop(widget)
    widget.text = Parts.HudText(ns.Font(widget, 12))
    widget.text:SetPoint("CENTER")
    widget:SetScript("OnClick", function() ns.Navigation.Share(ns.Navigation.Here()) end)
    return widget
end

local function Save(pos)
    S.Set("waypointCoordPos", { point = pos.point, relPoint = pos.relPoint, x = pos.x, y = pos.y })
end

local function Apply()
    local enabled = S.Get("enabled")
    local player, map = enabled and S.Get("waypointCoords"), enabled and S.Get("waypointMapCoords")
    if player and not coord then
        coord = Coordinate(UIParent, 182)
        coord:SetClampedToScreen(true)
        coord.mover = ns.UI.AttachMover(coord, "Waypoint coordinates", Save, "QoL/Interface", "QoL/Interface:waypoints")
    end
    if coord then
        coord:ClearAllPoints()
        local pos = S.Get("waypointCoordPos")
        if pos then coord:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
        else coord:SetPoint("TOP", UIParent, "TOP", 0, -134) end
        coord:SetShown(player)
        coord.mover:SetShown(player and moving)
    end
    if map and not mapCoord and WorldMapFrame then
        mapCoord = Coordinate(WorldMapFrame, 420)
        mapCoord:SetPoint("BOTTOM", WorldMapFrame, "BOTTOM", 0, 34)
        mapCoord:SetFrameLevel(WorldMapFrame:GetFrameLevel() + 30)
    end
    if mapCoord then mapCoord:SetShown(map) end
    if ticker then ticker:Cancel(); ticker = nil end
    if player or map then
        Update()
        ticker = C_Timer.NewTicker(0.2, Update)
    end
end
hooksecurefunc(S, "Set", function(key)
    if key == "enabled" or key == "waypointCoords" or key == "waypointMapCoords" then Apply() end
end)
hooksecurefunc(ns, "ShowUnlockMode", function() moving = true; Apply() end)
hooksecurefunc(ns, "HideUnlockMode", function() moving = false; Apply() end)
ns.OnApply(Apply)
local login = CreateFrame("Frame")
login:RegisterEvent("PLAYER_LOGIN")
login:SetScript("OnEvent", Apply)
