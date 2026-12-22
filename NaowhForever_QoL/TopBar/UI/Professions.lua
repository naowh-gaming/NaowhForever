-- Professions.lua: the Professions launcher for the Top Bar: your professions' skill and their cooldowns, a click opening your main profession.
local ns = _G.NaowhForever

local TB = ns.TopBar
local St = TB.Style
local Info = TB.Info
local Look = TB.Look

local Tone, Accent = Look.Tone, Look.Accent
local WHITE, LABEL_GREY, EMPTY_GREY = St.WHITE, St.LABEL_GREY, St.EMPTY_GREY
local READY, COOLDOWN = St.READY_RGB, St.COOLDOWN_RGB
local SKILL_LINE = 7
local ICON = "Interface\\Icons\\Trade_BlackSmithing"
local TEXT_SKILL = "%d/%d"
local TEXT_NONE = ns.L("No professions learned")
local TEXT_COOLDOWNS = ns.L("Cooldowns")
local TEXT_READY = ns.L("Ready")

local tip, listed

local function AddProfession(index)
    if not index then return end
    local name, _, skill, max = GetProfessionInfo(index)
    if not name then return end
    local mr, mg, mb = Tone("muted", LABEL_GREY)
    local fr, fg, fb = Tone("fg", WHITE)
    tip:AddDoubleLine(name, TEXT_SKILL:format(skill, max), fr, fg, fb, mr, mg, mb)
    listed = true
end

local function AddCooldown(name, left)
    if not listed then
        tip:AddLine(" ")
        tip:AddLine(TEXT_COOLDOWNS, Accent())
        listed = true
    end
    local mr, mg, mb = Tone("muted", LABEL_GREY)
    if left > 0 then
        tip:AddDoubleLine(name, Info.FmtCD(left), mr, mg, mb, COOLDOWN.r, COOLDOWN.g, COOLDOWN.b)
    else
        tip:AddDoubleLine(name, TEXT_READY, mr, mg, mb, READY.r, READY.g, READY.b)
    end
end

local function Lines(tooltip)
    tip, listed = tooltip, false
    local first, second, archaeology, fishing, cooking, firstAid = GetProfessions()
    AddProfession(first)
    AddProfession(second)
    AddProfession(archaeology)
    AddProfession(fishing)
    AddProfession(cooking)
    AddProfession(firstAid)
    if not listed then tooltip:AddLine(TEXT_NONE, Tone("muted", EMPTY_GREY)) end
    local buffs = ns.AuraBuffs and ns.AuraBuffs.Buffs
    listed = false
    if buffs then buffs.EachProfessionCooldown(AddCooldown) end
    tooltip:AddLine(" ")
    tip = nil
end

local function Open()
    local first, second = GetProfessions()
    local index = first or second
    if not index then return end
    C_TradeSkillUI.OpenTradeSkill(select(SKILL_LINE, GetProfessionInfo(index)))
end

ns.RegisterMinimapFeature({
    id = "Professions", module = "NaowhForever_Professions",
    name = "Professions", icon = ICON, open = Open, lines = Lines,
    tooltip = "Click to open your main profession.",
})
