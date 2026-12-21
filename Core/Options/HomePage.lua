-- HomePage.lua: account favorites, window launchers and the active class's settings.
local ns = _G.NaowhForever
local UI, O, T = ns.UI, ns.Options, ns.THEME
local CLASS_PAGE = "Home/Class"
local NAV = ns.MEDIA .. "Navigation\\"
local STAR = ns.MEDIA .. "star.tga"
local OUTLINE = ns.MEDIA .. "star_outline.tga"
local CHEVRON = ns.MEDIA .. "chevron.tga"
local SECTION_INSET, CLASS_GAP = 16, 24
local TILE_ART_FRACTION, TILE_SHADE_TOP, TILE_SHADE_ALPHA = 0.78, 40, 0.5
local PIN_SIZE, PIN_ICON = 40, 17
local MAIN_HAND, TODAY_RULE, TODAY_WARNING, TODAY_MAIL_HEIGHT = 16, 2, 18, 280
local TODAY_TURN = -math.pi / 2
local TODAY_TIP = ns.L("Right-click to customize.")
local TODAY_H, TODAY_GAP, TODAY_MIN, TODAY_HIDE = 54, 6, 162, 30
local TODAY_ICON, TODAY_LEFT, TODAY_TEXT, TODAY_VALUE = 19, 10, 38, 15
local TODAY_TOP, TODAY_BOTTOM, TODAY_HINT = 8, 26, 12
local GOLD = { r = 0.96, g = 0.78, b = 0.51 }
local MINT = { r = 0.4, g = 0.89, b = 0.78 }
local PANEL = { r = 0.14, g = 0.18, b = 0.23 }
local STRIPE = { r = 0.125, g = 0.165, b = 0.21 }
local MAX_PINS, TILE_H, ROW_H, GAP, PAD = 3, 112, 43, 12, UI.CONTENT_PAD
local DEFAULT = { "Raid Ready", "Upgrade Planner", "Alt Dashboard" }
local EXTRA = {
    { name = "Raid Ready", navIcon = "checklist", tag = "Raid prep", open = "OpenRaidReady", color = MINT,
        subtitle = "Check gear, buffs and packed supplies." },
    { name = "Upgrade Planner", navIcon = "trophy", tag = "Gear", open = "OpenUpgradePlanner", color = GOLD,
        subtitle = "Rank your BiS upgrades by gain, time or price." },
    { name = "Alt Dashboard", navIcon = "group", tag = "Account", open = "OpenAltDashboard",
        subtitle = "Compare saved characters, lockouts and crafts." },
    { name = "Smart Shopping", navIcon = "coins", tag = "Market", open = "OpenRaidReady", shop = true,
        color = MINT, subtitle = "See what to collect and what to buy." },
}

local tools = {}
if ns.Planning then
    for _, mod in ipairs(ns.Planning.windows) do
        EXTRA[#EXTRA + 1] = mod
        tools[mod.name] = mod
    end

    function O.PlanningCard(page)
        local settings = ns.Shared.Settings.Page(page.key)
        if settings.cards.planning then return settings.cards.planning end
        local rows, names = {}, {}
        for i = 2, #page.tools do
            local mod = tools[page.tools[i]]
            names[#names + 1] = ns.L(mod.name)
            rows[#rows + 1] = { label = mod.name, help = mod.subtitle, buttonText = "Open",
                button = function() ns.Planning.OpenWindow(mod) end }
        end
        return settings:Card({
            id = "planning", name = page.tools[1], rows = rows, summary = table.concat(names, ", "),
            help = "Open a tool here or search for its name on Home to pin it.",
        })
    end

    ns.Planning.launchers = EXTRA
end

local function Setup(mod)
    if mod.open == "OpenRaidReady" then
        local rt = ns.RaidTools
        if not rt or not rt.On() then return "Reminders > Reminder Options", "Enable Raid Tools" end
        if not rt.RaidList.On() then return "Raid Tools > Raid List", "Enable Raid List" end
    elseif mod.open == "OpenAltDashboard" then
        if not ns.Characters or not ns.Characters.On() then return "Bags, Loot & Mail > Loot", "Enable Characters" end
    elseif mod.open == "OpenUpgradePlanner" and (not ns.BiS or not ns.BiS.On()) then
        return "Character & Gear > BiS List", "Enable BiS List"
    end
end

local function OpenWindow(mod)
    local page = Setup(mod)
    if page then return ns.OpenOptionsWindow(page) end
    local open = ns[mod.open]
    if not open then return end
    if ns.Planning then ns.Planning.Record(mod.name) end
    if mod.shop then return ns.OpenFromOptions(function() open(true) end) end
    ns.OpenFromOptions(open)
end

if ns.Planning then ns.Planning.OpenWindow = OpenWindow end

local function Launch(button)
    OpenWindow(button.mod)
end

local CARD_COPY = {
    ["The Market"] = "Check prices, buy supplies and sell loot.",
    ["Dungeon Journal"] = "Browse bosses, loot and dungeon quests.",
    ["Discovery"] = "Find books, fish, recipes and quests.",
    ["Instance Tracker"] = "Check visits and hourly instance limits.",
    ["BiS List"] = "Track your best gear and where it drops.",
    ["Training Planner"] = "See new skills and training costs.",
    ["Gear & Trinkets"] = "Manage gear sets and trinket swaps.",
    ["Blessings"] = "Assign blessings by class.",
    ["Bags"] = "Open your bags and keyring.",
    ["Macros"] = "Create, check and update macros.",
    ["Group Inspect"] = "Compare group gear, talents and stats.",
    ["Action Bars"] = "Manage your action bar layouts.",
    ["Checklist"] = "Track quests, lockouts and supplies.",
    ["Session Summary"] = "Review gold, XP, reputation and loot.",
    ["Material Finder"] = "Find materials across characters.",
    ["Combat Prep"] = "Check raid tools and HUD positions.",
    ["Upgrade Roadmap"] = "Find upgrade sources and requirements.",
    ["Reputation Planner"] = "Check faction rewards and progress.",
    ["Gear Gap Analysis"] = "Find your biggest gear upgrades.",
    ["Universal Search"] = "Search settings, loot and recipes.",
    ["Character Command Center"] = "Review gear, professions and reputation.",
    ["Dungeon Optimizer"] = "Rank dungeons by potential upgrades.",
    ["Weekly Reset Planner"] = "Check weekly lockouts and crafts.",
    ["Gold Dashboard"] = "Review earnings and farming rates.",
    ["Account Analytics"] = "Compare gear, gold and lockouts.",
    ["Experience Editor"] = "Customize Home, alerts and colors.",
}

local function Summary(mod, cache)
    local _, setup = Setup(mod)
    if setup then return ns.L(setup) end
    if not mod.tag then return ns.L(CARD_COPY[mod.name] or mod.subtitle or mod.name) end
    if InCombatLockdown() then return ns.L("Refreshes after combat") end
    if mod.open == "OpenRaidReady" then
        if not ns.RaidTools then return ns.L(mod.subtitle) end
        local rt = ns.RaidTools
        local list = rt.RaidList
        if not cache.plan then
            local mail = rt.Settings.Get("raidListStored") and list.Mail()
            cache.plan = rt.Ready.Plan(list.Entries(), mail, nil, true)
        end
        local plan = cache.plan
        if plan.count == 0 then return ns.L("Add items to your Raid List first.") end
        if mod.shop then
            local buy = 0
            for _, line in ipairs(plan.lines) do if line.buy > 0 then buy = buy + 1 end end
            if buy == 0 then return ns.L("Nothing to buy") end
            return ns.L(buy == 1 and "%d item to buy" or "%d items to buy"):format(buy)
        end
        return ns.L("%d/%d Consumes"):format(plan.packed, plan.count), plan.packed / plan.count
    elseif mod.open == "OpenUpgradePlanner" then
        if not ns.BiS then return ns.L(mod.subtitle) end
        local B = ns.BiS
        local gains = B.Upgrades.Read(B.Lists.List())
        local n = 0
        for _ in pairs(gains) do n = n + 1 end
        cache.upgrades = n
        return ns.L(n == 1 and "%d upgrade on your BiS list" or "%d upgrades on your BiS list"):format(n)
    else
        if not ns.Characters then return ns.L(mod.subtitle) end
        local chars, ready, now = ns.Characters.List(), 0, time()
        for _, c in ipairs(chars) do
            if c.cooldowns then
                for _, cd in pairs(c.cooldowns) do if cd.ready <= now then ready = ready + 1 end end
            end
        end
        cache.crafts = ready
        return ns.L("Crafts ready %d    Characters %d"):format(ready, #chars)
    end
end

local function Label(parent, size, color, heading)
    local text = ns.Font(parent, size, nil, color, heading)
    text:SetJustifyH("LEFT")
    text:SetWordWrap(false)
    return text
end

local function Icon(parent, path, size)
    local icon = parent:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(path, nil, nil, "TRILINEAR")
    icon:SetSize(size, size)
    return icon
end

local function StartMove(tile)
    tile:SetAlpha(0.55)
end

local function FinishMove(tile, first)
    tile:SetAlpha(1)
    local pins, from, to = {}
    for i, other in ipairs(tile:GetParent().tiles) do
        if other:IsShown() then
            pins[i] = other.mod.name
            if other == tile then from = i end
            if other:IsMouseOver() then to = i end
        end
    end
    if first == true then to = 1 end
    if not from or not to or from == to then return end
    table.insert(pins, to, table.remove(pins, from))
    ns.AccountSettings().homeFavorites = pins
    UI:RefreshPage(true)
end

local function Pinned()
    local saved = ns.AccountSettings().homeFavorites
    return type(saved) == "table" and saved or DEFAULT
end

local function Pin(button)
    local key = button:GetParent().mod.name
    local nextPins = {}
    if not button.pinned then nextPins[1] = key end
    for _, name in ipairs(Pinned()) do
        if name ~= key and #nextPins < MAX_PINS then nextPins[#nextPins + 1] = name end
    end
    ns.AccountSettings().homeFavorites = nextPins
    UI:RefreshPage(true)
end

local function NewTile(parent)
    local b = CreateFrame("Button", nil, parent)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function(tile, button)
        if button == "RightButton" then FinishMove(tile, true) else Launch(tile) end
    end)
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnDragStart", StartMove)
    b:SetScript("OnDragStop", FinishMove)
    b:SetScript("OnHide", function(self) self:SetAlpha(1) end)
    local panel = ns.ThemeTint("panel", PANEL)
    ns.Solid(b, "BACKGROUND", panel, ns.ThemeAlpha(T.panel)):SetAllPoints()
    b.art = ns.Shared.Parts.HeaderScene(b, TILE_H)
    b.artWidth = b.art:GetWidth()
    local shade = b:CreateTexture(nil, "BORDER")
    shade:SetAllPoints(b.art)
    ns.Shared.Parts.Tint(shade, panel, 1, 0)
    local shadow = b:CreateTexture(nil, "BORDER", nil, 1)
    shadow:SetPoint("TOPLEFT", 0, -TILE_SHADE_TOP)
    shadow:SetPoint("BOTTOMRIGHT")
    shadow:SetColorTexture(1, 1, 1, 1)
    shadow:SetGradient("VERTICAL", CreateColor(0, 0, 0, TILE_SHADE_ALPHA), CreateColor(0, 0, 0, 0))
    b.edge = ns.Solid(b, "ARTWORK", T.accent, 1)
    b.edge:SetPoint("TOPLEFT")
    b.edge:SetPoint("TOPRIGHT")
    b.edge:SetHeight(2)
    b.track = ns.Solid(b, "ARTWORK", T.line, 1)
    b.track:SetPoint("BOTTOMLEFT", 16, 9)
    b.track:SetPoint("BOTTOMRIGHT", -16, 9)
    b.track:SetHeight(3)
    b.fill = ns.Solid(b, "OVERLAY", T.accent, 1)
    b.fill:SetPoint("LEFT", b.track, "LEFT")
    b.fill:SetHeight(3)
    b.pin = CreateFrame("Button", nil, b)
    b.pin:SetPoint("TOPRIGHT")
    b.pin:SetSize(PIN_SIZE, PIN_SIZE)
    b.pin.pinned = true
    b.pin.icon = Icon(b.pin, STAR, PIN_ICON)
    b.pin.icon:SetPoint("CENTER")
    b.pin.icon:SetVertexColor(GOLD.r, GOLD.g, GOLD.b)
    b.pin:SetScript("OnClick", Pin)
    ns.Shared.Parts.HoverFade(b.pin)
    b.tag = Label(b, 11, T.accent, true)
    b.tag:SetPoint("TOPLEFT", 16, -17)
    b.tag:SetPoint("RIGHT", -36, 0)
    b.title = Label(b, 19, T.fg, true)
    b.title:SetPoint("TOPLEFT", 16, -39)
    b.title:SetPoint("RIGHT", -15, 0)
    b.detail = Label(b, 12, T.muted)
    b.detail:SetPoint("TOPLEFT", 16, -70)
    b.detail:SetPoint("RIGHT", -15, 0)
    b.detail:SetJustifyV("TOP")
    b.detail:SetWordWrap(true)
    b.detail:SetMaxLines(2)
    ns.Shared.Parts.HoverFade(b)
    return b
end

local function Color(mod)
    return mod.color or ns.Shared.Parts.IconColor(mod.navIcon)
end

local function Tile(b, mod)
    local c = Color(mod)
    b.mod = mod
    b.title:SetText(ns.L(mod.label or mod.name))
    b.tag:SetText(ns.Upper(ns.L(mod.tag or "Quick access")))
    b.tag:SetTextColor(c.r, c.g, c.b)
    b.edge:SetColorTexture(c.r, c.g, c.b, 1)
    b.fill:SetColorTexture(c.r, c.g, c.b, 1)
    ns.Tooltip(b.pin, ns.L(mod.label or mod.name), ns.L("Remove from Quick access"))
    ns.Shared.Parts.PaintScene(b.art, mod.navIcon, mod.name, TILE_H, 1)
    b:Show()
end

local function MailBags()
    local bags = ns.Bags
    if bags and bags.On() and bags.Saved and bags.Saved.Split and bags.Alts and bags.Alts.OpenMail then return bags end
end

local function MailCounts(rec)
    if rec and rec.counts and rec.counts.mail then return rec.counts.mail end
    local rt = ns.Planning.Raid()
    if rt and rt.RaidList.Mail then return rt.RaidList.Mail() end
end

local function MailMenu(_, root)
    local counts = MailCounts(ns.Shared.Inventory.Mine())
    root:CreateTitle(ns.L("Mail snapshot"))
    if not counts or not next(counts) then
        root:CreateTitle(ns.L(counts and "No saved attachments." or "Visit mailbox"))
        return
    end
    root:SetScrollMode(TODAY_MAIL_HEIGHT)
    for id, n in pairs(counts) do
        local name = C_Item.GetItemInfo(id) or ns.L("Item %d"):format(id)
        root:CreateTitle(("%s  x%d"):format(name, n))
    end
end

local function OpenMail(button)
    local bags = MailBags()
    if bags then return ns.OpenFromOptions(bags.Alts.OpenMail) end
    ns.ContextMenu(button, MailMenu, true)
end

local TODAY = {
    { "Gear", "shield", "Lowest durability and any missing main-hand enchant.", function() OpenWindow(tools["Character Command Center"]) end },
    { "BiS upgrades", "trophy", "Open Upgrade Planner to compare upgrades.", function() OpenWindow(EXTRA[2]) end },
    { "Raid Consumables", "bell", "Packed items on your active Raid List.", function() OpenWindow(EXTRA[1]) end },
    { "Mail snapshot", "checklist", "Items seen at your last mailbox visit on this character.", OpenMail },
    { "Crafts ready", "hammer", "Ready profession cooldowns across saved characters.", function() OpenWindow(EXTRA[3]) end },
    { "Session gold", "coins", "Net change since login, reload or the last session reset.", function() OpenWindow(tools["Session Summary"]) end },
}

local function TodayOrder()
    local ordered, seen = {}, {}
    local function Add(i)
        if TODAY[i] and not seen[i] then
            ordered[#ordered + 1] = i
            seen[i] = true
        end
    end
    local saved = ns.AccountSettings().todayOrder
    if type(saved) == "table" then
        for _, i in ipairs(saved) do Add(i) end
    end
    for i = 1, #TODAY do Add(i) end
    return ordered
end

local function Visible(key)
    local hidden = ns.AccountSettings().todayHidden
    return not (hidden and hidden[key])
end

local function ToggleStat(key)
    local account = ns.AccountSettings()
    local hidden = account.todayHidden or {}
    hidden[key] = not hidden[key] or nil
    account.todayHidden = hidden
    UI:RefreshPage(true)
end

local function RestoreToday()
    local account = ns.AccountSettings()
    account.todayOrder, account.todayHidden = nil, nil
    UI:RefreshPage(true)
end

local function MoveStat(change)
    local order = TodayOrder()
    order[change.from], order[change.to] = order[change.to], order[change.from]
    ns.AccountSettings().todayOrder = order
    UI:RefreshPage(true)
end

local function TodayMenu(owner, root)
    local order = TodayOrder()
    if owner.key then
        root:CreateTitle(ns.L(owner.key))
        local previous, current
        for i, index in ipairs(order) do
            local key = TODAY[index][1]
            if key == owner.key then
                current = i
                if previous then root:CreateButton(ns.L("Move left"), MoveStat, { from = i, to = previous }) end
            elseif Visible(key) then
                if current then
                    root:CreateButton(ns.L("Move right"), MoveStat, { from = current, to = i })
                    break
                end
                previous = i
            end
        end
        root:CreateDivider()
    end
    root:CreateTitle(ns.L("Show on Home"))
    for _, index in ipairs(order) do
        local key = TODAY[index][1]
        root:CreateCheckbox(ns.L(key), Visible, ToggleStat, key)
    end
    root:CreateDivider()
    root:CreateButton(ns.L("Restore defaults"), RestoreToday)
end

local function TodayClick(button, mouse)
    if InCombatLockdown() then return end
    if mouse == "RightButton" then return ns.ContextMenu(button, TodayMenu) end
    button.action(button)
end

local function CollapseToday()
    local account = ns.AccountSettings()
    account.todayCollapsed = not account.todayCollapsed or nil
    UI:RefreshPage(true)
end

local function TodayLayout(home, parent, y, width)
    if not (ns.Planning and ns.Planning.On("todayHome")) then
        if home.today then home.today:Hide() end
        return y
    end
    local header, h = UI.Widgets:SectionHeader(parent, "Today in Azeroth", y, SECTION_INSET)
    local collapsed = ns.AccountSettings().todayCollapsed
    if not header.dismiss then
        local b = CreateFrame("Button", nil, header)
        header.dismiss = b
        b:SetSize(TODAY_HIDE, h)
        b:SetPoint("RIGHT", -SECTION_INSET, 0)
        b.arrow = Icon(b, CHEVRON, TODAY_HINT)
        b.arrow:SetPoint("CENTER")
        b.action = CollapseToday
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b:SetScript("OnClick", TodayClick)
        ns.Shared.Parts.HoverFade(b)
        ns.Tooltip(b, ns.L("Today in Azeroth"), ns.L("Click to collapse or expand.") .. "\n" .. TODAY_TIP)
    end
    home.todayToggle = header.dismiss
    header.dismiss.arrow:SetRotation(collapsed and 0 or TODAY_TURN)
    if collapsed then
        if home.today then home.today:Hide() end
        return y - h
    end
    local row = home.today
    if not row then
        row = CreateFrame("Frame", nil, home)
        home.today = row
        row.cells = {}
        for i, spec in ipairs(TODAY) do
            local b = ns.Button(row, "", TODAY_MIN, TODAY_H)
            row.cells[i] = b
            b.key, b.action = spec[1], spec[4]
            b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            b:SetScript("OnClick", TodayClick)
            local icon = Icon(b, NAV .. spec[2] .. ".tga", TODAY_ICON)
            icon:SetPoint("LEFT", TODAY_LEFT, 0)
            icon:SetVertexColor(T.accentSoft.r, T.accentSoft.g, T.accentSoft.b)
            local name = Label(b, TODAY_HINT, T.muted)
            name:SetPoint("TOPLEFT", TODAY_TEXT, -TODAY_TOP)
            name:SetPoint("RIGHT", -TODAY_LEFT, 0)
            name:SetText(ns.L(spec[1]))
            b.value = Label(b, TODAY_VALUE, T.fg, true)
            b.value:SetPoint("TOPLEFT", TODAY_TEXT, -TODAY_BOTTOM)
            b.value:SetPoint("RIGHT", -TODAY_LEFT, 0)
            ns.Tooltip(b, ns.L(spec[1]), ns.L(spec[3]) .. "\n" .. TODAY_TIP)
        end
        row.cells[1].warning = Label(row.cells[1], TODAY_WARNING, GOLD, true)
        row.cells[1].warning:SetText("!")
        row.cells[1].warning:SetPoint("RIGHT", -TODAY_LEFT, 0)
        local raid = row.cells[3]
        raid.track = ns.Solid(raid, "ARTWORK", T.line, 1)
        raid.track:SetPoint("BOTTOMLEFT", TODAY_LEFT, TODAY_GAP)
        raid.track:SetPoint("BOTTOMRIGHT", -TODAY_LEFT, TODAY_GAP)
        raid.track:SetHeight(TODAY_RULE)
        raid.fill = ns.Solid(raid, "OVERLAY", T.accent, 1)
        raid.fill:SetPoint("LEFT", raid.track, "LEFT")
        raid.fill:SetHeight(TODAY_RULE)
    end
    local visible = 0
    for _, b in ipairs(row.cells) do
        local show = Visible(b.key)
        b:SetShown(show)
        if show then visible = visible + 1 end
    end
    if visible == 0 then
        row:Hide()
        return y - h
    end
    local columns = width >= visible * TODAY_MIN + (visible - 1) * TODAY_GAP and visible or math.ceil(visible / 2)
    local span = (width + TODAY_GAP) / columns
    local height = math.ceil(visible / columns) * (TODAY_H + TODAY_GAP)
    row:SetPoint("TOPLEFT", PAD, y - h)
    row:SetSize(width, height)
    local index = 0
    for _, i in ipairs(TodayOrder()) do
        local b = row.cells[i]
        if Visible(b.key) then
            b:SetWidth(span - TODAY_GAP)
            b:SetPoint("TOPLEFT", index % columns * span, -math.floor(index / columns) * (TODAY_H + TODAY_GAP))
            index = index + 1
        end
    end
    row:Show()
    return y - h - height
end

local function Metric(b, text, color)
    b.value:SetText(text or ns.L("Unavailable"))
    color = color or (text and T.fg or T.muted)
    b.value:SetTextColor(color.r, color.g, color.b)
end

local function TodayUpdate(home, cache)
    local row = home.today
    if not row or not row:IsShown() then return end
    local cells = row.cells
    cells[1].warning:Hide()
    cells[3].track:Hide()
    cells[3].fill:Hide()
    ns.Tooltip(cells[1], ns.L("Gear"), ns.L(TODAY[1][3]) .. "\n" .. TODAY_TIP)
    if InCombatLockdown() then
        for _, b in ipairs(cells) do Metric(b, ns.L("After combat"), T.muted) end
        return
    end
    local low = ns.Planning.LowestDurability(cache)
    local bis = ns.Planning.Bis()
    local enchants = cells[1]:IsShown() and bis and ns.BiSEnchants and bis.Enchants
    local weapon = enchants and GetInventoryItemLink("player", MAIN_HAND)
    local gear = low and ("%d%%"):format(math.floor(low * 100))
    if weapon then
        local can, current = enchants.Enchantable(weapon)
        if can and current == 0 then
            cells[1].warning:Show()
            ns.Tooltip(cells[1], ns.L("Gear"), ns.L("Your main-hand weapon is missing an enchant.") .. "\n" .. TODAY_TIP)
            cache.bareWeapon = true
        end
    end
    Metric(cells[1], gear, (cache.bareWeapon or low and low <= 0.25) and GOLD)
    if cells[2]:IsShown() and not cache.upgrades and bis then Summary(EXTRA[2], cache) end
    Metric(cells[2], cache.upgrades and tostring(cache.upgrades), cache.upgrades and cache.upgrades > 0 and MINT)
    if cells[3]:IsShown() and not cache.plan and ns.Planning.Raid() then Summary(EXTRA[1], cache) end
    local plan = cache.plan
    Metric(cells[3], plan and (plan.count > 0 and ("%d/%d"):format(plan.packed, plan.count) or ns.L("Empty list")),
        plan and plan.packed < plan.count and GOLD)
    if plan and plan.count > 0 then
        local raid = cells[3]
        raid.track:Show()
        raid.fill:SetShown(plan.packed > 0)
        raid.fill:SetWidth(math.max(1, (raid:GetWidth() - 2 * TODAY_LEFT) * math.min(1, plan.packed / plan.count)))
    end
    local count
    if cells[4]:IsShown() then
        local bags = MailBags()
        local rec = ns.Shared.Inventory.Mine()
        local mail = bags and rec and rec.slots and rec.slots.mail
        if mail then
            count = 0
            for _, entry in ipairs(mail) do
                local _, n = bags.Saved.Split(entry)
                count = count + (n or 0)
            end
        else
            local counts = MailCounts(rec)
            if counts then
                count = 0
                for _, n in pairs(counts) do count = count + n end
            end
        end
    end
    Metric(cells[4], count and tostring(count) or ns.L("Visit mailbox"))
    if cells[5]:IsShown() and not cache.crafts and ns.Characters and ns.Characters.On() then Summary(EXTRA[3], cache) end
    Metric(cells[5], cache.crafts and tostring(cache.crafts), cache.crafts and cache.crafts > 0 and MINT)
    local net = cells[6]:IsShown() and ns.Planning.SessionNet()
    Metric(cells[6], net == 0 and ns.L("0g") or net and (net < 0 and "-" or "+") .. ns.Shared.Parts.Coins(math.abs(net), true),
        net and net ~= 0 and (net < 0 and GOLD or MINT))
end

local function Suggestion(home, cache)
    local button = home.suggestion
    if not button or not button:IsShown() then return end
    local text, open, shop = ns.Planning.Suggest(false, cache)
    button.open, button.shop = open, shop
    button.label:SetText(text or ns.L("Refreshes after combat"))
end

local function Summaries(home)
    local cache = {}
    for _, b in ipairs(home.tiles) do
        if b:IsShown() then
            local text, share = Summary(b.mod, cache)
            b.track:SetShown(share ~= nil)
            b.fill:SetShown(share ~= nil and share > 0)
            if share then b.fill:SetWidth(math.max(1, (b:GetWidth() - 32) * share)) end
            b.detail:SetText(text)
            local full = not b.mod.tag and b.mod.subtitle
            ns.Tooltip(b, ns.L(b.mod.label or b.mod.name), full and ns.L(full) or text)
        end
    end
    TodayUpdate(home, cache)
    Suggestion(home, cache)
end

local function Watch(home)
    home:UnregisterAllEvents()
    local raid, gear, active
    for _, b in ipairs(home.tiles) do
        if b:IsShown() and b.mod.tag and not Setup(b.mod) then
            active = true
            raid = raid or b.mod.open == "OpenRaidReady"
            gear = gear or b.mod.open == "OpenUpgradePlanner"
        end
    end
    local today = home.today and home.today:IsShown()
    if today then
        if home.today.cells[6]:IsShown() then home:RegisterEvent("PLAYER_MONEY") end
        if home.today.cells[4]:IsShown() then home:RegisterEvent("MAIL_INBOX_UPDATE") end
    end
    if today or home.suggestion and home.suggestion:IsShown() then
        active, raid = true, true
        home:RegisterEvent("UPDATE_INVENTORY_DURABILITY")
        home:RegisterEvent("PLAYER_REGEN_DISABLED")
    end
    if raid or gear then
        home:RegisterEvent("BAG_UPDATE_DELAYED")
        home:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
    end
    if active then home:RegisterEvent("PLAYER_REGEN_ENABLED") end
    Summaries(home)
end

local function Changed(home, event)
    if event == "PLAYER_REGEN_DISABLED" then return Summaries(home) end
    if home.pending or not home:IsVisible() or InCombatLockdown() then return end
    home.pending = true
    C_Timer.After(0, function()
        home.pending = false
        if home:IsVisible() then Summaries(home) end
    end)
end

local function NewRow(parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetScript("OnClick", Launch)
    b.fill = ns.Solid(b, "BACKGROUND", PANEL, 1)
    b.fill:SetAllPoints()
    b.icon = Icon(b, nil, 20)
    b.icon:SetPoint("LEFT", 14, 0)
    b.title = Label(b, 14, T.fg)
    b.title:SetPoint("LEFT", 46, 0)
    b.title:SetPoint("RIGHT", -74, 0)
    b.arrow = Icon(b, CHEVRON, 12)
    b.arrow:SetPoint("RIGHT", -47, 0)
    b.arrow:SetVertexColor(T.muted.r, T.muted.g, T.muted.b)
    b.pin = CreateFrame("Button", nil, b)
    b.pin:SetPoint("RIGHT")
    b.pin:SetSize(40, ROW_H - 1)
    b.pin.icon = Icon(b.pin, OUTLINE, 17)
    b.pin.icon:SetPoint("CENTER")
    b.pin:SetScript("OnClick", Pin)
    ns.Shared.Parts.HoverFade(b)
    ns.Shared.Parts.HoverFade(b.pin)
    return b
end

local function Row(b, mod, pinned, stripe)
    local c = Color(mod)
    local base = ns.ThemeTint("panel", stripe and STRIPE or PANEL)
    b.fill:SetColorTexture(base.r, base.g, base.b, ns.ThemeAlpha(T.panel))
    b.mod = mod
    b.icon:SetTexture(NAV .. (mod.navIcon or "window") .. ".tga")
    b.icon:SetVertexColor(c.r, c.g, c.b, 1)
    local name = ns.L(mod.label or mod.name)
    b.title:SetText(name)
    b.pin.pinned = pinned
    local star = pinned and GOLD or T.muted
    b.pin.icon:SetTexture(pinned and STAR or OUTLINE)
    b.pin.icon:SetVertexColor(star.r, star.g, star.b, pinned and 1 or 0.75)
    ns.Tooltip(b.pin, name, ns.L(pinned and "Remove from Quick access" or "Pin to Quick access. The oldest pin moves out when full."))
    local _, setup = Setup(mod)
    ns.Tooltip(b, name, ns.L(setup or mod.subtitle or mod.name))
    b:Show()
end

local function FilterRows(home)
    local y, mods, pinned = home.start, home.mods, home.pinned
    local w = math.max(GAP + 2, home:GetWidth() - PAD * 2)
    local query = ns.Lower((home.filter:GetText() or ""):match("^%s*(.-)%s*$"))
    local width = (w - GAP) / 2
    local rowH = ns.Planning and ns.Planning.On("compactHome") and 34 or ROW_H
    local count = 0
    for i = query == "" and home.firstModule or 1, #mods do
        local mod = mods[i]
        if query == "" or ns.Lower(ns.L(mod.label or mod.name)):find(query, 1, true) then
            count = count + 1
            local line = math.floor((count - 1) / 2)
            local b = home.rows[count] or NewRow(home)
            home.rows[count] = b
            b:SetSize(width, rowH - 1)
            b.pin:SetHeight(rowH - 1)
            b:SetPoint("TOPLEFT", PAD + (count - 1) % 2 * (width + GAP), y - line * rowH)
            Row(b, mod, pinned[mod.name], line % 2 == 1)
        end
    end
    for i = count + 1, #home.rows do home.rows[i]:Hide() end
    home.empty:SetShown(count == 0)
    home.empty:SetPoint("TOPLEFT", PAD, y - 8)
    y = y - math.max(1, math.ceil(count / 2)) * rowH
    home:SetHeight(-y)
    return y
end

local function FilterChanged(home)
    if not home.mods then return end
    local old = home:GetHeight()
    FilterRows(home)
    local parent = home:GetParent()
    local delta = home:GetHeight() - old
    local header = parent.classHeader
    if header and header:IsShown() then
        local y = -home:GetHeight() - CLASS_GAP
        header:SetPoint("TOPLEFT", parent, "TOPLEFT", PAD, y)
        header:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -PAD, y)
        parent.classHost:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, y - header:GetHeight())
    end
    if delta ~= 0 then
        parent:SetHeight(parent:GetHeight() + delta)
        parent:GetParent():SetHeight(parent:GetHeight())
    end
end

local function NewHome(parent)
    local home = CreateFrame("Frame", nil, parent)
    home.tiles, home.rows = {}, {}
    home:SetScript("OnShow", Watch)
    home:SetScript("OnHide", function(self)
        self:UnregisterAllEvents()
        self.filter:ClearFocus()
    end)
    home:SetScript("OnEvent", Changed)
    home.hint = Label(home, 12, T.muted)
    home.hint:SetJustifyH("RIGHT")
    home.hint:SetText(ns.L("Star up to three. Drag to reorder or right-click to move first."))
    home.empty = Label(home, 13, T.muted)
    home.empty:SetText(ns.L("No matching windows."))
    home.filter = ns.NewEditBox(home)
    home.filter:SetSize(192, 24)
    local hint = Label(home.filter, 12, T.muted)
    hint:SetPoint("LEFT", 9, 0)
    hint:SetPoint("RIGHT", -6, 0)
    hint:SetText(ns.L("Search all windows"))
    home.filter:SetScript("OnTextChanged", function(box)
        hint:SetShown(box:GetText() == "")
        FilterChanged(home)
    end)
    home.filter:SetScript("OnEscapePressed", function(box) box:SetText(""); box:ClearFocus() end)
    home.filter:SetScript("OnEnterPressed", function(box)
        box:ClearFocus()
        if home.rows[1] and home.rows[1]:IsShown() then Launch(home.rows[1]) end
    end)
    home.refresh = function() Changed(home) end
    if ns.Characters then ns.Characters.homeChanged = home.refresh end
    if ns.RaidTools and ns.RaidTools.Listen then ns.RaidTools.Listen("RaidListChanged", home.refresh) end
    if ns.BiS and ns.BiS.OnListChange then ns.BiS.OnListChange(home.refresh) end
    return home
end

local function HomeExtras(home, y, width, byName)
    local planning = ns.Planning
    if not planning then return y end
    if planning.On("smartHome") then
        if not home.suggestion then
            home.suggestion = ns.Button(home, "", width, 32, function()
                local open = home.suggestion.open
                if not open or InCombatLockdown() then return end
                for _, mod in ipairs(EXTRA) do
                    if mod.open == open and mod.shop == home.suggestion.shop then return OpenWindow(mod) end
                end
                ns.OpenFromOptions(ns[open])
            end)
            ns.Shared.Parts.Band(home.suggestion)
        end
        home.suggestion:SetPoint("TOPLEFT", PAD, y)
        home.suggestion:SetWidth(width)
        home.suggestion:Show()
        y = y - 38
    elseif home.suggestion then home.suggestion:Hide() end
    local recent = planning.On("recentWindows") and ns.AccountSettings().recentLaunches
    home.recent = home.recent or {}
    local n = 0
    for _, name in ipairs(recent or {}) do
        local mod = byName[name]
        if mod and n < MAX_PINS then
            n = n + 1
            local b = home.recent[n]
            if not b then
                b = ns.Button(home, "", 150, 26)
                b:SetScript("OnClick", Launch)
                home.recent[n] = b
            end
            b.mod = mod
            b.label:SetText(ns.L(mod.label or mod.name))
            local span = (width - 100) / MAX_PINS
            b:SetWidth(span - GAP)
            b:SetPoint("TOPLEFT", PAD + 100 + (n - 1) * span, y)
            b:Show()
        end
    end
    for i = n + 1, #home.recent do home.recent[i]:Hide() end
    if n > 0 then
        home.recentLabel = home.recentLabel or Label(home, 12, T.muted)
        home.recentLabel:SetPoint("TOPLEFT", PAD, y - 6)
        home.recentLabel:SetText(ns.L("Recent"))
        home.recentLabel:Show()
        y = y - 32
    elseif home.recentLabel then home.recentLabel:Hide() end
    return y
end

local function Windows(parent, y)
    local mods, byName, pinned = {}, {}, {}
    for _, mod in ipairs(EXTRA) do
        if ns[mod.open] then mods[#mods + 1] = mod end
    end
    local firstModule = #mods + 1
    for _, mod in ipairs(O.Windows()) do mods[#mods + 1] = mod end
    for _, mod in ipairs(mods) do byName[mod.name] = mod end
    local home = parent.home or NewHome(parent)
    parent.home = home
    home:SetPoint("TOPLEFT", 0, 0)
    home:SetWidth(parent:GetWidth())
    local w = math.max(1, parent:GetWidth() - PAD * 2)
    y = TodayLayout(home, parent, y, w)
    local _, h = UI.Widgets:SectionHeader(parent, "Quick access", y, SECTION_INSET)
    home.hint:SetPoint("TOPRIGHT", -PAD - SECTION_INSET, y - 15)
    home.hint:SetWidth(w * 0.5)
    y = y - h
    local n = 0
    for _, name in ipairs(Pinned()) do
        local mod = byName[name]
        if mod and not pinned[name] and n < MAX_PINS then
            n = n + 1
            pinned[name] = true
            local b = home.tiles[n] or NewTile(home)
            home.tiles[n] = b
            Tile(b, mod)
        end
    end
    for i = n + 1, #home.tiles do home.tiles[i]:Hide() end
    if n > 0 then
        local width = (w - GAP * (n - 1)) / n
        for i = 1, n do
            local b = home.tiles[i]
            b:SetSize(width, TILE_H)
            local artWidth = math.min(b.artWidth, width * TILE_ART_FRACTION)
            b.art:SetWidth(artWidth)
            b.art:SetTexCoord(1 - artWidth / b.artWidth, 1, 0, 1)
            b:SetPoint("TOPLEFT", PAD + (i - 1) * (width + GAP), y)
        end
        y = y - TILE_H - 6
    end
    y = HomeExtras(home, y, w, byName)
    _, h = UI.Widgets:SectionHeader(parent, "Module windows", y, SECTION_INSET)
    home.filter:SetPoint("TOPRIGHT", -PAD - SECTION_INSET, y - 8)
    if ns.Planning and not home.searchAll then
        home.searchAll = ns.Button(home, "Search all", 104, 24, function()
            ns.OpenUniversalSearch(strtrim(home.filter:GetText()))
        end)
        home.searchAll:SetPoint("RIGHT", home.filter, "LEFT", -GAP, 0)
    end
    y = y - h
    home.start, home.mods, home.pinned, home.firstModule = y, mods, pinned, firstModule
    y = FilterRows(home)
    if home:IsVisible() then Watch(home) end
    return y
end

local function ClassResized(host, height)
    if host.building then
        host.resized = height
        return
    end
    if height == host.resized then return end
    host.resized = height
    UI:RefreshPage(true)
end

local function ClassHost(parent)
    local host = parent.classHost
    if host then return host end
    host = CreateFrame("Frame", nil, parent)
    host.onResize = function(height) ClassResized(host, height) end
    parent.classHost = host
    return host
end

local function ClassCards(parent, y)
    local items = O.ClassItems()
    local host = ClassHost(parent)
    host:SetShown(#items > 0)
    if #items == 0 then return y end
    y = y - CLASS_GAP
    local Settings = ns.Shared.Settings
    local name, class = UnitClass("player")
    local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class] or T.accentSoft
    local header, h = UI.Widgets:SectionHeader(parent, name or "Your Class", y, SECTION_INSET)
    parent.classHeader = header
    if not ns.foreverSkin then
        header._label:SetTextColor(c.r, c.g, c.b)
        if not header.progress then
            if header.band then ns.Shared.Parts.Tint(header.band, c, 0.15, 0) end
            header.rule = ns.Solid(header, "ARTWORK", c, 0.85)
            header.rule:SetPoint("BOTTOMLEFT")
            header.rule:SetHeight(2)
            header.progress = Label(header, 12, T.muted)
            header.progress:SetPoint("RIGHT", -SECTION_INSET, 0)
        end
        local done, total = 0, 0
        local B = ns.Blessings
        if class == "PALADIN" and B and B.Progress and ns.QoLSettings.Get("blessings") then
            done, total = B.Progress()
        end
        header.progress:SetText(total > 0 and ns.L("%d/%d classes planned"):format(done, total) or "")
        header.rule:SetWidth(total > 0 and math.max(1, (parent:GetWidth() - PAD * 2) * done / total) or 44)
        header.rule:SetShown(total == 0 or done > 0)
    end
    y = y - h
    Settings.Compose(CLASS_PAGE, items)
    host:ClearAllPoints()
    host:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, y)
    host:SetWidth(parent:GetWidth())
    host.building = true
    local height = Settings.Render(host, CLASS_PAGE, host.onResize)
    host.building = false
    host:SetHeight(height)
    return y - height
end

function ns.BuildHomePage(parent, y)
    y = Windows(parent, y)
    return ClassCards(parent, y)
end
