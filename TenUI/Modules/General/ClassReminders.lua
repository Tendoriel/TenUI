local addonName, ns = ...

local CreateFrame           = CreateFrame
local UIParent              = UIParent
local UnitClass             = UnitClass
local UnitExists            = UnitExists
local UnitIsDead            = UnitIsDead
local UnitIsHumanPlayer     = UnitIsHumanPlayer or UnitIsPlayer
local UnitGUID              = UnitGUID
local IsMounted             = IsMounted
local IsResting             = IsResting
local IsInInstance          = IsInInstance
local IsInGroup             = IsInGroup
local IsInRaid              = IsInRaid
local GetNumGroupMembers    = GetNumGroupMembers
local GetSpecialization     = GetSpecialization
local GetSpecializationInfo = GetSpecializationInfo
local InCombatLockdown      = InCombatLockdown
local IsPlayerSpell         = IsPlayerSpell
local UnitClassBase         = UnitClassBase
local GetTime               = GetTime
local issecretvalue         = issecretvalue
local pcall                 = pcall
local type                  = type
local tonumber              = tonumber
local strsplit              = strsplit
local select                = select

local EARTH_SHIELD       = 974
local EARTH_SHIELD_SELF  = { 974, 383648 }
local LIGHTNING_SHIELD   = 192106
local WATER_SHIELD       = 52127

local HOLY_PALADIN_SPEC  = 65
local BEACON_OF_LIGHT    = 53563
local BEACON_OF_FAITH    = 156910
local BEACON_OF_VIRTUE   = 200025

local SHADOW_SPEC        = 258
local SHADOWFORM         = 232698
local SHADOWFORM_AURAS   = { 232698, 15473, 194249 }
local SHADOWFORM_FORMS   = { [232698] = true, [15473] = true, [194249] = true, [185916] = true }
local BALANCE_SPEC       = 102
local MOONKIN_FORM       = 24858
local MOONKIN_FORMS      = { [MOONKIN_FORM] = true }

local DEMONOLOGY_SPEC    = 266
local SUMMON_FELGUARD    = 30146
local GRIM_SAC_BUFF      = 196099
local WARLOCK_SUMMONS    = { 688, 697, 366222, 691, 30146 }
local FELGUARD_NPC_IDS   = { [17252] = true, [58965] = true }

local MARKSMANSHIP_SPEC  = 254
local HUNTER_PET_TALENT  = 1223323
local UNHOLY_SPEC        = 252
local DK_RAISE_DEAD_ICON = 1100170
local FROST_MAGE_SPEC    = 64
local WATER_ELEMENTAL    = 31687

local LETHAL_POISONS     = { 315584, 8679, 2823, 381664 }
local NONLETHAL_POISONS  = { 3408, 381637, 5761 }

local RAID_BUFFS = {
    { class = "WARRIOR", label = "Battle Shout",   iconSpell = 6673,
      fallback = 132333, buffIDs = { 6673 } },
    { class = "MAGE",    label = "Arcane Intellect", iconSpell = 1459,
      fallback = 135932, buffIDs = { 1459, 432778 } },
    { class = "PRIEST",  label = "Fortitude",      iconSpell = 21562,
      fallback = 135987, buffIDs = { 21562 } },
    { class = "DRUID",   label = "Mark of the Wild", iconSpell = 1126,
      fallback = 136078, buffIDs = { 1126, 432661 } },
    { class = "EVOKER",  label = "Bronze Blessing", iconSpell = 364342,
      fallback = 5198685, buffIDs = {
          381732, 381741, 381746, 381748, 381749, 381750, 381751,
          381752, 381753, 381754, 381756, 381757, 381758 } },
    { class = "SHAMAN",  label = "Skyfury",        iconSpell = 462854,
      fallback = 135990, buffIDs = { 462854, 204330 } },
}

local FALLBACK_SHIELD    = 136024
local FALLBACK_BEACON    = 1030094
local FALLBACK_PET       = 132599
local FALLBACK_SHADOW    = 136200
local FALLBACK_POISON    = 132273
local FALLBACK_PASSIVE   = 132311

local MAX_SLOTS = 8

local DEFAULTS = {
    enabled          = false,
    shamanShields    = true,
    paladinBeacons   = true,
    pets             = true,
    petPassive       = true,
    shadowform       = true,
    moonkinForm      = true,
    roguePoisons     = true,
    raidBuffs        = true,
    instanceOnly     = false,
    showInRaid       = true,
    hideInRested     = true,
    hideWhileMounted = true,
    showActive       = false,
    glow             = true,
    iconSize         = 36,
    fontSize         = 11,
    point            = "CENTER",
    x                = 0,
    y                = -220,
}

for _, buff in ipairs(RAID_BUFFS) do
    buff.option = "raidBuff" .. buff.iconSpell
    DEFAULTS[buff.option] = true
end

local ClassReminders = {
    raidBuffs        = RAID_BUFFS,
    profileRef   = nil,
    frame        = nil,
    _testUntil   = 0,
    _handlers    = nil,
    _unitFrame   = nil,
    _updateQueued = false,
    _rosterQueued = false,
    _rosterClasses = {},
}
ns.ClassReminders = ClassReminders

local function dlog(fmt, ...)
    if ns.Debug and ns.Debug.Verbose then
        ns.Debug:Verbose("classreminders", "[ClassReminders] " .. tostring(fmt), ...)
    end
end

local function getOpts()
    local parent = ClassReminders.profileRef
    if type(parent) ~= "table" then return nil end
    parent.classReminders = parent.classReminders or {}
    return parent.classReminders
end

local function playerClass()
    local _, token = UnitClass("player")
    return token
end

local function currentSpecID()
    local idx = GetSpecialization and GetSpecialization()
    if not idx then return nil end
    local ok, specID = pcall(GetSpecializationInfo, idx)
    if ok and type(specID) == "number" then return specID end
    return nil
end

local function spellKnown(spellID)
    if IsPlayerSpell then
        local ok, known = pcall(IsPlayerSpell, spellID)
        if ok and known == true then return true end
        if ok then return false end
    end
    if C_SpellBook and C_SpellBook.IsSpellKnown then
        local ok, known = pcall(C_SpellBook.IsSpellKnown, spellID)
        if ok and known == true then return true end
    end
    return false
end

local function spellIcon(spellID, fallback)
    if C_Spell and C_Spell.GetSpellTexture then
        local ok, tex = pcall(C_Spell.GetSpellTexture, spellID)
        if ok and ((issecretvalue and issecretvalue(tex)) or tex ~= nil) then
            return tex
        end
    end
    return fallback
end

local function auraMayBeSecret(spellID)
    local check = C_Secrets and C_Secrets.ShouldSpellAuraBeSecret
    if not check then
        check = C_Secrets and C_Secrets.ShouldAurasBeSecret
        spellID = nil
    end
    if not check then return false end
    local ok, result
    if spellID then ok, result = pcall(check, spellID) else ok, result = pcall(check) end
    return not ok or (issecretvalue and issecretvalue(result)) or result == true
end

local function playerAuraPresent(spellID)
    if not C_UnitAuras then return nil end
    local ok, aura
    if C_UnitAuras.GetPlayerAuraBySpellID then
        ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, spellID)
    end
    if not ok and C_UnitAuras.GetUnitAuraBySpellID then
        ok, aura = pcall(C_UnitAuras.GetUnitAuraBySpellID, "player", spellID)
    end
    if not ok and C_UnitAuras.GetAuraDataBySpellID then
        ok, aura = pcall(C_UnitAuras.GetAuraDataBySpellID, "player", spellID, "HELPFUL")
    end
    if not ok or (issecretvalue and issecretvalue(aura)) then return nil end
    if aura ~= nil then return true end
    if not auraMayBeSecret(spellID) then return false end
end

local function anyPlayerAuraPresent(list)
    local unknown = false
    for i = 1, #list do
        local present = playerAuraPresent(list[i])
        if present then return true end
        if present == nil then unknown = true end
    end
    if not unknown then return false end
end

local function formState(forms)
    local known
    if GetNumShapeshiftForms and GetShapeshiftFormInfo then
        for i = 1, GetNumShapeshiftForms() do
            local _, active, _, spellID = GetShapeshiftFormInfo(i)
            if not (issecretvalue and (issecretvalue(active) or issecretvalue(spellID)))
                and type(active) == "boolean" and forms[spellID] then
                if active then return true end
                known = true
            end
        end
    end
    if known then return false end
end

local function shadowformMissing()
    if formState(SHADOWFORM_FORMS) then return false end
    if C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret() then
        return nil
    end
    local active = anyPlayerAuraPresent(SHADOWFORM_AURAS)
    if active ~= nil then return not active end
end

local function unitAuraPresent(unit, spellID)
    if not C_UnitAuras then return nil end
    if C_UnitAuras.GetUnitAuras then
        local ok, auras = pcall(C_UnitAuras.GetUnitAuras, unit, "HELPFUL|PLAYER")
        if ok and not (issecretvalue and issecretvalue(auras)) and type(auras) == "table" then
            local unknown = false
            for _, aura in ipairs(auras) do
                if issecretvalue and (issecretvalue(aura) or issecretvalue(aura.spellId)) then
                    unknown = true
                elseif aura.spellId == spellID then
                    return true
                end
            end
            if not unknown then return false end
        end
    end
    if C_UnitAuras.GetUnitAuraBySpellID then
        local ok, aura = pcall(C_UnitAuras.GetUnitAuraBySpellID, unit, spellID)
        if ok and not (issecretvalue and issecretvalue(aura)) then
            if aura == nil then
                if not auraMayBeSecret(spellID) then return false end
                return nil
            end
            local own = aura.isFromPlayerOrPlayerPet
            if not (issecretvalue and issecretvalue(own)) and type(own) == "boolean" then
                return own
            end
            local source = aura.sourceUnit
            if not (issecretvalue and issecretvalue(source)) and source then
                if source == "player" then return true end
                if UnitIsUnit then
                    local matched, same = pcall(UnitIsUnit, source, "player")
                    if matched and not (issecretvalue and issecretvalue(same)) then return same end
                end
            end
        end
    end
end

local function groupHasAura(spellID)
    if auraMayBeSecret(spellID) then
        local overlay = C_SpellActivationOverlay and C_SpellActivationOverlay.IsSpellOverlayed
        if overlay then
            local ok, missing = pcall(overlay, spellID)
            if ok and not (issecretvalue and issecretvalue(missing)) and type(missing) == "boolean" then
                return not missing
            end
        end
        return nil
    end
    local own = unitAuraPresent("player", spellID)
    if own then return true end
    local unknown = own == nil
    local raid = IsInRaid()
    local prefix = raid and "raid" or "party"
    local count = raid and (GetNumGroupMembers() or 0) or (IsInGroup() and 4 or 0)
    for i = 1, count do
        local unit = prefix .. i
        if UnitExists(unit) then
            local active = unitAuraPresent(unit, spellID)
            if active then return true end
            unknown = unknown or active == nil
        end
    end
    if not unknown then return false end
end

local function rebuildRoster()
    local classes = {}
    local function add(unit)
        if not UnitExists(unit) then return end
        if unit ~= "player" then
            local ok, human = pcall(UnitIsHumanPlayer, unit)
            if not ok or (issecretvalue and issecretvalue(human)) or human ~= true then return end
        end
        local ok, token = pcall(UnitClassBase, unit)
        if ok and type(token) == "string"
            and not (issecretvalue and issecretvalue(token)) then
            classes[token] = true
        end
    end
    add("player")
    if IsInRaid() then
        local n = GetNumGroupMembers() or 0
        for i = 1, n do add("raid" .. i) end
    elseif IsInGroup() then
        for i = 1, 4 do add("party" .. i) end
    end
    ClassReminders._rosterClasses = classes
end

local function petAlive()
    return UnitExists("pet") and not UnitIsDead("pet")
end

local function petOnPassive()
    if not UnitExists("pet") then return false end
    local getters = {}
    if C_PetBar and C_PetBar.GetPetActionInfo then
        getters[#getters + 1] = C_PetBar.GetPetActionInfo
    end
    if C_ActionBar and C_ActionBar.GetPetActionInfo then
        getters[#getters + 1] = C_ActionBar.GetPetActionInfo
    end
    if GetPetActionInfo then
        getters[#getters + 1] = GetPetActionInfo
    end
    local slots = NUM_PET_ACTION_SLOTS or 10
    for g = 1, #getters do
        local getInfo = getters[g]
        for i = 1, slots do
            local ok, name, _, _, isActive = pcall(getInfo, i)
            if ok then
                if type(name) == "table" then
                    local t = name
                    name = t.name
                    isActive = t.isActive
                end
                if name ~= nil
                    and not (issecretvalue and issecretvalue(name))
                    and type(name) == "string"
                    and (name == "PET_MODE_PASSIVE" or name == "PET_ACTION_MODE_PASSIVE") then
                    if isActive ~= nil
                        and not (issecretvalue and issecretvalue(isActive))
                        and isActive == true then
                        return true
                    end
                    return false
                end
            end
        end
    end
    return false
end

local function petIsFelguard()
    if not UnitExists("pet") then return nil end
    local ok, guid = pcall(UnitGUID, "pet")
    if not ok or (issecretvalue and issecretvalue(guid)) then return nil end
    if type(guid) ~= "string" then return nil end
    local npcID = select(6, strsplit("-", guid))
    npcID = tonumber(npcID)
    if not npcID then return nil end
    return FELGUARD_NPC_IDS[npcID] == true
end

-- A brief, labelled fallback for personal maintenance buffs. A snapshot
-- cannot establish the current state of another player's group buff.
local personalStates = {}
local scheduleUpdate
local function rememberedPersonalState(key, active, icon, preview)
    if preview then return false, icon, "" end
    if active ~= nil then
        local state = personalStates[key] or {}
        state.active, state.icon = active, icon
        state.observed = GetTime()
        personalStates[key] = state
        return active, icon, ""
    end
    local state = personalStates[key]
    if not state then return nil end
    if C_ChallengeMode and C_ChallengeMode.IsChallengeModeActive() then
        local minutes = math.floor((GetTime() - state.observed) / 60)
        return state.active, state.icon, minutes > 0 and (" (seen " .. minutes .. "m ago)") or " (last seen)"
    end
    local remaining = state.observed + 30 - GetTime()
    if remaining <= 0 then
        personalStates[key] = nil
        return nil
    end
    if not state.pending then
        state.pending = true
        C_Timer.After(remaining, function()
            state.pending = false
            if personalStates[key] == state and ClassReminders._handlers then scheduleUpdate() end
        end)
    end
    return state.active, state.icon, " (last seen)"
end

local readyCheckUntil = 0
local flaskAuras = {1239355,1235113,1235114,1235115,1235116,432473,432021,431971,431972,431973,431974,1235057,1235108,1235110,1235111}
local runeAuras = {1295329,1234969,1242347,453250,393438,1264426,347901}
local flasks = {245926,245927,245931,245930,245933,245932,245929,245928,241320,241321,241324,241325,241322,241323,241326,241327}
local runes = {259085,224572}
local oils = {243734,243733,222510,222509,222508}

local function ownedItem(items)
    for _, id in ipairs(items) do
        if C_Item.GetItemCount(id) > 0 then return id end
    end
end

local function foodBuff()
    local ok, auras = pcall(C_UnitAuras.GetUnitAuras, "player", "HELPFUL")
    if not ok or issecretvalue(auras) or type(auras) ~= "table" then return end
    local wellFed = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(19705)
    local unknown = false
    for _, aura in ipairs(auras) do
        if issecretvalue(aura) then unknown = true
        elseif not issecretvalue(aura.icon) and aura.icon == 136000 then return true
        elseif not issecretvalue(aura.name) and wellFed and type(aura.name) == "string" and aura.name:find(wellFed, 1, true) then return true
        elseif issecretvalue(aura.icon) or issecretvalue(aura.name) then unknown = true end
    end
    if not unknown then return false end
end

local function evaluate(o, preview)
    local out = {}
    local activeEntries = {}
    local class = playerClass()
    local function push(key, icon, label, active, spell, item)
        local entries = active and o.showActive and activeEntries or (not active and out)
        if entries and #entries < MAX_SLOTS then
            entries[#entries + 1] = { key = key, icon = icon, label = label, active = active, spell = spell, item = item }
        end
    end
    local function pushAura(key, icon, label, active, spell, item)
        if active ~= nil then push(key, icon, label, active, spell, item) end
    end

    if o.readyCheck and not preview and readyCheckUntil > GetTime() then
        pushAura("flask", 463282, "Flask", anyPlayerAuraPresent(flaskAuras), nil, ownedItem(flasks))
        pushAura("food", 136000, "Well Fed", foodBuff())
        pushAura("rune", 463284, "Augment Rune", anyPlayerAuraPresent(runeAuras), nil, ownedItem(runes))
        if GetInventoryItemID("player", 16) then
            local read = C_PaperDollInfo and C_PaperDollInfo.GetTemporaryEnchantmentInfo
            local ok, enchant = pcall(read, INVSLOT_MAINHAND or 16)
            if ok and not issecretvalue(enchant) then
                local enchanted = enchant ~= nil
                push("oil", 609892, "Weapon enchant", enchanted, nil, ownedItem(oils))
            end
        end
        for slot = 1, 18 do
            local remaining, max = GetInventoryItemDurability(slot)
            if remaining and max and max > 0 and remaining / max < 0.2 then
                push("repair", 136241, "Repair")
                break
            end
        end
    end

    if class == "SHAMAN" and o.shamanShields then
        local knowsAny = spellKnown(EARTH_SHIELD) or spellKnown(LIGHTNING_SHIELD)
            or spellKnown(WATER_SHIELD)
        if knowsAny then
            local earth = not preview and anyPlayerAuraPresent(EARTH_SHIELD_SELF)
            local lightning = not preview and playerAuraPresent(LIGHTNING_SHIELD)
            local water = not preview and playerAuraPresent(WATER_SHIELD)
            local activeShield = earth and EARTH_SHIELD or lightning and LIGHTNING_SHIELD or water and WATER_SHIELD
            local active
            if activeShield then active = true
            elseif earth == false and lightning == false and water == false then active = false end
            local lastSeen
            active, activeShield, lastSeen = rememberedPersonalState("shield", active, activeShield, preview)
            if active then
                push("shamanShields", spellIcon(activeShield, FALLBACK_SHIELD), "Shield" .. lastSeen, true)
            elseif active == false then
                local spec = GetSpecialization and GetSpecialization()
                local iconSpell
                if spec == 3 and spellKnown(EARTH_SHIELD) then
                    iconSpell = EARTH_SHIELD
                elseif spec == 2 and spellKnown(LIGHTNING_SHIELD) then
                    iconSpell = LIGHTNING_SHIELD
                elseif spellKnown(LIGHTNING_SHIELD) then
                    iconSpell = LIGHTNING_SHIELD
                elseif spellKnown(EARTH_SHIELD) then
                    iconSpell = EARTH_SHIELD
                else
                    iconSpell = WATER_SHIELD
                end
                push("shamanShields", spellIcon(iconSpell, FALLBACK_SHIELD), "Shield" .. lastSeen, false, iconSpell)
            end
        end
    end

    if class == "PALADIN" and o.paladinBeacons
        and currentSpecID() == HOLY_PALADIN_SPEC
        and not spellKnown(BEACON_OF_VIRTUE) then
        if spellKnown(BEACON_OF_LIGHT) then
            local active = not preview and groupHasAura(BEACON_OF_LIGHT)
            pushAura("paladinBeacons", spellIcon(BEACON_OF_LIGHT, FALLBACK_BEACON), "Beacon", active)
        end
        if spellKnown(BEACON_OF_FAITH) then
            local active = not preview and groupHasAura(BEACON_OF_FAITH)
            pushAura("paladinBeacons", spellIcon(BEACON_OF_FAITH, FALLBACK_BEACON), "Faith", active)
        end
    end

    if o.pets then
        local petExpected = false
        local missingIcon, missingLabel
        if class == "HUNTER" then
            if currentSpecID() == MARKSMANSHIP_SPEC then
                petExpected = spellKnown(HUNTER_PET_TALENT)
            else
                petExpected = true
            end
            missingIcon, missingLabel = FALLBACK_PET, "Pet"
        elseif class == "WARLOCK" then
            local knowsSummon = false
            for i = 1, #WARLOCK_SUMMONS do
                if spellKnown(WARLOCK_SUMMONS[i]) then knowsSummon = true break end
            end
            petExpected = knowsSummon and (preview or petAlive() or playerAuraPresent(GRIM_SAC_BUFF) == false)
            missingIcon, missingLabel = spellIcon(688, FALLBACK_PET), "Pet"
        elseif class == "DEATHKNIGHT" then
            petExpected = currentSpecID() == UNHOLY_SPEC
            missingIcon, missingLabel = DK_RAISE_DEAD_ICON, "Ghoul"
        elseif class == "MAGE" then
            petExpected = currentSpecID() == FROST_MAGE_SPEC
                and spellKnown(WATER_ELEMENTAL)
            missingIcon = spellIcon(WATER_ELEMENTAL, FALLBACK_PET)
            missingLabel = "Elemental"
        end

        if petExpected then
            push("pets", missingIcon, missingLabel, not preview and petAlive(), ({HUNTER=883, WARLOCK=688, DEATHKNIGHT=46585, MAGE=WATER_ELEMENTAL})[class])
        end

        if class == "WARLOCK" and currentSpecID() == DEMONOLOGY_SPEC
            and (preview or petAlive()) and spellKnown(SUMMON_FELGUARD) then
            if preview or petIsFelguard() == false then
                push("pets", spellIcon(SUMMON_FELGUARD, FALLBACK_PET), "Felguard!", false, SUMMON_FELGUARD)
            end
        end

        if o.petPassive and (preview and petExpected or not preview and petAlive() and petOnPassive()) then
            push("petPassive", FALLBACK_PASSIVE, "Passive!")
        end
    end

    if class == "PRIEST" and o.shadowform
        and currentSpecID() == SHADOW_SPEC
        and spellKnown(SHADOWFORM) then
        local missing = preview or shadowformMissing()
        if missing ~= nil then
            push("shadowform", spellIcon(SHADOWFORM, FALLBACK_SHADOW), "Shadowform", not missing, SHADOWFORM)
        end
    end

    if class == "DRUID" and o.moonkinForm and currentSpecID() == BALANCE_SPEC then
        local active = not preview and formState(MOONKIN_FORMS)
        pushAura("moonkinForm", spellIcon(MOONKIN_FORM, 136036), "Moonkin Form", active, MOONKIN_FORM)
    end

    if class == "ROGUE" and o.roguePoisons then
        local knowsLethal, knowsNonLethal = false, false
        for i = 1, #LETHAL_POISONS do
            if spellKnown(LETHAL_POISONS[i]) then knowsLethal = LETHAL_POISONS[i] break end
        end
        for i = 1, #NONLETHAL_POISONS do
            if spellKnown(NONLETHAL_POISONS[i]) then knowsNonLethal = NONLETHAL_POISONS[i] break end
        end
        if knowsLethal then
            local active, _, suffix = rememberedPersonalState("lethal",
                not preview and anyPlayerAuraPresent(LETHAL_POISONS), nil, preview)
            if active ~= nil then push("roguePoisons", spellIcon(knowsLethal, FALLBACK_POISON), "Lethal" .. suffix, active, knowsLethal) end
        end
        if knowsNonLethal then
            local active, _, suffix = rememberedPersonalState("nonlethal",
                not preview and anyPlayerAuraPresent(NONLETHAL_POISONS), nil, preview)
            if active ~= nil then push("roguePoisons", spellIcon(knowsNonLethal, FALLBACK_POISON), "Non-lethal" .. suffix, active, knowsNonLethal) end
        end
    end

    if o.raidBuffs and (preview or IsInGroup()) then
        local roster = ClassReminders._rosterClasses or {}
        for i = 1, #RAID_BUFFS do
            local def = RAID_BUFFS[i]
            if o[def.option] ~= false and (roster[def.class] or (preview and def.class == class and spellKnown(def.iconSpell))) then
                pushAura(def.option, spellIcon(def.iconSpell, def.fallback), def.label,
                    not preview and anyPlayerAuraPresent(def.buffIDs), def.class == class and def.iconSpell or nil)
            end
        end
    end

    for i = 1, math.min(#activeEntries, MAX_SLOTS - #out) do out[#out + 1] = activeEntries[i] end
    return out
end

local function resolveFont()
    if ns.Controls and ns.Controls.ResolveFontPath then
        local p = ns.Controls.ResolveFontPath("default")
        if p then return p end
    end
    local W = ns.Widgets
    if W and W.resolveMedia then
        return W.resolveMedia("font", "default", W.DEFAULT_FONT)
    end
    return [[Fonts\FRIZQT__.TTF]]
end

local function buildSlot(f)
    local slot = CreateFrame("Frame", nil, f)
    slot:EnableMouse(false)

    local tex = slot:CreateTexture(nil, "ARTWORK")
    tex:SetAllPoints(slot)
    tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    slot.icon = tex

    local glow = slot:CreateTexture(nil, "OVERLAY")
    glow:SetTexture([[Interface\Buttons\UI-ActionButton-Border]])
    glow:SetBlendMode("ADD")
    glow:SetPoint("CENTER", slot, "CENTER", 0, 0)
    glow:SetVertexColor(1, 0.85, 0.1, 0.8)
    glow:Hide()
    slot.glow = glow

    local ag = glow:CreateAnimationGroup()
    ag:SetLooping("BOUNCE")
    local a = ag:CreateAnimation("Alpha")
    a:SetFromAlpha(0.25)
    a:SetToAlpha(0.9)
    a:SetDuration(0.7)
    slot.glowAnim = ag

    local label = slot:CreateFontString(nil, "OVERLAY")
    label:SetPoint("TOP", slot, "BOTTOM", 0, -2)
    label:SetJustifyH("CENTER")
    label:SetWordWrap(false)
    slot.label = label
    local check = slot:CreateTexture(nil, "OVERLAY", nil, 4)
    check:SetTexture([[Interface\Buttons\UI-CheckBox-Check]])
    check:SetSize(18, 18)
    check:SetPoint("BOTTOMRIGHT", slot, "BOTTOMRIGHT", 2, -2)
    slot.check = check

    slot:Hide()
    return slot
end

local function buildFrame()
    if ClassReminders.frame then return ClassReminders.frame end

    local f = CreateFrame("Frame", "TenUIClassRemindersFrame", UIParent)
    f:SetSize(40, 52)
    f:SetFrameStrata("HIGH")
    f:EnableMouse(false)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f._locked = true
    f:Hide()

    f.slots = {}
    for i = 1, MAX_SLOTS do
        f.slots[i] = buildSlot(f)
    end

    ns.QoLDrag.Attach(f, getOpts, function(o)
        dlog("position saved -> %.0f, %.0f", o.x or 0, o.y or 0)
    end)

    ClassReminders.frame = f
    return f
end

local function renderSlots(f, entries, o, iconsOnly)
    local n = #entries
    if n == 0 then
        f:Hide()
        return
    end

    local size    = o.iconSize or DEFAULTS.iconSize
    local fontSz  = o.fontSize or DEFAULTS.fontSize
    local spacing = 6
    local labelH  = iconsOnly and 0 or fontSz + 4
    local fontPath = resolveFont()
    local x = 0
    for i = 1, MAX_SLOTS do
        local slot = f.slots[i]
        local e = entries[i]
        slot.entry = e
        if e then
            ns.Pixel.SetFont(slot.label, fontPath, fontSz, "GLOBAL")
            slot.label:SetText(e.label or "")
            slot.label:SetShown(not iconsOnly)
            local width = iconsOnly and size or math.max(size, slot.label:GetStringWidth())
            slot:SetSize(size, size)
            slot:ClearAllPoints()
            slot:SetPoint("TOPLEFT", f, "TOPLEFT", x + (width - size) / 2, 0)
            x = x + width + spacing
            slot.icon:SetTexture(e.icon)
            slot.glow:SetSize(size * 1.6, size * 1.6)
            slot.label:SetTextColor(e.active and 0.5 or 1, 1, e.active and 0.5 or 1)
            slot.check:SetShown(e.active == true)
            if o.glow and not e.active then
                slot.glow:Show()
                if not slot.glowAnim:IsPlaying() then slot.glowAnim:Play() end
            else
                slot.glowAnim:Stop()
                slot.glow:Hide()
            end
            slot:Show()
        else
            slot.glowAnim:Stop()
            slot.glow:Hide()
            slot:Hide()
        end
    end

    f:SetSize(x - spacing, size + labelH)
    f:SetAlpha(1)
    f:Show()
end

local function render(entries)
    local f, o = ClassReminders.frame, getOpts()
    if not (f and o) then return end
    if not f._dragging then
        f:ClearAllPoints()
        f:SetPoint(o.point or "CENTER", UIParent, o.point or "CENTER", o.x or 0, o.y or 0)
    end
    renderSlots(f, entries, o)
    for i, slot in ipairs(f.slots) do
        local e = entries[i]
        if o.clickToApply and f._locked and ClassReminders._testUntil <= GetTime() and e and not e.active then
            local spell = e.spell and spellKnown(e.spell) and e.spell
            ns.SyncHUDAction(slot, spell and "spell" or "item", spell or e.item, e.key == "oil" and 16 or nil)
        elseif slot._actionButton then
            ns.SyncHUDAction(slot)
        end
    end
end

local function previewEntries(o)
    local entries = evaluate(o, true)
    if entries[1] and o.showActive then entries[1].active = true end
    return entries
end

function ClassReminders:CreateOptionsPreview(parent, openSettings)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetPoint("CENTER", parent, "CENTER", 0, -8)
    frame.slots = {}
    for i = 1, MAX_SLOTS do
        local slot = buildSlot(frame)
        slot:EnableMouse(true)
        slot:SetScript("OnEnter", function(self)
            if not self.entry then return end
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:SetText(self.entry.label)
            GameTooltip:AddLine("Click to find this setting", 0.6, 0.8, 1)
            GameTooltip:Show()
        end)
        slot:SetScript("OnLeave", function() GameTooltip:Hide() end)
        slot:SetScript("OnHide", function(self)
            self.glowAnim:Stop()
            if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
        end)
        slot:SetScript("OnMouseUp", function(self, button)
            if self.entry and (button == "LeftButton" or button == "RightButton") then
                GameTooltip:Hide()
                openSettings(self.entry.key)
            end
        end)
        frame.slots[i] = slot
    end
    return function(o)
        local entries = previewEntries(o)
        renderSlots(frame, entries, o, true)
        if #entries == 0 then return 0 end
        local width = parent:GetWidth()
        local scale = math.min(1, math.max(1, width - 26) / frame:GetWidth(),
            math.max(1, parent:GetHeight() - 28) / frame:GetHeight())
        frame:SetScale(scale)
        return frame:GetHeight() * scale
    end
end

local TEST_ENTRIES = nil

local function buildTestEntries(o)
    local preview = previewEntries(o)
    if #preview > 0 then return preview end
    if TEST_ENTRIES then return TEST_ENTRIES end
    TEST_ENTRIES = {
        { icon = spellIcon(EARTH_SHIELD, FALLBACK_SHIELD), label = "Shield" },
        { icon = FALLBACK_PET,     label = "Pet" },
        { icon = FALLBACK_PASSIVE, label = "Passive!" },
        { icon = spellIcon(21562, 135987), label = "Fortitude", active = true },
    }
    return TEST_ENTRIES
end

local function update()
    local f = ClassReminders.frame
    if not f then return end
    local o = getOpts()
    if not o then return end

    if InCombatLockdown() or UnitIsDeadOrGhost("player") then
        f:Hide()
        return
    end

    if f._locked == false then
        render(buildTestEntries(o))
        return
    end

    local now = GetTime and GetTime() or 0
    local testing = ClassReminders._testUntil > now

    if testing then
        render(buildTestEntries(o))
        return
    end

    if not o.enabled then
        f:Hide()
        return
    end

    if o.hideWhileMounted and (IsMounted() or (ns.DragonRiding and ns.DragonRiding:IsOnSkyridingMount())) then f:Hide() return end
    if o.hideInRested and IsResting() then f:Hide() return end
    if o.instanceOnly and not IsInInstance() then f:Hide() return end
    if not o.showInRaid and IsInRaid() then f:Hide() return end

    render(evaluate(o))
end

scheduleUpdate = function()
    if ClassReminders._updateQueued then return end
    ClassReminders._updateQueued = true
    if C_Timer and C_Timer.After then
        C_Timer.After(0.2, function()
            ClassReminders._updateQueued = false
            update()
        end)
    else
        ClassReminders._updateQueued = false
        update()
    end
end

local function scheduleRosterRebuild()
    if ClassReminders._rosterQueued then return end
    ClassReminders._rosterQueued = true
    if C_Timer and C_Timer.After then
        C_Timer.After(0.5, function()
            ClassReminders._rosterQueued = false
            rebuildRoster()
            scheduleUpdate()
        end)
    else
        ClassReminders._rosterQueued = false
        rebuildRoster()
        update()
    end
end

function ClassReminders:Test(seconds)
    if not self.frame then buildFrame() end
    local o = getOpts()
    if not o then
        dlog("Test: no profile (savedvars not ready?)")
        return false
    end
    local dur = tonumber(seconds) or 5
    self._testUntil = (GetTime and GetTime() or 0) + dur
    update()
    if C_Timer and C_Timer.After then
        C_Timer.After(dur + 0.1, function()
            update()
        end)
    end
    dlog("test display forced for %ds", dur)
    return true
end

function ClassReminders:ApplyOptions()
    if not self.frame then return end
    rebuildRoster()
    update()
end

function ClassReminders:IsEnabled()
    local o = getOpts()
    return o and o.enabled == true or false
end

function ClassReminders:SetUnlocked(unlocked)
    if not self.frame then buildFrame() end
    local f = self.frame
    f._locked = not unlocked
    f:EnableMouse(unlocked and true or false)
    update()
end

function ClassReminders:ResetPosition()
    local o = getOpts()
    if not o then return end
    o.point = DEFAULTS.point
    o.x     = DEFAULTS.x
    o.y     = DEFAULTS.y
    update()
    dlog("position reset to default (%s %d, %d)", DEFAULTS.point, DEFAULTS.x, DEFAULTS.y)
end

function ClassReminders:CenterHorizontally()
    local o = getOpts()
    if not o then return end
    o.point = "CENTER"
    o.x = 0
    update()
    dlog("centered horizontally (x = 0, y = %.0f)", o.y or 0)
end

local LIFECYCLE_EVENTS = {
    "READY_CHECK", "READY_CHECK_FINISHED", "UPDATE_INVENTORY_DURABILITY",
    "PLAYER_DEAD",
    "PLAYER_ALIVE",
    "PLAYER_UNGHOST",
    "PLAYER_ENTERING_WORLD",
    "PLAYER_REGEN_DISABLED",
    "PLAYER_REGEN_ENABLED",
    "ADDON_RESTRICTION_STATE_CHANGED",
    "CHALLENGE_MODE_COMPLETED",
    "CHALLENGE_MODE_RESET",
    "PLAYER_UPDATE_RESTING",
    "PLAYER_MOUNT_DISPLAY_CHANGED",
    "PLAYER_CAN_GLIDE_CHANGED",
    "ZONE_CHANGED_NEW_AREA",
    "SPELLS_CHANGED",
    "UPDATE_SHAPESHIFT_FORM",
    "UPDATE_SHAPESHIFT_FORMS",
    "PET_BAR_UPDATE",
    "PLAYER_SPECIALIZATION_CHANGED",
    "TRAIT_CONFIG_UPDATED",
}

local syncUnitEvents
local function onLifecycleEvent(event, unit, timeout)
    if event == "READY_CHECK" then
        local duration = not issecretvalue(timeout) and tonumber(timeout) or 30
        readyCheckUntil = GetTime() + duration
        C_Timer.After(duration, scheduleUpdate)
    elseif event == "READY_CHECK_FINISHED" or event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_REGEN_DISABLED" then
        readyCheckUntil = 0
    end
    if event == "PLAYER_SPECIALIZATION_CHANGED" and unit and unit ~= "player" then return end
    if event == "PLAYER_DEAD" or event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_SPECIALIZATION_CHANGED" then
        wipe(personalStates)
    end
    if event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" or event == "PLAYER_SPECIALIZATION_CHANGED" then
        syncUnitEvents()
    end
    if event == "PLAYER_DEAD" or event == "PLAYER_REGEN_DISABLED" then
        if ClassReminders.frame then ClassReminders.frame:Hide() end
        return
    end
    if event == "PLAYER_ENTERING_WORLD" then
        scheduleRosterRebuild()
    end
    scheduleUpdate()
end

local function onRosterEvent()
    scheduleRosterRebuild()
end

syncUnitEvents = function()
    local uf = ClassReminders._unitFrame
    if not uf then
        uf = CreateFrame("Frame")
        uf:SetScript("OnEvent", function(_, _, unit)
            if unit == "player" or unit == "pet" or (currentSpecID() == HOLY_PALADIN_SPEC
                and (unit:match("^party%d+$") or unit:match("^raid%d+$"))) then
                scheduleUpdate()
            end
        end)
        ClassReminders._unitFrame = uf
    end
    local mode = not InCombatLockdown() and (currentSpecID() == HOLY_PALADIN_SPEC and "group" or "personal")
    if mode == uf._registered then return end
    if uf._registered then
        uf:UnregisterEvent("UNIT_AURA")
        uf:UnregisterEvent("UNIT_PET")
        uf:UnregisterEvent("UNIT_INVENTORY_CHANGED")
    end
    uf._registered = mode
    if mode then
        if mode == "group" then
            uf:RegisterEvent("UNIT_AURA")
        else
            uf:RegisterUnitEvent("UNIT_AURA", "player", "pet")
        end
        uf:RegisterUnitEvent("UNIT_PET", "player")
        uf:RegisterUnitEvent("UNIT_INVENTORY_CHANGED", "player")
    end
end

function ClassReminders:OnEnable()
    local p = ns:GetProfile()
    p.modules = p.modules or {}
    p.modules.General = p.modules.General or {}
    p.modules.General.classReminders = p.modules.General.classReminders or {}
    if ns._deepCopyMissing then
        ns._deepCopyMissing(p.modules.General.classReminders, DEFAULTS)
    end
    self.profileRef = p.modules.General

    buildFrame()
    syncUnitEvents()

    self._handlers = {}
    for i = 1, #LIFECYCLE_EVENTS do
        local ev = LIFECYCLE_EVENTS[i]
        self._handlers[#self._handlers + 1] = {
            event = ev,
            fn    = ns:RegisterEvent(ev, onLifecycleEvent),
        }
    end
    self._handlers[#self._handlers + 1] = {
        event = "GROUP_ROSTER_UPDATE",
        fn    = ns:RegisterEvent("GROUP_ROSTER_UPDATE", onRosterEvent),
    }
    if playerClass() == "PALADIN" then
        for _, event in ipairs({ "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", "SPELL_ACTIVATION_OVERLAY_GLOW_HIDE" }) do
            self._handlers[#self._handlers + 1] = {
                event = event,
                fn = ns:RegisterEvent(event, function(_, spellID)
                    if not (issecretvalue and issecretvalue(spellID))
                        and (spellID == BEACON_OF_LIGHT or spellID == BEACON_OF_FAITH) then
                        scheduleUpdate()
                    end
                end),
            }
        end
    end

    rebuildRoster()
    scheduleUpdate()

    dlog("enabled (reminders %s)", self:IsEnabled() and "ON" or "off")
end

function ClassReminders:OnDisable()
    wipe(personalStates)
    if self._handlers then
        for i = 1, #self._handlers do
            local h = self._handlers[i]
            ns:UnregisterEvent(h.event, h.fn)
        end
        self._handlers = nil
    end
    if self._unitFrame and self._unitFrame._registered then
        self._unitFrame:UnregisterEvent("UNIT_AURA")
        self._unitFrame:UnregisterEvent("UNIT_PET")
        self._unitFrame:UnregisterEvent("UNIT_INVENTORY_CHANGED")
        self._unitFrame._registered = false
    end
    if self.frame then
        self.frame:Hide()
    end
end

ClassReminders.DEFAULTS = DEFAULTS

ns:RegisterModule("ClassReminders", {
    OnEnable  = function() ClassReminders:OnEnable() end,
    OnDisable = function() ClassReminders:OnDisable() end,
})
