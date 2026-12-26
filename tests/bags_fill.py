import os
ROOT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..')
from lupa.lua51 import LuaRuntime
lua=LuaRuntime(unpack_returned_tuples=True)
run=lua.eval('function(src,ns) assert(loadstring(src,"Fill.lua"))("JPlayBags",ns) end')
ns=lua.table()
lua.execute(r'''
Enum={BagIndex={ReagentBag=5}}; NUM_BAG_SLOTS=4
local function band(a,b) local r,v=0,1 while a>0 and b>0 do if a%2==1 and b%2==1 then r=r+v end a,b,v=math.floor(a/2),math.floor(b/2),v*2 end return r end
bit={band=band}
combat=false; cursor=nil; queue={}
InCombatLockdown=function() return combat end
GetCursorInfo=function() return cursor and "item" end
ClearCursor=function() cursor=nil end
-- 1 cloth (reagent), 2 herb (reagent + herb family), 3 sword, 4 herb that is not a reagent
items={[1]={20,"",true,0},[2]={20,"",true,32},[3]={1,"INVTYPE_WEAPON",false,0},[4]={20,"",false,32}}
size={[0]=16,[1]=4,[2]=0,[3]=0,[4]=0,[5]=3}; fam={[1]=32}
bags={[0]={},[1]={},[2]={},[3]={},[4]={},[5]={}}
C_Container={
 GetContainerNumSlots=function(b) return size[b] end,
 GetContainerNumFreeSlots=function(b) return 0, fam[b] or 0 end,
 GetContainerItemInfo=function(b,s) local i=bags[b][s]; return i and {itemID=i[1],stackCount=i[2]} end,
 PickupContainerItem=function(b,s)
  if not cursor then cursor={b=b,s=s} return end
  local from=bags[cursor.b][cursor.s]; local to=bags[b][s]
  if not to then bags[b][s]=from; bags[cursor.b][cursor.s]=nil
  else local n=math.min(from[2], items[to[1]][1]-to[2]); to[2]=to[2]+n; from[2]=from[2]-n
    if from[2]==0 then bags[cursor.b][cursor.s]=nil end end
  cursor=nil
 end}
C_Item={GetItemInfo=function(id) local i=items[id]; return "n","l",1,1,1,"t","s",i[1],i[2],1,1,0,0,0,0,nil,i[3] end,
 GetItemFamily=function(id) return items[id][4] end}
C_Timer={After=function(_,f) queue[#queue+1]=f end}
CreateFrame=function() return {RegisterEvent=function() end,SetScript=function(self,_,f) self.on=f end} end
function flush() while #queue>0 do table.remove(queue,1)() end end
''')
run(open(ROOT+'/JPlayBags/Fill.lua').read(),ns)
lua.globals().ns=ns
lua.execute(r'''
ns.db={fillSpecial=true}
local function pass() ns.fillEvents.on(); flush() end
bags[5][1]={1,15}
bags[0][1]={1,10}; bags[0][2]={2,5}; bags[0][3]={3,1}; bags[0][4]={4,7}
combat=true; pass(); assert(bags[0][1], "no moves in combat"); combat=false
TradeFrame={IsShown=function() return true end}; pass(); assert(bags[0][1], "no moves while trading"); TradeFrame=nil
pass(); pass()
assert(bags[5][1][2]==20, "stack topped up")
local left=0; for s=2,3 do local i=bags[5][s]; if i and i[1]==1 then left=i[2] end end
assert(left==5, "rest of the cloth into an empty reagent slot")
assert(not bags[0][1], "cloth gone from backpack")
assert(bags[1][1][1]==4, "a herb that is no reagent goes to the herb bag")
bags[0][6]={2,20}; pass(); pass(); assert(bags[1][2] and bags[1][2][1]==2, "full reagent bag overflows into the herb bag")
assert(not bags[0][2] and not bags[0][4])
assert(bags[0][3], "sword stays")
ns.db.fillSpecial=false; bags[0][5]={2,1}; pass(); assert(bags[0][5], "off")
''')
print("fill ok")
