from pathlib import Path
from lupa.lua51 import LuaRuntime

root = Path(__file__).resolve().parents[1]
lua = LuaRuntime()
lua.execute('''
ui={short=function(s) return s end,hasProfession=function() return true end}
CreateFrame=function() return {Hide=function() end} end
''')
lua.execute((root / "Equipo.lua").read_text(encoding="utf-8"), "TisteltiGuild", lua.globals().ui)
lua.execute((root / "Tema.lua").read_text(encoding="utf-8"), "TisteltiGuild", lua.globals().ui)
lua.execute('''
assert(ui.hasProfession({professionID=0,prof='Sastrería'}),'metadatos antiguos sin ID conservan el oficio')
assert(not ui.hasProfession({professionID=755,prof='Joyería'}))
''')
lua.execute('''
local stats={
 [1]={ITEM_MOD_AGILITY_SHORT=10},[2]={ITEM_MOD_INTELLECT_SHORT=10},
 [3]={ITEM_MOD_STRENGTH_SHORT=10},[4]={},[5]={ITEM_MOD_AGILITY_SHORT=20}}
C_Item={GetItemStats=function(link) return stats[tonumber(link:match('%d+'))] end,
 GetItemInfo=function(id) return 'Objeto '..id,'item:'..id,2,id==4 and 1 or 20,1,nil,nil,nil,'INVTYPE_HEAD',134400,nil,4,id==5 and 4 or 1 end}
local db={members={yo={primary=true,body='30;DAMAGER;'}},classes={yo='DRUID'},
 specs={yo='Equilibrio'},gear={yo='1=4'},recipes={}}
for id=1,5 do db.recipes[tostring(id)]={outputID=id,prof='Sastrería',who='yo'} end
local function expect(id)
 local hits=ui.suggestLoot(db,'yo','yo')
 assert(#hits>0 and hits[1].id==id,'recomendación por clase/especialización')
 for _,hit in ipairs(hits) do
  assert(hit.id~=5,'no recomienda placas a nivel 30')
  assert((id==2)==(hit.id==2),'separa atributos físicos y de lanzador')
 end
end
expect(2)
db.specs.yo='Feral'; expect(1)
db.classes.yo='SHAMAN'; db.specs.yo='Elemental'; expect(2)
db.specs.yo='Mejora'; expect(3)
db.members.yo.body='30;HEALER;'; expect(2)
assert(ui.primaryRole(db,'yo')=='HEALER','lee el rol sincronizado sin argumento adicional')
db.classes.yo='WARRIOR'; db.members.yo.body='30;TANK;'; expect(3)
db.localRoleChoices={yo='HEALER'}; expect(2)
db.localRoleChoices=nil; db.classes.yo='DRUID'; db.specs.yo=nil; db.members.yo.body='30;NONE;'
local hits,reason=ui.suggestLoot(db,'yo','yo')
assert(#hits==0 and reason,'no inventa especialización de un híbrido')
''')
# Ejecuta el dibujado real con marcos simulados para probar la reutilización.
lua.execute('''
frames={}
function frame()
 local f={shown=true,scripts={}}
 function f:SetScript(k,v) self.scripts[k]=v end
 function f:Show() self.shown=true end
 function f:Hide() self.shown=false end
 function f:IsShown() return self.shown end
 function f:SetShown(v) self.shown=v end
 function f:SetText(v) self.text=v end
 function f:SetTextColor(...) self.color={...} end
 function f:GetStringHeight() return 20 end
 function f:CreateTexture() return frame() end
 function f:CreateFontString() return frame() end
 function f:SetTexture(v) self.texture=v end
 function f:SetSize(w,h) self.width,self.height=w,h end
 for _,k in ipairs({'SetBackdrop','SetBackdropColor','SetBackdropBorderColor','SetJustifyH','SetPoint',
 'ClearAllPoints','SetWidth','SetVertexColor','EnableMouse','SetHeight','SetTexCoord','SetParent','SetAllPoints'}) do f[k]=function() end end
 frames[#frames+1]=f
 return f
end
CreateFrame=frame
ui.button=frame
window={page=frame(),roleRow=frame()}; window.roleRow:Hide()
listing=frame()
state=function() return {} end
GameTooltip={Hide=function() end}
''')
source = (root / "Gestion.lua").read_text(encoding="utf-8")
draw = source.split("local function drawCards(items,columns)", 1)[1].split("local function bossReport", 1)[0]
lua.execute("function drawCards(items,columns)" + draw)
lua.execute('''
local clicked=false
drawCards({{title='Objeto',icon=134400,color={r=.1,g=.6,b=1},itemID=1,
 text='Procedencia · Jefe\\nValoración · +10',actions={{'Marcar',function() clicked=true end}}}},1)
local card=window.cards[1]
assert(card.width==832 and card.title.color[3]==1 and card.icon.texture==134400)
card.buttons[1].scripts.OnClick(); assert(clicked)
drawCards({{title='Compañero',who='Ana',icon=134400,artWidth=52,text='Nivel 30 · Sanador · Conectado'}},1)
assert(card.icon.width==52 and not card.buttons[1].shown)
drawCards({{title='Otro panel',text='Texto'}},1)
assert(card.icon.texture==nil and card.title.color[1]==1 and card.scripts.OnEnter==nil)
''')
print("Botín y perfiles: atributos, roles, híbridos, armadura y reutilización de tarjetas correctos")
