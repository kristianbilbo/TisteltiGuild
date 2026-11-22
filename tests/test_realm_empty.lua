-- El ejecutor proporciona el prefijo de Gestion.lua en source.
local realm, name, surname, faction, guild, combat, exists
GetNormalizedRealmName=function() return realm end
UnitFullName=function() return name,surname end
UnitExists=function() return exists end
UnitFactionGroup=function() return faction end
GetGuildInfo=function() return guild end
InCombatLockdown=function() return combat end
CreateFrame=function() return {} end
local function setup(db)
    realm,name,surname,faction,guild,combat,exists="","Obi","Kendoorson","Alliance","Tistelti te da alas",false,true
    TisteltiGuildDB=db or {}
    local ui={}
    local compile=loadstring or load
    return assert(compile(source..'\nreturn {state=state,available=available,key=artisanKey,name=realmName,realm=guildRealm}'))("TisteltiGuild",ui)
end
local old={recipes={},orders={},goals={},wishes={},marker="conservar"}
local api=setup({['CAMWOWEU4Realm8PvP/Alliance/Tistelti te da alas']=old})
assert(api.available(), 'el reino vacío debe permitir abrir')
assert(api.state()==old and old.marker=='conservar','debe reutilizar el perfil histórico')
assert(api.name('player')=='Obi-Kendoorson','debe conservar el apellido')
assert(api.key('Obi Kendoorson-CAMWOWEU4Realm8PvP')=='Obi-Kendoorson')
realm=nil
assert(api.available() and api.state()==old, 'nil también debe funcionar con identidad válida')
combat=true assert(not api.available(),'bloqueo en combate')
combat=false exists=false assert(not api.available(),'esperar al personaje durante cargas')
exists=true name='' assert(not api.available(),'rechazar nombre vacío')
api=setup()
assert(api.available() and api.state()==TisteltiGuildDB['Forever/Alliance/Tistelti te da alas'],'instalación nueva')
assert(api.key('Obi Kendoorson')=='Obi-Kendoorson','normalizar nombres sin reino')
api=setup({['Uno/Alliance/G']={},['Dos/Alliance/G']={}})
assert(api.realm()=='Forever','no escoger un ámbito histórico ambiguo')
realm='ReinoValido' assert(api.realm()=='ReinoValido','conservar API cuando tiene valor')
print('OK: apertura, nil/vacío, datos históricos, apellidos, combate, cargas y perfiles nuevos')
