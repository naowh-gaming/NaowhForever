-- Run with Lua 5.1 from the repository root. Exercise the shared Reminders grid across raid changes.
local root = "NaowhForever_RaidTools/"
local cards, models = {}, 0
local function None() end
local methods = {}
local function Frame(kind)
    if kind == "PlayerModel" then models = models + 1 end
    return setmetatable({}, { __index = methods })
end
function methods:SetLight(on, light) self.light = on and light end
function methods:SetScript(event, callback) self[event] = callback end
function methods:SetWordWrap(wrap) self.wrap = wrap end
function methods:SetMaxLines(lines) self.lines = lines end
function methods:SetAlpha(alpha) self.alpha = alpha end
function methods:SetColor(r) self.r = r end
function methods:GetFrameLevel() return self.level or 1 end
function methods:SetFrameLevel(level) self.level = level end
function methods:IsMouseOver() return false end
function methods:SetSize(w, h) self.w, self.h = w, h end
function methods:GetWidth() return self.w or 80 end
function methods:SetShown(value) self.shown = value end
function methods:Show() self.shown = true end
function methods:Hide() self.shown = false end
function methods:IsVisible() return self.shown end
function methods:SetTexCoord(l, r, t, b) self.crop = { l, r, t, b } end
function methods:SetPortraitZoom(zoom) self.zoom = zoom end
function methods:SetViewTranslation(x, y) self.shift = { x, y } end
function methods:SetTexture(path) self.path = path end
function methods:SetDisplayInfo(id) self.id = id end
function methods:ClearModel() self.id = nil end
function methods:SetPaused(paused) self.paused = paused end
function methods:SetPoint(_, x) self.x = x end
methods.CreateTexture = Frame
for _, key in ipairs({ "SetWidth", "SetHeight", "SetAllPoints", "SetBlendMode", "SetGradient", "HookScript", "GetParent", "SetParent",
    "ClearAllPoints", "SetText", "SetJustifyV", "EnableMouse" }) do
    methods[key] = None
end
local rt = { Alerts = { List = function() return {} end }, Editor = { Build = Frame, Flush = None } }
local ns = { RaidTools = rt, Shared = { Parts = { MouseBack = function() end } }, THEME = { panel = {}, bg = {}, accent = { r = 0.1 } }, UI = {}, Solid = Frame }
local env = setmetatable({ NaowhForever = ns, CreateFrame = Frame, CreateColor = None }, { __index = _G })
env._G = env
local function Load(path)
    setfenv(assert(loadfile(root .. path)), env)()
end
Load("Data/Raids.lua")
Load("UI/Widgets.lua")
local W = rt.UI
W.Label, W.Button, W.Field = Frame, Frame, Frame
W.Scroll = function() return Frame(), Frame() end
W.Row = function(f) f.edge = Frame(); cards[#cards + 1] = f; return f end
Load("UI/RaidsPage.lua")

local function Visit(raid, slot, id)
    ns.BuildRaidToolsTab(Frame(), 0, raid.key)
    for i, card in ipairs(cards) do
        local boss = raid.bosses[i]
        assert(card.shown == (boss ~= nil), "card visibility")
        if boss then
            assert(card.name.wrap and card.name.lines == 2, "boss names can wrap")
            assert(card.text.level > card.finish.level, "the name draws over the art and its shade")
            local base = card.lift.alpha
            card:OnEnter()
            assert(card.edge.r == ns.THEME.accent.r and card.lift.alpha > base, "hover")
            assert(card.modelHover.shown == (i == slot), "model highlight only on the model")
            card:OnLeave()
            assert(card.edge.r == 0 and card.lift.alpha == base and not card.modelHover.shown, "hover resets")
            local art = card.portrait
            if i == slot then
                art = card.model
                assert(not card.lift.shown, "no stale image over a model")
                if id == 136165 then assert(art.light.ambientIntensity < 1, "Battalion lighting") end
                local x, y = unpack(art.shift or {})
                assert(x == 0 and (id == 136165 and y < 0 and -y < art.h or id ~= 136165 and y == 0),
                    "only the Battalion moves down to show its face")
                assert(art.id == id and art.zoom > 0.5 and art.zoom <= 1 and art.paused and not card.portrait.shown, boss.name)
            else
                assert(not card.model or (not card.model.shown and not card.model.id), "stale model")
                local file = boss.portrait .. ".blp"
                assert(art.path == "Interface\\AddOns\\NaowhForever_RaidTools\\Media\\BossPortraits\\" .. file, boss.name)
                assert(card.lift.shown and card.lift.path == art.path, "highlight follows current boss")
                local l, r, t, b = unpack(art.crop)
                assert(l == 0 and r == 1 and t >= 0 and b <= 1 and b > t, boss.name)
                assert(math.abs((r - l) / (b - t) - art.w / art.h) < 0.00001, "unequal portrait scaling on " .. boss.name)
                local f = assert(io.open(root .. "Media/BossPortraits/" .. file, "rb"))
                local header = f:read(20)
                f:close()
                assert(header:sub(1, 4) == "BLP2" and header:sub(13) == "\0\2\0\0\0\2\0\0", file)
            end
            assert(art.shown and art.w == card.w - 2 and art.h == card.h - 2, "the art fills the card: " .. boss.name)
        end
    end
end
Visit(rt.Raids[1], 3, 136165)
Visit(rt.Raids[2], 9, 144614)
Visit(rt.Raids[1], 3, 136165)
assert(models == 2, "models are reused")
print("test-raid-portraits: both raids passed")
