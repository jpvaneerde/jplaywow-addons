import os
ROOT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..')
import lupa.lua51 as L
lua=L.LuaRuntime()
load=lua.eval('function(code,name,ns) local f=assert(loadstring(code,name)); f("JPlayBags_Upgrades",ns) end')
d=ROOT+'/JPlayBags_Upgrades/'; ns=lua.table()
for f in ['Weights.lua','Score.lua']: load(open(d+f).read(),f,ns)
lua.globals().ns=ns
lua.execute(r'''
local function item(loc,cls,sub,stats) return {equipLoc=loc,classID=cls,subClassID=sub,stats=stats} end
-- armor type by class and level
assert(ns.ArmorType("WARRIOR",39)==3 and ns.ArmorType("WARRIOR",40)==4)
assert(ns.ArmorType("HUNTER",20)==2 and ns.ArmorType("HUNTER",40)==3)
assert(not ns.Allowed("WARRIOR",45,item("INVTYPE_CHEST",4,3)))
assert(ns.Allowed("WARRIOR",45,item("INVTYPE_CHEST",4,4)))
assert(ns.Allowed("WARRIOR",45,item("INVTYPE_CHEST",4,3),true))
assert(not ns.Allowed("HUNTER",20,item("INVTYPE_CHEST",4,3)))
assert(ns.Allowed("HUNTER",20,item("INVTYPE_CLOAK",4,1)))
assert(not ns.Allowed("HUNTER",20,item("INVTYPE_SHIELD",4,6)))
assert(not ns.Allowed("MAGE",20,item("INVTYPE_2HWEAPON",2,8)))
local s=ns.Stats({ITEM_MOD_CRIT_RATING_SHORT=14,ITEM_MOD_HIT_RATING_SHORT=10,ITEM_MOD_STRENGTH_SHORT=5},"WARRIOR")
assert(s.crit==1 and s.hit==1 and s.str==5)
local arms=ns.SPECS.WARRIOR[1]; local w=ns.Weights(arms,20)
local eq={}; for i=1,18 do eq[i]=false end
eq[5]=item("INVTYPE_CHEST",4,3,{str=5})
assert(ns.Compare(item("INVTYPE_CHEST",4,3,{str=8}),eq,w,"WARRIOR",20,arms,0))
assert(not ns.Compare(item("INVTYPE_CHEST",4,3,{str=3}),eq,w,"WARRIOR",20,arms,0))
-- rings: compare with the weaker one
eq[11]=item("INVTYPE_FINGER",4,0,{str=10}); eq[12]=item("INVTYPE_FINGER",4,0,{str=2})
assert(ns.Compare(item("INVTYPE_FINGER",4,0,{str=5}),eq,w,"WARRIOR",20,arms,0))
-- two-hander vs one-hander
eq[16]=item("INVTYPE_2HWEAPON",2,8,{dps=20})
assert(not ns.Compare(item("INVTYPE_WEAPON",2,7,{dps=30}),eq,w,"WARRIOR",30,arms,0))
assert(ns.Compare(item("INVTYPE_2HWEAPON",2,8,{dps=22}),eq,w,"WARRIOR",30,arms,0))
-- hunters care about ranged damage only
local bm=ns.SPECS.HUNTER[1]; local hw=ns.Weights(bm,20)
assert(ns.Score({dps=10},hw,"HUNTER",bm,16)==0 and ns.Score({dps=10},hw,"HUNTER",bm,18)==95)
-- hit above the cap is worth nothing
assert(ns.Score({hit=3},w,"WARRIOR",arms,5,0)==0)
for class,specs in pairs(ns.SPECS) do assert(specs[ns.LEVELING_SPEC[class]],class) end
''')
print('upgrade rules ok')
# load the whole companion against stubs
src=open(ROOT+'/tests/bags_window.py').read()
src=src.replace("print('smoke + ordering ok')",'''print('smoke + ordering ok')
u=lua.table()
lua.execute(r\'\'\'
function UnitClass() return "Warrior","WARRIOR" end
function UnitLevel() return 20 end
function GetCombatRatingBonus() return 0 end
function GetHitModifier() return 0 end
function GetSpellHitModifier() return 0 end
CR_HIT_MELEE,CR_HIT_SPELL,CR_HIT_RANGED=6,8,7
function GetInventoryItemLink(_,s) if s==5 then return "worn" end end
C_ClassTalents={GetActiveConfigID=function() return 1 end}
C_Traits={GetConfigInfo=function() return {treeIDs={1}} end,
 GetGroupDisplayInfoByTreeID=function() return {{groupID=3,orderIndex=3},{groupID=1,orderIndex=1},{groupID=2,orderIndex=2}} end,
 GetGroupCurrencyInfo=function() return {{traitNodeGroupID=2,currencyInfos={{spent=5}}}} end}
C_PlayerInfo={}
C_Item.GetItemStats=function(l) return {ITEM_MOD_STRENGTH_SHORT=(l=="worn") and 1 or 9} end
C_Item.GetItemInfoInstant=function() return 1,"","","INVTYPE_CHEST",1,4,3 end
C_Item.GetItemInfo=function() return "x","x",2,10,1 end
Enum.TooltipDataType={Item=0}
tips={}
TooltipDataProcessor={AddTooltipPostCall=function(_,f) tips[#tips+1]=f end}
C_Container.GetContainerItemInfo=function(b,s) if s==3 then return {itemID=99,quality=2,stackCount=1,hyperlink="|h[Chest]|h",iconFileID=1} end end
\'\'\')
before=lua.eval('#frames')
for f in ['Weights.lua','Score.lua','Upgrades.lua']:
    lua.eval('function(code,name,ns) local f=assert(loadstring(code,name)); f("JPlayBags_Upgrades",ns) end')(open(ROOT+'/JPlayBags_Upgrades/'+f).read(),f,u)
lua.execute(r\'\'\'
local up=frames[#frames]
CreateFrame("Frame","GroupLootFrame1"); GroupLootFrame1.IconFrame=CreateFrame("Frame"); GroupLootFrame1.shown=false
up.scripts.OnEvent(up,"ADDON_LOADED","JPlayBags_Upgrades"); up.scripts.OnEvent(up,"PLAYER_LOGIN")
ContainerFrameCombinedBags:Show(); flush()
assert(JPlayBagsItem0_3.JPlayUpgradeArrow and JPlayBagsItem0_3.JPlayUpgradeArrow.shown,"arrow shown")
SlashCmdList.JPLAYUPGRADES("")
assert(JPlayBagsUpgradeOptions.shown)
GameTooltip.GetItem=function() return "x","|h[Chest]|h" end
local lines={}; GameTooltip.AddLine=function(_,t) lines[#lines+1]=t end
GameTooltip.NumLines=function() return #lines end
GameTooltip.GetName=function() return "GameTooltip" end
GameTooltipTextLeft1=CreateFrame("x"); GameTooltipText=CreateFrame("x"); GameTooltipText.GetFont=function() return "f",12 end
CreateFont=function() return CreateFrame("font") end
tips[1](GameTooltip); assert(#lines==3 and lines[1]:find("^Fury: %+") and lines[2]:find("^Arms"),table.concat(lines,"|"))
-- loot roll popup, including an item above the character's level
GetLootRollItemLink=function() return "|h[Roll]|h" end
local roll=GroupLootFrame1; roll.rollID=7; roll:Show()
roll.scripts.OnShow(roll)
assert(#roll.JPlayTexts==3 and roll.IconFrame.JPlayUpgradeArrow.shown,"roll popup")
C_Item.GetItemInfo=function() return "x","x",2,10,35 end
up.scripts.OnEvent(up,"PLAYER_LEVEL_UP"); flush()
assert(#roll.JPlayTexts==4 and not roll.IconFrame.JPlayUpgradeArrow.shown,"level note")
lines={}; tips[1](GameTooltip); assert(lines[4]=="Usable at level 35",table.concat(lines,"|"))
local old=C_Item.GetItemStats
C_Item.GetItemStats=function(l) return {ITEM_MOD_STRENGTH_SHORT= l=="|h[Low]|h" and 1 or 10} end
GetInventoryItemLink=function(_,slot) if slot==5 then return "|h[Worn]|h" end end
up.scripts.OnEvent(up,"PLAYER_EQUIPMENT_CHANGED"); flush()
GameTooltip.GetItem=function() return "x","|h[Low]|h" end
lines={}; tips[1](GameTooltip); assert(lines[1]:find("Fury: |cffff2020%-90%%|r"),table.concat(lines,"|"))
print(table.concat(lines," / "))
C_Item.GetItemInfoInstant=function() return 1,"","","INVTYPE_CHEST",1,4,4 end
lines={}; tips[1](GameTooltip); assert(lines[1]=="Not your armor type" and #lines==1,table.concat(lines,"|"))
C_Item.GetItemInfoInstant=function() return 1,"","","INVTYPE_CHEST",1,4,3 end
for _,f in ipairs(frames) do if rawget(f,"parent")==JPlayBagsUpgradeOptions and f.scripts.OnClick then f.scripts.OnClick(f) end end
up.scripts.OnEvent(up,"PLAYER_EQUIPMENT_CHANGED"); flush()
\'\'\')
print('companion ok')''')
src=src.replace('if k=="CreateTexture" then','if k=="HookScript" then return function(s,n,f) s.scripts[n]=f end end\n    if k=="rollID" or k=="JPlayTexts" or k=="IconFrame" then return nil end\n    if k=="CreateTexture" then')
src=src.replace('if k=="text" or k=="category" then','if k=="text" or k=="category" or k=="JPlayUpgradeArrow" or k=="GetItem" then')
exec(compile(src,'bags_companion','exec'),{'__file__':os.path.join(ROOT,'tests','bags_window.py')})
