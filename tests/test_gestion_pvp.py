from pathlib import Path
from lupa.lua51 import LuaRuntime

root = Path(__file__).resolve().parents[1]
lua = LuaRuntime()
lua.execute('''
ui={applyCrests=function() end}; frames={}; ticks={}; sent={}; SlashCmdList={}
function CreateFrame()
 local f={scripts={}}
 function f:RegisterEvent() end
 function f:SetScript(k,v) self.scripts[k]=v end
 frames[#frames+1]=f; return f
end
function GetNormalizedRealmName() return 'Forever' end
function UnitFactionGroup() return 'Alliance' end
function GetGuildInfo() return 'Guild' end
function UnitExists() return true end
function UnitFullName() return 'Yo','Forever' end
function UnitGUID() return 'guid' end
function IsInGuild() return true end
combat=false; hk=10
function InCombatLockdown() return combat end
function IsInInstance() return false,'none' end
function time() return 1793837800 end
function GetPVPLifetimeStats() return hk end
C_Timer={After=function() end,NewTicker=function(delay,fn) ticks[delay]=fn end}
C_ChatInfo={RegisterAddonMessagePrefix=function() end,SendAddonMessage=function(_,msg) sent[#sent+1]=msg end}
TisteltiJourneyDB={}
''')
for name in ("Participacion.lua", "FichaJcJ.lua", "Gestion.lua"):
    lua.execute((root/name).read_text(encoding="utf-8"), "TisteltiGuild", lua.globals().ui)
lua.execute('''
local event=frames[1].scripts.OnEvent
event(nil,'PLAYER_LOGIN')
event(nil,'PLAYER_ENTERING_WORLD')
combat=true; hk=12
event(nil,'PLAYER_PVP_KILLS_CHANGED')
hk=13; event(nil,'PLAYER_PVP_KILLS_CHANGED')
local db=ui.guildState()
local season=ui.guildSeason(time())
assert(db.seasons[season ]['Yo-Forever'].world==3,'HK capturadas durante combate')
ticks[.7](); assert(#sent==0,'envío diferido durante combate')
combat=false; ticks[.7](); ticks[.7]()
assert(#sent==2,'la cola fusiona fichas intermedias U e I del mismo personaje')
assert(sent[1]:find('U\tYo-Forever\t',1,true)==1)
assert(sent[2]:find('I\tYo-Forever\t',1,true)==1)
combat=true; local body=ui.packHonor(season,{updated=time(),lifetime=30,bg=2,world=4,remates=1})
event(nil,'CHAT_MSG_ADDON','DiarioGuild2','U\tOtro-Forever\t'..body,'GUILD','Otro-Forever')
assert(db.seasons[season ]['Otro-Forever'].world==4)
event(nil,'CHAT_MSG_ADDON','DiarioGuild2','V\t'..season..'\t0,0,0','GUILD','Otro-Forever')
event(nil,'CHAT_MSG_ADDON','DiarioGuild2','Z\t'..season..'\t0','GUILD','Otro-Forever')
assert(db.seasons[season ]['Otro-Forever'].world==4 and db.seasons[season ]['Otro-Forever'].bg==2)
local official=ui.packPvPStats({updated=time(),hk=71,world=71,bgHK=0})
event(nil,'CHAT_MSG_ADDON','DiarioGuild2','I\tOtro-Forever\t'..official,'GUILD','Otro-Forever')
assert(db.pvpStats['Otro-Forever'].world==71 and db.pvpStats['Otro-Forever'].bgHK==0)
assert(db.seasons[season]['Otro-Forever'].world==4,'I no reemplaza los puntos de temporada')
''')
print("Gestión PvP: eventos en combate, cola y recepción real de U/V/Z correctos")
