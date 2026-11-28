local _,ui=...
local roles={TANK="Tanque",HEALER="Sanador",DAMAGER="Daño"}

-- Orden estable: desplegar una ficha no mueve al personaje ni cambia de pestaña.
function ui.companionCards(db,me,filter,expanded,toggle)
    local people,seen,cards={},{},{}
    for _,group in ipairs({db.roster or {},db.members or {}}) do
        for who in pairs(group) do
            if who~=me and not seen[who] then people[#people+1]=who seen[who]=true end
        end
    end
    table.sort(people)
    for _,who in ipairs(people) do
        local person=who
        local guild=(db.roster or {})[who] or {}
        local member=(db.members or {})[who]
        local level,assigned
        if member then level,assigned=member.body:match("^(%d+);([^;]*)") end
        local role=ui.primaryRole(db,who,assigned)
        if not filter or role==filter then
            local class=(db.classes or {})[who]
            local mode=expanded[who]
            local text="Nivel "..(guild.level and guild.level>0 and guild.level or level or "—")..
                " · "..(guild.label or (LOCALIZED_CLASS_NAMES_MALE or {})[class] or "Clase sin confirmar")..
                " · "..(roles[role] or "Rol sin confirmar").." · "..
                (guild.online==nil and "Conexión desconocida" or guild.online and "Conectado" or "Desconectado")
            if mode=="profile" then
                local details={}
                local spec=(db.specs or {})[who]
                if spec then details[#details+1]="Especialización · "..spec end
                if guild.rank then details[#details+1]="Hermandad · "..guild.rank end
                local profs=ui.profileProfessions(db,who)
                if profs~="" then details[#details+1]="Oficios · "..profs end
                local activity=(db.stats or {})[who]
                if activity and activity.body then
                    local visits,bosses=activity.body:match("^(%d+),(%d+),")
                    if visits then details[#details+1]="Expediciones · "..visits.." · Jefes · "..bosses end
                end
                local season=ui.guildSeason(time())
                local honor=((db.seasons or {})[season] or {})[who]
                if honor then
                    local merit=ui.totalMerit(db,who)
                    if merit then details[#details+1]="Tistelti · "..ui.rankLabel(merit).." · "..merit.." de mérito" end
                    if honor.honorName then details[#details+1]="Honor oficial · "..honor.honorName end
                end
                local stats=(db.pvpStats or {})[who]
                details[#details+1]=stats and ("HK oficiales · "..(stats.hk or "—").." totales · "..
                    (stats.world or "—").." mundo · "..(stats.bgHK or "—").." BG") or "Estadísticas oficiales pendientes de compartir"
                if member and member.t then details[#details+1]="Último perfil · "..date("%d/%m %H:%M",member.t) end
                text=text.."\n\n"..table.concat(details,"\n")
            elseif mode=="gear" then
                text=text.."\n\n"..ui.gearSummary(db,who)
            elseif mode=="goals" then
                local wishes={}
                for _,w in pairs(db.wishes or {}) do
                    if w.who==who and not w.done then
                        local id=tonumber(w.text:match("item:(%d+)") or w.text)
                        local name,link
                        if id then name,link=C_Item.GetItemInfo(id) end
                        wishes[#wishes+1]=link or name or w.text
                    end
                end
                table.sort(wishes)
                text=text.."\n\nObjetivos de equipo\n"..(#wishes>0 and table.concat(wishes,"\n") or "Sin objetivos compartidos")
            end
            local function action(key,label)
                return {mode==key and ("Ocultar "..label) or ("Ver "..label),function() toggle(person,key) end}
            end
            cards[#cards+1]={title=ui.short(who),who=who,icon=134400,artWidth=52,
                color=RAID_CLASS_COLORS and RAID_CLASS_COLORS[class],text=text,
                actions={action("profile","perfil"),action("gear","equipo"),action("goals","objetivos")}}
        end
    end
    if #cards==0 then cards[1]={title="Compañeros",text=filter and "Ningún compañero con ese rol confirmado." or "Sin compañeros registrados."} end
    return cards
end
