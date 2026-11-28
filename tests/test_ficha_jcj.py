from pathlib import Path
from lupa.lua51 import LuaRuntime

root = Path(__file__).resolve().parents[1]
lua = LuaRuntime()
ui = lua.table()
for module in ("Participacion.lua", "FichaJcJ.lua"):
    lua.execute((root / module).read_text(encoding="utf-8"), "TisteltiGuild", ui)
lua.globals().ui = ui
lua.execute("""
local now=17970000
time=function() return now end
date=function() return '10/11' end
TisteltiJourneyDB={}
local phase='none'
IsInInstance=function() return phase=='pvp',phase end
GetRealZoneText=function() return 'Garganta Grito de Guerra' end
UnitGUID=function() return 'Jugador-1' end
GetPVPLifetimeStats=function() return 19,2,0 end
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
ui.captureHonor(rank)
assert(rank.lifetime==19 and rank.world==0)
local relay={roster={yo={},otro={}}}
local season=ui.guildSeason(now)
assert(rank.bgDeaths==2 and rank.remates==3 and ui.guildPoints(rank)==26)
local msg=ui.packHonor(season,rank)
assert(ui.acceptHonor(relay,'yo',msg))
assert(not ui.acceptHonor(relay,'yo',msg))
assert(ui.acceptHonor(relay,'otro',ui.packHonor(season,{lifetime=4,world=40,updated=now})))
local pos,total=ui.guildHonorStanding(relay,season,'yo')
assert(pos==2 and total==2)
assert(relay.seasons[season].yo.bgDeaths==2 and relay.seasons[season].yo.remates==3)
local seasons={seasons={[0]={yo={world=2300}},[1]={yo={world=699}}}}
assert(ui.honorRank(ui.totalMerit(seasons,'yo'))==14)
seasons.seasons[1].yo.world=700
assert(ui.honorRank(ui.totalMerit(seasons,'yo'))==15)
assert(ui.totalMerit(seasons,'yo',0)==2300)
local remote={seasons={[1]={yo={world=700,priorMerit=2300,earnedMerit=700}}}}
assert(ui.totalMerit(remote,'yo')==3000)
local forward=ui.packHonor(season,{updated=now,world=700,priorMerit=2300,earnedMerit=700})
assert(ui.acceptHonor(relay,'nuevo',forward) and ui.totalMerit(relay,'nuevo')==3000)
local board={{who='Rhory',r={world=5,lifetime=24}},{who='Infamous',r={lifetime=28}},
    {who='Seek',r={bg=4,remates=2,lifetime=1}},{who='Sin datos',r={}},
    {who='Otro',r={world=5,lifetime=24}}}
ui.orderHonorBoard(board,'lifetime')
assert(board[1].who=='Infamous' and board[1].place==1 and board[1].points==nil)
assert(board[2].place==2 and board[3].place==2 and board[4].place==4 and board[5].place==nil)
ui.orderHonorBoard(board,'world')
assert(board[1].place==1 and board[2].place==1 and board[3].place==nil)
ui.orderHonorBoard(board,'bg')
assert(board[1].who=='Seek' and board[1].points==84 and board[2].place==nil)
assert(ui.acceptHonor(relay,'visto',ui.packHonor(season,{updated=now,lifetime=28})))
assert(ui.acceptHonor(relay,'visto',ui.packHonor(season,{updated=now-5,lifetime=26,world=3})))
assert(relay.seasons[season].visto.lifetime==28 and relay.seasons[season].visto.world==3)
local lines={}
ui.personalPvP(function(label,value) lines[#lines+1]=label.." "..value end,ui.guildSeason(now))
local text=table.concat(lines,' ')
assert(text:find('1,50',1,true) and text:find('25,00 %',1,true))
assert(text:find('2 deshonrosas',1,true) and text:find('Banderas devueltas 1',1,true))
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

lua.execute((root / "Tema.lua").read_text(encoding="utf-8"), "TisteltiGuild", ui)
lua.execute("""
local shown=false
local texture=setmetatable({Show=function() shown=true end,Hide=function() shown=false end},
    {__index=function() return function() end end})
local portrait={GetWidth=function() return 50 end,GetHeight=function() return 50 end,
    GetParent=function() return {CreateTexture=function() return texture end} end}
PlayerFrame={portrait=portrait}
TargetFrame={portrait=portrait}
TisteltiJourneyDB={crests={player={emblem=15,color=1,fourteenRanks=true}}}
ui.unitGuildRank=function() return 15 end
ui.guildState=function() return {} end
InCombatLockdown=function() return false end
ui.applyCrests()
assert(not shown)
TisteltiJourneyDB.hideRankFrames=false
ui.applyCrests()
assert(shown and TisteltiJourneyDB.crests.player.emblem==16)
TisteltiJourneyDB.hideRankFrames=true
InCombatLockdown=function() return true end
ui.applyCrests()
assert(not shown)
InCombatLockdown=function() return false end
TisteltiJourneyDB.hideRankFrames=false
ui.applyCrests()
assert(shown)
""")

lua.execute("""
local db={stats={yo={body="3,5,0"}},seasons={[1]={yo={world=25,bg=5}}}}
TisteltiJourneyDB={frameProgress={},crests={player={emblem=15,color=4,fifteenRanks=true,fourteenRanks=true}}}
ui.unitGuildRank=function() return 5 end
ui.recordFrameGoals(db,"yo")
local achievements=ui.frameAchievements()
assert(#achievements==19 and achievements[4].text:find("Desbloqueado"))
local gallery=ui.frameChoices("player",function() end)
assert(#gallery==6)
gallery[3].actions[1][2]()
assert(TisteltiJourneyDB.crests.player.emblem==2)
gallery=ui.frameChoices("player",function() end)
assert(#gallery==10)
gallery[#gallery].actions[1][2]()
assert(TisteltiJourneyDB.crests.player.color==4)
ui.recordFrameGoals({},"yo")
assert(TisteltiJourneyDB.frameProgress[4]==25)
TisteltiJourneyDB.frameProgress={}
ui.unitGuildRank=function() return 0 end
assert(#ui.frameChoices("player",function() end)==1)
""")
