from pathlib import Path
from lupa.lua51 import LuaRuntime

root=Path(__file__).resolve().parents[1]
lua=LuaRuntime()
lua.execute('''
ui={short=function(s) return s end,profileProfessions=function() return 'Alquimia' end}
CreateFrame=function() return {Hide=function() end} end
time=function() return 1793837800 end
date=function() return '28/11' end
C_Item={GetItemInfo=function(id) return 'Objeto '..id,'|Hitem:'..id..'|h[Objeto]|h' end,
 GetItemIconByID=function() return 134400 end}
''')
for module in ('Equipo.lua','Participacion.lua','Companeros.lua'):
    lua.execute((root/module).read_text(encoding='utf-8'),'TisteltiGuild',lua.globals().ui)
lua.execute('''
local db={roster={Ana={level=50,online=true},Bea={level=40,online=false},Carlos={level=30}},
 members={Ana={body='50;HEALER;',primary=true},Bea={body='40;TANK;',primary=true}},
 classes={Ana='PRIEST',Bea='WARRIOR'},gear={Bea='1=123,5=456'},wishes={b={who='Bea',text='Escudo'}}}
local expanded={}; local cards
local function refresh()
 cards=ui.companionCards(db,'yo',nil,expanded,function(who,mode)
  expanded[who]=expanded[who]~=mode and mode or nil
  refresh()
 end)
end
refresh()
assert(#cards==3 and cards[1].who=='Ana' and cards[2].who=='Bea')
assert(not cards[1].text:find('Oficios',1,true),'ningún perfil abierto automáticamente')
cards[2].actions[2][2]()
assert(cards[1].who=='Ana' and cards[2].who=='Bea','desplegar no reordena')
assert(cards[2].text:find('item:123',1,true) and cards[2].text:find('item:456',1,true),'equipo dentro de su tarjeta')
cards[2].actions[1][2]()
assert(cards[2].text:find('Oficios',1,true) and expanded.Bea=='profile')
cards[2].actions[3][2]()
assert(cards[2].text:find('Escudo',1,true) and expanded.Bea=='goals')
cards[2].actions[3][2]()
assert(expanded.Bea==nil)
local filtered=ui.companionCards(db,'yo','HEALER',expanded,function() end)
assert(#filtered==1 and filtered[1].who=='Ana')
assert(db.localRoleChoices==nil and db.members.Bea.body=='40;TANK;','filtrar no reasigna roles')
''')
print('Compañeros: filtros sin mutación y despliegues de perfil/equipo/objetivos con orden estable correctos')
