local _,ui=...
-- Temporadas propias de Tistelti, de 30 días. Época UTC compartida por todos los clientes.
local epoch=1793836800 -- 5 de noviembre de 2026
local length=30*86400
function ui.guildSeason(now)
    return math.max(0,math.floor((now-epoch)/length))
end
function ui.seasonDates(s)
    return date("!%d/%m/%Y",epoch+s*length).." – "..date("!%d/%m/%Y",epoch+(s+1)*length).." (UTC)"
end
function ui.participationPoints(h,b,d)
    return math.min(h,100000)+20*math.min(b,1000)+4*math.min(d,500)
end
local statIDs,lastStatScan
local statNames={
    ["campos de batalla jugados"]="bg",["battlegrounds played"]="bg",
    ["campos de batalla ganados"]="bgWins",["battlegrounds won"]="bgWins",
    ["duelos ganados"]="duels",["duels won"]="duels",["duelos perdidos"]="lost",["duels lost"]="lost",
    ["muertes con honor"]="hk",["muertes con honor totales"]="hk",["total honorable kills"]="hk",["honorable kills"]="hk",
    ["muertes con honor en el mundo"]="world",["honorable kills in world"]="world",["honorable kills in the world"]="world",
    ["muertes con honor en campos de batalla"]="bgHK",["honorable kills in battlegrounds"]="bgHK",
}
local function safeCall(fn,...)
    if type(fn)~="function" then return end
    local ok,value=pcall(fn,...)
    if ok and not (issecretvalue and issecretvalue(value)) then return value end
end
local function statistic(key)
    if not GetStatisticsCategoryList or not GetStatistic or not GetCategoryNumAchievements or not GetAchievementInfo then return end
    if not statIDs or (not statIDs[key] and time()-(lastStatScan or 0)>=5) then
        local ids={}
        for _,cat in ipairs(safeCall(GetStatisticsCategoryList) or {}) do
            for i=1,safeCall(GetCategoryNumAchievements,cat) or 0 do
                local ok,id,name=pcall(GetAchievementInfo,cat,i)
                local k=ok and not (issecretvalue and issecretvalue(name)) and type(name)=="string" and statNames[name:lower()]
                if k then ids[k]=id end
            end
        end
        statIDs,lastStatScan=ids,time()
    end
    local id=statIDs and statIDs[key]
    if id then
        local raw=safeCall(GetStatistic,id)
        if type(raw)=="string" then
            raw=raw:gsub(" ",""):gsub("[%s,%.]","")
            raw=raw:match("^%d+$") and tonumber(raw) or nil
        end
        if type(raw)=="number" and raw>=0 and raw<math.huge then return math.floor(raw) end
    end
end
ui.pvpStatistic=statistic
local officialKeys={"hk","world","bgHK","bg","bgWins","duels","lost"}
function ui.capturePvPStats(db,who)
    db.pvpStats=db.pvpStats or {}
    local row=db.pvpStats[who] or {}
    local known=false
    for _,key in ipairs(officialKeys) do
        local n=statistic(key)
        if key=="hk" then n=safeCall(GetPVPLifetimeStats) or n end
        if type(n)=="number" and n>=0 and n<math.huge then row[key]=math.max(row[key] or 0,math.floor(n)) known=true end
    end
    if known then row.updated=time() db.pvpStats[who]=row end
    return db.pvpStats[who]
end
function ui.packPvPStats(row)
    local parts={row.updated}
    for _,key in ipairs(officialKeys) do parts[#parts+1]=row[key] or "-" end
    return table.concat(parts,";")
end
function ui.acceptPvPStats(db,who,body)
    if #body>160 then return end
    local fields={}
    for value in (body..";"):gmatch("([^;]*);") do fields[#fields+1]=value end
    if #fields~=#officialKeys+1 then return end
    local stamp=tonumber(fields[1])
    if not stamp or stamp<0 or stamp>time()+120 then return end
    local values={}
    for i,key in ipairs(officialKeys) do
        local raw=fields[i+1]
        if raw~="-" then
            local n=raw:match("^%d+$") and tonumber(raw)
            if not n or n>1000000000 then return end
            values[key]=n
        end
    end
    if not next(values) then return end
    db.pvpStats=db.pvpStats or {}
    local row=db.pvpStats[who] or {}
    if (row.updated or 0)>stamp then return end
    for key,n in pairs(values) do row[key]=math.max(row[key] or 0,n) end
    row.updated=stamp db.pvpStats[who]=row
    return true
end
function ui.resetWorldBaseline()
    -- La referencia pertenece a la temporada guardada, no a la sesión Lua.
end
function ui.observeParticipation(db,who)
    ui.capturePvPStats(db,who)
    local season=ui.guildSeason(time())
    db.seasons=db.seasons or {}
    db.seasons[season]=db.seasons[season] or {}
    local board=db.seasons[season]
    local guid=UnitGUID and UnitGUID("player")
    local plate=guid and TisteltiPlatesDB and (TisteltiPlatesDB.combatStats or {})[guid] or {}
    local values={hk=plate.hk,bg=statistic("bg") or plate.bg,duels=statistic("duels") or plate.duels}
    local liveHK
    if GetPVPLifetimeStats then
        local ok,n=pcall(GetPVPLifetimeStats)
        if ok and not (issecretvalue and issecretvalue(n)) and type(n)=="number" then values.hk=n liveHK=n end
    end
    local row=board[who] or {}
    local _,instanceType
    if IsInInstance then _,instanceType=IsInInstance() end
    local officialWorld=statistic("world")
    if officialWorld~=nil then
        row.world=(row.world or 0)+(row.lastWorldOfficial and math.max(0,officialWorld-row.lastWorldOfficial) or 0)
        row.lastWorldOfficial=math.max(row.lastWorldOfficial or 0,officialWorld)
    elseif instanceType=="none" and liveHK then
        local previous=row.worldBaseline
        row.world=(row.world or 0)+(previous and previous.kind=="none" and math.max(0,liveHK-previous.hk) or 0)
    end
    row.worldBaseline=liveHK and {hk=math.max(liveHK,row.worldBaseline and row.worldBaseline.hk or 0),kind=instanceType} or nil
    -- El contador del cliente y los marcadores finales pueden llegar en distinto orden.
    local history=TisteltiJourneyDB and TisteltiJourneyDB.bgHistory or {}
    if not row.bgTracking then
        row.bgTracking={base=row.bg or 0,official=0,first=#history+1}
        -- Incluir el primer marcador si esta es la primera observación del personaje.
        if not board[who] then row.bgTracking.first=1 end
    end
    local tracking=row.bgTracking
    row.last=row.last or {}
    for k,n in pairs(values) do
        if type(n)=="number" and n>=0 then
            if row.last[k] then
                local delta=math.max(0,n-row.last[k])
                if k=="bg" then tracking.official=tracking.official+delta
                else row[k]=(row[k] or 0)+delta end
            elseif k~="bg" then row[k]=row[k] or 0 end
            row.last[k]=math.max(row.last[k] or 0,n)
        end
    end
    local recorded=0
    for i=tracking.first,#history do
        if ui.guildSeason(history[i].at)==season then recorded=recorded+1 end
    end
    local deaths,remates,count=0,0,0
    for _,match in ipairs(history) do
        if ui.guildSeason(match.at)==season then
            count=count+1
            deaths=deaths and match.deaths and deaths+match.deaths
            remates=remates and match.kb and remates+match.kb
        end
    end
    if count>0 then row.bgDeaths,row.remates=deaths,remates end
    if values.bg~=nil or recorded>0 or row.bg~=nil then
        row.bg=tracking.base+math.max(recorded,tracking.official)
    end
    if next(row.last) or recorded>0 or officialWorld~=nil then
        board[who]=row
        if TisteltiJourneyDB and ui.guildPoints(row)~=nil then
            local saved=TisteltiJourneyDB.merit or {}
            TisteltiJourneyDB.merit=saved
            local earlier=ui.totalMerit(db,who,season-1) or 0
            if saved.season and saved.season<season then earlier=math.max(earlier,saved.total or 0) end
            if saved.season==season then earlier=math.max(earlier,saved.earlier or 0) end
            row.priorMerit=math.max(earlier,row.priorMerit or 0)
            local score=ui.guildPoints(row) or 0
            row.lastMerit=score
            row.earnedMerit=math.max(row.earnedMerit or 0,score)
            if saved.season==season then row.earnedMerit=math.max(row.earnedMerit,saved.earned or 0) end
            saved.season,saved.earlier,saved.earned=season,row.priorMerit,row.earnedMerit
            saved.total=saved.earlier+saved.earned
        end
        return season,row
    end
end

-- Los datos acumulados conservan su fecha original al reenviarse entre compañeros.
function ui.captureHonor(row)
    row.lifetime=(row.last or {}).hk or row.lifetime
    if UnitPVPRank and GetPVPRankInfo then
        local ok,id=pcall(UnitPVPRank,"player")
        if ok and not (issecretvalue and issecretvalue(id)) and type(id)=="number" then
            local valid,name=pcall(GetPVPRankInfo,id)
            if valid and not (issecretvalue and issecretvalue(name)) then
                row.honorName=(type(name)=="string" and name~="" and name) or (id==0 and "Sin rango" or row.honorName)
            end
        end
    end
    row.updated=time()
end

function ui.packHonor(season,r)
    local body=table.concat({season,r.updated,r.lifetime or "-",r.bg or "-",r.world or "-",r.honorName or "",r.bgDeaths or "-",r.remates or "-"},";")
    if r.priorMerit then return body..";"..r.priorMerit..";"..(r.earnedMerit or 0) end
    return body
end

function ui.acceptHonor(db,who,body)
    if type(body)~="string" or #body>240 then return end
    local original=body
    local extended,prior,earned=body:match("^(.-);(%d+);(%d+)$")
    if extended and select(2,extended:gsub(";",""))==7 then body=extended else prior,earned=nil,nil end
    local base,deaths,kb=body:match("^([^;]*;[^;]*;[^;]*;[^;]*;[^;]*;[^;]*);([%d%-]+);([%d%-]+)$")
    local season,stamp,lifetime,bg,world,name=(base or body):match("^(%d+);(%d+);([%d%-]+);([%d%-]+);([%d%-]+);([^;|%c]*)$")
    season,stamp=tonumber(season),tonumber(stamp)
    if not stamp or stamp>time()+120 or season~=ui.guildSeason(stamp) or season~=ui.guildSeason(time()) then return end
    for _,value in pairs({lifetime,bg,world,deaths,kb,prior,earned}) do
        if value~="-" and (not value:match("^%d+$") or tonumber(value)>1000000000) then return end
    end
    db.seasons=db.seasons or {} db.seasons[season]=db.seasons[season] or {}
    local row=db.seasons[season][who] or {}
    -- Una inspección solo conoce las HK históricas. No debe bloquear una ficha de temporada anterior.
    local partial=bg=="-" and world=="-" and not tonumber(kb) and not tonumber(deaths) and not prior
    local hk=tonumber(lifetime)
    if partial and hk then
        local changedName=name~="" and name~=row.honorName and stamp>=(row.updated or 0)
        if row.lifetime and row.lifetime>=hk and not changedName then return end
        row.lifetime=math.max(row.lifetime or 0,hk)
        if changedName then row.honorName=name end
        if not (row.world or row.bg or row.remates) then row.updated=stamp end
        db.seasons[season][who]=row
        return true
    end
    local previousStamp=row.honorUpdated or row.updated or 0
    if previousStamp>stamp and (row.world or row.bg or row.remates) then return end
    if row.honorBody==original then return end
    if prior then
        row.priorMerit=math.max(row.priorMerit or 0,tonumber(prior))
        row.earnedMerit=math.max(row.earnedMerit or 0,tonumber(earned))
    end
    local function merge(old,new)
        new=tonumber(new)
        if not new then return old end
        return previousStamp==stamp and math.max(old or 0,new) or new
    end
    row.bgDeaths=merge(row.bgDeaths,deaths)
    row.remates=merge(row.remates,kb)
    row.updated=stamp
    row.honorUpdated=stamp
    row.honorBody=original
    if hk then row.lifetime=math.max(hk,row.lifetime or 0) end
    row.bg=merge(row.bg,bg)
    row.world=merge(row.world,world)
    row.honorName=name~="" and name or row.honorName
    db.seasons[season][who]=row
    return true
end

-- V/Z carecen de fecha: sus contadores acumulativos nunca pueden retroceder.
-- U es la fuente de BG/mundo cuando existe una ficha fechada del propietario.
function ui.acceptParticipation(db,who,kind,season,body)
    season=tonumber(season)
    if season~=ui.guildSeason(time()) or type(body)~="string" or #body>32 then return end
    local values={}
    if kind=="V" then
        local h,b,d=body:match("^([%d%-]+),([%d%-]+),([%d%-]+)$")
        if not h then return end
        for _,v in ipairs({h,b,d}) do if v~="-" and not v:match("^%d+$") then return end end
        values={hk=tonumber(h),bg=tonumber(b),duels=tonumber(d)}
    elseif kind=="Z" and body:match("^%d+$") then values.world=tonumber(body)
    else return end
    db.seasons=db.seasons or {} db.seasons[season]=db.seasons[season] or {}
    local row=db.seasons[season][who] or {}
    for k,v in pairs(values) do
        if v<=1000000000 and not (row.honorUpdated and (k=="bg" or k=="world")) then
            row[k]=math.max(row[k] or 0,v)
        end
    end
    db.seasons[season][who]=row
    return true
end

-- Umbrales de mérito de TisteltiPlates (Honor.lua). Guild puntúa por temporada.
local ranks={{5,"Recluta"},{15,"Vigía"},{30,"Explorador"},{60,"Centinela"},
    {100,"Guardia"},{160,"Guardián"},{250,"Veterano"},{375,"Caballero"},
    {550,"Capitán"},{750,"Comandante"},{1000,"Campeón"},{1400,"Mariscal"},
    {1800,"Alto mariscal"},{2300,"Gran mariscal"},{3000,"Señor del Vuelo"}}
ui.meritRanks=ranks
ui.flightMerit=ranks[#ranks][1]
function ui.guildPoints(r)
    if r and (r.world or r.bg or r.remates) then return (r.world or 0)+20*(r.bg or 0)+2*(r.remates or 0) end
end
-- Combine season snapshots only once, including prior merit reported by the owner.
function ui.totalMerit(db,who,through)
    local seasons={}
    for season,rows in pairs(db.seasons or {}) do
        if type(season)=="number" and rows[who] and (not through or season<=through) then seasons[#seasons+1]=season end
    end
    table.sort(seasons)
    local total
    for _,season in ipairs(seasons) do
        local r=db.seasons[season][who]
        local points=ui.guildPoints(r)
        if points or r.priorMerit then
            total=math.max(total or 0,r.priorMerit or 0)+math.max(points or 0,r.earnedMerit or 0)
        end
    end
    return total
end
function ui.honorRank(points)
    if not points or points<ranks[1][1] then return end
    local i=#ranks
    while points<ranks[i][1] do i=i-1 end
    return i,ranks[i][2]
end
function ui.rankLabel(points)
    local i,name=ui.honorRank(points)
    if not i then return points and "Sin rango" or "—" end
    local art=ui.rankArt and ui.rankArt(i) or ("|TInterface\\\\AddOns\\\\TisteltiGuild\\\\Media\\\\Honor"..i..":26:26|t")
    return art.." "..name
end
function ui.rankLegend()
    local lines={"Mérito acumulado · 20 puntos por BG jugado · 2 por remate en BG · 1 por HK en el mundo."}
    for _,rank in ipairs(ranks) do lines[#lines+1]=ui.rankLabel(rank[1]).."   "..rank[1].." puntos" end
    return lines
end
function ui.guildHonorStanding(db,season,who)
    local rows=(db.seasons or {})[season] or {}
    local own=rows[who]
    local points=ui.guildPoints(own)
    if points==nil then return end
    local pos,total=1,0
    for key,r in pairs(rows) do
        local other=ui.guildPoints(r)
        if other and (season~=ui.guildSeason(time()) or key==who or not next(db.roster or {}) or db.roster[key]) then
            total=total+1
            if other>points then pos=pos+1 end
        end
    end
    return pos,total
end

function ui.orderHonorBoard(board,order)
    for _,v in ipairs(board) do
        local r=v.r
        if order=="bg" then
            v.points=(r.bg or r.remates) and 20*(r.bg or 0)+2*(r.remates or 0)
            v.score=v.points
        else
            v.points=r.world
            if order=="world" then v.score=r.world else v.score=r.lifetime end
        end
    end
    table.sort(board,function(a,b)
        if a.score==b.score then return a.who<b.who end
        return (a.score or -1)>(b.score or -1)
    end)
    local last,place
    for i,v in ipairs(board) do
        if v.score~=last then place,last=i,v.score end
        v.place=v.score and place
    end
end

local tableFrame
function ui.officialPvPBoard(db,me,world,byTotal)
    local people={[me]=true}
    for who in pairs(db.roster or {}) do people[who]=true end
    for who in pairs(db.pvpStats or {}) do
        if not next(db.roster or {}) or db.roster[who] then people[who]=true end
    end
    local board={}
    for who in pairs(people) do
        local r=(db.pvpStats or {})[who] or {}
        local fallback
        for _,rows in pairs(db.seasons or {}) do
            local old=rows[who]
            if old and old.lifetime then fallback=math.max(fallback or 0,old.lifetime) end
        end
        local hk=r.hk or fallback
        local score
        if world then
            if byTotal then score=hk else score=r.world end
        else
            if byTotal then score=r.bg else score=r.bgHK end
        end
        board[#board+1]={who=who,r=r,hk=hk,score=score}
    end
    table.sort(board,function(a,b)
        if a.score==b.score then return a.who<b.who end
        return (a.score or -1)>(b.score or -1)
    end)
    local last,place
    for i,v in ipairs(board) do
        if v.score~=last then last,place=v.score,i end
        v.place=v.score~=nil and place or nil
    end
    return board
end
function ui.hideSeasonBoard()
    if tableFrame then tableFrame:Hide() end
end
function ui.seasonBoard(parent,board,season,dates,world,official)
    if not tableFrame then
        tableFrame=CreateFrame("Frame",nil,parent)
        tableFrame:SetPoint("TOPLEFT")
        tableFrame:SetWidth(836)
        tableFrame.rows={}
    end
    local f=tableFrame
    local function row(i,values,header)
        local r=f.rows[i]
        if not r then
            r=CreateFrame("Frame",nil,f)
            f.rows[i]=r
            r:SetPoint("TOPLEFT",0,-(i-1)*32)
            r:SetSize(836,31)
            ui.guildSurface(r,0,0,836,31,i%2==0 and .93 or .97)
            r.cells={}
            for j,x in ipairs({10,82,300,440,590,707}) do
                local t=r:CreateFontString(nil,"OVERLAY","GameFontHighlight")
                t:SetPoint("LEFT",x,0)
                r.cells[j]=t
            end
        end
        for j,v in ipairs(values) do
            r.cells[j]:SetText(v)
            r.cells[j]:SetTextColor(1,header and .82 or .94,header and .48 or .85)
        end
        r:Show()
    end
    if official then
        row(1,{"Puesto","Personaje · Histórico",world and "HK mundo" or "BG jugados",world and "HK en BG" or "BG ganados",world and "HK totales" or "HK en BG","Datos"},true)
    else
        row(1,{"Puesto","Personaje · T"..season,world and "HK registradas" or "Muertes en BG","Puntos Tistelti","Rango Tistelti",world and "HK totales" or ""},true)
    end
    for i,v in ipairs(board) do
        if official then
            local r=v.r
            row(i+1,{v.place or "—",ui.short(v.who),
                (world and r.world or (not world and r.bg)) or "—",
                (world and r.bgHK or (not world and r.bgWins)) or "—",
                (world and v.hk or (not world and r.bgHK)) or "—",
                r.updated and date("%d/%m %H:%M",r.updated) or "Pendiente"})
        else
            row(i+1,{v.place or "—",ui.short(v.who),v.n or "—",v.points or "—",ui.rankLabel(v.merit),world and (v.r.lifetime or "—") or ""})
        end
    end
    for i=#board+2,#f.rows do f.rows[i]:Hide() end
    if not f.note then
        f.note=f:CreateFontString(nil,"OVERLAY","GameFontHighlight")
        f.note:SetWidth(815) f.note:SetJustifyH("LEFT")
    end
    f.note:ClearAllPoints()
    f.note:SetPoint("TOPLEFT",10,-(#board+1)*32-14)
    f.note:SetText(dates)
    local height=(#board+1)*32+f.note:GetStringHeight()+36
    f:SetHeight(height) parent:SetHeight(height) f:Show()
end
