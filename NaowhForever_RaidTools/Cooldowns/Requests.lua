-- Requests.lua: the Power Infusion and Innervate popups on a whisper, and their target and request macros.
local ns = _G.NaowhForever

local CD = ns.RaidTools.Cooldowns

local POPUP_W, POPUP_H, ICON, PAD = 340, 86, 52, 14
local TITLE_SIZE, SENDER_SIZE = 22, 14
local SAMPLE_SENDER = "Requester"
local PI_CARD, INNERVATE_CARD = "Raid Tools/Requests:pi", "Raid Tools/Requests:innervate"

local REQUESTS = {
    { store = "pi", spell = 10060, name = "Power Infusion", short = "PI", from = "priest",
        castMacro = "PRT PI", requestMacro = "PRT PI ME", word = "pi",
        targetCommand = "pi", requestCommand = "req" },
    { store = "innervate", spell = 29166, name = "Innervate", short = "Innervate", from = "druid",
        castMacro = "PRT INN", requestMacro = "PRT INN ME", word = "inn",
        targetCommand = "inn", requestCommand = "reqinn" },
}

local EMPTY = "#showtooltip\n#NaowhForever"

local function WriteMacro(name, icon, body, pattern, spell)
    local index = GetMacroIndexByName(name)
    if index > 0 then
        local old = GetMacroBody(index)
        if not old then return false end
        if old ~= EMPTY then
            local match = old:match(pattern)
            if not match or (spell and match ~= spell) then return false end
        end
        body = body or EMPTY
        if old ~= body then EditMacro(index, name, icon, body) end
        return true
    end
    if not body then return false end
    local _, perCharacter = GetNumMacros()
    if perCharacter >= 30 then
        CD.Print("no free character macro slot for " .. name)
        return false
    end
    CreateMacro(name, icon, body, true)
    return true
end

function CD.TargetName()
    local player = UnitIsPlayer("target")
    if CD.IsSecret(player) or not player then return nil end
    local name, realm = UnitName("target")
    if CD.IsSecret(name) or CD.IsSecret(realm) or not name or name == "" then return nil end
    if realm and realm ~= "" then return name .. "-" .. realm end
    return name
end

function CD.ValidRequestName(name)
    return type(name) == "string" and name:find("%S") ~= nil and not name:find("[%c%[%],;/|]")
end

local function SetName(store, key, arg, what)
    store = CD.SettingsStore(store)
    if arg == "clear" then
        store.Set(key, "")
        CD.Print(what .. " cleared")
        return
    end
    local name = arg ~= "" and arg or CD.TargetName()
    if not CD.ValidRequestName(name) then
        CD.Print("target a player or give a name")
        return
    end
    store.Set(key, name)
    CD.Print(what .. " set to " .. name)
end

local function Requester(r)
    local db
    local popup
    local hideTimer
    local events = CreateFrame("Frame")

    local function Enabled()
        return db and db.enabled and ns.RaidTools.On()
    end

    local function SpellName()
        return C_Spell.GetSpellName(r.spell) or r.name
    end

    local function Ready()
        if not C_SpellBook.IsSpellKnown(r.spell) then return false end
        local info = C_Spell.GetSpellCooldown(r.spell)
        if CD.IsSecret(info) then return true end
        if info == nil then return false end
        if issecrettable and issecrettable(info) then return true end
        if CD.IsSecret(info.isActive) or CD.IsSecret(info.isOnGCD) then return true end
        return not info.isActive or info.isOnGCD
    end

    local function UpdateMacros(key)
        events:UnregisterEvent("PLAYER_REGEN_ENABLED")
        if not Enabled() then return end
        if InCombatLockdown() then
            events:RegisterEvent("PLAYER_REGEN_ENABLED")
            return
        end
        local icon = C_Spell.GetSpellTexture(r.spell)
        if (key == nil or key == "target") and C_SpellBook.IsSpellKnown(r.spell) then
            local spell = SpellName()
            local body = CD.ValidRequestName(db.target) and ("#showtooltip %s\n/cast [@%s,help,nodead][] %s"):format(spell, db.target, spell)
            local pattern = "^#showtooltip ([^\n]+)\n/cast %[@[^,\n]+,help,nodead%]%[%] %1$"
            if WriteMacro(r.castMacro, icon, body, pattern, spell) and key and body then
                CD.Print(('macro "%s" now casts on %s'):format(r.castMacro, db.target))
            end
        end
        if key == nil or key == r.from then
            local from = db[r.from]
            local body = CD.ValidRequestName(from) and ("/w " .. from .. " " .. r.short)
            if WriteMacro(r.requestMacro, icon, body, "^/w [^\n]+ " .. r.short .. "$") and key and body then
                CD.Print(('macro "%s" now whispers %s'):format(r.requestMacro, from))
            end
        end
    end

    local function Hide()
        if hideTimer then
            hideTimer:Cancel()
            hideTimer = nil
        end
        if popup and not CD.IsUnlocked(r.store) then popup:Hide() end
    end

    local function CreatePopup()
        local T, font = ns.THEME, CD.Media.Font("")
        popup = CreateFrame("Frame", nil, UIParent)
        popup:SetSize(POPUP_W, POPUP_H)
        popup:SetFrameStrata("HIGH")
        popup:SetClampedToScreen(true)
        popup:SetMovable(true)
        local back = popup:CreateTexture(nil, "BACKGROUND")
        back:SetAllPoints()
        back:SetColorTexture(T.bg.r, T.bg.g, T.bg.b, 0.9)
        CD.Border(popup)
        if r.store == "pi" then
            popup.mover = ns.UI.AttachMover(popup, r.name, CD.SavePosition(r.store), CD.REQUESTS_PAGE, PI_CARD)
        else
            popup.mover = ns.UI.AttachMover(popup, r.name, CD.SavePosition(r.store), CD.REQUESTS_PAGE, INNERVATE_CARD)
        end

        popup.icon = popup:CreateTexture(nil, "ARTWORK")
        popup.icon:SetSize(ICON, ICON)
        popup.icon:SetPoint("LEFT", PAD, 0)
        popup.icon:SetTexture(C_Spell.GetSpellTexture(r.spell))

        popup.title = popup:CreateFontString(nil, "OVERLAY")
        popup.title:SetFont(font, TITLE_SIZE, "OUTLINE")
        popup.title:SetTextColor(T.accent.r, T.accent.g, T.accent.b)
        popup.title:SetPoint("TOPLEFT", popup.icon, "TOPRIGHT", PAD, 0)
        popup.title:SetPoint("RIGHT", -PAD, 0)
        popup.title:SetJustifyH("LEFT")

        popup.sender = popup:CreateFontString(nil, "OVERLAY")
        popup.sender:SetFont(font, SENDER_SIZE, "OUTLINE")
        popup.sender:SetTextColor(T.fg.r, T.fg.g, T.fg.b)
        popup.sender:SetPoint("TOPLEFT", popup.title, "BOTTOMLEFT", 0, -6)
        popup.sender:SetJustifyH("LEFT")

        CD.Place(popup, r.store)
        popup:Hide()
    end

    local function Fill(sender)
        if not popup then CreatePopup() end
        local cfg = CD.Settings()[r.store]
        popup.title:SetText(cfg.target ~= "" and (r.short .. ": " .. cfg.target) or (r.short .. " requested"))
        popup.sender:SetText(sender)
        popup:Show()
    end

    local function Show(sender)
        Fill(sender)
        local cfg = CD.Settings()[r.store]
        if cfg.sound then PlaySound(SOUNDKIT.RAID_WARNING, "Master") end
        if hideTimer then hideTimer:Cancel() end
        hideTimer = C_Timer.NewTimer(cfg.showTime, Hide)
    end

    local function IsRequest(sender, text)
        if CD.IsSecret(text) or CD.IsSecret(sender) then return true end
        sender = Ambiguate(sender, "none")
        if not (UnitInRaid(sender) or UnitInParty(sender)) then return false end
        text = " " .. text:lower() .. " "
        return text:find("%f[%w]" .. r.word .. "%f[%W]") ~= nil or text:find(r.name:lower(), 1, true) ~= nil
    end

    events:SetScript("OnEvent", function(_, event, text, sender)
        if event == "PLAYER_REGEN_ENABLED" then
            UpdateMacros()
        elseif event == "SPELL_UPDATE_COOLDOWN" then
            if popup and popup:IsShown() and not Ready() then Hide() end
        elseif IsInGroup() and Ready() and IsRequest(sender, text) then
            Show(sender)
        end
    end)

    local WHISPERS = { "CHAT_MSG_WHISPER", "SPELL_UPDATE_COOLDOWN" }

    local spells = CreateFrame("Frame")
    local listening
    local function Refresh(key)
        local enabled = Enabled()
        local listen = enabled and C_SpellBook.IsSpellKnown(r.spell)
        if enabled then spells:RegisterEvent("SPELLS_CHANGED") else spells:UnregisterEvent("SPELLS_CHANGED") end
        for _, event in ipairs(WHISPERS) do
            if listen then events:RegisterEvent(event) else events:UnregisterEvent(event) end
        end
        if not listen or not key then
            Hide()
            if popup and (not enabled or not CD.IsUnlocked(r.store)) then
                popup.mover:SetShown(false)
                popup:Hide()
            end
        end
        if not key or key == "enabled" or listening ~= listen then
            UpdateMacros()
        elseif key == "target" or key == r.from then
            UpdateMacros(key)
        end
        listening = listen
    end

    spells:SetScript("OnEvent", function() Refresh("spells") end)
    CD.OnReady(function()
        db = CD.Settings()[r.store]
        Refresh()
    end)
    CD.Listen("Reapply", function()
        Refresh()
        if popup and Enabled() then CD.Place(popup, r.store) end
    end)
    CD.Listen("SettingsChanged", function(store, key)
        if store == r.store and db then Refresh(key) end
    end)

    CD.Listen("Unlocked", function()
        local on = Enabled() and CD.IsUnlocked(r.store) or false
        if on and not hideTimer then
            Fill(SAMPLE_SENDER)
        elseif not on and popup and not hideTimer then
            popup:Hide()
        end
        if popup then
            CD.Place(popup, r.store)
            popup.mover:SetShown(on)
        end
    end)

    table.insert(CD.tests, function() Show(SAMPLE_SENDER) end)

    CD.commands[r.targetCommand] = function(arg)
        if arg == "test" then
            Show(SAMPLE_SENDER)
            return
        end
        SetName(r.store, "target", arg, r.short .. " target")
    end

    CD.commands[r.requestCommand] = function(arg)
        SetName(r.store, r.from, arg, r.short .. " " .. r.from)
    end

    CD.help[#CD.help + 1] = ("/prt %s <name> | clear | test - (%s) set your %s target; no name uses your target")
        :format(r.targetCommand, r.from, r.short)
    CD.help[#CD.help + 1] = ("/prt %s <%s> | clear - set the %s your request macro whispers")
        :format(r.requestCommand, r.from, r.from)
end

CD.REQUESTS = REQUESTS
for _, r in ipairs(REQUESTS) do Requester(r) end
