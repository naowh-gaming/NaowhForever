-- RunRares.lua: the Run Panel's rares: a dungeon's rares, and the secure button laid over the one you point at, which targets it and marks it with a skull (J.RunRares).
local ns = _G.NaowhForever

local T = ns.THEME
local J = ns.Journal
local S = J.Settings
local Runs = J.Runs

local COVER_LIFT = 1

local TEXT_TARGET = ns.L("Click to target it and mark it with a skull.")
local TEXT_MISSING = ns.L("If nothing is targeted, it isn't up or is too far away.")
local TEXT_LOOT = ns.L("Right-click to show its loot.")
local TEXT_COMBAT = ns.L("Leave combat to target it from here.")

local rares = {}
local cover, face, waiter

local RunRares = { TITLE = ns.L("Rares"), NO_FACE = "Interface\\Icons\\INV_Misc_QuestionMark" }
J.RunRares = RunRares

local function Hide()
    if cover and not InCombatLockdown() then cover:Hide() end
end

local function Leave()
    Hide()
    face:GetScript("OnLeave")(face)
end

local function Clicked(_, button, down)
    if button == "RightButton" and not down then face:GetScript("OnClick")(face, button) end
end

local function Shown(self)
    self:RegisterEvent("PLAYER_REGEN_DISABLED")
end

local function Hidden(self)
    self:UnregisterEvent("PLAYER_REGEN_DISABLED")
end

local function Build()
    cover = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate")
    cover:RegisterForClicks("AnyUp", "AnyDown")
    cover:SetAttribute("*type1", "macro")
    cover:SetScript("PostClick", Clicked)
    cover:SetScript("OnLeave", Leave)
    cover:SetScript("OnShow", Shown)
    cover:SetScript("OnHide", Hidden)
    cover:SetScript("OnEvent", cover.Hide)
    cover:Hide()
end

local function CombatEnded(self)
    self:UnregisterEvent("PLAYER_REGEN_ENABLED")
    if face:IsMouseMotionFocus() then face:GetScript("OnEnter")(face) end
end

local function WaitForCombat()
    if not waiter then
        waiter = CreateFrame("Frame")
        waiter:SetScript("OnEvent", CombatEnded)
    end
    waiter:RegisterEvent("PLAYER_REGEN_ENABLED")
end

RunRares.Hide = Hide

function RunRares.Of(run)
    wipe(rares)
    if not S.Get("runRares") then return rares end
    for _, wing in ipairs(J.Get(run.dungeon).wings) do
        for _, boss in ipairs(wing.bosses) do
            if boss.rare and not (boss.encounters and Runs.DeadBefore(run, boss)) then rares[#rares + 1] = boss end
        end
    end
    return rares
end

function RunRares.AddTip()
    local hint = T.accentSoft
    if InCombatLockdown() then
        GameTooltip:AddLine(TEXT_COMBAT, hint.r, hint.g, hint.b)
    else
        GameTooltip:AddLine(TEXT_TARGET, hint.r, hint.g, hint.b)
        GameTooltip:AddLine(TEXT_MISSING, T.muted.r, T.muted.g, T.muted.b)
    end
    GameTooltip:AddLine(TEXT_LOOT, hint.r, hint.g, hint.b)
end

function RunRares.Cover(over)
    face = over
    if InCombatLockdown() then return WaitForCombat() end
    if not cover then Build() end
    local scale = over:GetEffectiveScale() / UIParent:GetEffectiveScale()
    cover:SetAttribute("*macrotext1", J.RareMacro(over.boss.name))
    cover:ClearAllPoints()
    cover:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", over:GetLeft() * scale, over:GetBottom() * scale)
    cover:SetSize(over:GetWidth() * scale, over:GetHeight() * scale)
    cover:SetFrameStrata(over:GetFrameStrata())
    cover:SetFrameLevel(over:GetFrameLevel() + COVER_LIFT)
    cover:Show()
end

function RunRares.Covers(over)
    return cover ~= nil and face == over and cover:IsShown() and cover:IsMouseOver()
end
