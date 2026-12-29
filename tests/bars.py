import os
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
import lupa.lua51 as L

lua = L.LuaRuntime()
lua.execute(r'''
local function obj()
  local o = {shown=true, alpha=1, w=45, h=45, scale=1, scripts={}, points={}}
  return setmetatable(o, {__index=function(t,k)
    if k=="SetAlpha" then return function(s,a) s.alpha=a end end
    if k=="SetShown" then return function(s,v) s.shown=v and true or false end end
    if k=="Show" then return function(s) s.shown=true end end
    if k=="Hide" then return function(s) s.shown=false end end
    if k=="IsShown" then return function(s) return s.shown end end
    if k=="SetPoint" then return function(s,...) s.points[#s.points+1]={...} end end
    if k=="ClearAllPoints" then return function(s) s.points={} end end
    if k=="SetSize" then return function(s,w,h) s.w,s.h=w,h end end
    if k=="GetWidth" then return function(s) return s.w end end
    if k=="GetHeight" then return function(s) return s.h end end
    if k=="GetScale" then return function(s) return s.scale end end
    if k=="GetEffectiveScale" then return function() return 1 end end
    if k=="SetScript" then return function(s,n,f) s.scripts[n]=f end end
    if k=="CreateTexture" or k=="CreateFontString" then return function() return obj() end end
    if k:match("^%u") then return function() end end
  end})
end
OBJ = obj
COMBAT = false
function InCombatLockdown() return COMBAT end
function GetPhysicalScreenSize() return 1366, 768 end
function hooksecurefunc(o,name,hook)
  local old = o[name]
  o[name] = function(...) old(...) hook(...) end
end
FRAMES = {}
function CreateFrame() local f = obj() FRAMES[#FRAMES+1] = f return f end
UIParent, UISpecialFrames, SlashCmdList, tinsert = obj(), {}, {}, table.insert
local pool = { EnumerateActive = function() return function() end end }
local function bar(n, rows, horizontal)
  local b = obj()
  b.numRows, b.isHorizontal, b.addButtonsToRight, b.addButtonsToTop = rows, horizontal, true, false
  b.buttonPadding, b.minButtonPadding = 4, 2
  b.actionButtons, b.shownButtonContainers = {}, {}
  b.Layout = function() end
  for i=1,n do
    local button = obj()
    for _, key in ipairs({"icon","IconMask","NormalTexture","PushedTexture","HighlightTexture","CheckedTexture",
      "SlotArt","SlotBackground","cooldown","chargeCooldown","lossOfControlCooldown","HotKey","Name"}) do
      button[key] = obj()
    end
    button.UpdateButtonArt = function() end
    b.actionButtons[i] = button
    b.shownButtonContainers[i] = obj()
  end
  return b
end
MainActionBar = bar(12, 2, true)
MainActionBar.BorderArt, MainActionBar.EndCaps, MainActionBar.ActionBarPageNumber = obj(), obj(), obj()
MainActionBar.HorizontalDividersPool, MainActionBar.VerticalDividersPool = pool, pool
MainActionBar.UpdateDividers = function() end
MultiBarRight = bar(12, 1, false)
''')
load = lua.eval('function(code,name,ns) local f=assert(loadstring(code,name)); f("JPlayBars",ns) end')
ns = lua.table()
for f in ('Core.lua', 'Options.lua'):
    load(open(f'{ROOT}/JPlayBars/{f}').read(), f, ns)
g = lua.globals()
events = g.FRAMES[1]
fire = lambda e: events.scripts['OnEvent'](events, e)
fire('PLAYER_LOGIN')

def at(bar, i):
    point = list(bar.shownButtonContainers[i].points[1].values())
    return point[0], round(point[3], 3), round(point[4], 3)

main, side = g.MainActionBar, g.MultiBarRight
assert at(main, 1) == ('TOPLEFT', 0, 0) and at(main, 2) == ('TOPLEFT', 47, 0) and at(main, 7) == ('TOPLEFT', 0, -47)
assert (main.w, main.h) == (6 * 45 + 5 * 2, 2 * 45 + 2)
assert at(side, 2) == ('TOPLEFT', 0, -47) and (side.w, side.h) == (45, 12 * 45 + 11 * 2)
assert main.BorderArt.alpha == 0 and main.EndCaps.alpha == 0
button = main.actionButtons[1]
assert button.NormalTexture.alpha == 0 and button.HotKey.alpha == 1

# a half-size bar still gets the same gap on screen
for i in range(1, 13):
    main.shownButtonContainers[i].scale = 0.5
main.Layout(main)
assert at(main, 2) == ('TOPLEFT', 49, 0) and main.w == 6 * 22.5 + 5 * 2

# nothing moves during combat, it catches up afterwards
g.COMBAT = True
ns.db.spacing = 10
main.Layout(main)
assert at(main, 2) == ('TOPLEFT', 49, 0)
g.COMBAT = False
fire('PLAYER_REGEN_ENABLED')
assert at(main, 2) == ('TOPLEFT', 65, 0)

# back to Edit Mode's own spacing
ns.db.spacing = -1
ns.Apply()
assert at(main, 2) == ('TOPLEFT', 53, 0) and main.jpbSpaced is None

ns.db.hideArt, ns.db.hideKeys, ns.db.border = False, True, 1
ns.Apply()
assert main.BorderArt.alpha == 1 and button.HotKey.alpha == 0
g.SlashCmdList.JPLAYBARS()
print('bars ok')
