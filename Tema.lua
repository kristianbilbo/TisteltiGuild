local _, ui = ...
local white = "Interface\\Buttons\\WHITE8X8"
local function border(frame, size)
    frame:SetBackdrop({bgFile=white, edgeFile=white, edgeSize=size})
    frame:SetBackdropBorderColor(.86,.66,.29,1)
end
function ui.panel(frame,externalLogo)
    border(frame,2)
    frame:SetBackdropColor(.035,.095,.18,.98)
    local function ornament(file,width,height,anchor,x,y)
        local tex=frame:CreateTexture(nil,"ARTWORK")
        tex:SetTexture("Interface\\AddOns\\TisteltiGuild\\Media\\"..file)
        tex:SetSize(width,height)
        tex:SetPoint("CENTER",frame,anchor,x,y)
        return tex
    end
    local left=ornament("Wings",185,200,"TOPLEFT",-60,8)
    left:SetTexCoord(0,.49,0,1)
    local right=ornament("Wings",185,200,"TOPRIGHT",60,8)
    right:SetTexCoord(.51,1,0,1)
    local trim=frame:CreateTexture(nil,"BORDER")
    trim:SetColorTexture(.61,.43,.17,.85)
    trim:SetPoint("TOPLEFT",12,-5)
    trim:SetPoint("TOPRIGHT",-12,-5)
    trim:SetHeight(1)
    if not externalLogo then ornament("Assassin",74,74,"TOP",0,16) end
end
function ui.button(parent)
    local b=CreateFrame("Button",nil,parent,"BackdropTemplate")
    border(b,1)
    b:SetBackdropColor(.035,.065,.11,1)
    -- Usa el relieve original del cliente y retira el pigmento rojo antes de teñirlo.
    local function skin(file,r,g,blue)
        local t=b:CreateTexture(nil,"ARTWORK")
        t:SetTexture("Interface\\Buttons\\UI-Panel-Button-"..file)
        t:SetTexCoord(0,.625,0,.6875)
        t:SetPoint("TOPLEFT",1,-1)
        t:SetPoint("BOTTOMRIGHT",-1,1)
        t:SetDesaturated(true)
        t:SetVertexColor(r,g,blue)
        t:SetAlpha(file=="Highlight" and .45 or .16)
        return t
    end
    b:SetNormalTexture(skin("Up",.47,.76,1))
    b:SetPushedTexture(skin("Down",.39,.65,.95))
    b:SetDisabledTexture(skin("Disabled",.53,.58,.66))
    b:SetHighlightTexture(skin("Highlight",.35,.67,1),"ADD")
    b:SetPushedTextOffset(1,-1)
    b:SetNormalFontObject(GameFontNormalSmall)
    b:SetHighlightFontObject(GameFontHighlightSmall)
    b:SetDisabledFontObject(GameFontDisableSmall)
    return b
end


-- Retira sólo el reino real; en Forever el guion también separa apellidos.
function ui.short(name)
    name=name or ""
    local realm=GetNormalizedRealmName and GetNormalizedRealmName() or ""
    local head,suffix=name:match("^(.*)%-([^%-]+)$")
    if head and (suffix==realm or suffix:lower():match("^camwow.*realm")) then name=head end
    return (name:gsub("%-"," "))
end
function ui.storyText(text)
    local realm=GetNormalizedRealmName and GetNormalizedRealmName() or ""
    if realm~="" then text=text:gsub("%-"..realm:gsub("(%W)","%%%1"),"") end
    return (text:gsub("%-[Cc][Aa][Mm][Ww][Oo][Ww][%w_]*", ""))
end


-- La navegación conserva el mismo encuadre al cambiar entre secciones.
function ui.guildBackdrop(parent)
    local scene=parent:CreateTexture(nil,"BACKGROUND",nil,2)
    scene:SetPoint("TOPLEFT",2,-2)
    scene:SetPoint("BOTTOMRIGHT",-2,2)
    local shade=parent:CreateTexture(nil,"BACKGROUND",nil,3)
    shade:SetAllPoints(scene)
    shade:SetColorTexture(.018,.038,.065,.64)
    return function(file,contrast)
        shade:SetColorTexture(.018,.038,.065,contrast or .64)
        scene:SetTexture("Interface\\AddOns\\TisteltiGuild\\Media\\"..file)
    end
end

function ui.guildSurface(parent,x,y,width,height,opacity)
    local layer=parent:CreateTexture(nil,"BACKGROUND",nil,5)
    layer:SetPoint("TOPLEFT",x,y)
    layer:SetSize(width,height)
    layer:SetColorTexture(.025,.047,.075,opacity)
    return layer
end

function ui.guildNavStyle(button,style,selected)
    local classic=style==2
    button:GetNormalTexture():SetAlpha(classic and .9 or 0)
    button:SetBackdropColor(selected and .15 or .035,selected and .24 or .075,selected and .33 or .115,style==3 and .55 or .94)
    local gold=selected or classic
    button:SetBackdropBorderColor(gold and .76 or .14,gold and .56 or .22,gold and .26 or .29,style==3 and not selected and 0 or 1)
    local label=button:GetFontString()
    if STANDARD_TEXT_FONT then label:SetFont(STANDARD_TEXT_FONT,14,"") end
    label:SetShadowOffset(1,-1)
end

local validProfessionIDs={[129]=true,[164]=true,[165]=true,[171]=true,[182]=true,[185]=true,[186]=true,[197]=true,[202]=true,[333]=true,[356]=true,[393]=true}
local validProfessionNames={
    Alquimia=true,Desuello=true,Desollar=true,Encantamiento=true,["Herrería"]=true,["Herboristería"]=true,
    ["Botánica"]=true,["Ingeniería"]=true,["Minería"]=true,["Peletería"]=true,Costura=true,["Sastrería"]=true,
    Cocina=true,Pesca=true,["Primeros auxilios"]=true,
    Alchemy=true,Enchanting=true,Blacksmithing=true,Engineering=true,Mining=true,Leatherworking=true,
    Tailoring=true,Cooking=true,Fishing=true,Skinning=true,Herbalism=true,["First Aid"]=true,
}
function ui.hasProfession(r)
    local id=tonumber(r.professionID)
    if id and id>0 then return validProfessionIDs[id]==true end
    return validProfessionNames[r.prof]==true
end

local crestColors={{"Original",1,1,1},{"Oro",1,.83,.45},{"Plata",.76,.88,1},{"Carmesí",1,.52,.52}}
local motifs={"Corcel de bronce","Corcel de oro","Corcel rampante","Ciervo de plata","Carnero","Oso de plata",
    "Garra de oso","Lobo de plata","León","Águila de oro","Dientes de sable","Grifo","Hipogrifo","León de la Alianza","Dragón de bronce"}
local automatic=16
-- Tamaño de textura y esquina superior respecto al centro del retrato nativo.
local geometry={
    {2.077,1.769,-1.372,1.141},{2.090,1.641,-1.385,1.077},{2.103,1.808,-1.397,1.192},
    {2.103,1.833,-1.397,1.231},{2.077,1.641,-1.372,1.026},{2.103,1.551,-1.397,.923},
    {1.958,2.250,-1.278,1.486},{1.917,2.167,-1.264,1.431},{2.222,2.417,-1.417,1.583},
    {2,2.097,-1.319,1.417},{1.944,2.111,-1.333,1.444},{2.236,2.111,-1.542,1.431},
    {3.778,2.639,-1.25,1.681},{5.203,2.363,-1.429,1.390},{5.339,2.193,-1.261,1.228}}
local crestFrames={}
local function crestStyle(unit)
    TisteltiJourneyDB.crests=TisteltiJourneyDB.crests or {}
    local style=TisteltiJourneyDB.crests[unit] or {emblem=automatic,color=1}
    if not style.fourteenRanks then
        if style.emblem==7 then style.emblem=automatic end
        style.fourteenRanks=true
    end
    if not style.fifteenRanks then
        if style.emblem==15 then style.emblem=automatic end
        style.fifteenRanks=true
    end
    TisteltiJourneyDB.crests[unit]=style
    return style
end
-- Cada par codifica un blasón hexadecimal (1–E) y un color (1–4).
local defaultHeraldry="112131415161718191A1B1C1D1E1F1"
local oldSlots={1,3,6,8,12,13}
function ui.validHeraldry(code)
    if type(code)~="string" then return false end
    return (#code==30 and code:gsub("[1-9A-F][1-4]","")=="") or (#code==28 and code:gsub("[1-9A-E][1-4]","")=="") or
        (#code==12 and code:gsub("[1-6][1-4]","")=="")
end
local function heraldryCode(db)
    local code=db.heraldry
    if not ui.validHeraldry(code) then return defaultHeraldry end
    if #code==30 then return code end
    if #code==28 then return code.."F1" end
    local full=defaultHeraldry
    for i,tier in ipairs(oldSlots) do
        local k=tier*2-1
        full=full:sub(1,k-1)..code:sub(i*2-1,i*2)..full:sub(k+2)
    end
    return full
end
local function guildDesign(db,rank)
    local code=heraldryCode(db)
    local i=rank*2-1
    return tonumber(code:sub(i,i),16),tonumber(code:sub(i+1,i+1))
end
function ui.rankArt(rank)
    local db=ui.guildState and ui.guildState() or {}
    local emblem,color=guildDesign(db,rank)
    local c=crestColors[color]
    return ("|TInterface\\\\AddOns\\\\TisteltiGuild\\\\Media\\\\Honor%d:26:26:0:0:64:64:0:64:0:64:%d:%d:%d|t"):format(
        emblem,math.floor(255*c[2]),math.floor(255*c[3]),math.floor(255*c[4]))
end
local function frameFile(emblem,color)
    local directory="Interface\\AddOns\\TisteltiGuild\\Media\\"
    if color>1 then return directory.."Acabados\\R"..emblem.."_"..color end
    return directory.."Retrato"..emblem
end
local goals={
    {"Original",0,"Disponible desde el inicio"},
    {"Oro",5,"Derrota a 5 jefes en expediciones registradas"},
    {"Plata",5,"Completa 5 campos de batalla"},
    {"Carmesí",25,"Participa en 25 bajas honorables en mundo abierto"}}
function ui.recordFrameGoals(db,who)
    local journal=TisteltiJourneyDB
    if not journal or not who then return end
    local progress=journal.frameProgress or {}
    journal.frameProgress=progress
    local stats=(db.stats or {})[who]
    local bosses=stats and tonumber(stats.body:match("^%d+,(%d+)"))
    local bg,world=0,0
    for _,rows in pairs(db.seasons or {}) do
        local r=rows[who]
        if r then bg=bg+(r.bg or 0) world=world+(r.world or 0) end
    end
    progress[2]=math.max(progress[2] or 0,bosses or 0)
    progress[3]=math.max(progress[3] or 0,bg,#(journal.bgHistory or {}))
    progress[4]=math.max(progress[4] or 0,world)
    progress.merit=math.max(progress.merit or 0,ui.totalMerit(db,who) or 0,(journal.merit or {}).total or 0)
end
local function availableColor(i)
    return i==1 or ((TisteltiJourneyDB.frameProgress or {})[i] or 0)>=goals[i][2]
end
local function playerTier()
    local progress=TisteltiJourneyDB.frameProgress or {}
    return math.max(ui.honorRank(progress.merit) or 0,ui.unitGuildRank("player") or 0)
end
function ui.frameAchievements()
    local cards={}
    local progress=TisteltiJourneyDB.frameProgress or {}
    for i,goal in ipairs(goals) do
        local count=math.min(progress[i] or 0,goal[2])
        cards[#cards+1]={title="Acabado · "..goal[1],text=goal[3].."\n"..(availableColor(i) and "Desbloqueado" or count.." / "..goal[2]),
            icon=frameFile(1,i),artWidth=52}
    end
    local tier=playerTier()
    for i,rank in ipairs(ui.meritRanks) do
        cards[#cards+1]={title=rank[2].." · "..motifs[i],text="Marco de retrato · "..rank[1].." de mérito acumulado\n"..
            (tier>=i and "Desbloqueado" or (progress.merit or 0).." / "..rank[1]),icon=frameFile(i,1),artWidth=geometry[i][1]/geometry[i][2]*46}
    end
    return cards
end
function ui.guildCrestCards(db,change)
    local cards={}
    for rank,label in ipairs(ui.rankLegend()) do
        if rank>1 then
            local tier=rank-1
            local emblem,color=guildDesign(db,tier)
            local function edit(e,c)
                local code=heraldryCode(db)
                local i=tier*2-1
                change(code:sub(1,i-1)..("%X%d"):format(e,c)..code:sub(i+2))
            end
            cards[tier]={title=(label:match("|t (.+)") or label),text=motifs[emblem].." · "..crestColors[color][1],
                icon=frameFile(emblem,color),artWidth=46*geometry[emblem][1]/geometry[emblem][2],
                actions=change and {{"Cambiar escudo",function() edit(emblem%tier+1,color) end},
                                    {"Cambiar color",function() edit(emblem,color%#crestColors+1) end}} or nil}
        end
    end
    return cards
end
local function resolveCrest(unit,style)
    if style.emblem~=automatic then
        local unlocked=playerTier()
        return style.emblem<=unlocked and style.emblem or 0,availableColor(style.color) and style.color or 1
    end
    local rank=unit=="player" and playerTier() or ui.unitGuildRank(unit)
    if rank and rank>0 then
        local emblem,color=guildDesign(ui.guildState(),rank)
        return emblem<=rank and emblem or rank,availableColor(color) and color or 1
    end
    return 0,1
end
local function portraitFor(unit,host)
    local container=unit=="player" and host.PlayerFrameContainer or host.TargetFrameContainer
    if container and container.Portrait then return container.Portrait end
    local content=host.TargetFrameContent and host.TargetFrameContent.TargetFrameContentMain
    return host.portrait or host.Portrait or (content and content.Portrait) or
        (unit=="player" and (PlayerPortrait or PlayerFramePortrait)) or
        (unit=="target" and TargetFramePortrait)
end
function ui.applyCrests()
    if not TisteltiJourneyDB then return end
    if TisteltiJourneyDB.hideRankFrames~=false then
        for _,texture in pairs(crestFrames) do texture:Hide() end
        return
    end
    if InCombatLockdown() then
        if crestFrames.target and crestStyle("target").emblem==automatic then crestFrames.target:Hide() end
        return
    end
    for _,unit in ipairs({"player","target"}) do
        local host=({player=PlayerFrame,target=TargetFrame})[unit]
        local style=crestStyle(unit)
        local emblem,color=resolveCrest(unit,style)
        if host and (emblem>0 or crestFrames[unit]) then
            local tex=crestFrames[unit]
            local portrait=portraitFor(unit,host)
            local width=portrait and portrait:GetWidth()
            local height=portrait and portrait:GetHeight()
            if emblem>0 and width and width>0 and height and height>0 then
                if not tex then
                    tex=portrait:GetParent():CreateTexture(nil,"OVERLAY",nil,7)
                    crestFrames[unit]=tex
                end
                local g=geometry[emblem]
                tex:SetSize(width*g[1],height*g[2])
                tex:ClearAllPoints()
                local target=unit=="target"
                tex:SetPoint(target and "TOPRIGHT" or "TOPLEFT",portrait,"CENTER",(target and -1 or 1)*width*g[3],height*g[4])
                if unit=="target" then tex:SetTexCoord(1,0,0,1) else tex:SetTexCoord(0,1,0,1) end
                tex:SetTexture(frameFile(emblem,color))
                tex:SetVertexColor(1,1,1) tex:Show()
            elseif tex then tex:Hide() end
        end
    end
end
function ui.frameChoices(unit,refresh)
    local style=crestStyle(unit)
    local emblem,color=resolveCrest(unit,style)
    local function choose(e,c)
        style.emblem,style.color=e,c
        ui.applyCrests() refresh()
    end
    local cards={{title="Según el rango",text="Heráldica de la hermandad",
        actions={{style.emblem==automatic and "Seleccionado" or "Usar rango",function() choose(automatic,1) end}}}}
    for i=1,playerTier() do
        local frame=i
        cards[#cards+1]={title=motifs[i],text=ui.meritRanks[i][2],icon=frameFile(i,color),artWidth=46*geometry[i][1]/geometry[i][2],
            actions={{style.emblem==i and "Seleccionado" or "Equipar",function() choose(frame,color) end}}}
    end
    if emblem>0 and emblem<=playerTier() then
        for i,goal in ipairs(goals) do
            if availableColor(i) then
                local finish=i
                cards[#cards+1]={title="Acabado · "..goal[1],text=motifs[emblem],icon=frameFile(emblem,i),artWidth=46*geometry[emblem][1]/geometry[emblem][2],
                    actions={{color==i and "En uso" or "Aplicar",function()
                        if emblem<=playerTier() then choose(emblem,finish) end
                    end}}}
            end
        end
    end
    return cards
end

-- Selectores de marcos personales: solamente recompensas desbloqueadas.
function ui.personalFrameSelectors(panel,unit,refresh)
    if not panel.frameMenu then
        local function label(text,x,y)
            local f=panel:CreateFontString(nil,"OVERLAY","GameFontNormal")
            f:SetPoint("TOPLEFT",x,y) f:SetText(text)
            return f
        end
        label("Marco personal",12,-12)
        label("Acabado",12,-82)
        local function menu(y)
            local f=CreateFrame("Frame",nil,panel,"UIDropDownMenuTemplate")
            f:SetPoint("TOPLEFT",0,y)
            UIDropDownMenu_SetWidth(f,260)
            return f
        end
        panel.frameMenu=menu(-30)
        panel.finishMenu=menu(-100)
        panel.preview=panel:CreateTexture(nil,"ARTWORK")
        panel.preview:SetPoint("TOPLEFT",350,-12)
        panel.status=panel:CreateFontString(nil,"OVERLAY","GameFontHighlight")
        panel.status:SetPoint("TOPLEFT",350,-148)
    end
    local style=crestStyle(unit)
    local tier=playerTier()
    local emblem,color=resolveCrest(unit,style)
    local function choose(e,c)
        style.emblem,style.color=e,c
        ui.applyCrests() refresh()
    end
    UIDropDownMenu_Initialize(panel.frameMenu,function(_,level)
        local info=UIDropDownMenu_CreateInfo()
        info.text="Automático según rango"
        info.checked=style.emblem==automatic
        info.func=function() choose(automatic,1) end
        UIDropDownMenu_AddButton(info,level)
        for i=1,tier do
            local e=i
            local item=UIDropDownMenu_CreateInfo()
            item.text=motifs[e] item.checked=style.emblem==e
            item.func=function() choose(e,color) end
            UIDropDownMenu_AddButton(item,level)
        end
    end)
    UIDropDownMenu_SetText(panel.frameMenu,style.emblem==automatic and "Automático según rango" or (motifs[emblem] or "Sin marco disponible"))
    UIDropDownMenu_Initialize(panel.finishMenu,function(_,level)
        for i,goal in ipairs(goals) do
            if availableColor(i) then
                local c=i
                local info=UIDropDownMenu_CreateInfo()
                info.text=goal[1] info.checked=color==c
                info.func=function() if emblem>0 then choose(emblem,c) end end
                UIDropDownMenu_AddButton(info,level)
            end
        end
    end)
    UIDropDownMenu_SetText(panel.finishMenu,crestColors[color][1])
    if emblem>0 then
        panel.preview:SetTexture(frameFile(emblem,color))
        panel.preview:SetSize(120*geometry[emblem][1]/geometry[emblem][2],120)
        panel.preview:Show()
        panel.status:SetText(motifs[emblem].." · "..crestColors[color][1])
    else
        panel.preview:Hide()
        panel.status:SetText("Sin marco desbloqueado")
    end
end
