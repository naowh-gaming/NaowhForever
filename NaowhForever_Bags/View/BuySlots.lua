-- BuySlots.lua: Buy Slots passed on to the game's own purchase button, and the question it asks in the NF look.
local ns = _G.NaowhForever

local B = ns.Bags
local T = ns.THEME

local TEMPLATE = "InsecureActionButtonTemplate"
local WHICH = "CONFIRM_BUY_BANK_TAB"
local PAD_KEYS = { PAD1 = "LeftButton" }
local HIDDEN, SHOWN = 0, 1
local HOVER_ALPHA = 0.18
local BUTTONS = { "Button1", "Button2" }
local BUTTON_ART = { "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture" }

local looks = {}

local BuySlots = { TEMPLATE = TEMPLATE }
B.BuySlots = BuySlots

local function GameButton()
    local panel = BankFrame and BankFrame:IsShown() and BankFrame.BankPanel
    if not panel or InCombatLockdown() then return nil end
    if BankFrame:GetActiveBankType() ~= B.BankWindow.Type() then return nil end
    return panel.PurchaseButton:IsShown() and panel.PurchaseButton or nil
end

local function PreClick(button)
    local game = GameButton()
    button.passed = game ~= nil
    button:SetAttribute("clickbutton", game)
end

local function PostClick(button)
    if not button.passed then B.BankWindow.BuySlots() end
end

function BuySlots.Wire(button)
    button:SetAttribute("type", "click")
    button:SetAttribute("useOnKeyDown", false)
    button:RegisterForClicks("LeftButtonUp")
    button:SetScript("PreClick", PreClick)
    button:SetScript("PostClick", PostClick)
    button.padSecure = PAD_KEYS
    return button
end

local function ButtonLook(button)
    local look = { button:CreateTexture(nil, "BACKGROUND"), button:CreateTexture(nil, "HIGHLIGHT") }
    for _, texture in ipairs(look) do texture:SetAllPoints() end
    look[1]:SetColorTexture(T.bg.r, T.bg.g, T.bg.b, SHOWN)
    look[2]:SetColorTexture(T.accent.r, T.accent.g, T.accent.b, HOVER_ALPHA)
    look[#look + 1] = ns.Border(button, T.line)._frame
    return look
end

local function NewLook(dialog)
    local look = { skin = CreateFrame("Frame", nil, dialog.BG), art = { dialog.BG.Top, dialog.BG.Bottom }, parts = {} }
    look.skin:SetAllPoints()
    ns.DialogSurface(look.skin, T.panel, SHOWN)
    ns.Border(look.skin)
    look.parts[1] = look.skin
    for _, key in ipairs(BUTTONS) do
        local button = dialog.ButtonContainer[key]
        for _, part in ipairs(ButtonLook(button)) do look.parts[#look.parts + 1] = part end
        for _, getter in ipairs(BUTTON_ART) do look.art[#look.art + 1] = button[getter](button) end
    end
    return look
end

local function SetLook(look, on)
    for _, part in ipairs(look.parts) do part:SetShown(on) end
    for _, art in ipairs(look.art) do art:SetAlpha(on and HIDDEN or SHOWN) end
end

local function OnDialogHide(dialog)
    SetLook(looks[dialog], false)
end

local function OnPopup(which)
    if which ~= WHICH or ns.foreverSkin or not B.BankWindow.IsOpen() then return end
    local dialog = StaticPopup_FindVisible(WHICH)
    if not dialog then return end
    if not looks[dialog] then
        looks[dialog] = NewLook(dialog)
        dialog:HookScript("OnHide", OnDialogHide)
    end
    looks[dialog].skin:SetFrameLevel(dialog:GetFrameLevel())
    SetLook(looks[dialog], true)
end

hooksecurefunc("StaticPopup_Show", OnPopup)
