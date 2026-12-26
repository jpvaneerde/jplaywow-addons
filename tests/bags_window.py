import os
ROOT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..')
import lupa.lua51 as L, random
lua=L.LuaRuntime()
src=lambda f:open(ROOT+'/JPlayBags/'+f).read()
load=lua.eval('function(code,name,ns) local f=assert(loadstring(code,name)); f("JPlayBags",ns) end')
ns=lua.table()
load(src('Layout.lua'),'Layout',ns)
# --- layout properties on random bags
corners=['TOP','BOTTOM','NONE']
for trial in range(3000):
    n=random.randint(1,100); cols=random.randint(6,10)
    slots=lua.table()
    for i in range(n):
        e=lua.table(bag=i//16,slot=i%16+1)
        if random.random()<.7:
            e.itemID=random.choice([6948,2901,100,101,102]); e.quality=random.randint(0,5); e.classID=random.choice([0,2,7,12,15]); e.subClassID=0; e.name='x'
        slots[i+1]=e
    pos=lua.table(**{c:random.choice(corners) for c in ['hearth','tools','quest','reagent','grey','white']})
    placed,rows=ns.Arrange(slots,cols,pos,lua.table(),random.random()<.5)
    p=list(placed.values())
    cells={(x.row,x.col) for x in p}
    assert len(p)==n and len(cells)==n and len({(x.slot.bag,x.slot.slot) for x in p})==n
    assert all(0<=r<rows and 0<=c<cols for r,c in cells)
# hearthstone lands in each requested corner, even with a partial last row
for corner,exp in [('TOP',(0,0)),('BOTTOM',(2,5))]:
    slots=lua.table(*[lua.table(bag=0,slot=i+1) for i in range(16)])
    slots[7].itemID=6948; slots[7].quality=1
    placed,rows=ns.Arrange(slots,6,lua.table(hearth=corner),lua.table(),True)
    got=[(x.row,x.col) for x in placed.values() if x.slot.itemID]
    assert got==[exp],(corner,got)
for i in (279956,279981,4471): assert ns.Categorize(lua.table(itemID=i,classID=7,quality=1))=='camp'
assert ns.Categorize(lua.table(itemID=118,classID=0,quality=1))=='food'
print('layout ok')

# --- smoke test of the whole addon against a stub game client
lua.execute(r'''
local function stub()
  local o={shown=true,id=0,scripts={}}
  return setmetatable(o,{__index=function(t,k)
    if k=="Show" then return function(s) s.shown=true end end
    if k=="Hide" then return function(s) s.shown=false end end
    if k=="SetShown" then return function(s,v) s.shown=v and true or false end end
    if k=="IsShown" then return function(s) return s.shown end end
    if k=="SetID" then return function(s,v) s.id=v end end
    if k=="GetID" then return function(s) return s.id end end
    if k=="SetParent" then return function(s,p) s.parent=p end end
    if k=="GetParent" then return function(s) return s.parent end end
    if k=="SetScript" then return function(s,n,f) s.scripts[n]=f end end
    if k=="CreateTexture" then return function() return stub() end end
    if k=="GetFrameLevel" then return function() return 1 end end
    if k=="GetEffectiveScale" then return function() return 1 end end
    if k=="IsMouseOver" then return function(s) return s==DROPZONE end end
    if k=="GetCenter" then return function() return 0,100 end end
    if k=="text" or k=="category" then return nil end
    if k=="CreateFontString" then return function() return stub() end end
    if k=="GetChecked" then return function() return true end end
    if k=="labels" or k=="free" or k=="money" then return nil end
    if type(k)=="string" and k:match("^[A-Z]") then return function() end end
  end})
end
frames={}
function CreateFrame(kind,name,parent) local f=stub(); f.parent=parent; frames[#frames+1]=f; if name then _G[name]=f end return f end
UIParent=stub(); GameTooltip=stub(); UISpecialFrames={}; tinsert=table.insert
ContainerFrameCombinedBags=stub(); ContainerFrameCombinedBags.shown=false
NUM_CONTAINER_FRAMES=0; NUM_BAG_SLOTS=4; NUM_TOTAL_EQUIPPED_BAG_SLOTS=5
Enum={BagIndex={Keyring=-1,ReagentBag=5}}
SIZES={[-1]=4,[0]=16,[1]=6,[2]=8,[3]=10,[4]=0,[5]=0}
sorted=0
C_Container={
 GetContainerNumSlots=function(b) return SIZES[b] end,
 GetContainerNumFreeSlots=function(b) return 1, b==1 and 1 or 0 end,
 GetContainerItemInfo=function(b,s) if s==3 then return {itemID=6948,quality=1,stackCount=1,hyperlink="|h[Hearthstone]|h",iconFileID=1} end end,
 GetContainerItemQuestInfo=function() return {isQuestItem=false} end,
 SortBags=function() sorted=sorted+1 end,
}
C_Item={GetItemInfoInstant=function() return 1,"","","",1,15,0 end, GetItemInfo=function() return nil end}
timers={}
C_Timer={After=function(_,f) timers[#timers+1]=f end}
function hooksecurefunc(o,n,f) local orig=o[n]; rawset(o,n,function(...) orig(...); f(...) end) end
function InCombatLockdown() return false end
function GetTime() return 100 end
function GetCursorPosition() return 0,0 end
function GetMoney() return 1 end
function GetMoneyString() return "1c" end
function ClearItemButtonOverlay() end
function SetItemButtonQuality() end
function SetItemButtonCount() end
function SetItemButtonDesaturated() end
function CloseAllBags() ContainerFrameCombinedBags:Hide() end
SlashCmdList={}
GetCursorInfo=function() end; ClearCursor=function() end
function flush() local t=timers; timers={}; for _,f in ipairs(t) do f() end end
''')
ns=lua.table()
for f in ['Layout.lua','Core.lua','Fill.lua','Options.lua']: load(src(f),f,ns)
lua.execute(r'''
ev=nil; for _,f in ipairs(frames) do if f.scripts.OnEvent and not ev then ev=f end end
local fire=function(...) ev.scripts.OnEvent(ev,...) end
fire("ADDON_LOADED","JPlayBags"); fire("PLAYER_LOGIN")
ContainerFrameCombinedBags:Show(); flush(); assert(JPlayBagsFrame.shown,"window opens")
assert(JPlayBagsItem0_3.shown and JPlayBagsItem1_1.shown)
fire("BAG_UPDATE_DELAYED"); fire("ITEM_LOCK_CHANGED")
SlashCmdList.JPLAYBAGS(""); SlashCmdList.JPLAYBAGS("set tools |Hitem:5956|h[Hammer]|h")
SlashCmdList.JPLAYBAGS("columns 8"); SlashCmdList.JPLAYBAGS("scale 0.9"); SlashCmdList.JPLAYBAGS("reset")
for _,f in ipairs(frames) do if f.scripts.OnClick then f.scripts.OnClick(f) end end
flush()
ContainerFrameCombinedBags:Show(); flush(); ContainerFrameCombinedBags:Hide(); flush(); assert(not JPlayBagsFrame.shown,"window closes")
''')
lua.execute(r'''
SlashCmdList.JPLAYBAGS("")
local chipsSeen,boxes=0,{}
for _,f in ipairs(frames) do if f.scripts.OnDragStop and rawget(f,"category") then chipsSeen=chipsSeen+1 end if rawget(f,"parent")==JPlayBagsOptions then boxes[#boxes+1]=f end end
assert(chipsSeen==12)
for _,z in ipairs(boxes) do DROPZONE=z; for _,f in ipairs(frames) do if rawget(f,"category") then f.scripts.OnDragStop(f) end end end
assert(#JPlayBagsDB.order==12)
''')
# ordering: number 1 is furthest to its end
T=lambda *a: lua.table(*a)
order=ns.CleanOrder(T('grey','bogus','grey')); assert list(order.values())[0]=='grey' and len(order)==12
pos=lua.table(hearth='TOP',tools='BOTTOM',quest='NONE',reagent='BOTTOM',grey='BOTTOM',white='NONE',epic='NONE')
for idx,want in [(1,0),(2,1),(3,2),(4,3),(99,3)]:
    ns.MoveCategory(order,pos,'white','BOTTOM',idx)
    got=list(ns.InCorner(order,pos,'BOTTOM').values()); assert got.index('white')==want,(idx,got); assert len(order)==12
ns.MoveCategory(order,pos,'epic','BOTTOM',1)
slots=lua.table(*[lua.table(bag=0,slot=i+1) for i in range(12)])
slots[1].itemID=3; slots[1].quality=4; slots[1].classID=4; slots[2].itemID=4; slots[2].quality=0
placed,_=ns.Arrange(slots,6,pos,lua.table(),True,order)
at={x.slot.itemID:(x.row,x.col) for x in placed.values() if x.slot.itemID}
assert at[3]==(1,5) and at[4]==(1,4),at
for q,name in enumerate(['grey','white','green','blue','epic','legendary']):
    assert ns.Categorize(lua.table(itemID=50,classID=4,quality=q))==name
# old four-corner settings
order=ns.CleanOrder(None)
pos=lua.table(hearth='TOPLEFT',tools='TOPRIGHT',food='BOTTOMLEFT',grey='BOTTOMRIGHT',white='NONE')
ns.Migrate(order,pos)
assert list(ns.InCorner(order,pos,'TOP').values())==['hearth','tools']
assert list(ns.InCorner(order,pos,'BOTTOM').values())==['grey','food'] and len(order)==12
print('smoke + ordering ok')
lua.execute(r'''
local f=JPlayBagsOptions
for i=1,20 do f.wider.scripts.OnClick() end
assert(JPlayBagsDB.columns==16, "max width "..tostring(JPlayBagsDB.columns))
for i=1,20 do f.narrower.scripts.OnClick() end
assert(JPlayBagsDB.columns==6, "min width")
''')
print("width control ok")
