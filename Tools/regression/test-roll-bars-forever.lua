-- Run with Lua 5.1 from the repository root: Roll Bars on the Forever skin and in a theme. On the Forever skin
-- the roll takes the game's frame art (tinted by Border Color), the game's cast bar on its timer and the game's
-- quality frame on its icon, and gives all three back when Roll Bars is turned off. Its background follows the
-- theme until a color is picked, and Border Color and Item Name Color can follow it too. The Naowh skin is left
-- exactly as it was, theme or not: none of the art is made and a "theme" choice does nothing. Frames here are
-- stubs: this does not emulate the game's renderer or its art.
local checks = 0
local function check(label, value) assert(value, label); checks = checks + 1 end
local function near(a, b) return math.abs(a - b) < 0.001 end

local function Color(r, g, b)
    return { r = r, g = g, b = b, WrapTextInColorCode = function(_, text) return text end }
end

local function Scenario(opts)
    local methods = {}
    local frameMeta = { __index = function(_, k)
        local m = methods[k]
        if m then return m end
        if type(k) == "string" and k:find("^[A-Z]") then return methods.Nothing end
    end }
    local frames = {}
    local function New(kind, parent)
        local f = setmetatable({ kind = kind, parent = parent, scripts = {}, hooks = {}, events = {},
            shown = true, enabled = true, w = 0, h = 0 }, frameMeta)
        frames[#frames + 1] = f
        return f
    end
    function methods.Nothing() end
    function methods:SetScript(k, v) self.scripts[k] = v end
    function methods:HookScript(k, v)
        self.hooks[k] = self.hooks[k] or {}
        table.insert(self.hooks[k], v)
    end
    function methods:RegisterEvent(e) self.events[e] = true end
    function methods:UnregisterAllEvents() self.events = {} end
    function methods:Show() self.shown = true end
    function methods:Hide() self.shown = false end
    function methods:SetShown(on) self.shown = on and true or false end
    function methods:IsShown() return self.shown end
    function methods:SetEnabled(on) self.enabled = on end
    function methods:IsEnabled() return self.enabled end
    function methods:IsMouseOver() return false end
    function methods:EnableMouse(on) self.mouse = on end
    function methods:GetParent() return self.parent end
    function methods:GetFrameLevel() return 1 end
    function methods:SetFrameLevel(n) self.level = n end
    function methods:GetNumPoints() return 0 end
    function methods:GetWidth() return self.w end
    function methods:GetHeight() return self.h end
    function methods:SetSize(w, h) self.w, self.h = w, h end
    function methods:GetValue() return 0 end
    function methods:SetText(t) self.text = t end
    function methods:GetText() return self.text end
    function methods:GetStringWidth() return 0 end
    function methods:GetLineHeight() return 12 end
    function methods:GetNormalTexture() return New("Texture", self) end
    function methods:CreateTexture(_, layer, _, sub)
        local t = New("Texture", self)
        t.layer, t.sub = layer, sub
        return t
    end
    function methods:CreateFontString() return New("FontString", self) end
    function methods:CreateAnimationGroup() return New("AnimationGroup", self) end
    function methods:CreateAnimation() return New("Animation", self) end
    function methods:SetColorTexture(r, g, b, a) self.color = { r, g, b, a } end
    function methods:SetVertexColor(r, g, b, a) self.vertex = { r, g, b, a } end
    function methods:SetAtlas(name) self.atlas = name end
    function methods:SetStatusBarTexture(name) self.barTexture = name end
    function methods:ClearAllPoints() self.points = {} end
    function methods:SetPoint(...)
        self.points = self.points or {}
        self.points[#self.points + 1] = { ... }
    end

    local tooltip = setmetatable({}, { __index = function() return methods.Nothing end })
    function tooltip.IsOwned() return false end
    function tooltip.GetOwner() return nil end

    local settings = {
        enabled = true, lootRollBars = true, lootRollBarsWidth = 320, lootRollBarsHeight = 44,
        lootRollBarsSpacing = 6, lootRollBarsGrowth = "up", lootRollBarsButtonSize = 28, lootRollBarsFont = "",
        lootRollBarsFontSize = 13, lootRollBarsOutline = "OUTLINE", lootRollBarsTexture = "",
        lootRollBarsBarHeight = 8, lootRollBarsBarColor = "quality", lootRollBarsNamePos = "above",
        lootRollBarsTimePos = "right", lootRollBarsTimeSize = 11, lootRollBarsSmallSize = 10, lootRollBarsBis = true,
        lootRollBarsBisGlow = "flash", lootRollBarsBisGlowTime = "1", lootRollBarsItemLevel = true,
        lootRollBarsCounts = true, lootRollBarsWho = true, lootRollBarsPos = false,
        lootRollBarsBgColor = { r = 0.06, g = 0.06, b = 0.07 }, lootRollBarsBgAlpha = 0.92, lootRollBarsBorder = true,
        lootRollBarsBorderColor = "black", lootRollBarsBarBorder = true, lootRollBarsIlvlPos = "bottomright",
        lootRollBarsIlvlX = 0, lootRollBarsIlvlY = 0, lootRollBarsNameX = 0, lootRollBarsNameY = 0,
        lootRollBarsTimeX = 0, lootRollBarsTimeY = 0, lootRollBarsWinner = true, lootRollBarsWinnerSide = "right",
        lootRollBarsWinnerTime = 10, lootRollBarsIconSize = 36, lootRollBarsFinished = "end",
        lootRollBarsEuiOff = true, lootRollBarsEuiWas = false, lootRollBarsIconX = 0, lootRollBarsIconY = 0,
        lootRollBarsIconBorder = "quality", lootRollBarsNameColor = "quality",
        lootRollBarsNameRGB = { r = 1, g = 1, b = 1 }, lootRollBarsBarBg = "bar",
        lootRollBarsBarBgColor = { r = 0, g = 0, b = 0 }, lootRollBarsBarBgAlpha = 0.25, lootRollBarsBoe = true,
        lootRollBarsBoePos = "buttons", lootRollBarsBoeX = 0, lootRollBarsBoeY = 0,
    }
    local defaults = {}
    for key, value in pairs(settings) do defaults[key] = value end
    if opts.unsetTime then settings.lootRollBarsTimePos = nil end
    local S = {}
    function S.Get(key)
        if settings[key] == nil then return defaults[key] end
        return settings[key]
    end
    function S.Raw(key) return settings[key] end
    function S.Set(key, value) settings[key] = value end

    local borders, artCalls, barCalls, art, bar = {}, 0, 0, nil, nil
    local function border(parent)
        local b = New("Border", parent)
        b._frame = New("Frame", parent)
        function b:SetColor(r, g, bl) self.rgb = { r, g, bl } end
        borders[#borders + 1] = b
        return b
    end
    local theme = { bg = Color(0.2, 0.1, 0.3), fg = Color(0.9, 0.8, 0.7), line = Color(0.43, 0.32, 0.15),
        muted = Color(0.5, 0.5, 0.5), accent = Color(1, 0.8, 0) }
    local ns = {
        QoLSettings = S, THEME = theme, foreverSkin = opts.forever or false,
        ThemeTint = function(_, literal) return opts.themed and theme.bg or literal end,
        UI = { TexturePath = function(_, fallback) return fallback end, AttachMover = function() return New("Mover") end },
        Shared = { Parts = { HudFont = function() end,
            ForeverFrameArt = function(frame)
                artCalls = artCalls + 1
                art = New("Frame", frame)
                art.pieces = {}
                for i = 1, 8 do art.pieces[i] = New("Texture", art) end
                return art
            end,
            ForeverStatusBar = function(timer)
                barCalls = barCalls + 1
                bar = bar or New("Frame", timer)
                return bar
            end },
            Style = { STAR = "star" }, Items = { IDFrom = function() return 1 end, OnLoaded = function() end } },
        L = function(key) return key end, Border = border, PixelInset = function() end, OnApply = function() end,
        Print = function() end, ConfirmReload = function() end, ShowUnlockMode = function() end,
        HideUnlockMode = function() end,
    }

    local LINK = "|Hitem:12640|h[Lionheart Helm]|h"
    local STATE = { NeedMainSpec = 0, NeedOffSpec = 1, Transmog = 2, Greed = 3, NoRoll = 4, Pass = 5 }
    local env = setmetatable({}, { __index = _G })
    env._G = env
    local function Hook(a, b, c)
        local tbl, name, fn = a, b, c
        if type(a) == "string" then tbl, name, fn = env, a, b end
        local old = tbl[name]
        tbl[name] = function(...)
            old(...)
            fn(...)
        end
    end
    local quality = setmetatable({ [4] = Color(0.64, 0.21, 0.93) }, { __index = function() return Color(1, 1, 1) end })
    for k, v in pairs({
        NaowhForever = ns,
        Enum = { EncounterLootDropRollState = STATE, ItemBind = { OnEquip = 2 }, ItemQuality = { Common = 1 },
            LootMethod = { Masterlooter = 2, Group = 3 } },
        C_PartyInfo = { GetLootMethod = function() return 3 end },
        NEED = "Need", GREED = "Greed", TRANSMOGRIFICATION = "Transmog", PASS = "Pass",
        CreateAtlasMarkup = function(atlas) return "|A:" .. atlas .. "|a" end,
        CreateFrame = function(kind, _, parent) return New(kind, parent) end,
        hooksecurefunc = Hook,
        wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
        issecretvalue = function() return false end,
        GameTooltip = tooltip, GameTooltip_SetTitle = function() end, GameTooltip_Hide = function() end,
        RAID_CLASS_COLORS = setmetatable({}, { __index = function() return Color(1, 1, 1) end }),
        HIGHLIGHT_FONT_COLOR = Color(1, 1, 1), RED_FONT_COLOR = Color(1, 0, 0),
        ITEM_QUALITY_COLORS = quality,
        ColorManager = { GetAtlasDataForLootBorderItemQuality = function(q) return "loot-border-" .. q end },
        InputUtil = { IsGamepadUIEnabled = function() return false end },
        C_AddOns = { IsAddOnLoaded = function() return false end },
        C_Item = { IsEquippableItem = function() return false end, GetItemInfo = function() end,
            GetItemNameByID = function() end, GetItemIconByID = function() end },
        Item = { CreateFromItemLink = function() return { ContinueOnItemLoad = function() end } end },
        C_LootHistory = { GetAllEncounterInfos = function() return {} end,
            GetSortedInfoForDrop = function() return nil end },
        C_Timer = { After = function(_, fn) fn() end, NewTimer = function() return { Cancel = function() end } end },
        GetLootRollItemInfo = function() return "icon", "Lionheart Helm", 1, 4, true, true, true end,
        GetLootRollItemLink = function() return LINK end,
        GetTime = function() return 0 end, GetLootRollTimeLeft = function() return 0 end,
        LibStub = function() return { PixelGlow_Stop = function() end, PixelGlow_Start = function() end } end,
        GroupLootFrame_SetupItemDisplay = function() end, GroupLootContainer_Update = function() end,
    }) do env[k] = v end
    env.UIParent = New("Frame")
    env.GroupLootContainer = New("Frame")
    env.GroupLootContainer.maxIndex, env.GroupLootContainer.rollFrames = 0, {}

    local chunk = assert(loadfile("NaowhForever_QoL/Loot/RollBars.lua"))
    setfenv(chunk, env)
    chunk()
    local RollBars = ns.RollBars
    for i = 1, 4 do
        local f = RollBars.NewSample(env.UIParent)
        f.shown = i == 1
        env["GroupLootFrame" .. i] = f
    end
    local live = env.GroupLootFrame1
    live.rollID = 7
    for _, f in ipairs(frames) do
        if f.events.PLAYER_LOGIN then f.scripts.OnEvent(f, "PLAYER_LOGIN") end
    end

    local function Find(parent, layer, sub)
        for _, f in ipairs(frames) do
            if f.parent == parent and f.layer == layer and f.sub == sub then return f end
        end
    end
    local function FrameBorder()
        for _, b in ipairs(borders) do
            if b.parent == live then return b end
        end
    end
    return { live = live, S = S, settings = settings, theme = theme, RollBars = RollBars, quality = quality,
        bg = function() return Find(live, "BACKGROUND", -7) end, border = FrameBorder,
        art = function() return art end, artCalls = function() return artCalls end,
        barCalls = function() return barCalls end, bar = function() return bar end,
        time = function()
            for _, f in ipairs(frames) do
                if f.kind == "FontString" and f.parent and f.parent.parent == live.Timer then return f end
            end
        end }
end

-- The Naowh skin: nothing of the Forever art is made, the icon keeps its flat edge, the background is the literal
-- color until a theme is in use.
do
    local t = Scenario({})
    check("no frame art on the Naowh skin", t.artCalls() == 0 and t.art() == nil)
    check("no cast bar art on the Naowh skin", t.barCalls() == 0)
    check("the icon has no game frame", t.live.IconFrame.Border.shown == false)
    check("the flat edge is drawn", t.border()._frame.shown == true)
    local c = t.bg().color
    check("with no theme the background is the shipped color",
        near(c[1], 0.06) and near(c[2], 0.06) and near(c[3], 0.07) and near(c[4], 0.92))
end

-- The Naowh skin in a theme is left alone: the stored background, and a "theme" choice (from a shared profile)
-- falls back to the quality and black it would otherwise be.
do
    local t = Scenario({ themed = true })
    local c = t.bg().color
    check("on the Naowh skin the theme does not touch the background", near(c[1], 0.06) and near(c[2], 0.06)
        and near(c[3], 0.07))
    t.S.Set("lootRollBarsBorderColor", "theme")
    local rgb = t.border().rgb
    check("a theme border color is black there", near(rgb[1], 0) and near(rgb[2], 0) and near(rgb[3], 0))
    t.S.Set("lootRollBarsNameColor", "theme")
    local v = t.live.Name.vertex
    check("a theme name color is the quality color there", v and near(v[1], 0.64) and near(v[2], 0.21)
        and near(v[3], 0.93))
    check("and no art is made", t.artCalls() == 0 and t.barCalls() == 0)
end

-- The Forever skin in a theme: the untouched background follows it; a color picked wins; Border Color and Item
-- Name Color follow it too.
do
    local t = Scenario({ themed = true, forever = true })
    local c = t.bg().color
    check("in a theme the background is the theme's", near(c[1], 0.2) and near(c[2], 0.1) and near(c[3], 0.3))
    t.S.Set("lootRollBarsBgColor", { r = 0.5, g = 0.5, b = 0.5 })
    c = t.bg().color
    check("a picked color wins over the theme", near(c[1], 0.5) and near(c[2], 0.5) and near(c[3], 0.5))
    t.S.Set("lootRollBarsBgColor", { r = 0.06, g = 0.06, b = 0.07 })
    c = t.bg().color
    check("picking the shipped color again follows the theme", near(c[1], 0.2))
    t.S.Set("lootRollBarsBorderColor", "theme")
    local rgb = t.border().rgb
    check("Border Color: Theme is the theme's line", near(rgb[1], 0.43) and near(rgb[2], 0.32) and near(rgb[3], 0.15))
    t.S.Set("lootRollBarsNameColor", "theme")
    local v = t.live.Name.vertex
    check("Item Name Color: Theme is the theme's text", v and near(v[1], 0.9) and near(v[2], 0.8) and near(v[3], 0.7))
end

-- The Forever skin: the game's frame, cast bar and icon frame.
do
    local t = Scenario({ forever = true })
    local live = t.live
    check("the roll has the game's frame art", t.art() ~= nil and t.art().shown == true)
    check("made once for the roll", t.artCalls() >= 1)
    check("the timer is on the game's cast bar", t.barCalls() >= 1 and t.bar().shown == true)
    check("the flat edge gives way to the art", t.border()._frame.shown == false)
    check("the icon shows the game's quality frame", live.IconFrame.Border.shown == true
        and live.IconFrame.Border.atlas == "loot-border-4")
    check("sized to the icon", near(live.IconFrame.Border.w, 36 * 42 / 34))
    local v = live.Timer.vertex
    check("the game's bar is not tinted", v == nil or (near(v[1], 1) and near(v[2], 1) and near(v[3], 1)))
    local piece = t.art().pieces[1].vertex
    check("black border color leaves the art as drawn", piece and near(piece[1], 1) and near(piece[2], 1) and near(piece[3], 1))

    t.S.Set("lootRollBarsBorderColor", "quality")
    piece = t.art().pieces[3].vertex
    check("quality border color tints the art", piece and near(piece[1], 0.64) and near(piece[2], 0.21)
        and near(piece[3], 0.93))
    t.S.Set("lootRollBarsBorderColor", "theme")
    piece = t.art().pieces[3].vertex
    check("theme border color tints it with the theme's line", piece and near(piece[1], 0.43))

    t.S.Set("lootRollBarsBorder", false)
    check("Border off hides the art", t.art().shown == false)
    t.S.Set("lootRollBarsBorder", true)
    check("and on shows it", t.art().shown == true)

    t.S.Set("lootRollBarsIconBorder", "black")
    check("Icon Border black keeps the flat edge", live.IconFrame.Border.shown == false)
    t.S.Set("lootRollBarsIconBorder", "quality")
    check("quality brings the game's frame back", live.IconFrame.Border.shown == true)

    t.S.Set("lootRollBars", false)
    check("Roll Bars off hides the art", t.art().shown == false)
    check("and the cast bar's frame", t.bar().shown == false)
    local frame = live.IconFrame.Border
    check("and gives the game's icon frame back, at its own size", frame.shown == true and frame.w == 42
        and frame.h == 42)
    local at = frame.points[#frame.points]
    check("and its own place", at[1] == "CENTER" and at[2] == 0 and at[3] == -2)
end

do
    local t = Scenario({ forever = true })
    t.S.Set("lootRollBarsIconBorder", "black")
    t.S.Set("lootRollBars", false)
    local frame = t.live.IconFrame.Border
    local at = frame.points[#frame.points]
    check("the icon frame is given back at its own size and place after Icon Border was changed", frame.shown == true
        and frame.w == 42 and frame.h == 42 and at[3] == -2)
end

-- The countdown: the Naowh skin keeps it at the bar's right end under the roll's own layer; the Forever skin draws
-- it above the frame art, centred on the bar until a place is picked.
local function Anchor(fontString) return fontString.points[#fontString.points] end
local function Over(t) return t.time().parent end
do
    local t = Scenario({ unsetTime = true })
    local time = t.time()
    check("Naowh skin: the place nobody picked is the bar's right end", Anchor(time)[1] == "RIGHT")
    check("and the setting reads right", t.RollBars.TimePlace() == "right")
    check("the countdown layer keeps its place in the roll", Over(t).level == t.live:GetFrameLevel() + 3)
end
do
    local t = Scenario({ forever = true, unsetTime = true })
    local time = t.time()
    check("Forever skin: the place nobody picked is the bar's centre", Anchor(time)[1] == "CENTER"
        and Anchor(time)[2] == t.live.Timer)
    check("and the setting reads centre, so its row shows it", t.RollBars.TimePlace() == "center")
    check("the countdown is drawn above the frame art", Over(t).level > t.art().level)
    t.S.Set("lootRollBarsTimePos", "right")
    check("a picked place wins", Anchor(t.time())[1] == "RIGHT" and t.RollBars.TimePlace() == "right")
    check("and stays above the art", Over(t).level > t.art().level)
    t.S.Set("lootRollBarsTimePos", "none")
    check("Hidden still hides it", t.time().shown == false)
end
do
    local t = Scenario({ forever = true })
    check("Forever skin, a place picked before: kept", Anchor(t.time())[1] == "RIGHT")
end

print(("test-roll-bars-forever: %d checks passed"):format(checks))
