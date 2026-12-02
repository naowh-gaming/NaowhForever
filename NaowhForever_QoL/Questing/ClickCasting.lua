-- ClickCasting.lua: Click Casting Button, a button under the spellbook that opens the game's Click Casting window, out of combat.
local ns = _G.NaowhForever

local S = ns.QoLSettings

local BOOK_ADDON = "Blizzard_PlayerSpells"
local BUTTON_W, BUTTON_H = 120, 26
local BUTTON_X, BUTTON_Y = 22, 2
local CARD_ORDER = 42
local PAGE = "QoL/XP"
local TEXT_BUTTON = "Click Casting"
local TEXT_TIP = ns.L("Opens the game's Click Casting window.")
local TEXT_MISSING = ns.L("Click Casting is not available in this client")

local button
local hookAsked
local events = CreateFrame("Frame")

local function Command()
    return SlashCmdList.CLICKCASTING and SLASH_CLICKCASTING1
end

local function On()
    return S.Get("enabled") and S.Get("clickCastButton") and not ns.GamepadStandDown() and Command()
end

local function Hide()
    if not button then return end
    button:Hide()
    button:ClearAllPoints()
end

local function Build()
    button = ns.Button(UIParent, TEXT_BUTTON, BUTTON_W, BUTTON_H, nil, "SecureActionButtonTemplate")
    button:SetFrameStrata("DIALOG")
    button:RegisterForClicks("LeftButtonUp", "LeftButtonDown")
    button:SetAttribute("useOnKeyDown", false)
    button:SetAttribute("type", "macro")
    button:SetAttribute("macrotext", Command())
    ns.Tooltip(button, ns.L(TEXT_BUTTON), TEXT_TIP)
end

local function Update()
    if InCombatLockdown() then return end
    local book = PlayerSpellsFrame
    if not (On() and book and book.SpellBookFrame:IsVisible()) then return Hide() end
    if not button then Build() end
    button:ClearAllPoints()
    button:SetPoint("TOPRIGHT", book, "BOTTOMRIGHT", -BUTTON_X, BUTTON_Y)
    button:Show()
end

local function OnEvent(_, event)
    if event == "PLAYER_REGEN_DISABLED" then return Hide() end
    Update()
end

local function HookBook()
    local book = PlayerSpellsFrame.SpellBookFrame
    book:HookScript("OnShow", Update)
    book:HookScript("OnHide", Update)
    Update()
end

local function Apply()
    if not On() then
        events:UnregisterAllEvents()
        return Update()
    end
    events:RegisterEvent("PLAYER_REGEN_DISABLED")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    if hookAsked then return Update() end
    hookAsked = true
    EventUtil.ContinueOnAddOnLoaded(BOOK_ADDON, HookBook)
end

events:SetScript("OnEvent", OnEvent)

hooksecurefunc(S, "Set", function(key)
    if key == "enabled" or key == "clickCastButton" then Apply() end
end)
ns.OnApply(Apply)

local function SwitchWhy()
    if not Command() then return TEXT_MISSING end
    return ns.GamepadWhy()
end

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", Apply)

ns.Shared.Settings.Page(PAGE, S):Card({
    id = "clickCastButton", name = "Click Casting Button", order = CARD_ORDER, switch = "clickCastButton",
    switchWhy = SwitchWhy,
    help = "A button under the spellbook that opens the game's Click Casting window.",
})
