local _,ui=...

local function visible(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end

local function call(fn,...)
    if fn then
        local ok,v=pcall(fn,...)
        if ok then return visible(v) end
    end
end

local function number(v)
    v=visible(v)
    if type(v)=="number" and v>=0 and v<math.huge then return v end
end

local function localScore()
    local guid=call(UnitGUID,"player")
    local score=guid and call(C_PvP and C_PvP.GetScoreInfoByPlayerGuid,guid)
    if score then
        local objectives={}
        for _,s in ipairs(visible(score.stats) or {}) do
            local name,value=visible(s.name),number(s.pvpStatValue)
            if name and value then objectives[name]=value end
        end
        return {kb=number(score.killingBlows),hk=number(score.honorableKills),deaths=number(score.deaths),
            damage=number(score.damageDone),healing=number(score.healingDone),objectives=objectives}
    end
    if not GetBattlefieldScore or not UnitFullName then return end
    local player,realm=UnitFullName("player")
    if not visible(player) then return end
    realm=visible(realm) or call(GetNormalizedRealmName)
    for i=1,call(GetNumBattlefieldScores) or 0 do
        local name,kb,hk,deaths,_,_,_,_,_,damage,healing=GetBattlefieldScore(i)
        name=visible(name)
        if name==player or (realm and name==player.."-"..realm) then
            local objectives={}
            for j=1,call(GetNumBattlefieldStats) or 0 do
                local label=call(GetBattlefieldStatInfo,j)
                local value=number(call(GetBattlefieldStatData,i,j))
                if type(label)=="string" and value then objectives[label]=value end
            end
            return {kb=number(kb),hk=number(hk),deaths=number(deaths),damage=number(damage),
                healing=number(healing),objectives=objectives}
        end
    end
end

function ui.trackBattleground(event)
    if not TisteltiJourneyDB or not IsInInstance then return end
    local _,kind=IsInInstance()
    local db=TisteltiJourneyDB
    if kind~="pvp" then
        if event=="PLAYER_ENTERING_WORLD" then db.activeBG=nil end
        return
    end
    local zone=call(GetRealZoneText)
    if not zone or zone=="" then return end
    local elapsed=number(call(GetBattlefieldInstanceRunTime))
    local start=elapsed and time()-math.floor(elapsed/1000)
    local active=db.activeBG
    if not active or active.zone~=zone or (event=="PVP_MATCH_ACTIVE" and active.complete) or
        (start and active.start and math.abs(start-active.start)>90 and (not active.complete or event=="PLAYER_ENTERING_WORLD")) then
        active={zone=zone,start=start}
        db.activeBG=active
    end
    if event=="PVP_MATCH_COMPLETE" then
        active.complete=true
        if RequestBattlefieldScoreData then RequestBattlefieldScoreData() end
    end
    local state=call(C_PvP and C_PvP.GetActiveMatchState)
    local complete=Enum and Enum.PvPMatchState and Enum.PvPMatchState.Complete
    local winner=number(call(GetBattlefieldWinner))
    if not active.complete and not (complete and state==complete) and winner~=0 and winner~=1 then return end
    active.complete=true
    local score=localScore()
    if not score or not (score.kb or score.hk or score.deaths) then return end
    db.bgHistory=db.bgHistory or {}
    local row=active.index and db.bgHistory[active.index]
    local last=db.bgHistory[#db.bgHistory]
    if not row and last and last.zone==zone and start and last.start and math.abs(start-last.start)<30 then
        row=last
        active.index=#db.bgHistory
    end
    if not row then
        row={zone=zone,start=start,at=time(),objectives={}}
        table.insert(db.bgHistory,row)
        active.index=#db.bgHistory
    end
    for k,v in pairs(score) do
        if k=="objectives" then
            for name,n in pairs(v) do row.objectives[name]=n end
        else row[k]=v end
    end
    return true
end

local function ratio(a,b,scale)
    if a==nil or b==nil then return "—" end
    if b==0 then return "Sin base de cálculo" end
    local value=("%.2f"):format(a/b*(scale or 1)):gsub("%.",",")
    return value..(scale and " %" or "")
end

local function objectivesText(values)
    local parts={}
    for name,n in pairs(values or {}) do parts[#parts+1]=name.." "..n end
    table.sort(parts)
    return #parts>0 and table.concat(parts," · ") or "—"
end

function ui.personalPvP(line,season,db,me)
    local pending="—"
    local r=db and ((db.seasons or {})[season] or {})[me]
    local merit=db and ui.totalMerit(db,me)
    local official=db and (db.pvpStats or {})[me]
    if official then
        line("Histórico oficial · Mundo y BG",(official.world or pending).." HK en el mundo · "..(official.bgHK or pending).." HK en campos de batalla")
        line("Histórico oficial · Campos de batalla",(official.bg or pending).." jugados · "..(official.bgWins or pending).." ganados")
    end
    if merit then
        line(ui.rankLabel(merit),merit.." de mérito acumulado")
        line("Señor del Vuelo",merit>=ui.flightMerit and "Desbloqueado" or (ui.flightMerit-merit).." puntos para desbloquear")
    end
    if r then
        local pos,total=ui.guildHonorStanding(db,season,me)
        local points=ui.guildPoints(r)
        line("Mérito total · Temporada "..season,(points or pending).." puntos"..(pos and "  ·  Puesto "..pos.."/"..total or ""))
        line("Mundo · Seguimiento Tistelti",(r.world or pending).." HK registradas en esta temporada; no es el total histórico")
        if r.honorName then line("Honor oficial",r.honorName) end
    end
    local hk,dhk
    if GetPVPLifetimeStats then
        local ok,a,b,c=pcall(GetPVPLifetimeStats)
        -- En clientes modernos el segundo valor es el rango máximo, no DHK.
        -- Sólo la firma clásica de tres valores identifica las deshonrosas.
        if ok then hk,dhk=number(a),c~=nil and number(b) or nil end
    end
    line("Trayectoria",(hk or pending).." HK  ·  "..(dhk or pending).." deshonrosas")
    local won,lost=ui.pvpStatistic("duels"),ui.pvpStatistic("lost")
    if won or lost then line("Duelos",(won or pending).." ganados  ·  "..(lost or pending).." perdidos  ·  "..ratio(won,won and lost and won+lost,100)) end
    local today=number(call(GetPVPSessionStats))
    local yesterday,honor
    if GetPVPYesterdayStats then
        local ok,k,_,h=pcall(GetPVPYesterdayStats)
        if ok then yesterday,honor=number(k),number(h) end
    end
    if today or yesterday then line("Honor reciente","Hoy "..(today or pending).." HK  ·  Ayer "..(yesterday or pending).." HK"..(honor and " / "..honor.." honor" or "")) end
    local matches={}
    local sums={kb=0,hk=0,deaths=0,damage=0,healing=0}
    local objectives={}
    for _,row in ipairs(TisteltiJourneyDB and TisteltiJourneyDB.bgHistory or {}) do
        if ui.guildSeason(row.at)==season then
            matches[#matches+1]=row
            for _,k in ipairs({"kb","hk","deaths","damage","healing"}) do
                sums[k]=sums[k] and row[k] and sums[k]+row[k]
            end
            for name,n in pairs(row.objectives or {}) do objectives[name]=(objectives[name] or 0)+n end
        end
    end
    line("Campos de batalla",(r and r.bg or (#matches>0 and #matches) or pending).." jugados  ·  "..(#matches>0 and sums.deaths or pending).." muertes registradas")
    if #matches==0 then return end
    line("Combate en BG",(sums.kb or pending).." remates  ·  K/D "..ratio(sums.kb,sums.deaths)..
        "\nHK/D "..ratio(sums.hk,sums.deaths).."  ·  Remate "..ratio(sums.kb,sums.hk,100))
    line("Daño y sanación",(sums.damage or pending).." daño  ·  "..(sums.healing or pending).." sanación")
    if next(objectives) then line("Objetivos",objectivesText(objectives)) end
    for i=#matches,1,-1 do
        local m=matches[i]
        line(m.zone.." · "..date("%d/%m %H:%M",m.at),
            (m.kb or pending).." remates  ·  "..(m.hk or pending).." HK  ·  "..(m.deaths or pending).." muertes\n"..
            (m.damage or pending).." daño  ·  "..(m.healing or pending).." sanación"..
            (next(m.objectives or {}) and "\n"..objectivesText(m.objectives) or ""))
    end
end
