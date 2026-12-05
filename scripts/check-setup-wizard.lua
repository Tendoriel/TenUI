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
local layouts, active, saved = {[2]={layoutName="Naowh - Warlock Demonology",classAndSpecTag=91},[3]={layoutName="Other spec",classAndSpecTag=92}}, 2, 0
local manager = {layouts=layouts, IsLoaded=function() return true end, GetActiveLayoutID=function() return active end,
    SetActiveLayoutByID=function(_, id) active = id end, SaveLayouts=function() saved = saved + 1 end,
    CreateLayoutsFromSerializedData=function(_, text)
        assert(text == "good", "bad layout string")
        layouts[5] = {layoutName="Imported", classAndSpecTag=91}
        return {5}
    end}
CooldownViewerSettings = { GetLayoutManager = function() return manager end }
local dropdown
C_Spell = { GetSpellName = function(id) return "Spell " .. id end }
local spec = {266, "Demonology", "", 1, "DAMAGER"}
C_SpecializationInfo = { GetSpecialization = function() return 1 end, GetSpecializationInfo = function() return unpack(spec) end }
local profile = {auras = {["cdm:8"] = {enabled=false}}}
local rows = {EssentialCooldowns={displayed={}}, DefensiveCooldowns={displayed={}}, UtilityCooldowns={displayed={},rows2={displayed={{type="spell",id=12}}}}}
local ns = {savedVarsReady=true, charDb={}, db={setupDone=true}, PLAYER_COMMANDS={}}
local function button(_, title, fn)
    local w=widget()
    w.label=widget(); w.click=fn; buttons[title]=w
    return w
end
ns.UI = {Theme={font={},color={textFaint={},textBright={},textDim={},accent={},text={},lineSoft={},violet={},selected={},input={},lineFaint={}},texture={}},
    Fonts={}, MakeFont=widget, SkinWindow=noop, Scrim=noop, Rect=widget, Text=widget, Border=function() return {SetColor=noop} end,
    CreateCompactButton=button, CreatePrimaryButton=button, CreateCloseButton=widget,
    CreateCheckBox=function(_, title, get, set) local w=widget(); w.get, w.set, w.Refresh = get, set, noop; buttons[title]=w; return w end,
    CreateDropdownLikeList=function(_, _, values, get, set) dropdown = widget(); dropdown.btn = widget(); dropdown.label = widget(); dropdown.values, dropdown.get, dropdown.set = values, get, set; dropdown.Refresh = noop; return dropdown end}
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
        return {{cooldownID=8,stableEntryID="cdm:8",spellID=8,displayEnabled=false,isKnown=true,label="Hidden"},
            {cooldownID=9,stableEntryID="cdm:9",spellID=9,isKnown=true,label="Ward"},
            {cooldownID=10,stableEntryID="cdm:10",spellID=10,linkedSpellIDs={264173},isKnown=true,label="Demonic Core"}}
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
assert(loadfile("TenUI/Options/SetupWizard.lua"))("TenUI",ns)
handlers.PLAYER_ENTERING_WORLD()
assert(not ns.charDb.setupSeen)
combat=false
handlers.PLAYER_REGEN_ENABLED()
local wizard=frames.TenUISetupWizard
assert(wizard:IsShown() and ns.charDb.setupSeen)
assert(#dropdown.values==1 and dropdown.values[1].label=="Warlock Demonology" and dropdown.get()==2)
editBox.text="not a layout";buttons["Import layout"].click();assert(not layouts[5] and active==2)
editBox.text="  good ";buttons["Import layout"].click()
assert(active==5 and saved==1 and editBox.text=="" and #dropdown.values==2)
dropdown.set(2);assert(active==2 and saved==2)
assert(#rows.EssentialCooldowns.displayed==0 and backups==0)
local hideMana=buttons["Hide the Mana bar: this spec does not spend Mana"]
assert(hideMana.get()==true)
buttons["Add to my HUD"].click()
assert(rows.EssentialCooldowns.displayed[1].id==265187 and rows.DefensiveCooldowns.displayed[1].id==104773)
assert(#rows.EssentialCooldowns.displayed==1 and #rows.UtilityCooldowns.displayed==0)
assert(primaryOn==false and backups==1)
assert(profile.auras["cdm:8"].enabled==false and profile.auras["cdm:9"].displayTarget=="bar")
assert(profile.auras["cdm:10"].displayTarget=="icon" and profile.auras["cdm:10"].glow.pandemic.mode=="on")
buttons.Next.click()
buttons["Tracked Icons"].click()
assert(page=="TrackedIcon" and not wizard:IsShown())
TenUIOptionsFrame:Hide()
assert(wizard:IsShown())
buttons.Cooldowns.click();assert(page=="cdmbars"); TenUIOptionsFrame:Hide()
cvar=false;buttons.Back.click();buttons.Next.click();assert(buttons["Turn on Cooldown Manager"].visible ~= false)
buttons["Turn on Cooldown Manager"].click();assert(cvar)
buttons.Back.click();assert(hideMana.get()==false);buttons["Add to my HUD"].click()
assert(#rows.EssentialCooldowns.displayed==1 and backups==1)
spec={73,"Protection","",1,"TANK"}
handlers.PLAYER_SPECIALIZATION_CHANGED()
buttons["Add to my HUD"].click();assert(rows.EssentialCooldowns.displayed[2].id==2565 and backups==2)
spec={9999,"Unlisted","",1,"HEALER"};handlers.PLAYER_SPECIALIZATION_CHANGED()
buttons["Add to my HUD"].click();assert(rows.EssentialCooldowns.displayed[3].id==47536 and rows.EssentialCooldowns.displayed[4].id==11)
spec={};handlers.PLAYER_SPECIALIZATION_CHANGED();assert(buttons["Add to my HUD"].disabled)
buttons["Skip setup"].click();handlers.PLAYER_ENTERING_WORLD();assert(not wizard:IsShown())
ns.charDb={};handlers.PLAYER_ENTERING_WORLD();assert(wizard:IsShown())
print("PASS Quick Setup: per-character login, combat deferral, CDM layout picker and import, TenUI navigation, per-spec presets with defensive row and Mana hiding, role fallback, additive application and hidden auras")
