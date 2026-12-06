-- A dirty Blizzard data provider must be strictly read-only, including on spec swaps.
local combat, secretAuras, spec, tag = false, false, 266, 92
function UnitClass() return "Warlock", "WARLOCK" end
function InCombatLockdown() return combat end
C_Secrets = { ShouldAurasBeSecret = function() return secretAuras end }
CooldownViewerUtil = { GetCurrentClassAndSpecTag = function() return tag end }
Enum = { CooldownViewerCategory = {Essential=0, Utility=1, TrackedBuff=2, TrackedBar=3, GroupBuff=4, SpecAgnosticEssential=5, EquipSlotTracked=8, HiddenActive=-1, HiddenPassive=-2},
    CooldownSetSpellFlags = {HideByDefault=1} }
FlagsUtil = {IsSet=function(flags, bit) return flags == bit end}
C_CooldownViewer = {
    GetCooldownViewerCategorySet=function(category) return ({[0]={11,12}, [2]={13}, [4]={14}, [5]={15}, [8]={18}})[category] or {} end,
    GetCooldownViewerCooldownInfo=function(id) return {category=({[13]=2,[14]=4,[15]=5,[18]=8})[id] or 0, spellID=100+id, isKnown=true, flags=(id == 12 or id>=14) and 1 or 0} end,
}
local layout = {classAndSpecTag=tag, orderedCooldownIDs={13,11}, hiddenGroupBuffs={114}, cooldownInfo={[13]={category=3},[18]={category=3}}}
local calls = 0
local function forbiddenCall() calls=calls+1 error("unexpected Blizzard layout callback") end
CooldownViewerSettings = {GetDataProvider=forbiddenCall, dataProvider={
    GetDisplayData=forbiddenCall, IsDirty=forbiddenCall, displayDataDirty=true,
    layoutManager={GetActiveLayout=forbiddenCall, activeLayoutID=4, layouts={[4]=layout}}}}
local ns = {GetLiveSpecID=function() return spec end, RegisterEvent=function() end}
assert(loadfile("TenUI/Core/CDMLayout.lua"))("TenUI", ns)
local result, fresh = ns:ReadCooldownLayout()
assert(fresh and result.configured[0][1]==11 and result.configured[3][1]==13 and result.byID[12].category==-1)
assert(result.configured[5][1]==15 and result.configured[3][2]==18 and result.byID[14].category==-2)
local provider=CooldownViewerSettings.dataProvider
provider.displayDataDirty=false
provider.displayData={orderedCooldownIDs={11,13},cooldownInfoByID={
    [11]={category=0,isKnown=true}, [13]={category=3,isKnown=true}}}
result,fresh=ns:ReadCooldownLayout()
assert(fresh and result.configured[3][2]==18 and result.configured[5][1]==15 and result.byID[14].category==-2)
combat=true
assert(ns:ReadCooldownLayout()==result)
spec,tag=267,93
assert(ns:ReadCooldownLayout()==nil)
combat,secretAuras=false,true
assert(ns:ReadCooldownLayout()==nil)
secretAuras=false
result,fresh=ns:ReadCooldownLayout()
assert(fresh and result.configured[2][1]==13 and not result.configured[3] and calls==0)

local secretMarker = { __secret = true }
function issecretvalue(v) return v == secretMarker end
local origGetInfo = C_CooldownViewer.GetCooldownViewerCooldownInfo
C_CooldownViewer.GetCooldownViewerCooldownInfo = function(id)
    if id == 18 then return { category = 8, isKnown = secretMarker, flags = 0 } end
    return origGetInfo(id)
end
local cachedResult, okSecret = ns:ReadCooldownLayout()
assert(cachedResult == result and okSecret == false)
C_CooldownViewer.GetCooldownViewerCooldownInfo = origGetInfo

C_Spell = {
    GetSpellName = function(id) return id == 99018 and "Trinket Proc Buff" or nil end,
    GetSpellTexture = function(id) return id == 99018 and 456789 or nil end,
}
local auraHost = { _validTexture = function(t) return type(t) == "number" and t > 0 end }
assert(loadfile("TenUI/Modules/AuraIdentity.lua"))("TenUI", ns)
local idApi = ns.CreateAuraIdentity(auraHost, issecretvalue, function(v)
    return not issecretvalue(v) and type(v) == "number" and v > 0
end)
local equipEntry = { cooldownID = 18, spellID = nil, linkedSpellIDs = { 99018 } }
idApi.RefreshDisplayFields(equipEntry)
assert(equipEntry.displaySpellID == 99018 and equipEntry.displayName == "Trinket Proc Buff" and equipEntry.displayIcon == 456789)

local function child(index, blocked) return {layoutIndex=index, IsForbidden=function() return blocked end} end
local first, second, decoration, restricted = child(1), child(2), child(nil), child(3,true)
local frames=ns.GetCooldownViewerFrames({GetChildren=function() return second,decoration,first,restricted end})
assert(#frames==2 and frames[1]==first and frames[2]==second)
-- Blizzard's viewers stay hidden outside Edit Mode while hideBlizzardCDM is on.
function hooksecurefunc(t, name, hook)
    local original = t[name]
    t[name] = function(self, ...) original(self, ...); hook(self) end
end
local editing, updates = false, 0
local viewer = {shown=true, scripts={}, GetObjectType=function() return "Frame" end}
function viewer:IsShown() return self.shown end
function viewer:HideBase() self.shown = false end
function viewer:IsEditing() return editing end
function viewer:UpdateShownState() updates = updates + 1; self.shown = true; if self.shown then for _, fn in ipairs(self.scripts) do fn(self) end end end
function viewer:HookScript(_, fn) table.insert(self.scripts, fn) end
EssentialCooldownViewer = viewer
ns.db = {}
ns:ApplyBlizzardCDMVisibility(); assert(viewer.shown and updates == 0)
ns.db.hideBlizzardCDM = true
ns:ApplyBlizzardCDMVisibility(); assert(not viewer.shown)
viewer:UpdateShownState(); assert(not viewer.shown)
editing = true; viewer:UpdateShownState(); assert(viewer.shown)
editing = false; viewer:UpdateShownState(); assert(not viewer.shown)
ns.db.hideBlizzardCDM = nil
ns:ApplyBlizzardCDMVisibility(); assert(viewer.shown)
print("PASS read-only CDM layouts, restrictions, spec change, hidden entries, unassigned viewer slots and hidden Blizzard viewers")
