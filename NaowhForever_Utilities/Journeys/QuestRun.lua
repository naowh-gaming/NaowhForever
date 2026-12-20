-- QuestRun.lua: follow the chosen stops until quest progress changes, with cancellable travel estimates.
local ns = _G.NaowhForever
local Jy = ns.Journeys
local Guide, Plan, Walk = Jy.Guide, Jy.QuestPlan, Jy.Walk
local Log = C_QuestLog
local NONE = {}
local UPDATE_DELAY = 0.2
local TEXT_FINISHED = ns.L("No more planned quest stops.")
local TEXT_UNKNOWN = ns.L("No reliable location for the remaining objectives. Check the quest log.")
local TEXT_UNAVAILABLE = ns.L("Quest planning is unavailable here.")
local events, queued, watching, preview, driver, work

local function Fingerprint(spec)
    local parts = {}
    for _, id in ipairs(spec.ids) do
        if Log.IsOnQuest(id) and not Log.IsFailed(id) then
            parts[#parts + 1] = tostring(id)
            if Log.IsComplete(id) then
                parts[#parts + 1] = "turn"
            else
                for _, objective in ipairs(Log.GetQuestObjectives(id) or NONE) do
                    parts[#parts + 1] = objective.finished and "y" or "n"
                end
            end
        elseif spec.targets then
            parts[#parts + 1] = tostring(id) .. (Log.IsQuestFlaggedCompleted(id) and "done" or "pick")
        end
    end
    if spec.party then
        for _, peer in ipairs(Jy.Goals.Peers()) do
            parts[#parts + 1] = peer.name
            for _, id in ipairs(spec.ids) do
                if peer.quests[id] then
                    parts[#parts + 1] = tostring(id)
                    for _, line in ipairs(peer.quests[id]) do
                        parts[#parts + 1] = line.finished and "y" or "n"
                    end
                end
            end
        end
    end
    return table.concat(parts, "/")
end

function Plan.CancelPreview()
    if driver then
        driver:SetScript("OnUpdate", nil)
        driver:UnregisterAllEvents()
    end
    work, preview = nil, nil
end

local function Drive()
    if InCombatLockdown() then
        driver:SetScript("OnUpdate", nil)
        driver:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    Walk.StartBudget()
    local ok, result = coroutine.resume(work)
    if coroutine.status(work) ~= "dead" then return end
    local request = preview
    Plan.CancelPreview()
    if not ok then return geterrorhandler()(result) end
    if request.signature ~= Fingerprint(request.spec) then
        if request.spec.targets then Jy.Goals.Resolve(request.spec) end
        return Plan.Preview(request.spec, request.callback)
    end
    result.signature = request.signature
    request.callback(result)
end

function Plan.Preview(spec, callback)
    Plan.CancelPreview()
    if not Jy.On() or InCombatLockdown() then return end
    preview = { spec = spec, callback = callback, signature = Fingerprint(spec) }
    work = coroutine.create(function() return Plan.Build(spec, true) end)
    if not driver then
        driver = CreateFrame("Frame")
        driver:SetScript("OnEvent", function(self)
            self:UnregisterAllEvents()
            if work then self:SetScript("OnUpdate", Drive) end
        end)
    end
    driver:SetScript("OnUpdate", Drive)
end

local function Remember(plan)
    local spec = Plan.Copy(plan.spec)
    spec.order = {}
    for _, group in ipairs(plan.groups) do
        for _, task in ipairs(group.tasks) do
            spec.order[#spec.order + 1] = task.key
            spec.choices[task.key] = task.spot.key
        end
    end
    return spec
end

local function Finish(plan)
    Guide.Cancel(true)
    Guide.Forget()
    ns.ClearWaypoint()
    if plan.spec.finish and #plan.missing == 0 then
        local stop = plan.spec.finish
        return Guide.Start(stop[1], { stop })
    end
    ns.Print(#plan.missing > 0 and TEXT_UNKNOWN or TEXT_FINISHED)
end

function Plan.Start(plan)
    if not Jy.On() or InCombatLockdown() or not plan.groups[1] then return false end
    local here = Jy.World.Player()
    if not here or not Jy.C.CONTINENTS[here.c] then return false end
    local spec = Remember(plan)
    local signature = Fingerprint(spec)
    if plan.signature and plan.signature ~= signature then return false end
    local group = plan.groups[1]
    local spot, task = group.spot, group.tasks[1]
    local title = #group.tasks > 1 and spot.label or task.title
    local batch = { spec = spec, group = group, signature = signature, count = #plan.groups }
    batch.next = plan.groups[2] and plan.groups[2].spot.label
    if spec.targets then
        batch.accepted = {}
        for _, id in ipairs(spec.ids) do batch.accepted[id] = Log.IsOnQuest(id) end
    end
    local stop = { spot.label, spot.map, spot.x, spot.y, task.title }
    Guide.Undismiss()
    return Guide.Start(title, { stop }, spec.auto and task.id or nil, nil, nil, batch)
end

function Plan.Track(id, quiet)
    if not Log.IsOnQuest(id) or Log.IsFailed(id) or not Plan.Available(quiet) then return end
    local spec = Plan.New({ id }, true)
    local plan = Plan.Build(spec)
    if not plan.groups[1] then
        local current = Guide.Current()
        if current and current.batch and current.batch.spec.auto then Guide.Cancel(true) end
        if not quiet then ns.Print(TEXT_UNKNOWN) end
        return
    end
    return Plan.Start(plan)
end

local function Continue(spec)
    if spec.targets then Jy.Goals.Resolve(spec) end
    local plan = Plan.Build(spec)
    if #plan.groups == 0 then
        Finish(plan)
        return false
    end
    return Plan.Start(plan)
end

function Plan.Skip(batch)
    if InCombatLockdown() then return false end
    local spec = Plan.Copy(batch.spec)
    spec.visited = (spec.visited or 0) + 1
    for _, task in ipairs(batch.group.tasks) do spec.skip[task.key] = true end
    Continue(spec)
    return true
end

function Plan.Resume(spec)
    if InCombatLockdown() or not Jy.On() then return false end
    if spec.auto and not (Jy.Settings.Get("quests") and Jy.Settings.Get("followObjectives")) then return false end
    local here = Jy.World.Player()
    if not here or not Jy.C.CONTINENTS[here.c] or not spec.targets and Log.GetNumQuestLogEntries() == 0 then return false end
    if spec.targets then Jy.Goals.Resolve(spec) end
    local plan = Plan.Build(spec)
    if #plan.groups == 0 then
        Guide.Forget()
        ns.Print(#plan.missing > 0 and TEXT_UNKNOWN or TEXT_FINISHED)
        return false
    end
    return Plan.Start(plan)
end

local function Refresh()
    queued = false
    if not Jy.On() or InCombatLockdown() then return end
    local current = Guide.Current()
    local batch = current and current.batch
    if not batch then return end
    local here = Jy.World.Player()
    if not here or not Jy.C.CONTINENTS[here.c] then return end
    if batch.signature ~= Fingerprint(batch.spec) then
        if batch.spec.targets then
            for _, id in ipairs(batch.spec.ids) do
                if batch.accepted[id] and not Log.IsOnQuest(id) and not Log.IsQuestFlaggedCompleted(id) then
                    batch.spec.skip[id .. "/pick"] = true
                end
            end
        end
        local allDone = true
        for _, task in ipairs(batch.group.tasks) do
            if task.pickup and not Log.IsOnQuest(task.id) or task.hand and Log.IsOnQuest(task.id) then allDone = false end
            if not task.hand and not task.pickup and Log.IsOnQuest(task.id) and not Log.IsComplete(task.id) then
                local line = (Log.GetQuestObjectives(task.id) or NONE)[task.index]
                if not line or not line.finished then allDone = false end
            end
        end
        if allDone then batch.spec.visited = (batch.spec.visited or 0) + 1 end
        return Continue(batch.spec)
    end
    local changed, peers = false, batch.spec.party and Jy.Goals.Peers()
    for _, task in ipairs(batch.group.tasks) do
        if task.waiting and peers then
            local _, names = Jy.Goals.Waiting(task.id, peers)
            if not names then return Continue(batch.spec) end
            local text = ns.L("Waiting for %s"):format(names)
            if text ~= task.text then task.text, changed = text, true end
        elseif type(task.index) == "number" then
            local objective = (Log.GetQuestObjectives(task.id) or NONE)[task.index]
            if objective and objective.text and objective.text ~= task.text then
                task.text, changed = objective.text, true
            end
        end
    end
    if changed then Guide.Progress() end
end

local function Queue()
    if queued or InCombatLockdown() then return end
    queued = true
    C_Timer.After(UPDATE_DELAY, Refresh)
end

local Suggest

local function Watch()
    local current = Guide.Current()
    local batch = current and current.batch
    if batch == watching then return end
    watching = batch
    if not batch then
        if events then events:UnregisterAllEvents() end
        return
    end
    if not events then
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", function(self, event)
            if event == "QUEST_LOG_UPDATE" or event == "PLAYER_REGEN_ENABLED" or event == "PLAYER_ENTERING_WORLD" then
                Queue()
            else
                Suggest(self, event)
            end
        end)
    end
    events:UnregisterAllEvents()
    if Jy.Goals and not batch.spec.auto then
        Suggest(nil, "BAG_UPDATE_COOLDOWN")
        events:RegisterEvent("GROUP_ROSTER_UPDATE")
        events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
        events:RegisterEvent("PLAYER_LEVEL_UP")
        events:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
        events:RegisterEvent("BAG_UPDATE_COOLDOWN")
    end
    events:RegisterEvent("QUEST_LOG_UPDATE")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
end

local function Apply()
    if not Jy.On() then Plan.CancelPreview() end
    if watching and watching.spec.auto and not (Jy.Settings.Get("followObjectives") and Jy.Settings.Get("quests")) then
        Guide.Cancel(true)
        ns.ClearWaypoint()
    end
end

function Plan.Available(quiet)
    local here = Jy.On() and not InCombatLockdown() and Jy.World.Player()
    if here and Jy.C.CONTINENTS[here.c] then return true end
    if not quiet then ns.Print(TEXT_UNAVAILABLE) end
    return false
end

Suggest = function(_, event)
    local current = Guide.Current()
    local batch = current and current.batch
    if not batch or batch.spec.auto or InCombatLockdown() then return end
    local text = ns.L("Review route")
    if event == "GROUP_ROSTER_UPDATE" then text = ns.L("Party changed - review")
    elseif event == "ZONE_CHANGED_NEW_AREA" then text = ns.L("New zone - review")
    elseif event == "PLAYER_LEVEL_UP" then text = ns.L("Level up - review")
    elseif event == "PLAYER_EQUIPMENT_CHANGED" then text = ns.L("Gear changed - review")
    elseif event == "BAG_UPDATE_COOLDOWN" then
        local ready = false
        for _, jump in ipairs(Jy.World.Jumps(Jy.World.Faction())) do
            if jump.mode == "hearth" then ready = true; break end
        end
        local before = batch.hearth
        batch.hearth = ready
        if before ~= false or not ready then return end
        text = ns.L("Hearth ready - review")
    end
    if batch.suggestion ~= text then batch.suggestion = text; Guide.Progress() end
end

local function PartyChanged()
    local current = Guide.Current()
    if current and current.batch and current.batch.spec.party then Queue() end
end

local function Connect()
    local party = Jy.Goals.Party()
    if party then party.OnChange(PartyChanged) end
end

if Jy.Goals then
    local boot = CreateFrame("Frame")
    boot:RegisterEvent("PLAYER_LOGIN")
    boot:SetScript("OnEvent", Connect)
    Jy.World.OnLearned(Suggest)
end
Guide.OnChange(Watch)
Jy.Settings.OnChange(Apply)
ns.OnApply(Apply)
