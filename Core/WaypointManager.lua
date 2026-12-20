-- WaypointManager.lua: edit a trip separately from the route being followed.
local ns = _G.NaowhForever
local N = ns.Navigation
local Parts = ns.Shared.Parts
local PAGE, NONE = "QoL/Interface", {}
local PIN = "NaowhForeverRoutePreviewPinTemplate"
local TITLES = { trip = "Current list", recent = "Recently visited", favorites = "Favorites", routes = "Saved routes",
    copied = "Copied locations", preview = "Review imported waypoints" }
local mode = "trip"
local panel, editor, draft, duplicates, mapPins, mapStops, submit
local TEXT_FORMAT = "%d. %s"
local TEXT_EDIT = ns.L("Enter one /way per line. Use #mapID or a zone before the coordinates.")

local function List()
    if mode == "trip" then return N.Current().stops end
    if mode == "copied" then return N.Current().copied or NONE end
    if mode == "recent" then return N.Current().recent end
    if mode == "favorites" then return N.Library().stops end
    if mode == "routes" then return N.Library().routes end
    return draft or NONE
end

function N.Refresh()
    if panel then panel:Update() end
end

local function Select(key)
    mode = key
    panel:Present()
end

local function Submit()
    if InCombatLockdown() then return end
    local ok, why = submit(strtrim(editor.box:GetText()))
    if not ok then
        editor.problem:SetText(why or ns.L("Check your entry."))
        return
    end
    editor:Hide()
    N.Refresh()
end

local function Edit(title, value, accept)
    if InCombatLockdown() then return end
    if not editor then
        editor = Parts.Window(520, 330, "waypointEditor", nil, true)
        editor:SetFrameStrata("DIALOG")
        Parts.TitleBar(editor, "Waypoint Manager", "Edit or copy your route", PAGE)
        editor.prompt = ns.Font(editor, 13)
        editor.prompt:SetPoint("TOPLEFT", 16, -56)
        editor.prompt:SetPoint("RIGHT", -16, 0)
        editor.prompt:SetJustifyH("LEFT")
        local scroll = ns.UI.SlimScroll(editor)
        scroll:SetPoint("TOPLEFT", 16, -88)
        scroll:SetPoint("BOTTOMRIGHT", -32, 78)
        ns.Solid(scroll, "BACKGROUND", ns.THEME.bg, 1):SetAllPoints()
        local box = CreateFrame("EditBox", nil, scroll)
        box:SetWidth(464)
        box:SetMultiLine(true)
        box:SetAutoFocus(false)
        box:SetFontObject("GameFontHighlight")
        box:SetTextInsets(6, 6, 6, 6)
        box:SetScript("OnEscapePressed", function() editor:Hide() end)
        box:SetScript("OnCursorChanged", function(_, _, y, _, h)
            local top, height = scroll:GetVerticalScroll(), scroll:GetHeight()
            if -y < top then scroll:SetVerticalScroll(-y)
            elseif -y + h > top + height then scroll:SetVerticalScroll(-y + h - height) end
        end)
        scroll:SetScrollChild(box)
        scroll:EnableMouse(true)
        scroll:SetScript("OnMouseDown", function() box:SetFocus() end)
        editor.box = box
        editor.problem = ns.Font(editor, 12, nil, ns.THEME.accent)
        editor.problem:SetPoint("BOTTOMLEFT", 16, 50)
        editor.problem:SetPoint("RIGHT", -16, 0)
        editor.confirm = ns.Button(editor, "Apply", 110, 26, Submit)
        editor.confirm:SetPoint("BOTTOMRIGHT", -16, 14)
        ns.Button(editor, "Close", 100, 26, function() editor:Hide() end):SetPoint("BOTTOMLEFT", 16, 14)
        editor:HookScript("OnHide", function() box:ClearFocus(); submit = nil end)
    end
    submit = accept
    editor.confirm:SetShown(accept ~= nil)
    editor.prompt:SetText(title)
    editor.problem:SetText("")
    editor:SetScale(ns.UIScale())
    editor:Show()
    editor:Raise()
    editor.box:SetText(value)
    editor.box:SetFocus()
    editor.box:HighlightText()
end

local function Import(text)
    local list, why, count = N.Parse(text)
    if not list then return false, why end
    draft, duplicates = list, count
    Select("preview")
    return true
end

function N.Paste()
    Edit(TEXT_EDIT, "", Import)
end

local function Export()
    local list = mode == "preview" and draft or N.Visible()
    if #list == 0 then return ns.Print(ns.L("Add a waypoint first.")) end
    Edit(ns.L("Copy these lines and paste them into another Waypoint Manager."), N.Export(list))
end

local function PreviewMap(stop)
    if InCombatLockdown() then return end
    if not mapPins then
        mapPins = CreateFromMixins(MapCanvasDataProviderMixin)
        function mapPins:RemoveAllData()
            self:GetMap():RemoveAllPinsByTemplate(PIN)
        end
        function mapPins:RefreshAllData()
            self:RemoveAllData()
            local map = self:GetMap()
            for i, entry in ipairs(mapStops or NONE) do
                local x, y = ns.ProjectWaypoint(map, entry[2], entry[3] / 100, entry[4] / 100)
                if x and y then
                    local pin = map:AcquirePin(PIN)
                    if not pin.number then
                        pin.number = ns.Font(pin, 12, "OUTLINE")
                        pin.number:SetPoint("CENTER")
                    end
                    pin.number:SetText(i)
                    pin:SetPosition(x, y)
                end
            end
        end
        WorldMapFrame:AddDataProvider(mapPins)
        WorldMapFrame:HookScript("OnHide", function()
            if not mapStops then return end
            mapStops = nil
            mapPins:RemoveAllData()
            if not InCombatLockdown() then panel:Present() end
        end)
    end
    local list = List()
    stop = stop or list[1]
    if not stop then return end
    if ns.Shared.Places.ShowMap(stop[2]) then
        mapStops = list
        panel:Hide()
        mapPins:RefreshAllData()
    end
end

local function Add(stop)
    local ok, why = N.Add(stop)
    if not ok then return ns.Print(why) end
    Select("trip")
end

local function Save()
    Edit(ns.L("Name this route"), N.Current().title or "", function(name)
        local ok, why = N.Save(name)
        if ok then Select("routes") end
        return ok, why
    end)
end

local function LoadRoute(route)
    local ok, why = N.Set(route.stops)
    if not ok then return ns.Print(why) end
    local current = N.Current()
    current.loop, current.title = route.loop, route.name
    Select("trip")
end

local function Navigate(stop)
    if N.Go({ stop }, true) then panel:Hide() end
end

local function Remove(entry)
    N.CancelSearch()
    local list = List()
    for i, row in ipairs(list) do
        if row == entry then table.remove(list, i); break end
    end
    N.Refresh()
end

local function Move(stop, offset)
    N.CancelSearch()
    local list = List()
    for i, row in ipairs(list) do
        if row == stop and list[i + offset] then
            list[i], list[i + offset] = list[i + offset], row
            break
        end
    end
    N.Refresh()
end

local function Options(stop, link)
    ns.DropdownMenu(link, function(root)
        if mode ~= "trip" then root:CreateButton(ns.L("Add to current list"), function() Add(stop) end) end
        root:CreateButton(ns.L("Copy waypoint"), function() N.Share(stop) end)
        if mode ~= "favorites" then
            root:CreateButton(ns.L("Save favorite"), function()
                local ok, why = N.Add(stop, true)
                ns.Print(ok and ns.L("Waypoint saved.") or why)
            end)
        end
        if mode == "trip" or mode == "preview" then
            root:CreateButton(ns.L("Move up"), function() Move(stop, -1) end)
            root:CreateButton(ns.L("Move down"), function() Move(stop, 1) end)
            root:CreateButton(ns.L("Edit waypoint"), function()
                Edit(TEXT_EDIT, N.Line(stop), function(text)
                    local list, why = N.Parse(text)
                    if not list or #list ~= 1 then return false, why end
                    N.CancelSearch()
                    for i = 1, 4 do stop[i] = list[1][i] end
                    return true
                end)
            end)
            root:CreateCheckbox(ns.L("Skip this waypoint"), function() return stop.hidden end,
                function() N.CancelSearch(); stop.hidden = not stop.hidden; N.Refresh() end)
        end
        if mode ~= "recent" then
            root:CreateButton(ns.L("Set category"), function()
                Edit(ns.L("Category name"), stop.category or "", function(text)
                    if #text > 40 or text:find("[|%c]") then return false end
                    stop.category = text ~= "" and text or nil
                    return true
                end)
            end)
        end
        root:CreateButton(ns.L("Remove"), function() Remove(stop) end)
    end)
end

local function Library(button)
    ns.DropdownMenu(button, function(root)
        for _, key in ipairs({ "trip", "favorites", "routes", "recent", "copied" }) do
            root:CreateRadio(ns.L(TITLES[key]), function() return mode == key end, function() Select(key) end)
        end
        root:CreateCheckbox(ns.L("Receive party routes this session"), function() return N.listening end,
            function() N.Listen(not N.listening); N.Refresh() end)
        root:CreateCheckbox(ns.L("Account-wide favorites and routes"), function() return N.account end, function()
            N.account = not N.account
            N.Current().account = N.account
            N.Refresh()
        end)
    end)
end

local function Accept()
    local ok, why = N.Set(draft)
    if not ok then return ns.Print(why) end
    local current = N.Current()
    current.title, current.loop, draft = nil, nil, nil
    Select("trip")
end

local function Run()
    local current = N.Current()
    if N.Go(N.Visible(), true, current.loop, current.title) then panel:Hide() end
end

local function Actions(button)
    ns.DropdownMenu(button, function(root)
        root:CreateButton(ns.L("Add current location"), function() Add(N.Here()) end)
        root:CreateButton(ns.L("Save route"), Save)
        root:CreateButton(ns.L("Send current list to party"), function() N.Offer() end)
        root:CreateButton(ns.L("Closest waypoint"), function() N.Search("closest") end)
        root:CreateButton(ns.L("Fastest waypoint"), function() N.Search("fastest") end)
        root:CreateButton(ns.L("Optimize route"), function() N.Search("optimize", N.Refresh) end)
        root:CreateButton(ns.L("Reverse route"), function()
            N.CancelSearch()
            local list = N.Current().stops
            for i = 1, math.floor(#list / 2) do list[i], list[#list + 1 - i] = list[#list + 1 - i], list[i] end
            Select("trip")
        end)
        root:CreateCheckbox(ns.L("Repeat route"), function() return N.Current().loop end, function()
            local current = N.Current()
            current.loop = not current.loop
            N.Refresh()
        end)
        root:CreateButton(ns.L("Pause"), N.Pause)
        root:CreateButton(ns.L("Resume"), N.Resume)
        root:CreateButton(ns.L("Previous destination"), N.Back)
        root:CreateButton(ns.L("Clear current list"), function()
            N.CancelSearch()
            local current = N.Current()
            current.stops, current.title, current.loop = {}, nil, nil
            Select("trip")
        end)
    end)
end

local function Draw(view)
    view:Clear()
    local list = List()
    if N.offer and mode ~= "preview" then
        view:SectionLink(ns.L("Party route from %s"):format(N.offer.sender), "Review", function()
            if not N.offer then return end
            local offer = N.offer
            N.offer = nil
            N.Open(offer.stops, offer.count)
        end, nil, "Dismiss", function() N.offer = nil; N.Refresh() end)
    end
    local title = ns.L(TITLES[mode])
    if mode == "trip" then
        local current = N.Current()
        if current.title then title = current.title end
        if current.loop then title = title .. " - " .. ns.L("Repeat route") end
        view:SectionLink(title, "Start route", Run, nil, "Save route", Save)
    elseif mode == "preview" then
        view:SectionLink(title, "Replace current list", Accept, nil, "Cancel", function() Select("trip") end)
        view:Note(ns.L("%d stops. %d duplicates omitted. Review before replacing your list."):format(#list, duplicates or 0))
    else
        if mode == "favorites" or mode == "routes" then title = title .. " - " .. ns.L(N.account and "Account" or "Character") end
        view:Section(title, #list)
    end
    if #list == 0 then view:Note("Add your location or paste /way coordinates to build a route.") end
    for i, entry in ipairs(list) do
        if mode == "routes" then
            view:SectionLink(entry.name .. " (" .. #entry.stops .. ")", "Load", LoadRoute, entry, "Remove", Remove)
        else
            local info = C_Map.GetMapInfo(entry[2])
            local name = TEXT_FORMAT:format(i, entry[1])
            if entry.category then name = name .. " / " .. entry.category end
            if entry.hidden then name = name .. " - " .. ns.L("Skipped") end
            view:Add("section", name, nil, nil, nil, "Go", Navigate, entry, nil, nil, "Map", PreviewMap, "Options", Options)
            view:Note(("%s  %.2f, %.2f  (#%d)"):format(info and info.name or "?", entry[3], entry[4], entry[2]))
        end
    end
    view:Fit(NONE)
end

function N.Open(list, count)
    if InCombatLockdown() then return end
    if not panel then
        panel = ns.Shared.View.Report("waypointManager", "Waypoint Manager", "Review, order and save your stops.", PAGE,
            Draw, { { "Library", Library }, { "Paste", N.Paste }, { "Export", Export }, { "Current list", Actions, 112 } },
            nil, { width = 660, height = 510 })
    end
    N.account = N.Current().account == true
    draft, duplicates = list, count
    Select(list and "preview" or "trip")
end
