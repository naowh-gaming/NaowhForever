-- QuickBar.lua: Quick Actions, a button per spell that uses up bag items: each click does the next one, or the one you point at (Bags.QuickBar).
local ns = _G.NaowhForever

local B = ns.Bags
local S = B.Settings
local C = B.C
local T = ns.THEME
local Quick, Layout, Button = B.Quick, B.Layout, B.Button

local TEMPLATE = "InsecureActionButtonTemplate"
local NAME = "NaowhForeverBagsQuick%d"
local MACRO = "/stopspelltarget\n/cast %s"
local BUTTON_W, BUTTON_H = 120, 22
local OVER_LEVEL = 10
local EMPTY_ALPHA = 0.55
local PAD_KEYS = { PAD1 = "LeftButton" }
local TEXT_COUNT = ns.L("%s (%d)")
local TEXT_PICKING = ns.L("Picking: %s")
local TEXT_NEXT = ns.L("Next: %s")
local TEXT_NOTHING = ns.L("Nothing left in your bags.")
local TEXT_CLICK = ns.L("Each click does one item, as the game needs a click for every one.")
local TEXT_PICK = ns.L("Right-click to choose the items yourself.")
local TEXT_PICK_ONE = ns.L("Click: %s")
local TEXT_STOP = ns.L("Right-click to stop choosing.")
local TEXT_COMBAT = ns.L("Quick Actions don't work in combat.")
local TEXT_REFUSED = ns.L("The game refused %s. Right-click or press Escape to cancel the item cursor.")

local buttons, row, seen = {}, {}, {}
local bar, over, events, picking, hovered, held

local QuickBar = {}
B.QuickBar = QuickBar

local function Name(action)
    return C_Spell.GetSpellName(action.spell)
end

local function Lit(bag, slot)
    return Quick.At(hovered or picking, bag, slot) ~= nil
end

local function Light()
    B.pick = (hovered or picking) and Lit or nil
    Layout.DimAll()
end

local function Label(button)
    local action = button.action
    local text = picking == action and TEXT_PICKING:format(Name(action)) or TEXT_COUNT:format(Name(action), #action.items)
    button.label:SetText(text)
end

local function Pick(action)
    picking = action
    if action then events:RegisterEvent("PLAYER_REGEN_DISABLED") else events:UnregisterAllEvents() end
    over:Hide()
    for _, button in ipairs(buttons) do Label(button) end
    Light()
end

local function Aim(button, action, r)
    if r and Quick.Casting(action) then r = nil end
    button.aimed = r
    button:SetAttribute("type1", r and "macro" or nil)
    button:SetAttribute("macrotext1", r and MACRO:format(Name(action)) or nil)
    button:SetAttribute("target-bag1", r and r.bag or nil)
    button:SetAttribute("target-slot1", r and r.slot or nil)
end

local function Clicked(button)
    if InCombatLockdown() then return ns.Print(TEXT_COMBAT) end
    local r = button.aimed
    if not r then return end
    Aim(button, button.action or picking, nil)
    Quick.Tried(r)
    if SpellIsTargeting() then ns.Print(TEXT_REFUSED:format(r.link)) end
end

local function Enter(button)
    local action = button.action
    hovered = action
    Light()
    local r = Quick.Next(action)
    GameTooltip:SetOwner(button, "ANCHOR_TOP")
    GameTooltip:SetText(Name(action))
    GameTooltip:AddLine(r and TEXT_NEXT:format(r.link) or TEXT_NOTHING, 1, 1, 1)
    GameTooltip:AddLine(TEXT_CLICK, T.muted.r, T.muted.g, T.muted.b, true)
    GameTooltip:AddLine(picking == action and TEXT_STOP or TEXT_PICK, T.muted.r, T.muted.g, T.muted.b, true)
    GameTooltip:Show()
end

local function Leave()
    hovered = nil
    Light()
    GameTooltip:Hide()
    if held then B.Window.Refresh() end
end

local function PreClick(button, mouse)
    if mouse ~= "LeftButton" or InCombatLockdown() then return end
    Quick.Scan()
    Aim(button, button.action, Quick.Next(button.action))
end

local function PostClick(button, mouse)
    if mouse == "LeftButton" then
        Clicked(button)
    elseif InCombatLockdown() then
        return ns.Print(TEXT_COMBAT)
    else
        Pick(picking ~= button.action and button.action or nil)
    end
    if GameTooltip:IsOwned(button) then Enter(button) end
end

local function Selected()
    local r = picking and Quick.At(picking, over.bag, over.slot)
    if r and r.guid == over.guid then return r end
end

local function OverPreClick(_, mouse)
    if mouse ~= "LeftButton" or InCombatLockdown() then return end
    Quick.Scan()
    local r = Selected()
    Aim(over, picking, r)
    if not r then over:Hide() end
end

local function OverPostClick(_, mouse)
    if mouse == "RightButton" then Pick(nil) else Clicked(over) end
end

local function OverEnter()
    GameTooltip:SetOwner(over, "ANCHOR_RIGHT")
    GameTooltip:SetBagItem(over.bag, over.slot)
    GameTooltip:AddLine(TEXT_PICK_ONE:format(Name(picking)), T.accent.r, T.accent.g, T.accent.b)
    GameTooltip:AddLine(TEXT_STOP, T.muted.r, T.muted.g, T.muted.b)
    GameTooltip:Show()
end

local function OverLeave()
    GameTooltip:Hide()
    over:Hide()
end

local function Wire(button, pre, post)
    button:SetAttribute("useOnKeyDown", false)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:SetScript("PreClick", pre)
    button:SetScript("PostClick", post)
end

local function Build(window)
    bar = CreateFrame("Frame", nil, window)
    bar:SetHeight(C.TOOL_H)
    for i, action in ipairs(Quick.ACTIONS) do
        local button = ns.Button(bar, "", BUTTON_W, BUTTON_H, nil, TEMPLATE, NAME:format(i))
        button.action, button.padSecure = action, PAD_KEYS
        Wire(button, PreClick, PostClick)
        button:HookScript("OnEnter", Enter)
        button:HookScript("OnLeave", Leave)
        buttons[i] = button
    end
    over = CreateFrame("Button", nil, window, TEMPLATE)
    Wire(over, OverPreClick, OverPostClick)
    over:SetScript("OnEnter", OverEnter)
    over:SetScript("OnLeave", OverLeave)
    over:Hide()
    events = CreateFrame("Frame")
    events:SetScript("OnEvent", function() Pick(nil) end)
end

local function Hover(button)
    if not picking then return end
    local bag, slot = button:GetParent():GetID(), button:GetID()
    local r = Quick.At(picking, bag, slot)
    if not r then return end
    over.bag, over.slot, over.guid = bag, slot, r.guid
    over:ClearAllPoints()
    over:SetAllPoints(button)
    over:SetFrameLevel(button:GetFrameLevel() + OVER_LEVEL)
    over:Show()
end

Button.OnHover(Hover)

local function Arrange()
    local x = 0
    for _, button in ipairs(buttons) do
        if #button.action.items > 0 and not seen[button] then
            seen[button] = true
            row[#row + 1] = button
        end
        button:SetShown(seen[button] == true)
    end
    for _, button in ipairs(row) do
        Label(button)
        button:SetAlpha(#button.action.items > 0 and 1 or EMPTY_ALPHA)
        button:ClearAllPoints()
        button:SetPoint("LEFT", x, 0)
        x = x + button:GetWidth() + C.BAR_GAP
    end
    bar:SetWidth(math.max(x, 1))
    return x > 0
end

function QuickBar.Update(window, bottom)
    if not S.Get("quickActions") then
        QuickBar.Reset()
        return 0
    end
    if not InCombatLockdown() then
        if not bar then Build(window) end
        Quick.Scan()
    end
    if not bar then return 0 end
    local shown = Arrange()
    bar:SetShown(shown)
    bar:SetPoint("BOTTOMLEFT", C.BAG_PAD, bottom)
    if over:IsShown() and not Selected() then
        Aim(over, picking, nil)
        over:Hide()
    end
    if hovered or picking then Layout.DimAll() end
    for _, button in ipairs(buttons) do
        if GameTooltip:IsOwned(button) then Enter(button) end
    end
    return shown and C.TOOL_H or 0
end

function QuickBar.Hold(height, window)
    held = bar ~= nil and bar:IsShown() and bar:IsMouseOver() and height < window:GetHeight()
    return held and window:GetHeight() or height
end

function QuickBar.Reset()
    if not bar then return end
    wipe(seen)
    wipe(row)
    hovered, held = nil, nil
    if picking or B.pick then Pick(nil) end
    bar:Hide()
end
