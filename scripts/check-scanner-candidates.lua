-- Exercise the production scanner with a base/override pair and a future spell.
Enum = { SpellBookSpellBank = {Player = 0}, SpellBookItemType = {Spell = 1, FutureSpell = 2},
    SpellBookSkillLineIndex = {General = 1, Class = 2, MainSpec = 3} }
GetTime = os.clock
date = os.date
InCombatLockdown = function() return false end
issecretvalue = function() return false end
unpack = unpack or table.unpack
wipe = function(t) for k in pairs(t) do t[k] = nil end end
local slots = {{1,20577}, {1,8000,8001}, {2,8002}, {1,9000}, {1,10000}}
local lines = {
    {itemIndexOffset=0, numSpellBookItems=1},
    {itemIndexOffset=1, numSpellBookItems=2},
    {itemIndexOffset=3, numSpellBookItems=1, specID=267},
    {itemIndexOffset=4, numSpellBookItems=1, offSpecID=266},
}
C_SpellBook = {
    GetNumSpellBookSkillLines = function() return #lines end,
    GetSpellBookSkillLineInfo = function(i) return lines[i] end,
    GetSpellBookItemType = function(i) return unpack(slots[i]) end,
    FindSpellBookSlotForSpell = function(id) if id == 9001 then return 4,0 end end,
    GetSpellBookItemInfo = function() return {skillLineIndex=3} end,
}
C_Spell = {IsSpellKnown=function() return false end, GetSpellName=tostring}
local rows = {EssentialCooldowns={candidates={{type="spell", id=8001}, {type="spell", id=9001}}}}
local ns = {RegisterEvent=function() end, Fire=function() end, Bars={
    EntryKey=function(e) return e.id end, GetCurrentRows=function() return rows end}}
assert(loadfile("TenUI/Modules/Scanner.lua"))("TenUI", ns)
local s=ns.Scanner
assert(s:ScanSpellBook())
assert(s:GetSpellCategory(20577)=="racial" and s:GetSpellCategory(8000)=="class")
assert(s:GetSpellCategory(8001)=="class" and s:GetSpellCategory(9001)=="spec")
assert(s.IsCandidateKnown(8000) and s.IsCandidateKnown(8001) and s.IsCandidateKnown(9001))
assert(not s.IsCandidateKnown(8002) and not s.IsCandidateKnown(10000))
assert(#s:GetCandidates("EssentialCooldowns",{knownOnly=true})==4)
assert(#s:GetCandidates("EssentialCooldowns")==5)
assert(#s:GetCandidates("EssentialCooldowns",{sourceTag="spellbook"})==4)
print("Scanner candidate grouping and filters OK")
