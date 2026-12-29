-- Loads the shared text parts (Shared/UI/Text.lua) and the Bags module's themes (NaowhForever_Bags/Rules/Themes.lua)
-- and checks the bag window's footer colors: the brand, its accent word, and the gold and free text all reach 7:1
-- against each bag theme's background, a color that already does is left alone, and the colors follow a theme change. And in the footer itself
-- (Shared/UI/Window.lua) the gold takes any size, while the brand stops at 18 to leave it room.
-- Run from the repo root: lua Tools/regression/test-footer-contrast.lua
local checks = 0
local function Check(label, ok) assert(ok, label); checks = checks + 1 end

local MIN = 7
local values, changed = {}, nil
local T = {
    bg = { r = 0x19 / 255, g = 0x1b / 255, b = 0x1d / 255 },
    fg = { r = 0xf0 / 255, g = 0xf1 / 255, b = 0xf3 / 255 },
    muted = { r = 0x9a / 255, g = 0x9e / 255, b = 0xa6 / 255 },
    accent = { r = 0x00 / 255, g = 0x91 / 255, b = 0xed / 255 },
}
local ns = {
    THEME = T,
    L = function(s) return s end,
    Print = function() end,
    Shared = { Parts = {}, Style = { PLACE_DOT = "." } },
}
ns.Bags = { Settings = {
    Get = function(k) return values[k] end,
    OnChange = function(fn) changed = fn end,
} }
local env = setmetatable({ _G = { NaowhForever = ns }, NaowhForever = ns }, { __index = _G })
local function Load(path)
    local chunk = assert(loadfile(path))
    setfenv(chunk, env)
    chunk()
end
Load("Shared/UI/Text.lua")
Load("NaowhForever_Bags/Rules/Themes.lua")
local Parts, Themes = ns.Shared.Parts, ns.Bags.Themes
Themes.Unlocked = function() return true end

Check("white on black is 21:1", math.abs(Parts.Contrast({ r = 1, g = 1, b = 1 }, { r = 0, g = 0, b = 0 }) - 21) < 1e-9)
Check("the plain theme colors fall short, so the test means something",
    Parts.Contrast(T.muted, T.bg) < MIN and Parts.Contrast(T.accent, T.bg) < MIN)

for _, id in ipairs({ "nf", "flat", "gilded", "blizzard" }) do
    values.theme = id
    Themes.Repaint()
    local colors = Themes.FooterColors()
    local look = Themes.Current().look
    local back = look.bg or T.bg
    if look.texture then back = { r = back.r * 0.35, g = back.g * 0.35, b = back.b * 0.35 } end
    local best = math.max(Parts.Contrast({ r = 1, g = 1, b = 1 }, back), Parts.Contrast({ r = 0, g = 0, b = 0 }, back))
    local want = math.min(MIN, best)
    for _, role in ipairs({ "fg", "accent", "muted" }) do
        Check(("%s: the footer's %s text reaches %.1f:1"):format(id, role, want),
            Parts.Contrast(colors[role], back) >= want)
    end
end

values.theme = "nf"
Themes.Repaint()
local fg = Themes.FooterColors().fg
Check("a color that already passes is kept", fg.r == T.fg.r and fg.g == T.fg.g and fg.b == T.fg.b)

T.panel, T.line, ns.UI = T.bg, T.muted, {}
ns.Color = function(_, text) return text end
Load("Shared/Style.lua")
Load("Shared/UI/Window.lua")
local function Text() return { SetTextColor = function() end, SetText = function() end, GetStringWidth = function() return 80 end } end
Parts.HudFont = function(text, _, size) text.size = size end
for _, size in ipairs({ 8, 12, 18, 19, 28 }) do
    local brand = { text = Text(), SetWidth = function() end, SetAlpha = function() end }
    local note = { text = Text() }
    Parts.FooterText(brand, note, "", size, Themes.FooterColors())
    Check("the gold is as big as Currency Size, the brand up to 18", note.text.size == size
        and brand.text.size == math.min(size, 18))
end

local repaints = 0
Themes.OnChange(function() repaints = repaints + 1 end)
for _, id in ipairs({ "nf", "blizzard", "flat" }) do
    values.theme, values.goldColor, values.categoryColor = id, false, false
    changed("theme")
    local gold, titles = Themes.Gold(), Themes.Header()
    Check("until you pick them, the gold and the titles have the theme's colors", gold == Themes.FooterColors().muted
        and titles == (Themes.Current().look.header or T.muted))
    local before = repaints
    values.goldColor = { r = 1, g = 0, b = 0 }
    changed("goldColor")
    Check("a Currency Color is used as picked, for the gold alone", Themes.Gold() == values.goldColor
        and Themes.Header() == titles and Themes.FooterColors().muted ~= values.goldColor and repaints == before + 1)
    values.categoryColor = { r = 0, g = 0, b = 1 }
    changed("categoryColor")
    Check("and a Category Color for the titles alone", Themes.Header() == values.categoryColor
        and Themes.Gold() == values.goldColor and repaints == before + 2)
    changed("goldSize")
    Check("other settings repaint nothing", repaints == before + 2)
end

print(("PASS footer contrast: %d checks"):format(checks))
