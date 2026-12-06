-- Verify EquipSlotTracked (cat 8) & GroupBuff (cat 4) catalog sync, TrackedBars <-> TrackedIcon displayTarget routing, and 1-click Blizzard CDM open/return.
local combat = false
local secretAuras = false
local secretMarker = { __secret = true }
local queued = {}
local registryCallbacks = {}

function wipe(t)
    for k in pairs(t) do t[k] = nil end
    return t
end

function InCombatLockdown() return combat end
function issecretvalue(v) return v == secretMarker end
function GetTime() return 200 end
function GetSpecialization() return 1 end
function UnitClass() return "Warlock", "WARLOCK" end
function UnitExists() return false end

C_Secrets = { ShouldAurasBeSecret = function() return secretAuras end }
CooldownViewerUtil = { GetCurrentClassAndSpecTag = function() return 92 end }
Enum = {
    AddOnRestrictionState = { Inactive = 0, Active = 1 },
    CooldownViewerCategory = {
        Essential = 0,
        Utility = 1,
        TrackedBuff = 2,
        TrackedBar = 3,
        GroupBuff = 4,
        SpecAgnosticEssential = 5,
        SpecAgnosticTracked = 6,
        EquipSlotEssential = 7,
        EquipSlotTracked = 8,
        HiddenActive = -1,
        HiddenPassive = -2,
    },
    CooldownSetSpellFlags = { HideByDefault = 1 },
}
FlagsUtil = { IsSet = function(flags, bit) return flags == bit end }

C_Timer = {
    After = function(_, fn) queued[#queued + 1] = fn end,
    NewTicker = function() return { Cancel = function() end } end,
}
local function flushTimers()
    local batch = queued
    queued = {}
    for _, fn in ipairs(batch) do fn() end
end

C_DurationUtil = { CreateDuration = function() return {} end }
C_UnitAuras = { GetAuraDataByIndex = function() return nil end }
C_Spell = {
    GetSpellName = function(id)
        local names = {
            [11001] = "Soulrot Buff",
            [11002] = "Mark of the Wild",
            [99018] = "Void Trinket Proc",
        }
        return names[id]
    end,
    GetSpellTexture = function(id) return 500000 + (id or 0) end,
    IsSpellKnown = function() return true end,
}

local rawInfos = {
    [201] = { category = 2, spellID = 11001, isKnown = true, flags = 0 },
    [401] = { category = 4, spellID = 11002, isKnown = true, flags = 1 },
    [801] = { category = 8, spellID = nil, equipSlot = 13, linkedSpellIDs = { 99018 }, isKnown = true, flags = 1 },
}

C_CooldownViewer = {
    GetCooldownViewerCategorySet = function(cat)
        local sets = {
            [2] = { 201 },
            [3] = {},
            [4] = { 401 },
            [6] = {},
            [8] = { 801 },
        }
        return sets[cat] or {}
    end,
    GetCooldownViewerCooldownInfo = function(cdID)
        return rawInfos[cdID]
    end,
}

local activeLayout = {
    classAndSpecTag = 92,
    orderedCooldownIDs = { 201, 401, 801 },
    hiddenGroupBuffs = {},
    cooldownInfo = {
        [201] = { category = 2 },
        [401] = { category = 2 },
        [801] = { category = 3 },
    },
}

local cdmShown = false
CooldownViewerSettings = {
    dataProvider = {
        displayDataDirty = true,
        layoutManager = { activeLayoutID = 1, layouts = { [1] = activeLayout } },
    },
    IsShown = function() return cdmShown end,
    Show = function() cdmShown = true end,
    Hide = function() cdmShown = false end,
}

EventRegistry = {
    RegisterCallback = function(_, name, fn, owner)
        registryCallbacks[name] = function() fn(owner) end
    end,
}

local Frame = {}
Frame.__index = Frame
function CreateFrame(_, name, parent)
    return setmetatable({ name = name, parent = parent, scripts = {}, events = {}, shown = true }, Frame)
end
function Frame:SetScript(k, fn) self.scripts[k] = fn end
function Frame:RegisterEvent(ev) self.events[ev] = true end
function Frame:RegisterUnitEvent(ev) self.events[ev] = true end
function Frame:UnregisterAllEvents() end
function Frame:SetAllPoints() end
function Frame:ClearAllPoints() end
function Frame:SetPoint() end
function Frame:SetSize() end
function Frame:SetWidth() end
function Frame:SetHeight() end
function Frame:GetWidth() return 200 end
function Frame:GetHeight() return 36 end
function Frame:SetAlpha() end
function Frame:Show() self.shown = true end
function Frame:Hide() self.shown = false end
function Frame:IsShown() return self.shown end
function Frame:GetChildren() return end

local registeredAuras
local profileData = { auras = {}, modules = {} }
local optionsOpen = true
local ns
ns = {
    savedVarsReady = true,
    GetLiveSpecID = function() return 266 end,
    GetProfile = function() return profileData end,
    RegisterAnchor = function(_, def)
        local af = CreateFrame("Frame", "Anchor_" .. def.name)
        af.anchorName = def.name
        ns._anchors = ns._anchors or {}
        ns._anchors[def.name] = { name = def.name, frame = af }
    end,
    GetAnchor = function(_, name) return ns._anchors and ns._anchors[name] end,
    AutoFitAnchor = function() end,
    RegisterMessage = function() return function() end end,
    Fire = function() end,
    TrackedAuras = {
        IsRestricted = function() return secretAuras end,
        SetFixedBarOverrides = function() end,
        CanUseNative = function() return false end,
        SyncDisplay = function() return false end,
        SyncIndependentBars = function() return false end,
        Hide = function() end,
    },
    Widgets = {
        resolveMedia = function() return nil end,
    },
    Options = {
        _isOpen = true,
        Open = function(self) optionsOpen = true self._isOpen = true end,
        Close = function(self) optionsOpen = false self._isOpen = false end,
    },
    _deepCopyMissing = function(dst, src)
        for k, v in pairs(src) do
            if type(v) == "table" then
                if type(dst[k]) ~= "table" then dst[k] = {} end
                ns._deepCopyMissing(dst[k], v)
            elseif dst[k] == nil then
                dst[k] = v
            end
        end
    end,
    RegisterModule = function(_, _, mod) registeredAuras = mod end,
}

ns:RegisterAnchor({ name = "TrackedIcon" })
ns:RegisterAnchor({ name = "TrackedBars" })

ns.RegisterEvent = ns.RegisterEvent or function() end
assert(loadfile("TenUI/Core/CDMLayout.lua"))("TenUI", ns)
assert(loadfile("TenUI/Modules/AuraIdentity.lua"))("TenUI", ns)
assert(loadfile("TenUI/Modules/AurasDiagnostics.lua"))("TenUI", ns)
assert(loadfile("TenUI/Modules/AurasNative.lua"))("TenUI", ns)
assert(loadfile("TenUI/Modules/Auras.lua"))("TenUI", ns)

profileData.modules.Auras = {}
ns._deepCopyMissing(profileData.modules.Auras, registeredAuras.defaults)
assert(profileData.modules.Auras.showKnownOnly == false, "showKnownOnly default must exist on Auras profile")

registeredAuras.OnEnable(ns.Auras, profileData.modules.Auras)
flushTimers()
ns.Auras:RefreshTrackedAuraCatalog()

-- 1. EquipSlotTracked (cdID 801, spellID=nil, linkedSpellIDs={99018}) assigned to TrackedBar (cat 3) in CDM
--    must appear in TrackedBars with resolved spell 99018, name "Void Trinket Proc", and cdmTracked == true.
local barList = ns.Auras:GetConfiguredAuraList("TrackedBars")
assert(#barList == 1, "expected trinket proc buff in TrackedBars, got " .. tostring(#barList))
assert(barList[1].cooldownID == 801)
assert(barList[1].spellID == 99018, "trinket proc spellID must resolve from linkedSpellIDs[1]")
assert(barList[1].label == "Void Trinket Proc")
assert(barList[1].cdmTracked == true and barList[1].blizzardDisplay == "TrackedBars")

-- 2. GroupBuff (cdID 401) + TrackedBuff (cdID 201) appear in TrackedIcon.
local iconList = ns.Auras:GetConfiguredAuraList("TrackedIcon")
assert(#iconList == 2, "expected TrackedBuff + GroupBuff in TrackedIcon, got " .. tostring(#iconList))

-- 3. Moving cdID 201 to TrackedBars via displayTarget="bar" moves it immediately without touching CDM,
--    and overrides respectCDMHidden even if CDM marks it hidden.
profileData.modules.Auras.respectCDMHidden = true
activeLayout.cooldownInfo[201] = { category = -1 }
profileData.auras["cdm:201"] = { displayTarget = "bar" }
ns.Auras:RefreshTrackedAuraCatalog()

barList = ns.Auras:GetConfiguredAuraList("TrackedBars")
iconList = ns.Auras:GetConfiguredAuraList("TrackedIcon")
assert(#barList == 2, "cdm:201 with displayTarget='bar' must move into TrackedBars even when respectCDMHidden is on")
assert(#iconList == 1 and iconList[1].cooldownID == 401, "cdm:201 must no longer appear in TrackedIcon")

local movedEntry = barList[1].cooldownID == 201 and barList[1] or barList[2]
assert(movedEntry.displayTarget == "bar" and movedEntry.cdmTracked == false)

-- 4. Cached trinket proc ID (99018) survives secret-value combat/M+ windows when linkedSpellIDs[1] turns secret.
rawInfos[801] = { category = 8, spellID = nil, equipSlot = 13, linkedSpellIDs = { secretMarker }, isKnown = true, flags = 1 }
ns.Auras:RefreshTrackedAuraCatalog()
barList = ns.Auras:GetConfiguredAuraList("TrackedBars")
local procAfterSecret = barList[1].cooldownID == 801 and barList[1] or barList[2]
assert(procAfterSecret.spellID == 99018 and procAfterSecret.label == "Void Trinket Proc",
    "cached _equipAuraIDs[801] must preserve trinket proc identity when linkedSpellIDs[1] becomes secret")

rawInfos[801].linkedSpellIDs = {}
ns.Auras:RefreshTrackedAuraCatalog()
assert(ns.Auras._equipAuraIDs[801] == nil, "empty equipment slot kept its previous proc ID")
for _, entry in ipairs(ns.Auras:GetConfiguredAuraList("TrackedBars")) do
    assert(entry.cooldownID ~= 801 or entry.spellID ~= 99018, "unequipped trinket proc still displayed")
end

-- 5. 1-click Blizzard CDM open closes TenUI Options, opens CooldownViewerSettings directly,
--    refuses in combat / ShouldAurasBeSecret(), and reopens TenUI Options on CooldownViewerSettings.OnHide.
combat = true
local okCombat, reasonCombat = ns.Auras:OpenBlizzardCDMSettings()
assert(not okCombat and reasonCombat == "combat")
combat = false

secretAuras = true
local okSecret, reasonSecret = ns.Auras:OpenBlizzardCDMSettings()
assert(not okSecret and reasonSecret == "restricted")
secretAuras = false

assert(optionsOpen == true and cdmShown == false)
local okOpen, reasonOpen = ns.Auras:OpenBlizzardCDMSettings()
assert(okOpen and reasonOpen == "opened")
assert(cdmShown == true and optionsOpen == false, "TenUI Options must close and CooldownViewerSettings must show in 1 click")

CooldownViewerSettings:Hide()
registryCallbacks["CooldownViewerSettings.OnHide"]()
flushTimers()
assert(optionsOpen == true, "closing CooldownViewerSettings must reopen TenUI Options")

print("PASS EquipSlotTracked & GroupBuff sync, TrackedBars <-> TrackedIcon displayTarget override, secret cache survival, and 1-click CDM open/return")
