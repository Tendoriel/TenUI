-- Exercise the wizard through its buttons and login events without a WoW client.
local function noop() end
local frames, buttons, handlers = {}, {}, {}
local widgets = {}
local function widget()
    return setmetatable({}, {__index = widgets})
end
setmetatable(widgets, {__index = function(_, key)
    if key:match("^Set") or key:match("^Enable") or key:match("^Register") or key:match("^Clear") then return noop end
end})
function widgets:SetScript(k, fn) self[k] = fn end
widgets.HookScript = widgets.SetScript
function widgets:SetText(text) self.text = text end
function widgets:CreateTexture() return widget() end
function widgets:Show() self.visible = true end
function widgets:GetText() return self.text end
function widgets:Hide() self.visible = false; if self.OnHide then self:OnHide() end end
function widgets:IsShown() return self.visible end
function widgets:Disable() self.disabled = true end
function widgets:Enable() self.disabled = false end
local editBox
UIErrorsFrame = {AddMessage = noop}
function CreateFrame(kind, name)
    local w = widget()
    if kind == "EditBox" then editBox = w end
    if name then frames[name] = w end
    return w
end
CreateFont, UIParent, UISpecialFrames, tinsert = widget, widget(), {}, table.insert
local combat = true
C_Timer = {After = function(_,fn) fn() end}
InCombatLockdown = function() return combat end
wipe = function(t) for k in pairs(t) do t[k] = nil end end
strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
UnitClass = function() return "Warlock", "WARLOCK", 9 end
local cvar = true
C_CVar = { GetCVarBool = function() return cvar end, SetCVar = function(_, v) cvar = v == "1" end }
C_Spell = { GetSpellName = function(id) return "Spell " .. id end, GetSpellTexture = function(id) return id end }
local spec = {266, "Demonology", "", 1, "DAMAGER"}
C_SpecializationInfo = { GetSpecialization = function() return 1 end, GetSpecializationInfo = function() return unpack(spec) end }
local profile = {auras = {["cdm:8"] = {enabled=false}}}
local rows = {EssentialCooldowns={displayed={}}, DefensiveCooldowns={displayed={}}, UtilityCooldowns={displayed={},rows2={displayed={{type="spell",id=12}}}}}
local ns = {savedVarsReady=true, charDb={}, db={setupDone=true}, PLAYER_COMMANDS={}}
local viewerApplies = 0
function ns:ApplyBlizzardCDMVisibility() viewerApplies = viewerApplies + 1 end
local function button(_, title, fn)
    local w=widget()
    w.label=widget(); w.click=fn; buttons[title]=w
    return w
end
ns.UI = {Theme={font={},color={textFaint={},textBright={},textDim={},accent={},text={},lineSoft={},violet={},selected={},input={},lineFaint={}},texture={},spacing={previewH=96}},
    Fonts={}, MakeFont=widget, SkinWindow=noop, SkinPreview=noop, Scrim=noop, Rect=widget, Text=widget, Border=function() return {SetColor=noop} end,
    CreateCompactButton=button, CreatePrimaryButton=button, CreateCloseButton=widget,
    CreateCheckBox=function(_, title, get, set) local w=widget(); w.get, w.set, w.Refresh = get, set, noop; buttons[title]=w; return w end}
function ns:RegisterEvent(k,fn)
    local prior=handlers[k]
    handlers[k]=function(...) if prior then prior(...) end; fn(...) end
end
function ns:GetProfile() return profile end
local backups=0
function ns:BackupProfile() backups=backups+1 end
ns.Bars={profileRef={},_currentScopeKey="WARLOCK_2",GetCurrentScopeKey=function(self)return self._currentScopeKey end,
    GetCurrentRows=function()return rows end,EntryKey=function(e)return e.type..":"..e.id end,
    Scanner={CDM={GetStarterSpells=function(_,key)return {{type="spell",id=key=="EssentialCooldowns" and 11 or 12}} end}},
    AddEntry=function(_,row,e)table.insert(rows[row].displayed,e); return true end}
local primaryOn=true
ns.IsActiveSpecPrimaryEnabled=function() return primaryOn end
ns.SetActiveSpecPrimaryEnabled=function(v) primaryOn=v; return true end
ns.Scanner={ScanSpellBook=noop,IsCandidateKnown=function(id)return id==11 or id==12 or id==265187 or id==104773 or id==2565 or id==47536 end,GetCandidates=function()return {{id=265187,isKnown=true},{id=2565,isKnown=true},{id=47536,isKnown=true}} end}
ns.Auras={profileRef={},GetAuraGlowSettings=noop,RefreshTrackedAuraCatalog=noop,RequestRefresh=noop,
    GetConfiguredAuraList=function(_,key)
        if key=="TrackedBars" then return {} end
        local list = {{cooldownID=8,stableEntryID="cdm:8",spellID=8,displayEnabled=false,isKnown=true,label="Hidden"},
            {cooldownID=9,stableEntryID="cdm:9",spellID=9,isKnown=true,label="Ward"},
            {cooldownID=10,stableEntryID="cdm:10",spellID=10,linkedSpellIDs={264173},isKnown=true,label="Demonic Core"}}
        -- The Cooldown Manager only lists this aura once it has loaded.
        if cvar then list[#list+1] = {cooldownID=12,stableEntryID="cdm:12",spellID=12,isKnown=true,label="Late"} end
        return list
    end}
TenUIOptionsFrame=widget()
local page
ns.Options={Open=noop, SelectPage=function(_,key)page=key end}
ns.AuraPanel={OpenList=function(_,key)page=key end}
assert(loadfile("TenUI/Options/SpecPresets.lua"))("TenUI",ns)
local presetCount=0
for id,p in pairs(ns.SpecPresets) do
    presetCount=presetCount+1
    for _,k in ipairs({"essential","defensive","utility","buffs"}) do assert(type(p[k])=="table", id.." "..k) end
end
assert(presetCount==40)
local reminders, refreshes = false, 0
local function feature(page, label, get, set)
    return {page=page, intro="", enable={label=label, get=get, set=set},
        preview=function(_, open) return function() refreshes = refreshes + 1 end end}
end
ns.SetupFeatures = {
    classReminders = feature("qolReminders", "Show class reminders", function() return reminders end, function(v) reminders = v end),
    skyriding = feature("dragonriding", "Show the Skyriding HUD", function() return true end, noop),
    resources = {page="resources", intro="", preview=function() return noop end,
        checks={{label="Show cast prediction on the primary bar", get=function() return false end, set=noop}}},
}
ns.SetupFeatures.classReminders.onOpen = function() ns.openedTab = "classReminders" end
assert(loadfile("TenUI/Options/SetupWizard.lua"))("TenUI",ns)
handlers.PLAYER_ENTERING_WORLD()
assert(not ns.charDb.setupSeen)
combat=false
handlers.PLAYER_REGEN_ENABLED()
local wizard=frames.TenUISetupWizard
assert(wizard:IsShown() and ns.charDb.setupSeen)
assert(not buttons["Import layout"] and not buttons["Turn on Cooldown Manager"])
assert(#rows.EssentialCooldowns.displayed==0 and backups==0)
local hideMana=buttons["Hide the Mana bar: this spec does not spend Mana"]
assert(hideMana.get()==true)
buttons["Add preset"].click()
assert(rows.EssentialCooldowns.displayed[1].id==265187 and rows.DefensiveCooldowns.displayed[1].id==104773)
assert(#rows.EssentialCooldowns.displayed==1 and #rows.UtilityCooldowns.displayed==0)
assert(primaryOn==false and backups==1)
assert(profile.auras["cdm:8"].enabled==false and profile.auras["cdm:9"].displayTarget=="bar")
assert(profile.auras["cdm:10"].displayTarget=="icon" and profile.auras["cdm:10"].glow.pandemic.mode=="on")
assert(ns.db.hideBlizzardCDM==true and viewerApplies==1 and cvar)
buttons.Next.click()
local before=refreshes
buttons["Show class reminders"].set(true);assert(reminders and refreshes>before)
buttons["More settings"].click()
assert(page=="qolReminders" and ns.openedTab=="classReminders" and not wizard:IsShown())
TenUIOptionsFrame:Hide()
assert(wizard:IsShown())
buttons.Next.click();assert(buttons["Show cast prediction on the primary bar"])
buttons.Next.click();assert(buttons["Show the Skyriding HUD"])
buttons.Next.click();assert(buttons["Move frames now"])
for _=1,4 do buttons.Back.click() end
assert(hideMana.get()==false);buttons["Add preset"].click()
assert(#rows.EssentialCooldowns.displayed==1 and backups==1)
spec={73,"Protection","",1,"TANK"}
handlers.PLAYER_SPECIALIZATION_CHANGED()
buttons["Add preset"].click();assert(rows.EssentialCooldowns.displayed[2].id==2565 and backups==2)
-- Cooldown Manager off: Add preset turns it on and pins its auras once they load.
cvar=false
spec={9999,"Unlisted","",1,"HEALER"};handlers.PLAYER_SPECIALIZATION_CHANGED()
buttons["Add preset"].click();assert(rows.EssentialCooldowns.displayed[3].id==47536 and rows.EssentialCooldowns.displayed[4].id==11)
assert(cvar and not profile.auras["cdm:12"])
handlers.COOLDOWN_VIEWER_DATA_LOADED();assert(profile.auras["cdm:12"].displayTarget)
spec={};handlers.PLAYER_SPECIALIZATION_CHANGED();assert(buttons["Add preset"].disabled)
buttons["Skip setup"].click();handlers.PLAYER_ENTERING_WORLD();assert(not wizard:IsShown())
ns.charDb={};handlers.PLAYER_ENTERING_WORLD();assert(wizard:IsShown())
print("PASS Quick Setup: per-character login, combat deferral, per-spec presets with defensive row and Mana hiding, role fallback, additive application, Blizzard viewers hidden, Cooldown Manager turned on with late auras, feature steps with previews and settings return")
