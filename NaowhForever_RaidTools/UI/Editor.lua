-- Editor.lua: the reminder editor beside the Raids page's lists: its name, a live preview, and the Basics (look, BigWigs message or bar, timing, speech), Display, Sound and Load tabs (ns.RaidTools.Editor).
local ns = _G.NaowhForever

local T = ns.THEME
local UI = ns.UI
local RT = ns.RaidTools
local Alerts, Display, W = RT.Alerts, RT.Display, RT.UI

local WIDTH = W.PAGE_WIDTH - W.PAD * 3 - 260
local COLUMNS = 4
local CELL_WIDTH = (WIDTH - W.GAP * (COLUMNS - 1)) / COLUMNS
local CELL_HEIGHT = W.LABEL_HEIGHT + W.BUTTON_HEIGHT + W.GAP * 2
local HEAD_TOP = W.HEAD_SIZE + W.BODY_SIZE + W.GAP * 4
local PREVIEW_HEIGHT = 90
local LOAD_COLUMNS = 5
local LOAD_WIDTH = (WIDTH - W.GAP * (LOAD_COLUMNS - 1)) / LOAD_COLUMNS
local TOGGLE_STEP = 24
local TOGGLE_DROP = 4
local OFF_ALPHA = 0.4
local CLASS_IDS = 13
local SOUND_WIDTH = 200

local TABS = { "Basics", "Display", "Sound", "Load" }
local TYPES = { "Text", "Bar", "Icon", "Circle" }
local TRIGGERS = { { "bwmsg", "BigWigs Message" }, { "bwbar", "BigWigs Bar" } }
local ROLES = { { "tank", "Tank" }, { "healer", "Healer" }, { "dps", "DPS" }, { "melee", "Melee" }, { "ranged", "Ranged" } }
local DEFAULT_COLOUR = { r = 1, g = 0.784, b = 0.239 }
local DEFAULT_INK = { r = 0.961, g = 0.965, b = 0.973 }
local NO_SOUND = ""

local TEXT_PREVIEW, TEXT_DELETE, TEXT_ENABLED, TEXT_PLAY = "Preview", "Delete", "Enabled", "Play"
local TEXT_PREVIEW_LABEL = "PREVIEW"
local TEXT_NO_SOUND = "None"
local TEXT_SUB = "%s  -  %s"
local TEXT_BOSS_ID = "Boss %s"
local TEXT_NO_BOSS = "No boss yet"
local TEXT_KEY_HELP = " BigWigs key: blank uses the ability's spell ID; type BigWigs' own key where it uses another."
local TEXT_WHICH_HELP = " Which ones: blank for all, or 1,3 or 2-4 or 3+ or odd or even. Needs BigWigs."
local TEXT_MESSAGE_HELP = "Comes up when BigWigs shows this ability's message, and stays up for Stays Up For."
    .. TEXT_KEY_HELP .. TEXT_WHICH_HELP
local TEXT_BAR_HELP = "Comes up when this ability's BigWigs bar has Fire At seconds left, and stays up for Stays Up For;"
    .. " a bar that stops or restarts takes it with it." .. TEXT_KEY_HELP .. TEXT_WHICH_HELP
local TEXT_SOUND_HELP = "A sound plays instead of the spoken words, at the same moment."
local TEXT_LOAD_HELP = "Leave a row unticked or empty and it does not limit who sees the reminder."
local TEXT_SPECS_HELP = "Tick a class to pick its specs."

local E = {}
RT.Editor = E

local pane, title, sub, previewStrip
local tabButtons, tabFrames = {}, {}
local refresh, commits = {}, {}
local loadFrame, specTop, specNote, namesCell
local specChecks = {}
local tab = TABS[1]

local function Changed()
    E.onChange()
end

function E.Flush()
    for _, box in ipairs(commits) do
        box.Commit()
        box:ClearFocus()
    end
end

function E.BossName(alert)
    if alert.boss ~= "" then return alert.boss end
    return alert.encounterID ~= 0 and TEXT_BOSS_ID:format(alert.encounterID) or TEXT_NO_BOSS
end

local function Cell(parent, column, line, span, text)
    local x, y = column * (CELL_WIDTH + W.GAP), -line * CELL_HEIGHT
    local width = CELL_WIDTH * span + W.GAP * (span - 1)
    local label = W.Label(parent, W.SMALL_SIZE, T.muted)
    label:SetPoint("TOPLEFT", x, y)
    label:SetWidth(width)
    label:SetWordWrap(false)
    label:SetText(text)
    return x, y - W.LABEL_HEIGHT, width
end

local function TextCell(parent, column, line, span, text, get, set)
    local x, y, width = Cell(parent, column, line, span, text)
    local box = W.Field(parent, width)
    box:SetPoint("TOPLEFT", x, y)
    function box.Commit()
        local text = box:GetText()
        if not E.alert or text == box.shown then return end
        box.shown = text
        set(E.alert, strtrim(text))
    end
    box:SetScript("OnEditFocusLost", function()
        box.Commit()
        Changed()
    end)
    commits[#commits + 1] = box
    refresh[#refresh + 1] = function(alert)
        if not box:HasFocus() then
            box.shown = tostring(get(alert) or "")
            box:SetText(box.shown)
        end
    end
    return box
end

local function NumberCell(parent, column, line, text, key, fallback)
    return TextCell(parent, column, line, 1, text,
        function(alert) return alert[key] end,
        function(alert, value) alert[key] = tonumber(value) or fallback end)
end

local function CheckAt(parent, x, y, width, text, get, set)
    local toggle = UI.BuildToggleControl(parent, nil,
        function() return E.alert ~= nil and get(E.alert) end,
        function(value)
            E.Flush()
            set(E.alert, value)
            Changed()
        end)
    toggle:SetPoint("TOPLEFT", x, y)
    toggle.label = W.Label(parent, W.BODY_SIZE, T.fg)
    toggle.label:SetPoint("LEFT", toggle, "RIGHT", W.GAP + 2, 0)
    toggle.label:SetWidth(width - toggle:GetWidth() - W.GAP * 2)
    toggle.label:SetWordWrap(false)
    toggle.label:SetText(text)
    return toggle
end

local function ToggleCell(parent, column, line, span, text, get, set)
    local toggle = CheckAt(parent, column * (CELL_WIDTH + W.GAP), -line * CELL_HEIGHT - W.LABEL_HEIGHT - TOGGLE_DROP,
        CELL_WIDTH * span, text, get, set)
    refresh[#refresh + 1] = toggle._refreshValue
    return toggle
end

local function OwnColour(parent, column, line, text, key, fallback)
    ToggleCell(parent, column, line, 1, text,
        function(alert) return alert[key] ~= nil end,
        function(alert, value) alert[key] = value and (alert[key] or fallback) or nil end)
    local x, y = Cell(parent, column + 1, line, 1, "COLOUR")
    local swatch = UI.BuildColorSwatchControl(parent,
        function()
            local c = E.alert and E.alert[key] or fallback
            return c.r, c.g, c.b
        end,
        function(r, g, b)
            E.alert[key] = { r = r, g = g, b = b }
            Changed()
        end)
    swatch:SetPoint("TOPLEFT", x, y)
    refresh[#refresh + 1] = swatch._refreshValue
end

local function Help(parent, x, y, width, text)
    local label = W.Label(parent, W.SMALL_SIZE + 1, T.muted)
    label:SetPoint("TOPLEFT", x, y)
    label:SetWidth(width)
    label:SetText(text)
    return label
end

local function SoundPicker(parent, x, y)
    local paths, names, order = ns.SoundChoices()
    local values, keys = { [NO_SOUND] = TEXT_NO_SOUND }, { NO_SOUND }
    for _, key in ipairs(order) do
        if paths[key] then
            values[key] = names[key]
            keys[#keys + 1] = key
        end
    end
    local dropdown = UI.BuildDropdownControl(parent, SOUND_WIDTH, nil, values, keys,
        function() return E.alert and E.alert.sound or NO_SOUND end,
        function(value)
            E.alert.sound = value
            Changed()
        end)
    dropdown:SetPoint("TOPLEFT", x, y)
    refresh[#refresh + 1] = dropdown._refreshValue
    local play = W.Button(parent, TEXT_PLAY, false, function()
        if E.alert.sound ~= NO_SOUND then Display.PlaySound(E.alert.sound) end
    end)
    play:SetPoint("LEFT", dropdown, "RIGHT", W.GAP, 0)
end

local build = {}

local function Tiles(parent, line, choices, key)
    local y = -line * CELL_HEIGHT - W.LABEL_HEIGHT
    local tiles = {}
    for i, choice in ipairs(choices) do
        local value, text = choice[1], choice[2]
        local tile = W.Button(parent, text, false, function()
            E.Flush()
            E.alert[key] = value
            Changed()
        end)
        tile:SetWidth(CELL_WIDTH)
        tile:SetPoint("TOPLEFT", (i - 1) * (CELL_WIDTH + W.GAP), y)
        tiles[value] = tile
    end
    refresh[#refresh + 1] = function(alert)
        for value, tile in pairs(tiles) do W.Choose(tile, value == alert[key]) end
    end
end

-- Robin's order: how it shows, what sets it off and when, how long it stays, then what it says.
function build.Basics(parent)
    local types = {}
    for i, value in ipairs(TYPES) do types[i] = { value, value } end
    Cell(parent, 0, 0, 4, "SHOW AS")
    Tiles(parent, 0, types, "type")

    Cell(parent, 0, 1, 2, "WHEN IT FIRES")
    Tiles(parent, 1, TRIGGERS, "trigger")
    local fireAt = NumberCell(parent, 2, 1, "FIRE AT (S LEFT ON BAR)", "barLeft", 3)
    NumberCell(parent, 3, 1, "STAYS UP FOR (S)", "lead", 8)
    refresh[#refresh + 1] = function(alert)
        local bar = alert.trigger == "bwbar"
        fireAt:EnableMouse(bar)
        fireAt:SetAlpha(bar and 1 or OFF_ALPHA)
    end

    TextCell(parent, 0, 2, 1, "BIGWIGS KEY",
        function(alert) return alert.bwKey end,
        function(alert, value) alert.bwKey = value end)
    TextCell(parent, 1, 2, 1, "WHICH ONES",
        function(alert) return alert.casts end,
        function(alert, value) alert.casts = value end)
    TextCell(parent, 2, 2, 2, "TEXT: BLANK SHOWS THE ABILITY'S NAME",
        function(alert) return alert.text end,
        function(alert, value) alert.text = value end)

    ToggleCell(parent, 0, 3, 1, "TTS",
        function(alert) return alert.tts end,
        function(alert, value) alert.tts = value end)
    NumberCell(parent, 1, 3, "TTS OR SOUND AT (S LEFT)", "ttsTimer", 5)
    local x, y = Cell(parent, 2, 3, 2, "OR PLAY A SOUND")
    SoundPicker(parent, x, y)

    local help = Help(parent, 0, -4 * CELL_HEIGHT, WIDTH, "")
    refresh[#refresh + 1] = function(alert)
        help:SetText(alert.trigger == "bwmsg" and TEXT_MESSAGE_HELP or TEXT_BAR_HELP)
    end
end

function build.Display(parent)
    TextCell(parent, 0, 0, 1, "SPELL ID: ITS ICON AND NAME",
        function(alert) return alert.spellID end,
        function(alert, value) alert.spellID = tonumber(value) end)
    NumberCell(parent, 1, 0, "STAY UP AFTER (S)", "sticky", 0)
    ToggleCell(parent, 0, 1, 1, "Hide the timer",
        function(alert) return alert.hideTimer end,
        function(alert, value) alert.hideTimer = value end)
    ToggleCell(parent, 1, 1, 1, "Hide the swipe",
        function(alert) return alert.hideSwipe end,
        function(alert, value) alert.hideSwipe = value end)
    ToggleCell(parent, 2, 1, 1, "Icon on bars",
        function(alert) return alert.barIcon end,
        function(alert, value) alert.barIcon = value end)
    OwnColour(parent, 0, 2, "Own colour", "colour", DEFAULT_COLOUR)
    OwnColour(parent, 2, 2, "Own text colour", "ink", DEFAULT_INK)
end

function build.Sound(parent)
    TextCell(parent, 0, 0, 4, "TTS TEXT: BLANK READS THE DISPLAY TEXT",
        function(alert) return alert.say end,
        function(alert, value) alert.say = value end)
    NumberCell(parent, 0, 1, "COUNT DOWN THE LAST (S)", "countdown", 0)
    Help(parent, 0, -2 * CELL_HEIGHT, WIDTH, TEXT_SOUND_HELP)
end

local function LoadCheck(parent, index, top, text, get, set)
    local column, row = (index - 1) % LOAD_COLUMNS, math.floor((index - 1) / LOAD_COLUMNS)
    local toggle = CheckAt(parent, column * (LOAD_WIDTH + W.GAP), top - row * TOGGLE_STEP, LOAD_WIDTH, text, get, set)
    refresh[#refresh + 1] = toggle._refreshValue
end

local function Rows(count)
    return math.ceil(count / LOAD_COLUMNS) * TOGGLE_STEP
end

local function ClassSpecs(classID)
    local specs = {}
    for i = 1, C_SpecializationInfo.GetNumSpecializationsForClassID(classID) do
        local id, name = GetSpecializationInfoForClassID(classID, i)
        if id then specs[#specs + 1] = { id = tostring(id), name = name } end
    end
    return specs
end

local function Heading(parent, y, text)
    local label = W.Label(parent, W.SMALL_SIZE, T.muted)
    label:SetPoint("TOPLEFT", 0, y)
    label:SetText(text)
end

function build.Load(parent)
    loadFrame = parent
    local y = 0
    Heading(parent, y, "ROLES")
    y = y - W.LABEL_HEIGHT
    for i, role in ipairs(ROLES) do
        local key = role[1]
        LoadCheck(parent, i, y, role[2],
            function(alert) return alert.roles[key] end,
            function(alert, value) alert.roles[key] = value or nil end)
    end
    y = y - Rows(#ROLES) - W.GAP
    Heading(parent, y, "CLASSES")
    y = y - W.LABEL_HEIGHT
    local n = 0
    for id = 1, CLASS_IDS do
        local name, file = GetClassInfo(id)
        if name then
            n = n + 1
            LoadCheck(parent, n, y, name,
                function(alert) return alert.classes[file] end,
                function(alert, value)
                    alert.classes[file] = value or nil
                    if value then return end
                    for _, spec in ipairs(ClassSpecs(id)) do alert.specs[spec.id] = nil end
                end)
        end
    end
    y = y - Rows(n) - W.GAP
    Heading(parent, y, "SPECS")
    specTop = y - W.LABEL_HEIGHT
    specNote = Help(parent, 0, specTop, WIDTH, TEXT_SPECS_HELP)
    namesCell = CreateFrame("Frame", nil, parent)
    namesCell:SetSize(WIDTH, CELL_HEIGHT * 2)
    TextCell(namesCell, 0, 0, 4, "CHARACTER NAMES, SEPARATED BY COMMAS",
        function(alert) return alert.names end,
        function(alert, value) alert.names = value end)
    Help(namesCell, 0, -CELL_HEIGHT, WIDTH, TEXT_LOAD_HELP)
end

local function SpecCheck(i)
    local check = specChecks[i]
    if check then return check end
    check = CheckAt(loadFrame, 0, 0, LOAD_WIDTH, "",
        function(alert) return alert.specs[specChecks[i].specID] end,
        function(alert, value) alert.specs[specChecks[i].specID] = value or nil end)
    specChecks[i] = check
    return check
end

local function LayoutSpecs(alert)
    local n = 0
    for id = 1, CLASS_IDS do
        local _, file = GetClassInfo(id)
        if file and alert.classes[file] then
            local colour = RAID_CLASS_COLORS[file]
            for _, spec in ipairs(ClassSpecs(id)) do
                n = n + 1
                local check = SpecCheck(n)
                check.specID = spec.id
                check:ClearAllPoints()
                check:SetPoint("TOPLEFT", ((n - 1) % LOAD_COLUMNS) * (LOAD_WIDTH + W.GAP),
                    specTop - math.floor((n - 1) / LOAD_COLUMNS) * TOGGLE_STEP)
                check.label:SetText(spec.name)
                check.label:SetTextColor(colour.r, colour.g, colour.b)
                check._refreshValue()
                check:Show()
                check.label:Show()
            end
        end
    end
    for i = n + 1, #specChecks do
        specChecks[i]:Hide()
        specChecks[i].label:Hide()
    end
    specNote:SetShown(n == 0)
    namesCell:SetPoint("TOPLEFT", 0, specTop - math.max(Rows(n), TOGGLE_STEP) - W.GAP)
end

local function BuildHead()
    title = W.Label(pane, W.HEAD_SIZE, T.fg)
    title:SetPoint("TOPLEFT")
    sub = W.Label(pane, W.BODY_SIZE, T.muted)
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
    local delete = W.Button(pane, TEXT_DELETE, false, function()
        E.Flush()
        E.onDelete(E.alert)
    end)
    delete:SetPoint("TOPRIGHT")
    local preview = W.Button(pane, TEXT_PREVIEW, false, function()
        E.Flush()
        Display.Show(Alerts.Reminder(E.alert), math.max(1, E.alert.lead))
    end)
    preview:SetPoint("RIGHT", delete, "LEFT", -W.GAP, 0)
    local enabled = W.Label(pane, W.BODY_SIZE, T.fg)
    enabled:SetPoint("RIGHT", preview, "LEFT", -W.GAP * 2, 0)
    enabled:SetText(TEXT_ENABLED)
    local toggle = UI.BuildToggleControl(pane, nil,
        function() return E.alert ~= nil and E.alert.enabled end,
        function(value)
            E.Flush()
            E.alert.enabled = value
            Changed()
        end)
    toggle:SetPoint("RIGHT", enabled, "LEFT", -W.GAP, 0)
    refresh[#refresh + 1] = toggle._refreshValue
end

local function BuildFields()
    local fields = CreateFrame("Frame", nil, pane)
    fields:SetPoint("TOPLEFT", 0, -HEAD_TOP)
    fields:SetSize(WIDTH, CELL_HEIGHT)
    TextCell(fields, 0, 0, 3, "REMINDER NAME",
        function(alert) return alert.name end,
        function(alert, value) alert.name = value ~= "" and value or alert.name end)
    TextCell(fields, 3, 0, 1, "BOSS ID",
        function(alert) return alert.encounterID ~= 0 and alert.encounterID or "" end,
        function(alert, value) alert.encounterID = tonumber(value) or 0 end)

    previewStrip = W.Row(CreateFrame("Frame", nil, pane))
    previewStrip:SetPoint("TOPLEFT", 0, -(HEAD_TOP + CELL_HEIGHT))
    previewStrip:SetSize(WIDTH, PREVIEW_HEIGHT)
    previewStrip:SetClipsChildren(true)
    previewStrip.back:SetColorTexture(T.bg.r, T.bg.g, T.bg.b, 1)
    local label = W.Label(previewStrip, W.SMALL_SIZE, T.muted)
    label:SetPoint("TOPLEFT", W.GAP + 2, -W.GAP)
    label:SetText(TEXT_PREVIEW_LABEL)

    local tabTop = HEAD_TOP + CELL_HEIGHT + PREVIEW_HEIGHT + W.GAP
    local previous
    for i, name in ipairs(TABS) do
        tabButtons[i] = W.Button(pane, name, false, function()
            E.Flush()
            tab = name
            Changed()
        end)
        if previous then
            tabButtons[i]:SetPoint("LEFT", previous, "RIGHT", W.GAP, 0)
        else
            tabButtons[i]:SetPoint("TOPLEFT", 0, -tabTop)
        end
        previous = tabButtons[i]
        tabFrames[i] = CreateFrame("Frame", nil, pane)
        tabFrames[i]:SetPoint("TOPLEFT", 0, -(tabTop + W.BUTTON_HEIGHT + W.GAP * 2))
        tabFrames[i]:SetPoint("BOTTOMRIGHT")
        build[name](tabFrames[i])
    end
end

function E.Build(parent)
    pane = CreateFrame("Frame", nil, parent)
    BuildHead()
    BuildFields()
    return pane
end

function E.Show(alert)
    E.alert = alert
    title:SetText(alert.name:upper())
    sub:SetText(TEXT_SUB:format(E.BossName(alert), alert.group ~= "" and alert.group or alert.type))
    for i, name in ipairs(TABS) do
        W.Choose(tabButtons[i], name == tab)
        tabFrames[i]:SetShown(name == tab)
    end
    for _, fill in ipairs(refresh) do fill(alert) end
    LayoutSpecs(alert)
    Display.Sample(previewStrip, Alerts.Reminder(alert), math.max(1, alert.lead))
end
