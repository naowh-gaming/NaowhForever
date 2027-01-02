-- RuleEditor.lua: the window that makes or edits a section: its name, its rule as conditions or as text, when it is checked, and the items in your bags that fit as you go (Bags.RuleEditor).
local ns = _G.NaowhForever

local Shared = ns.Shared
local Parts, St = Shared.Parts, Shared.Style
local T = ns.THEME
local UI = ns.UI
local B = ns.Bags
local S = B.Settings
local C = B.C
local Rule = B.Rule

local PAGE = "Bags/Settings"
local POSITION = "bagsRuleEditor"
local SPOT = { "CENTER", 0, 0 }
local WIDTH, PAD, GAP = 600, C.PAD, 6
local INNER = WIDTH - 2 * PAD
local BOX_H, ROW_H, LINE_H = 24, 30, 18
local LABEL_W, NAME_W, EXAMPLE_W, MATCH_W, CHECK_W = 110, 260, 130, 180, 260
local FIELD_W, HOW_W, COUNT_W, REMOVE_W = 124, 124, 40, 22
local VALUE_W = INNER - FIELD_W - HOW_W - COUNT_W - REMOVE_W - 4 * GAP
local NUMBER_W, NUMBER_LETTERS = 70, 7
local ICON, ICON_GAP, ICON_ROWS = 32, 4, 2
local ICONS_ACROSS = math.floor((INNER + ICON_GAP) / (ICON + ICON_GAP))
local BUTTON_W, BUTTON_H = 100, 26
local NAME_LETTERS, RULE_LETTERS, VALUE_LETTERS = 40, 1000, 60
local FADED = 0.35
local CONDITIONS_H = Rule.MAX * ROW_H + LINE_H
local HEIGHT = St.WINDOW_HEADER + PAD + 2 * (BOX_H + GAP) + PAD + CONDITIONS_H + GAP + BOX_H + LINE_H + GAP + BOX_H + PAD
    + LINE_H + ICON_ROWS * (ICON + ICON_GAP) + PAD + BUTTON_H + PAD + St.WINDOW_FOOTER
local PICK, FIRST = "", 1

local TEXT_NEW, TEXT_EDIT = ns.L("New Section"), ns.L("Edit Section")
local TEXT_NAME = ns.L("Name")
local TEXT_NAME_HINT = ns.L("What should it be called?")
local TEXT_EXAMPLES = ns.L("Start From...")
local TEXT_EXAMPLES_TIP = ns.L("Fills in a ready-made rule for you to use or change.")
local TEXT_MATCH = ns.L("Items must fit")
local MATCHES = { all = ns.L("All of These"), any = ns.L("Any of These"), none = ns.L("None of These") }
local MATCH_ORDER = { "all", "any", "none" }
local TEXT_ADD = ns.L("Add a Condition")
local TEXT_EMPTY = ns.L("No rule yet: the section holds only what you drop on its name.")
local TEXT_GROUPED = ns.L("This rule is too involved to show as a list. Change it as text below.")
local TEXT_AND = ns.L("and")
local TEXT_PICK = ns.L("Choose...")
local TEXT_REMOVE = ns.L("Remove this condition")
local TEXT_COUNT = ns.L("Fits This Condition")
local TEXT_COUNT_TIP = ns.L("How many stacks in your bags fit this one condition.")
local TEXT_RULE = ns.L("Rule as Text")
local TEXT_RULE_TIP = ns.L("Words, type:herb, ilvl>40, price>50s; & and | combine, ( ) group, ! leaves out.")
local TEXT_CHECK = ns.L("Checked")
local TEXT_CHECK_TIP = ns.L("An item that fits several sections goes to the one checked first, wherever they show.")
local TEXT_FIRST = ns.L("First")
local TEXT_AFTER = ns.L("After %s")
local TEXT_FITS, TEXT_FITS_ONE = ns.L("%d stacks fit."), ns.L("1 stack fits.")
local TEXT_NO_FIT = ns.L("Nothing in your bags fits this right now.")
local TEXT_AHEAD = ns.L("%d go to %s first.")
local TEXT_TAKEN = ns.L("Goes to %s first")
local TEXT_MORE = ns.L("+%d more")
local TEXT_SAVE, TEXT_CREATE, TEXT_CANCEL = ns.L("Save"), ns.L("Create"), ns.L("Cancel")
local TEXT_NEEDS_NAME = ns.L("Give the section a name first.")
local TEXT_NEEDS_RULE = ns.L("Fix the rule's text first.")

local window, nameBox, matchLabel, matchPick, addLink, note, ruleBox, problemLine, checkLabel, checkPick, fitsLine, moreLine, save
local events
local rows, icons = {}, {}
local store, bagsOf, id, text, draft, problem, at, after

local Editor = {}
B.RuleEditor = Editor

local Refresh

local function Trim(value)
    return (value or ""):match("^%s*(.-)%s*$")
end

local function Label(value, above, gap)
    local fs = ns.Font(window, St.TEXT_SIZE, nil, T.muted)
    fs:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -gap)
    fs:SetSize(LABEL_W, BOX_H)
    fs:SetJustifyH("LEFT")
    fs:SetText(value)
    return fs
end

local function Written()
    text = Rule.Write(draft)
    ruleBox:SetText(Rule.Show(text))
    problem = nil
    Refresh()
end

local function Typed(box, userInput)
    if not userInput then return end
    text = Trim(box:GetText())
    draft, problem = Rule.Read(text)
    Refresh()
end

local function Input(row, width, letters)
    local box = ns.NewEditBox(row)
    box:SetSize(width, BOX_H)
    box:SetMaxLetters(letters)
    box:SetScript("OnEnterPressed", box.ClearFocus)
    box:SetScript("OnEscapePressed", box.ClearFocus)
    box:Hide()
    return box
end

local function Unfocus()
    for _, row in ipairs(rows) do
        for _, box in ipairs(row.boxes) do box:ClearFocus() end
    end
end

local function SetValue(row, key, value)
    row.condition[key] = value
    Written()
end

local function NumberBox(row, key)
    local box = Input(row, NUMBER_W, NUMBER_LETTERS)
    box:SetNumeric(true)
    box:SetJustifyH("CENTER")
    box:SetScript("OnTextChanged", function(self, userInput)
        if userInput then SetValue(row, key, tonumber(self:GetText())) end
    end)
    return box
end

local function MoneyBox(row, key)
    local box = Parts.MoneyBox(row, function(_, copper) SetValue(row, key, copper) end)
    box:Hide()
    return box
end

local function FillTypes(root, row)
    local function Choose(value)
        row.value:Pick(value)
    end
    for _, kind in ipairs(Rule.Types()) do
        if #kind.kinds == 0 then
            root:CreateButton(kind.text, function() Choose(kind.value) end)
        else
            local menu = root:CreateButton(kind.text)
            menu:CreateButton(ns.L("Any %s", kind.text), function() Choose(kind.value) end)
            menu:CreateDivider()
            for _, sub in ipairs(kind.kinds) do menu:CreateButton(sub.short, function() Choose(sub.value) end) end
        end
    end
end

local function PickBox(row)
    local pick
    pick = UI.BuildDropdownControl(row, VALUE_W, nil, {}, {}, function()
        local value = row.condition and row.condition.value
        return value == nil and PICK or value
    end, function(value) SetValue(row, "value", value) end)
    function pick:Pick(value)
        self._set(value)
        self._refreshLabel()
    end
    pick:Hide()
    return pick
end

local function FieldChanged(row, field)
    if field == row.condition.field then return end
    Unfocus()
    draft[row.index] = Rule.New(field)
    Written()
end

local function Remove(row)
    Unfocus()
    table.remove(draft, row.index)
    Written()
end

local function CountEnter(count)
    GameTooltip:SetOwner(count, "ANCHOR_TOP")
    GameTooltip:SetText(TEXT_COUNT)
    GameTooltip:AddLine(TEXT_COUNT_TIP, 1, 1, 1, true)
    GameTooltip:Show()
end

local function NewRow(index)
    local row = CreateFrame("Frame", nil, window)
    row:SetSize(INNER, ROW_H)
    row.index = index
    local names, order = {}, {}
    for i, field in ipairs(Rule.FIELDS) do names[field.id], order[i] = field.text, field.id end
    row.field = UI.BuildDropdownControl(row, FIELD_W, nil, names, order,
        function() return row.condition and row.condition.field end, function(field) FieldChanged(row, field) end)
    row.field:SetPoint("LEFT")
    row.how = UI.BuildDropdownControl(row, HOW_W, nil, Rule.HOWS, {},
        function() return row.condition and row.condition.how end, function(how)
            Unfocus()
            Rule.SetHow(row.condition, how)
            Written()
        end)
    row.how:SetPoint("LEFT", row.field, "RIGHT", GAP, 0)
    row.value = PickBox(row)
    row.words = Input(row, VALUE_W, VALUE_LETTERS)
    row.words:SetScript("OnTextChanged", function(self, userInput)
        if userInput then SetValue(row, "value", Trim(self:GetText())) end
    end)
    row.low, row.high = NumberBox(row, "value"), NumberBox(row, "high")
    row.lowMoney, row.highMoney = MoneyBox(row, "value"), MoneyBox(row, "high")
    row.boxes = { row.words, row.low, row.high }
    for _, money in ipairs({ row.lowMoney, row.highMoney }) do
        for _, box in ipairs(money.boxes) do row.boxes[#row.boxes + 1] = box end
    end
    row.between = ns.Font(row, St.TEXT_SIZE, nil, T.muted)
    row.between:SetText(TEXT_AND)
    row.remove = ns.Button(row, "x", REMOVE_W, REMOVE_W, function() Remove(row) end)
    row.remove:SetPoint("RIGHT")
    ns.Tooltip(row.remove, TEXT_REMOVE)
    row.count = CreateFrame("Frame", nil, row)
    row.count:SetSize(COUNT_W, BOX_H)
    row.count:SetPoint("RIGHT", row.remove, "LEFT", -GAP, 0)
    row.count.text = ns.Font(row.count, St.SMALL_SIZE, nil, T.muted)
    row.count.text:SetPoint("CENTER")
    row.count:EnableMouse(true)
    row.count:SetScript("OnEnter", CountEnter)
    row.count:SetScript("OnLeave", GameTooltip_Hide)
    return row
end

local function Fill(box, value, kind)
    if box:HasFocus() then return end
    if kind == "money" then box:SetAmount(value or 0) else box:SetText(value or "") end
end

local function PlaceValue(row, first, second)
    for _, part in ipairs({ row.value, row.words, row.low, row.high, row.lowMoney, row.highMoney }) do
        part:SetShown(part == first or part == second)
    end
    row.between:SetShown(second ~= nil)
    first:SetPoint("LEFT", row.how, "RIGHT", GAP, 0)
    if not second then return end
    row.between:SetPoint("LEFT", first, "RIGHT", GAP, 0)
    second:SetPoint("LEFT", row.between, "RIGHT", GAP, 0)
end

local function PaintValue(row)
    local condition = row.condition
    local input, between = Rule.Input(condition), condition.how == "between"
    if input == "choice" then
        local values, order = Rule.Choices(condition.field)
        values[PICK] = TEXT_PICK
        row.value._values, row.value._order = values, order
        row.value._menuFill = condition.field == "type" and function(root) FillTypes(root, row) end or nil
        PlaceValue(row, row.value)
        row.value._refreshLabel()
    elseif input == "text" then
        Fill(row.words, condition.value)
        PlaceValue(row, row.words)
    elseif input == "number" then
        Fill(row.low, condition.value)
        Fill(row.high, condition.high)
        PlaceValue(row, row.low, between and row.high or nil)
    else
        row.lowMoney:ShowCopper(not between)
        row.highMoney:ShowCopper(false)
        Fill(row.lowMoney, condition.value, "money")
        Fill(row.highMoney, condition.high, "money")
        PlaceValue(row, row.lowMoney, between and row.highMoney or nil)
    end
end

local function PaintRow(row, condition, count)
    row.condition = condition
    row.how._order = Rule.Field(condition.field).hows
    row.field._refreshLabel()
    row.how._refreshLabel()
    PaintValue(row)
    row.count.text:SetText(count or "")
    local color = count == 0 and St.WARN_RGB or T.muted
    row.count.text:SetTextColor(color.r, color.g, color.b)
    row:Show()
end

local function PaintConditions(counts)
    local shown = draft and #draft or 0
    for i = 1, shown do
        if not rows[i] then
            rows[i] = NewRow(i)
            rows[i]:SetPoint("TOPLEFT", matchLabel, "BOTTOMLEFT", 0, -PAD - (i - 1) * ROW_H)
        end
        PaintRow(rows[i], draft[i], counts[i])
    end
    for i = shown + 1, #rows do rows[i]:Hide() end
    matchPick:SetShown(draft ~= nil)
    matchLabel:SetAlpha(draft and 1 or 0)
    if draft then matchPick._refreshLabel() end
    addLink:SetShown(draft ~= nil and shown < Rule.MAX)
    addLink:SetPoint("TOPLEFT", matchLabel, "BOTTOMLEFT", 0, -PAD - shown * ROW_H)
    note:SetText(not draft and not problem and TEXT_GROUPED or shown == 0 and not problem and TEXT_EMPTY or "")
    note:SetPoint("TOPLEFT", matchLabel, "BOTTOMLEFT", 0, -PAD - (draft and ROW_H or 0))
end

local function IconEnter(icon)
    local item = icon.item
    GameTooltip:SetOwner(icon, "ANCHOR_TOP")
    GameTooltip:SetHyperlink(item.link)
    if item.other then
        GameTooltip:AddLine(TEXT_TAKEN:format(store.Name(item.other)), St.WARN_RGB.r, St.WARN_RGB.g, St.WARN_RGB.b, true)
    end
    GameTooltip:Show()
end

local function NewIcon(i)
    local icon = Parts.ItemIcon(window, ICON)
    local col, line = (i - 1) % ICONS_ACROSS, math.floor((i - 1) / ICONS_ACROSS)
    icon:SetPoint("TOPLEFT", fitsLine, "BOTTOMLEFT", col * (ICON + ICON_GAP), -ICON_GAP - line * (ICON + ICON_GAP))
    icon.count = ns.Font(icon, St.SMALL_SIZE, "OUTLINE", T.fg)
    icon.count:SetPoint("BOTTOMRIGHT", -C.MARK_IN, C.MARK_IN)
    icon:EnableMouse(true)
    icon:SetScript("OnEnter", IconEnter)
    icon:SetScript("OnLeave", GameTooltip_Hide)
    return icon
end

local function PaintIcons(items)
    local room = ICONS_ACROSS * ICON_ROWS
    for i = 1, math.min(#items, room) do
        local icon, item = icons[i] or NewIcon(i), items[i]
        icons[i], icon.item = icon, item
        icon.texture:SetTexture(C_Item.GetItemIconByID(item.id))
        icon.texture:SetDesaturated(item.other ~= nil)
        icon:SetAlpha(item.other and FADED or 1)
        icon.count:SetText(item.count > 1 and item.count or "")
        icon:Show()
    end
    for i = #items + 1, #icons do icons[i]:Hide() end
    moreLine:SetText(#items > room and TEXT_MORE:format(#items - room) or "")
end

local function PaintFound(found)
    if text == "" or problem then
        fitsLine:SetText("")
        return PaintIcons({})
    end
    if found.stacks == 0 then
        fitsLine:SetText(TEXT_NO_FIT)
        return PaintIcons({})
    end
    local line = found.stacks == 1 and TEXT_FITS_ONE or TEXT_FITS:format(found.stacks)
    for _, other in ipairs(found.ahead) do
        line = line .. " " .. TEXT_AHEAD:format(found.ahead[other], store.Name(other))
    end
    fitsLine:SetText(line)
    PaintIcons(found.items)
end

local function PaintCheck()
    local others = store.CheckOthers(id)
    local shown = #others > 0 and text ~= "" and not problem
    checkLabel:SetShown(shown)
    checkPick:SetShown(shown)
    if not shown then return end
    local values, order = { [FIRST] = TEXT_FIRST }, { FIRST }
    for i, other in ipairs(others) do
        values[i + 1], order[i + 1] = TEXT_AFTER:format(store.Name(other)), i + 1
    end
    checkPick._values, checkPick._order = values, order
    checkPick._refreshLabel()
end

local function PickCheck(place)
    at, after = place, place == FIRST and FIRST or store.CheckOthers(id)[place - 1]
    Refresh()
end

local function CheckPlace()
    if after == FIRST then return FIRST end
    for i, other in ipairs(store.CheckOthers(id)) do
        if other == after then return i + 1 end
    end
    after = nil
    return store.CheckAt(id)
end

local function Blocked()
    if Trim(nameBox:GetText()) == "" then return TEXT_NEEDS_NAME end
    return problem and TEXT_NEEDS_RULE or nil
end

local function PaintSave()
    local open = Blocked() == nil
    save:SetEnabled(open)
    if not ns.foreverSkin then save:SetAlpha(open and 1 or FADED) end
end

function Refresh()
    local found = Rule.Try(text, draft, bagsOf(), store, id, at)
    PaintConditions(found.counts)
    problemLine:SetText(problem or "")
    PaintCheck()
    PaintFound(found)
    PaintSave()
    B.trial = not problem and Shared.Search.Matcher(text) or nil
    B.Layout.DimAll()
end

local function Save()
    if Blocked() then return end
    local owner, section, place, rule = store, id, at, text
    local name = Trim(nameBox:GetText())
    window:Hide()
    if section then
        if name ~= owner.Name(section) then owner.Rename(section, name) end
        if rule ~= owner.Rule(section) then owner.SetRule(section, rule) end
    else
        section = owner.Add(name, rule)
    end
    owner.SetCheck(section, place)
end

local function UseExample(example)
    Unfocus()
    if Trim(nameBox:GetText()) == "" then nameBox:SetText(example.name) end
    text = example.text
    draft, problem = Rule.Read(text)
    ruleBox:SetText(Rule.Show(text))
    Refresh()
end

local function OpenExamples(button)
    ns.ContextMenu(button, function(_, root)
        for _, example in ipairs(Rule.Examples()) do
            root:CreateButton(example.name, function() UseExample(example) end)
        end
    end, true)
end

local function AddCondition()
    draft[#draft + 1] = Rule.New(Rule.FIELDS[1].id)
    Refresh()
end

local function OnShow()
    events:RegisterEvent("BAG_UPDATE_DELAYED")
end

local function OnHide()
    events:UnregisterAllEvents()
    B.trial = nil
    B.Layout.DimAll()
end

local function BuildName()
    local label = ns.Font(window, St.TEXT_SIZE, nil, T.muted)
    label:SetPoint("TOPLEFT", PAD, -(St.WINDOW_HEADER + PAD))
    label:SetSize(LABEL_W, BOX_H)
    label:SetJustifyH("LEFT")
    label:SetText(TEXT_NAME)
    nameBox = ns.NewEditBox(window)
    nameBox:SetSize(NAME_W, BOX_H)
    nameBox:SetMaxLetters(NAME_LETTERS)
    nameBox:SetPoint("LEFT", label, "RIGHT", GAP, 0)
    nameBox.hint = ns.Font(nameBox, St.TEXT_SIZE, nil, T.muted)
    nameBox.hint:SetPoint("LEFT", GAP, 0)
    nameBox.hint:SetText(TEXT_NAME_HINT)
    nameBox:SetScript("OnTextChanged", function(self)
        self.hint:SetShown(self:GetText() == "")
        PaintSave()
    end)
    nameBox:SetScript("OnEnterPressed", Save)
    nameBox:SetScript("OnEscapePressed", nameBox.ClearFocus)
    local example = ns.Button(window, TEXT_EXAMPLES, EXAMPLE_W, BOX_H)
    example:SetScript("OnClick", OpenExamples)
    example:SetPoint("TOPRIGHT", -PAD, -(St.WINDOW_HEADER + PAD))
    ns.Tooltip(example, TEXT_EXAMPLES, TEXT_EXAMPLES_TIP)
    return label
end

local function BuildConditions(above)
    local label = Label(TEXT_MATCH, above, GAP)
    matchPick = UI.BuildDropdownControl(window, MATCH_W, nil, MATCHES, MATCH_ORDER,
        function() return draft and draft.match end, function(match)
            draft.match = match
            Written()
        end)
    matchLabel = label
    matchPick:SetPoint("LEFT", label, "RIGHT", GAP, 0)
    addLink = Parts.Link(window, AddCondition)
    Parts.SetLink(addLink, TEXT_ADD)
    note = ns.Font(window, St.SMALL_SIZE, nil, T.muted)
    note:SetWidth(INNER)
    note:SetJustifyH("LEFT")
    return label
end

local function BuildText(above)
    local label = Label(TEXT_RULE, above, PAD + CONDITIONS_H + GAP)
    ruleBox = ns.NewEditBox(window)
    ruleBox:SetPoint("LEFT", label, "RIGHT", GAP, 0)
    ruleBox:SetPoint("RIGHT", window, "RIGHT", -PAD, 0)
    ruleBox:SetHeight(BOX_H)
    ruleBox:SetMaxLetters(RULE_LETTERS)
    ruleBox:SetScript("OnTextChanged", Typed)
    ruleBox:SetScript("OnEnterPressed", ruleBox.ClearFocus)
    ruleBox:SetScript("OnEscapePressed", ruleBox.ClearFocus)
    ns.Tooltip(ruleBox, TEXT_RULE, TEXT_RULE_TIP)
    problemLine = ns.Font(window, St.SMALL_SIZE, nil, St.WARN_RGB)
    problemLine:SetPoint("TOPLEFT", ruleBox, "BOTTOMLEFT", 0, -C.MARK_IN)
    problemLine:SetPoint("RIGHT", ruleBox)
    problemLine:SetJustifyH("LEFT")
    problemLine:SetWordWrap(false)
    return label
end

local function BuildFound(above)
    checkLabel = Label(TEXT_CHECK, above, LINE_H + GAP)
    checkPick = UI.BuildDropdownControl(window, CHECK_W, nil, {}, {}, function() return at end, PickCheck)
    checkPick:SetPoint("LEFT", checkLabel, "RIGHT", GAP, 0)
    ns.Tooltip(checkPick, TEXT_CHECK, TEXT_CHECK_TIP)
    fitsLine = ns.Font(window, St.TEXT_SIZE, nil, T.fg)
    fitsLine:SetPoint("TOPLEFT", checkLabel, "BOTTOMLEFT", 0, -PAD)
    fitsLine:SetSize(INNER, LINE_H)
    fitsLine:SetJustifyH("LEFT")
    fitsLine:SetWordWrap(false)
    moreLine = ns.Font(window, St.SMALL_SIZE, nil, T.muted)
    moreLine:SetPoint("BOTTOMLEFT", PAD, St.WINDOW_FOOTER + PAD + (BUTTON_H - LINE_H) / 2)
end

local function Build()
    window = Parts.Window(WIDTH, HEIGHT, POSITION, SPOT)
    window.backdrop:Paint(1)
    B.Themes.Paint(window)
    Parts.TitleBar(window, TEXT_NEW, "", PAGE)
    Parts.FooterBrand(window, PAGE)
    BuildFound(BuildText(BuildConditions(BuildName())))
    save = ns.Button(window, TEXT_SAVE, BUTTON_W, BUTTON_H, Save)
    ns.PrimaryButton(save, St.ON_ACCENT_RGB)
    save:SetPoint("BOTTOMRIGHT", -PAD, St.WINDOW_FOOTER + PAD)
    save:SetMotionScriptsWhileDisabled(true)
    local cancel = ns.Button(window, TEXT_CANCEL, BUTTON_W, BUTTON_H, function() window:Hide() end)
    cancel:SetPoint("RIGHT", save, "LEFT", -GAP, 0)
    events = CreateFrame("Frame")
    events:SetScript("OnEvent", Refresh)
    window:HookScript("OnShow", OnShow)
    window:HookScript("OnHide", OnHide)
end

local function Open(owner, bags, section)
    if not window then Build() end
    window:Hide()
    store, bagsOf, id = owner, bags, section
    text = section and owner.Rule(section) or ""
    at, after = owner.CheckAt(section), nil
    draft, problem = Rule.Read(text)
    window.title:SetText(section and TEXT_EDIT or TEXT_NEW)
    local action = section and TEXT_SAVE or TEXT_CREATE
    ns.SetButtonText(save, action)
    ns.Tooltip(save, action, Blocked)
    nameBox:SetText(section and owner.Name(section) or "")
    ruleBox:SetText(Rule.Show(text))
    ruleBox:SetCursorPosition(0)
    window:SetScale(ns.UIScale(window) * S.Get("scale"))
    window:Show()
    if draft and #draft == 0 then draft[1] = Rule.New(Rule.FIELDS[1].id) end
    Refresh()
    if not section then nameBox:SetFocus() end
end

local function TypeBags()
    local bags = {}
    for _, bag in ipairs(B.Window.Bags()) do bags[#bags + 1] = bag end
    if B.BankWindow.IsOpen() then
        for _, bag in ipairs(B.BankWindow.Bags()) do bags[#bags + 1] = bag end
    end
    return bags
end

local BAGS = { bags = B.Window.Bags, bank = B.BankWindow.Bags }

function Editor.Type(kind, section)
    Open(B.Categories.For(kind), B.TypeKind("bank") == "bank" and BAGS[kind] or TypeBags, section)
end

function Editor.Bag(kind, section)
    Open(B.Sections.For(kind), BAGS[kind], section)
end

S.OnChange(function(key)
    if not (window and window:IsShown()) then return end
    if key == "bankView" or id and not store.Exists(id) then return window:Hide() end
    at = CheckPlace()
    Refresh()
end)

ns.OnApply(function()
    if window then window:Hide() end
end)
