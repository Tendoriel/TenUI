-- Verify M+ trinket persistence across cold item/tooltip caches, scope sync, Essential cat 5/7 seeding, and CHALLENGE_MODE_START reset.
local combat = false
local now = 100
local currentSpec = nil
local equipped = { [13] = 219308, [14] = 219309 }
local itemCached = { [219308] = true, [219309] = true }
local itemSpells = { [219308] = 445566, [219309] = nil }
local slotTooltips = {
    [14] = { lines = { { leftText = "Equip: Grants Haste." }, { leftText = "Use: Unleash Void." } } },
}
local invCooldowns = {}
local timers = {}
local framesByName = {}

function wipe(t)
    for k in pairs(t) do t[k] = nil end
    return t
end

function InCombatLockdown() return combat end
function issecretvalue() return false end
function GetTime() return now end
function UnitClass() return "Warlock", "WARLOCK" end
function UnitExists() return true end
function UnitIsDead() return false end
function UnitCastingInfo() return nil end
function UnitChannelInfo() return nil end
function GetSpecialization() return currentSpec and 1 or nil end
function GetSpecializationInfo() return currentSpec end
function IsPlayerSpell() return true end
function IsSpellKnown() return true end
function GetInventoryItemID(_, slot) return equipped[slot] end
function GetInventoryItemCooldown(_, slot)
    local cd = invCooldowns[slot]
    if cd then return cd.start, cd.duration, cd.enable end
    return 0, 0, 1
end
function GetItemCooldown() return 0, 0, 1 end

ITEM_SPELL_TRIGGER_ONUSE = "Use:"
C_Secrets = { ShouldAurasBeSecret = function() return false end }
C_Timer = {
    After = function(delay, fn)
        timers[#timers + 1] = { delay = delay, fn = fn }
    end,
    NewTicker = function()
        return { Cancel = function() end }
    end,
}
C_Item = {
    IsItemDataCachedByID = function(id) return itemCached[id] == true end,
    RequestLoadItemDataByID = function() end,
    GetItemSpell = function(id)
        local sid = itemSpells[id]
        if sid then return "OnUse", sid end
        return nil, nil
    end,
    GetItemIconByID = function(id) return id end,
    GetItemCount = function() return 0 end,
    GetItemCooldown = function() return 0, 0, 1 end,
}
C_TooltipInfo = {
    GetInventoryItem = function(_, slot) return slotTooltips[slot] end,
}
C_Container = {
    GetItemCooldown = function() return 0, 0, 1 end,
}
C_DurationUtil = {
    CreateDuration = function()
        return {
            SetTimeFromStart = function(self, s, d)
                self.start = s
                self.duration = d
            end,
        }
    end,
}
C_Spell = {
    GetSpellTexture = function(id) return id end,
    IsSpellUsable = function() return true, false end,
    IsSpellInRange = function() return true end,
}
C_SpellBook = {}
C_CooldownViewer = {
    GetCooldownViewerCategorySet = function(cat)
        local sets = {
            [0] = { 101 },
            [1] = { 201 },
            [5] = { 501 },
            [7] = { 701 },
        }
        return sets[cat] or {}
    end,
    GetCooldownViewerCooldownInfo = function(cdID)
        if cdID == 101 then return { category = 0, spellID = 3001, isKnown = true } end
        if cdID == 201 then return { category = 1, spellID = 4001, isKnown = true } end
        if cdID == 501 then return { category = 5, spellID = 5001, isKnown = true } end
        if cdID == 701 then return { category = 7, equipSlot = 13, isKnown = true } end
        return nil
    end,
}

local Frame = {}
Frame.__index = Frame
function CreateFrame(_, name, parent)
    local f = setmetatable({ name = name, parent = parent, scripts = {}, events = {}, alpha = 1, shown = true }, Frame)
    if name then framesByName[name] = f end
    return f
end
function Frame:SetScript(k, fn) self.scripts[k] = fn end
function Frame:GetScript(k) return self.scripts[k] end
function Frame:RegisterEvent(ev) self.events[ev] = true end
function Frame:RegisterUnitEvent(ev) self.events[ev] = true end
function Frame:UnregisterAllEvents() wipe(self.events) end
function Frame:SetSize() end
function Frame:SetPoint() end
function Frame:ClearAllPoints() end
function Frame:SetAllPoints() end
function Frame:SetAlpha(a) self.alpha = a end
function Frame:Show() self.shown = true end
function Frame:Hide() self.shown = false end
function Frame:IsVisible() return self.shown end
function Frame:GetFrameLevel() return 1 end
function Frame:SetHideCountdownNumbers() end
function Frame:CreateTexture()
    return {
        SetAllPoints = function() end,
        SetColorTexture = function() end,
        CreateAnimationGroup = function()
            return {
                CreateAnimation = function()
                    return { SetFromAlpha = function() end, SetToAlpha = function() end, SetDuration = function() end }
                end,
                SetScript = function() end,
                Stop = function() end,
                Play = function() end,
            }
        end,
        Hide = function() end,
        Show = function() end,
    }
end

local registeredModule
local ns
ns = {
    savedVarsReady = true,
    GetLiveSpecID = function() return currentSpec end,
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
    RefreshHUDActions = function() end,
    SyncHUDAction = function() end,
    ReleaseHUDAction = function() end,
    StyleCooldownIcon = function() end,
    UpdateCooldownKeybind = function() end,
    GetCooldownViewerFrames = function() return {} end,
    ReadCooldownLayout = function()
        return { configured = { [0] = { 101 }, [1] = { 201 }, [5] = { 501 }, [7] = { 701 } } }, true
    end,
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
    RegisterModule = function(_, _, mod) registeredModule = mod end,
    Widgets = {
        Icon = {
            New = function(_, _, opts)
                local iconFrame = CreateFrame("Frame")
                iconFrame.cooldown = CreateFrame("Frame")
                iconFrame.icon = CreateFrame("Frame")
                return {
                    frame = iconFrame,
                    desaturated = false,
                    cooldownDur = nil,
                    texture = opts and opts.texture,
                    SetTexture = function(self, t) self.texture = t end,
                    SetBorder = function() end,
                    SetDrawSwipe = function() end,
                    SetShown = function(self, s) self.shown = s end,
                    IsShown = function(self) return self.shown ~= false end,
                    ApplyTextStyle = function() end,
                    ApplyCooldownTextStyle = function() end,
                    SetVertexColor = function() end,
                    SetDesaturated = function(self, d) self.desaturated = d and true or false end,
                    SetCooldown = function(self, dur) self.cooldownDur = dur end,
                    ClearCooldown = function(self) self.cooldownDur = nil end,
                    SetStackTextRaw = function() end,
                    Destroy = function() end,
                }
            end,
        },
    },
}

assert(loadfile("TenUI/Modules/Bars.lua"))("TenUI", ns)
for _, rowName in ipairs({ "EssentialCooldowns", "UtilityCooldowns", "DefensiveCooldowns", "Trinkets", "Consumables" }) do
    ns:RegisterAnchor({ name = rowName })
end
local profile = {}
ns._deepCopyMissing(profile, registeredModule.defaults)
ns.GetProfile = function() return { modules = { Bars = profile } } end

-- 1. Enable while spec is nil (WARLOCK_NIL), then transition to WARLOCK_1:
--    both Trinkets and EssentialCooldowns (categories 0, 5, 7) must populate cleanly.
registeredModule.OnEnable(ns.Bars, profile)
assert(ns.Bars._currentScopeKey == "WARLOCK_NIL")

currentSpec = 1
local scopeFrame = assert(framesByName.TenUIBarsScopeFrame)
scopeFrame.scripts.OnEvent(scopeFrame, "PLAYER_SPECIALIZATION_CHANGED")
assert(ns.Bars._currentScopeKey == "WARLOCK_1")

local rows = ns.Bars:GetCurrentRows()
assert(#rows.Trinkets.displayed == 2, "expected both on-use trinkets (standard + hybrid tooltip) on spec scope")
assert(rows.Trinkets.displayed[1].id == 219308 and rows.Trinkets.displayed[2].id == 219309)

local essentialIDs = {}
for _, e in ipairs(rows.EssentialCooldowns.displayed) do
    essentialIDs[e.type .. ":" .. tostring(e.id)] = true
end
assert(essentialIDs["spell:3001"], "missing Essential cat 0")
assert(essentialIDs["spell:5001"], "missing SpecAgnosticEssential cat 5")
assert(essentialIDs["item:219308"], "missing EquipSlotEssential cat 7")

-- 2. Simulate zoning into M+ (PLAYER_ENTERING_WORLD) with cold item cache on slot 13
--    and missing tooltip Use: text on hybrid trinket in slot 14 during worldSettling.
timers = {}
itemCached[219308] = false
slotTooltips[14] = { lines = { { leftText = "Equip: Grants Haste." } } }

scopeFrame.scripts.OnEvent(scopeFrame, "PLAYER_ENTERING_WORLD")
assert(#rows.Trinkets.displayed == 2, "cold cache on PEW must preserve displayed trinkets instead of wiping")

-- Item cache finishes loading first while hybrid tooltip is still loading: still must NOT wipe slot 14!
local trinketRowEF = assert(framesByName.TenUIBarsRowEventFrame_Trinkets)
itemCached[219308] = true
trinketRowEF.scripts.OnEvent(trinketRowEF, "ITEM_DATA_LOAD_RESULT", 219308, true)
assert(#rows.Trinkets.displayed == 2, "hybrid trinket missing Use: line during worldSettling must remain protected")

-- Tooltip spell text finishes loading (SPELL_TEXT_UPDATE): full sync succeeds with both trinkets intact.
slotTooltips[14] = { lines = { { leftText = "Equip: Grants Haste." }, { leftText = "Use: Unleash Void." } } }
trinketRowEF.scripts.OnEvent(trinketRowEF, "SPELL_TEXT_UPDATE")
assert(#rows.Trinkets.displayed == 2)
assert(#ns.Bars.rows.Trinkets.icons == 2)

-- 3. Active trinket cooldown (>1.5s, enable=1) desaturates icon, and CHALLENGE_MODE_START clears cooldown & desaturation.
invCooldowns[13] = { start = 95, duration = 120, enable = 1 }
ns.Bars.rows.Trinkets:Refresh()
local icon1 = ns.Bars.rows.Trinkets.icons[1]
assert(icon1.cooldownDur ~= nil and icon1.desaturated == true, "on-CD trinket must show cooldown and desaturate")

invCooldowns[13] = nil
trinketRowEF.scripts.OnEvent(trinketRowEF, "CHALLENGE_MODE_START")
assert(icon1.cooldownDur == nil and icon1.desaturated == false, "CHALLENGE_MODE_START must clear stale trinket CD and desaturation")

print("PASS M+ trinket cold-cache & hybrid tooltip protection, scope resync, Essential cat 5/7 seeding, and CHALLENGE_MODE_START reset")

-- Swapping directly to a new, uncached passive item must never draw its icon.
equipped[13] = 999
trinketRowEF.scripts.OnEvent(trinketRowEF, "PLAYER_EQUIPMENT_CHANGED", 13)
ns.Bars.rows.Trinkets:Refresh()
assert(icon1.texture == nil, "unverified item appeared as an on-use trinket")
itemCached[999] = true
slotTooltips[13] = { lines = { { leftText = "Equip: Grants Haste." } } }
trinketRowEF.scripts.OnEvent(trinketRowEF, "ITEM_DATA_LOAD_RESULT", 999, true)
assert(#rows.Trinkets.displayed == 1 and rows.Trinkets.displayed[1].slot == 14)
equipped[14] = nil
trinketRowEF.scripts.OnEvent(trinketRowEF, "PLAYER_EQUIPMENT_CHANGED", 14)
assert(#rows.Trinkets.displayed == 0, "empty slot kept its former trinket")
print("PASS passive replacement, asynchronous equipment data, immediate unequip")
