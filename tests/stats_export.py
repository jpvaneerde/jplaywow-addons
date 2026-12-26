import os
ROOT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..')
import json
from lupa.lua51 import LuaRuntime
lua=LuaRuntime(unpack_returned_tuples=True)
lua.execute(r'''
SlashCmdList={}; UISpecialFrames={}; tinsert=table.insert
text=nil
local function frame() return setmetatable({}, {__index=function(t,k)
  if k=="SetText" then return function(_,s) if s:sub(1,1)=="{" then text=s end end end
  if k=="CreateFontString" then return function() return frame() end end
  return function() end end}) end
CreateFrame=function() return frame() end
InCombatLockdown=function() return false end
UnitClass=function() return "Warrior","WARRIOR" end; UnitRace=function() return "Night Elf","NightElf" end
UnitName=function() return 'Te"st' end; UnitLevel=function() return 20 end
GetBuildInfo=function() return "1.60.1","71619" end
C_ClassTalents={GetActiveConfigID=function() return 1 end}
C_Traits={GetConfigInfo=function() return {treeIDs={9}} end, GetTreeNodes=function() return {1,2} end,
 GetNodeInfo=function(_,n) return {currentRank=n==1 and 3 or 0, activeEntry={entryID=n}} end,
 GetEntryInfo=function() return {definitionID=5} end, GetDefinitionInfo=function() return {spellID=12} end}
C_Spell={GetSpellName=function() return "Improved Rend" end}
GetInventoryItemLink=function(_,s) if s==16 then return "|Hitem:100:|h[Axe]|h" end if s==17 then return "|Hitem:101:|h[Wall]|h" end end
C_Item={GetItemStats=function(l) if l:find("Axe") then return {ITEM_MOD_STRENGTH_SHORT=5, ITEM_MOD_CRIT_RATING_SHORT=14} end return {RESISTANCE0_NAME=400, ITEM_MOD_BLOCK_VALUE_SHORT=9} end,
 GetItemInfoInstant=function(l) if l:find("Axe") then return 100,"","","INVTYPE_2HWEAPON",1,2,1 end return 101,"","","INVTYPE_SHIELD",1,4,6 end}
C_TooltipInfo={GetInventoryItem=function() return {lines={{leftText="40 - 61 Damage",rightText="Speed 3.50"}}} end}
UnitStat=function(_,i) return 0, 10*i end; UnitArmor=function() return 0,500 end
UnitAttackPower=function() return 100,10,-2 end; UnitRangedAttackPower=function() return 50,0,0 end
GetCritChance=function() return 5.25 end; GetRangedCritChance=function() return 4 end; GetSpellCritChance=function() return 0 end
UnitHealthMax=function() return 900 end; UnitPowerMax=function() return 0 end
''')
lua.execute(open(ROOT+'/JplayWowFStats/Export.lua').read())
lua.execute('SlashCmdList.JPLAYWOWFSTATS("")')
d=json.loads(lua.globals().text)
assert d['talents']==[{'name':'Improved Rend','rank':3,'spell':12}], d['talents']
assert d['weapons']['mh']=={'type':'axe2h','min':40,'max':61,'speed':3.5}, d['weapons']
assert d['gear']=={'str':5,'crit_rating':14} and d['shield']=={'armor':400,'block_value':9}
assert d['sheet']['attack_power']==108 and d['name']=='Te"st'
print("addon export ok")

# --- minimap button
lua.execute(r'''
Minimap={GetWidth=function() return 140 end, GetCenter=function() return 0,0 end, GetEffectiveScale=function() return 1 end}
GameTooltip={SetOwner=function() end, AddLine=function() end, Show=function() end, Hide=function() end}
made={}
CreateFrame=function(kind,name)
  local f={scripts={},shown=true}
  setmetatable(f,{__index=function(_,k)
    if k=="SetScript" then return function(self,n,fn) self.scripts[n]=fn end end
    if k=="Show" then return function(self) self.shown=true end end
    if k=="Hide" then return function(self) self.shown=false end end
    if k=="SetShown" then return function(self,v) self.shown=v end end
    if k=="SetPoint" then return function(self,...) self.point={...} end end
    if k=="CreateTexture" or k=="CreateFontString" then return function() return CreateFrame() end end
    return function() end end})
  made[#made+1]=f; if name then made[name]=f end
  return f
end
''')
lua.execute(open(ROOT+'/JplayWowFStats/Minimap.lua').read())
lua.execute(r'''
for _,f in ipairs(made) do if f.scripts.OnEvent then f.scripts.OnEvent(f,"PLAYER_LOGIN") end end
local b=made.JplayWowFStatsMinimapButton
assert(b and b.shown and b.point)
text=nil
local exported=false
local old=made.JplayWowFStatsWindow
b.scripts.OnClick(b)
SlashCmdList.JPLAYWOWFSTATS("minimap"); assert(not b.shown and JplayWowFStatsDB.minimapHidden)
SlashCmdList.JPLAYWOWFSTATS("minimap"); assert(b.shown and not JplayWowFStatsDB.minimapHidden)
GetCursorPosition=function() return 0,100 end
b.scripts.OnDragStart(b); b.scripts.OnUpdate(b); b.scripts.OnDragStop(b)
assert(math.abs(JplayWowFStatsDB.minimapAngle-90)<0.01 and b.scripts.OnUpdate==nil)
''')
print("minimap ok")
