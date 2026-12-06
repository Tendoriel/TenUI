local _, ns = ...

local snapshot

local function isSecret(value)
    return issecretvalue and issecretvalue(value)
end

local function readDisplayData(provider, settings)
    local manager = (provider and provider.layoutManager) or (settings and settings.layoutManager)
    local currentTag = CooldownViewerUtil and CooldownViewerUtil.GetCurrentClassAndSpecTag()
    if not currentTag then return end
    -- Layout getters can initialize the manager and notify Blizzard's secure
    -- listeners. Only inspect data the client has already materialized.
    local layouts = manager and manager.layouts
    local applied = layouts and layouts[manager.activeLayoutID]
    local active = applied
    if not active or active.classAndSpecTag ~= currentTag then
        local saved = manager and manager.lastActiveLayoutIDsPerSpec
        local id = saved and saved[currentTag]
        active = layouts and layouts[id]
        if active and active.classAndSpecTag ~= currentTag then active = nil end
        if not active and id ~= 0 then
            for _, layout in pairs(layouts or {}) do
                if layout.classAndSpecTag == currentTag then active = layout break end
            end
        end
    end
    local display = provider and active and applied == active and not provider.displayDataDirty
        and not provider.layoutUpdateQueued and provider.displayData
    local customOrder = active and active.orderedCooldownIDs
    local overrides = active and active.cooldownInfo
    local categories = Enum.CooldownViewerCategory
    local hideFlag = Enum.CooldownSetSpellFlags and Enum.CooldownSetSpellFlags.HideByDefault
    local infoByID, defaults = {}, {}
    local scan = {}
    if display then
        for _, id in ipairs(display.orderedCooldownIDs) do
            if isSecret(id) or type(id) ~= "number" then return nil end
            infoByID[id] = display.cooldownInfoByID[id]
            defaults[#defaults + 1] = id
        end
    else
        scan = { categories.Essential, categories.Utility, categories.TrackedBuff, categories.TrackedBar }
    end
    for _, name in ipairs({"GroupBuff", "SpecAgnosticEssential", "SpecAgnosticTracked", "EquipSlotEssential", "EquipSlotTracked"}) do
        if categories[name] then scan[#scan + 1] = categories[name] end
    end
    local hiddenBuffs = {}
    if active then
        local hidden = active.hiddenGroupBuffs
        if not hidden and CooldownManagerLayout_GetHiddenGroupBuffs then
            local ok, ids = pcall(CooldownManagerLayout_GetHiddenGroupBuffs, active)
            if ok then hidden = ids end
        end
        if not isSecret(hidden) and type(hidden) == "table" then
            for _, sid in ipairs(hidden) do
                if not isSecret(sid) and type(sid) == "number" then hiddenBuffs[sid] = true end
            end
        end
    end
    for _, scanCat in ipairs(scan) do
        local ids = C_CooldownViewer.GetCooldownViewerCategorySet(scanCat, true)
        if isSecret(ids) or type(ids) ~= "table" then return nil end
        for _, id in ipairs(ids) do
            if isSecret(id) or type(id) ~= "number" then return nil end
            local info = C_CooldownViewer.GetCooldownViewerCooldownInfo(id)
            if isSecret(info) then return nil end
            if info and (not infoByID[id] or scanCat >= 4) then
                local rawCat, known, invisible, flags, sid = info.category, info.isKnown, info.isInvisible, info.flags, info.spellID
                if isSecret(rawCat) or isSecret(known) or isSecret(invisible) or type(rawCat) ~= "number" then
                    return nil
                end
                local resolvedCat = rawCat
                local override = overrides and overrides[id]
                if override and not isSecret(override.category) and override.category ~= nil then
                    resolvedCat = tonumber(override.category) or resolvedCat
                elseif resolvedCat == categories.GroupBuff and not isSecret(sid) and type(sid) == "number" and hiddenBuffs[sid] then
                    resolvedCat = categories.HiddenPassive or categories.HiddenAura
                elseif resolvedCat >= 0 and resolvedCat <= 3 and hideFlag and not isSecret(flags) and flags ~= nil
                    and FlagsUtil.IsSet(flags, hideFlag) then
                    if resolvedCat == categories.TrackedBuff or resolvedCat == categories.TrackedBar then
                        resolvedCat = categories.HiddenPassive or categories.HiddenAura
                    elseif resolvedCat == categories.Essential or resolvedCat == categories.Utility then
                        resolvedCat = categories.HiddenActive or categories.HiddenSpell
                    end
                end
                infoByID[id] = { category = resolvedCat, isKnown = known ~= false, isInvisible = invisible == true }
                defaults[#defaults + 1] = id
            end
        end
    end

    local ordered, seen = {}, {}
    for _, ids in ipairs({ display and display.orderedCooldownIDs or customOrder or defaults, customOrder or {}, defaults }) do
        for _, id in ipairs(ids) do
            if isSecret(id) or type(id) ~= "number" then return nil end
            if infoByID[id] and not seen[id] then
                seen[id] = true
                ordered[#ordered + 1] = id
            end
        end
    end
    return { orderedCooldownIDs = ordered, cooldownInfoByID = infoByID }
end

function ns:ReadCooldownLayout()
    local _, class = UnitClass("player")
    local specID = self:GetLiveSpecID()
    local previous = snapshot and snapshot.class == class and snapshot.specID == specID and snapshot or nil
    local settings = CooldownViewerSettings
    if InCombatLockdown() or (C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret()) then
        return previous, false
    end
    local ok, data = pcall(readDisplayData, settings and settings.dataProvider, settings)
    if not ok or isSecret(data) or type(data) ~= "table" then return previous, false end
    local ids, infoByID = data.orderedCooldownIDs, data.cooldownInfoByID
    if isSecret(ids) or isSecret(infoByID) or type(ids) ~= "table" or type(infoByID) ~= "table" then
        return previous, false
    end

    local layout = { class = class, specID = specID, byID = {}, ordered = {}, configured = {} }
    for _, name in ipairs({"SpecAgnosticEssential", "EquipSlotEssential"}) do
        local category = Enum.CooldownViewerCategory[name]
        if category then layout.configured[category] = {} end
    end
    for _, id in ipairs(ids) do
        if isSecret(id) or type(id) ~= "number" then return previous, false end
        local info = infoByID[id]
        if isSecret(info) or type(info) ~= "table" then return previous, false end
        local category, known, invisible = info.category, info.isKnown, info.isInvisible
        if isSecret(category) or isSecret(known) or isSecret(invisible) or type(category) ~= "number" then
            return previous, false
        end
        layout.byID[id] = { category = category, isInvisible = invisible }
        if not invisible then
            local ordered = layout.ordered[category] or {}
            ordered[#ordered + 1] = id
            layout.ordered[category] = ordered
            if known then
                local configured = layout.configured[category] or {}
                configured[#configured + 1] = id
                layout.configured[category] = configured
            end
        end
    end
    snapshot = layout
    return layout, true
end

-- Enumerate widget children without executing the viewer or its layout mixins.
function ns.GetCooldownViewerFrames(viewer)
    local frames = {}
    if not viewer or not viewer.GetChildren then return frames end
    for _, child in ipairs({ viewer:GetChildren() }) do
        if not child:IsForbidden() then
            local index = child.layoutIndex
            if not isSecret(index) and type(index) == "number" then
                frames[#frames + 1] = child
            end
        end
    end
    table.sort(frames, function(a, b) return a.layoutIndex < b.layoutIndex end)
    return frames
end

-- TenUI draws the Cooldown Manager itself. With hideBlizzardCDM, keep Blizzard's four
-- viewers hidden outside Edit Mode, the same way its "Hidden" visibility setting does.
local BLIZZARD_VIEWERS = { "EssentialCooldownViewer", "UtilityCooldownViewer", "BuffIconCooldownViewer", "BuffBarCooldownViewer" }
local hookedViewers = {}

local function viewerEditing(viewer)
    if viewer.IsEditing and viewer:IsEditing() then return true end
    local manager = EditModeManagerFrame
    return manager and manager.IsEditModeActive and manager:IsEditModeActive() or false
end

local function enforceHidden(viewer)
    if ns.db and ns.db.hideBlizzardCDM and viewer:IsShown() and not viewerEditing(viewer) then
        (viewer.HideBase or viewer.Hide)(viewer)
    end
end

function ns:ApplyBlizzardCDMVisibility()
    for _, name in ipairs(BLIZZARD_VIEWERS) do
        local viewer = _G[name]
        if type(viewer) == "table" and viewer.GetObjectType then
            if ns.db.hideBlizzardCDM and not hookedViewers[viewer] then
                hookedViewers[viewer] = true
                if viewer.UpdateShownState then hooksecurefunc(viewer, "UpdateShownState", enforceHidden) end
                viewer:HookScript("OnShow", enforceHidden)
            end
            if ns.db.hideBlizzardCDM then enforceHidden(viewer)
            elseif hookedViewers[viewer] and viewer.UpdateShownState then viewer:UpdateShownState() end
        end
    end
end

local function applyIfHidden()
    if ns.db and ns.db.hideBlizzardCDM then ns:ApplyBlizzardCDMVisibility() end
end
ns:RegisterEvent("PLAYER_ENTERING_WORLD", applyIfHidden)
-- Turning the Cooldown Manager on mid-session creates the viewers later.
ns:RegisterEvent("COOLDOWN_VIEWER_DATA_LOADED", applyIfHidden)
