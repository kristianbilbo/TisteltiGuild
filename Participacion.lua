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
local statIDs
local function statistic(key)
    if not GetStatisticsCategoryList or not GetStatistic then return end
    if not statIDs then
        local ids={}
        local names={["campos de batalla jugados"]="bg",["battlegrounds played"]="bg",["duelos ganados"]="duels",["duels won"]="duels",["duelos perdidos"]="lost",["duels lost"]="lost"}
        for _,cat in ipairs(GetStatisticsCategoryList() or {}) do
            for i=1,GetCategoryNumAchievements(cat) do
                local id,name=GetAchievementInfo(cat,i)
                local k=name and names[name:lower()]
                if k then ids[k]=id end
            end
        end
        if next(ids) then statIDs=ids end
    end
    local id=statIDs and statIDs[key]
    if id then
        local raw=GetStatistic(id)
        if type(raw)=="string" and not (issecretvalue and issecretvalue(raw)) then
            return tonumber((raw:gsub("[ ,%.]","")))
        end
    end
end
ui.pvpStatistic=statistic
local previousHK,previousRow
function ui.resetWorldBaseline()
    previousHK,previousRow=nil,nil
end
function ui.observeParticipation(db,who)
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
    local row=board[who] or {hk=0,bg=0,duels=0}
    local _,instanceType
    if IsInInstance then _,instanceType=IsInInstance() end
    if instanceType=="none" and liveHK then
        row.world=(row.world or 0)+(previousRow==row and math.max(0,liveHK-previousHK) or 0)
        previousHK,previousRow=liveHK,row
    else
        ui.resetWorldBaseline()
    end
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
            end
            row.last[k]=n
        end
    end
    local recorded=0
    for i=tracking.first,#history do
        if ui.guildSeason(history[i].at)==season then recorded=recorded+1 end
    end
    row.bg=tracking.base+math.max(recorded,tracking.official)
    if next(row.last) or recorded>0 then board[who]=row return season,row end
end

local tableFrame
function ui.hideSeasonBoard()
    if tableFrame then tableFrame:Hide() end
end
function ui.seasonBoard(parent,board,season,dates,world)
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
            ui.guildSurface(r,0,0,836,31,i%2==0 and .75 or .88)
            r.cells={}
            for j,x in ipairs({10,100,510}) do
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
    row(1,{"Puesto","Personaje · Temporada "..season,world and "Bajas honorables en el mapa" or "Campos jugados"},true)
    for i,v in ipairs(board) do
        row(i+1,{"|TInterface\\Icons\\INV_Shield_04:17|t "..i,ui.short(v.who),v.n})
    end
    for i=#board+2,#f.rows do f.rows[i]:Hide() end
    if not f.note then
        f.note=f:CreateFontString(nil,"OVERLAY","GameFontHighlight")
        f.note:SetWidth(815) f.note:SetJustifyH("LEFT")
    end
    f.note:ClearAllPoints()
    f.note:SetPoint("TOPLEFT",10,-(#board+1)*32-14)
    f.note:SetText((#board==0 and "Sin registros de esta temporada.\n" or "")..dates..
        (world and "\nCada baja honorable registrada en el mundo abierto suma una. Se excluyen las instancias." or
        "\nCada campo de batalla jugado suma uno, tanto en victoria como en derrota."))
    local height=(#board+1)*32+f.note:GetStringHeight()+36
    f:SetHeight(height) parent:SetHeight(height) f:Show()
end
