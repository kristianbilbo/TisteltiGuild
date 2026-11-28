from pathlib import Path
from lupa.lua51 import LuaRuntime

root=Path(__file__).resolve().parents[1]
lua=LuaRuntime()
lua.execute('''
ui={}; now=1793837800; time=function() return now end
local names={'Muertes con honor','Muertes con honor en el mundo','Muertes con honor en campos de batalla',
 'Campos de batalla jugados','Campos de batalla ganados','Duelos ganados','Duelos perdidos'}
values={'71','71','--','--','--','4','0'}
GetStatisticsCategoryList=function() return {1} end
GetCategoryNumAchievements=function() return #names end
GetAchievementInfo=function(_,i) return i,names[i] end
GetStatistic=function(id) return values[id] end
GetPVPLifetimeStats=function() return 71 end
IsInInstance=function() return false,'none' end
UnitGUID=function() return 'yo' end
TisteltiJourneyDB={}
db={seasons={[0]={yo={world=52,hk=52,last={hk=71}}}}}
''')
lua.execute((root/'Participacion.lua').read_text(encoding='utf-8'),'TisteltiGuild',lua.globals().ui)
lua.execute('''
ui.observeParticipation(db,'yo')
assert(db.pvpStats.yo.world==71 and db.pvpStats.yo.hk==71,'lectura exacta de la captura del juego')
assert(db.pvpStats.yo.bgHK==nil and db.pvpStats.yo.bg==nil,'-- no equivale a cero')
assert(db.seasons[0].yo.world==52,'el histórico no se añade a la temporada')
local board=ui.officialPvPBoard(db,'yo',true,false)
assert(board[1].r.world==71 and board[1].score==71)
values[2]='72'; now=now+1
ui.observeParticipation(db,'yo')
assert(db.seasons[0].yo.world==53,'el contador oficial permite medir nuevas HK de mundo')
local remote={}
local packed=ui.packPvPStats(db.pvpStats.yo)
assert(ui.acceptPvPStats(remote,'yo',packed))
assert(remote.pvpStats.yo.world==72 and remote.pvpStats.yo.bgHK==nil)
assert(ui.packPvPStats(remote.pvpStats.yo)==packed,'reenvío conserva fecha y datos')
assert(not ui.acceptPvPStats(remote,'yo','1;99;99;99;99;99;99;99'),'rechaza datos atrasados')
assert(not ui.acceptPvPStats(remote,'yo',now..';-1;0;0;0;0;0;0'))
assert(not ui.acceptPvPStats(remote,'yo',(now+121)..';1;0;0;0;0;0;0'))
values[3]='0'; values[4]='1.234'; values[5]='1 000'
ui.capturePvPStats(db,'yo')
assert(db.pvpStats.yo.bgHK==0 and db.pvpStats.yo.bg==1234 and db.pvpStats.yo.bgWins==1000)
local partial={roster={otro={}},pvpStats={otro={hk=100,bgHK=20,updated=now}}}
local rows=ui.officialPvPBoard(partial,'yo',true,false)
for _,r in ipairs(rows) do assert(r.score==nil,'no usa HK de BG como HK de mundo') end
partial.seasons={[0]={otro={lifetime=100,world=40}}}
rows=ui.officialPvPBoard(partial,'yo',true,true)
assert(rows[1].hk==100 and rows[1].r.world==nil,'no presenta seguimiento como histórico')
''')
print('PvP oficial: 71 HK mundo, temporada independiente, desconocidos, ceros y protocolo I correctos')
