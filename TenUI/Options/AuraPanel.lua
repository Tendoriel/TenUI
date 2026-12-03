local addonName, ns = ...

ns.AuraPanel = ns.AuraPanel or {}
local AuraPanel = ns.AuraPanel

local type     = type
local tostring = tostring
local tonumber = tonumber
local pcall    = pcall
local ipairs   = ipairs

local _selectedAuraContainer = "TrackedBars"
local batch
local _currentAuraSpellID    = nil
function ns.HasAuraSelection() return _currentAuraSpellID ~= nil end
local _currentAuraContainer  = nil
local _currentAuraCooldownID = nil

local function getAuraProfile(spellID)
    if not ns.savedVarsReady or not spellID then return {} end
    local p = ns:GetProfile()
    p.auras = p.auras or {}
    if not p.auras[spellID] then
        p.auras[spellID] = {}
    end
    return p.auras[spellID]
end

local function auraModuleSettings()
    if ns.Auras and ns.Auras.profileRef then
        return ns.Auras.profileRef
    end
    if not ns.savedVarsReady then return {} end
    local p = ns:GetProfile()
    p.modules = p.modules or {}
    p.modules.Auras = p.modules.Auras or {}
    return p.modules.Auras
end

local function getActiveAuras(containerKey)
    local displayType = containerKey
    local list
    if ns.Auras and ns.Auras.GetConfiguredAuraList then
        local ok, configured = pcall(ns.Auras.GetConfiguredAuraList, ns.Auras, displayType)
        if ok and type(configured) == "table" then
            list = configured
        end
    end
    if list == nil and ns.Auras and ns.Auras.GetTrackedAuraList then
        local ok, fallback = pcall(ns.Auras.GetTrackedAuraList, ns.Auras, displayType)
        if ok and type(fallback) == "table" then
            list = fallback
        end
    end
    if type(list) ~= "table" then return {} end

    local knownOnly = auraModuleSettings().showKnownOnly == true
    local result = {}
    for _, entry in ipairs(list) do
        if not (knownOnly and entry.isKnown == false) then
            result[#result + 1] = {
                cooldownID      = entry.cooldownID,
                spellID         = entry.spellID,
                stableEntryID   = entry.stableEntryID,
                label           = entry.label or entry.displayName or ("aura:?"),
                source          = entry.source,
                icon            = entry.displayIcon or entry.icon,
                active          = entry.active,
                isKnown         = entry.isKnown,
                cdmTracked      = entry.cdmTracked,
                blizzardDisplay = entry.blizzardDisplay,
                displayTarget   = entry.displayTarget,
                displayEnabled  = entry.displayEnabled,
            }
        end
    end
    return result
end

local _auraListFrame = nil
local _relayoutAuraPage = nil
local _updateAuraPreview = nil

local function makeRowCheck(C, row, initial, onToggle)
    local Theme = C.Theme
    local btn = CreateFrame("Button", nil, row)
    btn:SetSize(18, 18)
    local bg = C.Rect(btn, "BACKGROUND", Theme.color.input)
    bg:SetAllPoints(btn)
    local border = C.Border(btn, Theme.color.lineSoft)
    local mark = btn:CreateTexture(nil, "ARTWORK")
    mark:SetPoint("TOPLEFT", btn, "TOPLEFT", 4, -4)
    mark:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -4, 4)
    mark:SetAllPoints(btn)
    mark:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    mark:SetVertexColor(unpack(Theme.color.violet))
    local checked = initial and true or false
    mark:SetShown(checked)
    function btn.GetChecked(self) return checked end
    function btn.SetChecked(self, v)
        checked = v and true or false
        mark:SetShown(checked)
    end
    btn:SetScript("OnClick", function(self)
        checked = not checked
        mark:SetShown(checked)
        local fn = self._onToggle or onToggle
        if type(fn) == "function" then pcall(fn, self) end
    end)
    btn:SetScript("OnEnter", function() border.SetColor(unpack(Theme.color.line)) end)
    btn:SetScript("OnLeave", function() border.SetColor(unpack(Theme.color.lineSoft)) end)
    return btn
end

local function openBlizzardCDM()
    if not ns.Auras then return end
    local ok, reason = ns.Auras:OpenBlizzardCDMSettings()
    if not ok then
        local msg = "TenUI: Blizzard Cooldown Manager is unavailable."
        if reason == "combat" then
            msg = "TenUI: open Cooldown Manager after combat."
        elseif reason == "restricted" then
            msg = "TenUI: Cooldown Manager cannot be opened during an active encounter or Mythic+ run."
        end
        UIErrorsFrame:AddMessage(msg, 1, 0.4, 0.4)
    end
end

local function rebuildAuraList()
    if not (_auraListFrame and ns.UI) then return end
    local C = ns.UI
    local Theme = C.Theme
    C.ClearChildren(_auraListFrame)

    local auras = getActiveAuras(_selectedAuraContainer)
    local previewItems = {}
    local respectCDM = ns.Auras and ns.Auras.GetRespectCDMHidden and ns.Auras:GetRespectCDMHidden()
    for _, aura in ipairs(auras) do
        if aura.displayEnabled ~= false and (aura.displayTarget ~= nil or aura.cdmTracked ~= false or not respectCDM) then
            previewItems[#previewItems + 1] = { spellID = aura.spellID, cooldownID = aura.cooldownID,
                label = aura.label, texture = aura.icon, key = aura.stableEntryID }
        end
    end
    if _updateAuraPreview then _updateAuraPreview({ previewItems }) end
    if #auras == 0 then
        local note = C.Text(_auraListFrame, C.Fonts.small, Theme.color.textDim,
            "No auras in this category. Check the tracked lists in Blizzard Cooldown Manager.")
        note:SetPoint("TOPLEFT", _auraListFrame, "TOPLEFT", 0, -8)
        _auraListFrame:SetHeight(32)
        if _relayoutAuraPage then _relayoutAuraPage() end
        return
    end

    local ROW_H  = 24
    local ICON_W = 20
    local totalH = 0
    for idx, aura in ipairs(auras) do
        local row = CreateFrame("Frame", nil, _auraListFrame)
        row:SetPoint("TOPLEFT",  _auraListFrame, "TOPLEFT",  0, -totalH)
        row:SetPoint("TOPRIGHT", _auraListFrame, "TOPRIGHT", -4, -totalH)
        row:SetHeight(ROW_H)
        local baseAlpha = (idx % 2 == 0) and 0.05 or 0.02
        local rowBg = row:CreateTexture(nil, "BACKGROUND")
        rowBg:SetAllPoints(row)
        rowBg:SetColorTexture(1, 1, 1, baseAlpha)

        local capturedSpellID    = aura.spellID
        local capturedCooldownID = aura.cooldownID
        local capturedKey        = aura.stableEntryID or (capturedCooldownID and ("cdm:" .. capturedCooldownID)) or aura.spellID
        local function getEnabled()
            if not (ns.savedVarsReady and capturedKey) then return true end
            local p = ns:GetProfile()
            p.auras = p.auras or {}
            local rec = p.auras[capturedKey]
            if type(rec) == "table" and rec.enabled ~= nil then
                return rec.enabled ~= false
            end
            if capturedSpellID and capturedSpellID ~= capturedKey then
                local legacy = p.auras[capturedSpellID]
                if type(legacy) == "table" and legacy.enabled ~= nil then
                    return legacy.enabled ~= false
                end
            end
            return aura.displayEnabled ~= false
        end
        local cbFrame = makeRowCheck(C, row, getEnabled())
        cbFrame:SetPoint("LEFT", row, "LEFT", 2, 0)

        local iconTex = row:CreateTexture(nil, "ARTWORK")
        iconTex:SetSize(ICON_W, ICON_W)
        iconTex:SetPoint("LEFT", cbFrame, "RIGHT", 4, 0)
        if aura.icon then
            iconTex:SetTexture(aura.icon)
            iconTex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        else
            iconTex:SetColorTexture(0.18, 0.20, 0.28, 1)
        end

        local nameLabel = C.Text(row, C.Fonts.value, Theme.color.text, tostring(aura.label))
        nameLabel:SetPoint("LEFT", iconTex, "RIGHT", 6, 0)
        nameLabel:SetPoint("RIGHT", row, "RIGHT", -245, 0)
        nameLabel:SetJustifyH("LEFT")
        nameLabel:SetWordWrap(false)

        local moveBtn = nil
        if capturedCooldownID and ns.savedVarsReady then
            local targetMode = (_selectedAuraContainer == "TrackedBars") and "icon" or "bar"
            local moveLabel = (targetMode == "bar") and "-> Bar" or "-> Icon"
            moveBtn = C.CreateCompactButton(row, moveLabel, function()
                if not ns.savedVarsReady then return end
                local profileKey = "cdm:" .. tostring(capturedCooldownID)
                local ap = getAuraProfile(profileKey)
                local cdmDefaultMode = (aura.blizzardDisplay == "TrackedBars") and "bar" or "icon"
                if aura.cdmTracked ~= false and cdmDefaultMode == targetMode then
                    ap.displayTarget = nil
                else
                    ap.displayTarget = targetMode
                end
                if ns.Auras then
                    if ns.Auras.RefreshTrackedAuraCatalog then
                        ns.Auras:RefreshTrackedAuraCatalog()
                    end
                    if ns.Auras.RequestRefresh then
                        ns.Auras:RequestRefresh()
                    end
                end
                rebuildAuraList()
            end, 54)
            moveBtn:SetHeight(18)
            moveBtn:SetPoint("RIGHT", row, "RIGHT", -4, 0)
            moveBtn:HookScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:AddLine(targetMode == "bar" and "Move to Tracked Bars" or "Move to Tracked Icons")
                local cdmWhere = (aura.cdmTracked == false) and "Not displayed"
                    or (aura.blizzardDisplay == "TrackedBars" and "Tracked Bars" or "Tracked Icons")
                GameTooltip:AddLine("Blizzard CDM: " .. cdmWhere, 0.75, 0.78, 0.86, true)
                GameTooltip:Show()
            end)
            moveBtn:HookScript("OnLeave", function() GameTooltip:Hide() end)
        end

        local cdmBtn = C.CreateCompactButton(row, "CDM", openBlizzardCDM, 40)
        cdmBtn:SetHeight(18)
        if moveBtn then
            cdmBtn:SetPoint("RIGHT", moveBtn, "LEFT", -4, 0)
        else
            cdmBtn:SetPoint("RIGHT", row, "RIGHT", -4, 0)
        end
        cdmBtn:Hide()
        cdmBtn:HookScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine("Open Blizzard Cooldown Manager")
            GameTooltip:AddLine("Opens Blizzard's tracked lists directly. TenUI reopens when you close it.", 0.8, 0.8, 0.8, true)
            GameTooltip:Show()
        end)
        cdmBtn:HookScript("OnLeave", function() GameTooltip:Hide() end)

        local stateLabel = C.Text(row, C.Fonts.small, Theme.color.textDim)
        stateLabel:SetJustifyH("RIGHT")

        local function anchorStateTo(rightAnchor)
            stateLabel:ClearAllPoints()
            if rightAnchor then
                stateLabel:SetPoint("RIGHT", rightAnchor, "LEFT", -6, 0)
            else
                stateLabel:SetPoint("RIGHT", row, "RIGHT", -4, 0)
            end
        end

        local function refreshStateLabel()
            local displayOn = getEnabled()
            local notPinned = displayOn and (aura.cdmTracked == false) and (aura.displayTarget == nil)
            if aura.isKnown == false then
                cdmBtn:Hide()
                anchorStateTo(moveBtn)
                stateLabel:SetText("|cff8a8f9eUnlearned|r")
                stateLabel:Show()
            elseif not displayOn then
                cdmBtn:Hide()
                anchorStateTo(moveBtn)
                stateLabel:SetText("|cffb05555Off in TenUI|r")
                stateLabel:Show()
            elseif aura.displayTarget == "bar" or aura.displayTarget == "icon" then
                cdmBtn:Hide()
                anchorStateTo(moveBtn)
                local tenText = aura.displayTarget == "bar" and "|cffb48ef0TenUI: Bar|r" or "|cffb48ef0TenUI: Icon|r"
                local cdmTag = aura.cdmTracked == false and "|cffe6a23c(CDM: Off)|r"
                    or (aura.blizzardDisplay == "TrackedBars" and "|cff7f8699(CDM: Bar)|r" or "|cff7f8699(CDM: Icon)|r")
                stateLabel:SetText(tenText .. " " .. cdmTag)
                stateLabel:Show()
            elseif notPinned then
                cdmBtn:Show()
                anchorStateTo(cdmBtn)
                stateLabel:SetText(respectCDM and "|cffe6a23cHidden in CDM|r" or "|cffe6a23cCDM: Off|r")
                stateLabel:Show()
            else
                cdmBtn:Hide()
                anchorStateTo(moveBtn)
                stateLabel:SetText(aura.blizzardDisplay == "TrackedBars" and "|cff5cc8ffCDM: Bar|r" or "|cff5cc8ffCDM: Icon|r")
                stateLabel:Show()
            end
        end
        refreshStateLabel()

        cbFrame._onToggle = function(self)
            if not (ns.savedVarsReady and capturedKey) then
                self:SetChecked(true)
                return
            end
            local ap = getAuraProfile(capturedKey)
            ap.enabled = self:GetChecked() and true or false
            refreshStateLabel()
            if ns.Auras and ns.Auras.OnAuraEnabledChanged then
                pcall(ns.Auras.OnAuraEnabledChanged, ns.Auras, capturedKey, ap.enabled)
            end
            rebuildAuraList()
        end

        local hintLabel = C.Text(row, C.Fonts.small, Theme.color.textFaint, "Right-click to edit")
        if moveBtn then
            hintLabel:SetPoint("RIGHT", moveBtn, "LEFT", -6, 0)
        else
            hintLabel:SetPoint("RIGHT", row, "RIGHT", -4, 0)
        end
        hintLabel:Hide()

        row:EnableMouse(true)
        row:SetScript("OnMouseUp", function(self, btn)
            if capturedSpellID and btn == "RightButton" then
                AuraPanel:OpenForAura(capturedSpellID, _selectedAuraContainer,
                    aura.cooldownID)
            end
        end)
        row:SetScript("OnEnter", function()
            rowBg:SetColorTexture(unpack(Theme.color.selected))
            stateLabel:Hide()
            cdmBtn:Hide()
            hintLabel:Show()
        end)
        row:SetScript("OnLeave", function()
            rowBg:SetColorTexture(1, 1, 1, baseAlpha)
            hintLabel:Hide()
            refreshStateLabel()
        end)

        totalH = totalH + ROW_H + 2
    end
    _auraListFrame:SetHeight(math.max(totalH, 30))
    if _relayoutAuraPage then _relayoutAuraPage() end
end

ns:RegisterMessage("AURA_LIST_UPDATED", function()
    if _auraListFrame and _auraListFrame.IsVisible and _auraListFrame:IsVisible() then
        rebuildAuraList()
    end
end)

local function saveAuraContainer(key)
    _selectedAuraContainer = key
    local ui = ns.GetUIState and ns:GetUIState()
    if ui and ui.lastOptionsSub then ui.lastOptionsSub.auras = key end
    if ns.savedVarsReady then
        local p = ns:GetProfile()
        p.modules = p.modules or {}
        p.modules.Options = p.modules.Options or {}
        p.modules.Options.selectedAuraContainer = key
    end
end

function AuraPanel:OpenList(key)
    saveAuraContainer(key)
    ns.Options:SelectPage("auras", true)
end

local function buildAuraPage(sc)
    local C = ns.UI
    if not C then return end
    local children = {}
    ns.Options:AddCooldownNotice(sc, children)

    if ns.Auras and ns.Auras._enabled and not InCombatLockdown() then
        ns.Auras:RefreshTrackedAuraCatalog()
    end

    do
        local ui = ns.GetUIState and ns:GetUIState()
        local savedContainer = ui and ui.lastOptionsSub and ui.lastOptionsSub.auras
        if not savedContainer and ns.savedVarsReady then
            local p = ns:GetProfile()
            if p.modules and p.modules.Options then
                savedContainer = p.modules.Options.selectedAuraContainer
            end
        end
        if savedContainer == "TrackedIcon" or savedContainer == "TrackedBars" then
            _selectedAuraContainer = savedContainer
        end
    end

    sc.searchTab = _selectedAuraContainer
    local containerKey = _selectedAuraContainer
    local header = ns.Options:BuildCooldownHeader("auras", containerKey, 64)
    _updateAuraPreview = ns.Options:CreateCooldownStrip(header, -29, {
        resize = function(height) ns.Options:GetPinnedHeader("auras", height) end,
        select = function(item, group) AuraPanel:OpenForAura(item.spellID, containerKey, item.cooldownID, group) end,
        move = function(source, _, index, item)
            if item and ns.Auras:MoveTrackedEntry(containerKey, source.item.key, item.key, source.index < index) then
                rebuildAuraList()
            end
        end,
    }, "No enabled auras in this group.")
    local layout = C.CreateCompactButton(header, "Group Layout", function()
        ns.Options:OpenLayoutForAnchor(containerKey)
    end, 110)
    layout:SetPoint("TOPRIGHT", header, "TOPRIGHT", -12, 0)

    children[#children + 1] = C.CreateSection(sc, containerKey == "TrackedBars" and "Tracked Bars" or "Tracked Icons")

    local depNote = C.CreateHelpText and C.CreateHelpText(sc,
        "Synced with Blizzard Cooldown Manager. Toggle checkmarks to show/hide in TenUI, use -> Bar / -> Icon to move between lists, or right-click an aura for detailed settings.")
    if depNote then children[#children + 1] = depNote end

    children[#children + 1] = C.CreateButton(sc, "Open Blizzard Cooldown Manager", openBlizzardCDM)

    children[#children + 1] = C.CreateButton(sc, "Refresh Aura List", function()
        if ns.Auras and ns.Auras.RefreshTrackedAuraCatalog then
            pcall(ns.Auras.RefreshTrackedAuraCatalog, ns.Auras)
        elseif ns.Auras and ns.Auras.ScanBlizzardCDMAuras then
            pcall(ns.Auras.ScanBlizzardCDMAuras, ns.Auras)
        end
        rebuildAuraList()
    end)

    children[#children + 1] = C.CreateSubSection(sc, "Tracked Auras")
    children[#children + 1] = C.CreateCheckBox(sc, "Show Known Spells Only", function()
        return auraModuleSettings().showKnownOnly == true
    end, function(value)
        auraModuleSettings().showKnownOnly = value and true or false
        rebuildAuraList()
    end)
    local auraContainer = CreateFrame("Frame", nil, sc)
    auraContainer:SetHeight(80)
    _auraListFrame = auraContainer
    children[#children + 1] = auraContainer

    local displaySection = C.CreateSection(sc, "Display Settings")
    children[#children + 1] = displaySection
    local display = C.CreateCompactButton(header, "Display Settings", function()
        local scroll = sc:GetParent()
        local top, sectionTop = sc:GetTop(), displaySection:GetTop()
        if top and sectionTop then
            scroll:SetVerticalScroll(math.min(top - sectionTop, scroll:GetVerticalScrollRange()))
        end
    end, 140)
    C.SizePeers({display, layout})
    display:SetPoint("RIGHT", layout, "LEFT", -6, 0)

    children[#children + 1] = C.CreateHelpText(sc,
        "If the same aura is in both Tracked Icons and Tracked Bars, only one shows it. Choose which.")

    children[#children + 1] = C.CreateDropdownLikeList(sc, "Duplicate aura shown in",
        {
            { key = "bar",  label = "Bars only (default)" },
            { key = "icon", label = "Icons only" },
        },
        function()
            if ns.Auras and ns.Auras.GetCrossViewerPrefer then
                return ns.Auras:GetCrossViewerPrefer()
            end
            return "bar"
        end,
        function(v)
            if ns.Auras and ns.Auras.SetCrossViewerPrefer then
                ns.Auras:SetCrossViewerPrefer(v)
            end
        end
    )

    children[#children + 1] = C.CreateCheckBox(sc,
        "Hide auras disabled in Blizzard Cooldown Manager",
        function()
            if ns.Auras and ns.Auras.GetRespectCDMHidden then
                return ns.Auras:GetRespectCDMHidden()
            end
            return false
        end,
        function(v)
            if ns.Auras and ns.Auras.SetRespectCDMHidden then
                ns.Auras:SetRespectCDMHidden(v)
            end
            rebuildAuraList()
        end
    )

    if containerKey == "TrackedIcon" then
        children[#children + 1] = C.CreateCheckBox(sc, "Show Duration Swipe",
            function() return not ns.Auras or ns.Auras:GetIconDurationSwipe() end,
            function(v) if ns.Auras then ns.Auras:SetIconDurationSwipe(v) end end
        )
    else
        children[#children + 1] = C.CreateCheckBox(sc, "Show Icon on Bars",
            function() return not ns.Auras or ns.Auras:GetBarShowIcon() end,
            function(v) if ns.Auras then ns.Auras:SetBarShowIcon(v) end end
        )
        children[#children + 1] = C.CreateCheckBox(sc, "Keep inactive bars visible",
            function() return ns.Auras and ns.Auras:GetBarShowInactive() end,
            function(v) if ns.Auras then ns.Auras:SetBarShowInactive(v) end end
        )
    end

    children[#children + 1] = C.CreateSlider(sc, "Timer decimals below (0 = off)", 0, 15, 1,
        function()
            local profile = ns.Auras and ns.Auras.profileRef
            return tonumber(profile and profile.timerDecimals) or 0
        end,
        function(v)
            local auras = ns.Auras
            if auras and auras.profileRef then
                auras.profileRef.timerDecimals = v > 0 and math.floor(v + 0.5) or nil
                auras:RequestRefresh()
            end
        end, 0)

    children[#children + 1] = C.CreateDropdownLikeList(sc, "Tracked aura tooltips", {
        { key = "always", label = "Always" },
        { key = "outOfCombat", label = "Out of combat" },
        { key = "off", label = "Off" },
    }, function()
        local profile = ns.Auras and ns.Auras.profileRef
        return profile and profile.tooltipMode or "always"
    end, function(value)
        local auras = ns.Auras
        if auras and auras.profileRef then
            auras.profileRef.tooltipMode = value ~= "always" and value or nil
            auras:RequestRefresh()
        end
    end)

    children[#children + 1] = C.CreateCheckBox(sc, "Show Blizzard's Pandemic warning",
        function() return ns.Auras and ns.Auras:IsPandemicEnabled() or false end,
        function(v) if ns.Auras then ns.Auras:SetPandemicEnabled(v) end end
    )

    do
        local kind = containerKey == "TrackedIcon" and "icon" or "bar"
        children[#children + 1] = C.CreateCheckBox(sc, "Show stacks",
            function()
                local profile = ns.Auras and ns.Auras.profileRef
                local options = profile and profile[kind .. "s"]
                return not (options and options.showStackText == false)
            end,
            function(v)
                local auras = ns.Auras
                if auras and auras.profileRef then
                    auras.profileRef[kind .. "s"].showStackText = v
                    auras:RequestRefresh()
                end
            end
        )
        children[#children + 1] = C.CreateCheckBox(sc, "Active aura highlight",
            function() return ns.Auras and ns.Auras:IsActiveGlowEnabled(kind) end,
            function(v) if ns.Auras then ns.Auras:SetActiveGlowEnabled(v, kind) end end
        )
    end

    children[#children + 1] = C.CreateSubSection(sc, "Timer Colors")
    children[#children + 1] = C.CreateCheckBox(sc, "Color expiring aura timers",
        function() return ns.Auras and ns.Auras:GetLowTimeTextEnabled() end,
        function(v) if ns.Auras then ns.Auras:SetLowTimeTextEnabled(v) end end
    )
    children[#children + 1] = C.CreateSlider(sc, "Low time (seconds)", 1, 60, 1,
        function()
            if not ns.Auras then return 5 end
            local _, threshold = ns.Auras:GetLowTimeTextConfig()
            return threshold
        end,
        function(v) if ns.Auras then ns.Auras:SetLowTimeTextThreshold(v) end end, 5)
    children[#children + 1] = C.CreateColorSwatch(sc, "Low-time color",
        function()
            if not ns.Auras then return 1, 0.15, 0.1, 1 end
            return select(7, ns.Auras:GetLowTimeTextConfig())
        end,
        function(r, g, b)
            if ns.Auras then ns.Auras:SetLowTimeTextLowRGB(r, g, b) end
        end, { 1, 0.15, 0.1, 1 })

    _relayoutAuraPage = function()
        local h = C.LayoutVertical(sc, children, 4, -8)
        sc:SetHeight(math.max(h, 10))
    end

    _relayoutAuraPage()

    rebuildAuraList()
end

local function buildAuraSettingsPage(sc)
    local C = ns.UI
    if not C then return end
    local children = {}

    local spellID   = _currentAuraSpellID
    local spellName = "No aura selected"
    if spellID and C_Spell and C_Spell.GetSpellName then
        local ok, n = pcall(C_Spell.GetSpellName, spellID)
        if ok and n then spellName = n .. " (" .. tostring(spellID) .. ")" end
    end

    local header = ns.Options:BuildCooldownHeader("aura_settings", _currentAuraContainer, spellID and 82 or 27)
    children[#children + 1] = C.CreateSection(sc, "Aura Settings: " .. spellName)

    if not spellID then
        children[#children + 1] = C.CreateHelpText(sc,
            "Select an aura in Tracked Icons or Tracked Bars to open its settings.")
        C.LayoutVertical(sc, children, 4, -8)
        sc:SetHeight(60)
        return
    end

    local key = _currentAuraCooldownID and ("cdm:" .. _currentAuraCooldownID) or spellID
    local category = _currentAuraContainer == "TrackedBars" and "Tracked Bars" or "Tracked Icons"
    children[#children + 1] = C.CreateCheckBox(sc, "Show in " .. category,
        function()
            local profile = ns.savedVarsReady and ns:GetProfile()
            local auras = profile and profile.auras
            local aura = auras and (auras[key] or auras[spellID])
            return not (aura and aura.enabled == false)
        end,
        function(v)
            getAuraProfile(key).enabled = v
            if ns.Auras then ns.Auras:OnAuraEnabledChanged(key, v) end
        end
    )
    if _currentAuraCooldownID then
        children[#children + 1] = C.CreateDropdownLikeList(sc, "Display in", {
            {key="cdm", label="Follow Blizzard CDM"}, {key="icon", label="Tracked Icons"},
            {key="bar", label="Tracked Bars"},
        }, function() return getAuraProfile(key).displayTarget or "cdm" end, function(value)
            getAuraProfile(key).displayTarget = value ~= "cdm" and value or nil
            ns.Auras:RefreshTrackedAuraCatalog()
            ns.Auras:RequestRefresh()
            local list = ns.Auras:GetConfiguredAuraList("TrackedBars")
            local dest = "TrackedIcon"
            for _, entry in ipairs(list) do
                if entry.stableEntryID == key then dest = "TrackedBars" break end
            end
            AuraPanel:OpenForAura(spellID, dest, _currentAuraCooldownID)
        end)
    end
    children[#children + 1] = C.CreateButton(sc, "Open Blizzard Cooldown Manager", openBlizzardCDM)

    if _currentAuraContainer == "TrackedBars" and ns.Auras then
        local barKey = _currentAuraCooldownID and key or ("spell:" .. spellID)
        local function barSettings()
            return ns.Auras:GetTrackedBarSettings(barKey) or {}
        end
        local function editBar()
            local record = getAuraProfile(barKey)
            record.barDisplay = record.barDisplay or {}
            return record.barDisplay
        end
        local function rebuild()
            C_Timer.After(0, function()
                if ns.Options:GetCurrentPage() == "aura_settings" and _currentAuraSpellID == spellID then
                    ns.Options:RebuildPage("aura_settings")
                end
            end)
        end
        local function setBar(field, value)
            editBar()[field] = value
            ns.Auras:RequestRefresh()
        end
        local function setAppearance(field, value)
            local settings = editBar()
            settings.appearance = settings.appearance or {}
            settings.appearance[field] = value
            ns.Auras:RequestRefresh()
        end

        children[#children + 1] = C.CreateSection(sc, "Bar Settings")
        children[#children + 1] = C.CreateDropdownLikeList(sc, "Visibility", {
            { key = "group", label = "Use group setting" },
            { key = "active", label = "Only while active" },
            { key = "always", label = "Keep visible" },
        }, function() return barSettings().visibility or "group" end,
            function(value) setBar("visibility", value ~= "group" and value or nil) end)
        children[#children + 1] = C.CreateCheckBox(sc, "Independent position", function()
            return barSettings().independent == true
        end, function(value)
            setBar("independent", value and true or nil)
            rebuild()
        end)
        if barSettings().independent then
            for _, axis in ipairs({ { key = "x", label = "X from group", default = 0 },
                                     { key = "y", label = "Y from group", default = 40 } }) do
                children[#children + 1] = C.CreateSlider(sc, axis.label, -800, 800, 1,
                    function() return barSettings()[axis.key] or axis.default end,
                    function(value) setBar(axis.key, value) end)
            end
        end
        local function currentFill()
            local visuals = ns.GetLayoutVisuals and ns:GetLayoutVisuals("TrackedBars")
            return (barSettings().appearance or {}).fill or (visuals and visuals.fillColor) or {1, 1, 1, 1}
        end
        children[#children+1] = C.CreateCheckBox(sc, "Custom color for this aura", function()
            return (barSettings().appearance or {}).fill ~= nil
        end, function(enabled)
            setAppearance("fill", enabled and {unpack(currentFill())} or nil)
            rebuild()
        end)
        if (barSettings().appearance or {}).fill then
            children[#children].layoutGroup = "auraFill"
            children[#children+1] = C.CreateColorSwatch(sc, "Bar fill color", function() return unpack(currentFill()) end,
                function(...) setAppearance("fill", {...}) end)
            children[#children].layoutGroup = "auraFill"
        end
        for _, field in ipairs({ { key = "showIcon", label = "Show icon" }, { key = "showName", label = "Show name" },
                                { key = "showTimer", label = "Show timer" }, { key = "reverseFill", label = "Reverse fill" } }) do
            children[#children + 1] = C.CreateCheckBox(sc, field.label, function()
                local value = (barSettings().appearance or {})[field.key]
                if value ~= nil then return value end
                local group = ns.Auras.profileRef and ns.Auras.profileRef.bars or {}
                return field.key ~= "reverseFill" and group[field.key] ~= false
            end, function(value) setAppearance(field.key, value) end)
        end

        local copyChoices = { { key = "group", label = "Use group appearance" } }
        for _, entry in ipairs(getActiveAuras("TrackedBars")) do
            if entry.displayEnabled and entry.stableEntryID and entry.stableEntryID ~= barKey then
                copyChoices[#copyChoices + 1] = { key = entry.stableEntryID, label = entry.label }
            end
        end
        table.insert(copyChoices, 1, { key = "choose", label = "Choose appearance…" })
        children[#children + 1] = C.CreateDropdownLikeList(sc, "Copy appearance from", copyChoices,
            function() return "choose" end, function(source)
                if source == "choose" then return end
                local appearance = ns.Auras:GetTrackedBarAppearance(source)
                local copy = appearance and {} or nil
                if copy then ns._deepCopyMissing(copy, appearance) end
                setBar("appearance", copy)
                rebuild()
            end)
    end

    local function getGlow(kind)
        return ns.Auras and ns.Auras:GetAuraGlowSettings(kind == "maxStacks" and spellID or key, spellID, kind)
    end

    local gainToggle
    local activeModeControl
    local function writeGlow(targetKey, targetSpell, kind, setting, value)
        if not ns.Auras then return end
        if kind == "maxStacks" then
            -- A different trinket may reuse the same Blizzard cooldown slot.
            targetKey = targetSpell
            if not targetKey then return end
        end
        local existing = ns.Auras:GetAuraGlowSettings(targetKey, targetSpell, kind)
        local aura = getAuraProfile(targetKey)
        local allGlows, glow = {}, {}
        if type(aura.glow) == "table" then ns._deepCopyMissing(allGlows, aura.glow) end
        if existing then ns._deepCopyMissing(glow, existing) end
        glow.mode = ns.Auras:GetAuraGlowMode(glow, kind)
        if setting == "style" and glow.mode == "inherit"
            and (kind == "gain" or (kind == "activeAura" and ns.Glow:GetStyleRenderer(value))) then
            glow.mode = "on"
        end
        glow[setting] = type(value) == "table" and CopyTable(value) or value
        if kind == "activeAura" then glow.useGroup = glow.mode == "inherit" or nil end
        allGlows[kind] = glow
        aura.glow = allGlows
    end
    if batch and #batch > 1 then
        children[#children+1] = C.CreateHelpText(sc, ("Glow changes apply to %d selected auras."):format(#batch))
    end
    local function setGlow(kind, setting, value)
        writeGlow(key, spellID, kind, setting, value)
        for _, item in ipairs(batch or {}) do
            local target = item.cooldownID and ("cdm:" .. item.cooldownID) or item.spellID
            if target ~= key then writeGlow(target, item.spellID, kind, setting, value) end
        end
        ns.Auras:RequestRefresh()
        if gainToggle and kind == "gain" then gainToggle.Refresh() end
        if activeModeControl and kind == "activeAura" then activeModeControl.Refresh() end
    end

    local glowModes = {
        { key = "inherit", label = "Use display default" },
        { key = "on", label = "On for this aura" },
        { key = "off", label = "Off" },
    }
    local function addGlowMode(label, kind)
        local control = C.CreateDropdownLikeList(sc, label, glowModes,
            function() return ns.Auras and ns.Auras:GetAuraGlowMode(getGlow(kind), kind) or "inherit" end,
            function(v) setGlow(kind, "mode", v) end
        )
        children[#children + 1] = control
        return control
    end
    local function addGlowStyle(label, kind, choices)
        local default = choices[1].key
        for _, choice in ipairs(ns.Glow:GetStyleChoices(nil, kind ~= "gain")) do
            if choice.key ~= default then choices[#choices + 1] = choice end
        end
        children[#children + 1] = C.CreateDropdownLikeList(sc, label, choices,
            function()
                local glow = getGlow(kind)
                local style = glow and glow.style
                for _, choice in ipairs(choices) do
                    if choice.key == style then return style end
                end
                return default
            end,
            function(v) setGlow(kind, "style", v) end
        )
    end
    local glowColors = {}
    local function addGlowColor(label, kind, default)
        glowColors[kind] = function()
            local glow = getGlow(kind)
            local color = glow and type(glow.color) == "table" and glow.color
                or (type(default) == "function" and default() or default)
            return unpack(color)
        end
        children[#children + 1] = C.CreateColorSwatch(sc, label, glowColors[kind],
            function(r, g, b, a) setGlow(kind, "color", { r, g, b, a }) end
        )
    end

    children[#children + 1] = C.CreateSection(sc, "Glow Effects")
    children[#children + 1] = C.CreateSubSection(sc, "Pandemic")
    addGlowMode("Pandemic warning", "pandemic")
    addGlowStyle("Pandemic glow style", "pandemic", {
        { key = "static", label = "Blizzard (static)" }, { key = "pulse", label = "Blizzard (pulse)" },
    })
    addGlowColor("Pandemic color", "pandemic", { 1, 1, 1, 1 })
    children[#children + 1] = C.CreateHelpText(sc,
        "The warning follows Blizzard's refresh window for this aura.")

    children[#children + 1] = C.CreateSubSection(sc, "Active Aura")
    activeModeControl = addGlowMode("Active aura highlight", "activeAura")
    addGlowStyle("Active aura glow style", "activeAura", { { key = "default", label = "Default outline" } })
    addGlowColor("Active aura highlight color", "activeAura", { 0.4, 0.8, 1, 1 })
    children[#children + 1] = C.CreateSubSection(sc, "Aura Proc")
    gainToggle = C.CreateCheckBox(sc, "Glow when aura appears",
        function() return ns.Auras and ns.Auras:GetAuraGlowMode(getGlow("gain"), "gain") == "on" end,
        function(v) setGlow("gain", "mode", v and "on" or "off") end
    )
    children[#children + 1] = gainToggle
    addGlowStyle("Proc glow style", "gain", { { key = "flash", label = "Flash (default)" } })
    addGlowColor("Proc glow color", "gain", { 0.4, 0.8, 1, 0.8 })

    local stackIcon = _currentAuraContainer == "TrackedIcon"
    if stackIcon then
        children[#children + 1] = C.CreateSubSection(sc, "Maximum Stacks")
        children[#children + 1] = C.CreateCheckBox(sc, "Glow at maximum stacks",
            function() return ns.Auras:GetAuraGlowMode(getGlow("maxStacks"), "maxStacks") == "on" end,
            function(v) setGlow("maxStacks", "mode", v and "on" or "off") end)
        children[#children + 1] = C.CreateSlider(sc, "Maximum stacks", 2, 999, 1,
            function() return tonumber((getGlow("maxStacks") or {}).threshold) or 5 end,
            function(v) setGlow("maxStacks", "threshold", v) end, 5)
        children[#children + 1] = C.CreateDropdownLikeList(sc, "Stack animation", {
            { key = "pulse", label = "Pulse" }, { key = "fast", label = "Fast pulse" },
            { key = "steady", label = "Steady outline" },
        }, function() return (getGlow("maxStacks") or {}).style or "pulse" end,
           function(v) setGlow("maxStacks", "style", v) end)
        addGlowColor("Stack glow color", "maxStacks", {1, .65, .12, 1})
        children[#children + 1] = C.CreateHelpText(sc,
            "Enter the stack cap for this player buff. The outline appears at or above that count and clears when stacks drop.")
    end

    children[#children + 1] = C.CreateSubSection(sc, "Expiring Aura Glow")
    children[#children + 1] = C.CreateCheckBox(sc, "Glow below a time threshold",
        function() return ns.Auras:GetAuraGlowMode(getGlow("lowTimeGlow"), "lowTimeGlow") == "on" end,
        function(v) setGlow("lowTimeGlow", "mode", v and "on" or "off") end
    )
    children[#children + 1] = C.CreateSlider(sc, "Glow threshold (seconds)", 1, 60, 1,
        function()
            local glow = getGlow("lowTimeGlow")
            return glow and tonumber(glow.threshold) or 5
        end,
        function(v) setGlow("lowTimeGlow", "threshold", v) end, 5)
    addGlowStyle("Expiring aura glow style", "lowTimeGlow", {
        { key = "solid", label = "Solid Outline (default)" },
    })
    addGlowColor("Expiring aura glow color", "lowTimeGlow", { 1, 0.45, 0.15, 1 })

    local preview = CreateFrame("Frame", nil, header)
    preview:SetHeight(54)
    preview:SetPoint("TOPLEFT", header, "TOPLEFT", 12, -27)
    preview:SetPoint("TOPRIGHT", header, "TOPRIGHT", -12, -27)
    C.SkinPanel(preview)

    local icon = CreateFrame("Frame", nil, preview)
    icon:SetSize(30, 30)
    icon:SetPoint("LEFT", preview, "LEFT", 10, 0)
    local texture = icon:CreateTexture(nil, "ARTWORK")
    texture:SetAllPoints(icon)
    texture:SetTexture(C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(spellID) or 134400)
    texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    preview:HookScript("OnHide", function() ns.Glow:ClearAll(icon) end)

    local message = C.Text(preview, C.Fonts.small, C.Theme.color.textDim, "Preview the selected custom glow")
    message:SetPoint("TOPLEFT", icon, "TOPRIGHT", 12, 3)
    local previous, stackSample
    local previewEffects = {
        { kind = "pandemic", label = "Pandemic" },
        { kind = "activeAura", label = "Active" },
        { kind = "gain", label = "Proc" },
        { kind = "lowTimeGlow", label = "Expiring" },
    }
    if stackIcon then previewEffects[#previewEffects + 1] = { kind = "maxStacks", label = "Max stacks" } end
    preview:HookScript("OnHide", function()
        if stackSample then ns.TrackedAuras:SetStackGlow(stackSample, nil) end
    end)
    for _, effect in ipairs(previewEffects) do
        local button = C.CreateCompactButton(preview, effect.label, function()
            local glow = ns.Glow
            glow:ClearAll(icon)
            local settings = getGlow(effect.kind)
            if stackSample then ns.TrackedAuras:SetStackGlow(stackSample, nil) end
            if effect.kind == "maxStacks" then
                if not glow:IsGloballyEnabled() then
                    message:SetText("Enable Glow Effects to preview this style")
                    return
                end
                stackSample = stackSample or ns.TrackedAuras:CreateStackGlow(icon)
                ns.TrackedAuras:SetStackGlow(stackSample, settings or {})
                message:SetText(("Preview at %d stacks"):format(stackSample.threshold))
                return
            end
            local style = settings and settings.style
            if effect.kind == "lowTimeGlow" then style = style or "solid" end
            if not glow:GetStyleRenderer(style) then
                message:SetText("Select a custom glow style to preview it")
                return
            end
            if not glow:IsGloballyEnabled() then
                message:SetText("Enable Glow Effects to preview this style")
                return
            end
            local r, g, b, a = glowColors[effect.kind]()
            local intent = effect.kind == "gain" and "proc"
                or effect.kind == "lowTimeGlow" and "activeAura" or effect.kind
            message:SetText(glow:GetStyleLabel(style))
            glow:Preview(icon, intent, {
                style = style, colorR = r, colorG = g, colorB = b, colorA = a,
                previewAura = true,
            }, intent == "proc" and 0.77 or 2)
        end, 68)
        if previous then
            button:SetPoint("LEFT", previous, "RIGHT", 4, 0)
        else
            button:SetPoint("TOPLEFT", message, "BOTTOMLEFT", 0, -2)
        end
        previous = button
    end

    children[#children + 1] = C.CreateSubSection(sc, "Low Time")
    addGlowMode("Color expiring aura timer", "lowTime")
    children[#children + 1] = C.CreateSlider(sc, "Timer color threshold (seconds)", 1, 60, 1,
        function()
            local glow = getGlow("lowTime")
            local _, threshold = ns.Auras:GetLowTimeTextConfig()
            return glow and tonumber(glow.threshold) or threshold
        end,
        function(v) setGlow("lowTime", "threshold", v) end
    )
    addGlowColor("Low-time color", "lowTime", function()
        return { select(7, ns.Auras:GetLowTimeTextConfig()) }
    end)

    local totalH = C.LayoutVertical(sc, children, 4, -8)
    sc:SetHeight(math.max(totalH, 10))
end

function AuraPanel:OpenForAura(spellID, containerKey, cooldownID, group)
    batch = group
    if not spellID then return end
    _currentAuraSpellID = spellID
    _currentAuraContainer = containerKey
    _currentAuraCooldownID = tonumber(cooldownID)
    if ns.Options then
        ns.Options:Open()
        ns.Options:SelectPage("aura_settings", true)
    end
end

ns.Options:RegisterPage({
    key   = "auras",
    label = "Auras",
    sidebarParent = "cdmbars",
    rebuildOnShow = true,
    build = buildAuraPage,
})

ns.Options:RegisterPage({
    key   = "aura_settings",
    label = "Aura Settings",
    sidebarParent = "cdmbars",
    restorePage = "auras",
    build = buildAuraSettingsPage,
})

ns:RegisterMessage("PROFILE_CHANGED", function() batch = nil end)
