-- Tooltips.lua: the Top Bar's tooltips at Tooltip Size: Hearthstone, the clock, the FPS / MS readout and any broker's (ns.TopBar.Tooltips).
local ns = _G.NaowhForever

local TB = ns.TopBar
local S = TB.Settings
local C = TB.C
local St = TB.Style
local Info = TB.Info
local Look = TB.Look

local Tone, Accent = Look.Tone, Look.Accent
local HEARTHSTONE, PERCENT = C.HEARTHSTONE, C.PERCENT
local WHITE, LABEL_GREY = St.WHITE, St.LABEL_GREY
local READY, COOLDOWN = St.READY_RGB, St.COOLDOWN_RGB
local MEM_SCAN_EVERY, MEM_SHOWN, KB_PER_MB = 30, 10, 1024
local ROUND = C.ROUND
local ADDON_TITLE = 2
local HALF = 2

local TEXT_HEARTH = "Hearthstone"
local TEXT_BIND, TEXT_COOLDOWN, TEXT_READY = ns.L("Bind"), ns.L("Cooldown"), ns.L("Ready")
local TEXT_FPS, TEXT_FPS_VALUE = ns.L("FPS"), ns.L("%d fps")
local TEXT_HOME, TEXT_WORLD, TEXT_MS = ns.L("Home Latency"), ns.L("World Latency"), ns.L("%d ms")
local TEXT_MEMORY, TEXT_MB, TEXT_KB = ns.L("Addon Memory"), ns.L("%.2f MB"), ns.L("%.0f KB")
local TEXT_SYSTEM_HINT = ns.L("Click: refresh    Shift-click: collect garbage")
local TEXT_DATE = "%A, %B %d"
local TEXT_SAVED = ns.L("Saved Instances")
local TEXT_RESETS = ns.L("resets in ")

local tipBase, tipHooked
local lastMemScan = 0
local memList = {}

local function TipHidden(self)
    if not tipBase then return end
    self:SetScale(tipBase)
    tipBase = nil
end

local function Side(owner)
    local _, y = owner:GetCenter()
    local screen = UIParent:GetHeight() * UIParent:GetEffectiveScale()
    if y and y * owner:GetEffectiveScale() < screen / HALF then return "ANCHOR_TOP" end
    return "ANCHOR_BOTTOM"
end

local function Own(owner)
    local side = Side(owner)
    if side == "ANCHOR_TOP" and owner.under then
        GameTooltip:SetOwner(owner, "ANCHOR_NONE")
        GameTooltip:SetPoint("BOTTOM", owner.under, "TOP")
    else
        GameTooltip:SetOwner(owner, side)
    end
end

local function OwnTooltip(owner)
    if not tipHooked then
        tipHooked = true
        GameTooltip:HookScript("OnHide", TipHidden)
    end
    Own(owner)
    tipBase = tipBase or GameTooltip:GetScale()
    GameTooltip:SetScale(tipBase * S.Get("tooltipScale") / PERCENT)
end

local function HearthTip()
    local mr, mg, mb = Tone("muted", LABEL_GREY)
    GameTooltip:AddLine(C_Item.GetItemNameByID(HEARTHSTONE) or TEXT_HEARTH, Tone("fg", WHITE))
    GameTooltip:AddDoubleLine(TEXT_BIND, GetBindLocation() or "", mr, mg, mb, Tone("fg", WHITE))
    local cd = Info.HearthCooldown()
    if cd then
        GameTooltip:AddDoubleLine(TEXT_COOLDOWN, Info.FmtCD(cd), mr, mg, mb, COOLDOWN.r, COOLDOWN.g, COOLDOWN.b)
    else
        GameTooltip:AddDoubleLine(TEXT_COOLDOWN, TEXT_READY, mr, mg, mb, READY.r, READY.g, READY.b)
    end
end

local function ByMem(a, b) return a.mem > b.mem end

local function ScanMemory()
    if GetTime() - lastMemScan < MEM_SCAN_EVERY then return end
    lastMemScan = GetTime()
    UpdateAddOnMemoryUsage()
    local n = 0
    for i = 1, C_AddOns.GetNumAddOns() do
        local mem = GetAddOnMemoryUsage(i)
        if mem > 0 then
            n = n + 1
            memList[n] = memList[n] or {}
            memList[n].name, memList[n].mem = select(ADDON_TITLE, C_AddOns.GetAddOnInfo(i)), mem
        end
    end
    for i = n + 1, #memList do memList[i] = nil end
    table.sort(memList, ByMem)
end

local function AddMemory()
    if #memList == 0 then return end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(TEXT_MEMORY, Accent())
    local fr, fg, fb = Tone("fg", WHITE)
    for i = 1, math.min(MEM_SHOWN, #memList) do
        local e = memList[i]
        GameTooltip:AddDoubleLine(e.name, e.mem > KB_PER_MB and TEXT_MB:format(e.mem / KB_PER_MB)
            or TEXT_KB:format(e.mem), fr, fg, fb, Accent())
    end
end

local Tooltips = {}
TB.Tooltips = Tooltips

function Tooltips.Button(b)
    OwnTooltip(b)
    HearthTip()
    GameTooltip:Show()
end

function Tooltips.System(owner)
    OwnTooltip(owner)
    local fps = math.floor(GetFramerate() + ROUND)
    local _, _, home, world = GetNetStats()
    local mr, mg, mb = Tone("muted", LABEL_GREY)
    GameTooltip:AddDoubleLine(TEXT_FPS, TEXT_FPS_VALUE:format(fps), mr, mg, mb, Look.FpsRGB(fps))
    GameTooltip:AddDoubleLine(TEXT_HOME, TEXT_MS:format(math.floor(home)), mr, mg, mb, Look.MsRGB(home))
    GameTooltip:AddDoubleLine(TEXT_WORLD, TEXT_MS:format(math.floor(world)), mr, mg, mb, Look.MsRGB(world))
    ScanMemory()
    AddMemory()
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(TEXT_SYSTEM_HINT, Accent())
    GameTooltip:Show()
end

function Tooltips.Rescan()
    lastMemScan = 0
end

function Tooltips.Clock(owner)
    OwnTooltip(owner)
    GameTooltip:SetText(date(TEXT_DATE), Tone("fg", WHITE))
    local list = Info.Lockouts()
    if #list > 0 then
        local mr, mg, mb = Tone("muted", LABEL_GREY)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(TEXT_SAVED, Tone("fg", WHITE))
        for _, l in ipairs(list) do
            GameTooltip:AddDoubleLine(l.name, TEXT_RESETS .. l.reset, mr, mg, mb, Tone("fg", WHITE))
        end
    end
    GameTooltip:Show()
end

function Tooltips.Broker(owner, name)
    local obj = TB.LDB():GetDataObjectByName(name)
    if not obj then return end
    if obj.OnEnter then
        obj.OnEnter(owner)
    elseif obj.OnTooltipShow then
        GameTooltip:SetOwner(owner, Side(owner))
        obj.OnTooltipShow(GameTooltip)
        GameTooltip:Show()
    end
end

function Tooltips.LeaveBroker(owner, name)
    local obj = TB.LDB():GetDataObjectByName(name)
    if obj and obj.OnLeave then obj.OnLeave(owner) end
end
