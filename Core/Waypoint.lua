-- Waypoint.lua: a waypoint on the map for any module (ns.PlaceWaypoint, ns.ToggleWaypoint for map pins), TomTom's when loaded.
local ns = _G.NaowhForever

local PERCENT = 100
local ARRIVED_WITHIN = 0.05
local ROUTE_MIN_STOPS = 2
local PLACE_FIELDS = 8
local TOMTOM_FROM = "Naowh Forever"
local TEXT_SPOT = "%s%s: %s %.1f, %.1f"
local TEXT_TOMTOM = ns.L("TomTom waypoint for ")
local TEXT_PLACED = ns.L("Waypoint for ")
local TEXT_ROUTE_STOP = ns.L("%s, stop %d of %d: %s%s")
local TEXT_NO_WAYPOINTS = ns.L("That map does not take waypoints.")
local TEXT_LATER = ns.L(" (placed when you close the map)")
local TEXT_REMOVED = ns.L("Removed the waypoint for ")
local TEXT_REMOVED_LATER = ns.L(" (removed when you close the map)")
local PREVIEW_TEMPLATE = "NaowhForeverWaypointPreviewPinTemplate"
local GAME_PIN_TEMPLATE = "WaypointLocationPinTemplate"
local UNDER_LEVEL = "PIN_FRAME_LEVEL_AREA_POI"
local WORLD_POS_RETURN = 2
local ROUTE_TICK = 1

ns.WAYPOINT_HOLD = 4

local tomtomWaypoint, tomtomSpot
local route, ticker
local arrivals = 0
local routeListeners = {}
local toldKey, toldAt
local watch = CreateFrame("Frame")
local dungeon, wasInside
local CLEAR, RELEASE = {}, {}
local pending, held, preview

local function MapOpen()
    return WorldMapFrame ~= nil and WorldMapFrame:IsVisible()
end

local function MapPoint(map, x, y)
    return UiMapPoint.CreateFromCoordinates(map, x / PERCENT, y / PERCENT)
end

function ns.CanPlaceWaypoint(map)
    return (TomTom and TomTom.AddWaypoint) ~= nil or C_Map.CanSetUserWaypointOnMap(map)
end

function ns.WaypointText(title, map, x, y, note)
    local info = C_Map.GetMapInfo(map)
    return TEXT_SPOT:format(title, note or "", info and info.name or "", x, y)
end

local function PlaceTomTom(title, map, x, y, note)
    if tomtomWaypoint then pcall(TomTom.RemoveWaypoint, TomTom, tomtomWaypoint) end
    local ok, uid = pcall(TomTom.AddWaypoint, TomTom, map, x / PERCENT, y / PERCENT, {
        title = title .. (note or ""), from = TOMTOM_FROM, persistent = false, crazy = true,
        silent = true,
    })
    if not ok then return false end
    tomtomWaypoint, tomtomSpot = uid, { map, x, y }
    ns.Print(TEXT_TOMTOM .. ns.WaypointText(title, map, x, y, note))
    return true
end

function ns.WaypointLink(map, x, y)
    if MapOpen() or not C_Map.CanSetUserWaypointOnMap(map) then return nil end
    local previous = C_Map.GetUserWaypoint()
    C_Map.SetUserWaypoint(MapPoint(map, x, y))
    local link = C_Map.GetUserWaypointHyperlink()
    if previous then C_Map.SetUserWaypoint(previous) else C_Map.ClearUserWaypoint() end
    return link
end

local WatchDungeon

local function SetNow(title, map, x, y, note, icon, clearInside, details)
    ns.placedWaypoint = { title = title, note = note, icon = icon, map = map, x = x, y = y, details = details }
    WatchDungeon(clearInside)
    C_Map.SetUserWaypoint(MapPoint(map, x, y))
    if C_SuperTrack then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
end

local function ClearNow()
    WatchDungeon(false)
    ns.placedWaypoint = nil
    C_Map.ClearUserWaypoint()
    if C_SuperTrack then C_SuperTrack.ClearAllSuperTracked() end
end

local function TrackNow(quest)
    C_Map.ClearUserWaypoint()
    C_SuperTrack.SetSuperTrackedQuestID(quest)
end

-- Under the quest, rare and other map pins, so a waypoint on a quest giver leaves its pin clickable.
local function BelowPins(pin)
    pin:SetFrameLevel(pin:GetMap():GetPinFrameLevelsManager():GetFrameLevelStart(UNDER_LEVEL) - 1)
end

local lowered = {}

local function LowerGamePin(map, template)
    if template ~= GAME_PIN_TEMPLATE then return end
    for pin in map:EnumeratePinsByTemplate(GAME_PIN_TEMPLATE) do
        if not lowered[pin] then
            hooksecurefunc(pin, "ApplyFrameLevel", BelowPins)
            lowered[pin] = true
        end
        BelowPins(pin)
    end
end

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", function() hooksecurefunc(WorldMapFrame, "AcquirePin", LowerGamePin) end)

NaowhForeverWaypointPreviewPinMixin = CreateFromMixins(MapCanvasPinMixin)
NaowhForeverWaypointPreviewPinMixin.ApplyFrameLevel = BelowPins

function NaowhForeverWaypointPreviewPinMixin:OnLoad()
    self:SetScalingLimits(1, 1.0, 1.2)
end

function NaowhForeverWaypointPreviewPinMixin:CheckMouseButtonPassthrough() end

local function PreviewSpot(worldMap, map, x, y)
    local mapID = worldMap:GetMapID()
    if map == mapID then return x, y end
    local OpenMap = ns.Shared.OpenMap
    if OpenMap.On() then return OpenMap.Spot(worldMap, map, x, y) end
    local continent, world = C_Map.GetWorldPosFromMapPos(map, CreateVector2D(x, y))
    local pos = continent and world and select(WORLD_POS_RETURN, C_Map.GetMapPosFromWorldPos(continent, world, mapID))
    if not pos then return end
    local px, py = pos:GetXY()
    if px >= 0 and px <= 1 and py >= 0 and py <= 1 then return px, py end
end

ns.ProjectWaypoint = PreviewSpot

local function NewPreview()
    local provider = CreateFromMixins(MapCanvasDataProviderMixin)
    function provider:RemoveAllData()
        self:GetMap():RemoveAllPinsByTemplate(PREVIEW_TEMPLATE)
    end
    function provider:RefreshAllData()
        self:RemoveAllData()
        if not (pending and pending[2]) then return end
        local map = self:GetMap()
        local x, y = PreviewSpot(map, pending[2], pending[3] / PERCENT, pending[4] / PERCENT)
        if x then map:AcquirePin(PREVIEW_TEMPLATE):SetPosition(x, y) end
    end
    WorldMapFrame:AddDataProvider(provider)
    return provider
end

-- Release only the Journey pin on death. Leave corpse and quest tracking to the game.
local function Release()
    WatchDungeon(false)
    ns.placedWaypoint = nil
    C_Map.ClearUserWaypoint()
end

local function Flush()
    local change = pending
    if not change then return end
    pending = nil
    held:UnregisterAllEvents()
    preview:RemoveAllData()
    if change == RELEASE then
        Release()
    elseif change == CLEAR then
        ClearNow()
    elseif change.quest then
        TrackNow(change.quest)
    else
        SetNow(unpack(change, 1, PLACE_FIELDS))
    end
end

local function FlushClosed()
    if not MapOpen() then Flush() end
end

local function FlushAfterClose()
    C_Timer.After(0, FlushClosed)
end

local function DropPending()
    pending = nil
    held:UnregisterAllEvents()
    preview:RemoveAllData()
end

local function Hold(change)
    pending = change
    if not held then
        held = CreateFrame("Frame")
        held:SetScript("OnEvent", DropPending)
        WorldMapFrame:HookScript("OnHide", FlushAfterClose)
        preview = NewPreview()
    end
    held:RegisterEvent("USER_WAYPOINT_UPDATED")
    preview:RefreshAllData()
end

local function SetGameWaypoint(title, map, x, y, note, icon, clearInside, details)
    if not MapOpen() then
        SetNow(title, map, x, y, note, icon, clearInside, details)
        return false
    end
    Hold({ title, map, x, y, note, icon, clearInside, details })
    return true
end

function ns.TrackQuest(quest)
    if MapOpen() then Hold({ quest = quest }) else TrackNow(quest) end
end

function ns.ActiveWaypointRoute()
    return route
end

local function RouteStop()
    if ns.JourneyStop then
        local key, title, at, stops = ns.JourneyStop()
        if key then return key, title, at, stops end
    end
    if route then return route, route.title, route.at, route.stops end
end

function ns.WaypointRouteStops()
    return (select(4, RouteStop()))
end

function ns.OnWaypointRouteChange(fn)
    routeListeners[#routeListeners + 1] = fn
end

function ns.WaypointRouteChanged()
    local key, title, at, stops = RouteStop()
    if key == toldKey and at == toldAt then return end
    toldKey, toldAt = key, at
    for _, fn in ipairs(routeListeners) do fn(title, at, stops and #stops) end
end

local function EndRoute()
    route = nil
    watch:UnregisterAllEvents()
    if ticker then
        ticker:Cancel()
        ticker = nil
    end
    ns.WaypointRouteChanged()
end

function ns.ClearWaypoint(keepTracked)
    if ns.JourneyCancel then ns.JourneyCancel() end
    EndRoute()
    if MapOpen() then
        Hold(keepTracked and RELEASE or CLEAR)
    elseif keepTracked then
        Release()
    else
        ClearNow()
    end
end

function ns.ShowJourneyStep(title, map, x, y, note, icon, details)
    EndRoute()
    if not C_Map.CanSetUserWaypointOnMap(map) then return false end
    SetGameWaypoint(title, map, x, y, note, icon, false, details)
    return true
end

function ns.PlaceWaypoint(title, map, x, y, note, icon, clearInside)
    EndRoute()
    if ns.JourneyTo and ns.JourneyTo(title, { { title, map, x, y, note, icon } }) then return true end
    local pin = ns.WaypointPinOn and ns.WaypointPinOn()
    if not pin and TomTom and TomTom.AddWaypoint and PlaceTomTom(title, map, x, y, note) then return true end
    if not C_Map.CanSetUserWaypointOnMap(map) then
        ns.Print(TEXT_NO_WAYPOINTS)
        return false
    end
    local later = SetGameWaypoint(title, map, x, y, note, icon, clearInside)
    ns.Print(TEXT_PLACED .. ns.WaypointText(title, map, x, y, note) .. (later and TEXT_LATER or ""))
    return true
end

local function Near(position, spot)
    return math.abs(position * PERCENT - spot) < ARRIVED_WITHIN
end

local function StillPlaced()
    local point, placed = C_Map.GetUserWaypoint(), ns.placedWaypoint
    return point ~= nil and placed ~= nil and point.uiMapID == placed.map and Near(point.position.x, placed.x)
        and Near(point.position.y, placed.y)
end

local function SameSpot(map, x, y, spotMap, spotX, spotY)
    return map == spotMap and math.abs(x - spotX) < ARRIVED_WITHIN and math.abs(y - spotY) < ARRIVED_WITHIN
end

local function TomTomHere(map, x, y)
    if not (tomtomWaypoint and TomTom and TomTom.RemoveWaypoint) then return false end
    if TomTom.IsValidWaypoint and not TomTom:IsValidWaypoint(tomtomWaypoint) then return false end
    return SameSpot(map, x, y, tomtomSpot[1], tomtomSpot[2], tomtomSpot[3])
end

local function PendingHere(map, x, y)
    return pending ~= nil and pending ~= CLEAR and pending ~= RELEASE and not pending.quest
        and SameSpot(map, x, y, pending[2], pending[3], pending[4])
end

function ns.ReleaseJourneyPin(step)
    if not step then return end
    if PendingHere(step.map, step.x, step.y) then DropPending() end
    local placed = ns.placedWaypoint
    if not pending and StillPlaced() and SameSpot(step.map, step.x, step.y, placed.map, placed.x, placed.y) then
        if MapOpen() then Hold(RELEASE) else Release() end
    end
end

function ns.WaypointBusy()
    return pending ~= nil or C_Map.GetUserWaypoint() ~= nil
end

local function PlacedHere(map, x, y)
    local placed = ns.placedWaypoint
    return pending == nil and StillPlaced() and SameSpot(map, x, y, placed.map, placed.x, placed.y)
end

local function JourneyHere(map, x, y)
    if not ns.JourneyDestination then return false end
    local toMap, toX, toY = ns.JourneyDestination()
    return toMap ~= nil and SameSpot(map, x, y, toMap, toX, toY)
end

function ns.ToggleWaypoint(title, map, x, y, note, icon, clearInside)
    local later = false
    if TomTomHere(map, x, y) then
        pcall(TomTom.RemoveWaypoint, TomTom, tomtomWaypoint)
        tomtomWaypoint, tomtomSpot = nil, nil
    elseif JourneyHere(map, x, y) then
        later = MapOpen()
        ns.ClearWaypoint()
    elseif PendingHere(map, x, y) then
        DropPending()
    elseif PlacedHere(map, x, y) then
        later = MapOpen()
        ns.ClearWaypoint()
    else
        return ns.PlaceWaypoint(title, map, x, y, note, icon, clearInside)
    end
    ns.Print(TEXT_REMOVED .. ns.WaypointText(title, map, x, y, note) .. (later and TEXT_REMOVED_LATER or ""))
    return true
end

function ns.GuideWaypointIsCurrent()
    if pending then return pending[PLACE_FIELDS] and pending[PLACE_FIELDS].guide == true or false end
    if C_SuperTrack.IsSuperTrackingUserWaypoint and not C_SuperTrack.IsSuperTrackingUserWaypoint() then return false end
    local placed = ns.placedWaypoint
    return placed and placed.details and placed.details.guide == true and StillPlaced() or false
end

function ns.NoWaypoint(ignoreTracked)
    if pending or C_Map.HasUserWaypoint() then return false end
    if not ignoreTracked and C_SuperTrack.GetHighestPrioritySuperTrackingType() then return false end
    if ns.JourneyRecovering and ns.JourneyRecovering() then return false end
    return not (ns.JourneyDestination and ns.JourneyDestination())
end

function ns.SetGuideWaypoint(title, map, x, y, details)
    if not C_Map.CanSetUserWaypointOnMap(map) then return false end
    if ns.JourneyCancel then ns.JourneyCancel() end
    EndRoute()
    if ns.JourneyTo and ns.JourneyTo(title, { { title, map, x, y } }, nil, details) then return true end
    SetGameWaypoint(title, map, x, y, nil, nil, false, details)
    return true
end

function ns.ClearGuideWaypoint(details)
    local function Mine(d) return type(d) == "table" and d.guide == true and (details == nil or d == details) end
    local journey = ns.JourneyDetails and ns.JourneyDetails()
    if Mine(journey) and ns.JourneyCancel then ns.JourneyCancel() end
    if pending and Mine(pending[PLACE_FIELDS]) then DropPending() end
    if not ns.GuideWaypointIsCurrent() then return end
    local placed = ns.placedWaypoint
    if details ~= nil and not (placed and placed.details == details) then return end
    ns.ClearWaypoint()
end

function ns.KeepTracked(quest)
    if not MapOpen() then
        if quest then
            C_SuperTrack.SetSuperTrackedQuestID(quest)
        elseif C_Map.HasUserWaypoint() then
            C_SuperTrack.SetSuperTrackedUserWaypoint(true)
        end
    elseif quest and (not pending or pending == RELEASE) then
        Hold({ quest = quest })
    elseif not (quest or pending) and StillPlaced() then
        local p = ns.placedWaypoint
        Hold({ p.title, p.map, p.x, p.y, p.note, p.icon, false, p.details })
    end
end

function ns.GuideWaypointTaken(details)
    if ns.JourneyRecovering and ns.JourneyRecovering() then return true end
    if ns.JourneyDestination and ns.JourneyDestination() then
        return not (ns.JourneyDetails and ns.JourneyDetails() == details)
    end
    if pending and pending ~= RELEASE then return pending ~= CLEAR and pending[PLACE_FIELDS] ~= details end
    local quest = C_SuperTrack.GetSuperTrackedQuestID()
    if quest and quest ~= 0 then return not details.ownsQuest(quest) end
    local placed = ns.placedWaypoint
    if C_Map.HasUserWaypoint() and not (placed and placed.details == details and StillPlaced()) then return true end
    local kind, types = C_SuperTrack.GetHighestPrioritySuperTrackingType(), Enum.SuperTrackingType
    return kind ~= nil and kind ~= types.UserWaypoint and kind ~= types.Corpse
end

function ns.RestGuideWaypoint(details)
    local routed = ns.JourneyDetails ~= nil and ns.JourneyDetails() == details
    if routed and ns.JourneyCancel then ns.JourneyCancel() end
    local waiting = pending ~= nil and pending[PLACE_FIELDS] == details
    if waiting then DropPending() end
    local placed = ns.placedWaypoint
    local replaced = pending ~= nil or ns.JourneyDestination ~= nil and ns.JourneyDestination() ~= nil
    local up = not replaced and placed ~= nil and placed.details == details and StillPlaced()
    if up then
        if MapOpen() then Hold(RELEASE) else Release() end
    end
    return routed or waiting or up
end

function ns.DismissGuideWaypoint(details)
    ns.ClearWaypoint()
end

local function InDungeon()
    local _, kind = IsInInstance()
    return kind == "party" or kind == "raid"
end

local function OnDungeonEvent()
    local inside = InDungeon()
    local entered = inside and not wasInside
    wasInside = inside
    if entered and StillPlaced() then ns.ClearWaypoint() end
end

function WatchDungeon(on)
    if not on then
        if dungeon then dungeon:UnregisterAllEvents() end
        return
    end
    if not dungeon then
        dungeon = CreateFrame("Frame")
        dungeon:SetScript("OnEvent", OnDungeonEvent)
    end
    wasInside = InDungeon()
    dungeon:RegisterEvent("PLAYER_ENTERING_WORLD")
end

local function OnStop(point)
    local stop = route.stops[route.at]
    return point ~= nil and point.uiMapID == stop[2] and Near(point.position.x, stop[3])
        and Near(point.position.y, stop[4])
end

local function PlaceStop()
    local stop = route.stops[route.at]
    if not C_Map.CanSetUserWaypointOnMap(stop[2]) then
        ns.Print(TEXT_NO_WAYPOINTS)
        EndRoute()
        return false
    end
    route.reached = false
    if route.arrive then
        route.c, route.spot = C_Map.GetWorldPosFromMapPos(stop[2], CreateVector2D(stop[3] / PERCENT, stop[4] / PERCENT))
    end
    local later = SetGameWaypoint(stop[1], stop[2], stop[3], stop[4], stop[5], stop[6])
    ns.Print(TEXT_ROUTE_STOP:format(route.title, route.at, #route.stops,
        ns.WaypointText(stop[1], stop[2], stop[3], stop[4], stop[5]), later and TEXT_LATER or ""))
    ns.WaypointRouteChanged()
    return true
end

local function NextStopAfterHold(this)
    if this ~= arrivals or not route then return end
    if route.at == #route.stops and not route.again then EndRoute() return end
    route.at = route.at % #route.stops + 1
    PlaceStop()
end

local function Arrive()
    route.reached = true
    if ns.Navigation then ns.Navigation.Visit(route.stops[route.at]) end
    arrivals = arrivals + 1
    local this = arrivals
    C_Timer.After(ns.WAYPOINT_HOLD, function() NextStopAfterHold(this) end)
end

function ns.WaypointRouteReached()
    if not (route and OnStop(C_Map.GetUserWaypoint())) then return false end
    Arrive()
    return true
end

function ns.WaypointRouteNear(yards)
    if not (route and route.spot) or route.reached then return false end
    local x, y, _, c = UnitPosition("player")
    if not x or (issecretvalue and issecretvalue(x)) or c ~= route.c then return false end
    local dx, dy = x - route.spot.x, y - route.spot.y
    if dx * dx + dy * dy > yards * yards then return false end
    return ns.WaypointRouteReached()
end

local function OnRouteTick()
    ns.WaypointRouteNear(route.arrive)
end

local function RouteCanSkip()
    return route ~= nil and (route.again or route.at < #route.stops)
end

function ns.WaypointRouteCanSkip()
    if ns.JourneyCanSkip and ns.JourneyCanSkip() then return true end
    return RouteCanSkip()
end

function ns.WaypointRouteSkip(count)
    if ns.JourneySkip and ns.JourneySkip(count) then return true end
    if not RouteCanSkip() then return false end
    arrivals = arrivals + 1
    count = type(count) == "number" and count or 1
    route.at = (route.at + count - 1) % #route.stops + 1
    return PlaceStop()
end

function NaowhForever_SkipRouteStop()
    ns.WaypointRouteSkip()
end

local function ClearedAfterFrame()
    if route and not route.reached and not C_Map.GetUserWaypoint() then EndRoute() end
end

local function OnRouteEvent(_, event, isWaypoint)
    local point = C_Map.GetUserWaypoint()
    if event == "USER_WAYPOINT_UPDATED" then
        if point then
            if not OnStop(point) then EndRoute() end
        elseif not route.reached then
            C_Timer.After(0, ClearedAfterFrame)
        end
    elseif not isWaypoint then
        if point then
            ns.WaypointRouteReached()
        elseif not route.reached then
            Arrive()
        end
    end
end

watch:SetScript("OnEvent", OnRouteEvent)

function ns.PlaceWaypointRoute(title, stops, arrive, again)
    if ns.JourneyTo and ns.JourneyTo(title, stops, nil, nil, again) then
        EndRoute()
        return true
    end
    if #stops < ROUTE_MIN_STOPS then
        local stop = stops[1]
        return stop ~= nil and ns.PlaceWaypoint(stop[1], stop[2], stop[3], stop[4], stop[5], stop[6])
    end
    EndRoute()
    route = { title = title, stops = stops, at = 1, arrive = arrive, again = again }
    watch:RegisterEvent("USER_WAYPOINT_UPDATED")
    watch:RegisterEvent("NAVIGATION_DESTINATION_REACHED")
    if arrive then ticker = C_Timer.NewTicker(ROUTE_TICK, OnRouteTick) end
    return PlaceStop()
end

function ns.WaypointRoute()
    if ns.JourneyStep then
        local title, at, n, nextTitle = ns.JourneyStep()
        if title then return title, at, n, nextTitle end
    end
    if not route then return end
    local nextStop = route.stops[route.at + 1] or route.again and route.stops[1]
    return route.title, route.at, #route.stops, nextStop and nextStop[1]
end
