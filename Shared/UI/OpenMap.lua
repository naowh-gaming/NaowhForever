-- OpenMap.lua: map pins on OpenMap's seamless world map: the zones beside the map underneath, and where their spots go on it.
local ns = _G.NaowhForever

local CAPITALS = ns.TownCapitals

local API_MAJOR = 1
local CURSOR_VERSION = 3
local WORLD_MAP = 947
local NEAR = 0.5
local RETAIN_MARGIN = 1.10
local PAN_CHECK_DELAY = 0.15
local DEFER_AFTER_MS, PLACE_PER_FRAME_MS, PINS_PER_FRAME = 8, 2, 64
local EMPTY = {}
local SAME_MAPS = ns.Shared.SameMaps or EMPTY

local OpenMap = {}
ns.Shared.OpenMap = OpenMap
OpenMap.OPTION = "townMinimapCull"

local alone = {}
local beside = {}
local withCapitals = {}
local continentViews = {}
local visibleZones, includedZones = {}, {}
local zonesIn = {}
local rects = {}
local pinProviders = {}
local pinStates = {}
local worldMap, watchedAPI, shownMaps
local pendingHost, pendingPan, panCheckQueued, batchMaps
local projectionAPI
local worldArtWidth, worldArtHeight
local pendingPins = {}
local firstPending, lastPending = 1, 0
local pinTimer, pinWaiter
local mapFilters = setmetatable({}, { __mode = "k" })

local function Stitched()
    local api = OpenMapAPI
    if api and api.major == API_MAJOR and api.IsStitched() then return api end
end

local function Rect(api, mapID)
    local rect = rects[mapID]
    if rect ~= nil then return rect end
    rect = false
    local left, top = api.WorldFromMap(mapID, 0, 0)
    if left then
        local right, bottom = api.WorldFromMap(mapID, 1, 1)
        if right and bottom and top and right ~= left and bottom ~= top then
            rect = { left = left, top = top, right = right, bottom = bottom }
        end
    end
    rects[mapID] = rect
    return rect
end

local function Zones(parent)
    local list = zonesIn[parent]
    if list then return list end
    list = {}
    for _, info in ipairs(C_Map.GetMapChildrenInfo(parent, Enum.UIMapType.Zone) or EMPTY) do list[#list + 1] = info.mapID end
    zonesIn[parent] = list
    return list
end

local function Overlaps(own, rect, w, h)
    return rect and rect.left < own.right + w and rect.right > own.left - w
        and rect.top < own.bottom + h and rect.bottom > own.top - h
end

local function Neighbours(api, host)
    local info = C_Map.GetMapInfo(host)
    local own = info and info.mapType == Enum.UIMapType.Zone and Rect(api, host)
    if not own then return false end
    local list = { host }
    local w, h = (own.right - own.left) * NEAR, (own.bottom - own.top) * NEAR
    for _, zone in ipairs(Zones(info.parentMapID)) do
        local rect = zone ~= host and not CAPITALS[zone] and Rect(api, zone)
        if Overlaps(own, rect, w, h) then list[#list + 1] = zone end
    end
    return list
end

local function WithCapitals(api, host, zones)
    local list = withCapitals[host]
    if list then return list end
    list = {}
    local included = {}
    for _, zone in ipairs(zones) do
        local mapID = SAME_MAPS[zone] or zone
        if not included[mapID] then
            list[#list + 1] = zone
            included[mapID] = true
        end
    end
    local own = Rect(api, host)
    local w, h = (own.right - own.left) * NEAR, (own.bottom - own.top) * NEAR
    for capital in pairs(CAPITALS) do
        if not included[capital] and Overlaps(own, Rect(api, capital), w, h) then
            list[#list + 1] = capital
        end
    end
    withCapitals[host] = list
    return list
end

local function Beside(api, host)
    local list = beside[host]
    if list == nil then
        list = Neighbours(api, host)
        beside[host] = list
    end
    return list
end

local function PositiveSize(value)
    return not (issecretvalue and issecretvalue(value)) and type(value) == "number" and value > 0 and value < math.huge
end

local function WorldArtSize()
    if not worldArtWidth and C_Map.GetMapArtLayers then
        local layers = C_Map.GetMapArtLayers(WORLD_MAP)
        local layer = layers and layers[1]
        if layer and PositiveSize(layer.layerWidth) and PositiveSize(layer.layerHeight) then
            worldArtWidth, worldArtHeight = layer.layerWidth, layer.layerHeight
        end
    end
    return worldArtWidth, worldArtHeight
end

local function ViewBounds(api, map, hostRect)
    local scroll = map.ScrollContainer
    if not (api.GetView and scroll) then return end
    local u, v, zoom = api.GetView()
    if not u or not v or (issecretvalue and (issecretvalue(u) or issecretvalue(v))) then return end
    local width, height = scroll:GetWidth(), scroll:GetHeight()
    if not (PositiveSize(width) and PositiveSize(height)) then return end
    if PositiveSize(zoom) then
        local artWidth, artHeight = WorldArtSize()
        if artWidth then
            local fit = math.min(width / artWidth, height / artHeight)
            return u, v, width / (2 * fit * zoom * artWidth), height / (2 * fit * zoom * artHeight)
        end
    end
    local canvas = map.GetCanvas and map:GetCanvas()
    if not canvas then return end
    local scale = scroll:GetEffectiveScale() / canvas:GetEffectiveScale()
    local w = width * scale / canvas:GetWidth()
    local h = height * scale / canvas:GetHeight()
    if not (PositiveSize(w) and PositiveSize(h)) then return end
    return u, v, w * (hostRect.right - hostRect.left) / 2, h * (hostRect.bottom - hostRect.top) / 2
end

local function ContinentZones(api, map, host)
    local info = C_Map.GetMapInfo(host)
    if not info or info.mapType ~= Enum.UIMapType.Continent then return end
    local continent = Rect(api, host)
    if not continent then return end
    local ok, u, v, w, h = pcall(ViewBounds, api, map, continent)
    if not ok or not u then return end

    local selection = continentViews[host]
    if selection and selection.u == u and selection.v == v and selection.w == w and selection.h == h then
        return selection.maps
    end
    local retained = selection and selection.zones or EMPTY
    local keepW, keepH = w * RETAIN_MARGIN, h * RETAIN_MARGIN
    wipe(visibleZones)
    wipe(includedZones)
    visibleZones[1] = host
    for _, zone in ipairs(Zones(host)) do
        local mapID = SAME_MAPS[zone] or zone
        local rect = not includedZones[mapID] and Rect(api, zone)
        local edgeW, edgeH = w, h
        if retained[mapID] == zone then edgeW, edgeH = keepW, keepH end
        if rect and rect.left < u + edgeW and rect.right > u - edgeW
            and rect.top < v + edgeH and rect.bottom > v - edgeH then
            visibleZones[#visibleZones + 1] = zone
            includedZones[mapID] = zone
        end
    end
    local previous = selection and selection.maps
    if selection then selection.u, selection.v, selection.w, selection.h = u, v, w, h end
    if previous and #previous == #visibleZones then
        local i = 1
        while previous[i] and previous[i] == visibleZones[i] do i = i + 1 end
        if i > #previous then return previous end
    end
    local list = { unpack(visibleZones) }
    if not selection then
        selection = { zones = {} }
        continentViews[host] = selection
    end
    wipe(selection.zones)
    for mapID, zone in pairs(includedZones) do selection.zones[mapID] = zone end
    selection.maps = list
    selection.u, selection.v, selection.w, selection.h = u, v, w, h
    return list
end

function OpenMap.On()
    return Stitched() ~= nil
end

function OpenMap.Loaded()
    return C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("OpenMap")
end

function OpenMap.OptimizePins()
    local settings = ns.QoLSettings
    return settings and settings.Get(OpenMap.OPTION) and OpenMap.Loaded()
end

function OpenMap.Maps(map, optimizePins)
    local host = map:GetMapID()
    if not host then return EMPTY end
    if optimizePins == nil and map == worldMap and batchMaps and batchMaps[1] == host then return batchMaps end
    local api = Stitched()
    if api and optimizePins == nil then optimizePins = OpenMap.OptimizePins() end
    local list = api and Beside(api, host)
    if list then return optimizePins and WithCapitals(api, host, list) or list end
    if api and optimizePins then
        list = ContinentZones(api, map, host)
        if list then return list end
    end
    list = alone[host]
    if not list then
        list = { host }
        alone[host] = list
    end
    return list
end

local function PinMapFilter(map, maps)
    if not (OpenMap.OptimizePins() and Stitched()) then return end
    local host = map:GetMapID()
    local info = host and C_Map.GetMapInfo(host)
    if not info or (info.mapType ~= Enum.UIMapType.Zone and info.mapType ~= Enum.UIMapType.Continent) then return end
    if maps == alone[host] then return end
    local filter = mapFilters[maps]
    if not filter then
        filter = {}
        for _, mapID in ipairs(maps) do
            filter[mapID] = true
            filter[SAME_MAPS[mapID] or mapID] = true
        end
        mapFilters[maps] = filter
    end
    return filter
end

function OpenMap.ForgetPins(provider)
    pinStates[provider] = nil
end

local function ReadPinMaps(map, entering)
    if entering then return entering end
    local maps = OpenMap.Maps(map)
    if watchedAPI and shownMaps ~= maps then shownMaps = nil end
    return maps
end

local function TrackPinMaps(provider, map, maps, entering)
    if entering then
        local state = pinStates[provider]
        if state then
            state.started = debugprofilestop and debugprofilestop()
            state.view = nil
        end
        return true
    elseif OpenMap.OptimizePins() and map.RemovePin and map:IsShown() and Stitched() then
        pinStates[provider] = {
            maps = maps, zones = {}, zoneEpoch = {}, revision = 0, keys = provider.OpenMapPinKey and {} or nil,
            started = debugprofilestop and debugprofilestop(),
        }
    end
    return pinStates[provider] ~= nil
end

function OpenMap.PinMaps(provider, entering)
    local map = provider:GetMap()
    local maps = ReadPinMaps(map, entering)
    return maps, TrackPinMaps(provider, map, maps, entering)
end

function OpenMap.FilteredPinMaps(provider, entering)
    local map = provider:GetMap()
    local maps = ReadPinMaps(map, entering)
    local filter = PinMapFilter(map, maps)
    if filter then
        TrackPinMaps(provider, map, maps, entering)
    else
        OpenMap.ForgetPins(provider)
    end
    return filter
end

function OpenMap.AcquirePin(provider, map, mapID, template, ...)
    local state = pinStates[provider]
    local key = state and state.keys and provider:OpenMapPinKey(mapID, ...)
    local pin = key and state.updating and state.updating[key]
    if pin then
        state.updating[key] = nil
        provider:UpdateOpenMapPin(pin, ...)
    else
        pin = map:AcquirePin(template, ...)
    end
    if state and pin then
        local zone = SAME_MAPS[mapID] or mapID
        local pins = state.zones[zone]
        if not pins then
            pins = {}
            state.zones[zone] = pins
        end
        pins[#pins + 1] = pin
        if key then state.keys[pin] = key end
    end
    return pin
end

function OpenMap.UpdatePinData(provider)
    if InCombatLockdown and InCombatLockdown() then return false end
    if pendingHost then return true end
    local state = pinStates[provider]
    local map = provider:GetMap()
    if not (state and state.keys and map and map:IsShown() and OpenMap.OptimizePins()
        and not state.updating and OpenMap.Maps(map) == state.maps) then return false end
    local previous = {}
    for pin, key in pairs(state.keys) do previous[key] = pin end
    state.revision = state.revision + 1
    wipe(state.zones)
    state.updating = previous
    local ok, err = pcall(provider.RefreshAllData, provider, nil, state.maps)
    state.updating = nil
    if not ok then
        provider:RemoveAllData()
        error(err, 0)
    end
    for _, pin in pairs(previous) do
        state.keys[pin] = nil
        map:RemovePin(pin)
    end
    return true
end

function OpenMap.PinSourceMap(provider, mapID)
    if InCombatLockdown and InCombatLockdown() then return end
    if pendingHost then return nil, true end
    local state = pinStates[provider]
    local map = provider:GetMap()
    if not (state and map:IsShown() and state.maps[1] == map:GetMapID() and OpenMap.OptimizePins()) then return end
    local canonical = SAME_MAPS[mapID] or mapID
    for _, shown in ipairs(state.maps) do
        if (SAME_MAPS[shown] or shown) == canonical then return shown, true end
    end
    return nil, true
end

function OpenMap.ReleaseTrackedPin(provider, map, mapID, pin)
    local state = pinStates[provider]
    local zone = SAME_MAPS[mapID] or mapID
    local pins = state and state.zones[zone] or EMPTY
    for i, current in ipairs(pins) do
        if current == pin then
            table.remove(pins, i)
            if state.keys then state.keys[pin] = nil end
            map:RemovePin(pin)
            return true
        end
    end
end

local function PinView(state, map)
    if state.view ~= nil then return state.view end
    state.view = false
    local api = Stitched()
    local rect = api and Rect(api, state.maps[1])
    if not rect then return false end
    local ok, u, v, w, h = pcall(ViewBounds, api, map, rect)
    if ok and u then
        local width, height = rect.right - rect.left, rect.bottom - rect.top
        state.view = { left = (u - w - rect.left) / width, right = (u + w - rect.left) / width,
            top = (v - h - rect.top) / height, bottom = (v + h - rect.top) / height }
    end
    return state.view
end

local function PinZoneSelected(state, mapID)
    local zone = SAME_MAPS[mapID] or mapID
    for _, id in ipairs(state.maps) do
        if (SAME_MAPS[id] or id) == zone then return true end
    end
end

local function ClearPendingPins()
    wipe(pendingPins)
    firstPending, lastPending, pinTimer = 1, 0, nil
    if pinWaiter then pinWaiter:UnregisterEvent("PLAYER_REGEN_ENABLED") end
end

local SchedulePins
local function PlacePendingPins()
    if not (worldMap:IsShown() and OpenMap.OptimizePins() and Stitched()) then
        ClearPendingPins()
        return
    end
    if InCombatLockdown and InCombatLockdown() then
        if not pinWaiter then
            pinWaiter = CreateFrame("Frame")
            pinWaiter:SetScript("OnEvent", function(self)
                self:UnregisterEvent("PLAYER_REGEN_ENABLED")
                SchedulePins()
            end)
        end
        pinWaiter:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    local start = debugprofilestop()
    local host = worldMap:GetMapID()
    for _ = 1, PINS_PER_FRAME do
        local pin = pendingPins[firstPending]
        if not pin then break end
        pendingPins[firstPending] = nil
        firstPending = firstPending + 1
        local state = pinStates[pin.provider]
        if state == pin.state and state.revision == pin.revision and state.zoneEpoch[pin.zone] == pin.epoch
            and state.maps[1] == host and PinZoneSelected(state, pin.mapID) then
            OpenMap.AcquirePin(pin.provider, worldMap, pin.mapID, pin.template, unpack(pin.args, 1, pin.count))
        end
        if debugprofilestop() - start >= PLACE_PER_FRAME_MS then break end
    end
    if firstPending <= lastPending then SchedulePins() else ClearPendingPins() end
end

SchedulePins = function()
    if pinTimer then return end
    local ticket = {}
    pinTimer = ticket
    C_Timer.After(0, function()
        if pinTimer ~= ticket then return end
        pinTimer = nil
        PlacePendingPins()
    end)
end

function OpenMap.PlacePin(provider, map, mapID, x, y, template, ...)
    local state = pinStates[provider]
    if state and state.started and not state.updating and C_Timer and C_Timer.After
        and not (InCombatLockdown and InCombatLockdown()) and debugprofilestop() - state.started >= DEFER_AFTER_MS then
        local view = PinView(state, map)
        if view and (x < view.left or x > view.right or y < view.top or y > view.bottom) then
            local args = { ... }
            local zone = SAME_MAPS[mapID] or mapID
            if provider.CopyOpenMapPinData then args[1] = provider:CopyOpenMapPinData(args[1]) end
            lastPending = lastPending + 1
            pendingPins[lastPending] = { provider = provider, state = state, mapID = mapID,
                revision = state.revision, zone = zone, epoch = state.zoneEpoch[zone],
                template = template, args = args, count = select("#", ...) }
            SchedulePins()
            return
        end
    end
    return OpenMap.AcquirePin(provider, map, mapID, template, ...)
end

local function Redraw(entry)
    if entry.redraw then entry.redraw() else entry.provider:RefreshAllData() end
end

local function RedrawProviders()
    for _, entry in ipairs(pinProviders) do
        if entry.enabled() then Redraw(entry) end
    end
end

local function RedrawPins()
    local prior = batchMaps
    local maps = OpenMap.OptimizePins() and OpenMap.Maps(worldMap, true)
    batchMaps = maps or nil
    local ok, err = pcall(RedrawProviders)
    batchMaps = prior
    if not ok then error(err, 0) end
    if maps then shownMaps = maps end
end

local function MapsByZone(maps)
    local byZone = {}
    for _, mapID in ipairs(maps) do byZone[SAME_MAPS[mapID] or mapID] = mapID end
    return byZone
end

local function ZoneChanges(previousMaps, maps, visible)
    local leaving = MapsByZone(previousMaps)
    local entering = {}
    for _, mapID in ipairs(maps) do
        if leaving[SAME_MAPS[mapID] or mapID] ~= mapID then entering[#entering + 1] = mapID end
    end
    for zone, mapID in pairs(leaving) do
        if visible[zone] == mapID then leaving[zone] = nil end
    end
    return { entering = entering, leaving = leaving }
end

local function UpdateZones(entry, maps, visible, canUpdate, changesByPrevious)
    local provider = entry.provider
    local state = pinStates[provider]
    if not (canUpdate and state and state.maps[1] == maps[1]) then return Redraw(entry) end
    if state.maps == maps then return end

    local changes = changesByPrevious[state.maps]
    if not changes then
        changes = ZoneChanges(state.maps, maps, visible)
        changesByPrevious[state.maps] = changes
    end
    for zone, mapID in pairs(changes.leaving) do
        state.zoneEpoch[zone] = (state.zoneEpoch[zone] or 0) + 1
        if provider.RemoveOpenMapZone then provider:RemoveOpenMapZone(mapID) end
        for _, pin in ipairs(state.zones[zone] or EMPTY) do
            if state.keys then state.keys[pin] = nil end
            worldMap:RemovePin(pin)
        end
        state.zones[zone] = nil
    end
    state.maps = maps
    if #changes.entering > 0 then
        provider:RefreshAllData(nil, changes.entering)
    elseif provider.OpenMapPinsRemoved then
        provider:OpenMapPinsRemoved()
    end
end

local function ViewChanged()
    if pendingHost or not (watchedAPI and worldMap:IsShown() and OpenMap.OptimizePins()) then return end
    local maps = OpenMap.Maps(worldMap, true)
    if maps == shownMaps then return end
    local visible = MapsByZone(maps)
    local canUpdate = Stitched() and not (InCombatLockdown and InCombatLockdown())
    local changesByPrevious = {}
    for _, entry in ipairs(pinProviders) do
        if entry.enabled() then UpdateZones(entry, maps, visible, canUpdate, changesByPrevious) end
    end
    shownMaps = maps
end

local function OpenMapViewChanged()
    pendingPan = nil
    ViewChanged()
end

local function FinishPanCheck()
    panCheckQueued = nil
    if pendingPan then OpenMapViewChanged() end
end

local function CheckAfterPan()
    if not watchedAPI or pendingHost or pendingPan or not (C_Timer and C_Timer.After and Stitched()) then return end
    pendingPan = true
    if panCheckQueued then return end
    panCheckQueued = true
    C_Timer.After(PAN_CHECK_DELAY, FinishPanCheck)
end

local function FlushHostChange()
    if not pendingHost then return end
    pendingHost = nil
    if watchedAPI and worldMap:IsShown() and OpenMap.OptimizePins() then RedrawPins() end
end

local function StopWatching()
    if watchedAPI then watchedAPI.UnregisterAllCallbacks(OpenMap) end
    watchedAPI, shownMaps = nil, nil
    pendingHost, pendingPan, batchMaps = nil, nil, nil
    ClearPendingPins()
    wipe(pinStates)
    wipe(continentViews)
end

local function WatchView()
    if watchedAPI or not (worldMap and worldMap:IsShown() and OpenMap.OptimizePins()) then return end
    local api = OpenMapAPI
    if not (api and api.major == API_MAJOR and api.RegisterCallback and api.UnregisterAllCallbacks) then return end
    if projectionAPI ~= api then
        wipe(rects)
        wipe(withCapitals)
        wipe(beside)
        projectionAPI = api
    end
    watchedAPI = api
    api.RegisterCallback(OpenMap, "OpenMap_ViewChanged", OpenMapViewChanged)
    api.RegisterCallback(OpenMap, "OpenMap_StitchedChanged", ViewChanged)
    return true
end

local function OnShow()
    if not WatchView() then return end
    if C_Timer and C_Timer.After then C_Timer.After(0, ViewChanged) else ViewChanged() end
end

local function SyncViewWatch()
    if OpenMap.OptimizePins() then
        WatchView()
        return
    end
    StopWatching()
    local settings = ns.QoLSettings
    if settings.Get(OpenMap.OPTION) then
        settings.Set(OpenMap.OPTION, false)
        return true
    end
end

local function OptimizationChanged(key)
    if key ~= OpenMap.OPTION then return end
    pendingHost = nil
    if not SyncViewWatch() and worldMap and worldMap:IsShown() then RedrawPins() end
end

function OpenMap.BindPinSettings(settings)
    settings.OnChange(OptimizationChanged)
    if ns.OnApply then ns.OnApply(SyncViewWatch) end
end

function OpenMap.AddPinProvider(map, provider, enabled, redraw)
    if not worldMap then
        worldMap = map
        local originalPan = provider.OnCanvasPanChanged
        function provider:OnCanvasPanChanged(...)
            if originalPan then originalPan(self, ...) end
            CheckAfterPan()
        end
        if map.HookScript then
            map:HookScript("OnShow", OnShow)
            map:HookScript("OnHide", StopWatching)
        end
    end
    local originalChanged = provider.OnMapChanged
    function provider:OnMapChanged()
        if watchedAPI and map:IsShown() and OpenMap.OptimizePins() and Stitched()
            and C_Timer and C_Timer.After and not (InCombatLockdown and InCombatLockdown()) then
            if not pendingHost then
                pendingHost = true
                C_Timer.After(0, FlushHostChange)
            end
        elseif originalChanged then
            originalChanged(self)
        else
            self:RefreshAllData()
        end
    end
    pinProviders[#pinProviders + 1] = { provider = provider, enabled = enabled, redraw = redraw }
    map:AddDataProvider(provider)
    if map:IsShown() then WatchView() end
end

function OpenMap.Spot(map, mapID, x, y)
    local host = map:GetMapID()
    if mapID == host then return x, y end
    local api = Stitched()
    if not api then return nil end
    local px, py
    if watchedAPI == api then
        local origin, destination = Rect(api, mapID), Rect(api, host)
        if origin and destination then
            local u = origin.left + x * (origin.right - origin.left)
            local v = origin.top + y * (origin.bottom - origin.top)
            px = (u - destination.left) / (destination.right - destination.left)
            py = (v - destination.top) / (destination.bottom - destination.top)
        end
    end
    if not px then
        local u, v = api.WorldFromMap(mapID, x, y)
        if not u then return nil end
        px, py = api.MapFromWorld(host, u, v)
    end
    local near = Beside(api, host) and NEAR or 0
    if not px or px < -near or px > 1 + near or py < -near or py > 1 + near then return nil end
    return px, py
end

function OpenMap.MapAtCursor()
    local api = Stitched()
    if not (api and api.version >= CURSOR_VERSION) then return nil end
    local u, v = api.CursorPosition()
    return u and api.MapAt(u, v)
end
