local addonName, ns = ...

ns.AbilityPanel = ns.AbilityPanel or {}
local AbilityPanel = ns.AbilityPanel

local type     = type
local tostring = tostring
local tonumber = tonumber
local pcall    = pcall

local batch
local _currentSpellID = nil
function ns.HasAbilitySelection() return _currentSpellID ~= nil end
local _currentEntry   = nil
local _currentRowName = nil

local function getAbilityProfile(spellID)
    if not ns.savedVarsReady or not spellID then return {} end
    local p = ns:GetProfile()
    p.abilities = p.abilities or {}
    if not p.abilities[spellID] then
        p.abilities[spellID] = {}
        if p.abilitiesDefaults and ns._deepCopyMissing then
            ns._deepCopyMissing(p.abilities[spellID], p.abilitiesDefaults)
        end
    end
    return p.abilities[spellID]
end

local function buildAbilityPage(sc)
    local C = ns.UI
    if not C then return end
    local Theme = C.Theme
    local children = {}

    local spellID  = _currentSpellID
    local spellName = "No ability selected"
    if spellID and C_Spell and C_Spell.GetSpellName then
        local ok, n = pcall(C_Spell.GetSpellName, spellID)
        if ok and n then spellName = n .. " (" .. tostring(spellID) .. ")" end
    end

    local header = ns.Options:BuildCooldownHeader("ability", "cdmbars", spellID and 88 or 27)
    children[#children + 1] = C.CreateSection(sc, "Cooldown Settings: " .. spellName)

    if not spellID then
        children[#children + 1] = C.CreateHelpText(sc,
            "Select an ability in the Cooldowns preview to open its settings.")
        C.LayoutVertical(sc, children, 4, -8)
        sc:SetHeight(60)
        return
    end

    if batch and #batch > 1 then
        children[#children+1] = C.CreateHelpText(sc, ("Glow and combat visibility changes apply to %d selected icons."):format(#batch))
    end
    local function batchSetting(branch, group, field, value)
        for _, item in ipairs(batch or {}) do
            if item.spellID ~= spellID then
                local data = getAbilityProfile(item.spellID)
                data[branch] = data[branch] or {}
                local target = data[branch]
                if group then target[group] = target[group] or {} target = target[group] end
                target[field] = type(value) == "table" and CopyTable(value) or value
                ns.Bars:ApplyAbilityOptions(item.spellID)
            end
        end
    end
    local function applyAbilityOptions()
        if ns.Bars and ns.Bars.ApplyAbilityOptions then ns.Bars:ApplyAbilityOptions(spellID) end
    end

    if ns.Auras then
        local buffs, seen = ns.Auras:GetCooldownBuffChoices()
        local current = getAbilityProfile(spellID).replaceWithBuff
        table.insert(buffs, 1, { key = "none", label = "None" })
        if current and not seen[current] then
            buffs[#buffs + 1] = { key = current, label = "Unavailable buff" }
        end
        children[#children + 1] = C.CreateDropdownLikeList(sc, "Replace with active player buff", buffs,
            function() return getAbilityProfile(spellID).replaceWithBuff or "none" end,
            function(key)
                getAbilityProfile(spellID).replaceWithBuff = key ~= "none" and key or nil
                applyAbilityOptions()
            end
        )
    end

    children[#children + 1] = C.CreateCheckBox(sc, "Show your debuff time on the current target",
        function() return getAbilityProfile(spellID).targetDebuffTimer == true end,
        function(v)
            getAbilityProfile(spellID).targetDebuffTimer = v and true or nil
            applyAbilityOptions()
        end
    )

    local previewRow = CreateFrame("Frame", nil, header)
    previewRow:SetHeight(60)
    previewRow:SetPoint("TOPLEFT", header, "TOPLEFT", 12, -27)
    previewRow:SetPoint("TOPRIGHT", header, "TOPRIGHT", -12, -27)
    C.SkinPanel(previewRow)

    local previewHolder = CreateFrame("Frame", nil, previewRow)
    previewHolder:SetSize(40, 40)
    previewHolder:SetPoint("LEFT", previewRow, "LEFT", 10, 0)

    local previewTex
    if C_Spell and C_Spell.GetSpellTexture then
        local ok, t = pcall(C_Spell.GetSpellTexture, spellID)
        if ok then previewTex = t end
    end
    if ns.Widgets and ns.Widgets.Icon then
        pcall(ns.Widgets.Icon.New, ns.Widgets.Icon, previewHolder,
            { texture = previewTex, cooldown = false, stackText = false })
    end

    local previewCDText = previewHolder:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    previewCDText:SetTextColor(1, 1, 1, 1)

    local previewHint = C.Text(previewRow, C.Fonts.small, Theme.color.textDim,
        spellName)
    previewHint:SetPoint("LEFT", previewHolder, "RIGHT", 12, 0)

    local function restylePreviewImpl()
        local ap = getAbilityProfile(spellID)

        local ct = (ap.warnings and ap.warnings.cooldownText) or {}
        local fontPath = (C.ResolveFontPath and C.ResolveFontPath(ct.font))
            or "Fonts\\FRIZQT__.TTF"
        local fontSize = tonumber(ct.size) or 13
        if fontSize < 6 then fontSize = 6 elseif fontSize > 64 then fontSize = 64 end
        pcall(previewCDText.SetFont, previewCDText, fontPath, fontSize, "OUTLINE")

        if ct.enabled == false then
            previewCDText:SetText("")
        else
            previewCDText:SetText("8")
        end
        local anchor = ct.anchor or "CENTER"
        local x = ct.x or 0
        local y = ct.y or 0
        previewCDText:ClearAllPoints()
        if anchor == "BELOW_ICON" then
            previewCDText:SetPoint("TOP", previewHolder, "BOTTOM", x, y)
        elseif anchor == "ABOVE_ICON" then
            previewCDText:SetPoint("BOTTOM", previewHolder, "TOP", x, y)
        else
            previewCDText:SetPoint(anchor, previewHolder, anchor, x, y)
        end

        if ns.Glow and ns.Glow.Set and ns.Glow.Clear then
            local function glowOpts(rec)
                local opts = {}
                if rec and type(rec.style) == "string" then opts.style = rec.style end
                local c = rec and rec.color
                if type(c) == "table" then
                    opts.colorR = tonumber(c[1])
                    opts.colorG = tonumber(c[2])
                    opts.colorB = tonumber(c[3])
                    opts.colorA = tonumber(c[4])
                end
                return opts
            end
            local g = ap.glow or {}
            if g.proc and g.proc.enabled == false then
                pcall(ns.Glow.Clear, ns.Glow, previewHolder, "proc")
            else
                pcall(ns.Glow.Set, ns.Glow, previewHolder, "proc", glowOpts(g.proc))
            end
            if g.ready and g.ready.enabled == true then
                pcall(ns.Glow.Set, ns.Glow, previewHolder, "ready", glowOpts(g.ready))
            else
                pcall(ns.Glow.Clear, ns.Glow, previewHolder, "ready")
            end
            if g.maxStacks and g.maxStacks.enabled == true then
                pcall(ns.Glow.Set, ns.Glow, previewHolder, "maxStacks", glowOpts(g.maxStacks))
            else
                pcall(ns.Glow.Clear, ns.Glow, previewHolder, "maxStacks")
            end
        end
    end

    local previewBroken = false
    local function restylePreview()
        if previewBroken then return end
        local ok, err = pcall(restylePreviewImpl)
        if not ok then
            previewBroken = true
            previewRow:Hide()
            if ns.Debug and ns.Debug.Log then
                ns.Debug:Log("[AbilityPanel] sample preview failed (hidden): %s", tostring(err))
            end
        end
    end
    previewRow:SetScript("OnShow", restylePreview)
    previewRow:SetScript("OnHide", function()
        if ns.Glow and ns.Glow.ClearAll then ns.Glow:ClearAll(previewHolder) end
    end)

    children[#children + 1] = C.CreateSubSection(sc, "Proc Glow")

    children[#children + 1] = C.CreateCheckBox(sc, "Proc Glow Enabled",
        function()
            local ap = getAbilityProfile(spellID)
            return ap.glow and ap.glow.proc and ap.glow.proc.enabled ~= false
        end,
        function(v)
            local ap = getAbilityProfile(spellID)
            ap.glow = ap.glow or {}
            ap.glow.proc = ap.glow.proc or {}
            ap.glow.proc.enabled = v
            batchSetting("glow", "proc", "enabled", ap.glow.proc.enabled)
            if ns.Bars and ns.Bars.ReapplyProcGlowForSpell then
                pcall(ns.Bars.ReapplyProcGlowForSpell, ns.Bars, spellID)
            end
            restylePreview()
        end
    )

    children[#children + 1] = C.CreateDropdownLikeList(sc, "Proc Glow Style",
        ns.Glow:GetStyleChoices("blizzard"),
        function()
            local ap = getAbilityProfile(spellID)
            return (ap.glow and ap.glow.proc and ap.glow.proc.style) or "blizzard"
        end,
        function(v)
            local ap = getAbilityProfile(spellID)
            ap.glow = ap.glow or {}
            ap.glow.proc = ap.glow.proc or {}
            ap.glow.proc.style = v
            batchSetting("glow", "proc", "style", ap.glow.proc.style)
            if ns.Bars and ns.Bars.ReapplyProcGlowForSpell then
                pcall(ns.Bars.ReapplyProcGlowForSpell, ns.Bars, spellID)
            end
            restylePreview()
        end
    )

    children[#children + 1] = C.CreateColorSwatch(sc, "Proc Glow Color",
        function()
            local ap = getAbilityProfile(spellID)
            local c = ap.glow and ap.glow.proc and ap.glow.proc.color
            if c then return c[1], c[2], c[3], c[4] end
            return 1, 1, 1, 1
        end,
        function(r, g, b, a)
            local ap = getAbilityProfile(spellID)
            ap.glow = ap.glow or {}
            ap.glow.proc = ap.glow.proc or {}
            ap.glow.proc.color = { r, g, b, a }
            batchSetting("glow", "proc", "color", ap.glow.proc.color)
            if ns.Bars and ns.Bars.ReapplyProcGlowForSpell then
                pcall(ns.Bars.ReapplyProcGlowForSpell, ns.Bars, spellID)
            end
            restylePreview()
        end, { 1, 1, 1, 1 })

    children[#children + 1] = C.CreateHelpText(sc,
        "The Blizzard style uses the game's animated proc art and ignores the color. " ..
        "Color applies to the other styles.")

    children[#children + 1] = C.CreateSubSection(sc, "Ready Glow")

    children[#children + 1] = C.CreateCheckBox(sc, "Ready Glow Enabled",
        function()
            local ap = getAbilityProfile(spellID)
            return ap.glow and ap.glow.ready and ap.glow.ready.enabled == true
        end,
        function(v)
            local ap = getAbilityProfile(spellID)
            ap.glow = ap.glow or {}
            ap.glow.ready = ap.glow.ready or {}
            ap.glow.ready.enabled = v
            batchSetting("glow", "ready", "enabled", ap.glow.ready.enabled)
            if ns.Bars and ns.Bars._TickAll then
                pcall(ns.Bars._TickAll, ns.Bars)
            end
            restylePreview()
        end
    )

    children[#children + 1] = C.CreateCheckBox(sc, "Only in Combat",
        function()
            local ap = getAbilityProfile(spellID)
            return not (ap.glow and ap.glow.ready and ap.glow.ready.combatOnly == false)
        end,
        function(v)
            local ap = getAbilityProfile(spellID)
            ap.glow = ap.glow or {}
            ap.glow.ready = ap.glow.ready or {}
            ap.glow.ready.combatOnly = v and true or false
            batchSetting("glow", "ready", "combatOnly", ap.glow.ready.combatOnly)
            if ns.Bars and ns.Bars._TickAll then
                pcall(ns.Bars._TickAll, ns.Bars)
            end
        end
    )

    children[#children + 1] = C.CreateDropdownLikeList(sc, "Ready Glow Style",
        ns.Glow:GetStyleChoices("border", true),
        function()
            local ap = getAbilityProfile(spellID)
            local s = (ap.glow and ap.glow.ready and ap.glow.ready.style) or "border"
            if s == "blizzard" then s = "border" end
            return s
        end,
        function(v)
            local ap = getAbilityProfile(spellID)
            ap.glow = ap.glow or {}
            ap.glow.ready = ap.glow.ready or {}
            ap.glow.ready.style = v
            batchSetting("glow", "ready", "style", ap.glow.ready.style)
            if ns.Bars and ns.Bars._TickAll then
                pcall(ns.Bars._TickAll, ns.Bars)
            end
            restylePreview()
        end
    )

    children[#children + 1] = C.CreateColorSwatch(sc, "Ready Glow Color",
        function()
            local ap = getAbilityProfile(spellID)
            local c = ap.glow and ap.glow.ready and ap.glow.ready.color
            if c then return c[1], c[2], c[3], c[4] end
            return 0.3, 1, 0.3, 1
        end,
        function(r, g, b, a)
            local ap = getAbilityProfile(spellID)
            ap.glow = ap.glow or {}
            ap.glow.ready = ap.glow.ready or {}
            ap.glow.ready.color = { r, g, b, a }
            batchSetting("glow", "ready", "color", ap.glow.ready.color)
            if ns.Bars and ns.Bars._TickAll then
                pcall(ns.Bars._TickAll, ns.Bars)
            end
            restylePreview()
        end, { 0.3, 1, 0.3, 1 })

    children[#children + 1] = C.CreateHelpText(sc,
        "Glows while the ability is ready (ignores the global cooldown). " ..
        "'Only in Combat' limits it to combat.")

    children[#children + 1] = C.CreateSubSection(sc, "Max Stacks Glow")

    children[#children + 1] = C.CreateCheckBox(sc, "Max Stacks Glow Enabled",
        function()
            local ap = getAbilityProfile(spellID)
            return ap.glow and ap.glow.maxStacks and ap.glow.maxStacks.enabled == true
        end,
        function(v)
            local ap = getAbilityProfile(spellID)
            ap.glow = ap.glow or {}
            ap.glow.maxStacks = ap.glow.maxStacks or {}
            ap.glow.maxStacks.enabled = v
            batchSetting("glow", "maxStacks", "enabled", ap.glow.maxStacks.enabled)
            if ns.Bars and ns.Bars._TickAll then
                pcall(ns.Bars._TickAll, ns.Bars)
            end
            restylePreview()
        end
    )

    children[#children + 1] = C.CreateCheckBox(sc, "Only in Combat",
        function()
            local ap = getAbilityProfile(spellID)
            return ap.glow and ap.glow.maxStacks and ap.glow.maxStacks.combatOnly == true
        end,
        function(v)
            local ap = getAbilityProfile(spellID)
            ap.glow = ap.glow or {}
            ap.glow.maxStacks = ap.glow.maxStacks or {}
            ap.glow.maxStacks.combatOnly = v and true or false
            batchSetting("glow", "maxStacks", "combatOnly", ap.glow.maxStacks.combatOnly)
            if ns.Bars and ns.Bars._TickAll then
                pcall(ns.Bars._TickAll, ns.Bars)
            end
        end
    )

    children[#children + 1] = C.CreateDropdownLikeList(sc, "Max Stacks Glow Style",
        ns.Glow:GetStyleChoices("solid", true),
        function()
            local ap = getAbilityProfile(spellID)
            local s = (ap.glow and ap.glow.maxStacks and ap.glow.maxStacks.style) or "solid"
            if s == "blizzard" then s = "solid" end
            return s
        end,
        function(v)
            local ap = getAbilityProfile(spellID)
            ap.glow = ap.glow or {}
            ap.glow.maxStacks = ap.glow.maxStacks or {}
            ap.glow.maxStacks.style = v
            batchSetting("glow", "maxStacks", "style", ap.glow.maxStacks.style)
            if ns.Bars and ns.Bars._TickAll then
                pcall(ns.Bars._TickAll, ns.Bars)
            end
            restylePreview()
        end
    )

    children[#children + 1] = C.CreateColorSwatch(sc, "Max Stacks Glow Color",
        function()
            local ap = getAbilityProfile(spellID)
            local c = ap.glow and ap.glow.maxStacks and ap.glow.maxStacks.color
            if c then return c[1], c[2], c[3], c[4] end
            return 1, 0.5, 0, 1
        end,
        function(r, g, b, a)
            local ap = getAbilityProfile(spellID)
            ap.glow = ap.glow or {}
            ap.glow.maxStacks = ap.glow.maxStacks or {}
            ap.glow.maxStacks.color = { r, g, b, a }
            batchSetting("glow", "maxStacks", "color", ap.glow.maxStacks.color)
            if ns.Bars and ns.Bars._TickAll then
                pcall(ns.Bars._TickAll, ns.Bars)
            end
            restylePreview()
        end, { 1, 0.5, 0, 1 })

    children[#children + 1] = C.CreateHelpText(sc,
        "Glows a charge ability when all its charges are available (at max stacks). " ..
        "Only applies to abilities that have charges. 'Only in Combat' limits it to combat.")

    children[#children + 1] = C.CreateSubSection(sc, "On Cooldown State")

    children[#children + 1] = C.CreateCheckBox(sc, "Show Cooldown Text",
        function()
            local ap = getAbilityProfile(spellID)
            return ap.warnings and ap.warnings.cooldownText and ap.warnings.cooldownText.enabled ~= false
        end,
        function(v)
            local ap = getAbilityProfile(spellID)
            ap.warnings = ap.warnings or {}
            ap.warnings.cooldownText = ap.warnings.cooldownText or {}
            ap.warnings.cooldownText.enabled = v
            applyAbilityOptions()
            restylePreview()
        end
    )

    children[#children + 1] = C.CreateSlider(sc, "Cooldown Text Size", 8, 32, 1,
        function()
            local ap = getAbilityProfile(spellID)
            return (ap.warnings and ap.warnings.cooldownText and ap.warnings.cooldownText.size) or 13
        end,
        function(v)
            local ap = getAbilityProfile(spellID)
            ap.warnings = ap.warnings or {}
            ap.warnings.cooldownText = ap.warnings.cooldownText or {}
            ap.warnings.cooldownText.size = math.floor(v + 0.5)
            ap.warnings.cooldownText.custom = true
            applyAbilityOptions()
            restylePreview()
        end, 13)

    children[#children + 1] = C.CreateFontDropdown(sc, "Cooldown Text Font",
        function()
            local ap = getAbilityProfile(spellID)
            return (ap.warnings and ap.warnings.cooldownText and ap.warnings.cooldownText.font) or "default"
        end,
        function(v)
            local ap = getAbilityProfile(spellID)
            ap.warnings = ap.warnings or {}
            ap.warnings.cooldownText = ap.warnings.cooldownText or {}
            ap.warnings.cooldownText.font = v
            ap.warnings.cooldownText.custom = true
            applyAbilityOptions()
            restylePreview()
        end
    )

    children[#children + 1] = C.CreateTextAnchorDropdown(sc, "Text Anchor",
        function()
            local ap = getAbilityProfile(spellID)
            return (ap.warnings and ap.warnings.cooldownText and ap.warnings.cooldownText.anchor) or "CENTER"
        end,
        function(v)
            local ap = getAbilityProfile(spellID)
            ap.warnings = ap.warnings or {}
            ap.warnings.cooldownText = ap.warnings.cooldownText or {}
            ap.warnings.cooldownText.anchor = v
            ap.warnings.cooldownText.custom = true
            applyAbilityOptions()
            restylePreview()
        end
    )

    children[#children + 1] = C.CreateSlider(sc, "Text X Offset", -50, 50, 1,
        function()
            local ap = getAbilityProfile(spellID)
            return (ap.warnings and ap.warnings.cooldownText and ap.warnings.cooldownText.x) or 0
        end,
        function(v)
            local ap = getAbilityProfile(spellID)
            ap.warnings = ap.warnings or {}
            ap.warnings.cooldownText = ap.warnings.cooldownText or {}
            ap.warnings.cooldownText.x = math.floor(v + 0.5)
            ap.warnings.cooldownText.custom = true
            applyAbilityOptions()
            restylePreview()
        end, 0)

    children[#children + 1] = C.CreateSlider(sc, "Text Y Offset", -50, 50, 1,
        function()
            local ap = getAbilityProfile(spellID)
            return (ap.warnings and ap.warnings.cooldownText and ap.warnings.cooldownText.y) or 0
        end,
        function(v)
            local ap = getAbilityProfile(spellID)
            ap.warnings = ap.warnings or {}
            ap.warnings.cooldownText = ap.warnings.cooldownText or {}
            ap.warnings.cooldownText.y = math.floor(v + 0.5)
            ap.warnings.cooldownText.custom = true
            applyAbilityOptions()
            restylePreview()
        end, 0)

    children[#children + 1] = C.CreateSubSection(sc, "Range Indicator")

    children[#children + 1] = C.CreateCheckBox(sc, "Tint out-of-range abilities",
        function()
            local ap = getAbilityProfile(spellID)
            return ap.range and ap.range.enabled ~= false
        end,
        function(v)
            local ap = getAbilityProfile(spellID)
            ap.range = ap.range or {}
            ap.range.enabled = v
            applyAbilityOptions()
        end
    )

    children[#children + 1] = C.CreateSubSection(sc, "Resource Gating")

    children[#children + 1] = C.CreateCheckBox(sc, "Tint abilities with insufficient resources",
        function()
            local ap = getAbilityProfile(spellID)
            return ap.resourceGating and ap.resourceGating.enabled ~= false
        end,
        function(v)
            local ap = getAbilityProfile(spellID)
            ap.resourceGating = ap.resourceGating or {}
            ap.resourceGating.enabled = v
            applyAbilityOptions()
        end
    )

    children[#children + 1] = C.CreateSubSection(sc, "Visibility Conditions")

    local entry   = _currentEntry
    local rowName = _currentRowName
    if type(entry) == "table" then
        children[#children + 1] = C.CreateCheckBox(sc, "Hide Until Learned",
            function()
                return entry.hideWhileUnknown and true or false
            end,
            function(v)
                if v then
                    entry.hideWhileUnknown = true
                else
                    entry.hideWhileUnknown = nil
                end
                if rowName and ns.Bars and ns.Bars.RebuildRow then
                    pcall(ns.Bars.RebuildRow, ns.Bars, rowName)
                end
            end
        )
        children[#children + 1] = C.CreateHelpText(sc,
            "When on, this bar slot is removed entirely while the spell is unlearned " ..
            "(no greyed icon, no gap) and reappears automatically when learned. " ..
            "When off (default), an unlearned spell shows greyed in place.")
    end

    children[#children + 1] = C.CreateCheckBox(sc, "Combat Only",
        function()
            local ap = getAbilityProfile(spellID)
            return ap.visibility and ap.visibility.combatOnly == true
        end,
        function(v)
            local ap = getAbilityProfile(spellID)
            ap.visibility = ap.visibility or {}
            ap.visibility.combatOnly = v
            batchSetting("visibility", nil, "combatOnly", v)
            applyAbilityOptions()
        end
    )

    local totalH = C.LayoutVertical(sc, children, 4, -8)
    sc:SetHeight(math.max(totalH, 10))
end

function AbilityPanel:OpenForSpell(spellID, context, group)
    batch = group
    _currentSpellID = spellID
    if type(context) == "table" then
        _currentEntry   = context.entry
        _currentRowName = context.rowName
    else
        _currentEntry   = nil
        _currentRowName = nil
    end
    if ns.Options then
        ns.Options:Open()
        ns.Options:SelectPage("ability", true)
    end
end

ns.Options:RegisterPage({
    key   = "ability",
    label = "CDM Settings",
    sidebarParent = "cdmbars",
    restorePage = "cdmbars",
    build = buildAbilityPage,
})

ns:RegisterMessage("PROFILE_CHANGED", function() batch = nil end)
