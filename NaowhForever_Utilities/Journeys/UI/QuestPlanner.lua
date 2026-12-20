-- QuestPlanner.lua: pick quests, compare stops, change their order and start a Journey.
local ns = _G.NaowhForever
local Jy = ns.Journeys
local Guide, Plan = Jy.Guide, Jy.QuestPlan
local Log = C_QuestLog
local NONE = {}
local PAGE = "Journeys/Settings"
local WIDTH, HEIGHT, BUTTON, MINUTE = 690, 540, 112, 60
local TEXT_TITLE = "Plan My Quests"
local TEXT_SUBTITLE = "Choose your stops and compare travel times."
local TEXT_MODES = { "Tracked quests", "Current quest", "Current zone", "Ready turn-ins", "Selected quests" }
local TRACKED, CURRENT, ZONE, READY, SELECTED = 1, 2, 3, 4, 5
local TEXT_TIME = ns.L("%d min travel")
local TEXT_POINT = ns.L("%s  %.1f, %.1f")
local TEXT_RATE = ns.L("Estimated drop %.1f%%")
local TEXT_CHAIN = ns.L("Chain step %d of %d")
local TEXT_PREVIOUS = ns.L("Previous or required quests")
local TEXT_NEXT = ns.L("Next in chain")
local TEXT_STALE = ns.L("Your quest log changed. Review the updated stops.")
local window, draft, result, mode, busy, currentID, startAction
local DISABLED = 0.45

local function Location(spot)
    local info = C_Map.GetMapInfo(spot.map)
    return TEXT_POINT:format(info and info.name or tostring(spot.map), spot.x, spot.y)
end

local function Update(plan)
    result, busy = plan, false
    startAction.button:SetEnabled(#plan.groups > 0)
    startAction.button:SetAlpha(#plan.groups > 0 and 1 or DISABLED)
    window:Update()
end

local function Preview()
    if not Plan.Available() then return end
    busy, result = true, nil
    startAction.button:SetEnabled(false)
    startAction.button:SetAlpha(DISABLED)
    window:Update()
    if draft.targets then Jy.Goals.Resolve(draft) end
    Plan.Preview(draft, Update)
end

local function InLog()
    local ids = {}
    for i = 1, Log.GetNumQuestLogEntries() do
        local id = Log.GetQuestIDForLogIndex(i)
        if id and id > 0 and not Log.IsFailed(id) then ids[#ids + 1] = id end
    end
    return ids
end

local function Select(index)
    if not Plan.Available() then return end
    local ids = {}
    for _, id in ipairs(InLog()) do
        if index == CURRENT and id == currentID or index == TRACKED and (Log.GetQuestWatchType(id) or id == currentID)
            or index == READY and Log.IsComplete(id) or index == ZONE then
            ids[#ids + 1] = id
        end
    end
    mode, draft = index, Plan.New(ids)
    if mode == ZONE then
        local info = C_Map.GetMapInfo(ns.Shared.Places.SameMap(C_Map.GetBestMapForUnit("player")) or 0)
        while info and info.mapType > Enum.UIMapType.Zone and info.parentMapID > 0 do
            info = C_Map.GetMapInfo(info.parentMapID)
        end
        draft.zone = info and info.mapID or -1
    end
    Preview()
end

local function Modes(button)
    ns.DropdownMenu(button, function(root)
        for i, text in ipairs(TEXT_MODES) do
            root:CreateRadio(ns.L(text), function() return mode == i end, function() Select(i) end)
        end
    end)
end

local function Included(id)
    for i, chosen in ipairs(draft.ids) do if chosen == id then return i end end
end

local function Choose(button)
    if not Plan.Available() then return end
    ns.DropdownMenu(button, function(root)
        for _, id in ipairs(InLog()) do
            root:CreateCheckbox(Log.GetTitleForQuestID(id) or tostring(id), function() return Included(id) ~= nil end,
                function()
                    if InCombatLockdown() then return end
                    local i = Included(id)
                    if i then table.remove(draft.ids, i) else draft.ids[#draft.ids + 1] = id end
                    mode, draft.auto, draft.zone = SELECTED, nil, nil
                    if draft.targets then
                        -- Keep pickup steps when editing the current selection.
                        draft.targets = { unpack(draft.ids) }
                    end
                    Preview()
                end)
        end
    end)
end

local function Other(group, link)
    ns.DropdownMenu(link, function(root)
        for _, task in ipairs(group.tasks) do
            if #task.spots > 1 then
                root:CreateTitle(task.title)
                for _, spot in ipairs(task.spots) do
                    local text = spot.label .. " - " .. Location(spot)
                    if spot.chance and spot.chance > 0 then text = text .. " - " .. TEXT_RATE:format(spot.chance) end
                    root:CreateRadio(text, function() return task.spot.key == spot.key end,
                        function()
                            if InCombatLockdown() then return end
                            draft.choices[task.key] = spot.key
                            Preview()
                        end)
                end
            end
        end
    end)
end

local function Move(group, link)
    ns.DropdownMenu(link, function(root)
        for i, dest in ipairs(result.groups) do
            root:CreateButton(i .. ". " .. dest.spot.label, function()
                if busy or InCombatLockdown() then return end
                local groups = result.groups
                for j, old in ipairs(groups) do if old == group then table.remove(groups, j); break end end
                table.insert(groups, i, group)
                draft.order = {}
                for _, stop in ipairs(groups) do
                    for _, task in ipairs(stop.tasks) do
                        draft.order[#draft.order + 1] = task.key
                        draft.choices[task.key] = task.spot.key
                    end
                end
                Preview()
            end)
        end
    end)
end

local function Skip(group)
    if busy or InCombatLockdown() then return end
    for _, task in ipairs(group.tasks) do draft.skip[task.key] = true end
    Preview()
end

local function Restore(task)
    if busy or InCombatLockdown() then return end
    draft.skip[task.key] = nil
    Preview()
end

local function Links(view, label, ids)
    if not ids then return end
    local names = {}
    for _, id in ipairs(ids) do
        local name = Log.GetTitleForQuestID(id) or ("#" .. id)
        names[#names + 1] = Log.IsQuestFlaggedCompleted(id) and ns.Color("accentSoft", name) or name
    end
    view:Note(label .. " - " .. table.concat(names, ", "))
end

local ORIGIN = {
    marker = "Game waypoint", area = "Approximate search area", source = "Recorded spawn area",
    entrance = "Entrance only", giver = "Recorded pickup", reference = "Recorded location",
}

local function ReportLocation(task)
    if InCombatLockdown() then return end
    local spot = task.spot
    local zone = C_Map.GetBestMapForUnit("player")
    local report = ("Journeys quest=%d step=%s faction=%s zone=%s"):format(
        task.id, tostring(task.index), Jy.World.Faction(), tostring(zone or "?"))
    if spot then
        report = report .. (" target=%s kind=%s source=%d item=%d"):format(
            spot.key, spot.origin, spot.source or 0, task.item or 0)
    else
        report = report .. " target=unknown"
    end
    ns.ShowCopyLine(ns.L("Report Incorrect Location"), report)
end

local function Reports(_, button)
    if busy or not result or InCombatLockdown() then return end
    ns.DropdownMenu(button, function(root)
        local function Entry(task)
            local label = task.title .. " - " .. (task.spot and Location(task.spot) or ns.L("Location uncertain"))
            root:CreateButton(label, function() ReportLocation(task) end)
        end
        for _, group in ipairs(result.groups) do
            for _, task in ipairs(group.tasks) do Entry(task) end
        end
        for _, task in ipairs(result.missing) do Entry(task) end
    end)
end

local function Detail(view, task)
    local hint = ns.JourneyHints and ns.JourneyHints[task.id] or NONE
    local line = task.title
    if task.text ~= line then line = line .. " - " .. task.text end
    if task.spot and task.spot.label ~= task.text then line = line .. " - " .. task.spot.label end
    if task.spot and task.spot.chance and task.spot.chance > 0 then
        line = line .. " - " .. TEXT_RATE:format(task.spot.chance)
    end
    view:Note(line)
    local spot = task.spot
    if spot then
        local origin = task.approach and "Outdoor approach" or ORIGIN[spot.origin]
        view:Note(ns.L(origin) .. " - " .. Location(spot))
    end
    if spot and spot.source and ns.JourneyPatrols and ns.JourneyPatrols[spot.source .. "/" .. spot.map] then
        view:Note("This target patrols. Search along its route near the pin.")
    end
    if task.item and spot and spot.source and spot.chance and spot.chance > 0 and Jy.History then
        local objective = (Log.GetQuestObjectives(task.id) or NONE)[task.index]
        if objective and objective.numRequired and objective.numFulfilled and not task.waiting then
            local left = objective.numRequired - objective.numFulfilled
            view:Note(ns.L("About %d kills at this drop rate."):format(math.ceil(left * 100 / spot.chance)))
        end
        local hits, count = Jy.History.Drop(task.item, spot.source)
        if hits then view:Note(ns.L("Found on %d of %d sampled loot sources."):format(hits, count)) end
    end
    local tip = ns.Journal and ns.Journal.QuestTips and ns.Journal.QuestTips[task.id]
    if tip and not task.hand then view:Note(tip) end
    if hint.tip and not task.hand then view:Note(hint.tip) end
    if hint.step then view:Note(TEXT_CHAIN:format(hint.step, hint.total)) end
    Links(view, TEXT_PREVIOUS, hint.previous)
    Links(view, TEXT_NEXT, hint.following)
end

local function Draw(view)
    view:Clear()
    view:Section(TEXT_MODES[mode], mode ~= ZONE and #draft.ids or nil)
    if busy then
        view:Note("Comparing routes to your quest objectives...")
    elseif result then
        if #result.groups == 0 then
            view:Note("No stops here. Choose quests from your log or try another filter.")
        elseif result.seconds and not result.partial then
            view:Note(TEXT_TIME:format(math.ceil(result.seconds / MINUTE)) .. " - " .. ns.L("Excludes time spent on objectives."))
        else
            view:Note("Travel time unavailable for one or more stops.")
        end
        if draft.finish then view:Note(ns.L("Finish at %s"):format(draft.finish[1])) end
        for i, group in ipairs(result.groups) do
            local alternatives = false
            for _, task in ipairs(group.tasks) do if #task.spots > 1 then alternatives = true end end
            local title = i .. ". " .. group.spot.label
            view:Add("section", title, nil, nil, nil, "Skip", Skip, group, nil, nil,
                #result.groups > 1 and "Move" or nil, Move, alternatives and "Other spots" or nil, Other)
            local eta = group.seconds and TEXT_TIME:format(math.ceil(group.seconds / MINUTE)) or ""
            if eta ~= "" then view:Note(eta) end
            for _, task in ipairs(group.tasks) do Detail(view, task) end
        end
        if #result.missing > 0 then view:Section("Check your quest log") end
        for _, task in ipairs(result.missing) do Detail(view, task) end
        if #result.groups > 0 or #result.missing > 0 then
            view:SectionLink(ns.L("Location feedback"), "Report Incorrect Location", Reports)
        end
        for _, task in ipairs(result.skipped) do view:SectionLink(task.title, "Restore", Restore, task) end
    end
    view:Fit(NONE)
end

local function Start()
    if busy or not result or not Plan.Available() or not result.groups[1] then return end
    if Plan.Start(result) then window:Hide() else ns.Print(TEXT_STALE); Preview() end
end

local function Reset()
    if not Plan.Available() then return end
    draft.order, draft.choices, draft.skip = {}, {}, {}
    Preview()
end

local function Goals()
    window:Hide()
    Jy.Goals.Open()
end

function Plan.OpenSpec(spec)
    mode, draft = SELECTED, spec
    Preview()
    window:Present()
end

function ns.PlanMyQuests()
    if not Plan.Available() then return end
    if not window then
        startAction = { "Start journey", Start, BUTTON, selected = false }
        window = ns.Shared.View.Report("questPlanner", TEXT_TITLE, TEXT_SUBTITLE, PAGE, Draw, {
            { "Goals", Goals }, { "Filter", Modes }, { "Choose quests", Choose, BUTTON }, { "Reset route", Reset },
            { "Refresh", Preview }, startAction,
        }, nil, { width = WIDTH, height = HEIGHT })
        window:HookScript("OnHide", Plan.CancelPreview)
    end
    local active = Guide.Current()
    currentID = active and active.quest or C_SuperTrack.GetSuperTrackedQuestID()
    if active and active.batch then
        mode, draft = SELECTED, Plan.Copy(active.batch.spec)
        draft.auto = nil
        if active.batch.suggestion then draft.order = {} end
        Preview()
    else
        Select(TRACKED)
    end
    window:Present()
end

Jy.Settings.OnChange(function()
    if window and not Jy.On() then window:Hide() end
end)
