local addonName, ns = ...

local CreateFrame   = CreateFrame
local C_SpellBook   = C_SpellBook
local C_Spell       = C_Spell
local C_Item        = C_Item
local GetTime       = GetTime
local InCombatLockdown = InCombatLockdown
local type          = type
local pairs         = pairs
local ipairs        = ipairs
local tostring      = tostring
local tonumber      = tonumber
local pcall         = pcall
local tinsert       = table.insert
local tremove       = table.remove
local wipe          = wipe

local Scanner = {}
ns.Scanner = Scanner

local _dirty = {}

local _cache = {}
-- spellID -> spellbook section from the last spellbook scan
local _spellCategory = {}

-- Active racial abilities, every race and class variant; the spellbook keeps them on its General line.
local RACIAL_SPELLS = {}
for _, id in ipairs({
    7744, 20549, 20572, 33697, 33702, 202719, 50613, 25046, 69179, 80483, 155145, 129597, 232633, 28730,
    20594, 26297, 28880, 59543, 59545, 121093, 59544, 370626, 59547, 59548, 59542, 416250, 58984, 59752,
    265221, 20589, 255654, 68992, 69070, 107079, 274738, 255647, 256948, 287712, 291944, 312411, 312924,
    260364, 357214, 368970, 436344, 1237885, 20577, 68996, 69046, 312370,
}) do RACIAL_SPELLS[id] = true end

local ERROR_RING_MAX = 100
local _errorRing     = {}
local _errorHead     = 0

local _perf = {
    scanCount       = 0,
    lastScanAt      = 0,
    lastScanDurationMs = 0,
    cacheHits       = 0,
    cacheMisses     = 0,
}

local _lastSummary = "No scan run yet."

local _deferredScans = {}

local function pushRing(msg)
    _errorHead = _errorHead + 1
    _errorRing[_errorHead] = date("%H:%M:%S") .. " " .. tostring(msg)
    if #_errorRing > ERROR_RING_MAX then
        tremove(_errorRing, 1)
        _errorHead = _errorHead - 1
    end
end

local function pushError(msg)
    pushRing(msg)
    if ns.Debug and ns.Debug.Error then
        ns.Debug:Error("[Scanner] " .. tostring(msg))
    end
end

local function pushInfo(msg)
    pushRing(msg)
    if ns.Debug and ns.Debug.Verbose then
        ns.Debug:Verbose("scanner", "[Scanner] " .. tostring(msg))
    end
end

local function markDirty(container)
    _dirty[container] = true
end

local function markAllDirty()
    for _, name in ipairs({ "EssentialCooldowns", "UtilityCooldowns", "DefensiveCooldowns", "Trinkets", "Custom" }) do
        _dirty[name] = true
    end
end

local function getSpellName(spellID)
    if not spellID then return nil end
    if C_Spell and C_Spell.GetSpellName then
        local ok, n = pcall(C_Spell.GetSpellName, spellID)
        if ok and n then return n end
    end
    return nil
end

local function getSpellIcon(spellID)
    if not spellID then return nil end
    if C_Spell and C_Spell.GetSpellTexture then
        local ok, t = pcall(C_Spell.GetSpellTexture, spellID)
        if ok then return t end
    end
    return nil
end

local learnedSlots = {}
local function isSpellKnown(spellID)
    if not spellID then return false end
    if learnedSlots[spellID] then return true end
    if C_SpellBook and C_SpellBook.IsSpellKnown
       and Enum and Enum.SpellBookSpellBank then
        local ok, k = pcall(C_SpellBook.IsSpellKnown, spellID,
                            Enum.SpellBookSpellBank.Player)
        if ok and not issecretvalue(k) and k then return true end
    end
    if C_Spell and C_Spell.IsSpellKnown then
        local ok, k = pcall(C_Spell.IsSpellKnown, spellID)
        if ok and not issecretvalue(k) and k then return true end
    end
    if C_SpellBook and C_SpellBook.FindSpellBookSlotForSpell then
        local slot, bank = C_SpellBook.FindSpellBookSlotForSpell(spellID, true, true, false, false)
        return slot ~= nil and bank == Enum.SpellBookSpellBank.Player
    end
    return false
end

Scanner.IsCandidateKnown = isSpellKnown

local function isPassiveSpell(spellID)
    if not spellID then return false end
    if C_Spell and C_Spell.IsSpellPassive then
        local ok, passive = pcall(C_Spell.IsSpellPassive, spellID)
        if ok and passive == true then return true end
    end
    return false
end

function Scanner:ScanCDM()
    if InCombatLockdown() then
        _deferredScans.cdm = true
        pushInfo("ScanCDM deferred (in combat)")
        return false, "in combat"
    end
    local t0 = GetTime()
    _perf.scanCount = _perf.scanCount + 1
    _perf.lastScanAt = t0

    local bars = ns.Bars
    if not (bars and bars.Scanner and bars.Scanner.CDM) then
        pushError("ScanCDM: Bars.Scanner.CDM not loaded")
        return false, "CDM scanner not loaded"
    end

    local ok, total = bars.Scanner.CDM:ScanAll()
    local elapsed = math.floor((GetTime() - t0) * 1000 + 0.5)
    _perf.lastScanDurationMs = elapsed

    local containers = { "EssentialCooldowns", "UtilityCooldowns", "DefensiveCooldowns" }
    for _, container in ipairs(containers) do
        markDirty(container)
        local rows = ns.Bars and ns.Bars.GetCurrentRows and ns.Bars:GetCurrentRows() or {}
        local row  = rows[container]
        if row and row.candidates then
            local i = 1
            while i <= #row.candidates do
                local entry = row.candidates[i]
                if not entry.source then
                    entry.source = "cdm"
                end
                if entry.type == "spell" and isPassiveSpell(entry.id) then
                    table.remove(row.candidates, i)
                else
                    i = i + 1
                end
            end
        end
        ns:Fire("SCANNER_CANDIDATES_UPDATED", container)
    end

    _lastSummary = ("CDM scan: ok=%s total=%s  (%dms)"):format(
        tostring(ok), tostring(total), elapsed)
    pushInfo("ScanCDM complete: " .. _lastSummary)
    return ok, total
end

local function skillLineCategory(tabIdx, tabInfo)
    local lines = Enum.SpellBookSkillLineIndex
    if tabIdx == lines.Class then return "class" end
    if tabIdx == lines.MainSpec or (tabInfo.specID or 0) > 0 then return "spec" end
    return "general"
end

function Scanner:ScanSpellBook(silent)
    if InCombatLockdown() then
        _deferredScans.spellbook = true
        pushInfo("ScanSpellBook deferred (in combat)")
        return false, "in combat"
    end
    local t0 = GetTime()
    _perf.scanCount = _perf.scanCount + 1

    if not C_SpellBook then
        pushError("ScanSpellBook: C_SpellBook not available")
        return false, "C_SpellBook unavailable"
    end

    local results = {}
    local count   = 0
    wipe(_spellCategory)
    wipe(learnedSlots)

    local numTabs = C_SpellBook.GetNumSpellBookSkillLines and C_SpellBook.GetNumSpellBookSkillLines() or 0
    for tabIdx = 1, numTabs do
        local tabInfo = C_SpellBook.GetSpellBookSkillLineInfo and C_SpellBook.GetSpellBookSkillLineInfo(tabIdx)
        if tabInfo then
            if not tabInfo.offSpecID or tabInfo.offSpecID == 0 then
                -- Skill line 1 is General, the class line has no specID, the active spec line has one.
                local category = skillLineCategory(tabIdx, tabInfo)
                local offset    = tabInfo.itemIndexOffset or 0
                local numSpells = tabInfo.numSpellBookItems or 0
                for slotIdx = offset + 1, offset + numSpells do
                    local ok, slotType, baseID, overrideID = pcall(C_SpellBook.GetSpellBookItemType, slotIdx, Enum.SpellBookSpellBank.Player)
                    local spellID = overrideID or baseID
                    local learned = slotType == Enum.SpellBookItemType.Spell
                    if ok and spellID and (learned or slotType == Enum.SpellBookItemType.FutureSpell) then
                        local passive = false
                        if C_SpellBook.IsSpellBookItemPassive then
                            local okP, p = pcall(C_SpellBook.IsSpellBookItemPassive, slotIdx, Enum.SpellBookSpellBank.Player)
                            if okP and p then passive = true end
                        end
                        if not passive then
                            passive = isPassiveSpell(spellID)
                        end
                        if not passive then
                            local spellCategory = (RACIAL_SPELLS[spellID] or RACIAL_SPELLS[baseID]) and "racial" or category
                            if learned then
                                learnedSlots[spellID] = true
                                if baseID then learnedSlots[baseID] = true end
                            end
                            local known = learned
                            local name  = getSpellName(spellID)
                            local icon  = getSpellIcon(spellID)
                            results[#results + 1] = {
                                type    = "spell",
                                id      = spellID,
                                source  = "spellbook",
                                name    = name,
                                icon    = icon,
                                isKnown = known,
                                category = spellCategory,
                            }
                            _spellCategory[spellID] = spellCategory
                            if baseID then _spellCategory[baseID] = spellCategory end
                            count = count + 1
                        end
                    end
                end
            end
        end
    end

    _dirty["__spellbook"] = nil
    _cache["__spellbook"] = results

    local elapsed = math.floor((GetTime() - t0) * 1000 + 0.5)
    _perf.lastScanDurationMs = elapsed
    _lastSummary = ("SpellBook scan: %d spells  (%dms)"):format(count, elapsed)
    pushInfo("ScanSpellBook complete: " .. _lastSummary)
    if not silent then ns:Fire("SCANNER_CANDIDATES_UPDATED", "__spellbook") end
    return true, count
end

function Scanner:ScanTrinkets()
    if InCombatLockdown() then
        _deferredScans.trinkets = true
        pushInfo("ScanTrinkets deferred (in combat)")
        return false, "in combat"
    end
    local t0 = GetTime()
    _perf.scanCount = _perf.scanCount + 1

    local bars = ns.Bars
    if not (bars and bars.Scanner and bars.Scanner.Trinkets) then
        pushError("ScanTrinkets: Bars.Scanner.Trinkets not loaded")
        return false, "Trinkets scanner not loaded"
    end

    local ok, info = bars.Scanner.Trinkets:Sync()
    markDirty("Trinkets")

    local rows = ns.Bars and ns.Bars.GetCurrentRows and ns.Bars:GetCurrentRows() or {}
    local trow = rows["Trinkets"]
    if trow and trow.candidates then
        for _, entry in ipairs(trow.candidates) do
            if not entry.source then
                entry.source = "trinket"
            end
        end
    end

    local elapsed = math.floor((GetTime() - t0) * 1000 + 0.5)
    _perf.lastScanDurationMs = elapsed
    _lastSummary = ("Trinkets scan: ok=%s  (%dms)"):format(tostring(ok), elapsed)
    pushInfo("ScanTrinkets complete: " .. _lastSummary)
    ns:Fire("SCANNER_CANDIDATES_UPDATED", "Trinkets")
    return ok, info
end

-- Spellbook section of a spell from the last scan: "spec", "class", "general", "racial" or nil.
function Scanner:GetSpellCategory(spellID)
    if (_dirty.__spellbook or not _cache.__spellbook) and not InCombatLockdown() then self:ScanSpellBook(true) end
    if not spellID then return end
    if RACIAL_SPELLS[spellID] then return "racial" end
    local category = _spellCategory[spellID]
    if category then return category end
    local base = C_Spell.GetBaseSpell and C_Spell.GetBaseSpell(spellID)
    if not issecretvalue(base) and base then
        category = RACIAL_SPELLS[base] and "racial" or _spellCategory[base]
    end
    if not category and C_SpellBook.FindSpellBookSlotForSpell and not InCombatLockdown() then
        local slot, bank = C_SpellBook.FindSpellBookSlotForSpell(spellID, true, true, true, false)
        if slot and bank == Enum.SpellBookSpellBank.Player then
            local item = C_SpellBook.GetSpellBookItemInfo(slot, bank)
            local index = item and item.skillLineIndex
            local line = index and C_SpellBook.GetSpellBookSkillLineInfo(index)
            if line then category = skillLineCategory(index, line) end
        end
    end
    _spellCategory[spellID] = category
    return category
end

function Scanner:GetCandidates(container, filter)
    if not container then return {} end
    filter = filter or {}

    local merged = {}
    local seen   = {}

    local function addEntry(entry, defaultSource)
        if not entry then return end
        if filter.sourceTag and (entry.source or defaultSource) ~= filter.sourceTag then return end
        local key = ns.Bars.EntryKey(entry)
        if key and not seen[key] then
            seen[key] = true
            merged[#merged + 1] = entry
        end
    end

    if container ~= "__spellbook" and container ~= "__trinkets" then
        if ns.Bars and ns.Bars.GetCurrentRows then
            local rows = ns.Bars:GetCurrentRows() or {}
            local row  = rows[container]
            if row and row.candidates then
                for _, entry in ipairs(row.candidates) do
                    addEntry(entry, container == "Trinkets" and "trinket" or "cdm")
                end
                _perf.cacheHits = _perf.cacheHits + 1
            else
                _perf.cacheMisses = _perf.cacheMisses + 1
            end
        end
    end

    if not filter.sourceTag or filter.sourceTag == "spellbook" then
        if (_dirty.__spellbook or not _cache.__spellbook) and not InCombatLockdown() then self:ScanSpellBook(true) end
        local sb = _cache["__spellbook"] or {}
        for _, entry in ipairs(sb) do
            addEntry(entry)
        end
    end

    if container == "Trinkets" or filter.sourceTag == "trinket" or not filter.sourceTag then
        if container ~= "Trinkets" and (filter.sourceTag == "trinket" or not filter.sourceTag) then
            if ns.Bars and ns.Bars.GetCurrentRows then
                local rows = ns.Bars:GetCurrentRows() or {}
                local trow = rows["Trinkets"]
                if trow and trow.candidates then
                    for _, entry in ipairs(trow.candidates) do
                        addEntry(entry, "trinket")
                    end
                end
            end
        end
    end

    local custom = _cache["__custom"] or {}
    for _, entry in ipairs(custom) do
        addEntry(entry)
    end

    local displayedSet = {}
    if filter.hideDisplayed and ns.Bars and ns.Bars.GetCurrentRows then
        local function addDisplayed(entries)
            if type(entries) ~= "table" then return end
            for _, entry in ipairs(entries) do
                local key = ns.Bars.EntryKey(entry)
                if key then displayedSet[key] = true end
            end
        end
        local rows = ns.Bars:GetCurrentRows() or {}
        for _, row in pairs(rows) do
            if type(row) == "table" then
                addDisplayed(row.displayed)
                if type(row.rows2) == "table" then addDisplayed(row.rows2.displayed) end
            end
        end
    end

    local out = {}
    for _, entry in ipairs(merged) do
        if entry.type == "spell" and isPassiveSpell(entry.id) then
        else
            local known = not filter.knownOnly or entry.type == "item" or isSpellKnown(entry.id)
            if filter.knownOnly and not known then
            else
                local name = entry.name
                if not name and entry.type == "item" and C_Item and C_Item.GetItemNameByID then
                    local ok, itemName = pcall(C_Item.GetItemNameByID, entry.id)
                    if ok then name = itemName end
                elseif not name and entry.type == "spell" then
                    name = getSpellName(entry.id)
                end
                local searchOk = true
                if filter.search and filter.search ~= "" then
                    local lo = filter.search:lower()
                    searchOk = (name or ""):lower():find(lo, 1, true) ~= nil
                        or tostring(entry.id):find(lo, 1, true) ~= nil
                end
                if searchOk then
                    local key = ns.Bars.EntryKey(entry)
                    if filter.hideDisplayed and displayedSet[key] then
                    else
                        out[#out + 1] = entry
                    end
                end
            end
        end
    end

    return out
end

function Scanner:ValidateSpellID(id)
    id = tonumber(id)
    if not id or id <= 0 then
        return { valid = false, known = false, name = nil, icon = nil, reason = "invalid ID" }
    end
    local name = getSpellName(id)
    local icon = getSpellIcon(id)
    if not name then
        return { valid = false, known = false, name = nil, icon = nil, reason = "spell not found in client data" }
    end
    local known = isSpellKnown(id)
    return { valid = true, known = known, name = name, icon = icon, reason = nil }
end

function Scanner:RebuildCandidateCache()
    if InCombatLockdown() then
        pushInfo("RebuildCandidateCache deferred (in combat)")
        return false
    end
    for container in pairs(_dirty) do
        _dirty[container] = nil
    end
    return true
end

function Scanner:AddToBar(container, candidate)
    if not (ns.Bars and ns.Bars.AddEntry) then
        return false, "Bars module not loaded"
    end
    local entry
    if type(candidate) == "table" then
        entry = { type = candidate.type, id = tonumber(candidate.id), slot = tonumber(candidate.slot) }
    else
        entry = { type = "spell", id = tonumber(candidate) }
    end
    if not entry.id or entry.id <= 0 or (entry.type ~= "spell" and entry.type ~= "item") then
        return false, "invalid candidate"
    end
    return ns.Bars:AddEntry(container, entry)
end

function Scanner:RemoveFromBar(container, spellID)
    if not (ns.Bars and ns.Bars.RemoveEntry) then
        return false, "Bars module not loaded"
    end
    local entry = { type = "spell", id = tonumber(spellID) }
    return ns.Bars:RemoveEntry(container, entry)
end

function Scanner:ReorderBar(container, fromIndex, toIndex)
    if not ns.savedVarsReady then return false, "not ready" end
    if not (ns.Bars and ns.Bars.GetCurrentRows) then
        return false, "Bars module not loaded"
    end
    local rows = ns.Bars:GetCurrentRows() or {}
    local row  = rows[container]
    if not (row and row.displayed) then
        return false, "no displayed list"
    end
    local list = row.displayed
    local n = #list
    if fromIndex < 1 or fromIndex > n or toIndex < 1 or toIndex > n then
        return false, "index out of range"
    end
    local item = tremove(list, fromIndex)
    tinsert(list, toIndex, item)
    if ns.Bars and ns.Bars.rows and ns.Bars.rows[container] then
        local row_obj = ns.Bars.rows[container]
        if type(row_obj.Rebuild) == "function" then
            pcall(row_obj.Rebuild, row_obj)
        end
    end
    return true
end

function Scanner:GetLastScanSummary()
    local lines = { _lastSummary }
    lines[#lines + 1] = ("scans=%d  lastMs=%d  hits=%d  misses=%d"):format(
        _perf.scanCount, _perf.lastScanDurationMs, _perf.cacheHits, _perf.cacheMisses)
    if #_errorRing > 0 then
        local last = _errorRing[#_errorRing]
        lines[#lines + 1] = "last log: " .. tostring(last)
    end
    return table.concat(lines, "\n")
end

function Scanner:GetErrors()
    local out = {}
    for i = 1, #_errorRing do out[i] = _errorRing[i] end
    return out
end

ns:RegisterEvent("PLAYER_REGEN_ENABLED", function()
    local deferred = {}
    for k in pairs(_deferredScans) do deferred[#deferred + 1] = k end
    wipe(_deferredScans)

    for i = 1, #deferred do
        local which = deferred[i]
        if which == "cdm" then
            Scanner:ScanCDM()
        elseif which == "spellbook" then
            Scanner:ScanSpellBook()
        elseif which == "trinkets" then
            Scanner:ScanTrinkets()
        end
    end
end)

local _specScanScheduled = false
local function scheduleSpecRescan()
    markAllDirty()
    markDirty("__spellbook")
    if InCombatLockdown() then
        _deferredScans.cdm = true
        pushInfo("spec/CDM change while in combat -- deferred CDM rescan")
        return
    end
    if _specScanScheduled then return end
    _specScanScheduled = true
    C_Timer.After(0, function()
        _specScanScheduled = false
        if InCombatLockdown() then
            _deferredScans.cdm = true
            return
        end
        Scanner:ScanCDM()
    end)
end

ns:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED", function(_, unit)
    if not unit or unit == "player" then scheduleSpecRescan() end
end)
pcall(ns.RegisterEvent, ns, "COOLDOWN_VIEWER_DATA_LOADED", scheduleSpecRescan)
pcall(ns.RegisterEvent, ns, "TRAIT_CONFIG_UPDATED", scheduleSpecRescan)

local function refreshAllRowDisplays()
    if not (ns.Bars and ns.Bars.rows) then return end
    for _, row in pairs(ns.Bars.rows) do
        if row and type(row.RequestRefresh) == "function" then
            pcall(row.RequestRefresh, row)
        end
    end
end

ns:RegisterEvent("SPELLS_CHANGED", function()
    markDirty("__spellbook")
    refreshAllRowDisplays()
    if ns.Options and ns.Options._isOpen and ns.Options:GetCurrentPage() == "cdmbars" then
        ns:Fire("SCANNER_CANDIDATES_UPDATED", "__spellbook")
    end
end)

local TRINKET_SLOT_SET = { [13] = true, [14] = true }

local _trinketScanScheduled = false
local function scheduleTrinketRescan()
    markDirty("Trinkets")
    if _trinketScanScheduled then return end
    _trinketScanScheduled = true
    C_Timer.After(0, function()
        _trinketScanScheduled = false
        Scanner:ScanTrinkets()
    end)
end

ns:RegisterEvent("PLAYER_EQUIPMENT_CHANGED", function(_, slotID)
    if TRINKET_SLOT_SET[slotID] then
        scheduleTrinketRescan()
    end
end)

ns:RegisterEvent("BAG_UPDATE_DELAYED", function()
    markDirty("Trinkets")
end)
