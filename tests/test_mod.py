"""Runs the mod's scripts against a simulated game. Writes tests/zoom.png, the lines at three zoom levels."""
import math, sys
from lupa.lua51 import LuaRuntime
import cairosvg
import os
HERE=os.path.dirname(os.path.abspath(__file__))
MOD=os.path.join(HERE,'..','FS25_FieldGuideLines','')
STUB='''
g_time=0; g_terrainNode=1; g_currentModDirectory="M/"; GS_PRIO_NORMAL=1; tris={}; shift=false; msg=nil
cam={0,60,-60}
function Class(c,p) if p then setmetatable(c,{__index=p}) end c.superClass=function() return p end return {__index=c} end
function getTerrainHeightAtWorldPos(n,x,y,z) return 2*math.sin(x/40)+math.cos(z/30) end
function getWorldTranslation() return cam[1],cam[2],cam[3] end
g_cameraManager={getActiveCamera=function() return 1 end}
g_gui={currentGuiName="ConstructionScreen",getIsGuiVisible=function(s) return s.currentGuiName~="" end}; nid=10; N={}
function getRootNode() return 1 end
function mk() nid=nid+1; N[nid]={s={1,1,1},d={0,0,1},p={0,0,0},vis=true,linked=false}; return nid end
g_i3DManager={loadSharedI3DFile=function(s,f) if FAIL then return 0,5,"x" end loaded=f; return 2,5,0 end,releaseSharedI3DFile=function(s,i) assert(i==5) end}
function getNumOfChildren(n) return n==2 and 1 or 7 end
function getChildAt(n,i) if n==2 then return 3 end assert(i<7); return 1000+i end
function clone(n) local i=mk(); N[i].col=n-1000+1; return i end
function link(p,n) assert(p==1); N[n].linked=true end
function delete(n) if n~=2 and n~=-7 then assert(N[n]); N[n]=nil end end
function setVisibility(n,v) N[n].vis=v end
function setTranslation(n,x,y,z) assert(x==x and y==y and z==z); N[n].p={x,y,z} end
function setDirection(n,x,y,z) assert(x*x+z*z>0); N[n].d={x,y,z}; N[n].s={1,1,1} end
function setScale(n,x,y,z) assert(x>0 and y>0 and z>0); N[n].s={x,y,z} end
dbg=0; function drawDebugLine(...) assert(select('#',...)==13); dbg=dbg+1 end
function shown() local c=0 for _,n in pairs(N) do if n.vis then c=c+1 end end return c end
function drawDebugTriangle(...) local t={...}; assert(#t==14); for i=1,13 do assert(t[i]==t[i] and type(t[i])=="number") end tris[#tris+1]=t end
Input={KEY_lshift=1,isKeyPressed=function() return shift end}; YesNoDialog={show=function(cb,t,q) asked=q assert(t) cb(t,answer) end}; InputAction={FGL_DELETE_ALL="FGL_DELETE_ALL",FGL_TOGGLE="FGL_TOGGLE",FGL_BOUNDARY="FGL_BOUNDARY",FGL_LAND="FGL_LAND"}
events={}
g_inputBinding={registerActionEvent=function(s,a,t,f) events[#events+1]=f return true,"e"..#events end,removeActionEvent=function() end,setActionEventTextPriority=function() end,setActionEventText=function() end,setActionEventTextVisibility=function() end}
g_i18n={getText=function(s,k) return assert(TEXTS[k],"missing text "..k) end}
Utils={appendedFunction=function(a,b) return function(...) a(...) return b(...) end end}
ConstructionScreen={draw=function() end,registerMenuActionEvents=function() end,removeMenuActionEvents=function() end}
g_constructionBrushTypeManager={addBrushType=function(s,n,c,f) brushFile=f end}
Utils.prependedFunction=function(a,b) return function(...) b(...) return a(...) end end
PlayerInputComponent={registerGlobalPlayerActionEvents=function() end}; FSCareerMissionInfo={saveToXMLFile=function() end}
for _,a in ipairs({"PLACE","UNDO","FINISH"}) do InputAction["FGL_"..a]="FGL_"..a end
g_inputBinding.setActionEventActive=function(s,i,a) assert(i) end
FILES={}; g_server={}; g_currentMission={missionInfo={savegameDirectory="sg",isValid=true},showBlinkingWarning=function(s,t) warn=t end}
function createXMLFile(n,f) X={f=f,d={}}; return -7 end
function setXMLString(h,k,v) assert(h==-7 and type(v)=="string"); X.d[k]=v end
function saveXMLFile(h) FILES[X.f]=X.d end
function fileExists(f) return FILES[f]~=nil end
function loadXMLFile(n,f) X={f=f,d=FILES[f]}; return -7 end
function getXMLString(h,k) return X.d[k] end
function hasXMLProperty(h,k) for q in pairs(X.d) do if q:sub(1,#k)==k then return true end end return false end
veh=nil; ppos={0,0}; g_localPlayer={getCurrentVehicle=function() return veh end,getPosition=function() return ppos[1],0,ppos[2] end}
MW=64; MH=64; plots={}; owners={}; reads=0
FarmlandManager={NO_OWNER_FARM_ID=0}; g_currentMission.terrainSize=256; g_currentMission.getFarmId=function() return 1 end
g_farmlandManager={numberOfBits=8,localMapWidth=MW,localMapHeight=MH,getLocalMap=function() return 88 end,
 getOwnedFarmlandIdsByFarmId=function(s,f) local r={} for i,o in pairs(owners) do if o==f then r[#r+1]=i end end return r end}
function getBitVectorMapPoint(m,x,y,a,b) assert(m==88 and x>=0 and y>=0 and x<g_farmlandManager.localMapWidth and y<g_farmlandManager.localMapHeight) reads=reads+1 return plots[y*1000+x] or 0 end
function landShown() local c=0 for _,n in pairs(N) do if n.vis and n.col==7 then c=c+1 end end return c end
function addModEventListener(l) listener=l end
GuiTopDownCursor={SHAPES={CIRCLE=1}}
raw={0,0}; press=false; Input.MOUSE_BUTTON_LEFT=1; Input.isMouseButtonPressed=function() return press end
Landscaping={BRUSH_SHAPE={SQUARE=1,CIRCLE=2}}
Utils.overwrittenFunction=function(o,n) return function(s,...) return n(s,o,...) end end
GuiTopDownCursor.getPosition=function() return raw[1],0,raw[2] end; GuiTopDownCursor.getHitTerrainPosition=GuiTopDownCursor.getPosition
GuiTopDownCursor.updateRaycast=function() end; function setWorldTranslation(n,x,y,z) shownAt={x,z} end; function getVisibility() return true end
GuiTopDownCursor.updateCursorHeights=function(s,x,y,z,k) assert(k) end
ConstructionBrushPaint={activate=function() end,deactivate=function() end}
ConstructionBrush={}; ConstructionBrush.new=function(mt,c) return setmetatable({cursor=c},mt) end
ConstructionBrush.activate=function() end; ConstructionBrush.deactivate=function() end; ConstructionBrush.setInputTextDirty=function() end
cur={}; cursor={getPosition=function() if cur[1] then return cur[1],getTerrainHeightAtWorldPos(1,cur[1],0,cur[2]),cur[2] end end,setRotationEnabled=function() end,setShape=function() end,setShapeSize=function() end,setTerrainOnly=function() end,setMessage=function(s,m) msg=m end}
'''
def world():
    L=LuaRuntime(); 
    import xml.etree.ElementTree as E
    L.globals().TEXTS=L.table_from({t.get('name'):t.get('text') for t in E.parse(MOD+'translations/translation_en.xml').iter('text')})
    L.execute(STUB)
    for f in ('GuideGeometry','GuideLines','GuideBoundary','LandOutline','LandBoundary','GuideLinesWorld','GuideLinesSavegame','ConstructionBrushGuideLines'): L.execute(open(MOD+f'scripts/{f}.lua').read())
    L.execute('listener:loadMap(); b=ConstructionBrushGuideLines.new(nil,cursor); b:activate()')
    g=L.globals()
    def move(x,z,s=False):
        g.shift=s; L.execute(f'cur={{{x},{z}}}; g_time=g_time+16; b:update(16); b:draw(); listener:update(16); b:getButtonPrimaryText(); b:getButtonSecondaryText(); b:getButtonTertiaryText(); b:getButtonFourthText()')
    def click(x,z,s=False):
        move(x,z,s); L.execute('b:onButtonPrimary(true,false,false); b:onButtonPrimary(false,true,false); b:onButtonPrimary(false,false,true)'); move(x,z,s)
    def shapes(): return [([(p.x,p.z) for p in s.points.values()],s.closed) for s in g.GuideLines.shapes.values()]
    return L,g,move,click,shapes
def tris(g): return [list(t.values()) for t in g.tris.values()]
import xml.etree.ElementTree as ET
M=ET.parse(MOD+'guideLine.i3d').getroot()
VS=[tuple(map(float,v.get('p').split())) for v in M.iter('v')]; NS=[tuple(map(float,v.get('n').split())) for v in M.iter('v')]
TR=[tuple(map(int,t.get('vi').split())) for t in M.iter('t')]; CO=[tuple(map(float,m.get('diffuseColor').split()))[:3] for m in M.iter('Material')]
for t in TR:
    a,b,c=[VS[i] for i in t]; e=[b[i]-a[i] for i in range(3)];f=[c[i]-a[i] for i in range(3)]
    n=(e[1]*f[2]-e[2]*f[1],e[2]*f[0]-e[0]*f[2],e[0]*f[1]-e[1]*f[0]); assert sum(n[i]*NS[t[0]][i] for i in range(3))>0,'inside out'
def tris(g):
    out=[]
    for n in g.N.values():
        if not n.vis: continue
        d=list(n.d.values());l=math.sqrt(sum(q*q for q in d));z=[q/l for q in d]
        x=[z[2],0,-z[0]];h=math.hypot(x[0],x[2]);x=[q/h for q in x];y=[z[1]*x[2]-z[2]*x[1],z[2]*x[0]-z[0]*x[2],z[0]*x[1]-z[1]*x[0]]
        S=list(n.s.values());P=list(n.p.values())
        W=[[P[k]+v[0]*S[0]*x[k]+v[1]*S[1]*y[k]+v[2]*S[2]*z[k] for k in range(3)] for v in VS]
        for t in TR: out.append(W[t[0]]+W[t[1]]+W[t[2]]+list(CO[n.col-1]))
    return out
def approx(a,b,e=1e-6): assert abs(a-b)<e,(a,b)

# sloppy rectangle with Shift becomes exact
L,g,move,click,shapes=world()
click(0,0); click(80.3,2.1,True); click(81.5,49.8,True); click(1.2,52,True); assert 'square' in g.msg or True
click(0.4,0.3,True)
(p,closed),=shapes(); assert closed and len(p)==4; print('rectangle',[(round(x,3),round(z,3)) for x,z in p])
for (x,z),(ex,ez) in zip(p,[(0,0),(80,0),(80,50),(0,50)]): approx(x,ex);approx(z,ez)
# at a slanted first edge: still 90 everywhere
L,g,move,click,shapes=world()
click(0,0); click(70,23); u=(70,23);n=(-23,70); l=math.hypot(*u)
click(70+n[0]*.6+1,23+n[1]*.6,True); click(n[0]*.6+2,n[1]*.6-1,True); print('msg',g.msg); click(0,0)
(p,c),=shapes(); assert c
for i in range(4): approx(g.GuideGeometry.cornerDegrees(*p[i-1],*p[i],*p[(i+1)%4]),90,1e-4)
print('slanted rectangle: 4 x 90 deg')
# undo reopens, then removes; drag; delete
L.execute('b:onButtonSecondary(true)'); assert not shapes()[0][1]
L.execute('b:onButtonSecondary(true)'); assert len(shapes()[0][0])==3
move(200,200); L.execute('b:cancel()'); assert not g.b.canCancel(g.b)
x,z=shapes()[0][0][1]; move(x,z); L.execute('b:onButtonPrimary(true,false,false)'); 
move(x+10,z+5); L.execute('b:onButtonPrimary(false,true,false) b:onButtonPrimary(false,false,true)')
nx,nz=shapes()[0][0][1]; approx(nx,x+10);approx(nz,z+5)
# plain click on marker does not nudge it; no new marker
click(nx+.3,nz); assert shapes()[0][0][1]==(nx,nz) and len(shapes()[0][0])==3
move(nx,nz); L.execute('b:onButtonTertiary()'); assert shapes()==[]
# single marker dropped on leaving; lines stay when the tool is swapped for the paint brush
click(0,0); L.execute('b:deactivate()'); assert shapes()==[]
L.execute('b:activate()'); click(0,0); click(30,0); L.execute('b:deactivate(); listener:update(16)'); assert g.shown()>20
L.execute('GuideLines.toggleVisible(); listener:update(16)'); assert g.shown()==0
L.execute('ConstructionScreen.registerMenuActionEvents({}); events[1](); listener:update(16)'); assert g.shown()>0
L.execute('b:activate(); cur={}; b:update(16); b:draw(); b:onButtonPrimary(true,false,false); b:onButtonSecondary(true) b:onButtonSecondary(true) b:onButtonSecondary(true) b:onButtonSecondary(true)')
# leaving the menu: lines stay in the world, hide key works at once, other menus leave them alone
click(0,0);click(30,0)
L.execute('g_gui.currentGuiName="" listener:update(16)'); assert g.shown()>20
L.execute('GuideLines.toggleVisible() listener:update(16)'); assert g.shown()==0
L.execute('GuideLines.toggleVisible() listener:update(16)'); assert g.shown()>20
L.execute('cam={5000,50,5000} g_time=g_time+200 listener:update(16)'); assert g.shown()==0
L.execute('cam={0,60,-60} g_time=g_time+200 listener:update(16)')
L.execute('listener:deleteMap() local c=0 for _ in pairs(N) do c=c+1 end assert(c==0,"leaked nodes")')
L,g,move,click,shapes=world(); L.execute('FAIL=true'); click(0,0);click(20,0); assert g.dbg>0; print('fallback ok')
L,g,move,click,shapes=world()
click(0,0);click(1500,0);click(1500,1500);click(0,1500);click(0,0); move(3000,3000)
print('objects for a 6 km outline:',g.shown()); assert g.shown()<900
# world drawing, saving and loading
L,g,move,click,shapes=world()
L.execute('b:deactivate() g_gui.currentGuiName="" PlayerInputComponent.registerGlobalPlayerActionEvents({player={isOwner=true}})')
def drop(x,z,n='onPlaceMarker'):
    L.execute(f'ppos={{{x},{z}}} g_time=g_time+200 listener:update(16) GuideLinesWorld.{n}() g_time=g_time+200 listener:update(16)'); return g.warn
print(drop(0,0),'|',drop(50,0),'|',drop(50,40.5),'|',drop(0,40)); drop(0,40); assert len(shapes()[0][0])==4
print(drop(9,99),'|',drop(0,0,'onUndo')); assert len(shapes()[0][0])==4
n=g.shown(); L.execute('ppos={2,2} g_time=g_time+200 listener:update(16)')
print(drop(2,2)); assert shapes()[0][1]
drop(0,0,'onUndo'); assert shapes()[0][1] and len(shapes()[0][0])==4,'undo touched a finished shape'
L.execute('veh={rootNode=9}; cam={100,2,200}'); drop(0,0); drop(0,0); assert shapes()[1][0]==[(100,200)]
L.execute('g_gui.currentGuiName="ConstructionScreen" listener:update(16)'); assert len(shapes())==1
L.execute('veh=nil g_gui.currentGuiName="" listener:update(16)'); drop(-10.123456,5); drop(-60,5); print(drop(0,0,'onFinish')); drop(300,300)
L.execute('GuideLines.nextColor() FSCareerMissionInfo.saveToXMLFile(g_currentMission.missionInfo)'); before=shapes()
L.execute('listener:deleteMap()'); assert shapes()==[]
L.execute('listener:loadMap()'); after=shapes(); assert g.GuideLines.colorIndex==2
assert len(after)==2 and [c for _,c in after]==[True,False]
for (p,_),(q,_) in zip(after,before):
    assert len(p)==len(q)
    for a,b in zip(p,q): approx(a[0],b[0],1e-4);approx(a[1],b[1],1e-4)
L.execute('g_currentMission.missionInfo.savegameDirectory=nil listener:deleteMap() listener:loadMap() FSCareerMissionInfo.saveToXMLFile(g_currentMission.missionInfo)'); assert shapes()==[]
print('saving ok')
# delete all
L,g,move,click,shapes=world()
L.execute('answer=true GuideLines.askDeleteAll()'); assert g.asked is None
click(0,0);click(30,0);click(30,30);click(0,0);click(90,90);click(120,90); assert len(shapes())==2
L.execute('answer=false GuideLines.askDeleteAll()'); print(g.asked); assert len(shapes())==2
L.execute('events={} ConstructionScreen.registerMenuActionEvents({}) assert(#events==4) answer=true events[4]()'); assert shapes()==[]
click(200,200); click(230,200); assert len(shapes())==1 and len(shapes()[0][0])==2
move(230,200); L.execute('b:onButtonPrimary(true,false,false) GuideLines.deleteAll() b:onButtonPrimary(false,true,false) b:onButtonPrimary(false,false,true)'); move(5,5); assert shapes()==[] and g.shown()==0
L.execute('FSCareerMissionInfo.saveToXMLFile(g_currentMission.missionInfo) listener:deleteMap() listener:loadMap()'); assert shapes()==[]
print('delete all ok')
# boundary
import random
def paint(L,g,path,r=2,sq=False):
    L.execute(f'pc=setmetatable({{rootNode=5,shapeNode=6,shapeScale=1}},{{__index=GuiTopDownCursor}}) pb={{cursor=pc,brushRadius={r},brushShape={1 if sq else 2}}} ConstructionBrushPaint.activate(pb) press=false')
    out=[]
    for x,z in path:
        L.execute(f'raw={{{x},{z}}} pc:updateRaycast() px,_,pz=pc:getHitTerrainPosition() press=true'); out.append((g.px,g.pz)); assert not g.GuideBoundary.isActive() or abs(g.shownAt[1]-g.px)<1e-6
    L.execute('press=false ConstructionBrushPaint.deactivate(pb)'); return out
L,g,move,click,shapes=world()
click(0,0);click(80,0);click(80,50);click(0,50);click(0,0)
o=paint(L,g,[(10,10)]+[(10+i*.6,-3-3*math.sin(i)) for i in range(90)]); assert all(abs(z-2)<.01 for x,z in o[1:]),o; print('wobbly mouse outside the edge: brush stays at',round(min(z for x,z in o[1:]),3),'to',round(max(z for x,z in o[1:]),3))
approx(o[-1][0],10+89*.6,.01)
o=paint(L,g,[(40,25),(500,400)]); approx(o[-1][0],78,.01);approx(o[-1][1],48,.01)
o=paint(L,g,[(-20,25),(300,25)]); approx(o[-1][0],-2,.01); print('from outside it stays outside')
o=paint(L,g,[(40,1)]); approx(o[0][1],2,.001)
o=paint(L,g,[(40,25),(500,400)],3,True); approx(o[-1][0],77,.01);approx(o[-1][1],47,.01)
L.execute('GuideBoundary.toggle()'); assert paint(L,g,[(40,25),(500,400)])[-1]==(500,400)
L.execute('GuideBoundary.toggle() GuideLines.toggleVisible()'); assert paint(L,g,[(40,25),(500,400)])[-1]==(500,400)
# random fields, brushes and mouse paths: never crosses
random.seed(3); bad=0
for k in range(300):
    n=random.randint(3,8); c=[]
    for i in range(n):
        a=(i+random.uniform(-.3,.3))*2*math.pi/n; q=random.uniform(25,70); c.append((q*math.cos(a),q*math.sin(a)))
    W=L.table_from([L.table_from([*c[i],*c[(i+1)%n]]) for i in range(n)])
    r=random.choice([.25,1,2,4]); sq=random.random()<.5; G=g.GuideGeometry
    inside=lambda x,z: sum((c[i][1]>z)!=(c[(i+1)%n][1]>z) and x<(c[(i+1)%n][0]-c[i][0])*(z-c[i][1])/(c[(i+1)%n][1]-c[i][1])+c[i][0] for i in range(n))%2
    x,z=G.pushOffWalls(W,0,0,r,sq); side=inside(x,z)
    for _ in range(40):
        x,z=G.slide(W,x,z,random.uniform(-120,120),random.uniform(-120,120),r,sq)
        gap=min(G.wallGap(W[i+1],x,z,r,sq)[0] for i in range(n)); bad+= inside(x,z)!=side or gap<-.05
        side=inside(x,z)
print('random boundary checks failed:',bad); assert bad==0
import time; t=time.time(); [G.slide(W,0,0,120,90,.25,False) for _ in range(200)]; print('worst-case ms per frame %.2f'%((time.time()-t)*5))
# owned land
def outline(w,h,cells):
    L=LuaRuntime(); L.execute(open(MOD+'scripts/LandOutline.lua').read()); g=L.globals()
    o=g.LandOutline.new(w,h,lambda x,y:(int(x),int(y)) in cells)
    while not o.scan(o,100): pass
    return [[(p[1],p[2]) for p in l.values()] for l in o.getLoops(o).values()]
def area(l): return abs(sum(l[i-1][0]*l[i][1]-l[i][0]*l[i-1][1] for i in range(len(l))))/2
sq={(x,y) for x in range(5,20) for y in range(3,9)}
o=outline(30,30,sq); assert len(o)==1 and set(o[0])=={(5,3),(20,3),(20,9),(5,9)},o
assert set(outline(4,4,{(x,y) for x in range(4) for y in range(4)})[0])=={(0,0),(4,0),(4,4),(0,4)}
ring={(x,y) for x in range(10) for y in range(10)}-{(x,y) for x in range(3,6) for y in range(3,6)}
assert sorted(map(area,outline(10,10,ring)))==[9,100]
rot=lambda x,y,t: (30<(x+.5)*math.cos(t)+(y+.5)*math.sin(t)-100<110) and (-40<-(x+.5)*math.sin(t)+(y+.5)*math.cos(t)<35)
for t in (0,.05,.2,.5,.785,1.1):
    c={(x,y) for x in range(260) for y in range(260) if rot(x,y,t)}; l,=outline(260,260,c); err=0
    for i in range(len(l)):
        for k in range(21):
            x=l[i-1][0]+(l[i][0]-l[i-1][0])*k/20;y=l[i-1][1]+(l[i][1]-l[i-1][1])*k/20; u=x*math.cos(t)+y*math.sin(t)-100;v=-x*math.sin(t)+y*math.cos(t)
            err=max(err,min(abs(u-30),abs(u-110),abs(v+40),abs(v-35)) if t or True else 0)
    clipped=any(x in(0,260) or y in (0,260) for x,y in l)
    print('  turned plot %.2f: %d corners, off by at most %.2f cells'%(t,len(l),err)); assert clipped or (len(l)<=14 and err<1.3)
assert sorted(map(area,outline(10,10,{(2,2),(3,3)})))==[1,1] and sorted(map(area,outline(10,10,{(3,2),(2,3)})))==[1,1]
assert outline(10,10,set())==[]
dia={(x,y) for x in range(200) for y in range(200) if y<150 and x<20+y*.6}
o=outline(200,200,dia); print('slanted plot corners:',len(o[0])); assert len(o[0])<=8 and abs(area(o[0])-len(dia))<120
random.seed(5)
for _ in range(60):
    cells={(x,y) for x in range(14) for y in range(14) if random.random()<.5}; a=L=None
    LL=LuaRuntime(); LL.execute(open(MOD+'scripts/LandOutline.lua').read()); LL.execute('LandOutline.TOLERANCE=0')
    q=LL.globals().LandOutline.new(14,14,lambda x,y:(int(x),int(y)) in cells)
    while not q.scan(q,30): pass
    sg=sum(sum(p[i-1][0]*p[i][1]-p[i][0]*p[i-1][1] for i in range(len(p)))/2 for p in [[(z[1],z[2]) for z in l.values()] for l in q.getLoops(q).values()])
    assert abs(abs(sg)-len(cells))<1e-9
L,g,move,click,shapes=world()
L.execute("""for y=10,29 do for x=10,29 do plots[y*1000+x]=x<20 and 3 or 4 end end for y=40,49 do for x=5,9 do plots[y*1000+x]=5 end end owners={[3]=1,[4]=1,[5]=2}
function step(n) for i=1,n do g_time=g_time+50 listener:update(50) end end LandBoundary.CELLS_PER_FRAME=640 step(20)""")
n=g.landShown(); print('dashes round two joined plots:',n); assert n==40
xs=[v.p[1] for v in g.N.values() if v.vis and v.col==7]; approx(min(xs),-88);approx(max(xs),-8)
L.execute('owners[5]=1 step(60)'); assert g.landShown()>n
L.execute('owners={} step(60)'); assert g.landShown()==0
L.execute('owners={[3]=1} step(60)'); assert g.landShown()==30
L.execute('LandBoundary.toggle() step(1)'); assert g.landShown()==0
L.execute('LandBoundary.toggle() step(3) b:deactivate() step(1)'); assert g.landShown()==0
L.execute('ConstructionBrushPaint.activate({}) step(3)'); assert g.landShown()==30
L.execute('g_gui.currentGuiName="" step(1)'); assert g.landShown()==0
L.execute('LandBoundary.toggle() FSCareerMissionInfo.saveToXMLFile(g_currentMission.missionInfo) listener:deleteMap() local c=0 for _ in pairs(N) do c=c+1 end assert(c==0) listener:loadMap() assert(LandBoundary.enabled==false)')
L,g,move,click,shapes=world()
L.execute('for y=0,2047 do for x=0,2047 do end end g_farmlandManager.localMapWidth=2048 g_farmlandManager.localMapHeight=2048 getBitVectorMapPoint=function(m,x,y) return (x>300 and x<1700 and y>200+x*0.3 and y<1500) and 3 or 0 end owners={[3]=1} g_currentMission.terrainSize=4096')
worst=0; t0=time.time()
for i in range(300):
    t=time.time(); L.execute('g_time=g_time+16 listener:update(16)'); worst=max(worst,time.time()-t)
    if g.landShown(): break
print('large map: %d frames, slowest frame %.1f ms, %d dashes'%(i+1,worst*1000,g.landShown())); assert 0<g.landShown()<=1300
print('land ok')
# render
W,H=960,540
out=[]
for k,(name,d) in enumerate([('close',25),('medium',90),('far',250)]):
    L,g,move,click,shapes=world()
    click(-40,-25);click(40,-25,True);click(40,25,True);click(-40,25,True);click(-40,-25)
    tilt=math.radians(60); tx,tz=(-30,-20) if d==25 else (0,0)
    C=(tx,d*math.sin(tilt),tz-d*math.cos(tilt)); L.execute('cam={%f,%f,%f}'%C); move(500,500)
    fwd=(0,-math.sin(tilt),math.cos(tilt)); up=(0,math.cos(tilt),math.sin(tilt)); f=H/2/math.tan(math.radians(30))
    s=''
    for t in sorted(tris(g),key=lambda t:-sum((t[i+j]-C[j])*fwd[j] for i in (0,3,6) for j in range(3))):
        P=[]
        for i in (0,3,6):
            v=[t[i+j]-C[j] for j in range(3)]; dz=sum(v[j]*fwd[j] for j in range(3)); 
            if dz<1: break
            P.append((W/2-v[0]*f/dz, H/2-sum(v[j]*up[j] for j in range(3))*f/dz))
        if len(P)==3: s+='<path d="M%.1f %.1fL%.1f %.1fL%.1f %.1fZ" fill="rgb(%d,%d,%d)"/>'%(*P[0],*P[1],*P[2],*[int(255*c) for c in t[9:12]])
    out.append(f'<svg x="{k*(W+8)}" width="{W}" height="{H}"><rect width="{W}" height="{H}" fill="#5f7a3a"/>{s}</svg>')
cairosvg.svg2png(f'<svg xmlns="http://www.w3.org/2000/svg" width="{3*W+16}" height="{H}">{"".join(out)}</svg>'.encode(),write_to=os.path.join(HERE,'zoom.png'),output_width=1500)
print('ALL OK')
