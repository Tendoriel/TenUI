local addonName, ns = ...

local CreateFrame       = CreateFrame
local C_CooldownViewer  = C_CooldownViewer
local C_Spell           = C_Spell
local C_Item            = C_Item
local C_Container       = C_Container
local C_DurationUtil    = C_DurationUtil
local C_SpellBook       = C_SpellBook
local C_Timer           = C_Timer
local IsPlayerSpell     = IsPlayerSpell
local IsSpellKnown      = IsSpellKnown
local GetInventoryItemID = GetInventoryItemID
local GetSpecialization = GetSpecialization
local GetTime           = GetTime
local UnitCastingInfo   = UnitCastingInfo
local UnitChannelInfo   = UnitChannelInfo
local UnitClass         = UnitClass
local UnitExists        = UnitExists
local UnitIsDead        = UnitIsDead
local pcall             = pcall
local type              = type
local pairs             = pairs
local ipairs            = ipairs
local tonumber          = tonumber
local tostring          = tostring
local tinsert           = table.insert
local tremove           = table.remove
local wipe              = wipe
local math_floor        = math.floor
local math_max          = math.max

local TINT_NORMAL_R, TINT_NORMAL_G, TINT_NORMAL_B = 1.0, 1.0, 1.0
local TINT_OOR_R,    TINT_OOR_G,    TINT_OOR_B    = 0.64, 0.15, 0.15
local TINT_NOMANA_R, TINT_NOMANA_G, TINT_NOMANA_B = 0.5, 0.5, 1.0
local TINT_UNUSABLE_R, TINT_UNUSABLE_G, TINT_UNUSABLE_B = 0.4, 0.4, 0.4

local POLL_INTERVAL_SEC = 0.2

local _cdSnapshot = {}
local _castReadyLogAt = {}

local _consumableLockout = {}
local _consumableResetUntil = 0

local _castStateAt, _castStateVal
local function playerHasCastOrChannel()
    local now = GetTime()
    if _castStateAt == now then return _castStateVal end
    _castStateAt = now
    local ok, has = pcall(function()
        if UnitCastingInfo and UnitCastingInfo("player") then return true end
        if UnitChannelInfo and UnitChannelInfo("player") then return true end
        return false
    end)
    _castStateVal = (ok and has == true) and true or false
    return _castStateVal
end

local Bars = {
    profileRef        = nil,
    rows              = {},
    _enabled          = false,
    _resizeCB         = nil,
    _currentScopeKey  = nil,
    _scopeEventFrame  = nil,
    _procEventFrame   = nil,
    _activeProcs      = {},
}
ns.Bars = Bars

local ROW_NAMES = {
    "EssentialCooldowns",
    "UtilityCooldowns",
    "DefensiveCooldowns",
    "Trinkets",
    "Consumables",
}

local ROW_ALIASES = {
    essential          = "EssentialCooldowns",
    essentials         = "EssentialCooldowns",
    essentialcooldowns = "EssentialCooldowns",
    utility            = "UtilityCooldowns",
    utilities          = "UtilityCooldowns",
    utilitycooldowns   = "UtilityCooldowns",
    defensive          = "DefensiveCooldowns",
    defensives         = "DefensiveCooldowns",
    defensivecooldowns = "DefensiveCooldowns",
    trinket            = "Trinkets",
    trinkets           = "Trinkets",
    consumable         = "Consumables",
    consumables        = "Consumables",
    consumes           = "Consumables",
    potions            = "Consumables",
}

local DEFAULTS = {
    enabled              = true,
    iconSpacing          = 2,
    iconAnchor           = "CENTER",
    showCooldownText     = true,
    flashOnPress         = false,
    showKnownOnly        = false,
    desaturateUnlearned  = true,
    iconSize             = 36,
    autoTrinkets         = true,
    showGCDSwipe         = true,
    showDurationSwipe    = true,
    scopes               = {},
    customBars           = {},
    customBarsNextID     = 1,
    consumables          = {
        enabledPresets = {},
        customItems    = {},
        showItemCount  = true,
        hideIfMissing  = true,
        showTooltip    = true,
    },
}

local KNOWN_SUMMON_DURATIONS = {
    [1122]   = 30,
    [205180] = 25,
    [111898] = 17,
    [264119] = 15,
    [455476] = 30,
    [42650]  = 30,
    [49206]  = 25,
    [275699] = 20,
    [455395] = 30,
    [383269] = 30,
    [265187] = 15,
    [104316] = 12,
}

local CAST_COUNT_SPELLS = {
    [196277] = true,
}

local VOIDFORM_SPELL_ID = 228260
local VOIDFORM_CDM_SPELL_ID = 228264
local VOID_VOLLEY_SPELL_ID = 1242173
local VOID_VOLLEY_AURA_ID = 1242171

local CONSUMABLE_PRESETS = {
    {
        key        = "healthstone",
        name       = "Healthstone",
        icon       = 538745,
        itemID     = 5512,
        spellID    = 6262,
        altItemIDs = { 224464 },
        combatLockout = true,
    },
    {
        key        = "demonic_healthstone",
        name       = "Demonic Healthstone",
        icon       = 538745,
        itemID     = 224464,
        spellID    = 452930,
        altItemIDs = { 5512 },
        combatLockout = true,
    },
    {
        key        = "silvermoon_health",
        name       = "Silvermoon Health Potion",
        icon       = 7548909,
        itemID     = 241304,
        altItemIDs = { 271884, 271883, 241305 },
        combatLockout = true,
    },
    {
        key        = "lightfused_mana",
        name       = "Lightfused Mana Potion",
        icon       = 7548907,
        itemID     = 241300,
        altItemIDs = { 245917, 245916, 241301 },
    },
    {
        key        = "lights_potential",
        name       = "Light's Potential",
        icon       = 7548911,
        itemID     = 241308,
        altItemIDs = { 245898, 245897, 241309 },
    },
    {
        key        = "potion_recklessness",
        name       = "Potion of Recklessness",
        icon       = 7548916,
        itemID     = 241288,
        altItemIDs = { 241289, 245902, 245903 },
    },
    {
        key = "liquid_luster",
        name = "Liquid Luster",
        itemID = 271887,
        altItemIDs = { 274764, 274763, 271886 },
    },
    {
        key        = "invis_potion",
        name       = "Invisibility Potion",
        icon       = 134764,
        itemID     = 241302,
        altItemIDs = { 241303, 211756 },
    },
}

ns.CONSUMABLE_PRESETS = CONSUMABLE_PRESETS

local CONSUMABLE_PRESETS_BY_KEY = {}
for i = 1, #CONSUMABLE_PRESETS do
    CONSUMABLE_PRESETS_BY_KEY[CONSUMABLE_PRESETS[i].key] = CONSUMABLE_PRESETS[i]
end

local CONSUMABLE_LOCKOUT_SPELLS = {}
for i = 1, #CONSUMABLE_PRESETS do
    local pr = CONSUMABLE_PRESETS[i]
    if pr.combatLockout and pr.spellID then
        CONSUMABLE_LOCKOUT_SPELLS[pr.spellID] = pr.key
    end
end

local function dlog(fmt, ...)
    if ns.Debug and ns.Debug.Verbose then
        ns.Debug:Verbose("bars", "[Bars] " .. fmt, ...)
    end
end

local BARS_VERBOSE = false

local function verboseOn()
    if BARS_VERBOSE then return true end
    if ns.db and ns.db.debug and ns.db.debug.verbose
       and ns.db.debug.verbose.bars then
        return true
    end
    return false
end

local function vlog(fmt, ...)
    if not verboseOn() then return end
    if ns.Debug and ns.Debug.Log then
        ns.Debug:Log("[Bars] " .. fmt, ...)
    end
end

local function isSecret(v)
    return type(issecretvalue) == "function" and issecretvalue(v)
end

local function getDisplayCount(spellID, baseSpellID)
    -- Display counts on an action slot follow temporary spell replacements.
    if spellID ~= baseSpellID and C_ActionBar
       and C_ActionBar.FindSpellActionButtons and C_ActionBar.GetActionDisplayCount then
        local ok, slots = pcall(C_ActionBar.FindSpellActionButtons, baseSpellID)
        local slot = ok and type(slots) == "table" and slots[1]
        if slot then
            local okCount, count = pcall(C_ActionBar.GetActionDisplayCount, slot)
            if okCount and (isSecret(count) or (type(count) == "string" and count ~= "" and count ~= "0")) then
                return count
            end
        end
    end
    if C_Spell and C_Spell.GetSpellDisplayCount then
        local ok, count = pcall(C_Spell.GetSpellDisplayCount, spellID)
        if ok then return count end
    end
end

local function durationShowsCooldown(duration)
    if isSecret(duration) then return nil end
    if duration == nil then return false end
    if not duration.IsZero then return nil end
    local ok, zero = pcall(duration.IsZero, duration)
    if ok and not isSecret(zero) then return not zero end
    return nil
end

local function getCooldownDuration(spellID, ignoreGCD)
    if not (spellID and C_Spell and C_Spell.GetSpellCooldownDuration) then return nil end
    local ok, duration = pcall(C_Spell.GetSpellCooldownDuration, spellID, ignoreGCD)
    if ok then return duration end
end

local function realCooldownShown(spellID)
    return durationShowsCooldown(getCooldownDuration(spellID, true))
end

local MIRROR_VIEWER_NAMES = { "EssentialCooldownViewer", "UtilityCooldownViewer" }

local _mirrorMap = {}
local _mirrorMapDirty = true
local _spellOverrides = {}

local function getMirrorViewer(name)
    local v = _G[name]
    if type(v) == "table" and v.GetObjectType then return v end
    return nil
end

local mirrorViewerItems = ns.GetCooldownViewerFrames

local function addMirrorKey(child, sid)
    if isSecret(sid) then return end
    if type(sid) ~= "number" or sid <= 0 then return end
    if _mirrorMap[sid] == nil then
        _mirrorMap[sid] = child
    end
end

local function rebuildMirrorMap()
    wipe(_mirrorMap)
    _mirrorMapDirty = false
    for i = 1, #MIRROR_VIEWER_NAMES do
        local viewer = getMirrorViewer(MIRROR_VIEWER_NAMES[i])
        if viewer then
            local items = mirrorViewerItems(viewer) or {}
            for j = 1, #items do
                local child = items[j]
                if type(child) == "table" then
                    local cdInfo = child.cooldownInfo
                    if type(cdInfo) == "table" then
                        addMirrorKey(child, cdInfo.spellID)
                        addMirrorKey(child, cdInfo.overrideSpellID)
                        addMirrorKey(child, cdInfo.overrideTooltipSpellID)
                        if type(cdInfo.linkedSpellIDs) == "table" then
                            for k = 1, #cdInfo.linkedSpellIDs do
                                addMirrorKey(child, cdInfo.linkedSpellIDs[k])
                            end
                        end
                    end
                    if not InCombatLockdown() and type(child.GetSpellID) == "function" then
                        local ok, s = pcall(child.GetSpellID, child)
                        if ok then addMirrorKey(child, s) end
                    end
                    if not InCombatLockdown() and type(child.GetBaseSpellID) == "function" then
                        local ok, b = pcall(child.GetBaseSpellID, child)
                        if ok then addMirrorKey(child, b) end
                    end
                end
            end
        end
    end
end

local function mirrorChildLive(child)
    local viewer = child:GetParent()
    if not InCombatLockdown() and type(child.GetViewerFrame) == "function" then
        local ok, v = pcall(child.GetViewerFrame, child)
        if ok then viewer = v end
    end
    if type(viewer) ~= "table" or type(viewer.IsShown) ~= "function" then return false end
    local ok, shown = pcall(viewer.IsShown, viewer)
    return ok and not isSecret(shown) and shown == true or false
end

local function viewerMirrorOnRealCD(sid, activeSID, baseSID)
    if _mirrorMapDirty then rebuildMirrorMap() end
    local child = _mirrorMap[activeSID] or _mirrorMap[sid]
    if not child and baseSID then child = _mirrorMap[baseSID] end
    if type(child) ~= "table" then return nil end
    if not mirrorChildLive(child) then return nil end
    local v = child.isOnActualCooldown
    if not isSecret(v) and type(v) == "boolean" then
        return v, "field"
    end
    local tex = child.Icon
    if not InCombatLockdown() and type(child.GetIconTexture) == "function" then
        local okT, t = pcall(child.GetIconTexture, child)
        if okT and type(t) == "table" then tex = t end
    end
    if type(tex) == "table" and type(tex.IsDesaturated) == "function" then
        local okD, d = pcall(tex.IsDesaturated, tex)
        if okD and not isSecret(d) and type(d) == "boolean" then
            return d, "texture"
        end
    end
    return nil
end

function Bars:GetCurrentScopeKey()
    local _, class
    if UnitClass then
        local ok, n, c = pcall(UnitClass, "player")
        if ok then _, class = n, c end
    end
    if type(class) ~= "string" or class == "" then class = "UNKNOWN" end
    local specID
    local getSpec = C_SpecializationInfo and C_SpecializationInfo.GetSpecialization or GetSpecialization
    if getSpec then
        local ok, s = pcall(getSpec)
        if ok then specID = s end
    end
    if type(specID) == "number" and specID > 0 then
        return class .. "_" .. tostring(specID)
    end
    return class .. "_NIL"
end

local function getBarsProfile()
    local p = Bars.profileRef
    if not p then return nil end
    p.scopes = p.scopes or {}
    return p
end

local function getVisualProfileForRow(rowName)
    local DEFAULT = 36
    local iconW, iconH, spacing

    local v
    if ns.savedVarsReady and ns.GetLayoutVisuals then
        v = ns:GetLayoutVisuals(rowName, false)
    end
    if v then
        if type(v.iconWidth)  == "number" and v.iconWidth  > 0 then iconW = math_floor(v.iconWidth)  end
        if type(v.iconHeight) == "number" and v.iconHeight > 0 then iconH = math_floor(v.iconHeight) end
        if type(v.spacing)    == "number" and v.spacing    >= 0 then spacing = math_floor(v.spacing) end
    end

    local bp = Bars.profileRef or {}
    if not iconW and type(bp.iconWidth)  == "number" and bp.iconWidth  > 0 then iconW = math_floor(bp.iconWidth)  end
    if not iconH and type(bp.iconHeight) == "number" and bp.iconHeight > 0 then iconH = math_floor(bp.iconHeight) end
    if (not iconW or not iconH) and type(bp.iconSize) == "number" and bp.iconSize > 0 then
        local s = math_floor(bp.iconSize)
        iconW = iconW or s
        iconH = iconH or s
    end
    iconW = iconW or DEFAULT
    iconH = iconH or DEFAULT

    if not spacing then
        if type(bp.iconSpacing) == "number" and bp.iconSpacing >= 0 then
            spacing = math_floor(bp.iconSpacing)
        else
            spacing = 2
        end
    end

    return iconW, iconH, spacing
end

local function rowVisualsBlock(rowName)
    if ns.savedVarsReady and ns.GetLayoutVisuals then
        return ns:GetLayoutVisuals(rowName, false)
    end
    return nil
end

local function styleFromTable(t, dFont, dSize, dFlags, dAnchor, dX, dY)
    return {
        font   = (t and t.font)   or dFont   or "default",
        size   = (t and type(t.size) == "number" and t.size > 0 and t.size) or dSize or 12,
        flags  = (t and t.flags)  or dFlags  or "OUTLINE",
        anchor = (t and t.anchor) or dAnchor or "BOTTOMRIGHT",
        x      = (t and type(t.x) == "number") and t.x or dX or 0,
        y      = (t and type(t.y) == "number") and t.y or dY or 0,
    }
end

local function rowOrientation(rowName)
    local v = rowVisualsBlock(rowName)
    if v and v.orientation == "V" then return "V" end
    return "H"
end

local function rowIconBorderStyle(rowName)
    local v = rowVisualsBlock(rowName)
    local enabled = not (v and v.showBorder == false)
    local color = (v and type(v.borderColor) == "table") and v.borderColor or nil
    return enabled, color
end

local function getVisualProfileTextForRow(rowName)
    local bp = Bars.profileRef or {}
    local v = rowVisualsBlock(rowName)
    local t = (v and v.textStack) or (v and v.text) or nil

    local legacyFont   = bp.stackTextFont
    local legacySize   = (type(bp.stackTextSize) == "number" and bp.stackTextSize > 0) and bp.stackTextSize or nil
    local legacyAnchor = bp.stackTextAnchor

    return styleFromTable(t,
        legacyFont, legacySize, "OUTLINE", legacyAnchor or "BOTTOMRIGHT", -1, 1)
end

local function getVisualProfileCooldownTextForRow(rowName)
    local v = rowVisualsBlock(rowName)
    local t = (v and v.textCooldown) or (v and v.text) or nil
    return styleFromTable(t, "default", 14, "OUTLINE", "CENTER", 0, 0)
end

local function getRowsForScope(scopeKey)
    local p = getBarsProfile()
    if not p then return nil end
    local s = p.scopes[scopeKey]
    if not s then
        s = { rows = {}, seedFromCDM = true }
        p.scopes[scopeKey] = s
    end
    s.rows = s.rows or {}
    for _, n in ipairs(ROW_NAMES) do
        s.rows[n] = s.rows[n] or { displayed = {}, candidates = {} }
        s.rows[n].displayed  = s.rows[n].displayed  or {}
        s.rows[n].candidates = s.rows[n].candidates or {}
    end
    return s.rows
end

function Bars:GetCurrentRows()
    local key = self._currentScopeKey or self:GetCurrentScopeKey()
    return getRowsForScope(key)
end

function Bars:GetScopes()
    local p = getBarsProfile()
    local out = {}
    if not (p and p.scopes) then return out end
    for k in pairs(p.scopes) do
        out[#out + 1] = k
    end
    table.sort(out)
    return out
end

local function migrateLegacyRows()
    local p = getBarsProfile()
    if not p then return nil end
    local legacy = rawget(p, "rows")
    if type(legacy) ~= "table" then return nil end
    local hasContent = false
    for _, n in ipairs(ROW_NAMES) do
        local r = legacy[n]
        if type(r) == "table" then
            if (type(r.displayed) == "table" and #r.displayed > 0)
               or (type(r.candidates) == "table" and #r.candidates > 0) then
                hasContent = true
                break
            end
        end
    end
    local key = Bars:GetCurrentScopeKey()
    local destRows = getRowsForScope(key)
    if hasContent and destRows then
        for _, n in ipairs(ROW_NAMES) do
            local src = legacy[n]
            if type(src) == "table" then
                local dst = destRows[n]
                local dstEmpty = (#dst.displayed == 0 and #dst.candidates == 0)
                if dstEmpty then
                    if type(src.displayed) == "table" then
                        for i = 1, #src.displayed do dst.displayed[i] = src.displayed[i] end
                    end
                    if type(src.candidates) == "table" then
                        for i = 1, #src.candidates do dst.candidates[i] = src.candidates[i] end
                    end
                end
            end
        end
        dlog("migrated legacy Bars rows -> scope=%s", key)
    end
    p.rows = nil
    return hasContent and key or nil
end

local function backfillSummonDurations()
    local p = getBarsProfile()
    if not (p and p.scopes) then return 0 end
    local n = 0
    for scopeKey, scope in pairs(p.scopes) do
        if type(scope) == "table" and type(scope.rows) == "table" then
            for rowName, row in pairs(scope.rows) do
                if type(row) == "table" and type(row.displayed) == "table" then
                    for i = 1, #row.displayed do
                        local e = row.displayed[i]
                        if type(e) == "table" and e.type == "spell" then
                            local id = tonumber(e.id)
                            local known = id and KNOWN_SUMMON_DURATIONS[id]
                            if known and not (tonumber(e.summonDuration) and tonumber(e.summonDuration) > 0) then
                                e.summonDuration = known
                                n = n + 1
                                dlog("backfilled summonDuration=%d for spell:%d (scope=%s row=%s)",
                                     known, id, tostring(scopeKey), tostring(rowName))
                            end
                        end
                    end
                end
            end
        end
    end
    if n > 0 then
        dlog("backfillSummonDurations: %d entries updated", n)
    end
    return n
end

local function getRowProfile(name)
    if not Bars.profileRef then return nil end
    local rows = Bars:GetCurrentRows()
    if not rows then return nil end
    rows[name] = rows[name] or { displayed = {}, candidates = {} }
    rows[name].displayed  = rows[name].displayed  or {}
    rows[name].candidates = rows[name].candidates or {}
    rows[name].rows2 = rows[name].rows2 or { enabled = false, displayed = {} }
    rows[name].rows2.displayed = rows[name].rows2.displayed or {}
    return rows[name]
end

function Bars.EntryKey(entry)
    if not (entry and entry.type and entry.id) then return nil end
    local slot = entry.type == "item" and tonumber(entry.slot)
    if slot then return "slot:" .. slot end
    return entry.type .. ":" .. tostring(tonumber(entry.id) or entry.id)
end

local function entriesEqual(a, b)
    local key = Bars.EntryKey(a)
    return key ~= nil and key == Bars.EntryKey(b)
end

local function findEntry(list, entry)
    if not (list and entry) then return nil end
    for i = 1, #list do
        if entriesEqual(list[i], entry) then
            return i
        end
    end
    return nil
end

local CDM = {}

local CDM_CATEGORIES = {
    EssentialCooldowns = { 0, 5, 7 },
    UtilityCooldowns = { 1 },
}

local function cdmAvailable()
    return C_CooldownViewer
        and type(C_CooldownViewer.GetCooldownViewerCategorySet) == "function"
        and type(C_CooldownViewer.GetCooldownViewerCooldownInfo) == "function"
end

local function scanCategory(cat, configuredOnly, layout)
    local out = {}
    if not cdmAvailable() then return out end
    local ids
    if configuredOnly and layout then
        ids = layout.configured[cat]
        if not ids and cat <= 3 then return out end
    end
    if type(ids) ~= "table" then
        local ok, categoryIDs = pcall(C_CooldownViewer.GetCooldownViewerCategorySet, cat, not configuredOnly)
        if ok then ids = categoryIDs end
    end
    if type(ids) ~= "table" then return out end
    for _, cdID in ipairs(ids) do
        local ok, info = pcall(C_CooldownViewer.GetCooldownViewerCooldownInfo, cdID)
        if ok and type(info) == "table"
            and not isSecret(info.isInvisible) and not info.isInvisible
            and (not configuredOnly or (not isSecret(info.isKnown) and info.isKnown ~= false)) then
            local rawOverride = not isSecret(info.overrideSpellID) and tonumber(info.overrideSpellID) or nil
            local rawSpell = not isSecret(info.spellID) and tonumber(info.spellID) or nil
            local sid = rawOverride or rawSpell
            local slot = not isSecret(info.equipSlot) and tonumber(info.equipSlot) or nil
            if slot and GetInventoryItemID then
                local okItem, id = pcall(GetInventoryItemID, "player", slot)
                if okItem and not isSecret(id) and id then
                    out[#out + 1] = { type = "item", id = id, slot = slot }
                end
            elseif sid and sid > 0 then
                out[#out + 1] = { type = "spell", id = sid }
            end
        end
    end
    return out
end

local function scanCDMRow(rowName, configuredOnly, layout)
    local entries = {}
    for _, cat in ipairs(CDM_CATEGORIES[rowName]) do
        for _, entry in ipairs(scanCategory(cat, configuredOnly, layout)) do
            entries[#entries + 1] = entry
        end
    end
    return entries
end

local function dedupForRow(rowName, entries)
    local rp = getRowProfile(rowName)
    if not rp then return entries end
    local seen = {}
    local displayed = rp.displayed or {}
    for i = 1, #displayed do
        local key = Bars.EntryKey(displayed[i])
        if key then seen[key] = true end
    end
    for _, entry in ipairs(rp.rows2 and rp.rows2.displayed or {}) do
        local key = Bars.EntryKey(entry)
        if key then seen[key] = true end
    end
    local out = {}
    for i = 1, #entries do
        local e = entries[i]
        local key = Bars.EntryKey(e)
        if key and not seen[key] then
            seen[key] = true
            tinsert(out, e)
        end
    end
    return out
end

function CDM:GetStarterSpells(rowName)
    if not CDM_CATEGORIES[rowName] or InCombatLockdown()
        or (C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret()) then return {} end
    return scanCDMRow(rowName, false)
end

function CDM:ScanRow(rowName)
    if not cdmAvailable() then
        dlog("CDM:ScanRow(%s): CDM API unavailable", tostring(rowName))
        return false, "CDM API unavailable"
    end
    if C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret() then
        dlog("CDM:ScanRow(%s): CDM restricted in encounter", tostring(rowName))
        return false, "CDM restricted in encounter"
    end
    if not CDM_CATEGORIES[rowName] then
        return false, "no CDM category for this row"
    end
    local entries = scanCDMRow(rowName, false)
    entries = dedupForRow(rowName, entries)
    local rp = getRowProfile(rowName)
    if not rp then return false, "profile not ready" end
    wipe(rp.candidates)
    for i = 1, #entries do rp.candidates[i] = entries[i] end
    dlog("CDM:ScanRow(%s): %d candidates", rowName, #rp.candidates)
    return true, #rp.candidates
end

function CDM:ScanAll()
    if not cdmAvailable() then
        dlog("CDM:ScanAll: CDM API unavailable")
        return false, "CDM API unavailable"
    end
    local total = 0
    for rowName in pairs(CDM_CATEGORIES) do
        local ok, count = self:ScanRow(rowName)
        if ok then total = total + count end
    end
    return true, total
end

Bars.Scanner = Bars.Scanner or {}
Bars.Scanner.CDM = CDM

local TRINKET_SLOTS = { 13, 14 }
local TRINKET_SLOT_SET = { [13] = true, [14] = true }

local TrinketScanner = { pendingItems = {} }

local function itemAlreadyDisplayedInTrinkets(itemID)
    local rp = getRowProfile("Trinkets")
    local displayed = rp and rp.displayed
    if type(displayed) ~= "table" then return false end
    for i = 1, #displayed do
        local e = displayed[i]
        if e and e.type == "item" and e.id == itemID then return true end
    end
    return false
end

local function readSlotIfOnUse(slot)
    local ok, itemID = pcall(GetInventoryItemID, "player", slot)
    if not ok or isSecret(itemID) then return nil, nil, true end
    if not itemID then
        return nil, nil, TrinketScanner.worldSettling or not UnitExists("player")
    end
    if C_Item.IsItemDataCachedByID and not C_Item.IsItemDataCachedByID(itemID) then
        TrinketScanner.pendingItems[itemID] = true
        if C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(itemID) end
        return nil, nil, true
    end
    local readable, _, sid = pcall(C_Item.GetItemSpell, itemID)
    if not readable or isSecret(sid) then return nil, nil, true end
    if type(sid) == "number" and sid > 0 then return itemID, sid end
    if not (C_TooltipInfo and C_TooltipInfo.GetInventoryItem and ITEM_SPELL_TRIGGER_ONUSE) then
        return nil, nil, TrinketScanner.worldSettling and itemAlreadyDisplayedInTrinkets(itemID)
    end
    local read, tip = pcall(C_TooltipInfo.GetInventoryItem, "player", slot)
    if not read or isSecret(tip) or not tip or isSecret(tip.lines) or not tip.lines or #tip.lines == 0 then
        return nil, nil, true
    end
    local uncertain = false
    local useType = Enum and Enum.TooltipDataLineType and Enum.TooltipDataLineType.ItemSpellTriggerOnUse
    for _, line in ipairs(tip.lines) do
        if useType and not isSecret(line.type) and line.type == useType then return itemID end
        local label = line.leftText
        if isSecret(label) then uncertain = true
        elseif type(label) == "string" and label:sub(1, #ITEM_SPELL_TRIGGER_ONUSE) == ITEM_SPELL_TRIGGER_ONUSE then
            return itemID
        end
    end
    if TrinketScanner.worldSettling and itemAlreadyDisplayedInTrinkets(itemID) then
        return nil, nil, true
    end
    return nil, nil, uncertain
end

local function readEquippedOnUseTrinkets()
    local out, pending = {}, false
    for _, slot in ipairs(TRINKET_SLOTS) do
        local itemID, spellID, incomplete = readSlotIfOnUse(slot)
        pending = pending or incomplete
        if itemID then
            tinsert(out, { slot = slot, itemID = itemID, spellID = spellID })
        end
    end
    return out, pending
end

function TrinketScanner:Settle()
    self.generation = (self.generation or 0) + 1
    local generation = self.generation
    self.worldSettling = true
    for _, delay in ipairs({0.5, 2, 5}) do
        C_Timer.After(delay, function()
            if generation ~= self.generation or not Bars._enabled then return end
            if delay == 5 then self.worldSettling = nil end
            self:Sync()
        end)
    end
end

function TrinketScanner:Sync()
    if InCombatLockdown() then return false, "combat" end
    local rp = getRowProfile("Trinkets")
    if not rp then return false, "profile not ready" end
    local p = getBarsProfile() or {}
    local trinkets, pending = readEquippedOnUseTrinkets()
    self.awaitingItemData = pending
    if pending then return true, "pending" end

    wipe(rp.candidates)
    for i = 1, #trinkets do
        rp.candidates[i] = { type = "item", id = trinkets[i].itemID, slot = trinkets[i].slot }
    end

    if p.autoTrinkets == false then
        dlog("Trinkets:Sync: autoTrinkets=false -- displayed list preserved (%d trinkets equipped)", #trinkets)
        return true, "manual"
    end

    local desired = {}
    for i = 1, #trinkets do
        desired[i] = { type = "item", id = trinkets[i].itemID, slot = trinkets[i].slot }
    end

    local cur = rp.displayed
    local changed = (#cur ~= #desired)
    if not changed then
        for i = 1, #desired do
            if not entriesEqual(cur[i], desired[i]) or cur[i].id ~= desired[i].id then
                changed = true
                break
            end
        end
    end

    if not changed then
        dlog("Trinkets:Sync: noop (%d on-use trinkets equipped, displayed already matches)", #desired)
        return true, "noop"
    end

    for _, entry in ipairs(desired) do
        for _, saved in ipairs(cur) do
            if saved.type == "item" and saved.id == entry.id and (not saved.slot or saved.slot == entry.slot) then
                ns._deepCopyMissing(entry, saved)
                break
            end
        end
    end
    wipe(rp.displayed)
    for i = 1, #desired do rp.displayed[i] = desired[i] end
    dlog("Trinkets:Sync: %d on-use trinkets equipped -> displayed updated", #desired)

    local row = Bars.rows and Bars.rows["Trinkets"]
    if row and row.Rebuild then
        row:Rebuild()
    end
    return true, "updated"
end

function TrinketScanner:Scan()
    local rp = getRowProfile("Trinkets")
    if not rp then return false, "profile not ready" end
    local trinkets, pending = readEquippedOnUseTrinkets()
    if pending then return true, "pending" end
    wipe(rp.candidates)
    for i = 1, #trinkets do
        rp.candidates[i] = { type = "item", id = trinkets[i].itemID, slot = trinkets[i].slot }
    end
    dlog("Trinkets:Scan: %d on-use candidates", #rp.candidates)
    return true, #rp.candidates
end

function TrinketScanner:AutoAdd()
    local rp = getRowProfile("Trinkets")
    if not rp then return false, "profile not ready" end
    self:Sync()
    dlog("Trinkets:AutoAdd (legacy): displayed=%d", #rp.displayed)
    return true, #rp.displayed
end

function TrinketScanner:GetStatus()
    local out = {}
    local trinkets = readEquippedOnUseTrinkets()
    for i = 1, #trinkets do
        local t = trinkets[i]
        local entry = {
            slot    = t.slot,
            itemID  = t.itemID,
            spellID = t.spellID,
        }
        if C_Item and C_Item.GetItemCooldown then
            local ok, s, d = pcall(C_Item.GetItemCooldown, t.itemID)
            if ok then
                entry.cdStart    = s
                entry.cdDuration = d
                if not isSecret(s) and not isSecret(d) and type(s) == "number" and type(d) == "number" and d > 0 then
                    local remaining = (s + d) - GetTime()
                    entry.ready     = remaining <= 0
                    entry.remaining = remaining > 0 and remaining or 0
                end
            end
        end
        out[i] = entry
    end
    return out
end

Bars.Scanner.Trinkets = TrinketScanner

local function getConsumablesProfile()
    local p = getBarsProfile()
    if not p then return nil end
    if type(p.consumables) ~= "table" then
        p.consumables = {
            enabledPresets = {},
            customItems    = {},
            showItemCount  = true,
            hideIfMissing  = true,
            showTooltip    = true,
        }
    end
    local c = p.consumables
    if type(c.enabledPresets) ~= "table" then c.enabledPresets = {} end
    if type(c.customItems) ~= "table" then c.customItems = {} end
    return c
end

local function itemCountFor(itemID)
    if not (C_Item and C_Item.GetItemCount and itemID) then return 0 end
    local ok, total = pcall(C_Item.GetItemCount, itemID, false, true)
    if not ok then return 0 end
    if isSecret(total) then return 0 end
    return (type(total) == "number" and total > 0) and total or 0
end

local function consumableTotalCount(itemID, altItemIDs)
    local total = itemCountFor(itemID)
    if type(altItemIDs) == "table" then
        for i = 1, #altItemIDs do
            total = total + itemCountFor(altItemIDs[i])
        end
    end
    return total
end

local function consumableDisplayItemID(itemID, altItemIDs)
    if itemCountFor(itemID) > 0 then return itemID end
    if type(altItemIDs) == "table" then
        for i = 1, #altItemIDs do
            if itemCountFor(altItemIDs[i]) > 0 then return altItemIDs[i] end
        end
    end
    return itemID
end

function Bars:ConsumableDisplayItemID(itemID, altItemIDs)
    return consumableDisplayItemID(itemID, altItemIDs)
end

local ConsumablesScanner = {}

local function buildConsumableEntries()
    local c = getConsumablesProfile()
    if not c then return {} end
    local out = {}
    local seen = {}

    for i = 1, #CONSUMABLE_PRESETS do
        local pr = CONSUMABLE_PRESETS[i]
        if c.enabledPresets[pr.key] == true then
            local displayID = consumableDisplayItemID(pr.itemID, pr.altItemIDs)
            if not seen[displayID] then
                seen[displayID] = true
                out[#out + 1] = {
                    type          = "item",
                    id            = displayID,
                    presetKey     = pr.key,
                    baseItemID    = pr.itemID,
                    altItemIDs    = pr.altItemIDs,
                    combatLockout = pr.combatLockout and true or nil,
                    consumable    = true,
                }
            end
        end
    end

    for itemID in pairs(c.customItems) do
        local id = tonumber(itemID)
        if id and id > 0 and not seen[id] then
            seen[id] = true
            out[#out + 1] = {
                type       = "item",
                id         = id,
                customItem = true,
                consumable = true,
            }
        end
    end

    return out
end

local function consumableEntryInBags(entry)
    local total = consumableTotalCount(entry.baseItemID or entry.id, entry.altItemIDs)
    return total > 0
end

function ConsumablesScanner:Sync()
    local rp = getRowProfile("Consumables")
    if not rp then return false, "profile not ready" end
    local c = getConsumablesProfile()
    if not c then return false, "profile not ready" end

    local entries = buildConsumableEntries()

    wipe(rp.candidates)
    for i = 1, #entries do
        rp.candidates[i] = {
            type          = entries[i].type,
            id            = entries[i].id,
            presetKey     = entries[i].presetKey,
            baseItemID    = entries[i].baseItemID,
            altItemIDs    = entries[i].altItemIDs,
            combatLockout = entries[i].combatLockout,
            customItem    = entries[i].customItem,
            consumable    = true,
        }
    end

    local hideMissing = c.hideIfMissing ~= false
    local desired = {}
    for i = 1, #entries do
        local e = entries[i]
        local include = true
        if hideMissing and not consumableEntryInBags(e) then
            include = false
        end
        if include then
            desired[#desired + 1] = e
        end
    end

    local cur = rp.displayed
    local changed = (#cur ~= #desired)
    if not changed then
        for i = 1, #desired do
            local a, b = cur[i], desired[i]
            if not (a and b and a.type == b.type and tonumber(a.id) == tonumber(b.id)) then
                changed = true
                break
            end
        end
    end

    if changed then
        wipe(rp.displayed)
        for i = 1, #desired do rp.displayed[i] = desired[i] end
        local row = Bars.rows and Bars.rows["Consumables"]
        if row and row.Rebuild then
            row:Rebuild()
        end
    end

    dlog("Consumables:Sync: %d candidates, %d displayed (changed=%s)",
         #rp.candidates, #rp.displayed, tostring(changed))
    return true, changed and "updated" or "noop"
end

function ConsumablesScanner:SetPresetEnabled(key, enabled)
    if type(key) ~= "string" then return false end
    if not CONSUMABLE_PRESETS_BY_KEY[key] then return false end
    local c = getConsumablesProfile()
    if not c then return false end
    c.enabledPresets[key] = enabled and true or nil
    self:Sync()
    return true
end

function ConsumablesScanner:IsPresetEnabled(key)
    local c = getConsumablesProfile()
    if not c then return false end
    return c.enabledPresets[key] == true
end

function ConsumablesScanner:AddCustomItem(itemID)
    itemID = tonumber(itemID)
    if not itemID or itemID <= 0 then return false, "invalid item ID" end
    local c = getConsumablesProfile()
    if not c then return false, "profile not ready" end
    if c.customItems[itemID] == true then return false, "already added" end
    c.customItems[itemID] = true
    self:Sync()
    return true
end

function ConsumablesScanner:RemoveCustomItem(itemID)
    itemID = tonumber(itemID)
    if not itemID then return false, "invalid item ID" end
    local c = getConsumablesProfile()
    if not c then return false, "profile not ready" end
    if not c.customItems[itemID] then return false, "not added" end
    c.customItems[itemID] = nil
    self:Sync()
    return true
end

function ConsumablesScanner:GetPresets()
    return CONSUMABLE_PRESETS
end

Bars.Scanner.Consumables = ConsumablesScanner

local function abilityKeyCandidates(spellID)
    local out = { spellID }
    if C_SpellBook and C_SpellBook.FindBaseSpellByID then
        local ok, b = pcall(C_SpellBook.FindBaseSpellByID, spellID)
        if ok and type(b) == "number" and b ~= 0 and b ~= spellID then
            out[#out + 1] = b
        end
    end
    if C_Spell and C_Spell.GetOverrideSpell then
        local ok, o = pcall(C_Spell.GetOverrideSpell, spellID)
        if ok and type(o) == "number" and o ~= 0 and o ~= out[1] and o ~= out[2] then
            out[#out + 1] = o
        end
    end
    return out
end

local function procGlowEnabledForSpell(spellID)
    if not (ns.savedVarsReady and ns.GetProfile) then return true end
    local ok, p = pcall(ns.GetProfile, ns)
    if not ok or type(p) ~= "table" then return true end
    local abilities = p.abilities
    if type(abilities) ~= "table" then return true end
    local keys = abilityKeyCandidates(spellID)
    for i = 1, #keys do
        local ap = abilities[keys[i]]
        if type(ap) == "table" and type(ap.glow) == "table" then
            local proc = ap.glow.proc
            if type(proc) == "table" and proc.enabled == false then return false end
        end
    end
    return true
end

local function abilityGlowOpts(spellID, which)
    if not (ns.savedVarsReady and ns.GetProfile) then return nil end
    local ok, p = pcall(ns.GetProfile, ns)
    if not ok or type(p) ~= "table" or type(p.abilities) ~= "table" then return nil end
    local keys = abilityKeyCandidates(spellID)
    for i = 1, #keys do
        local ap = p.abilities[keys[i]]
        if type(ap) == "table" and type(ap.glow) == "table" then
            local g = ap.glow[which]
            if type(g) == "table" then return g end
        end
    end
    return nil
end

local function procGlowSetOpts(spellID)
    local opts = { spellID = spellID, reason = "proc:" .. tostring(spellID) }
    local g = abilityGlowOpts(spellID, "proc")
    if g then
        if type(g.style) == "string" then opts.style = g.style end
        local c = g.color
        if type(c) == "table" then
            opts.colorR = tonumber(c[1])
            opts.colorG = tonumber(c[2])
            opts.colorB = tonumber(c[3])
            opts.colorA = tonumber(c[4])
        end
    end
    return opts
end

local function applyReadyGlow(icon, spellID, ready)
    if not (icon and ns.Glow) then return end
    local g = abilityGlowOpts(spellID, "ready")
    local enabled = type(g) == "table" and g.enabled == true
    if enabled and ready and g.combatOnly ~= false
       and not (InCombatLockdown and InCombatLockdown()) then
        ready = false
    end
    if enabled and ready then
        local opts = icon._readyGlowOpts
        if not opts then
            opts = {}
            icon._readyGlowOpts = opts
        end
        opts.reason = "ready:" .. tostring(spellID)
        local gdStyle, gdColor
        if ns.Glow.GetGlobalDefault then
            gdStyle, gdColor = ns.Glow:GetGlobalDefault("ready")
        end
        if type(g.style) == "string" then
            opts.style = g.style
        else
            opts.style = gdStyle or "border"
        end
        if opts.style == "blizzard" then
            opts.style = "border"
        end
        local c = g.color
        if type(c) ~= "table" then c = gdColor end
        if type(c) == "table" then
            opts.colorR = tonumber(c[1]) or 0.3
            opts.colorG = tonumber(c[2]) or 1.0
            opts.colorB = tonumber(c[3]) or 0.3
            opts.colorA = tonumber(c[4]) or 1.0
        else
            opts.colorR, opts.colorG, opts.colorB, opts.colorA = 0.3, 1.0, 0.3, 1.0
        end
        ns.Glow:Set(icon, "ready", opts)
        icon._readyGlowOn = true
    elseif icon._readyGlowOn then
        ns.Glow:Clear(icon, "ready")
        icon._readyGlowOn = nil
    end
end

local function applyMaxStacksGlow(icon, spellID, atMax)
    if not (icon and ns.Glow) then return end
    local g = abilityGlowOpts(spellID, "maxStacks")
    local enabled = type(g) == "table" and g.enabled == true
    if enabled and atMax and g.combatOnly == true
       and not (InCombatLockdown and InCombatLockdown()) then
        atMax = false
    end
    if enabled and atMax then
        local opts = icon._maxStacksGlowOpts
        if not opts then
            opts = {}
            icon._maxStacksGlowOpts = opts
        end
        opts.reason = "maxStacks:" .. tostring(spellID)
        local gdStyle, gdColor
        if ns.Glow.GetGlobalDefault then
            gdStyle, gdColor = ns.Glow:GetGlobalDefault("maxStacks")
        end
        if type(g.style) == "string" then
            opts.style = g.style
        else
            opts.style = gdStyle or "solid"
        end
        if opts.style == "blizzard" then
            opts.style = "solid"
        end
        local c = g.color
        if type(c) ~= "table" then c = gdColor end
        if type(c) == "table" then
            opts.colorR = tonumber(c[1]) or 1.0
            opts.colorG = tonumber(c[2]) or 0.5
            opts.colorB = tonumber(c[3]) or 0.0
            opts.colorA = tonumber(c[4]) or 1.0
        else
            opts.colorR, opts.colorG, opts.colorB, opts.colorA = 1.0, 0.5, 0.0, 1.0
        end
        ns.Glow:Set(icon, "maxStacks", opts)
        icon._maxStacksGlowOn = true
    elseif icon._maxStacksGlowOn then
        ns.Glow:Clear(icon, "maxStacks")
        icon._maxStacksGlowOn = nil
    end
end

local function activeSpellID(baseID)
    if not baseID then return baseID end
    local override = _spellOverrides[baseID]
    if override ~= nil then return override or baseID end
    if C_Spell and C_Spell.GetOverrideSpell then
        local ok, o = pcall(C_Spell.GetOverrideSpell, baseID)
        if ok and not isSecret(o) and type(o) == "number" and o > 0 then return o end
    end
    return baseID
end

local function resolveCooldownSource(sid, activeSID, baseSID)
    local cdSpellID = activeSID
    local cdInfo, activeCDInfo, fallbackCDInfo
    if C_Spell and C_Spell.GetSpellCooldown then
        local ok, info = pcall(C_Spell.GetSpellCooldown, activeSID)
        if ok then cdInfo = info end
        activeCDInfo = cdInfo
        local primaryReal = cdInfo and cdInfo.isActive and not cdInfo.isOnGCD
        if not primaryReal and activeSID == (baseSID or sid) then
            local chosen
            local cand1 = (sid ~= activeSID) and sid or nil
            local cand2 = (baseSID and baseSID ~= activeSID and baseSID ~= sid)
                          and baseSID or nil
            if cand1 then
                local ok2, info2 = pcall(C_Spell.GetSpellCooldown, cand1)
                if ok2 and info2 then
                    fallbackCDInfo = info2
                    if info2.isActive and not info2.isOnGCD then
                        chosen, cdInfo = cand1, info2
                    end
                end
            end
            if not chosen and cand2 then
                local ok3, info3 = pcall(C_Spell.GetSpellCooldown, cand2)
                if ok3 and info3 then
                    fallbackCDInfo = info3
                    if info3.isActive and not info3.isOnGCD then
                        chosen, cdInfo = cand2, info3
                    end
                end
            end
            if chosen then
                cdSpellID = chosen
            end
        end
    end
    return cdSpellID, cdInfo, activeCDInfo, fallbackCDInfo
end

local function resolveBaseSpellID(sid)
    if C_SpellBook and C_SpellBook.FindBaseSpellByID then
        local okB, b = pcall(C_SpellBook.FindBaseSpellByID, sid)
        if okB and not isSecret(b) and type(b) == "number" and b ~= 0 then return b end
    end
    return nil
end

local function snapshotFor(holdKey)
    local snap = _cdSnapshot[holdKey]
    if not snap then
        snap = {}
        _cdSnapshot[holdKey] = snap
    end
    return snap
end

local function spellFamilyMatches(baseID, eventID)
    if not (baseID and eventID) then return false end
    if baseID == eventID then return true end
    if activeSpellID(baseID) == eventID then return true end
    if C_SpellBook and C_SpellBook.FindBaseSpellByID then
        local ok, b = pcall(C_SpellBook.FindBaseSpellByID, eventID)
        if ok and b == baseID then return true end
    end
    return false
end

local function setIconProcGlow(icon, baseID, wanted)
    if not icon then return end
    local suppressed = (wanted and icon._effOnRealCD) and true or false
    if suppressed then
        if not icon._procSuppressLogged then
            icon._procSuppressLogged = true
            dlog("proc glow SUPPRESSED (real CD wins) spell=%s", tostring(baseID))
        end
    else
        icon._procSuppressLogged = nil
    end
    local on = wanted and not suppressed and procGlowEnabledForSpell(baseID)
    if on then
        if not icon._procApplied and ns.Glow then
            icon._procApplied = true
            ns.Glow:Set(icon, "proc", procGlowSetOpts(baseID))
        end
    elseif icon._procApplied then
        icon._procApplied = nil
        if ns.Glow then
            ns.Glow:Clear(icon, "proc")
            applyReadyGlow(icon, baseID, icon._readyNowCached == true)
        end
    end
end

local function entryActiveProcID(baseID)
    if not (baseID and Bars._activeProcs) then return nil end
    for procID in pairs(Bars._activeProcs) do
        if spellFamilyMatches(baseID, procID) then return procID end
    end
    return nil
end

local function dispatchProcGlow(spellID, enabled)
    if type(spellID) ~= "number" then return end
    if not Bars.rows then return end
    for _, row in pairs(Bars.rows) do
        if row and row.icons then
            for i = 1, #row.icons do
                local icon = row.icons[i]
                local entry = icon and icon._entry
                if entry and entry.type == "spell"
                   and spellFamilyMatches(tonumber(entry.id), spellID) then
                    setIconProcGlow(icon, tonumber(entry.id), enabled)
                end
            end
        end
    end
end

function Bars:ReapplyProcGlowForSpell(spellID)
    spellID = tonumber(spellID)
    if not spellID then return end
    local active = false
    if self._activeProcs then
        if self._activeProcs[spellID] == true then
            active = true
        else
            for procID in pairs(self._activeProcs) do
                if spellFamilyMatches(spellID, procID) then
                    active = true
                    break
                end
            end
        end
    end
    dispatchProcGlow(spellID, active)
end

function Bars:ProcDiagnostic()
    if not (ns.Debug and ns.Debug.Log) then return 0 end
    local n = 0
    ns.Debug:Log("[Bars] === procdump (proc-override usability + glow) ===")
    if not self.rows then
        ns.Debug:Log("[Bars] procdump: no rows")
        return 0
    end
    for name, row in pairs(self.rows) do
        if row and row.icons then
            for i = 1, #row.icons do
                local icon = row.icons[i]
                local entry = icon and icon._entry
                if entry and entry.type == "spell" then
                    local base = tonumber(entry.id)
                    local active = activeSpellID(base)
                    local usable, noMana = "?", "?"
                    if C_Spell and C_Spell.IsSpellUsable then
                        local ok, u, m = pcall(C_Spell.IsSpellUsable, active)
                        if ok then
                            usable = (u == true) and "true" or "false"
                            noMana = (m == true) and "true" or "false"
                        end
                    end
                    local procSeen = "no"
                    if self._activeProcs then
                        for procID in pairs(self._activeProcs) do
                            if spellFamilyMatches(base, procID) then
                                procSeen = "yes(" .. tostring(procID) .. ")"
                                break
                            end
                        end
                    end
                    ns.Debug:Log(
                        "[Bars] %s[%d] base=%s active=%s override=%s usable=%s noMana=%s procGlow=%s",
                        tostring(name), i, tostring(base), tostring(active),
                        (active ~= base) and "YES" or "no",
                        usable, noMana, procSeen)
                    n = n + 1
                end
            end
        end
    end
    ns.Debug:Log("[Bars] procdump: %d spell icon(s) reported", n)
    return n
end

local function applyActiveProcsToIcon(icon)
    if not (icon and icon._entry and icon._entry.type == "spell") then return end
    local id = tonumber(icon._entry.id)
    if not id then return end
    if not Bars._activeProcs then return end
    for procID in pairs(Bars._activeProcs) do
        if spellFamilyMatches(id, procID) then
            setIconProcGlow(icon, id, true)
            break
        end
    end
end

local Row = {}
Row.__index = Row
Bars.Row = Row

local function spellIsKnown(spellID)
    if not spellID then return false end
    if IsPlayerSpell then
        local ok, k = pcall(IsPlayerSpell, spellID)
        if ok and k == true then return true end
    end
    if C_SpellBook and C_SpellBook.IsSpellKnown then
        local ok, k = pcall(C_SpellBook.IsSpellKnown, spellID)
        if ok and k == true then return true end
    end
    if C_SpellBook and C_SpellBook.IsSpellKnownOrInSpellBook then
        local ok, k = pcall(C_SpellBook.IsSpellKnownOrInSpellBook, spellID)
        if ok and k == true then return true end
    end
    if IsSpellKnown then
        local ok, k = pcall(IsSpellKnown, spellID)
        if ok and k == true then return true end
    end
    return false
end

local function spellInActiveSpellbook(spellID)
    if not spellID then return false end
    if not (C_SpellBook and C_SpellBook.FindSpellBookSlotForSpell
            and Enum and Enum.SpellBookSpellBank) then
        return spellIsKnown(spellID)
    end
    local okSlot, slot, slotBank = pcall(
        C_SpellBook.FindSpellBookSlotForSpell, spellID, false, true, false, false)
    if not okSlot or not slot then return false end
    if slotBank ~= Enum.SpellBookSpellBank.Player
       and slotBank ~= Enum.SpellBookSpellBank.Pet then
        return false
    end
    if C_SpellBook.IsSpellBookItemOffSpec then
        local okOff, off = pcall(C_SpellBook.IsSpellBookItemOffSpec, slot, slotBank)
        if okOff and off == true then return false end
    end
    if C_SpellBook.GetSpellBookItemType and Enum.SpellBookItemType then
        local okT, itemType = pcall(C_SpellBook.GetSpellBookItemType, slot, slotBank)
        if okT and itemType == Enum.SpellBookItemType.FutureSpell then return false end
    end
    return true
end

local _resourceGatedCache = {}

local function spellHasPositiveResourceGateCost(spellID)
    if not (C_Spell and C_Spell.GetSpellPowerCost) then return false end
    local rune    = Enum and Enum.PowerType and Enum.PowerType.Runes
    local essence = Enum and Enum.PowerType and Enum.PowerType.Essence
    if rune == nil and essence == nil then return false end
    local ok, costs = pcall(C_Spell.GetSpellPowerCost, spellID)
    if not ok or type(costs) ~= "table" then return false end
    for i = 1, #costs do
        local c = costs[i]
        if type(c) == "table" and (c.type == rune or c.type == essence) then
            local cost = c.cost
            local minCost = c.minCost
            if (not isSecret(cost) and (tonumber(cost) or 0) > 0)
               or (not isSecret(minCost) and (tonumber(minCost) or 0) > 0) then
                return true
            end
        end
    end
    return false
end

local function spellHasCooldownSurface(spellID)
    if GetSpellBaseCooldown then
        local ok, base = pcall(GetSpellBaseCooldown, spellID)
        if ok and type(base) == "number" and base > 0 then return true end
    end
    if C_Spell and C_Spell.GetSpellCharges then
        local ok, charges = pcall(C_Spell.GetSpellCharges, spellID)
        if ok and type(charges) == "table" then
            local mc = charges.maxCharges
            if not isSecret(mc) and (tonumber(mc) or 0) > 0 then return true end
        end
    end
    return false
end

local function isResourceGatedNoCooldownSpell(spellID)
    if type(spellID) ~= "number" or spellID <= 0 then return false end
    local cached = _resourceGatedCache[spellID]
    if cached ~= nil then return cached end
    local gated = spellHasPositiveResourceGateCost(spellID)
                  and not spellHasCooldownSurface(spellID)
    _resourceGatedCache[spellID] = gated
    return gated
end

local function getTotemDurationFromMirror(sid, activeSID, baseSID)
    local durFn = (type(GetTotemDuration) == "function" and GetTotemDuration)
        or (C_TotemInfo and type(C_TotemInfo.GetTotemDuration) == "function"
            and C_TotemInfo.GetTotemDuration)
        or nil
    if not durFn then return nil end
    if _mirrorMapDirty then rebuildMirrorMap() end
    local child = _mirrorMap[activeSID] or _mirrorMap[sid]
    if not child and baseSID then child = _mirrorMap[baseSID] end
    if type(child) ~= "table" then return nil end
    local td = child.totemData
    if not isSecret(td) and td == nil then return nil end
    local slot = child.preferredTotemUpdateSlot
    if not isSecret(slot) and slot == nil then return nil end
    local ok, durObj = pcall(durFn, slot)
    if not ok or durObj == nil then return nil end
    if not durationShowsCooldown(durObj) then return nil end
    return durObj
end

local function getSpellTexture(spellID, activeID)
    if not (C_Spell and C_Spell.GetSpellTexture) then return nil end
    local ok, tex, _, conditional = pcall(C_Spell.GetSpellTexture, spellID)
    if ok and (isSecret(conditional) or conditional) then return conditional end
    if activeID and activeID ~= spellID then
        local okOverride, texture = pcall(C_Spell.GetSpellTexture, activeID)
        if okOverride and (isSecret(texture) or texture) then return texture end
    end
    if ok then return tex end
end

local function getItemTexture(itemID)
    if C_Item and C_Item.GetItemIconByID then
        local ok, tex = pcall(C_Item.GetItemIconByID, itemID)
        if ok and tex then return tex end
    end
    return nil
end

local function getDurationFor(icon)
    if icon._dur then return icon._dur end
    if not (C_DurationUtil and C_DurationUtil.CreateDuration) then return nil end
    icon._dur = C_DurationUtil.CreateDuration()
    return icon._dur
end

function Row:New(name)
    local anchor = ns:GetAnchor(name)
    if not (anchor and anchor.frame) then
        dlog("Row:New(%s): anchor missing -- skipping", tostring(name))
        return nil
    end
    local self_ = setmetatable({}, Row)
    self_.name      = name
    self_.anchor    = anchor
    self_.icons      = {}
    self_._iconsRow1 = {}
    self_._iconsRow2 = {}
    self_._row2enabled = false
    self_.eventFrame = nil

    local c = CreateFrame("Frame", "TenUIBarsContainer_" .. name, anchor.frame)
    c:SetAllPoints(anchor.frame)
    self_.container = c

    return self_
end

function Row:SetRow2Enabled(enabled)
    local rp = getRowProfile(self.name)
    if not rp then return end
    rp.rows2 = rp.rows2 or { enabled = false, displayed = {} }
    rp.rows2.enabled = enabled and true or false
    self._row2enabled = rp.rows2.enabled
    self:Rebuild()
end

local function destroyIconList(list, retained)
    for i = 1, #list do
        local icon = list[i]
        if icon and not (retained and retained[icon]) then
            if icon.frame and ns.TrackedAuras then
                ns.TrackedAuras:ReleaseCooldownOverlays(icon)
            end
            if ns.Glow and ns.Glow.ClearAll then
                pcall(ns.Glow.ClearAll, ns.Glow, icon)
            end
            if icon.ClearCooldown then
                pcall(icon.ClearCooldown, icon)
            end
            if icon.Destroy then
                pcall(icon.Destroy, icon)
            end
        end
        list[i] = nil
    end
end

function Row:DestroyIcons()
    Bars._pressIndex = nil
    destroyIconList(self._iconsRow1)
    destroyIconList(self._iconsRow2)
    for i = 1, #self.icons do self.icons[i] = nil end
end

local function countVisibleIcons(iconList)
    if type(iconList) ~= "table" then return 0 end
    local n = 0
    for i = 1, #iconList do
        local icon = iconList[i]
        if icon and not icon._hiddenUnknown then n = n + 1 end
    end
    return n
end

local function abilityOptions(entry)
    local profile = ns.savedVarsReady and ns:GetProfile()
    return profile and profile.abilities and profile.abilities[entry.id]
end

local function hideSpellEntry(entry)
    if entry.type ~= "spell" then return false end
    local options = abilityOptions(entry)
    if options and options.visibility and options.visibility.combatOnly and not InCombatLockdown() then
        return true
    end
    return entry.hideWhileUnknown == true and not spellInActiveSpellbook(entry.id)
end

local function syncAbilityDebuff(icon, entry, timer)
    if not ns.TrackedAuras then return end
    if timer then
        local ids = { [entry.id] = true }
        local base = resolveBaseSpellID(entry.id)
        if base then ids[base] = true end
        local active = activeSpellID(base or entry.id)
        if active then ids[active] = true end
        if _mirrorMapDirty then rebuildMirrorMap() end
        local child = _mirrorMap[active or entry.id] or _mirrorMap[entry.id] or _mirrorMap[base]
        local info = child and child.cooldownInfo
        if not isSecret(info) and type(info) == "table" then
            local function addID(id)
                if not isSecret(id) and type(id) == "number" and id > 0 then ids[id] = true end
            end
            addID(info.spellID)
            addID(info.overrideSpellID)
            addID(info.overrideTooltipSpellID)
            if not isSecret(info.linkedSpellIDs) and type(info.linkedSpellIDs) == "table" then
                for _, id in ipairs(info.linkedSpellIDs) do addID(id) end
            end
        end
        ns.TrackedAuras:SyncCooldownAura(icon, "target", ids, timer.showText, timer.showSwipe,
            timer.style, active or entry.id, timer.appearance)
    else
        ns.TrackedAuras:SyncCooldownAura(icon, "target")
    end
end

local function syncAbilityBuff(icon)
    if not ns.TrackedAuras then return end
    local timer = icon._buffTimer
    if timer and ns.Auras then
        local ids = ns.Auras:GetCooldownBuffFilter(timer.key)
        ns.TrackedAuras:SyncCooldownAura(icon, "player", ids,
            timer.showText, timer.showSwipe, timer.style, nil, timer.appearance)
    else
        ns.TrackedAuras:SyncCooldownAura(icon, "player")
    end
end

ns:RegisterMessage("AURA_LIST_UPDATED", function()
    for _, row in pairs(Bars.rows) do
        for _, icon in ipairs(row.icons) do
            if icon._buffTimer then syncAbilityBuff(icon) end
        end
    end
end)

local function applyAbilityTimer(icon, entry, showText, showSwipe, rowStyle, rowName)
    local options = entry.type == "spell" and abilityOptions(entry)
    local text = options and options.warnings and options.warnings.cooldownText or nil
    local style = rowStyle
    if text and (text.custom or text.font ~= "default" or text.size ~= 13
        or text.anchor ~= "CENTER" or text.x ~= 0 or text.y ~= 0) then
        style = text
    end
    showText = showText and not (text and text.enabled == false)
    icon.frame.cooldown:SetHideCountdownNumbers(not showText)
    icon:ApplyCooldownTextStyle(style)
    if entry.type == "spell" and ns.TrackedAuras and
       (entry.id == VOIDFORM_SPELL_ID or entry.id == VOIDFORM_CDM_SPELL_ID or entry.id == VOID_VOLLEY_SPELL_ID) then
        ns.TrackedAuras:SetupPlayerAuraCount(icon, VOID_VOLLEY_AURA_ID)
    end
    icon._debuffTimer = nil
    local appearance
    if options and (options.targetDebuffTimer or options.replaceWithBuff) then
        local width, height = getVisualProfileForRow(rowName)
        local border, color = rowIconBorderStyle(rowName)
        appearance = { width = width, height = height, border = border and (color or { 0, 0, 0, 1 }) or nil }
    end
    if options and options.targetDebuffTimer then
        icon._debuffTimer = { showText = showText, showSwipe = showSwipe, style = style, appearance = appearance }
    end
    syncAbilityDebuff(icon, entry, icon._debuffTimer)
    icon._buffTimer = options and options.replaceWithBuff and {
        key = options.replaceWithBuff, showText = showText, showSwipe = showSwipe, style = style, appearance = appearance,
    } or nil
    syncAbilityBuff(icon)
end

local function buildIconsForList(container, displayedList, showText, rowName, available, retained)
    local out = {}
    local textStyle = rowName and getVisualProfileTextForRow(rowName) or nil
    local cdTextStyle = rowName and getVisualProfileCooldownTextForRow(rowName) or nil
    local drawSwipe = not (Bars.profileRef and Bars.profileRef.showDurationSwipe == false)
    local borderOn, borderColor = true, nil
    if rowName then borderOn, borderColor = rowIconBorderStyle(rowName) end
    for i = 1, #displayedList do
        local entry = displayedList[i]
        local tex
        if entry.type == "spell" then
            tex = getSpellTexture(entry.id)
        elseif entry.type == "item" then
            tex = getItemTexture(entry.id)
        end
        local reusable = available[entry]
        local icon = reusable and tremove(reusable)
        if icon then
            retained[icon] = true
            icon:SetTexture(tex)
            icon:SetBorder(borderOn, borderColor)
            icon:SetDrawSwipe(drawSwipe)
        else
            icon = ns.Widgets.Icon:New(container, {
                texture        = tex,
                border         = borderOn,
                borderColor    = borderColor,
                cooldown       = true,
                countdown      = showText,
                cooldownSwipe  = drawSwipe,
                stackText      = true,
                zoomIcon       = true,
            })
        end
        icon._entry = entry
        out[i] = icon
        local hideThis = hideSpellEntry(entry)
        icon._hiddenUnknown = hideThis
        if icon.SetShown then
            pcall(icon.SetShown, icon, not hideThis)
        end
        applyActiveProcsToIcon(icon)
        if textStyle and icon.ApplyTextStyle then
            icon:ApplyTextStyle(textStyle)
        end
        applyAbilityTimer(icon, entry, showText, drawSwipe, cdTextStyle, rowName)
        if entry.type == "item" and entry.consumable and icon.SetItemTooltip then
            local c = getConsumablesProfile()
            local wantTip = not (c and c.showTooltip == false)
            icon:SetItemTooltip(entry.id, wantTip)
        end
    end
    return out
end

local function hiddenUnknownSignature(displayedList)
    local sig = ""
    for i = 1, #displayedList do
        local entry = displayedList[i]
        if entry.hideWhileUnknown and entry.type == "spell" then
            local known = spellInActiveSpellbook(entry.id) and "1" or "0"
            sig = sig .. tostring(entry.id) .. ":" .. known .. ";"
        end
    end
    return sig
end

function Row:Rebuild()
    self.keybindVisuals = rowVisualsBlock(self.name)
    Bars._pressIndex = nil
    local rp = getRowProfile(self.name)
    if not rp then return end
    local displayed1 = rp.displayed or {}
    local rows2      = rp.rows2 or { enabled = false, displayed = {} }
    local displayed2 = (rows2.enabled and rows2.displayed) or {}
    self._row2enabled = rows2.enabled and true or false

    local parent = Bars.profileRef or {}
    if #displayed1 == 0 and #displayed2 == 0 then
        self:DestroyIcons()
        self._hiddenSig = ""
        if self.name == "Consumables" then self:Layout() end
        if self.container then self.container:SetAlpha(0) end
        return
    end

    local showText = parent.showCooldownText ~= false
    local available, retained = {}, {}
    for _, icon in ipairs(self.icons) do
        local entry = icon._entry
        if icon.frame and entry then
            local bucket = available[entry] or {}
            bucket[#bucket + 1] = icon
            available[entry] = bucket
        end
    end
    local first = buildIconsForList(self.container, displayed1, showText, self.name, available, retained)
    local second = buildIconsForList(self.container, displayed2, showText, self.name, available, retained)
    destroyIconList(self._iconsRow1, retained)
    destroyIconList(self._iconsRow2, retained)
    self._iconsRow1, self._iconsRow2 = first, second
    self._hiddenSig = hiddenUnknownSignature(displayed1) .. "|" .. hiddenUnknownSignature(displayed2)

    local flat = self.icons
    local n = 0
    for i = 1, #self._iconsRow1 do
        n = n + 1
        flat[n] = self._iconsRow1[i]
    end
    for i = 1, #self._iconsRow2 do
        n = n + 1
        flat[n] = self._iconsRow2[i]
    end
    for i = n + 1, #flat do flat[i] = nil end

    local visible = countVisibleIcons(self._iconsRow1) + countVisibleIcons(self._iconsRow2)
    if self.container then self.container:SetAlpha(visible > 0 and 1 or 0) end

    self:Layout()
    self:Refresh()
end

function Row:GetIconSize()
    local p = Bars.profileRef or {}
    local s = p.iconSize
    if type(s) == "number" and s > 0 then return math_floor(s) end
    return 36
end

local function layoutIconRow(anchor, iconList, iconW, iconH, spacing, mode, crossOffset, orient, visuals)
    local count = countVisibleIcons(iconList)
    if count == 0 then return end
    local vertical = orient == "V"
    local totalW = count * iconW + (count - 1) * spacing
    local totalH = count * iconH + (count - 1) * spacing
    local slot = 0
    for i = 1, #iconList do
        local icon = iconList[i]
        if icon and icon._hiddenUnknown then
            if icon.frame then icon.frame:ClearAllPoints() end
        elseif icon and icon.frame then
            local f = icon.frame
            f:ClearAllPoints()
            f:SetSize(iconW, iconH)
            ns.StyleCooldownIcon(icon, anchor.frame.anchorName, visuals)
            if f.cooldown then
                f.cooldown:ClearAllPoints()
                f.cooldown:SetAllPoints(f)
            end
            if vertical then
                local step = slot * (iconH + spacing)
                if mode == "LEFT" then
                    f:SetPoint("TOPLEFT", anchor.frame, "TOPLEFT", crossOffset, -step)
                elseif mode == "RIGHT" then
                    f:SetPoint("BOTTOMLEFT", anchor.frame, "BOTTOMLEFT", crossOffset, step)
                else
                    local top = (totalH / 2) - step
                    f:SetPoint("TOPLEFT", anchor.frame, "LEFT", crossOffset, top)
                end
            else
                if mode == "LEFT" then
                    local x = slot * (iconW + spacing)
                    f:SetPoint("TOPLEFT", anchor.frame, "TOPLEFT", x, crossOffset)
                elseif mode == "RIGHT" then
                    local x = -(slot * (iconW + spacing))
                    f:SetPoint("TOPRIGHT", anchor.frame, "TOPRIGHT", x, crossOffset)
                else
                    local left = -(totalW / 2) + slot * (iconW + spacing)
                    f:SetPoint("TOPLEFT", anchor.frame, "TOP", left, crossOffset)
                end
            end
            slot = slot + 1
        end
    end
end

function Row:Layout()
    ns.RefreshHUDActions()
    local anchor = self.anchor
    if not (anchor and anchor.frame) then return end
    local count1 = countVisibleIcons(self._iconsRow1 or {})
    local count2 = countVisibleIcons(self._iconsRow2 or {})
    if count1 == 0 and count2 == 0 then
        if self.name == "Consumables" and not InCombatLockdown() and ns.AutoFitAnchor then
            ns:AutoFitAnchor(self.name, 1, 1)
        end
        return
    end

    local parent = Bars.profileRef or {}
    local visuals = rowVisualsBlock(self.name) or {}
    local mode = visuals.growth or parent.iconAnchor or "CENTER"
    if mode ~= "LEFT" and mode ~= "CENTER" and mode ~= "RIGHT" then mode = "CENTER" end

    local iconW, iconH, spacing = getVisualProfileForRow(self.name)
    if type(spacing) ~= "number" or spacing < 0 then spacing = 0 end

    local orient = rowOrientation(self.name)

    if count1 > 0 then
        layoutIconRow(anchor, self._iconsRow1, iconW, iconH, spacing, mode, 0, orient, visuals)
    end

    if count2 > 0 then
        local cross2
        if orient == "V" then
            cross2 = iconW + spacing
        else
            cross2 = -(iconH + spacing)
        end
        layoutIconRow(anchor, self._iconsRow2, iconW, iconH, spacing, mode, cross2, orient, visuals)
    end

    if ns.AutoFitAnchor then
        local fitW, fitH
        if orient == "V" then
            local function colSpan(n)
                if n <= 0 then return 0 end
                return n * iconH + (n - 1) * spacing
            end
            fitH = math_max(colSpan(count1), colSpan(count2))
            fitW = iconW
            if count2 > 0 then fitW = iconW + spacing + iconW end
        else
            local function rowSpan(n)
                if n <= 0 then return 0 end
                return n * iconW + (n - 1) * spacing
            end
            fitW = math_max(rowSpan(count1), rowSpan(count2))
            fitH = iconH
            if count2 > 0 then fitH = iconH + spacing + iconH end
        end
        if fitW > 0 and fitH > 0 then
            ns:AutoFitAnchor(self.name, fitW, fitH)
        end
    end
end

function Row:ApplyVisualOptions()
    self.keybindVisuals = rowVisualsBlock(self.name)
    local textStyle = getVisualProfileTextForRow(self.name)
    local cdTextStyle = getVisualProfileCooldownTextForRow(self.name)
    local borderOn, borderColor = rowIconBorderStyle(self.name)
    for i = 1, #self.icons do
        local icon = self.icons[i]
        if icon and icon.ApplyTextStyle then
            icon._lastTintKey = nil
            icon.bindFont = nil
            icon:ApplyTextStyle(textStyle)
        end
        if icon and icon._entry then
            local profile = Bars.profileRef or {}
            applyAbilityTimer(icon, icon._entry, profile.showCooldownText ~= false,
                profile.showDurationSwipe ~= false, cdTextStyle, self.name)
        end
        if icon and icon.SetBorder then
            pcall(icon.SetBorder, icon, borderOn, borderColor)
        end
    end
    self:Layout()
    self:Refresh()
end

function Row:Refresh()
    local parent = Bars.profileRef or {}
    local desat = parent.desaturateUnlearned ~= false
    for i = 1, #self.icons do
        local icon = self.icons[i]
        local entry = icon and icon._entry
        if icon and entry and not icon._hiddenUnknown then
            self:RefreshIcon(icon, entry, desat)
        end
    end
end

function Row:UpdateHiddenVisibility()
    local changed = false
    for i = 1, #self.icons do
        local icon = self.icons[i]
        local entry = icon and icon._entry
        if icon and entry then
            local hideThis = hideSpellEntry(entry)
            if (icon._hiddenUnknown == true) ~= hideThis then
                icon._hiddenUnknown = hideThis
                if icon.SetShown then
                    pcall(icon.SetShown, icon, not hideThis)
                end
                changed = true
            end
        end
    end
    return changed
end

function Row:MaybeRebuildForHidden()
    local rp = getRowProfile(self.name)
    if not rp then return end
    local displayed1 = rp.displayed or {}
    local rows2      = rp.rows2 or { enabled = false, displayed = {} }
    local displayed2 = (rows2.enabled and rows2.displayed) or {}
    local sig = hiddenUnknownSignature(displayed1) .. "|" .. hiddenUnknownSignature(displayed2)
    if sig == self._hiddenSig then return end
    self._hiddenSig = sig
    if self:UpdateHiddenVisibility() then
        local visible = countVisibleIcons(self._iconsRow1) + countVisibleIcons(self._iconsRow2)
        if self.container then self.container:SetAlpha(visible > 0 and 1 or 0) end
        self:Layout()
        self:RequestRefresh()
    end
end

function Bars:ApplyAbilityOptions(spellID)
    for _, row in pairs(self.rows) do
        for _, icon in ipairs(row.icons) do
            if icon._entry.type == "spell" and icon._entry.id == spellID then
                if row:UpdateHiddenVisibility() then
                    row.container:SetAlpha(countVisibleIcons(row.icons) > 0 and 1 or 0)
                end
                row:ApplyVisualOptions()
                break
            end
        end
    end
end

local SUMMON_BORDER_R, SUMMON_BORDER_G, SUMMON_BORDER_B, SUMMON_BORDER_A = 1, 0.7, 0, 1

function Row:RefreshIcon(icon, entry, desat)
    if not (icon and entry) then return end
    if icon.bindLabel or (self.keybindVisuals and self.keybindVisuals.showKeybind) then
        ns:UpdateCooldownKeybind(icon, self.keybindVisuals, entry)
    end
    if entry.type == "spell" then
        icon._pollRangeSpell = nil
        local sid = entry.id
        if not sid then return end
        local baseSID = resolveBaseSpellID(sid)
        local activeSID = activeSpellID(baseSID or sid)
        local options = abilityOptions(entry)
        local tex = getSpellTexture(baseSID or sid, activeSID)
        if isSecret(tex) or tex then icon:SetTexture(tex) end

        local summonDur = tonumber(entry.summonDuration) or 0
        local totemDur = getTotemDurationFromMirror(sid, activeSID, baseSID)
        if totemDur then
            icon:SetCooldown(totemDur)
            icon._summonAppliedUntil = nil
            if ns.Glow then
                ns.Glow:Set(icon, "activeAura", {
                    style  = "border",
                    colorR = SUMMON_BORDER_R,
                    colorG = SUMMON_BORDER_G,
                    colorB = SUMMON_BORDER_B,
                    colorA = SUMMON_BORDER_A,
                })
            end
            icon:SetDesaturated(false)
            icon:SetVertexColor(TINT_NORMAL_R, TINT_NORMAL_G, TINT_NORMAL_B, 1)
            icon._lastTintKey = "normal"
            icon._readyNowCached = false
            applyReadyGlow(icon, sid, false)
            applyMaxStacksGlow(icon, sid, false)
            return
        end
        if summonDur > 0 and icon._summonActiveUntil then
            local now = GetTime()
            if now < icon._summonActiveUntil then
                local startTime = icon._summonActiveUntil - summonDur
                if C_DurationUtil and C_DurationUtil.CreateDuration then
                    local d = icon._summonDurObj
                    if not d then
                        d = C_DurationUtil.CreateDuration()
                        icon._summonDurObj = d
                    end
                    if d.SetTimeFromStart then
                        local okSet = pcall(d.SetTimeFromStart, d, startTime, summonDur, 1)
                        if okSet then
                            if icon._summonAppliedUntil ~= icon._summonActiveUntil then
                                icon:SetCooldown(d)
                                icon._summonAppliedUntil = icon._summonActiveUntil
                            end
                            if ns.Glow then
                                ns.Glow:Set(icon, "activeAura", {
                                    style  = "border",
                                    colorR = SUMMON_BORDER_R,
                                    colorG = SUMMON_BORDER_G,
                                    colorB = SUMMON_BORDER_B,
                                    colorA = SUMMON_BORDER_A,
                                })
                            end
                            icon:SetDesaturated(false)
                            icon:SetVertexColor(TINT_NORMAL_R, TINT_NORMAL_G, TINT_NORMAL_B, 1)
                            icon._lastTintKey = "normal"
                            icon._readyNowCached = false
                            applyReadyGlow(icon, sid, false)
                            applyMaxStacksGlow(icon, sid, false)
                            return
                        end
                    end
                end
            else
                icon._summonActiveUntil   = nil
                icon._summonAppliedUntil  = nil
                if ns.Glow then
                    ns.Glow:Clear(icon, "activeAura")
                end
                icon:ClearCooldown()
            end
        end
        local known = spellIsKnown(sid)
        if not known and desat then
            icon:SetDesaturated(true)
            icon:SetVertexColor(TINT_NORMAL_R, TINT_NORMAL_G, TINT_NORMAL_B, 1)
            icon._lastTintKey = "normal"
            icon:ClearCooldown()
            icon:SetStackTextRaw("")
            icon._readyNowCached = false
            applyReadyGlow(icon, sid, false)
            applyMaxStacksGlow(icon, sid, false)
            return
        end

        local usable, noMana = true, false
        local usableSecret = false
        if C_Spell and C_Spell.IsSpellUsable then
            local ok, u, n = pcall(C_Spell.IsSpellUsable, activeSID)
            if ok then
                if isSecret(u) or isSecret(n) then usableSecret = true end
                if isSecret(u) then u = true end
                if isSecret(n) then n = false end
                usable, noMana = u, n
            end
        end

        local inRange
        local rangeTint = not (options and options.range and options.range.enabled == false)
        if rangeTint and C_Spell and C_Spell.IsSpellInRange and UnitExists and UnitExists("target") then
            local ok, r = pcall(C_Spell.IsSpellInRange, activeSID, "target")
            if ok and not isSecret(r) then inRange = r end
        end

        icon._pollRangeSpell = rangeTint and activeSID or nil
        icon._pollOutOfRange = inRange == false

        local chargesInfo
        if C_Spell and C_Spell.GetSpellCharges then
            local ok, info = pcall(C_Spell.GetSpellCharges, activeSID)
            if ok and type(info) == "table" then chargesInfo = info end
        end
        local isChargeSpell = chargesInfo and not isSecret(chargesInfo.maxCharges)
            and type(chargesInfo.maxCharges) == "number" and chargesInfo.maxCharges > 1

        local holdKey = baseSID or sid
        local snap = _cdSnapshot[holdKey]
        if snap and snap.activeSID ~= activeSID then snap = nil end
        local cdSpellID = (snap and snap.cdSpellID) or activeSID

        local cdInfo
        if C_Spell and C_Spell.GetSpellCooldown then
            local ok, info = pcall(C_Spell.GetSpellCooldown, cdSpellID)
            if ok then cdInfo = info end
        end
        local cdActive = (cdInfo and cdInfo.isActive) and true or false

        local viewerReal, viewerSrc
        if activeSID == (baseSID or sid) then
            viewerReal, viewerSrc = viewerMirrorOnRealCD(sid, activeSID, baseSID)
        end

        local onRealCooldown
        if viewerReal ~= nil then
            onRealCooldown = viewerReal
        else
            if snap then
                onRealCooldown = snap.onReal == true
            else
                onRealCooldown = realCooldownShown(cdSpellID)
            end
            if onRealCooldown and not playerHasCastOrChannel()
               and not cdActive and not realCooldownShown(cdSpellID) then
                onRealCooldown = false
                if snap then
                    snap.onReal = false
                    vlog("poll READY clear holdKey=%s cdSrc=%s",
                         tostring(holdKey), tostring(cdSpellID))
                end
            end
        end

        local resourceGated = (not isChargeSpell)
            and (isResourceGatedNoCooldownSpell(sid)
                 or (baseSID and isResourceGatedNoCooldownSpell(baseSID)))
        if resourceGated then
            if not icon._resourceGatedLogged then
                icon._resourceGatedLogged = true
                dlog("resource-gated (no real CD) spell=%s base=%s", tostring(sid), tostring(baseSID))
            end
            onRealCooldown = false
        end

        local showGCD = (Bars.profileRef and Bars.profileRef.showGCDSwipe) ~= false
        local onGCD = snap and snap.onGCD == true and onRealCooldown ~= true

        local duration, source
        if isChargeSpell and chargesInfo.isActive and C_Spell.GetSpellChargeDuration then
            local ok, value = pcall(C_Spell.GetSpellChargeDuration, activeSID)
            if ok then duration, source = value, "bars:charge" end
        end
        if not duration then
            duration = getCooldownDuration(cdSpellID, not showGCD)
            source = onGCD and "bars:gcd" or "bars:spell"
        end
        if duration then
            icon:SetCooldown(duration)
            icon._lastArmPath = source
        else
            icon:ClearCooldown()
        end

        local auraCount = icon._playerAuraCount
        local showAuraCount = auraCount and activeSID == VOID_VOLLEY_SPELL_ID
        if auraCount then auraCount.container:SetShown(showAuraCount) end
        if showAuraCount then
            icon:SetStackTextRaw("")
        elseif isChargeSpell then
            local current = chargesInfo.currentCharges
            local okCmp, isZero = pcall(function() return current == 0 end)
            if okCmp and isZero then
                icon:SetStackTextRaw("")
            else
                icon:SetStackTextRaw(current)
            end
        else
            local displayCount = getDisplayCount(activeSID, baseSID or sid)
            if isSecret(displayCount) then
                icon:SetStackTextRaw(displayCount)
            elseif type(displayCount) == "string" and displayCount ~= "" and displayCount ~= "0" then
                icon:SetStackTextRaw(displayCount)
            elseif C_Spell and C_Spell.GetSpellCastCount
               and (activeSID ~= (baseSID or sid) or CAST_COUNT_SPELLS[activeSID] or CAST_COUNT_SPELLS[baseSID]) then
                local ok, castCount = pcall(C_Spell.GetSpellCastCount, activeSID)
                if ok and (isSecret(castCount) or (type(castCount) == "number" and castCount > 0)) then
                    icon:SetStackTextRaw(castCount)
                else
                    icon:SetStackTextRaw("")
                end
            else
                icon:SetStackTextRaw("")
            end
        end

        icon._effOnRealCD = onRealCooldown or nil
        if self.keybindVisuals and self.keybindVisuals.assisted then
            ns.UpdateAssistedIcon(icon, sid, activeSID)
        elseif icon.assistedMark then icon.assistedMark:Hide() end
        local procID = entryActiveProcID(sid)
        setIconProcGlow(icon, sid, procID ~= nil)

        local hasEmphasis = (icon._summonActiveUntil and GetTime() < icon._summonActiveUntil)
                         or (icon._procApplied == true)
        local readyVisual = onRealCooldown == false and not usableSecret and usable ~= false

        local tintKey
        if inRange == false then
            tintKey = "oor"
        elseif usableSecret then
            tintKey = icon._lastTintKey or "normal"
        elseif usable ~= false then
            tintKey = "normal"
        elseif noMana then
            tintKey = (options and options.resourceGating and options.resourceGating.enabled == false)
                and "normal" or "nomana"
        else
            tintKey = "unusable"
        end
        if tintKey ~= icon._lastTintKey then
            icon._lastTintKey = tintKey
            if tintKey == "oor" then
                local c = self.keybindVisuals and self.keybindVisuals.rangeTint
                if c then icon:SetVertexColor(unpack(c)) else icon:SetVertexColor(TINT_OOR_R, TINT_OOR_G, TINT_OOR_B, 1) end
            elseif tintKey == "nomana" then
                local c = self.keybindVisuals and self.keybindVisuals.powerTint
                if c then icon:SetVertexColor(unpack(c)) else icon:SetVertexColor(TINT_NOMANA_R, TINT_NOMANA_G, TINT_NOMANA_B, 1) end
            elseif tintKey == "unusable" then
                icon:SetVertexColor(TINT_UNUSABLE_R, TINT_UNUSABLE_G, TINT_UNUSABLE_B, 1)
            else
                icon:SetVertexColor(TINT_NORMAL_R, TINT_NORMAL_G, TINT_NORMAL_B, 1)
            end
        end

        local reconDesat = (not hasEmphasis)
                        and (not onGCD)
                        and onRealCooldown
        local shouldDesat = reconDesat
        if not hasEmphasis and not onGCD and not resourceGated and viewerSrc ~= nil then
            shouldDesat = viewerReal and true or false
        end
        icon:SetDesaturated(shouldDesat and not (self.keybindVisuals and self.keybindVisuals.desaturateCooldown == false))

        local readyNow = (known and readyVisual) and true or false
        icon._readyNowCached = readyNow

        if playerHasCastOrChannel() then
            local becameReady = readyNow and icon._wasReadyVisual == false
            local becameLit = (not shouldDesat) and icon._wasDesatVisual == true
            if becameReady or becameLit then
                local now = GetTime()
                local lastAt = _castReadyLogAt[sid]
                if not lastAt or (now - lastAt) > 3 then
                    _castReadyLogAt[sid] = now
                    local snapAge = (snap and snap.at) and (now - snap.at) or -1
                    dlog("CASTREADY(snapshot) sid=%s active=%s base=%s cdSrc=%s holdKey=%s snapReal=%s snapAge=%.2f cdActive=%s realShown=%s real=%s proc=%s emphasis=%s readyGlow=%s desatCleared=%s usable=%s viewerDesat=%s viewerSrc=%s",
                        tostring(sid), tostring(activeSID), tostring(baseSID),
                        tostring(cdSpellID), tostring(holdKey),
                        tostring(snap and snap.onReal), snapAge,
                        tostring(cdActive),
                        tostring(realCooldownShown(cdSpellID)),
                        tostring(onRealCooldown), tostring(procID),
                        tostring(hasEmphasis), tostring(becameReady),
                        tostring(becameLit), tostring(usable),
                        tostring(viewerReal), tostring(viewerSrc))
                end
            end
        end
        icon._wasReadyVisual = readyNow
        icon._wasDesatVisual = shouldDesat

        if icon._lastReadyLogged ~= readyNow then
            icon._lastReadyLogged = readyNow
            vlog("readyGlow %s spell=%s cdSrc=%s cdActive=%s real=%s viewer=%s snap=%s usable=%s casting=%s",
                readyNow and "ON" or "off", tostring(sid), tostring(cdSpellID),
                tostring(cdActive), tostring(onRealCooldown),
                tostring(viewerReal),
                tostring(snap and snap.onReal),
                tostring(usable),
                tostring(playerHasCastOrChannel()))
        end
        applyReadyGlow(icon, sid, readyNow)

        local atMaxStacks = isChargeSpell and not chargesInfo.isActive
        applyMaxStacksGlow(icon, sid, atMaxStacks)

    elseif entry.type == "item" then
        local iid = entry.id
        if entry.slot then
            local equipped = GetInventoryItemID("player", entry.slot)
            if isSecret(equipped) then return end
            if self.name == "Trinkets" then
                if equipped ~= entry.id and (equipped or not TrinketScanner.worldSettling) then iid = nil end
            else
                iid = equipped
            end
        end
        if not iid then
            icon:SetDesaturated(false)
            icon:SetTexture(nil)
            icon:ClearCooldown()
            return
        end
        local tex = getItemTexture(iid)
        if isSecret(tex) or tex then icon:SetTexture(tex) end
        icon:SetVertexColor(TINT_NORMAL_R, TINT_NORMAL_G, TINT_NORMAL_B, 1)

        if entry.consumable then
            self:RefreshConsumableIcon(icon, entry, iid)
            return
        end

        local start, duration, enable
        if entry.slot and GetInventoryItemCooldown then
            start, duration, enable = GetInventoryItemCooldown("player", entry.slot)
        elseif C_Item and C_Item.GetItemCooldown then
            local ok, s, d, e = pcall(C_Item.GetItemCooldown, iid)
            if ok then start, duration, enable = s, d, e end
        end
        if not isSecret(start) and not isSecret(duration) and (not start or not duration) and C_Container and C_Container.GetItemCooldown then
            local ok, s, d, e = pcall(C_Container.GetItemCooldown, iid)
            if ok then start, duration, enable = s, d, e end
        end

        local restricted = isSecret(start) or isSecret(duration) or isSecret(enable)
        local activeCD = restricted or (type(start) == "number" and type(duration) == "number"
            and start > 0 and duration > 0 and (enable == nil or enable == 1) and (start + duration) > GetTime())
        if not restricted then icon:SetDesaturated(false) end
        if activeCD then
            local dur = getDurationFor(icon)
            if dur and dur.SetTimeFromStart then
                local okSet = pcall(dur.SetTimeFromStart, dur, start, duration, 1)
                if okSet then
                    local allowDesat = not (self.keybindVisuals and self.keybindVisuals.desaturateCooldown == false)
                    if not restricted then icon:SetDesaturated(allowDesat and entry.slot ~= nil and duration > 1.5) end
                    icon:SetCooldown(dur)
                else
                    icon:ClearCooldown()
                end
            else
                icon:ClearCooldown()
            end
        else
            icon:ClearCooldown()
        end
    end
end

local function readConsumableCooldown(itemID)
    local start, duration
    if C_Container and C_Container.GetItemCooldown then
        local ok, s, d = pcall(C_Container.GetItemCooldown, itemID)
        if ok then start, duration = s, d end
    end
    if not (type(start) == "number" and type(duration) == "number"
            and not isSecret(start) and not isSecret(duration) and duration > 1.5)
       and C_Item and C_Item.GetItemCooldown then
        local ok, s, d = pcall(C_Item.GetItemCooldown, itemID)
        if ok then start, duration = s, d end
    end
    if type(start) == "number" and type(duration) == "number"
       and not isSecret(start) and not isSecret(duration) and duration > 1.5 then
        return start, duration
    end
    return nil
end

function Row:RefreshConsumableIcon(icon, entry, displayID)
    local now = GetTime()

    local start, duration
    if now >= _consumableResetUntil then
        start, duration = readConsumableCooldown(displayID)
        if not start and type(entry.altItemIDs) == "table" then
            for i = 1, #entry.altItemIDs do
                start, duration = readConsumableCooldown(entry.altItemIDs[i])
                if start then break end
            end
        end
    end

    if start and duration then
        local dur = getDurationFor(icon)
        if dur and dur.SetTimeFromStart then
            local okSet = pcall(dur.SetTimeFromStart, dur, start, duration, 1)
            if okSet then
                icon:SetCooldown(dur)
                icon._consumeCdEnd = start + duration
            else
                icon:ClearCooldown()
                icon._consumeCdEnd = nil
            end
        else
            icon:ClearCooldown()
            icon._consumeCdEnd = nil
        end
    elseif not (icon._consumeCdEnd and now < icon._consumeCdEnd) then
        icon:ClearCooldown()
        icon._consumeCdEnd = nil
    end

    local itemOnCD = icon._consumeCdEnd and now < icon._consumeCdEnd or false

    local total = consumableTotalCount(entry.baseItemID or displayID, entry.altItemIDs)

    local showCount = true
    local c = getConsumablesProfile()
    if c and c.showItemCount == false then showCount = false end
    local displayCount
    if showCount then
        if total > 1 then
            displayCount = total
        elseif total == 1 and entry.combatLockout then
            displayCount = total
        end
    end
    if displayCount then
        icon:SetStackTextRaw(displayCount)
    else
        icon:SetStackTextRaw("")
    end

    local lockedOut = false
    if entry.presetKey and _consumableLockout[entry.presetKey] then
        lockedOut = true
    end

    if (c and c.clickToUse) or icon.frame._actionButton then
        ns.SyncHUDAction(icon.frame, "item", c and c.clickToUse and total > 0 and displayID or nil)
    end
    local shouldDesat = (total == 0 or itemOnCD or lockedOut) and true or false
    icon:SetDesaturated(shouldDesat)
end

function Row:SnapshotCooldowns()
    if not self.icons then return end
    local now = GetTime()
    for i = 1, #self.icons do
        local icon = self.icons[i]
        local entry = icon and icon._entry
        if entry and entry.type == "spell" then
            local sid = tonumber(entry.id)
            if sid then
                local baseSID = resolveBaseSpellID(sid)
                local activeSID = activeSpellID(baseSID or sid)
                local cdSpellID, cdInfo = resolveCooldownSource(sid, activeSID, baseSID)
                local snap = snapshotFor(baseSID or sid)
                local onReal = (cdInfo and cdInfo.isActive and not cdInfo.isOnGCD) and true or false
                if snap.onReal ~= onReal or snap.cdSpellID ~= cdSpellID then
                    vlog("snapshot holdKey=%s onReal=%s cdSrc=%s active=%s",
                         tostring(baseSID or sid), tostring(onReal),
                         tostring(cdSpellID), tostring(activeSID))
                end
                snap.onReal = onReal
                snap.onGCD = cdInfo and cdInfo.isOnGCD == true
                snap.cdSpellID = cdSpellID
                snap.activeSID = activeSID
                snap.at = now
            end
        end
    end
end

function Row:RequestRefresh()
    if self._refreshScheduled then return end
    self._refreshScheduled = true
    C_Timer.After(0, function()
        self._refreshScheduled = false
        self:Refresh()
    end)
end

local ROW_EVENTS_COMMON = {
    "PLAYER_TOTEM_UPDATE",
    "SPELL_UPDATE_COOLDOWN",
    "SPELL_UPDATE_CHARGES",
    "SPELL_UPDATE_USES",
    "BAG_UPDATE_COOLDOWN",
    "PLAYER_ENTERING_WORLD",
    "PLAYER_SPECIALIZATION_CHANGED",
    "PLAYER_TARGET_CHANGED",
    "SPELL_UPDATE_USABLE",
    "SPELLS_CHANGED",
    "TRAIT_CONFIG_UPDATED",
    "PLAYER_REGEN_ENABLED",
    "PLAYER_REGEN_DISABLED",
}

function Row:Enable()
    if self._enabled then return end
    self._enabled = true

    if not self.eventFrame then
        local ef = CreateFrame("Frame", "TenUIBarsRowEventFrame_" .. self.name)
        self.eventFrame = ef
        local row = self
        ef:SetScript("OnEvent", function(_, event, ...)
            if event == "PLAYER_SPECIALIZATION_CHANGED" and (...) and (...) ~= "player" then return end
            if event == "SPELL_UPDATE_COOLDOWN" then
                row:SnapshotCooldowns()
                row:RequestRefresh()
                return
            end
            if event == "UNIT_SPELLCAST_SUCCEEDED" then
                local _unit, _castGUID, spellID = ...
                if type(spellID) == "number" and not isSecret(spellID) then
                    vlog("UNIT_SPELLCAST_SUCCEEDED spellID=%s row=%s",
                         tostring(spellID), tostring(row.name))
                    if row.icons then
                        for i = 1, #row.icons do
                            local icon = row.icons[i]
                            local entry = icon and icon._entry
                            if entry then
                                vlog("  checking icon[%d] entry.type=%s entry.id=%s entry.summonDuration=%s",
                                     i,
                                     tostring(entry.type),
                                     tostring(entry.id),
                                     tostring(entry.summonDuration))
                            end
                            if entry and entry.type == "spell" and tonumber(entry.id) == spellID then
                                local sd = tonumber(entry.summonDuration) or 0
                                if sd > 0 then
                                    dlog("  -> setting summonActiveUntil for icon[%d] dur=%d", i, sd)
                                    icon._summonActiveUntil  = GetTime() + sd
                                    icon._summonAppliedUntil = nil
                                end
                            end
                        end
                    end
                    if row.name == "Consumables" then
                        local key = CONSUMABLE_LOCKOUT_SPELLS[spellID]
                        if key and InCombatLockdown and InCombatLockdown() then
                            _consumableLockout[key] = true
                            dlog("consumable lockout SET preset=%s spell=%s", tostring(key), tostring(spellID))
                        end
                    end
                end
                row:RequestRefresh()
                return
            end
            if event == "SPELLS_CHANGED"
               or event == "TRAIT_CONFIG_UPDATED" then
                row:MaybeRebuildForHidden()
                row:RequestRefresh()
                return
            end
            if event == "PLAYER_REGEN_ENABLED" or event == "PLAYER_REGEN_DISABLED" then
                if event == "PLAYER_REGEN_ENABLED" and row.name == "Consumables" and next(_consumableLockout) then
                    wipe(_consumableLockout)
                    dlog("consumable lockout CLEARED (combat end)")
                end
                if row:UpdateHiddenVisibility() then
                    row.container:SetAlpha(countVisibleIcons(row.icons) > 0 and 1 or 0)
                    row:Layout()
                end
                if event == "PLAYER_REGEN_ENABLED" then
                    if row.name == "Trinkets" then TrinketScanner:Sync() end
                    row:ApplyVisualOptions()
                end
                row:RequestRefresh()
                return
            end
            if event == "PLAYER_SPECIALIZATION_CHANGED"
               or event == "PLAYER_ENTERING_WORLD" then
                wipe(_cdSnapshot)
                wipe(_resourceGatedCache)
                if row.name == "Consumables" then
                    local scanner = Bars.Scanner and Bars.Scanner.Consumables
                    if scanner and scanner.Sync then
                        scanner:Sync()
                    end
                end
                row:MaybeRebuildForHidden()
                row:RequestRefresh()
                return
            end
            if event == "PLAYER_EQUIPMENT_CHANGED" then
                Bars._pressIndex = nil
                local slotID = ...
                if row.name == "Trinkets" and TRINKET_SLOT_SET[slotID] then
                    local scanner = Bars.Scanner and Bars.Scanner.Trinkets
                    if scanner then
                        scanner.worldSettling = nil
                        scanner:Sync()
                    end
                end
                row:RequestRefresh()
                return
            end
            if event == "ITEM_DATA_LOAD_RESULT" then
                local itemID, success = ...
                if TrinketScanner.pendingItems[itemID] then
                    TrinketScanner.pendingItems[itemID] = nil
                    if success then TrinketScanner:Sync() end
                end
                return
            end
            if event == "SPELL_DATA_LOAD_RESULT" or event == "SPELL_TEXT_UPDATE" then
                if row.name == "Trinkets" and (TrinketScanner.worldSettling or TrinketScanner.awaitingItemData) then
                    TrinketScanner:Sync()
                end
                return
            end
            if event == "BAG_UPDATE_DELAYED" then
                if row.name == "Consumables" then
                    local scanner = Bars.Scanner and Bars.Scanner.Consumables
                    if scanner and scanner.Sync then
                        scanner:Sync()
                    end
                end
                row:RequestRefresh()
                return
            end
            if event == "ENCOUNTER_END" or event == "CHALLENGE_MODE_START" then
                if row.name == "Consumables" then
                    _consumableResetUntil = GetTime() + 3
                    if row.icons then
                        for i = 1, #row.icons do
                            local icon = row.icons[i]
                            if icon then
                                icon._consumeCdEnd = nil
                                if icon.ClearCooldown then icon:ClearCooldown() end
                                if icon.SetDesaturated then icon:SetDesaturated(false) end
                            end
                        end
                    end
                    local scanner = Bars.Scanner and Bars.Scanner.Consumables
                    if scanner and scanner.Sync then
                        scanner:Sync()
                    end
                elseif row.name == "Trinkets" then
                    if event == "CHALLENGE_MODE_START" and row.icons then
                        for i = 1, #row.icons do
                            local icon = row.icons[i]
                            if icon then
                                if icon.ClearCooldown then icon:ClearCooldown() end
                                if icon.SetDesaturated then icon:SetDesaturated(false) end
                            end
                        end
                    end
                    TrinketScanner:Sync()
                    if C_Timer and C_Timer.After then
                        C_Timer.After(0.5, function()
                            if row._enabled then row:RequestRefresh() end
                        end)
                    end
                end
                row:RequestRefresh()
                return
            end
            row:RequestRefresh()
        end)
    end
    for _, ev in ipairs(ROW_EVENTS_COMMON) do
        self.eventFrame:RegisterEvent(ev)
    end
    self.eventFrame:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
    if self.name == "Consumables" then
        self.eventFrame:RegisterEvent("BAG_UPDATE_DELAYED")
    end
    if self.name == "Trinkets" then
        self.eventFrame:RegisterEvent("ITEM_DATA_LOAD_RESULT")
        self.eventFrame:RegisterEvent("SPELL_DATA_LOAD_RESULT")
        self.eventFrame:RegisterEvent("SPELL_TEXT_UPDATE")
    end
    if self.name == "Trinkets" or self.name == "Consumables" then
        self.eventFrame:RegisterEvent("ENCOUNTER_END")
        self.eventFrame:RegisterEvent("CHALLENGE_MODE_START")
    end
    if self.eventFrame.RegisterUnitEvent then
        self.eventFrame:RegisterUnitEvent("UNIT_POWER_UPDATE", "player")
        self.eventFrame:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
    end

    local row = self
    self._resizeCB = ns:RegisterMessage("ANCHOR_RESIZED", function(_, anchorName)
        if anchorName == row.name then
            row:Layout()
            row:Refresh()
        end
    end)

    self:Rebuild()
end

function Row:Disable()
    if not self._enabled then return end
    self._enabled = false
    if self.eventFrame then
        self.eventFrame:UnregisterAllEvents()
    end
    if self._resizeCB then
        ns:UnregisterMessage("ANCHOR_RESIZED", self._resizeCB)
        self._resizeCB = nil
    end
    self:DestroyIcons()
end

function Bars:ResolveRowName(input)
    if type(input) ~= "string" then return nil end
    local key = input:lower():gsub("%s+", "")
    local alias = ROW_ALIASES[key]
    if alias then return alias end
    local id = key:match("^custombar(%d+)$") or key:match("^custom(%d+)$")
    if id and self.GetCustomBar and self:GetCustomBar(tonumber(id)) then
        return self:CustomRowKey(tonumber(id))
    end
    return nil
end

function Bars:GetRowNames()
    return ROW_NAMES
end

function Bars:GetRow(name)
    return self.rows[name]
end

function Bars:ApplyGCDSwipe(enabled)
    local value = enabled ~= false
    if self.profileRef then
        self.profileRef.showGCDSwipe = value
    end
    local drawSwipe = not (self.profileRef and self.profileRef.showDurationSwipe == false)
    for _, row in pairs(self.rows) do
        for _, icon in ipairs(row.icons or {}) do
            if icon and icon.SetDrawSwipe then
                pcall(icon.SetDrawSwipe, icon, drawSwipe)
            end
        end
    end
    for _, row in pairs(self.rows) do
        if row.Refresh then
            row:Refresh()
        end
    end
end

function Bars:ApplyDurationSwipe(enabled)
    local value = enabled ~= false
    if self.profileRef then
        self.profileRef.showDurationSwipe = value
    end
    for _, row in pairs(self.rows) do
        for _, icon in ipairs(row.icons or {}) do
            if icon and icon.SetDrawSwipe then
                pcall(icon.SetDrawSwipe, icon, value)
            end
        end
    end
end

function Bars:AddEntry(rowName, entry)
    local rp = getRowProfile(rowName)
    if not rp then return false, "profile not ready" end
    if not (entry and entry.type and entry.id) then return false, "bad entry" end
    if findEntry(rp.displayed, entry) or findEntry(rp.rows2 and rp.rows2.displayed, entry) then
        return false, "already in row"
    end
    local clean = { type = entry.type, id = entry.id, slot = entry.slot }
    local sd = tonumber(entry.summonDuration)
    if sd and sd > 0 then
        clean.summonDuration = sd
    end
    if clean.type == "spell" and not clean.summonDuration then
        local known = KNOWN_SUMMON_DURATIONS[tonumber(clean.id)]
        if known then clean.summonDuration = known end
    end
    tinsert(rp.displayed, clean)
    local row = self.rows[rowName]
    if row then
        row:Rebuild()
    end
    return true
end

function Bars:RebuildRow(rowName)
    local row = self.rows[rowName]
    if row and row.Rebuild then
        row:Rebuild()
        return true
    end
    return false
end

function Bars:RemoveEntry(rowName, entry)
    local rp = getRowProfile(rowName)
    if not rp then return false, "profile not ready" end
    local idx = findEntry(rp.displayed, entry)
    if not idx then return false, "not in row" end
    tremove(rp.displayed, idx)
    local row = self.rows[rowName]
    if row then
        row:Rebuild()
    end
    return true
end

function Bars:ClearDisplayed(rowName)
    local rp = getRowProfile(rowName)
    if not rp then return false, "profile not ready" end
    wipe(rp.displayed)
    local row = self.rows[rowName]
    if row then
        row:Rebuild()
    end
    return true
end

function Bars:GetRow2Profile(rowName)
    local rp = getRowProfile(rowName)
    if not rp then return nil end
    return rp.rows2
end

function Bars:MovePreviewEntry(rowName, entry, fromRow, toRow, toIndex)
    local profile = getRowProfile(rowName)
    if not profile or InCombatLockdown() then return false end
    if (fromRow == 2 or toRow == 2) and not profile.rows2.enabled then return false end
    local from = fromRow == 2 and profile.rows2.displayed or profile.displayed
    local to = toRow == 2 and profile.rows2.displayed or profile.displayed
    local index = findEntry(from, entry)
    if not index or (from ~= to and findEntry(to, entry)) then return false end
    local moved = tremove(from, index)
    tinsert(to, math.max(1, math.min(toIndex, #to + 1)), moved)
    self:RebuildRow(rowName)
    return true
end

function Bars:MoveEntryToRow2(rowName, entry)
    local rp = getRowProfile(rowName)
    if not rp then return false, "profile not ready" end
    local rp2 = rp.rows2
    local idx = findEntry(rp.displayed, entry)
    if idx then tremove(rp.displayed, idx) end
    if not findEntry(rp2.displayed, entry) then
        local clean = { type = entry.type, id = entry.id, slot = entry.slot }
        local sd = tonumber(entry.summonDuration)
        if sd and sd > 0 then clean.summonDuration = sd end
        if entry.hideWhileUnknown then clean.hideWhileUnknown = true end
        tinsert(rp2.displayed, clean)
    end
    local row = self.rows[rowName]
    if row then row:Rebuild() end
    return true
end

function Bars:MoveEntryToRow1(rowName, entry)
    local rp = getRowProfile(rowName)
    if not rp then return false, "profile not ready" end
    local rp2 = rp.rows2
    local idx2 = findEntry(rp2.displayed, entry)
    if idx2 then tremove(rp2.displayed, idx2) end
    if not findEntry(rp.displayed, entry) then
        local clean = { type = entry.type, id = entry.id, slot = entry.slot }
        local sd = tonumber(entry.summonDuration)
        if sd and sd > 0 then clean.summonDuration = sd end
        if entry.hideWhileUnknown then clean.hideWhileUnknown = true end
        tinsert(rp.displayed, clean)
    end
    local row = self.rows[rowName]
    if row then row:Rebuild() end
    return true
end

function Bars:RemoveEntryFromRow2(rowName, entry)
    local rp = getRowProfile(rowName)
    if not rp then return false, "profile not ready" end
    local rp2 = rp.rows2
    local idx = findEntry(rp2.displayed, entry)
    if not idx then return false, "not in row2" end
    tremove(rp2.displayed, idx)
    local row = self.rows[rowName]
    if row then row:Rebuild() end
    return true
end

function Bars:ReorderRow2(rowName, fromIndex, toIndex)
    local rp = getRowProfile(rowName)
    if not rp then return false, "profile not ready" end
    local disp = rp.rows2.displayed
    if not (fromIndex >= 1 and toIndex >= 1
            and fromIndex <= #disp and toIndex <= #disp
            and fromIndex ~= toIndex) then
        return false, "invalid indices"
    end
    local entry = tremove(disp, fromIndex)
    tinsert(disp, toIndex, entry)
    local row = self.rows[rowName]
    if row then row:Rebuild() end
    return true
end

local CUSTOM_PREFIX = "CustomBar"

local function getCustomBarDefs()
    local p = getBarsProfile()
    if not p then return nil end
    if type(p.customBars) ~= "table" then p.customBars = {} end
    if type(p.customBarsNextID) ~= "number" or p.customBarsNextID < 1 then
        local maxID = 0
        for i = 1, #p.customBars do
            local d = p.customBars[i]
            local id = (type(d) == "table") and tonumber(d.id) or nil
            if id and id > maxID then maxID = id end
        end
        p.customBarsNextID = maxID + 1
    end
    return p.customBars
end

function Bars:IsCustomRowKey(key)
    return type(key) == "string" and key:sub(1, #CUSTOM_PREFIX) == CUSTOM_PREFIX
end

function Bars:CustomRowKey(id)
    return CUSTOM_PREFIX .. tostring(tonumber(id) or 0)
end

function Bars:GetCustomBars()
    local out = {}
    local defs = getCustomBarDefs()
    if not defs then return out end
    for i = 1, #defs do
        local d = defs[i]
        if type(d) == "table" and tonumber(d.id) then
            out[#out + 1] = d
        end
    end
    return out
end

function Bars:GetCustomBar(id)
    id = tonumber(id)
    local defs = getCustomBarDefs()
    if not (id and defs) then return nil end
    for i = 1, #defs do
        local d = defs[i]
        if type(d) == "table" and tonumber(d.id) == id then
            return d, i
        end
    end
    return nil
end

local function ensureCustomRow(def, index)
    local key = Bars:CustomRowKey(def.id)
    ns:RegisterAnchor({
        name         = key,
        label        = def.name or key,
        defaultPoint = "CENTER",
        defaultX     = 0,
        defaultY     = -220 - (((index or 1) - 1) % 8) * 46,
        width        = 320,
        height       = 36,
    })
    if ns.Anchors and ns.Anchors.SetLabel then
        ns.Anchors:SetLabel(key, def.name or key)
    end
    getRowProfile(key)
    local row = Bars.rows[key]
    if not row then
        row = Row:New(key)
        if row then
            Bars.rows[key] = row
        end
    end
    if row and Bars._enabled and not row._enabled then
        row:Enable()
    end
    return row
end

function Bars:SyncCustomRows()
    if not self.profileRef then return end
    local defs = self:GetCustomBars()
    local want = {}
    for i = 1, #defs do
        want[self:CustomRowKey(defs[i].id)] = true
        ensureCustomRow(defs[i], i)
    end
    for key, row in pairs(self.rows) do
        if self:IsCustomRowKey(key) and not want[key] then
            if row and row.Disable then pcall(row.Disable, row) end
            self.rows[key] = nil
            if ns.UnregisterAnchor then
                pcall(ns.UnregisterAnchor, ns, key)
            end
        end
    end
    if ns.EditMode and ns.EditMode.Refresh then
        pcall(ns.EditMode.Refresh, ns.EditMode)
    end
end

function Bars:CreateCustomBar(name)
    if InCombatLockdown and InCombatLockdown() then
        return nil, "cannot create bars in combat"
    end
    local p = getBarsProfile()
    local defs = getCustomBarDefs()
    if not (p and defs) then return nil, "profile not ready" end
    local id = p.customBarsNextID
    p.customBarsNextID = id + 1
    local def = {
        id   = id,
        name = (type(name) == "string" and name ~= "") and name or ("Custom " .. tostring(id)),
    }
    defs[#defs + 1] = def
    self:SyncCustomRows()
    dlog("CreateCustomBar: id=%d name=%s", id, def.name)
    ns:Fire("CUSTOM_BARS_CHANGED", "create", id)
    return def
end

function Bars:DeleteCustomBar(id)
    if InCombatLockdown and InCombatLockdown() then
        return false, "cannot delete bars in combat"
    end
    local def, idx = self:GetCustomBar(id)
    if not def then return false, "unknown custom bar" end
    local defs = getCustomBarDefs()
    tremove(defs, idx)
    local key = self:CustomRowKey(def.id)
    local p = getBarsProfile()
    if p and type(p.scopes) == "table" then
        for _, scope in pairs(p.scopes) do
            if type(scope) == "table" and type(scope.rows) == "table" then
                scope.rows[key] = nil
            end
        end
    end
    if ns.savedVarsReady and ns.GetProfile then
        local ok, prof = pcall(ns.GetProfile, ns)
        if ok and type(prof) == "table" then
            local visuals = prof.modules and prof.modules.Layout
                            and prof.modules.Layout.visuals
            if type(visuals) == "table" then visuals[key] = nil end
            if type(prof.anchors) == "table" then prof.anchors[key] = nil end
            if type(prof.specScopes) == "table" then
                for _, scope in pairs(prof.specScopes) do
                    if type(scope) == "table" then
                        if type(scope.anchors) == "table" then scope.anchors[key] = nil end
                        if type(scope.layoutVisuals) == "table" then scope.layoutVisuals[key] = nil end
                    end
                end
            end
        end
    end
    self:SyncCustomRows()
    dlog("DeleteCustomBar: id=%s key=%s", tostring(id), key)
    ns:Fire("CUSTOM_BARS_CHANGED", "delete", id)
    return true
end

function Bars:RenameCustomBar(id, newName)
    if type(newName) ~= "string" or newName == "" then
        return false, "empty name"
    end
    local def = self:GetCustomBar(id)
    if not def then return false, "unknown custom bar" end
    def.name = newName
    if ns.Anchors and ns.Anchors.SetLabel then
        ns.Anchors:SetLabel(self:CustomRowKey(def.id), newName)
    end
    dlog("RenameCustomBar: id=%s -> %s", tostring(id), newName)
    ns:Fire("CUSTOM_BARS_CHANGED", "rename", id)
    return true
end

function Bars:_TickAll()
    -- Events carry normal cooldown, charge and usability updates. Retain a
    -- slower reconciliation for viewer state that can settle after its event.
    local now = GetTime()
    local reconcile = now >= (self._nextReconcile or 0)
    if reconcile then self._nextReconcile = now + 1 end
    local target = UnitExists("target")
    local desat = self.profileRef.desaturateUnlearned ~= false
    for _, row in pairs(self.rows) do
        if row._enabled and #row.icons > 0 then
            if reconcile then
                row:RequestRefresh()
            elseif not row._refreshScheduled then
                for _, icon in ipairs(row.icons) do
                    local refresh = icon._summonActiveUntil or icon._consumeCdEnd
                    if not refresh and target and icon._pollRangeSpell and not icon._hiddenUnknown then
                        local ok, value = pcall(C_Spell.IsSpellInRange, icon._pollRangeSpell, "target")
                        refresh = ok and not isSecret(value) and (value == false) ~= icon._pollOutOfRange
                    end
                    if refresh and not icon._hiddenUnknown then row:RefreshIcon(icon, icon._entry, desat) end
                end
            end
        end
    end
end

function Bars:_SeedScope()
    local scopeKey = self._currentScopeKey
    if not scopeKey or scopeKey:sub(-4) == "_NIL" or InCombatLockdown() then return false end
    local rows = getRowsForScope(scopeKey)
    local scope = self.profileRef.scopes[scopeKey]
    if not scope.seedFromCDM then return false end

    for name in pairs(CDM_CATEGORIES) do
        if #rows[name].displayed > 0 or #(rows[name].rows2 and rows[name].rows2.displayed or {}) > 0 then
            scope.seedFromCDM = nil
            return false
        end
    end
    local layout, ready = ns:ReadCooldownLayout()
    if ready == false then return false end

    local class = scopeKey:match("^(.+)_")
    local keys = self:GetScopes()
    local any = false
    for name in pairs(CDM_CATEGORIES) do
        local entries = {}
        local seen = {}
        for _, key in ipairs(keys) do
            if key ~= scopeKey and key:match("^(.+)_") == class then
                local source = self.profileRef.scopes[key].rows
                source = source and source[name] and source[name].displayed
                for _, entry in ipairs(source or {}) do
                    if entry.type == "spell" and not seen[entry.id] and spellIsKnown(entry.id) then
                        local copy = {}
                        ns._deepCopyMissing(copy, entry)
                        entries[#entries + 1] = copy
                        seen[entry.id] = true
                    end
                end
                if #entries > 0 then break end
            end
        end
        if #entries == 0 then entries = scanCDMRow(name, true, layout) end
        rows[name].displayed = dedupForRow(name, entries)
        any = any or #rows[name].displayed > 0
    end
    if any then scope.seedFromCDM = nil end
    return any
end

function Bars:_ResyncScope()
    if not self._enabled then return end
    local newKey = self:GetCurrentScopeKey()
    if newKey == self._currentScopeKey then return end
    local oldKey = self._currentScopeKey
    self._currentScopeKey = newKey
    getRowsForScope(newKey)
    self:_SeedScope()
    dlog("scope changed: %s -> %s", tostring(oldKey), tostring(newKey))
    TrinketScanner:Sync()
    if ConsumablesScanner and ConsumablesScanner.Sync then
        ConsumablesScanner:Sync()
    end
    for _, r in pairs(self.rows) do
        if r and r.Rebuild then
            r:Rebuild()
        end
    end
end

local function flashPressedIcon(icon)
    local flash = icon.pressFlash
    if not flash then
        local overlay = CreateFrame("Frame", nil, icon.frame)
        overlay:SetFrameLevel(icon.frame.cooldown:GetFrameLevel() + 15)
        overlay:SetAllPoints(icon.frame)
        flash = overlay:CreateTexture(nil, "OVERLAY")
        flash:SetAllPoints(icon.frame.icon)
        flash:SetColorTexture(1, 1, 1, 0.4)
        local group = flash:CreateAnimationGroup()
        local fade = group:CreateAnimation("Alpha")
        fade:SetFromAlpha(1)
        fade:SetToAlpha(0)
        fade:SetDuration(0.15)
        group:SetScript("OnFinished", function() flash:Hide() end)
        flash.animation = group
        icon.pressFlash = flash
    end
    flash.animation:Stop()
    flash:Show()
    flash.animation:Play()
end

-- Follow the active action page so the flash also follows forms and spell replacements.
local function mirrorButtonPress(button)
    if not (Bars._enabled and Bars.profileRef.flashOnPress and button) then return end
    local spell, item = ns.ResolveActionSlot(button.action)
    if not (spell or item) then return end
    if not Bars._pressIndex then
        local index = { spell = {}, item = {} }
        local function add(group, key, icon)
            if not key then return end
            group[key] = group[key] or {}
            group[key][icon] = true
        end
        for _, row in pairs(Bars.rows) do
            for _, icon in ipairs(row.icons) do
                local entry = icon._entry
                if entry and entry.type == "spell" then
                    local base = resolveBaseSpellID(entry.id) or entry.id
                    add(index.spell, base, icon)
                    add(index.spell, entry.id, icon)
                    add(index.spell, activeSpellID(base), icon)
                elseif entry and entry.type == "item" then
                    add(index.item, entry.slot and GetInventoryItemID("player", entry.slot) or entry.id, icon)
                    for _, alt in ipairs(entry.altItemIDs or {}) do add(index.item, alt, icon) end
                end
            end
        end
        Bars._pressIndex = index
    end
    local index = Bars._pressIndex
    local matches = item and index.item[item] or spell and (index.spell[spell] or index.spell[resolveBaseSpellID(spell)])
    for icon in pairs(matches or {}) do
        if icon.frame and icon.frame:IsVisible() then flashPressedIcon(icon) end
    end
end

local function installPressHooks()
    if Bars._pressHooks or not (C_ActionBar and C_ActionBar.GetSpell) then return end
    Bars._pressHooks = true
    if ActionButtonDown then
        hooksecurefunc("ActionButtonDown", function(id)
            if Bars._enabled and Bars.profileRef.flashOnPress then mirrorButtonPress(GetActionButtonForID(id)) end
        end)
    end
    if MultiActionButtonDown then
        hooksecurefunc("MultiActionButtonDown", function(bar, id)
            if Bars._enabled and Bars.profileRef.flashOnPress then mirrorButtonPress(_G[bar .. "Button" .. id]) end
        end)
    end
end

function Bars:OnEnable(_, profile)
    if self._enabled then return end
    self.profileRef = profile
    self._enabled = true

    installPressHooks()
    migrateLegacyRows()

    backfillSummonDurations()

    if not self.profileRef._migratedDefaultAlign then
        if self.profileRef.iconAnchor == "LEFT" then
            self.profileRef.iconAnchor = "CENTER"
            dlog("migrated iconAnchor: LEFT -> CENTER (one-time default-flip)")
        end
        self.profileRef._migratedDefaultAlign = true
    end

    self._currentScopeKey = self:GetCurrentScopeKey()

    for _, name in ipairs(ROW_NAMES) do
        getRowProfile(name)
    end
    self:_SeedScope()

    for _, name in ipairs(ROW_NAMES) do
        local r = Row:New(name)
        if r then
            self.rows[name] = r
            r:Enable()
        end
    end

    self:SyncCustomRows()

    if self.rows["Trinkets"] and TrinketScanner and TrinketScanner.Sync then
        TrinketScanner:Settle()
        TrinketScanner:Sync()
    end

    if self.rows["Consumables"] and ConsumablesScanner and ConsumablesScanner.Sync then
        ConsumablesScanner:Sync()
        if C_Timer and C_Timer.After then
            C_Timer.After(1.0, function()
                if Bars._enabled and ConsumablesScanner and ConsumablesScanner.Sync then
                    ConsumablesScanner:Sync()
                end
            end)
        end
    end

    if not self._scopeEventFrame then
        self._scopeEventFrame = CreateFrame("Frame", "TenUIBarsScopeFrame")
    end
    do
        local ef = self._scopeEventFrame
        local mod = self
        ef:SetScript("OnEvent", function(_, event, ...)
            if event == "PLAYER_SPECIALIZATION_CHANGED" and (...) and (...) ~= "player" then return end
            if event == "PLAYER_ENTERING_WORLD" then TrinketScanner:Settle() end
            mod:_ResyncScope()
            if event == "PLAYER_ENTERING_WORLD" then TrinketScanner:Sync() end
        end)
        ef:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED")
        ef:RegisterEvent("PLAYER_ENTERING_WORLD")
    end

    if not self._procEventFrame then
        self._procEventFrame = CreateFrame("Frame", "TenUIBarsProcFrame")
    end
    do
        local ef = self._procEventFrame
        local mod = self
        ef:SetScript("OnEvent", function(_, event, ...)
            if event == "PLAYER_SPECIALIZATION_CHANGED" and (...) and (...) ~= "player" then return end
            local spellID = ...
            if event == "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW" then
                if type(spellID) == "number" and not isSecret(spellID) then
                    mod._activeProcs[spellID] = true
                    dlog("proc SHOW spellID=%s", tostring(spellID))
                    dispatchProcGlow(spellID, true)
                end
            elseif event == "SPELL_ACTIVATION_OVERLAY_GLOW_HIDE" then
                if type(spellID) == "number" and not isSecret(spellID) then
                    mod._activeProcs[spellID] = nil
                    dlog("proc HIDE spellID=%s", tostring(spellID))
                    dispatchProcGlow(spellID, false)
                end
            end
        end)
        ef:RegisterEvent("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW")
        ef:RegisterEvent("SPELL_ACTIVATION_OVERLAY_GLOW_HIDE")
    end

    if not self._mirrorEventFrame then
        self._mirrorEventFrame = CreateFrame("Frame", "TenUIBarsViewerMirrorFrame")
    end
    do
        local ef = self._mirrorEventFrame
        ef:UnregisterAllEvents()
        ef:SetScript("OnEvent", function(_, event, baseID, overrideID)
            if event == "PLAYER_SPECIALIZATION_CHANGED" and baseID and baseID ~= "player" then return end
            _mirrorMapDirty = true
            self._pressIndex = nil
            if event == "COOLDOWN_VIEWER_SPELL_OVERRIDE_UPDATED" then
                if not isSecret(baseID) and type(baseID) == "number" then
                    if not isSecret(overrideID) then
                        _spellOverrides[baseID] = type(overrideID) == "number" and overrideID > 0 and overrideID or false
                    else
                        _spellOverrides[baseID] = nil
                    end
                    _cdSnapshot[baseID] = nil
                end
            elseif event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_SPECIALIZATION_CHANGED" then
                wipe(_spellOverrides)
            end
            if event == "COOLDOWN_VIEWER_SPELL_OVERRIDE_UPDATED" or event == "SPELL_UPDATE_ICON"
                or event == "ADDON_RESTRICTION_STATE_CHANGED" then
                for _, row in pairs(self.rows) do
                    for _, icon in ipairs(row.icons) do
                        if icon._debuffTimer then syncAbilityDebuff(icon, icon._entry, icon._debuffTimer) end
                    end
                end
                for _, row in pairs(self.rows) do row:RequestRefresh() end
            end
            if event == "COOLDOWN_VIEWER_DATA_LOADED" or event == "PLAYER_REGEN_ENABLED" or event == "SPELLS_CHANGED" then
                if self:_SeedScope() then
                    for _, row in pairs(self.rows) do row:Rebuild() end
                end
            end
        end)
        ef:RegisterEvent("PLAYER_ENTERING_WORLD")
        ef:RegisterEvent("PLAYER_REGEN_DISABLED")
        ef:RegisterEvent("PLAYER_REGEN_ENABLED")
        ef:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED")
        ef:RegisterEvent("SPELLS_CHANGED")
        ef:RegisterEvent("SPELL_UPDATE_ICON")
        ef:RegisterEvent("ADDON_RESTRICTION_STATE_CHANGED")
        ef:RegisterEvent("COOLDOWN_VIEWER_SPELL_OVERRIDE_UPDATED")
        pcall(ef.RegisterEvent, ef, "COOLDOWN_VIEWER_DATA_LOADED")
    end

    if not self._layoutCallbacks and EventRegistry and EventRegistry.RegisterCallback then
        local function seedFromLayout()
            C_Timer.After(0, function()
                if self._enabled and self:_SeedScope() then
                    for _, row in pairs(self.rows) do row:Rebuild() end
                end
            end)
        end
        self._layoutCallbacks = true
        EventRegistry:RegisterCallback("CooldownViewerSettings.OnShow", seedFromLayout, self)
        EventRegistry:RegisterCallback("CooldownViewerSettings.OnDataChanged", seedFromLayout, self)
    end
    if not self._pollTicker and C_Timer and C_Timer.NewTicker then
        local mod = self
        self._pollTicker = C_Timer.NewTicker(POLL_INTERVAL_SEC, function()
            mod:_TickAll()
        end)
    end

    dlog("enabled scope=%s with %d rows", tostring(self._currentScopeKey), (function()
        local n = 0
        for _ in pairs(self.rows) do n = n + 1 end
        return n
    end)())
end

function Bars:OnDisable()
    if not self._enabled then return end
    self._enabled = false
    if self._pollTicker and self._pollTicker.Cancel then
        self._pollTicker:Cancel()
        self._pollTicker = nil
    end
    if self._scopeEventFrame then
        self._scopeEventFrame:UnregisterAllEvents()
        self._scopeEventFrame:SetScript("OnEvent", nil)
    end
    if self._procEventFrame then
        self._procEventFrame:UnregisterAllEvents()
        self._procEventFrame:SetScript("OnEvent", nil)
    end
    if self._mirrorEventFrame then
        self._mirrorEventFrame:UnregisterAllEvents()
        self._mirrorEventFrame:SetScript("OnEvent", nil)
    end
    wipe(_mirrorMap)
    wipe(_spellOverrides)
    _mirrorMapDirty = true
    wipe(self._activeProcs)
    wipe(_cdSnapshot)
    wipe(_castReadyLogAt)
    wipe(_consumableLockout)
    _consumableResetUntil = 0
    for _, r in pairs(self.rows) do
        if r and r.Disable then r:Disable() end
    end
end

ns:RegisterModule("Bars", {
    defaults = DEFAULTS,
    OnEnable = function(mod, profile) Bars:OnEnable(mod, profile) end,
    OnDisable = function(mod) Bars:OnDisable() end,
})

ns:RegisterMessage("PROFILE_CHANGED", function()
    if not Bars._enabled then return end
    local ok, prof = pcall(ns.GetProfile, ns)
    if not ok or type(prof) ~= "table" then return end
    prof.modules = prof.modules or {}
    prof.modules.Bars = prof.modules.Bars or {}
    if ns._deepCopyMissing then
        ns._deepCopyMissing(prof.modules.Bars, DEFAULTS)
    end
    Bars.profileRef = prof.modules.Bars
    Bars._currentScopeKey = Bars:GetCurrentScopeKey()
    getRowsForScope(Bars._currentScopeKey)
    wipe(_cdSnapshot)
    migrateLegacyRows()
    Bars:_SeedScope()
    Bars:SyncCustomRows()
    if TrinketScanner then TrinketScanner:Sync() end
    if ConsumablesScanner and ConsumablesScanner.Sync then
        pcall(ConsumablesScanner.Sync, ConsumablesScanner)
    end
    for _, r in pairs(Bars.rows) do
        if r and r.Rebuild then pcall(r.Rebuild, r) end
    end
    dlog("PROFILE_CHANGED: profileRef re-pointed, %d custom bars synced",
         #Bars:GetCustomBars())
end)
