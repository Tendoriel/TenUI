local _, ns = ...
local UI = ns.UI
local col = UI.Theme.color

local Wizard = {}
ns.SetupWizard = Wizard

local W, H, RAIL_W = 700, 440, 176
local CONTENT_W = W - RAIL_W - 48
local titleFont = CreateFont("TenUI_FontWizardTitle")
titleFont:SetFont(UI.Theme.font.semibold, 20, "")
titleFont:SetShadowOffset(1, -1)
titleFont:SetShadowColor(0, 0, 0, .85)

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

-- Build from this spec's learned abilities and aura catalog, independent of displayed rows.
local function starterPlan(role)
    local plan, seen, seenAura = {}, {}, {}
    local function addSpell(row, id, limit)
        if #plan[row] < limit and id and not seen[id] and ns.Scanner.IsCandidateKnown(id) then
            seen[id] = true
            table.insert(plan[row], { type = "spell", id = id })
        end
    end
    ns.Scanner:ScanSpellBook(true)
    local book = ns.Scanner:GetCandidates("__spellbook", { sourceTag = "spellbook", knownOnly = true })
    local learned = {}
    for _, e in ipairs(book) do
        if e.isKnown then learned[e.id] = true end
    end
    for _, group in ipairs({{"EssentialCooldowns", role.main}, {"UtilityCooldowns", role.utility}}) do
        local row, limit = unpack(group)
        plan[row] = {}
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
    local icons = ns.Auras:GetConfiguredAuraList("TrackedIcon")
    local bars = ns.Auras:GetConfiguredAuraList("TrackedBars")
    for _, group in ipairs({{"TrackedBars", role.bars, bars, icons}, {"TrackedIcon", role.icons, icons, bars}}) do
        local row, limit = unpack(group)
        plan[row] = {}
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

local function applyStarter(plan, role)
    local displayed = {}
    for _, row in pairs(ns.Bars:GetCurrentRows()) do
        for _, list in ipairs({ row.displayed or {}, row.rows2 and row.rows2.displayed or {} }) do
            for _, e in ipairs(list) do
                local key = ns.Bars.EntryKey(e)
                if key then displayed[key] = true end
            end
        end
    end
    local spells, auras = 0, 0
    local function backupBeforeChange()
        if spells == 0 and auras == 0 then ns:BackupProfile() end
    end
    for _, row in ipairs({"EssentialCooldowns", "UtilityCooldowns"}) do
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
            local a = settings[e.stableEntryID] or {}
            if a.enabled ~= false and a.displayTarget == nil then
                backupBeforeChange()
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
    return spells, auras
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

local function openSettings(key)
    if InCombatLockdown() then return err("settings are unavailable in combat.") end
    ns.Options:Open()
    if key == "TrackedIcon" or key == "TrackedBars" then ns.AuraPanel:OpenList(key)
    else ns.Options:SelectPage(key) end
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

steps[1] = { title = "Cooldown Manager", build = function(page)
    local intro = para(page, "Choose a TenUI list to edit. Close settings to return here.", page.head, 10)
    local prev = intro
    for _, item in ipairs({{"Cooldowns", "cdmbars"}, {"Tracked Icons", "TrackedIcon"}, {"Tracked Bars", "TrackedBars"}}) do
        local key = item[2]
        local button = UI.CreateCompactButton(page, item[1], function() openSettings(key) end, 174)
        button:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -10)
        prev = button
    end
end }

steps[2] = { title = "Spec preset", build = function(page)
    local spec = para(page, "", page.head, 12, UI.Fonts.title, col.textBright)
    local list = para(page, "", spec, 10)
    local result
    local selectedSpec, selectedRole, selectedProfile, plan
    local apply
    apply = UI.CreatePrimaryButton(page, "Add to my HUD", function()
        if InCombatLockdown() then return err("apply the preset out of combat.") end
        if selectedSpec ~= activeSpec() or selectedProfile ~= ns:GetProfile() then
            page.Refresh()
            return
        end
        if not plan or ns.Bars._currentScopeKey ~= ns.Bars:GetCurrentScopeKey() then
            return err("wait for the specialization to finish loading.")
        end
        local spells, auras = applyStarter(plan, selectedRole)
        apply:Disable()
        result:SetText(("Added %d cooldowns and pinned %d auras."):format(spells, auras))
    end, 150)
    apply:SetPoint("TOPLEFT", list, "BOTTOMLEFT", 0, -14)
    result = para(page, "", apply, 10)
    page.Refresh = function()
        local id, name, _, _, roleKey = activeSpec()
        local role = ROLE[roleKey]
        selectedSpec, selectedRole, selectedProfile, plan = id, role, ns:GetProfile(), nil
        result:SetText("")
        apply:Disable()
        spec:SetText(role and (name .. "  /  " .. role.label) or "Choose an in-game specialization first.")
        if not role or InCombatLockdown() or not ns.Bars.profileRef or not ns.Auras.profileRef then
            list:SetText("The starter list requires an active specialization and an enabled HUD outside combat.")
            return
        end
        plan = starterPlan(role)
        local lines, count = {}, 0
        for _, group in ipairs({{"EssentialCooldowns","Essential"}, {"UtilityCooldowns","Utility"}, {"TrackedIcon","Tracked Icons"}, {"TrackedBars","Tracked Bars"}}) do
            local names = {}
            for _, e in ipairs(plan[group[1]]) do
                names[#names+1] = e.displayName or e.label or (e.id and C_Spell.GetSpellName(e.id)) or tostring(e.spellID or e.id)
            end
            count = count + #names
            lines[#lines+1] = group[2] .. ":  " .. (#names > 0 and table.concat(names, ", ") or "—")
        end
        list:SetText(table.concat(lines, "\n\n"))
        if count > 0 then apply:Enable() end
    end
end }

steps[3] = { title = "Modules", build = function(page)
    local intro = para(page, "Turn on the parts you want. Everything here can be changed later in /tenui.", page.head, 10)
    local list, rows, prev = {}, {}, intro
    for _, e in ipairs(ns.SetupToggles or {}) do list[#list + 1] = e end
    table.sort(list, function(a, b) return a.order < b.order end)
    for _, e in ipairs(list) do
        local row = UI.CreateCheckBox(page, e.label, e.get, e.set)
        row:SetWidth(320)
        row.tip = e.tip
        row:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, prev == intro and -14 or -4)
        prev, rows[#rows + 1] = row, row
    end
    page.Refresh = function() for _, row in ipairs(rows) do row.Refresh() end end
end }

steps[4] = { title = "Tracking", build = function(page)
    local intro = para(page, "Choose which aura displays appear on your HUD.", page.head, 10)
    local prev = intro
    local rows = {}
    for _, item in ipairs({{"Tracked Icons", "icons"}, {"Tracked Bars", "bars"}}) do
        local key = item[2]
        local row = UI.CreateCheckBox(page, item[1], function() return ns.Auras:IsDisplayEnabled(key) end,
            function(v) ns.Auras:SetDisplayEnabled(key, v) end)
        row:SetWidth(300)
        row:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -8)
        prev, rows[#rows+1] = row, row
    end
    local profile = UI.CreateCompactButton(page, "Choose profile", function() openSettings("profiles") end, 160)
    profile:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -16)
    local active = para(page, "", profile, 6)
    page.Refresh = function()
        for _, row in ipairs(rows) do row.Refresh() end
        active:SetText("Active profile: " .. ns:GetProfileKey())
    end
end }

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
    logo:SetPoint("TOPLEFT", 16, -18)
    local name = UI.Text(rail, UI.Fonts.header, col.textBright, "Quick setup")
    name:SetPoint("TOPLEFT", logo, "BOTTOMLEFT", 0, -5)
    for i, step in ipairs(steps) do
        local row = CreateFrame("Button", nil, rail)
        row:SetSize(RAIL_W - 28, 26)
        row:SetPoint("TOPLEFT", 16, -82 - (i - 1) * 40)
        local num = CreateFrame("Frame", nil, row)
        num:SetSize(22, 22)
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
            link:SetSize(1, 18)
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
    content:SetPoint("TOPLEFT", 24, -24)
    content:SetPoint("BOTTOMRIGHT", -24, 60)

    UI.CreateCloseButton(frame, close):SetPoint("TOPRIGHT", -10, -10)
    nextBtn = UI.CreatePrimaryButton(frame, "Next", function()
        if current == #steps then close() else show(current + 1) end
    end, 110)
    nextBtn:SetPoint("BOTTOMRIGHT", -24, 18)
    backBtn = UI.CreateCompactButton(frame, "Back", function() show(current - 1) end, 90)
    backBtn:SetPoint("RIGHT", nextBtn, "LEFT", -8, 0)
    UI.CreateCompactButton(frame, "Skip setup", close, 100):SetPoint("BOTTOMLEFT", RAIL_W + 24, 18)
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
local function refreshPreset()
    if refreshPending or not (frame and frame:IsShown() and current == 2) then return end
    refreshPending = true
    C_Timer.After(0, function()
        refreshPending = false
        if frame:IsShown() and current == 2 then pages[2].Refresh() end
    end)
end
ns:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED", refreshPreset)
ns:RegisterEvent("COOLDOWN_VIEWER_DATA_LOADED", refreshPreset)
ns:RegisterEvent("PLAYER_REGEN_ENABLED", refreshPreset)
