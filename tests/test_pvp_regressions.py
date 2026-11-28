from pathlib import Path
from lupa.lua51 import LuaRuntime

root = Path(__file__).resolve().parents[1]
lua = LuaRuntime(unpack_returned_tuples=True)
ui = lua.table()
def load(name):
    lua.execute((root / name).read_text(encoding="utf-8"), "TisteltiGuild", ui)
load("Participacion.lua")
load("FichaJcJ.lua")
lua.globals().ui = ui
lua.execute('''
now=1793836800+1000
time=function() return now end
date=function() return 'fecha' end
phase='none'; hk=100
IsInInstance=function() return phase~='none',phase end
UnitGUID=function() return 'yo' end
GetPVPLifetimeStats=function() return hk end
TisteltiJourneyDB={}
db={}
season,row=ui.observeParticipation(db,'yo')
assert(row.hk==0 and row.world==0 and row.bg==nil and row.duels==nil)
assert(row.bgDeaths==nil and row.remates==nil)
hk=103
ui.observeParticipation(db,'yo')
assert(row.hk==3 and row.world==3 and ui.guildPoints(row)==3)
''')
# Reload real de los módulos con las mismas SavedVariables.
load("Participacion.lua")
load("FichaJcJ.lua")
lua.execute('''
hk=105
ui.observeParticipation(db,'yo')
assert(row.hk==5 and row.world==5,'reload conserva la referencia de HK')
phase='pvp'; ui.observeParticipation(db,'yo')
hk=120; ui.observeParticipation(db,'yo')
phase='none'; ui.observeParticipation(db,'yo')
assert(row.world==5 and row.hk==20,'las HK de BG no son de mundo')
hk=121; ui.observeParticipation(db,'yo')
assert(row.world==6)
hk=0; ui.observeParticipation(db,'yo')
assert(row.world==6,'un reinicio del contador no resta mérito')
hk=121; ui.observeParticipation(db,'yo')
assert(row.world==6 and row.hk==21,'recuperar el contador no duplica HK')
TisteltiJourneyDB.bgHistory={{at=now,kb=2,deaths=0},{at=now}}
ui.observeParticipation(db,'yo')
assert(row.bg==2 and row.remates==nil and row.bgDeaths==nil,'marcador parcial no es cero')
TisteltiJourneyDB.bgHistory[2].kb=3
TisteltiJourneyDB.bgHistory[2].deaths=4
ui.observeParticipation(db,'yo')
assert(row.remates==5 and row.bgDeaths==4 and ui.guildPoints(row)==56)
local earned=TisteltiJourneyDB.merit.earned
ui.observeParticipation(db,'yo')
assert(TisteltiJourneyDB.merit.earned==earned,'observar dos veces no duplica mérito')
remote={}
local function message(stamp,bg,world,kb)
 return ui.packHonor(season,{updated=stamp,lifetime=121,bg=bg,world=world,remates=kb})
end
local latest=message(now,2,6,5)
assert(ui.acceptHonor(remote,'yo',latest))
assert(not ui.acceptHonor(remote,'yo',latest),'repetición idempotente')
assert(not ui.acceptHonor(remote,'yo',message(now-1,1,1,1)))
ui.acceptHonor(remote,'yo',message(now,1,1,1))
local received=remote.seasons[season].yo
assert(received.world==6 and received.bg==2 and received.remates==5,'empate temporal no retrocede')
ui.acceptParticipation(remote,'yo','V',season,'3,99,1')
ui.acceptParticipation(remote,'yo','Z',season,'99')
assert(received.bg==2 and received.world==6,'V/Z no sobrescriben U fechado')
ui.acceptParticipation(remote,'legacy','V',season,'10,3,2')
ui.acceptParticipation(remote,'legacy','V',season,'2,1,0')
assert(remote.seasons[season].legacy.hk==10 and remote.seasons[season].legacy.bg==3)
ui.acceptParticipation(remote,'unknown','V',season,'-,-,-')
assert(ui.guildPoints(remote.seasons[season].unknown)==nil)
assert(not ui.acceptParticipation(remote,'bad','V',season,'-1,2,3'))
assert(not ui.acceptHonor(remote,'bad',message(now+121,1,1,1)))
assert(not ui.acceptParticipation(remote,'bad','Z',season+1,'1'))
assert(not ui.acceptHonor(remote,'bad',message(now,-1,1,1)))
-- Inspección parcial reciente seguida de ficha completa más antigua.
assert(ui.acceptHonor(remote,'inspect',ui.packHonor(season,{updated=now,lifetime=200})))
assert(ui.acceptHonor(remote,'inspect',message(now-10,2,3,4)))
assert(remote.seasons[season].inspect.lifetime==200)
-- Cambio de temporada: la nueva fila no hereda las HK del periodo anterior.
now=now+30*86400; hk=200
local nextSeason,nextRow=ui.observeParticipation(db,'yo')
assert(nextSeason==season+1 and nextRow.world==0 and nextRow.hk==0)
-- BG: eventos repetidos, marcador tardío y recarga no duplican la partida.
phase='pvp'; TisteltiJourneyDB={}
GetRealZoneText=function() return 'Garganta' end
GetBattlefieldInstanceRunTime=function() return 600000 end
C_PvP={GetScoreInfoByPlayerGuid=function() return {killingBlows=0,honorableKills=0,deaths=0} end}
ui.trackBattleground('PVP_MATCH_ACTIVE')
ui.trackBattleground('PVP_MATCH_ACTIVE')
assert(ui.trackBattleground('PVP_MATCH_COMPLETE'))
assert(ui.trackBattleground('UPDATE_BATTLEFIELD_SCORE'))
assert(#TisteltiJourneyDB.bgHistory==1)
''')
load("FichaJcJ.lua")
lua.execute('''
assert(ui.trackBattleground('PLAYER_ENTERING_WORLD'))
assert(#TisteltiJourneyDB.bgHistory==1,'reload del marcador final no duplica')
TisteltiJourneyDB={}; GetPVPLifetimeStats=nil
local lines={}
ui.personalPvP(function(k,v) lines[k]=v end,ui.guildSeason(now),{},'yo')
assert(lines['Campos de batalla']:find('— jugados',1,true))
assert(lines['Campos de batalla']:find('— muertes',1,true))
GetPVPLifetimeStats=function() return 19,14 end
GetPVPYesterdayStats=function() return 3,2 end
ui.personalPvP(function(k,v) lines[k]=v end,ui.guildSeason(now),{},'yo')
assert(not lines['Trayectoria']:find('14 deshonrosas',1,true))
assert(not lines['Honor reciente']:find('2 honor',1,true))
GetPVPYesterdayStats=function() return 3,2,40 end
ui.personalPvP(function(k,v) lines[k]=v end,ui.guildSeason(now),{},'yo')
assert(lines['Honor reciente']:find('40 honor',1,true))
''')
print("PvP: reload, temporadas, datos parciales, mérito, BG y mensajes U/V/Z correctos")
