local _,ui=...
local cards={}
local expanded={}
local portraits={}
local portraitStorage=CreateFrame("Frame")
portraitStorage:Hide()
-- Las caras generadas no son archivos: conservar la textura, no GetTexture().
function ui.captureGearPortrait(db,who,token)
    if not who or not UnitExists(token) then return end
    local _,race=UnitRace(token)
    local sex=UnitSex(token)
    if issecretvalue and (issecretvalue(race) or issecretvalue(sex)) then return end
    if race and (sex==2 or sex==3) then
        db.gearFaces=db.gearFaces or {}
        db.gearFaces[who]={race=race,sex=sex}
    end
    if not SetPortraitTexture or (UnitIsVisible and not UnitIsVisible(token)) then return end
    local entry=portraits[who]
    if not entry then
        local texture=portraitStorage:CreateTexture(nil,"ARTWORK")
        local mask=portraitStorage:CreateMaskTexture()
        mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
        mask:SetAllPoints(texture)
        texture:AddMaskTexture(mask)
        entry={texture=texture,mask=mask}
        portraits[who]=entry
    end
    SetPortraitTexture(entry.texture,token)
end
local function paintPortrait(card,db,who)
    if card.face then card.face:Hide() card.face=nil end
    card.portrait:SetTexCoord(0,1,0,1)
    card.portrait:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
    card.portrait:Show()
    local entry=portraits[who]
    if entry then
        entry.texture:SetParent(card.header)
        entry.mask:SetParent(card.header)
        entry.texture:ClearAllPoints()
        entry.texture:SetAllPoints(card.portrait)
        entry.texture:Show()
        card.portrait:Hide()
        card.face=entry.texture
    else
        local face=(db.gearFaces or {})[who]
        if face and C_Texture and C_Texture.GetAtlasInfo then
            local suffix=face.race:lower().."-"..(face.sex==3 and "female" or "male")
            for _,prefix in ipairs({"raceicon128-","raceicon-"}) do
                local atlas=prefix..suffix
                if C_Texture.GetAtlasInfo(atlas) then card.portrait:SetAtlas(atlas) break end
            end
        elseif CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[(db.classes or {})[who]] then
            card.portrait:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
            card.portrait:SetTexCoord(unpack(CLASS_ICON_TCOORDS[db.classes[who]]))
        end
    end
end
ui.paintGuildPortrait=paintPortrait
local SLOT_NAMES={"Cabeza","Cuello","Hombros","Camisa","Pecho","Cintura","Piernas","Pies","Muñecas","Manos","Anillo","Anillo","Abalorio","Abalorio","Espalda","Mano principal","Mano secundaria","A distancia","Tabardo"}
function ui.gearSummary(db,who)
    local entries={}
    for slot,id in ((db.gear or {})[who] or ""):gmatch("(%d+)=(%d+)") do
        entries[#entries+1]={slot=tonumber(slot),id=tonumber(id)}
    end
    table.sort(entries,function(a,b) return a.slot<b.slot end)
    local lines={}
    for _,entry in ipairs(entries) do
        local name,link=C_Item.GetItemInfo(entry.id)
        local icon=C_Item.GetItemIconByID(entry.id) or 134400
        lines[#lines+1]="|T"..icon..":20:20|t "..(SLOT_NAMES[entry.slot] or "Equipo").." · "..(link or name or ("Objeto #"..entry.id))
    end
    return #lines>0 and table.concat(lines,"\n") or "Equipo pendiente de compartir por este personaje."
end
local function panel(frame)
    frame:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
    frame:SetBackdropColor(.025,.045,.08,.96)
    frame:SetBackdropBorderColor(.66,.49,.22,1)
end
local function label(parent,font,x,y,width)
    local text=parent:CreateFontString(nil,"OVERLAY",font)
    text:SetPoint("TOPLEFT",x,y)
    text:SetWidth(width)
    text:SetJustifyH("LEFT")
    return text
end
local function createCard(parent)
    local card=CreateFrame("Frame",nil,parent,"BackdropTemplate")
    panel(card)
    card.header=CreateFrame("Button",nil,card,"BackdropTemplate")
    card.header:SetPoint("TOPLEFT",8,-8)
    card.header:SetPoint("TOPRIGHT",-8,-8)
    card.header:SetHeight(64)
    panel(card.header)
    card.portrait=card.header:CreateTexture(nil,"ARTWORK")
    card.portrait:SetSize(52,52)
    card.portrait:SetPoint("LEFT",6,0)
    local mask=card.header:CreateMaskTexture()
    mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
    mask:SetAllPoints(card.portrait)
    card.portrait:AddMaskTexture(mask)
    card.ring=card.header:CreateTexture(nil,"BORDER")
    card.ring:SetTexture("Interface\\AddOns\\TisteltiGuild\\Media\\Circle")
    card.ring:SetVertexColor(.86,.66,.29)
    card.ring:SetSize(58,58)
    card.ring:SetPoint("CENTER",card.portrait,"CENTER")
    card.name=label(card.header,"GameFontNormal",66,-12,1)
    card.name:SetPoint("TOPRIGHT",-8,-12)
    card.name:SetWidth(0)
    card.name:SetJustifyH("CENTER")
    card.name:SetWordWrap(true)
    card.name:SetHeight(30)
    card.detail=label(card.header,"GameFontHighlightSmall",66,-44,1)
    card.detail:SetPoint("TOPRIGHT",-8,-44)
    card.detail:SetWidth(0)
    card.detail:SetJustifyH("CENTER")
    card.items={}
    return card
end
local function itemRow(card,index,width)
    local row=card.items[index]
    if not row then
        row=CreateFrame("Button",nil,card)
        row:SetHeight(36)
        row:SetPoint("TOPLEFT",10,-82-(index-1)*38)
        row.icon=row:CreateTexture(nil,"ARTWORK")
        row.icon:SetSize(30,30)
        row.icon:SetPoint("LEFT")
        row.slot=label(row,"GameFontNormalSmall",38,-1,1)
        row.name=label(row,"GameFontHighlightSmall",38,-16,1)
        row.name:SetWordWrap(false)
        row:SetScript("OnEnter",function(self)
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
            GameTooltip:SetHyperlink("item:"..self.itemID)
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave",function() GameTooltip:Hide() end)
        row:SetScript("OnClick",function(self)
            local _,link=C_Item.GetItemInfo(self.itemID)
            if link and HandleModifiedItemClick then HandleModifiedItemClick(link) end
        end)
        card.items[index]=row
    end
    row:SetWidth(width-20)
    row.slot:SetWidth(width-64)
    row.name:SetWidth(width-64)
    return row
end
function ui.hideGear()
    for _,card in ipairs(cards) do
        if card.face then card.face:Hide() card.face=nil end
        card:Hide()
    end
end
function ui.gear(parent,db,key,selected,refresh)
    ui.hideGear()
    local people={}
    local function unit(token)
        if not UnitExists(token) then return end
        local name,realm=UnitFullName(token)
        if not name or (issecretvalue and (issecretvalue(name) or issecretvalue(realm))) then return end
        local who=key(name.."-"..((realm and realm~="") and realm or ui.guildRealm()))
        ui.captureGearPortrait(db,who,token)
    end
    unit("player")
    unit("target")
    unit("focus")
    local raid=IsInRaid()
    for i=1,(raid and GetNumGroupMembers() or GetNumSubgroupMembers()) do unit((raid and "raid" or "party")..i) end
    for who,gear in pairs(db.gear or {}) do if not selected or who==selected then people[#people+1]={who=who,gear=gear} end end
    for who in pairs(db.roster or {}) do
        if not (db.gear or {})[who] and (not selected or who==selected) then people[#people+1]={who=who,gear="",pending=true} end
    end
    table.sort(people,function(a,b) return a.who<b.who end)
    local width=(parent:GetWidth()-16)/2
    local top=0
    for i,person in ipairs(people) do
        local card=cards[i]
        if not card then card=createCard(parent) cards[i]=card end
        local entries={}
        for slot,id in person.gear:gmatch("(%d+)=(%d+)") do entries[#entries+1]={slot=tonumber(slot),id=tonumber(id)} end
        table.sort(entries,function(a,b) return a.slot<b.slot end)
        card:SetWidth(width)
        local who=person.who
        local open=expanded[who]
        card:SetHeight(open and (92+#entries*38) or 80)
        card.header:SetScript("OnClick",function() expanded[who]=not expanded[who] refresh() end)
        card:ClearAllPoints()
        card:SetPoint("TOPLEFT",((i-1)%2)*(width+16),-top)
        -- El guion separa el apellido en Forever; conservarlo en la placa.
        local first,last=person.who:match("^([^-]+)%-(.+)$")
        card.name:SetText(first and (last==GetNormalizedRealmName() and first or first.." "..last) or person.who)
        paintPortrait(card,db,key(person.who))
        local class=(db.classes or {})[who]
        local color=class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
        card.header:SetBackdropColor(color and color.r*.27 or .03,color and color.g*.27 or .05,color and color.b*.27 or .08,.92)
        card:SetBackdropBorderColor(color and color.r or .64,color and color.g or .49,color and color.b or .25,.72)
        card.name:SetTextColor(color and color.r or 1,color and color.g or .85,color and color.b or .6)
        card.detail:SetText(person.pending and "Equipo pendiente de compartir" or (class and ((LOCALIZED_CLASS_NAMES_MALE or {})[class] or class).." · " or "")..#entries.." piezas · "..(open and "Ocultar" or "Desplegar"))
        for j,entry in ipairs(entries) do
            local row=itemRow(card,j,width)
            row.itemID=entry.id
            row.icon:SetTexture(C_Item.GetItemIconByID(entry.id) or 134400)
            row.slot:SetText(SLOT_NAMES[entry.slot] or ("Casilla "..entry.slot))
            local name,link=C_Item.GetItemInfo(entry.id)
            row.name:SetText(link or name or ("Objeto #"..entry.id))
            row:SetShown(not not open)
        end
        for j=#entries+1,#card.items do card.items[j]:Hide() end
        card:Show()
        if i%2==0 or i==#people then
            local left=cards[i%2==0 and i-1 or i]
            top=top+math.max(left:GetHeight(),card:GetHeight())+16
        end
    end
    for i=#people+1,#cards do cards[i]:Hide() end
    parent:SetHeight(math.max(1,top))
    return #people>0
end

-- Catálogo opcional del diario de Forever. Se consulta sólo al pulsar Intro.
function ui.findGuildLoot(query)
    local journal=ForeverDungeonJournal_NS
    local results,seen={},{}
    if not journal or not journal.DB or #query<2 then return results end
    query=query:lower()
    for _,zone in ipairs(journal.ORDER or {}) do
        local dungeon=journal.DB[zone]
        for _,boss in ipairs(dungeon and dungeon.bosses or {}) do
            if not boss.recipeTab then
                local place=(journal.LocalizeDungeonName and journal.LocalizeDungeonName(zone)) or zone
                local enemy=(journal.LocalizeBossName and journal.LocalizeBossName(boss.name)) or boss.name or ""
                for _,item in ipairs(boss.loot or {}) do
                    local id=tonumber(item[1])
                    if id and not seen[id] then
                        local name=(C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)) or item[2] or ""
                        local haystack=table.concat({name,item[2] or "",place,enemy,tostring(id)}," "):lower()
                        if haystack:find(query,1,true) then
                            results[#results+1]={id=id,name=name,source=place.." · "..enemy}
                            seen[id]=true
                            if #results==20 then return results end
                        end
                    end
                end
            end
        end
    end
    return results
end

-- Filtra el catálogo del rango de la mazmorra por requisitos del objeto y
-- competencia actual del personaje antes de ofrecer la pieza como objetivo.
local armorLimit={MAGE=1,PRIEST=1,WARLOCK=1,ROGUE=2,DRUID=2,HUNTER=3,SHAMAN=3,WARRIOR=4,PALADIN=4}
local slotIndex={INVTYPE_HEAD={1},INVTYPE_NECK={2},INVTYPE_SHOULDER={3},INVTYPE_CLOAK={15},
    INVTYPE_CHEST={5},INVTYPE_ROBE={5},INVTYPE_WRIST={9},INVTYPE_HAND={10},INVTYPE_WAIST={6},
    INVTYPE_LEGS={7},INVTYPE_FEET={8},INVTYPE_FINGER={11,12},INVTYPE_TRINKET={13,14},
    INVTYPE_2HWEAPON={16},INVTYPE_WEAPON={16},INVTYPE_WEAPONMAINHAND={16},INVTYPE_WEAPONOFFHAND={17},
    INVTYPE_SHIELD={17},INVTYPE_HOLDABLE={17},INVTYPE_RANGED={18},INVTYPE_RANGEDRIGHT={18}}
local primaryStat={MAGE="INTELLECT",WARLOCK="INTELLECT",PRIEST="INTELLECT",HUNTER="AGILITY",
    ROGUE="AGILITY",WARRIOR="STRENGTH",PALADIN="STRENGTH"}
local recipeOutputs={}
local function outputItem(key,r)
    if r.outputID then return r.outputID end
    local spell=tonumber(tostring(key):match(":(%d+)$"))
    if spell and not recipeOutputs[spell] and C_TradeSkillUI and C_TradeSkillUI.GetRecipeSchematic then
        local ok,spec=pcall(C_TradeSkillUI.GetRecipeSchematic,spell,false)
        if ok and spec then recipeOutputs[spell]=spec.outputItemID end
    end
    return recipeOutputs[spell] or (C_Item.GetItemInfoInstant and C_Item.GetItemInfoInstant(r.name))
end
local function visitSources(db,visit)
    local journal=ForeverDungeonJournal_NS
    for _,zone in ipairs(journal and journal.ORDER or {}) do
        local dungeon=journal.DB and journal.DB[zone]
        if dungeon then
            local place=(journal.LocalizeDungeonName and journal.LocalizeDungeonName(zone)) or zone
            for _,boss in ipairs(dungeon.bosses or {}) do
                if not boss.recipeTab then
                    local enemy=(journal.LocalizeBossName and journal.LocalizeBossName(boss.name)) or boss.name or ""
                    for _,item in ipairs(boss.loot or {}) do visit(tonumber(item[1]),place.." · "..enemy,dungeon.level) end
                end
            end
            for _,q in ipairs(dungeon.quests or {}) do
                for _,item in ipairs(q.rewardItems or {}) do
                    visit(tonumber(item[1]),"Misión · "..(C_QuestLog and C_QuestLog.GetTitleForQuestID and q.id and C_QuestLog.GetTitleForQuestID(q.id) or q.name or place),dungeon.level)
                end
            end
        end
    end
    for key,r in pairs(db.recipes or {}) do
        if r.learned~=false and ui.hasProfession(r) then
            local id=outputItem(key,r)
            if id then visit(id,r.prof.." · "..ui.short(r.who)) end
        end
    end
end
function ui.gearSources(db)
    local sources={}
    visitSources(db,function(id,source)
        if id then
            sources[id]=sources[id] or {}
            sources[id][source]=true
        end
    end)
    return sources
end
function ui.wishHelp(id,sources)
    local list={}
    for source in pairs(sources[id] or {}) do list[#list+1]=source end
    table.sort(list)
    local bind=select(14,C_Item.GetItemInfo(id))
    local trade=({[0]="Se puede comerciar",[1]="Ligado al recoger",[2]="Se puede pasar antes de equiparlo",[3]="Se puede pasar antes de usarlo",[4]="Objeto de misión"})[bind] or "Comprueba la vinculación antes de pasarlo"
    return trade..(#list>0 and (" · "..table.concat(list," / ")) or "")
end
local specRoles={["Protección"]="TANK",Protection="TANK",Guardian="TANK",["Guardián"]="TANK",
    Restoration="HEALER",["Restauración"]="HEALER",Discipline="HEALER",Disciplina="HEALER",
    Holy="HEALER",Sagrado="HEALER",Sagrada="HEALER",Balance="DAMAGER",Equilibrio="DAMAGER",
    Elemental="DAMAGER",Enhancement="DAMAGER",Mejora="DAMAGER",Feral="DAMAGER",
    Retribution="DAMAGER",["Reprensión"]="DAMAGER",Shadow="DAMAGER",Sombras="DAMAGER"}
local damageClasses={MAGE=true,HUNTER=true,ROGUE=true,WARLOCK=true}
local tankClasses={DRUID=true,WARRIOR=true,PALADIN=true}
function ui.primaryRole(db,who,groupRole,ownSnapshot)
    local choice=not ownSnapshot and (db.localRoleChoices or {})[who]
    if choice then return choice end
    local member=(db.members or {})[who]
    if member and member.primary then
        local saved=member.body and member.body:match("^%d+;([^;]*)")
        if saved=="TANK" or saved=="HEALER" or saved=="DAMAGER" then return saved end
    end
    local spec=(db.specs or {})[who]
    if specRoles[spec] then return specRoles[spec] end
    local class=(db.classes or {})[who]
    if damageClasses[class] then return "DAMAGER" end
    if groupRole=="TANK" or groupRole=="HEALER" then return groupRole end
    if tankClasses[class] and C_Item and C_Item.GetItemStats then
        for id in ((db.gear or {})[who] or ""):gmatch("%d+=(%d+)") do
            local stats=C_Item.GetItemStats("item:"..id) or {}
            if (stats.ITEM_MOD_DEFENSE_SKILL_RATING_SHORT or 0)>0 or (stats.ITEM_MOD_BLOCK_VALUE_SHORT or 0)>0 then return "TANK" end
        end
    end
end
function ui.suggestLoot(db,who,me)
    local member=(db.members or {})[who]
    local level,role
    if member then level,role=member.body:match("^(%d+);([^;]*)") end
    role=ui.primaryRole(db,who,role)
    level=tonumber(level)
    local class=(db.classes or {})[who]
    local gear=(db.gear or {})[who]
    level=level or ((db.roster or {})[who] or {}).level
    if not level or not class then return {},"Falta sincronizar nivel, clase o equipo de este personaje." end
    local worn,seen,result={}, {}, {}
    for slot,id in (gear or ""):gmatch("(%d+)=(%d+)") do worn[tonumber(slot)]=tonumber(id) end
    local armor=armorLimit[class] or 1
    if level<40 and armor>=3 then armor=armor-1 end
    local spec=(db.specs or {})[who]
    local caster=spec=="Balance" or spec=="Equilibrio" or spec=="Elemental"
    local stat=(role=="HEALER" or caster) and "INTELLECT" or primaryStat[class]
    if role~="HEALER" then
        if class=="DRUID" and (spec=="Feral" or role=="TANK") then stat="AGILITY" end
        if class=="SHAMAN" and (spec=="Enhancement" or spec=="Mejora") then stat="STRENGTH" end
    end
    if not stat then return {},"Falta confirmar la especialización o el rol para valorar los atributos." end
    local function relevant(id)
        local stats=C_Item.GetItemStats and C_Item.GetItemStats("item:"..id) or {}
        local total=0
        for _,key in ipairs({"STRENGTH","AGILITY","INTELLECT"}) do total=total+(stats["ITEM_MOD_"..key.."_SHORT"] or 0) end
        if total==0 then return true end
        if stat=="INTELLECT" then
            return (stats.ITEM_MOD_INTELLECT_SHORT or 0)>0 or (stats.ITEM_MOD_SPELL_POWER_SHORT or 0)>0
        end
        return (stats.ITEM_MOD_STRENGTH_SHORT or 0)+(stats.ITEM_MOD_AGILITY_SHORT or 0)>0
    end
    local function score(id,ilvl)
        local stats=C_Item.GetItemStats and C_Item.GetItemStats("item:"..id) or {}
        local secondary=stat=="STRENGTH" and "AGILITY" or stat=="AGILITY" and "STRENGTH"
        return ilvl+(stats["ITEM_MOD_"..stat.."_SHORT"] or 0)+
            (secondary and (stats["ITEM_MOD_"..secondary.."_SHORT"] or 0)*.4 or 0)+
            (stats.ITEM_MOD_STAMINA_SHORT or 0)*(role=="TANK" and 1 or .25)
    end
    visitSources(db,function(id,source,range)
        if not id or seen[id] or not relevant(id) then return end
        local lo,hi=tostring(range):match("(%d+)%D+(%d+)")
        if lo and (level<tonumber(lo) or level>tonumber(hi)+4) then return end
        local name,link,_,ilvl,required,_,_,_,loc,_,_,kind,sub=C_Item.GetItemInfo(id)
        local slots=slotIndex[loc]
        if not slots or not ilvl or not required or required>level or (kind==4 and sub and sub<=4 and sub>armor and loc~="INVTYPE_CLOAK") then return end
        if not gear then return end
        local baseline
        for _,slot in ipairs(slots) do
            local old=worn[slot]
            if old==id then return end
            if not old then
                if kind~=2 and (sub or 0)<=4 and slot~=17 and slot~=18 then baseline=0 end
            else
                local _,_,_,oldLevel,_,_,_,_,oldLoc,_,_,oldKind,oldSub=C_Item.GetItemInfo(old)
                if not oldLevel then return end
                if (kind==2 or slot==17 or slot==18) and (kind~=oldKind or sub~=oldSub or loc~=oldLoc) then return end
                baseline=math.min(baseline or math.huge,score(old,oldLevel))
            end
        end
        if not baseline then return end
        local gain=score(id,ilvl)-baseline
        if gain<=0 then return end
        seen[id]=true
        result[#result+1]={id=id,name=name,source=source,rank=gain}
    end)
    if #result<6 then
        local owned={}
        for _,id in pairs(worn) do owned[id]=true end
        local journal=ForeverDungeonJournal_NS
        for _,v in ipairs(ui.guildLootGuide or {}) do
            if level>=v[5] and level<=v[6]+2 and not seen[v[1]] and not owned[v[1]] and v[7]<=armor and relevant(v[1]) then
                local name,_,_,_,req=C_Item.GetItemInfo(v[1])
                if not req or req<=level then
                    seen[v[1]]=true
                    local zone=(journal and journal.LocalizeDungeonName and journal.LocalizeDungeonName(v[3])) or v[3]
                    local boss=(journal and journal.LocalizeBossName and journal.LocalizeBossName(v[4])) or v[4]
                    result[#result+1]={id=v[1],name=name or v[2],rank=-math.abs(level-v[5]),guide=true,source=zone.." · "..boss}
                end
            end
        end
    end
    table.sort(result,function(a,b) if a.guide~=b.guide then return not a.guide end if a.rank~=b.rank then return a.rank>b.rank end return a.id<b.id end)
    return result
end
