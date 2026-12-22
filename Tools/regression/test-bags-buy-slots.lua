-- Run with Lua 5.1 from the repository root. Buy Slots presses the game's own purchase button and themes its question.
local made, hooks, fellBack = {}, {}, 0
local methods = {}
local function New(parent)
    local f = setmetatable({ parent = parent, shown = true, alpha = 1, scripts = {}, attributes = {}, level = 1 }, { __index = methods })
    made[#made + 1] = f
    return f
end
function methods:SetAttribute(k, v) self.attributes[k] = v end
function methods:SetScript(k, fn) self.scripts[k] = fn end
function methods:HookScript(k, fn) assert(not self.scripts[k], "hooked twice"); self.scripts[k] = fn end
function methods:CreateTexture() return New(self) end
function methods:SetShown(on) self.shown = on end
function methods:IsShown() return self.shown end
function methods:SetAlpha(a) self.alpha = a end
function methods:SetFrameLevel(l) self.level = l end
function methods:GetFrameLevel() return self.level end
function methods:RegisterForClicks(...) self.clicks = { ... } end
for _, key in ipairs({ "SetAllPoints", "SetColorTexture" }) do methods[key] = function() end end
for _, key in ipairs({ "Normal", "Pushed", "Highlight" }) do
    methods["Get" .. key .. "Texture"] = function(self)
        self[key] = self[key] or New(self)
        return self[key]
    end
end

local CHARACTER, ACCOUNT = 0, 2
local fighting, gameType, windowType, open = false, CHARACTER, CHARACTER, true
local purchase = New()
local bank = New()
bank.BankPanel = { PurchaseButton = purchase }
function bank.GetActiveBankType() return gameType end
local dialog = New()
dialog.level = 7
dialog.BG = New(dialog)
dialog.BG.Top, dialog.BG.Bottom = New(dialog.BG), New(dialog.BG)
dialog.ButtonContainer = { Button1 = New(dialog), Button2 = New(dialog) }
local rgb = { r = 0, g = 0, b = 0 }
local ns = { THEME = { bg = rgb, accent = rgb, panel = rgb, line = rgb }, Bags = { BankWindow = {
    Type = function() return windowType end, IsOpen = function() return open end,
    BuySlots = function() fellBack = fellBack + 1 end } },
    DialogSurface = function() end, Border = function(f) return { _frame = New(f) } end }
local env = setmetatable({ NaowhForever = ns, BankFrame = bank, InCombatLockdown = function() return fighting end,
    CreateFrame = function(_, _, parent) return New(parent) end,
    StaticPopup_FindVisible = function() return dialog end,
    hooksecurefunc = function(name, fn) hooks[name] = fn end }, { __index = _G })
env._G = env
setfenv(assert(loadfile("NaowhForever_Bags/View/BuySlots.lua")), env)()

local button = ns.Bags.BuySlots.Wire(New())
local function Click()
    button.scripts.PreClick(button)
    local pressed = button.attributes.clickbutton
    button.scripts.PostClick(button)
    return pressed
end
assert(ns.Bags.BuySlots.TEMPLATE == "InsecureActionButtonTemplate", "never a protected button in the window")
assert(button.attributes.type == "click" and button.attributes.useOnKeyDown == false, "a mouse release clicks through")
assert(not button.scripts.OnClick, "the template's own click is kept")
assert(Click() == purchase and fellBack == 0, "the game's purchase button is pressed, its bank stays faded")
windowType = ACCOUNT
assert(Click() == nil and fellBack == 1, "never buys for the other bank type")
gameType = ACCOUNT
assert(Click() == purchase and fellBack == 1, "buys for the account bank when the game shows it")
purchase.shown = false
assert(Click() == nil and fellBack == 2, "a purchase button the game hides is not pressed")
purchase.shown = true
gameType, windowType, fighting = CHARACTER, CHARACTER, true
assert(Click() == nil, "nothing is pressed in combat")
fighting = false

local function Themed() return dialog.BG.Top.alpha == 0 and dialog.ButtonContainer.Button1.Normal.alpha == 0 end
local before = #made
hooks.StaticPopup_Show("DELETE_ITEM")
open = false
hooks.StaticPopup_Show("CONFIRM_BUY_BANK_TAB")
ns.foreverSkin, open = true, true
hooks.StaticPopup_Show("CONFIRM_BUY_BANK_TAB")
ns.foreverSkin = nil
assert(#made == before, "other questions, a closed window and the Forever look are left alone")
hooks.StaticPopup_Show("CONFIRM_BUY_BANK_TAB")
assert(Themed(), "the question is themed")
for i = before + 1, #made do assert(made[i].parent ~= dialog, "nothing is added to the dialog, whose layout reads its children") end
local count = #made
dialog.scripts.OnHide(dialog)
assert(not Themed() and dialog.BG.Top.alpha == 1 and dialog.ButtonContainer.Button2.Highlight.alpha == 1, "the game's art comes back")
hooks.StaticPopup_Show("CONFIRM_BUY_BANK_TAB")
assert(Themed() and #made == count, "themed again, made once")
print("test-bags-buy-slots: passed")
