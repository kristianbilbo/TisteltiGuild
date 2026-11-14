from pathlib import Path
from lupa.lua51 import LuaRuntime

root = Path(__file__).resolve().parents[1]
lua = LuaRuntime()
ui = lua.table()
for module in ("Participacion.lua", "FichaJcJ.lua"):
    lua.execute((root / module).read_text(encoding="utf-8"), "TisteltiGuild", ui)
lua.globals().ui = ui
lua.execute("""
local now=1794000000
time=function() return now end
date=function() return '10/11' end
TisteltiJourneyDB={}
local phase='none'
IsInInstance=function() return phase=='pvp',phase end
GetRealZoneText=function() return 'Garganta Grito de Guerra' end
UnitGUID=function() return 'Jugador-1' end
GetPVPLifetimeStats=function() return 19,2 end
local info={killingBlows=3,honorableKills=12,deaths=2,damageDone=300,healingDone=100,
    stats={{name='Banderas devueltas',pvpStatValue=1}}}
C_PvP={GetScoreInfoByPlayerGuid=function() return info end}
local db={}
ui.observeParticipation(db,'yo')
phase='pvp'
ui.trackBattleground('PLAYER_ENTERING_WORLD')
assert(not ui.trackBattleground('UPDATE_BATTLEFIELD_SCORE'))
assert(ui.trackBattleground('PVP_MATCH_COMPLETE'))
assert(ui.trackBattleground('UPDATE_BATTLEFIELD_SCORE'))
assert(#TisteltiJourneyDB.bgHistory==1)
local _,rank=ui.observeParticipation(db,'yo')
assert(rank.bg==1 and rank.world==0)
local lines={}
ui.personalPvP(function(s) lines[#lines+1]=s end,ui.guildSeason(now))
local text=table.concat(lines,' ')
assert(text:find('1,50',1,true) and text:find('25,00 %',1,true))
assert(text:find('Bajas con deshonor: 2',1,true) and text:find('Banderas devueltas 1',1,true))
phase='none'
ui.trackBattleground('PLAYER_ENTERING_WORLD')
phase='pvp'
now=now+600
C_PvP=nil
UnitFullName=function() return 'Yo','Reino' end
GetNumBattlefieldScores=function() return 2 end
GetBattlefieldScore=function(i) return i==1 and 'Yo-Otro' or 'Yo-Reino',4,8,0,0,0,'','','',500,nil end
GetBattlefieldWinner=function() return 0 end
assert(ui.trackBattleground('UPDATE_BATTLEFIELD_SCORE'))
assert(#TisteltiJourneyDB.bgHistory==2 and TisteltiJourneyDB.bgHistory[2].deaths==0)
assert(TisteltiJourneyDB.bgHistory[2].healing==nil)
""")
print("Ficha JcJ: dos interfaces de marcador, captura final, deduplicación, temporada, ratios y objetivos correctos.")
