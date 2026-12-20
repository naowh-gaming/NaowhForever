-- Goals.lua: recommendation and session views. A suggestion only replaces the route on Start.
local ns = _G.NaowhForever
local Jy = ns.Journeys
local G, H, Plan = Jy.Goals, Jy.History, Jy.QuestPlan
local NONE = {}
local MODES = {
    { "next", "Recommended Next" },
    { "xp", "Fastest leveling" }, { "complete", "Zone completion" }, { "casual", "Casual" },
    { "solo", "Solo" }, { "explore", "Exploration" }, { "party", "Party journey" },
    { "gear", "Gear upgrades" }, { "weapon", "Weapon upgrades" }, { "fixed", "Fixed rewards" },
    { "bis", "My BiS list" }, { "rep", "Reputation" },
}
local TIMES = { 15, 30, 60, 120 }
local MAX_ROWS, MINUTE = 20, 60
local window, ctx, budget, inn, dungeon, faction, history, selected, limit
local mode, label = unpack(MODES[1])

local scan
local function Cancel()
    scan = nil
end

local function Advance()
    if not scan then return end
    if InCombatLockdown() or not Jy.On() then
        Cancel()
        window:Hide()
        return
    end
    Jy.Walk.StartBudget()
    local ok, result = coroutine.resume(scan)
    if not ok then
        Cancel()
        window:Hide()
        return geterrorhandler()(result)
    end
    if coroutine.status(scan) ~= "dead" then
        local request = scan
        C_Timer.After(0, function() if scan == request then Advance() end end)
        return
    end
    scan, ctx = nil, result
    window:Update()
end

local function Refresh()
    if not Plan.Available() then return end
    history, selected, limit = nil, nil, MAX_ROWS
    ctx = nil
    scan = coroutine.create(function()
        return G.Recommend(mode, budget, dungeon, faction, inn, Jy.Walk.Pause)
    end)
    window:Present()
    Advance()
end

local function Modes(button)
    ns.DropdownMenu(button, function(root)
        for _, entry in ipairs(MODES) do
            root:CreateRadio(ns.L(entry[2]), function() return entry[1] == mode end, function()
                mode, label = unpack(entry)
                dungeon = nil
                Refresh()
            end)
        end
    end)
end

local function Dungeons(button)
    if not ns.Journal then return ns.Print(ns.L("Enable Dungeon Journal to prepare for a dungeon.")) end
    ns.DropdownMenu(button, function(root)
        for _, entry in ipairs(ns.Journal.Dungeons()) do
            if entry.quests and entry.entrance then
                root:CreateRadio(entry.name, function() return entry == dungeon end, function()
                    mode, label, dungeon = "dungeon", entry.name, entry
                    Refresh()
                end)
            end
        end
    end)
end

local function Time(button)
    ns.DropdownMenu(button, function(root)
        root:CreateRadio(ns.L("No time limit"), function() return not budget end, function() budget = nil; Refresh() end)
        for _, minutes in ipairs(TIMES) do
            root:CreateRadio(ns.L("%d min"):format(minutes), function() return budget == minutes end,
                function() budget = minutes; Refresh() end)
        end
        root:CreateButton(ns.L("Add 5 min"), function() budget = (budget or 0) + 5; Refresh() end)
        root:CreateButton(ns.L("Remove 5 min"), function() budget = math.max(5, (budget or 15) - 5); Refresh() end)
        root:CreateCheckbox(ns.L("Finish at an inn"), function() return inn end, function() inn = not inn; Refresh() end)
    end)
end

local function Factions(_, button)
    ns.DropdownMenu(button, function(root)
        local seen = {}
        for _, zone in ipairs(ctx.q.Zones()) do
            for _, id in ipairs(zone.quests) do
                local gains = ctx.q.Gains(id) or NONE
                for i = 3, #gains, 2 do
                    local key = gains[i]
                    if not seen[key] then
                        seen[key] = true
                        local info = C_Reputation.GetFactionDataByID(key)
                        if info then
                            root:CreateRadio(info.name, function() return faction == key end, function()
                                faction = key
                                Refresh()
                            end)
                        end
                    end
                end
            end
        end
    end)
end

local function Preview(row)
    if not ctx or not Plan.Available() then return end
    local spec = G.Spec(row and { row } or ctx.selected, mode == "party", ctx.inn)
    if #spec.ids == 0 then return Refresh() end
    window:Hide()
    Plan.OpenSpec(spec)
end

local function Go(stop)
    if not Plan.Available() then return end
    if Jy.Guide.Start(stop[1], { stop }) then window:Hide() end
end

local function Explore(view)
    local map = C_Map.GetBestMapForUnit("player")
    local library = ns.Discovery and ns.Discovery.Library
    local rares = ns.Completo and ns.Completo.Rares
    view:Section("Books and rare spawns")
    for _, pair in ipairs(library and library.OnMap(map) or NONE) do
        local title, spot = library.Title(pair[1]), pair[2]
        view:SectionLink(title, "Go", Go, { title, spot[1], spot[2], spot[3] })
    end
    for _, npc in ipairs(rares and rares.OnMap(map) or NONE) do
        if rares.Mine(npc) and not rares.Killed(npc) then
            local zone, x, y = rares.Spot(npc)
            local name = rares.Name(npc)
            if zone then view:SectionLink(name, "Go", Go, { name, zone, x, y }) end
        end
    end
end

local function Session(row)
    selected = selected ~= row and row or nil
    window:Update()
end

local function Copy(row)
    ns.ShowCopyLine(ns.L("Journey summary"), H.Summary(row))
end

local function History(view)
    local sessions = H.Sessions()
    view:Section("Journey history", #sessions)
    if not Jy.Settings.Get("journal") then
        view:Note("Turn on Journey History and Learning in Journeys settings to record sessions.")
    end
    local best, most = 0, 0
    for _, row in ipairs(sessions) do
        if row.seconds >= 300 then best = math.max(best, math.floor(row.xp * 3600 / row.seconds)) end
        most = math.max(most, row.quests)
    end
    if #sessions > 0 then
        view:Add("metrics", "Best XP/h (5+ min)", best, "Most quests", most, "Sessions", #sessions)
    end
    for _, row in ipairs(sessions) do
        view:SectionLink(date("%Y-%m-%d  %H:%M", row.start), "Timeline", Session, row, "Copy", Copy)
        view:Note(H.Summary(row))
        view:Note(ns.L("%d maps visited - %d rare kills - %d yards sampled"):format(row.visited, row.rares, row.distance))
        if row.saved and row.saved >= MINUTE then
            view:Note(ns.L("About %d min saved against straight-line running."):format(row.saved / MINUTE))
        end
        if row == selected then
            for _, line in ipairs(row.timeline) do view:Note(line) end
        end
    end
end

local function Gear(gear)
    local text = gear.name
    if gear.bis then text = text .. " - " .. ns.L("My BiS list") end
    if gear.gain then text = text .. (" +%.1f%%"):format(gear.gain) end
    if gear.partner then text = text .. " - " .. ns.L("Requires a paired weapon") end
    if gear.choice then text = text .. " - " .. ns.L("Reward choice") end
    return text
end

local function Journal()
    if ns.OpenJournalWindow then ns.OpenJournalWindow(dungeon) end
end

local function Preparation(view)
    local door = dungeon.entrance
    view:SectionLink(dungeon.name, "Entrance", Go, { dungeon.name, door.map, door.x, door.y }, "Journal", Journal)
    if ctx.key then view:Note(ns.L("Key or attunement - %s"):format(ctx.key)) end
    if #ctx.blocked > 0 then view:Note(ns.L("Blocked - %s"):format(table.concat(ctx.blocked, ", "))) end
    for _, drop in ipairs(ctx.drops) do view:Note(drop.boss .. " - " .. Gear(drop)) end
end

local function More()
    limit = limit + MAX_ROWS
    window:Update()
end

local function Toggle(row)
    if not ctx or InCombatLockdown() then return end
    local sign = row.selected and -1 or 1
    if row.selected then
        for i, entry in ipairs(ctx.selected) do
            if row == entry then table.remove(ctx.selected, i); break end
        end
    else
        if #ctx.selected >= 20 then return ns.Print(ns.L("Remove a quest before adding another.")) end
        ctx.selected[#ctx.selected + 1] = row
    end
    row.selected = not row.selected
    ctx.seconds = ctx.seconds + sign * row.seconds
    if row.state ~= "later" then ctx.xp = ctx.xp + sign * row.xp end
    window:Update()
end

local function Share(row)
    if InCombatLockdown() or not IsInGroup() or not C_QuestLog.IsPushableQuest(row.id) then return end
    local index = C_QuestLog.GetLogIndexForQuestID(row.id)
    if index then QuestLogPushQuest(index) end
end

local function Quest(view, row)
    local title = (row.selected and "+ " or "") .. row.title
    local share = mode == "party" and row.state == "log" and IsInGroup() and C_QuestLog.IsPushableQuest(row.id)
    view:Add("section", title, nil, nil, nil, "Preview", Preview, row, nil, nil,
        row.selected and "Remove" or "Add", Toggle, share and "Share" or nil, Share)
    local details = { ns.L("Level %d"):format(row.level), ns.L("%d XP"):format(row.xp),
        ns.L("About %d min"):format(math.ceil(row.seconds / MINUTE)) }
    if mode == "xp" or mode == "next" then details[#details + 1] = ns.L("%d quest XP/h"):format(row.rate) end
    if mode == "rep" and row.rep > 0 then details[#details + 1] = ns.L("+%d reputation"):format(row.rep) end
    if row.group then details[#details + 1] = ns.L("Group quest") end
    if row.ready then details[#details + 1] = ns.L("Ready to turn in")
    elseif row.state == "log" then details[#details + 1] = ns.L("In your log")
    elseif row.state == "open" then details[#details + 1] = ns.L("Pick up") end
    view:Note(table.concat(details, "  -  "))
    if row.state == "later" then
        for _, id in ipairs(row.steps) do view:Note(ns.L("Start with %s"):format(ctx.q.Title(id))) end
    end
    if row.reward then view:Note(Gear(row.reward)) end
    if mode == "next" and row.selected then
        local reasons = { ns.L("%d quest XP in about %d min"):format(row.xp, math.ceil(row.seconds / MINUTE)) }
        if row.ready then reasons[#reasons + 1] = ns.L("Ready to turn in")
        elseif row.state == "log" then reasons[#reasons + 1] = ns.L("Already started") end
        if row.reward then reasons[#reasons + 1] = ns.L("Gear opportunity") end
        if row.chain then reasons[#reasons + 1] = ns.L("Part of a quest chain") end
        view:Note(ns.L("Recommended for %s"):format(table.concat(reasons, " / ")))
    end
    local hint = ns.JourneyHints and ns.JourneyHints[row.id]
    if hint and hint.following then
        local names = {}
        for _, id in ipairs(hint.following) do
            if ctx.q.Listed(id) and ctx.q.Mine(id) then names[#names + 1] = ctx.q.Title(id) end
        end
        if #names > 0 then view:Note(ns.L("Next in chain") .. " - " .. table.concat(names, ", ")) end
    end
    if mode == "party" then
        for _, peer in ipairs(ctx.peers) do
            local lines = peer.quests[row.id]
            local counts = {}
            for _, line in ipairs(lines or NONE) do counts[#counts + 1] = line.numFulfilled .. "/" .. line.numRequired end
            view:Note(peer.name .. " - " .. (lines and (next(counts) and table.concat(counts, ", ") or ns.L("In log"))
                or ns.L("Missing from shared log. Check whether you can share it.")))
        end
    end
end

local function Recommendations(view)
    if not ctx then return view:Note("Enable Discovery for quest recommendations.") end
    local title = ns.L(label)
    if budget then title = title .. " - " .. ns.L("%d min"):format(budget) end
    if #ctx.selected > 0 then view:SectionLink(title, "Preview selection", function() Preview() end)
    else view:Section(title) end
    view:Add("metrics", "Selected", #ctx.selected, "Quest XP", ctx.xp, "Estimated min", math.ceil(ctx.seconds / MINUTE))
    view:Note("A + marks selected quests. Time includes approximate travel and work on the current steps.")
    if budget and ctx.seconds > budget * MINUTE then view:Note("Selected work exceeds your play time.") end
    if inn then view:Note(ctx.inn and ns.L("Finish at %s"):format(ctx.inn[1]) or ns.L("No known inn nearby.")) end
    if ctx.zone and (mode == "next" or mode == "complete" or mode == "xp" or mode == "casual" or mode == "solo") then
        local done, total = ctx.q.ZoneProgress(ctx.zone)
        view:Note(ns.L("%s - %d of %d zone quests complete"):format(ctx.zone.name, done, total))
    end
    if mode == "party" then
        view:Note("Enable Share Quest Progress in Quest List on each client. Only reporting members are compared.")
    elseif mode == "rep" then
        local info = faction and C_Reputation.GetFactionDataByID(faction)
        view:SectionLink(info and info.name or ns.L("Reputation"), "Choose faction", Factions)
    elseif mode == "explore" then Explore(view)
    elseif mode == "solo" then view:Note("Excludes known group quests and dungeons. Check local enemies before pulling.")
    elseif dungeon then Preparation(view) end
    if ctx.loading then view:Note("Some item data is loading. Refresh to check upgrades again.") end
    if not ctx.weights and (dungeon or mode == "gear" or mode == "weapon" or mode == "fixed") then
        view:Note("Select your own character and a Stat Weights profile to compare rewards.")
    end
    if #ctx.rows > 0 and #ctx.selected == 0 and budget then
        view:Note("No selection fits this time. Increase the budget or preview a single quest.")
    end
    if #ctx.rows == 0 then view:Note("No matching quests found. Try a different goal or zone.") end
    for i = 1, math.min(limit, #ctx.rows) do Quest(view, ctx.rows[i]) end
    if #ctx.rows > limit then view:SectionLink(ns.L("More quests"), "Show more", More) end
end

local function Draw(view)
    view:Clear()
    if history then History(view)
    elseif scan then view:Note("Checking eligible quests and rewards...")
    elseif not InCombatLockdown() then Recommendations(view) end
    view:Fit(NONE)
end

local function ShowHistory()
    Cancel()
    history, selected = true, nil
    window:Present()
end

function G.Open()
    if not Plan.Available() then return end
    if not window then
        window = ns.Shared.View.Report("journeyGoals", "Journey goals", "Choose a goal, then review your stops.",
            "Journeys/Settings", Draw, {
                { "Goal", Modes }, { "Dungeon", Dungeons }, { "Play time", Time },
                { "Refresh", Refresh }, { "History", ShowHistory },
            }, nil, { width = 690, height = 540 })
        window:HookScript("OnHide", Cancel)
    end
    Refresh()
end

Jy.Settings.OnChange(function()
    if window and not Jy.On() then window:Hide() end
end)
