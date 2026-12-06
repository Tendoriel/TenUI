local _, ns = ...
local UI = ns.UI
local col = UI.Theme.color

local Wizard = {}
ns.SetupWizard = Wizard

local W, H, RAIL_W = 820, 540, 200
local CONTENT_W = W - RAIL_W - 56
local titleFont = UI.MakeFont("TenUI_FontWizardTitle", UI.Theme.font.semibold, 22)

local ROLE = {
    DAMAGER = { label = "Damage", main = 5, utility = 2, icons = 3, bars = 1, glow = "pandemic",
        spells = { 190319, 12472, 12042, 107574, 1719, 31884, 194223, 106951, 102560,
            121471, 13750, 360194, 19574, 288613, 360952, 51271, 63560, 191427, 162264,
            198067, 51533, 10060, 228260, 1122, 265187, 205180, 137639, 375087, 395152 } },
    HEALER = { label = "Healer", main = 4, utility = 3, icons = 2, bars = 3, glow = "pandemic",
        spells = { 47536, 62618, 64843, 47788, 740, 18562, 115310, 116849, 98008, 108280,
            31884, 31821, 363534, 355936 } },
    TANK = { label = "Tank", main = 4, utility = 3, icons = 2, bars = 2, glow = "activeAura",
        spells = { 2565, 871, 55233, 49028, 203720, 187827, 192081, 22812, 53600, 86659,
            119582, 115203 } },
}
local frame, content, nextBtn, backBtn
local steps, pages, railRows, current = {}, {}, {}, nil
local function err(msg) UIErrorsFrame:AddMessage("TenUI: " .. msg, 1, .5, .4) end

local function activeSpec()
    local api = C_SpecializationInfo or {}
    local getIndex, getInfo = api.GetSpecialization or GetSpecialization, api.GetSpecializationInfo or GetSpecializationInfo
    local index = getIndex and getIndex()
    if index and index > 0 and getInfo then return getInfo(index) end
end

local SPELL_ROWS = { "EssentialCooldowns", "DefensiveCooldowns", "UtilityCooldowns" }
local PRESET_KEYS = { EssentialCooldowns = "essential", DefensiveCooldowns = "defensive", UtilityCooldowns = "utility" }

-- Preset rank of a Cooldown Manager aura entry: the first preset buff it carries in any spell field.
local function presetRank(e, wanted)
    local best
    local function check(id)
        local rank = id and wanted[id]
        if rank and (not best or rank < best) then best = rank end
    end
    check(e.spellID); check(e.overrideSpellID); check(e.displaySpellID); check(e.overrideTooltipSpellID)
    for _, id in ipairs(e.linkedSpellIDs or {}) do check(id) end
    return best
end

-- Build from this spec's learned abilities and aura catalog, independent of displayed rows.
-- With a spec preset, its rows replace the role heuristics and its buffs fill Tracked Icons.
local function starterPlan(role, preset)
    local plan, seen, seenAura = {}, {}, {}
    local function addSpell(row, id, limit)
        if #plan[row] < limit and id and not seen[id] and ns.Scanner.IsCandidateKnown(id) then
            seen[id] = true
            table.insert(plan[row], { type = "spell", id = id })
        end
    end
    ns.Scanner:ScanSpellBook(true)
    for _, row in ipairs(SPELL_ROWS) do plan[row] = {} end
    if preset then
        for _, row in ipairs(SPELL_ROWS) do
            for _, id in ipairs(preset[PRESET_KEYS[row]] or {}) do addSpell(row, id, math.huge) end
        end
    else
        local book = ns.Scanner:GetCandidates("__spellbook", { sourceTag = "spellbook", knownOnly = true })
        local learned = {}
        for _, e in ipairs(book) do
            if e.isKnown then learned[e.id] = true end
        end
        for _, group in ipairs({{"EssentialCooldowns", role.main}, {"UtilityCooldowns", role.utility}}) do
            local row, limit = unpack(group)
            if row == "EssentialCooldowns" then
                for _, id in ipairs(role.spells) do
                    if learned[id] then addSpell(row, id, limit) end
                end
            end
            for _, e in ipairs(ns.Bars.Scanner.CDM:GetStarterSpells(row)) do
                if e.type == "spell" then addSpell(row, e.id, limit) end
            end
        end
        for _, e in ipairs(book) do
            if e.isKnown and e.category == "spec" then addSpell("EssentialCooldowns", e.id, role.main) end
        end
    end
    local icons = ns.Auras:GetConfiguredAuraList("TrackedIcon")
    local bars = ns.Auras:GetConfiguredAuraList("TrackedBars")
    if preset then
        local wanted, picked, seenRank = {}, {}, {}
        for i, id in ipairs(preset.buffs or {}) do wanted[id] = wanted[id] or i end
        for _, list in ipairs({ icons, bars }) do
            for _, e in ipairs(list) do
                local rank = presetRank(e, wanted)
                local available = e.displayEnabled ~= false and e.isKnown and e.cooldownID and e.spellID
                if rank and available and not seenRank[rank] and not seenAura[e.cooldownID] then
                    seenRank[rank], seenAura[e.cooldownID] = true, true
                    picked[#picked + 1] = { rank = rank, e = e }
                end
            end
        end
        table.sort(picked, function(a, b) return a.rank < b.rank end)
        plan.TrackedIcon = {}
        for i, p in ipairs(picked) do plan.TrackedIcon[i] = p.e end
    end
    for _, group in ipairs({{"TrackedBars", role.bars, bars, icons}, {"TrackedIcon", role.icons, icons, bars}}) do
        local row, limit = unpack(group)
        if plan[row] then limit = 0 else plan[row] = {} end -- preset buffs already chose this row
        for source = 3, 4 do
            for _, e in ipairs(group[source]) do
                if #plan[row] >= limit then break end
                local available = e.displayEnabled ~= false and e.isKnown and e.cooldownID and e.spellID
                if available and not seenAura[e.cooldownID] and (source == 3 or not e.displayTarget) then
                    seenAura[e.cooldownID] = true
                    table.insert(plan[row], e)
                end
            end
        end
    end
    return plan
end

-- Keys of the cooldowns already on the HUD, so the preset only adds what is missing.
local function displayedKeys()
    local displayed = {}
    for _, row in pairs(ns.Bars:GetCurrentRows()) do
        for _, list in ipairs({ row.displayed or {}, row.rows2 and row.rows2.displayed or {} }) do
            for _, e in ipairs(list) do
                local key = ns.Bars.EntryKey(e)
                if key then displayed[key] = true end
            end
        end
    end
    return displayed
end

local function auraPinned(settings, e)
    local a = settings[e.stableEntryID]
    return a and (a.enabled == false or a.displayTarget ~= nil)
end

local function applyStarter(plan, role, hidePrimary)
    local displayed = displayedKeys()
    local spells, auras, backedUp = 0, 0, false
    local function backupBeforeChange()
        if not backedUp then ns:BackupProfile(); backedUp = true end
    end
    if hidePrimary and ns.IsActiveSpecPrimaryEnabled() then
        backupBeforeChange()
        hidePrimary = ns.SetActiveSpecPrimaryEnabled(false)
    else
        hidePrimary = false
    end
    for _, row in ipairs(SPELL_ROWS) do
        for _, e in ipairs(plan[row]) do
            if not displayed[ns.Bars.EntryKey(e)] then
                backupBeforeChange()
                if ns.Bars:AddEntry(row, e) then spells = spells + 1 end
            end
        end
    end
    local settings = ns:GetProfile().auras
    for _, row in ipairs({"TrackedIcon", "TrackedBars"}) do
        for _, e in ipairs(plan[row]) do
            if not auraPinned(settings, e) then
                backupBeforeChange()
                local a = settings[e.stableEntryID] or {}
                a.displayTarget = row == "TrackedBars" and "bar" or "icon"
                if not settings[e.stableEntryID] and not ns.Auras:GetAuraGlowSettings(e.stableEntryID, e.spellID, role.glow) then
                    a.glow = { [role.glow] = { mode = "on" } }
                end
                settings[e.stableEntryID] = a
                auras = auras + 1
            end
        end
    end
    if auras > 0 then
        ns.Auras:RefreshTrackedAuraCatalog()
        ns.Auras:RequestRefresh()
    end
    return spells, auras, hidePrimary
end

local function para(page, text, anchor, gap, font, color)
    local fs = UI.Text(page, font or UI.Fonts.value, color or col.textDim, text)
    fs:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -(gap or 8))
    fs:SetWidth(CONTENT_W)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(true)
    fs:SetSpacing(2)
    return fs
end

local function show(i)
    current = i
    for n, page in pairs(pages) do page:SetShown(n == i) end
    if not pages[i] then
        local page = CreateFrame("Frame", nil, content)
        page:SetAllPoints()
        local no = UI.Text(page, UI.Fonts.section, col.accent, ("STEP %d OF %d"):format(i, #steps))
        no:SetPoint("TOPLEFT")
        page.head = UI.Text(page, titleFont, col.textBright, steps[i].title)
        page.head:SetPoint("TOPLEFT", no, "BOTTOMLEFT", 0, -6)
        steps[i].build(page)
        pages[i] = page
    end
    if pages[i].Refresh then pages[i].Refresh() end
    for n, row in ipairs(railRows) do row.Paint(n < i and "done" or n == i and "current" or "todo") end
    backBtn:SetShown(i > 1)
    nextBtn.label:SetText(i == #steps and "Finish" or "Next")
end

local function close() if frame then frame:Hide() end end

-- Open a TenUI settings page; closing settings brings the wizard back on the same step.
local function openSettings(feature)
    if InCombatLockdown() then return err("settings are unavailable in combat.") end
    if feature.onOpen then feature.onOpen() end
    ns.Options:Open()
    ns.Options:SelectPage(feature.page)
    if not Wizard.returnHook then
        TenUIOptionsFrame:HookScript("OnHide", function()
            if Wizard.returnToStep then
                Wizard.returnToStep = nil
                if not InCombatLockdown() then frame:Show(); show(current) end
            end
        end)
        Wizard.returnHook = true
    end
    Wizard.returnToStep = true
    frame:Hide()
end

local PREVIEW_GROUPS = { {"EssentialCooldowns", "Essential"}, {"DefensiveCooldowns", "Defensive"},
    {"UtilityCooldowns", "Utility"}, {"TrackedIcon", "Tracked icons"}, {"TrackedBars", "Tracked bars"} }
local ICON, ICON_GAP, MAX_ICONS = 20, 3, 18

-- Icons of everything the preset adds, one row per HUD row; dimmed ones are already on the HUD.
local function presetPreview(page, anchor)
    local box = CreateFrame("Frame", nil, page)
    UI.SkinPreview(box)
    box:SetSize(CONTENT_W, 12 + #PREVIEW_GROUPS * (ICON + 4))
    box:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -12)
    local rows = {}
    for i, group in ipairs(PREVIEW_GROUPS) do
        local y = -8 - (i - 1) * (ICON + 4)
        local label = UI.Text(box, UI.Fonts.small, col.textDim, group[2])
        label:SetPoint("TOPLEFT", 10, y - 4)
        local row = { icons = {}, note = UI.Text(box, UI.Fonts.small, col.textFaint, "") }
        for n = 1, MAX_ICONS do
            local icon = CreateFrame("Frame", nil, box)
            icon:SetSize(ICON, ICON)
            icon:SetPoint("TOPLEFT", 100 + (n - 1) * (ICON + ICON_GAP), y)
            icon.tex = icon:CreateTexture(nil, "ARTWORK")
            icon.tex:SetAllPoints()
            icon.tex:SetTexCoord(.08, .92, .08, .92)
            icon:EnableMouse(true)
            icon:SetScript("OnEnter", function(self)
                if not self.spellID then return end
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:SetSpellByID(self.spellID)
                if self.added then GameTooltip:AddLine("Already on your HUD", .6, .6, .6) end
                GameTooltip:Show()
            end)
            icon:SetScript("OnLeave", function() GameTooltip:Hide() end)
            row.icons[n] = icon
        end
        rows[group[1]] = row
    end
    function box.Fill(plan)
        local displayed = plan and displayedKeys() or {}
        local settings = plan and ns:GetProfile().auras or {}
        for _, group in ipairs(PREVIEW_GROUPS) do
            local row, entries = rows[group[1]], plan and plan[group[1]] or {}
            for n, icon in ipairs(row.icons) do
                local e = entries[n]
                local id = e and (e.spellID or e.id)
                icon.spellID = id
                icon.added = e and (e.type == "spell" and displayed[ns.Bars.EntryKey(e)] or e.stableEntryID and auraPinned(settings, e)) or false
                icon.tex:SetTexture(e and (e.icon or C_Spell.GetSpellTexture(id)) or nil)
                icon.tex:SetDesaturated(icon.added)
                icon:SetAlpha(icon.added and .35 or 1)
                icon:SetShown(e ~= nil)
            end
            row.note:ClearAllPoints()
            if #entries == 0 then
                row.note:SetPoint("LEFT", row.icons[1], "LEFT", 0, 0)
                row.note:SetText("none")
            else
                row.note:SetPoint("LEFT", row.icons[math.min(#entries, MAX_ICONS)], "RIGHT", 6, 0)
                row.note:SetText(#entries > MAX_ICONS and ("+%d"):format(#entries - MAX_ICONS) or "")
            end
        end
    end
    return box
end

steps[1] = { title = "Spec preset", build = function(page)
    local spec = para(page, "", page.head, 12, UI.Fonts.title, col.textBright)
    local intro = para(page, "TenUI adds its preset for this spec: main, defensive and utility cooldowns plus key buffs. "
        .. "Dimmed icons are already on your HUD. Blizzard's Cooldown Manager is turned on for TenUI to read, "
        .. "and its own frames stay hidden.", spec, 6)
    local preview = presetPreview(page, intro)
    local selectedSpec, selectedRole, selectedProfile, plan, result
    local offerPrimary, hidePrimary, pendingAuras = false, false, false
    local primary = UI.CreateCheckBox(page, "Hide the Mana bar: this spec does not spend Mana",
        function() return hidePrimary end, function(v) hidePrimary = v end)
    primary:SetWidth(CONTENT_W)
    primary:SetPoint("TOPLEFT", preview, "BOTTOMLEFT", 0, -10)
    primary.tip = "Turns off the primary resource bar for this specialization. Turn it back on in Resources."
    local apply
    apply = UI.CreatePrimaryButton(page, "Add preset", function()
        if InCombatLockdown() then return err("apply the preset out of combat.") end
        if selectedSpec ~= activeSpec() or selectedProfile ~= ns:GetProfile() then
            page.Refresh()
            return
        end
        if not plan or ns.Bars._currentScopeKey ~= ns.Bars:GetCurrentScopeKey() then
            return err("wait for the specialization to finish loading.")
        end
        -- The aura catalog arrives once the Cooldown Manager loads; pin its buffs then.
        pendingAuras = C_CVar.GetCVarBool("cooldownViewerEnabled") == false
        if pendingAuras then C_CVar.SetCVar("cooldownViewerEnabled", "1") end
        ns.db.hideBlizzardCDM = true
        ns:ApplyBlizzardCDMVisibility()
        local spells, auras, hidden = applyStarter(plan, selectedRole, offerPrimary and hidePrimary)
        preview.Fill(plan)
        apply:Disable()
        result:SetText(("Added %d cooldowns and pinned %d auras.%s Blizzard's Cooldown Manager frames are hidden.")
            :format(spells, auras, hidden and " Mana bar hidden." or ""))
    end, 150)
    result = para(page, "", apply, 10)
    page.Refresh = function()
        local id, name, _, _, roleKey = activeSpec()
        local role = ROLE[roleKey]
        selectedSpec, selectedRole, selectedProfile, plan = id, role, ns:GetProfile(), nil
        apply:Disable()
        offerPrimary, hidePrimary = false, false
        primary:Hide()
        apply:ClearAllPoints()
        apply:SetPoint("TOPLEFT", preview, "BOTTOMLEFT", 0, -14)
        spec:SetText(role and (name .. "  /  " .. role.label) or "Choose an in-game specialization first.")
        if not role or InCombatLockdown() or not ns.Bars.profileRef or not ns.Auras.profileRef then
            preview.Fill(nil)
            result:SetText("The preset requires an active specialization and an enabled HUD outside combat.")
            return
        end
        local preset = ns.SpecPresets and ns.SpecPresets[id]
        plan = starterPlan(role, preset)
        if pendingAuras then
            pendingAuras = false
            local _, auras = applyStarter(plan, role, false)
            if auras > 0 then result:SetText(("Pinned %d more auras from the Cooldown Manager."):format(auras)) end
        else
            result:SetText("")
        end
        preview.Fill(plan)
        local count = 0
        for _, group in ipairs(PREVIEW_GROUPS) do count = count + #plan[group[1]] end
        offerPrimary = preset and preset.hidePrimary and ns.IsActiveSpecPrimaryEnabled and ns.IsActiveSpecPrimaryEnabled() or false
        hidePrimary = offerPrimary
        if offerPrimary then
            primary:Show()
            primary.Refresh()
            apply:ClearAllPoints()
            apply:SetPoint("TOPLEFT", primary, "BOTTOMLEFT", 0, -10)
        end
        if count > 0 or offerPrimary then apply:Enable() end
    end
end }

-- A module step: its switches over a live preview, as registered in ns.SetupFeatures by the module's panel.
local function featureStep(title, key)
    return { title = title, build = function(page)
        local feature = ns.SetupFeatures and ns.SetupFeatures[key]
        if not feature then
            para(page, "This part of TenUI is not loaded.", page.head, 10)
            return
        end
        local intro = para(page, feature.intro, page.head, 10)
        local slot = CreateFrame("Frame", nil, page)
        slot:SetSize(CONTENT_W, UI.Theme.spacing.previewH)
        slot:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", 0, -12)
        local box, refresh, builtSpec
        local function buildPreview()
            if box then box:Hide() end
            box = CreateFrame("Frame", nil, slot)
            box:SetPoint("TOPLEFT")
            box:SetSize(CONTENT_W, UI.Theme.spacing.previewH)
            local ok, fn = pcall(feature.preview, box, function() openSettings(feature) end)
            refresh, builtSpec = ok and fn or nil, activeSpec()
        end
        buildPreview()
        local items, rows, prev = {}, {}, slot
        if feature.enable then items[1] = feature.enable end
        for _, item in ipairs(feature.checks or {}) do items[#items + 1] = item end
        for i, item in ipairs(items) do
            local row = UI.CreateCheckBox(page, item.label, item.get, function(v)
                item.set(v)
                page.Refresh()
            end)
            row:SetWidth(CONTENT_W)
            row.tip = item.tip
            row:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, i == 1 and -12 or -4)
            prev, rows[i] = row, row
        end
        UI.CreateCompactButton(page, "More settings", function() openSettings(feature) end, 140)
            :SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -14)
        page.Refresh = function()
            if activeSpec() ~= builtSpec then buildPreview() end
            for _, row in ipairs(rows) do row.Refresh() end
            if refresh then pcall(refresh) end
            if feature.enable then box:SetAlpha(feature.enable.get() and 1 or .4) end
        end
    end }
end

steps[2] = featureStep("Class reminders", "classReminders")
steps[3] = featureStep("Resource bar", "resources")
steps[4] = featureStep("Skyriding", "skyriding")

steps[5] = { title = "Placement", build = function(page)
    local intro = para(page, "Frames start in set spots around your character. "
        .. "Edit Mode lets you drag each one where you want it.", page.head, 10)
    local move = UI.CreatePrimaryButton(page, "Move frames now", function()
        local ok = ns:UnlockAnchors()
        if not ok then return err("Edit Mode is not available in combat.") end
        close()
    end, 160)
    move:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", 0, -18)
    local reset = UI.CreateCompactButton(page, "Default spots", function() ns:ResetAllAnchors() end, 130)
    reset:SetPoint("LEFT", move, "RIGHT", 8, 0)
    local cmds = {}
    for _, c in ipairs(ns.PLAYER_COMMANDS or {}) do
        if c[1] == "/tenui" or c[1] == "/tenui edit" or c[1] == "/tenui setup" then
            cmds[#cmds + 1] = "|cffffd200" .. c[1] .. "|r  " .. c[2]
        end
    end
    para(page, "Later:\n" .. table.concat(cmds, "\n"), move, 26, UI.Fonts.small)
end }

local function build()
    frame = CreateFrame("Frame", "TenUISetupWizard", UIParent)
    frame:SetSize(W, H)
    frame:SetPoint("CENTER", 0, 40)
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    tinsert(UISpecialFrames, "TenUISetupWizard")
    UI.SkinWindow(frame)

    local rail = CreateFrame("Frame", nil, frame)
    rail:SetPoint("TOPLEFT")
    rail:SetPoint("BOTTOMLEFT")
    rail:SetWidth(RAIL_W)
    UI.Scrim(rail, .62, .48)
    local divider = UI.Rect(rail, "BORDER", col.lineFaint)
    divider:SetPoint("TOPRIGHT")
    divider:SetPoint("BOTTOMRIGHT")
    divider:SetWidth(1)
    local logo = rail:CreateTexture(nil, "ARTWORK")
    logo:SetTexture(UI.Theme.texture.logo)
    logo:SetSize(110, 27.5)
    logo:SetPoint("TOPLEFT", 20, -22)
    local name = UI.Text(rail, UI.Fonts.header, col.textBright, "Quick setup")
    name:SetPoint("TOPLEFT", logo, "BOTTOMLEFT", 0, -5)
    for i, step in ipairs(steps) do
        local row = CreateFrame("Button", nil, rail)
        row:SetSize(RAIL_W - 36, 28)
        row:SetPoint("TOPLEFT", 20, -100 - (i - 1) * 46)
        local num = CreateFrame("Frame", nil, row)
        num:SetSize(24, 24)
        num:SetPoint("LEFT")
        local fill = UI.Rect(num, "BACKGROUND", col.input)
        fill:SetAllPoints()
        local edge = UI.Border(num, col.lineSoft)
        local n = UI.Text(num, UI.Fonts.section, col.textFaint, tostring(i))
        n:SetPoint("CENTER", 0, 0)
        local label = UI.Text(row, UI.Fonts.nav, col.textFaint, step.title)
        label:SetPoint("LEFT", num, "RIGHT", 10, 0)
        if i < #steps then
            local link = UI.Rect(rail, "BORDER", col.lineFaint)
            link:SetSize(1, 24)
            link:SetPoint("TOP", num, "BOTTOM", 0, 0)
        end
        function row.Paint(kind)
            local cur, done = kind == "current", kind == "done"
            if cur then fill:SetColorTexture(.36, .22, .60, 1)
            elseif done then fill:SetColorTexture(unpack(col.selected))
            else fill:SetColorTexture(unpack(col.input)) end
            edge.SetColor(unpack(cur and col.violet or done and col.violetDim or col.lineSoft))
            n:SetTextColor(unpack((cur or done) and col.textBright or col.textFaint))
            label:SetTextColor(unpack(cur and col.textBright or done and col.text or col.textFaint))
        end
        row:SetScript("OnClick", function() show(i) end)
        railRows[i] = row
    end

    local right = CreateFrame("Frame", nil, frame)
    right:SetPoint("TOPLEFT", RAIL_W, 0)
    right:SetPoint("BOTTOMRIGHT")
    UI.Scrim(right, .50, .30)
    content = CreateFrame("Frame", nil, right)
    content:SetPoint("TOPLEFT", 28, -28)
    content:SetPoint("BOTTOMRIGHT", -28, 64)

    UI.CreateCloseButton(frame, close):SetPoint("TOPRIGHT", -10, -10)
    nextBtn = UI.CreatePrimaryButton(frame, "Next", function()
        if current == #steps then close() else show(current + 1) end
    end, 110)
    nextBtn:SetPoint("BOTTOMRIGHT", -28, 20)
    backBtn = UI.CreateCompactButton(frame, "Back", function() show(current - 1) end, 90)
    backBtn:SetPoint("RIGHT", nextBtn, "LEFT", -8, 0)
    UI.CreateCompactButton(frame, "Skip setup", close, 100):SetPoint("BOTTOMLEFT", RAIL_W + 28, 20)
end

function Wizard:Open()
    if InCombatLockdown() then return err("setup is not available in combat.") end
    if not ns.savedVarsReady then return end
    if not frame then build() end
    ns.charDb.setupSeen = true
    Wizard.returnToStep = nil
    frame:Show()
    current = nil
    show(1)
end

local function firstRun()
    if ns.savedVarsReady and ns.charDb and not ns.charDb.setupSeen and not InCombatLockdown() then
        Wizard:Open()
    end
end

ns:RegisterEvent("PLAYER_ENTERING_WORLD", firstRun)
ns:RegisterEvent("PLAYER_REGEN_ENABLED", firstRun)
local refreshPending = false
-- Spec, combat and Cooldown Manager changes reshape the open step's preset and previews.
local function refreshStep()
    if refreshPending or not (frame and frame:IsShown() and current) then return end
    refreshPending = true
    C_Timer.After(0, function()
        refreshPending = false
        local page = frame:IsShown() and pages[current]
        if page and page.Refresh then page.Refresh() end
    end)
end
ns:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED", refreshStep)
ns:RegisterEvent("COOLDOWN_VIEWER_DATA_LOADED", refreshStep)
ns:RegisterEvent("PLAYER_REGEN_ENABLED", refreshStep)
