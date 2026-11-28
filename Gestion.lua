local _, ui = ...
-- Interfaz de hermandad para Forever 16001.
local events = CreateFrame("Frame")
local window, listing, input, hint, title, actions
local tab, offset, rows = 10, 0, {}
local prefix = "DiarioGuild2"
local names = {"Grupo", "Profesiones", "Encargos", "Equipo", "Aventuras", "Retos", "Banco", "Materiales", "Calculadora de materiales", "Inicio", "Perfil", "Objetivos de equipo", "Carrito", "Buscar botín", "PvP", "Calculadora PvP", "Ajustes", "Mi perfil", "Bajas en Azeroth", "Mi JcJ","Inventario","Marco personal","Heráldica","Logros"}
-- Forever puede devolver un reino vacío incluso después de entrar al mundo.
-- Reutiliza el ámbito histórico sin modificar ni combinar perfiles guardados.
local function guildRealm()
    local realm=GetNormalizedRealmName and GetNormalizedRealmName()
    if not (issecretvalue and issecretvalue(realm)) and type(realm)=="string" and realm~="" then return realm end
    local historical
    for key in pairs(TisteltiGuildDB or {}) do
        local candidate=type(key)=="string" and key:match("^([^/]+)/[^/]+/.+$")
        if candidate then
            if historical and historical~=candidate then return "Forever" end
            historical=candidate
        end
    end
    return historical or "Forever"
end
ui.guildRealm=guildRealm
-- Forever guarda el apellido en UnitFullName, pero el canal lo separa con un guion.
local function artisanKey(who)
    if not who then return end
    local realm=guildRealm()
    local full,suffix=who:match("^([^-]+)%-(.+)$")
    if not full then full,suffix=who,realm end
    if suffix==realm then
        local first,last=full:match("^(%S+)%s+([^%s-]+)$")
        if first then return first.."-"..last end
    end
    return full.."-"..suffix
end

local function migrateArtisans(db)
    if db.artisanKeysVersion==1 then return end
    local recipes={}
    for key,r in pairs(db.recipes) do
        local id=key:match("^[^:]+:(.+)$")
        if id then
            r.who=artisanKey(r.who)
            local k=r.who..":"..id
            if not recipes[k] or #(r.mats or "")>#(recipes[k].mats or "") then recipes[k]=r end
        else recipes[key]=r end
    end
    db.recipes=recipes
    local members={}
    for who,m in pairs(db.members or {}) do
        local k=artisanKey(who)
        if not members[k] or (m.t or 0)>(members[k].t or 0) then members[k]=m end
    end
    db.members=members
    db.artisanKeysVersion=1
end
local function realmName(unit)
    if not UnitExists(unit) then return end
    local name, realm = UnitFullName(unit)
    if not name or (issecretvalue and (issecretvalue(name) or issecretvalue(realm))) then return end
    if name=="" then return end
    realm=(realm and realm~="") and realm or guildRealm()
    if not realm or realm=="" then return end
    return name.."-"..realm
end
local function ownerKey(bucket,who)
    if bucket=="orders" or bucket=="wishes" then return artisanKey(who) end
    return who
end

local function migrateGearAndOrders(db)
    if db.gearOrderKeysVersion==1 then return end
    local gear={}
    for who,equipment in pairs(db.gear or {}) do
        local key=artisanKey(who)
        if gear[key]==nil or who==key then gear[key]=equipment end
    end
    db.gear=gear
    for _,bucket in ipairs({"orders","wishes"}) do
        local entries={}
        for _,entry in pairs(db[bucket] or {}) do
            entry.who=artisanKey(entry.who)
            local key=entry.who..":"..entry.id
            if not entries[key] or entry.done then entries[key]=entry end
        end
        db[bucket]=entries
    end
    db.gearOrderKeysVersion=1
end
local lastState,waitingState
local function state()
    local guild,_,_,realm = GetGuildInfo("player")
    local currentRealm=guildRealm()
    local faction=UnitFactionGroup("player")
    if not currentRealm or currentRealm=="" or not faction or not realmName("player") then
        -- Durante cargas/traslados puede faltar la identidad del personaje.
        -- No crear perfiles persistentes ni migrar claves con datos incompletos.
        waitingState=waitingState or {recipes={},orders={},goals={},wishes={},share=false}
        return lastState or waitingState
    end
    local key = table.concat({currentRealm,faction,guild or realmName("player") or "solo"},"/")
    TisteltiGuildDB = TisteltiGuildDB or {}
    TisteltiGuildDB[key] = TisteltiGuildDB[key] or {recipes={},orders={},goals={},wishes={}}
    if TisteltiGuildDB[key].share==nil then TisteltiGuildDB[key].share=true end
    migrateArtisans(TisteltiGuildDB[key])
    migrateGearAndOrders(TisteltiGuildDB[key])
    lastState=TisteltiGuildDB[key]
    return lastState
end
ui.guildState=state
local function available()
    return not InCombatLockdown() and realmName("player")~=nil and UnitFactionGroup("player")~=nil
end
local function value() return strtrim(input:GetText() or "") end
local function line(s) rows[#rows+1]=s end
local function button(parent,label,width,x,y,fn)
    local b=ui.button(parent)
    b:SetSize(width,24) b:SetPoint("TOPLEFT",x,y) b:SetText(label) b:SetScript("OnClick",fn)
    return b
end
-- Cada cliente publica únicamente su propio libro en la hermandad actual.
local recipePrefix="TisteltiRec2"
local pendingRecipes, sentRecipes, partial = {}, {}, {}
local guildState, lastReplay, activeRecipe
local function scheduleRecipe(id,r)
    local payload=r.name.."\t"..r.prof.."\t"..r.mats
    if ui.packMaterialRecipe then payload=payload.."\t"..ui.packMaterialRecipe(r) end
    if sentRecipes[id]~=payload and (not pendingRecipes[id] or pendingRecipes[id].data~=payload) then
        pendingRecipes[id]={data=payload,part=1}
    end
end
local function replay(db)
    local who=realmName("player")
    wipe(sentRecipes)
    for key,r in pairs(db.recipes) do
        local id=key:match(":(%d+)$")
        if id and who and r.who==artisanKey(who) then scheduleRecipe(id,r) end
    end
end
local function recipeTick()
    if not C_ChatInfo or not available() then return end
    local db=state()
    if db~=guildState then
        guildState=db
        wipe(pendingRecipes) wipe(sentRecipes) wipe(partial)
        lastReplay=nil
        if IsInGuild() and GetGuildInfo("player") then
            replay(db)
            C_ChatInfo.SendAddonMessage(recipePrefix,"?","GUILD")
            C_ChatInfo.SendAddonMessage("TisteltiRec1","?","GUILD")
        end
    end
    if not IsInGuild() then return end
    local id=activeRecipe and pendingRecipes[activeRecipe] and activeRecipe or next(pendingRecipes)
    activeRecipe=id
    if not id then return end
    local job=pendingRecipes[id]
    local n=math.ceil(#job.data/200)
    local i=job.part
    C_ChatInfo.SendAddonMessage(recipePrefix,id.." "..i.." "..n.." "..job.data:sub((i-1)*200+1,i*200),"GUILD")
    if i==n then sentRecipes[id]=job.data pendingRecipes[id]=nil else job.part=i+1 end
end
local function receiveRecipe(msg,ch,who)
    if ch~="GUILD" or type(who)~="string" then return end
    if not who:find("-",1,true) then who=who.."-"..guildRealm() end
    who=artisanKey(who)
    if who==artisanKey(realmName("player")) then return end
    if msg=="?" then
        if not lastReplay then
            lastReplay=true
            local db=state()
            C_Timer.After(2,function() lastReplay=nil if state()==db then replay(db) end end)
        end
        return
    end
    local id,i,n,chunk=msg:match("^(%d+) (%d+) (%d+) (.+)$")
    i,n=tonumber(i),tonumber(n)
    if not i or i<1 or i>n or n>128 then return end
    local key=who..":"..id
    if i==1 then partial[who]={key=key,n=n} end
    local parts=partial[who]
    if not parts or parts.key~=key or parts.n~=n or #parts+1~=i then return end
    parts[i]=chunk
    if i~=n then return end
    partial[who]=nil
    local name,prof,rest=table.concat(parts):match("^([^\t]+)\t([^\t]+)\t(.*)$")
    if name then
        local mats,meta=rest:match("^([^\t]*)\t(.*)$")
        local r={who=who,name=name,prof=prof,mats=mats or rest}
        if meta and ui.unpackMaterialRecipe then ui.unpackMaterialRecipe(r,meta) end
        local previous=state().recipes[key]
        if previous and previous.seen and (not r.seen or previous.seen>r.seen) then return end
        state().recipes[key]=r
        if ui.invalidateMaterials then ui.invalidateMaterials() end
        return true
    end
end
local function scan()
    if not available() then return end
    local api=C_TradeSkillUI
    if not api or not (api.GetFilteredRecipeIDs or api.GetAllRecipeIDs) or not api.GetBaseProfessionInfo then return end
    if (api.IsTradeSkillLinked and api.IsTradeSkillLinked()) or (api.IsNPCCrafting and api.IsNPCCrafting()) or (api.IsTradeSkillGuild and api.IsTradeSkillGuild()) then return end
    local p=api.GetBaseProfessionInfo()
    if not p or not p.professionID or not p.skillLevel or p.skillLevel<1 then return end
    local ids,order={},{}
    local function include(list)
        for _,id in ipairs(list or {}) do
            if not order[id] then ids[#ids+1]=id order[id]=#ids end
        end
    end
    include(api.GetFilteredRecipeIDs and api.GetFilteredRecipeIDs())
    include(api.GetAllRecipeIDs and api.GetAllRecipeIDs())
    if not ids or not realmName("player") then return end
    local db=state() local data=db.recipes
    local who=artisanKey(realmName("player"))
    for _,id in ipairs(ids) do
        local r=api.GetRecipeInfo(id)
        if r and r.name then
            local spec=api.GetRecipeSchematic(id,false)
            local previous=data[who..":"..id] or {}
            do
                local mats,reagents={},{}
                for _,slot in ipairs(spec and spec.reagentSlotSchematics or {}) do
                    if slot.required then
                        local choices={}
                        for _,item in ipairs(slot.reagents or {}) do
                            if item.itemID then
                                choices[#choices+1]=C_Item.GetItemNameByID(item.itemID) or ("#"..item.itemID)
                                reagents[item.itemID]=slot.quantityRequired or 1
                            end
                        end
                        mats[#mats+1]=(slot.quantityRequired or "?").." × "..(#choices>0 and table.concat(choices,"/") or "?")
                    end
                end
                data[who..":"..id]={who=who,name=r.name,prof=p.professionName or p.profession or tostring(p.professionID),mats=table.concat(mats,", "),
                    outputID=spec and spec.outputItemID or previous.outputID,reagents=reagents,learned=r.learned==true or (r.learned==nil and previous.learned==true),
                    requiredSkill=r.requiredSkillRank or r.requiredSkillLevel or previous.requiredSkill,bookOrder=order[id],professionID=p.professionID,rank=p.skillLevel,seen=time()}
                if not next(reagents) and previous.mats and previous.mats~="" then
                    data[who..":"..id].mats=previous.mats
                    data[who..":"..id].reagents=previous.reagents
                end
                if who then scheduleRecipe(tostring(id),data[who..":"..id]) end
            end
        end
    end
    if ui.invalidateMaterials then ui.invalidateMaterials() end
end
local queue={}
local function send(kind,id,body)
    if not state().share or not IsInGuild() or not C_ChatInfo then return end
    local msg=kind.."\t"..id.."\t"..body
    if kind=="U" or kind=="V" or kind=="Z" or kind=="I" then
        local key=kind.."\t"..id.."\t"
        for i,old in ipairs(queue) do
            if old:sub(1,#key)==key then if #msg<=245 then queue[i]=msg end return end
        end
    end
    if #queue>=120 then return end
    if #msg<=245 then queue[#queue+1]=msg end
end

local function sendOfficial(who)
    local row=ui.capturePvPStats(state(),who)
    if row then send("I",who,ui.packPvPStats(row)) end
end

local honorReplay={}
local bankOpen,personalOpen=false,false
local refresh
local priceRefreshPending
local function refreshPrices()
    if priceRefreshPending then return end
    priceRefreshPending=true
    C_Timer.After(.25,function()
        priceRefreshPending=nil
        if tab==2 or tab==9 or tab==13 then refresh() end
    end)
end
ui.askPrice=function(id)
    if not state().share or not IsInGuild() or not C_ChatInfo then return end
    local wait=math.ceil((#queue+1)*.7)+8
    if #queue<120 then send("X",tostring(id),"?") end
    C_Timer.After(wait+.5,refreshPrices)
    return wait
end
local function updateRoster()
    if not available() or not IsInGuild() or not GetNumGuildMembers or not GetGuildRosterInfo then return end
    local roster={}
    local db=state()
    db.classes=db.classes or {}
    for i=1,GetNumGuildMembers() do
        local name,rank,rankIndex,level,label,_,_,_,online,_,class,_,_,_,_,_,guid=GetGuildRosterInfo(i)
        if name and not (issecretvalue and issecretvalue(name)) then
            local who=artisanKey(name)
            roster[who]={rank=rank,rankIndex=rankIndex,level=level,label=label,online=online}
            if class then db.classes[who]=class end
            if not (issecretvalue and issecretvalue(guid)) and guid and who~=artisanKey(realmName("player")) then
                local observed=TisteltiPlatesDB and (TisteltiPlatesDB.combatStats or {})[guid]
                if observed and observed.hk and observed.at then
                    local season=ui.guildSeason(observed.at)
                    if ui.acceptHonor(db,who,ui.packHonor(season,{lifetime=observed.hk,updated=observed.at})) then
                        honorReplay[who]=db
                    end
                end
            end
        end
    end
    if next(roster) then db.roster=roster end
end
function ui.unitGuildRank(unit)
    if not IsInGuild() or not UnitExists(unit) or not UnitIsPlayer(unit) then return end
    local who=artisanKey(realmName(unit))
    if not who then return end
    local db=state()
    if unit~="player" and not (db.roster or {})[who] then return end
    return ui.honorRank(ui.totalMerit(db,who))
end
local function guildLeader(db,who)
    local member=(db.roster or {})[who]
    return IsInGuild() and member and member.rankIndex==0
end
local function readPersonalBank()
    local kind=Enum and Enum.BankType and Enum.BankType.Character
    if not personalOpen or not C_Container then return end
    local bags
    if kind and C_Bank and C_Bank.FetchPurchasedBankTabIDs and (not C_Bank.CanUseBank or C_Bank.CanUseBank(kind)) then
        bags=C_Bank.FetchPurchasedBankTabIDs(kind)
    end
    if not bags or #bags==0 then
        local main=(Enum and Enum.BagIndex and Enum.BagIndex.Bank) or BANK_CONTAINER or -1
        if (C_Container.GetContainerNumSlots(main) or 0)==0 then return end
        bags={main}
        local start=NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
        for i=1,(NUM_BANKBAGSLOTS or 7) do
            if (C_Container.GetContainerNumSlots(start+i) or 0)>0 then bags[#bags+1]=start+i end
        end
    end
    local items,tabs={},{}
    for page,bag in ipairs(bags) do
        local size=C_Container.GetContainerNumSlots(bag)
        if not size or size<1 then return end
        local cells={}
        tabs[bag]={name="Pestaña "..page,size=size,slots=cells,t=time()}
        for slot=1,size do
            local id=C_Container.GetContainerItemID(bag,slot)
            local info=C_Container.GetContainerItemInfo(bag,slot)
            if id or info then
                if not id or not info or info.itemID~=id or not info.stackCount or info.stackCount<1 then return end
                items[id]=(items[id] or 0)+info.stackCount
                cells[slot]={id=id,count=info.stackCount,icon=info.iconFileID,link=info.hyperlink}
            end
        end
    end
    local db=state()
    db.personalBank=db.personalBank or {}
    db.personalBank[artisanKey(realmName("player"))]={items=items,tabs=tabs,t=time()}
    return true
end
local function readBank()
    if not bankOpen or not available() or not GetCurrentGuildBankTab or not GetGuildBankItemLink or not GetGuildBankItemInfo then return end
    local index=GetCurrentGuildBankTab()
    if not index or not GetGuildBankTabInfo then return end
    local name,_,visible=GetGuildBankTabInfo(index)
    if not visible then return end
    local items,cells={},{}
    for slot=1,98 do
        local texture,n=GetGuildBankItemInfo(index,slot)
        local link=GetGuildBankItemLink(index,slot)
        if texture and not link then return end
        if link then items[link]=(items[link] or 0)+(n or 1) cells[slot]={link=link,icon=texture,count=n or 1} end
    end
    local db=state()
    db.bank=db.bank or {}
    local who=realmName("player")
    db.bank[who]=db.bank[who] or {}
    db.bank[who][index]={name=name or tostring(index),t=time(),items=items,size=98,slots=cells}
    return true
end
local bankGeneration=0
local function queueBankRead()
    bankGeneration=bankGeneration+1
    local ticket=bankGeneration
    local function attempt(remaining)
        if ticket~=bankGeneration or not (personalOpen or bankOpen) then return end
        local ready
        if personalOpen then ready=readPersonalBank() else ready=readBank() end
        if ready then refresh()
        elseif remaining>0 then C_Timer.After(.5,function() attempt(remaining-1) end) end
    end
    C_Timer.After(.25,function() attempt(8) end)
end
local onGearLoot
local function captureLoot(text)
    if type(text)~="string" or (issecretvalue and issecretvalue(text)) then return end
    local link=text:match("(|c%x+|Hitem:[^|]+|h.-|h|r)")
    if not link then return end
    local function save()
        local _,_,quality=C_Item.GetItemInfo(link)
        if onGearLoot then onGearLoot(link) end
        if quality~=4 then return end
        local db=state()
        db.epics=db.epics or {}
        table.insert(db.epics,1,{t=time(),link=link,text=text})
        if #db.epics>150 then table.remove(db.epics) end
    end
    if Item and Item.CreateFromItemLink then Item:CreateFromItemLink(link):ContinueOnItemLoad(save) else save() end
end
local catalog={{"Minas de la Muerte",17,24,{166,167,168,214}},{"Las Mazmorras",24,30,{377,387,388,391}}}
local pendingSnapshot
local function snapshot()
    if not available() then pendingSnapshot=true return end
    local who=artisanKey(realmName("player"))
    if not who then return end
    pendingSnapshot=nil
    local db=state()
    ui.captureGearPortrait(db,who,"player")
    local face=(db.gearFaces or {})[who]
    if face then send("F","1",face.race..","..face.sex) end
    local qs,gear,ids={},{},{}
    for _,d in ipairs(catalog) do for _,id in ipairs(d[4]) do
        if C_QuestLog.IsOnQuest(id) then qs[#qs+1]=id end
    end end
    for slot=1,19 do
        local link=GetInventoryItemLink("player",slot)
        local itemID=(GetInventoryItemID and GetInventoryItemID("player",slot)) or (link and link:match("item:(%d+)"))
        if itemID then ids[#ids+1]=slot.."="..itemID end
        if link and C_Item.GetDetailedItemLevelInfo then
            local level=C_Item.GetDetailedItemLevelInfo(link)
            if level then gear[#gear+1]=slot.."="..level end
        end
    end
    local className,class=UnitClass("player")
    db.classes=db.classes or {}
    if class then db.classes[who]=class send("C","1",class) end
    local getIndex=GetSpecialization or (C_SpecializationInfo and C_SpecializationInfo.GetSpecialization)
    local getInfo=GetSpecializationInfo or (C_SpecializationInfo and C_SpecializationInfo.GetSpecializationInfo)
    local index=getIndex and getIndex()
    local detected=TisteltiJourneyDB and TisteltiJourneyDB.mainRole
    if index and getInfo then
        local _,spec,_,_,specRole=getInfo(index)
        if spec~=className and (specRole=="TANK" or specRole=="DAMAGER" or specRole=="HEALER") then detected=detected or specRole end
        if type(spec)=="string" and #spec>0 and #spec<=80 then
            db.specs=db.specs or {} db.specs[who]=spec send("K","1",spec)
        end
    end
    local equipment=table.concat(ids,",")
    db.gear=db.gear or {}
    db.gear[who]=equipment
    db.members=db.members or {}
    local assigned=UnitGroupRolesAssigned("player")
    if not detected and ((assigned=="TANK") or (assigned=="HEALER")) then detected=assigned end
    if not detected and GetLFGRoles then
        local _,tank,heal,damage=GetLFGRoles()
        if tank and not heal and not damage then detected="TANK"
        elseif heal and not tank and not damage then detected="HEALER"
        elseif damage and not tank and not heal then detected="DAMAGER" end
    end
    -- Ignore the previous snapshot when detecting a new build.
    db.members[who]=nil
    local role=detected or ui.primaryRole(db,who,assigned,true) or "NONE"
    local body=table.concat({UnitLevel("player"),role,table.concat(qs,","),table.concat(gear,",")},";")
    db.members[who]={body=body,t=time(),primary=true}
    send("E","1",equipment~="" and equipment or "0")
    send("P","main",body)
    local ranks=ui.readProfessionRanks()
    if ranks then
        db.professionRanks=db.professionRanks or {}
        db.professionRanks[who]=ranks
        send("N","1",ranks)
    end
    local season,row=ui.observeParticipation(db,who)
    if row then
        ui.captureHonor(row)
        ui.applyCrests()
        send("U",who,ui.packHonor(season,row))
        sendOfficial(who)
        send("V",tostring(season),table.concat({row.hk or "-",row.bg or "-",row.duels or "-"},","))
        if row.world then send("Z",tostring(season),tostring(row.world)) end
    end
    local h=(TisteltiJourneyDB and TisteltiJourneyDB.history) or {}
    local kills=0
    for _,r in ipairs(h) do for _ in pairs(r.bosses or {}) do kills=kills+1 end end
    local stats=table.concat({#h,kills,#(db.epics or {})},",")
    db.stats=db.stats or {}
    db.stats[who]={body=stats,t=time()}
    ui.recordFrameGoals(db,who)
    send("S","1",stats)
end
local function partyStory()
    if not available() then return end
    local db=state()
    local people={}
    for i=1,GetNumGroupMembers() do
        local u=(IsInRaid() and "raid" or "party")..i
        if UnitExists(u) and not UnitIsUnit(u,"player") then
            local n=realmName(u)
            if n then people[#people+1]=ui.short(n) end
        end
    end
    table.sort(people)
    local names=table.concat(people,", ")
    local me=realmName("player")
    if not me then return end
    db.partyStory=db.partyStory or {}
    local story=db.partyStory[me] or {}
    db.partyStory[me]=story
    if story.last==names then return end
    local hadParty=story.last and story.last~=""
    story.last=names
    if names=="" and not hadParty then return end
    local zone=GetRealZoneText() or ""
    table.insert(story,1,{t=time(),text=names~="" and ("Formamos grupo con "..names.." en "..zone..".") or "Nos despedimos del grupo."})
    if #story>40 then table.remove(story) end
end
local function plans(db)
    for _,d in ipairs(catalog) do
        local suitable=true
        for i=0,GetNumGroupMembers() do
            local u=i==0 and "player" or ((IsInRaid() and "raid" or "party")..i)
            if UnitExists(u) then local l=UnitLevel(u) if l<d[2] or l>d[3] then suitable=false end end
        end
        if suitable then line("Sugerencia por nivel · "..d[1].." ("..d[2].."–"..d[3]..")") end
    end
    for who,m in pairs(db.members or {}) do
        local lv,role,qs=m.body:match("^(%d+);([^;]*);([^;]*);")
        if lv then
            local list={}
            for id in qs:gmatch("%d+") do list[#list+1]=C_QuestLog.GetTitleForQuestID(tonumber(id)) or id end
            line(ui.short(who).." · "..role.." · misiones de las dos mazmorras: "..(#list>0 and table.concat(list,", ") or "ninguna").." · "..date("%d/%m %H:%M",m.t))
        end
    end
end
local slots={INVTYPE_HEAD=1,INVTYPE_NECK=2,INVTYPE_SHOULDER=3,INVTYPE_CHEST=5,INVTYPE_ROBE=5,INVTYPE_WAIST=6,INVTYPE_LEGS=7,INVTYPE_FEET=8,INVTYPE_WRIST=9,INVTYPE_HAND=10,INVTYPE_CLOAK=15,INVTYPE_RANGED=18}
local responses,requests={},{}
local function evaluate(id)
    local _,link=C_Item.GetItemInfo(id)
    if not link then return "Objeto pendiente de cargar" end
    local usable=C_Item.IsUsableItem or IsUsableItem
    if usable and not usable(link) then return "Sin uso disponible para este personaje" end
    if PawnGetItemData and PawnIsItemAnUpgrade then
        local item=PawnGetItemData(link)
        if item then
            local upgrades=PawnIsItemAnUpgrade(item,true)
            local best
            for _,u in pairs(type(upgrades)=="table" and upgrades or {}) do
                if u.PercentUpgrade and (not best or u.PercentUpgrade>best.PercentUpgrade) then best=u end
            end
            if best and best.PercentUpgrade>=(PawnBigUpgradeThreshold or 100) then return "Mejora según Pawn · sin base porcentual comparable" end
            if best then return ("Mejora según Pawn · +%.1f%% · "):format(best.PercentUpgrade*100)..(best.LocalizedScaleName or best.ScaleName or "") end
            return "Pawn no indica mejora con las escalas visibles"
        end
    end
    local _,_,_,loc=C_Item.GetItemInfoInstant(id)
    local slot=slots[loc]
    if usable and usable(link) and slot then
        local old=GetInventoryItemLink("player",slot)
        local level=C_Item.GetDetailedItemLevelInfo(link)
        local worn=old and C_Item.GetDetailedItemLevelInfo(old) or 0
        if level and worn and level>worn then return "Posible mejora por nivel de objeto" end
    end
    return "Sin puntuación disponible"
end
local function score(id)
    local ok,msg=pcall(evaluate,tonumber(id))
    return ok and msg or "Sin información suficiente"
end
local recentLoot={}
onGearLoot=function(link)
    local id=link:match("item:(%d+)")
    local equippable=C_Item.IsEquippableItem or IsEquippableItem
    if not id or not equippable or not equippable(link) then return end
    for k,t in pairs(recentLoot) do if GetTime()-t>60 then recentLoot[k]=nil end end
    if recentLoot[id] then return end
    recentLoot[id]=GetTime()
    local db=state()
    local name=C_Item.GetItemInfo(link)
    for _,wish in pairs(db.wishes) do
        if not wish.done and (wish.text==id or wish.text:match("item:(%d+)")==id or (name and wish.text:lower()==name:lower())) then
            print("TisteltiGuild · "..ui.short(wish.who).." busca "..link)
        end
    end
    local answers={[artisanKey(realmName("player"))]=score(id)}
    responses[id]=answers
    send("Q",id,"?")
    C_Timer.After(8,function()
        if responses[id]~=answers then return end
        local best,names=0,{}
        for who,answer in pairs(answers) do
            local pct=tonumber(answer:match("Pawn · %+(%d+%.?%d*)%%"))
            if pct and pct>0 then
                if pct>best then best,names=pct,{} end
                if pct==best then names[#names+1]=ui.short(who) end
            end
        end
        if #names>0 then
            table.sort(names)
            print(("TisteltiGuild · %s · Mayor mejora estimada entre las respuestas: %s (+%.1f%% según Pawn)."):format(link,table.concat(names,", "),best))
        end
    end)
end
local function record(bucket,kind)
    local s=value()
    if s=="" or #s>150 then hint:SetText("Escribe entre 1 y 150 bytes.") return end
    local db=state()
    db.seq=(db.seq or 0)+1
    local id=tostring(time()).."-"..db.seq
    local who=ownerKey(bucket,realmName("player"))
    db[bucket][who..":"..id]={who=who,text=s,id=id,expires=bucket=="goals" and time()+604800 or nil}
    send(kind,id,s) input:SetText("") refresh()
end
local months={"primer","segundo","tercer","cuarto","quinto","sexto","séptimo","octavo","noveno","décimo","undécimo","duodécimo"}
local function chronicle(t)
    local stamp=date("*t",t)
    local db=state()
    db.firstYear=math.min(db.firstYear or stamp.year,stamp.year)
    return ("Día %d del %s mes · Año %d de nuestra crónica"):format(stamp.day,months[stamp.month],stamp.year-db.firstYear+1)
end
local function draw()
    listing:SetText(#rows>0 and table.concat(rows,"\n\n") or "Todavía no hay datos.")
    window.page:SetHeight(math.max(1,listing:GetStringHeight()+16+(window.roleRow and window.roleRow:IsShown() and 34 or 0)))
end
local orderFilter
local function assignedTo(r,db)
    if r.target then return r.target end
    local recipe,label=r.text:match("^(.-) → (.+)$")
    if not label then return end
    local found
    for _,known in pairs(db.recipes) do
        local who=artisanKey(known.who)
        if known.name==recipe and (ui.short(who)==label or ui.short(who)==ui.short(artisanKey(label))) then
            if found and found~=who then return end
            found=who
        end
    end
    if found then r.target=found r.recipe=recipe end
    return found
end
local function displayOrders(db)
    local choices,seen,orders={},{},{}
    local me=artisanKey(realmName("player"))
    for _,r in pairs(db.orders) do
        local target=assignedTo(r,db)
        if target and not seen[target] then
            choices[#choices+1]=target
            seen[target]=true
        end
    end
    table.sort(choices)
    if not seen[orderFilter] then orderFilter=nil end
    for _,r in pairs(db.orders) do
        if (not r.done or window.showClosedOrders) and (not orderFilter or r.target==orderFilter) then orders[#orders+1]=r end
    end
    table.sort(orders,function(a,b)
        if (not a.done)~=(not b.done) then return not a.done end
        if a.id==b.id then return a.who<b.who end
        return a.id>b.id
    end)
    if not window.orderFilter then
        window.orderFilter=button(window,"",240,24,-104,function() end)
    end
    local filter=window.orderFilter
    filter:SetText("Encargado: "..(orderFilter and ui.short(orderFilter) or "Todos").."  ›")
    filter:SetScript("OnClick",function()
        local index=1
        for i,who in ipairs(choices) do if who==orderFilter then index=i+1 break end end
        orderFilter=choices[index]
        window.scroll:SetVerticalScroll(0)
        refresh()
    end)
    filter:Show()
    window.orderRows=window.orderRows or {}
    for i,r in ipairs(orders) do
        local row=window.orderRows[i]
        if not row then
            row=CreateFrame("Frame",nil,window.page)
            window.orderRows[i]=row
            row:SetSize(840,46)
            row:SetPoint("TOPLEFT",0,-(i-1)*48)
            row.label=row:CreateFontString(nil,"OVERLAY","GameFontHighlight")
            row.label:SetPoint("LEFT")
            row.label:SetWidth(650)
            row.label:SetJustifyH("LEFT")
            row.close=button(row,"Marcar como hecho",156,676,-9,function() end)
        end
        local order=r
        row.label:SetText((r.done and "|cff88cc88Hecho|r · " or "")..(r.recipe or r.text).."\nPedido por "..ui.short(r.who).." · "..(r.target and ("Encargado: "..ui.short(r.target)) or "Sin encargado confirmado"))
        row.close:SetShown(r.target==me and not r.done)
        row.close:SetScript("OnClick",function()
            if state()~=db or order.target~=artisanKey(realmName("player")) or order.done then return end
            order.done=true
            C_ChatInfo.SendAddonMessage("TisteltiOrder","DONE\t"..order.who.."\t"..order.id,"GUILD")
            refresh()
        end)
        row:Show()
    end
    listing:SetShown(#orders==0)
    listing:SetText("Todavía no hay encargos.")
    window.page:SetHeight(math.max(48,#orders*48))
end
local sections={
    {10,{{10,"Novedades"},{11,"Compañeros"}}},
    {4,{{4,"Equipo equipado"},{12,"En busca"},{14,"Buscar botín"}}},
    {2,{{2,"Recetas"},{9,"Calculadora"},{8,"Repartir materiales"},{13,"Carrito"}}},
    {3,{{3,"Encargos enviados"}}},
    {7,{{21,"Inventario"},{7,"Banco"}}},
    {15,{{20,"Mi JcJ"},{15,"Hermandad · BG"},{19,"Hermandad · Mundo"}}},
    {17,{{17,"Apariencia"},{22,"Marco personal"},{23,"Heráldica"}}},
    {18,{{18,"Mi personaje"},{24,"Logros"}}},
}
local function sectionFor(view)
    for _,section in ipairs(sections) do
        for _,page in ipairs(section[2]) do if page[1]==view then return section end end
    end
    return sections[1]
end
local function go(view)
    tab=view
    input:SetText("")
    refresh()
end
local function cartFor(db,who)
    db.carts=db.carts or {}
    db.carts[who]=db.carts[who] or {}
    return db.carts[who]
end
local function sendCraftOrder(db,who,entry)
    if not IsInGuild() then hint:SetText("Necesitas una hermandad para enviar el encargo.") return end
    db.seq=(db.seq or 0)+1
    local id=time().."-"..db.seq
    local msg=id.."\t"..entry.target.."\t"..entry.recipe
    if #msg>245 then hint:SetText("El nombre del encargo supera el límite de envío.") return end
    local ok,result=pcall(C_ChatInfo.SendAddonMessage,"TisteltiOrder",msg,"GUILD")
    local success=Enum and Enum.SendAddonMessageResult and Enum.SendAddonMessageResult.Success
    if not ok or result==false or (success and type(result)=="number" and result~=success) then
        hint:SetText("Envío interrumpido. Los encargos restantes siguen en el carrito.")
        return
    end
    db.orders[who..":"..id]={who=who,id=id,text=entry.recipe.." → "..ui.short(entry.target),recipe=entry.recipe,target=entry.target}
    return true
end
local sendingCart
local function sendCart(db,who,cart)
    if sendingCart or #cart==0 then return end
    local remaining=#cart
    sendingCart=cart
    local function nextEntry()
        if db~=state() or not IsInGuild() then
            sendingCart=nil
            refresh()
            hint:SetText("Envío interrumpido. Los encargos restantes siguen en el carrito.")
            return
        end
        if not sendCraftOrder(db,who,cart[1]) then
            sendingCart=nil
            local message=hint:GetText()
            refresh() hint:SetText(message)
            return
        end
        table.remove(cart,1)
        remaining=remaining-1
        if remaining==0 then sendingCart=nil end
        refresh()
        if remaining>0 then C_Timer.After(.7,nextEntry)
        elseif tab==13 then hint:SetText("Encargos enviados a sus artesanos.") end
    end
    nextEntry()
end

local function drawCards(items,columns)
    listing:Hide()
    window.cards=window.cards or {}
    local width=columns==2 and 412 or 832
    local top,rowHeight=window.roleRow and window.roleRow:IsShown() and 38 or 0,0
    for i,item in ipairs(items) do
        local card=window.cards[i]
        if not card then
            card=CreateFrame("Frame",nil,window.page,"BackdropTemplate")
            card:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
            card:SetBackdropColor(.025,.045,.075,.97)
            card:SetBackdropBorderColor(.36,.33,.23,.9)
            card.title=card:CreateFontString(nil,"OVERLAY","GameFontNormal")
            card.text=card:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
            card.title:SetJustifyH("LEFT") card.text:SetJustifyH("LEFT")
            card.text:SetPoint("TOPLEFT",card.title,"BOTTOMLEFT",0,-4)
            card.icon=card:CreateTexture(nil,"ARTWORK")
            card.icon:SetSize(32,32) card.icon:SetPoint("TOPLEFT",8,-9)
            card.buttons={}
            for j=1,3 do
                local b=ui.button(card)
                b:SetSize(125,24) b:SetPoint("TOPRIGHT",-8,-6-(j-1)*27)
                card.buttons[j]=b
            end
            window.cards[i]=card
        end
        card.icon:SetSize(item.artWidth or 32,item.artWidth and 46 or 32)
        local x=item.icon and ((item.artWidth or 32)+16) or 12
        local inner=width-x-(item.actions and 144 or 10)
        card.title:ClearAllPoints() card.title:SetPoint("TOPLEFT",x,-8)
        card.title:SetWidth(inner) card.text:SetWidth(inner)
        card.title:SetText(item.title) card.text:SetText(item.text or "")
        local color=item.color or {r=1,g=.82,b=.45}
        card.title:SetTextColor(color.r,color.g,color.b)
        if card.face then card.face:Hide() card.face=nil end
        card.icon:Show()
        card.icon:SetTexture(item.icon)
        if item.who and ui.paintGuildPortrait then
            card.header,card.portrait=card,card.icon
            ui.paintGuildPortrait(card,state(),item.who)
        end
        local tint=item.tint
        card.icon:SetVertexColor(tint and tint[2] or 1,tint and tint[3] or 1,tint and tint[4] or 1)
        for j,b in ipairs(card.buttons) do
            local a=item.actions and item.actions[j]
            b:SetShown(a~=nil)
            if a then b:SetText(a[1]) b:SetScript("OnClick",a[2]) end
        end
        card:SetScript("OnEnter",item.itemID and function(self)
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT") GameTooltip:SetHyperlink("item:"..item.itemID) GameTooltip:Show()
        end or nil)
        card:EnableMouse(item.itemID~=nil or item.who~=nil)
        if card.SetHyperlinksEnabled then
            card:SetHyperlinksEnabled(item.who~=nil)
            card:SetScript("OnHyperlinkEnter",function(self,link)
                if link:match("^item:") then GameTooltip:SetOwner(self,"ANCHOR_RIGHT") GameTooltip:SetHyperlink(link) GameTooltip:Show() end
            end)
            card:SetScript("OnHyperlinkLeave",function() GameTooltip:Hide() end)
            card:SetScript("OnHyperlinkClick",function(_,link)
                if link:match("^item:") and HandleModifiedItemClick then HandleModifiedItemClick(select(2,C_Item.GetItemInfo(link)) or link) end
            end)
        end
        card:SetScript("OnLeave",function() GameTooltip:Hide() end)
        local col=(i-1)%columns
        if col==0 then top=top+rowHeight rowHeight=0 end
        local h=math.max(item.artWidth and 64 or 52,card.title:GetStringHeight()+card.text:GetStringHeight()+22,item.actions and #item.actions*27+12 or 0)
        card:ClearAllPoints() card:SetPoint("TOPLEFT",col*(width+8),-top)
        card:SetSize(width,h) card:Show()
        rowHeight=math.max(rowHeight,h+6)
    end
    window.page:SetHeight(math.max(1,top+rowHeight))
end

local function bossReport(db,t,boss,zone,group,who,class)
    db.bossNews=db.bossNews or {}
    for _,r in ipairs(db.bossNews) do
        if r.boss==boss and r.zone==zone and r.group==group and math.abs(t-r.t)<15 then
            r.people[who]=class
            return false
        end
    end
    table.insert(db.bossNews,1,{t=t,boss=boss,zone=zone,group=group,people={[who]=class}})
    if #db.bossNews>100 then table.remove(db.bossNews) end
    return true
end

function ui.recordBossVictory(boss,zone,people)
    local db=state()
    local names={}
    for who in pairs(people) do names[#names+1]=who end
    table.sort(names)
    local t=time()
    local fresh=bossReport(db,t,boss,zone,names[1],names[1],people[names[1]])
    for _,who in ipairs(names) do
        bossReport(db,t,boss,zone,names[1],who,people[who])
        if fresh then send("B",t,table.concat({boss,zone,names[1],who,people[who]},"\t")) end
    end
    if fresh and tab==10 then refresh() end
end

-- Los nombres localizados permiten ilustrar también victorias anteriores.
local cachedNewsIcons
local function newsBossIcons()
    if cachedNewsIcons then return cachedNewsIcons end
    local icons={}
    local journal=ForeverDungeonJournal_NS
    for _,zone in ipairs(journal and journal.ORDER or {}) do
        local dungeon=journal.DB and journal.DB[zone]
        local localized=journal.LocalizeDungeonName and journal.LocalizeDungeonName(zone) or zone
        for _,boss in ipairs(dungeon and dungeon.bosses or {}) do
            if boss.name and not boss.trash and not boss.recipeTab then
                local name=journal.LocalizeBossName and journal.LocalizeBossName(boss.name) or boss.name
                local npc=boss.npcID or boss.portraitNpcID
                local display=boss.displayID or (journal.STATIC_DISPLAY_IDS or {})[npc]
                local icon=boss.customIcon
                if not icon and (journal.BAKED_PORTRAITS or {})[display] then
                    icon="Interface\\AddOns\\ForeverDungeonJournal\\Media\\Portraits\\"..display
                end
                icons[localized.."\t"..name]=icon
                icons[zone.."\t"..boss.name]=icon
                if dungeon.icon then icons[localized]=dungeon.icon icons[zone]=dungeon.icon end
            end
        end
    end
    if next(icons) then cachedNewsIcons=icons end
    return icons
end
local victorySymbols={
    ["El Carnicero"]="INV_Axe_04",["El Abandonado"]="Ability_Creature_Cursed_02",
    ["Colmimarchito"]="Ability_Hunter_Pet_Wolf",["Aggem Malaespina"]="Spell_Nature_Thorns",
    ["Portavoz de la muerte Jargba"]="Spell_Shadow_ShadowBolt",["Agathelos el Furioso"]="Ability_Hunter_Pet_Boar",
    ["Señor Supremo Colmicarnero"]="INV_Weapon_Halberd_05"}
local function drawNews(db)
    local news={}
    local function add(t,text)
        if t then news[#news+1]={t=t,text=text} end
    end
    for _,entry in ipairs(db.epics or {}) do add(entry.t,ui.storyText(entry.text)) end
    for _,r in pairs(db.orders or {}) do
        add(tonumber(r.id:match("^(%d+)")),ui.short(r.who).." pidió "..(r.recipe or r.text)..(r.done and " · completado" or ""))
    end
    for _,w in pairs(db.wishes or {}) do
        local id=tonumber(w.text) or tonumber(w.text:match("item:(%d+)"))
        local name=id and C_Item.GetItemInfo(id)
        add(tonumber(w.id:match("^(%d+)")),ui.short(w.who).." marcó "..(name or w.text).." como objetivo"..(w.done and " · conseguido" or ""))
    end
    local victories={}
    local icons=newsBossIcons()
    local function victory(t,boss,zone,people,legacy,finish)
        local labels,keys={},{}
        for who,class in pairs(people or {}) do
            local key=artisanKey(who)
            keys[key]=true
            local c=RAID_CLASS_COLORS and RAID_CLASS_COLORS[type(class)=="string" and class~="" and class or (db.classes or {})[key]]
            local name=ui.short(who)
            if c then name=("|cff%02x%02x%02x%s|r"):format(math.floor(c.r*255),math.floor(c.g*255),math.floor(c.b*255),name) end
            labels[#labels+1]=name
        end
        for _,v in ipairs(victories) do
            if v.boss==boss and v.zone==zone and ((legacy and v.t>=t-5 and v.t<=(finish or t)+5) or math.abs(v.t-t)<15) then
                for key in pairs(keys) do if v.keys[key] then return end end
            end
        end
        victories[#victories+1]={t=t,boss=boss,zone=zone,keys=keys}
        table.sort(labels)
        news[#news+1]={t=t,title=boss.." derrotado",text=zone..(#labels>0 and ("\nGrupo · "..table.concat(labels,", ")) or ""),
            icon=icons[zone.."\t"..boss] or (victorySymbols[boss] and "Interface\\Icons\\"..victorySymbols[boss]) or icons[zone] or "Interface\\Icons\\INV_Misc_Bone_02"}
    end
    for _,v in ipairs(db.bossNews or {}) do victory(v.t,v.boss,v.zone,v.people) end
    for _,h in ipairs((TisteltiJourneyDB or {}).history or {}) do
        for boss in pairs(h.bosses or {}) do
            if h.name and h.start then victory(h.start,boss,h.name,h.people,true,h.stop) end
        end
    end
    table.sort(news,function(a,b) if a.t==b.t then return (a.title or a.text)<(b.title or b.text) end return a.t>b.t end)
    local cards={}
    for i=1,math.min(30,#news) do
        local e=news[i]
        cards[i]={title=date("%d/%m %H:%M",e.t).."   "..(e.title or "Actividad de hermandad"),text=e.text,icon=e.icon}
    end
    if #cards==0 then cards[1]={title="Crónica de la hermandad",text="Aquí aparecerán los jefes derrotados, el botín y los encargos."} end
    drawCards(cards,1)
end
local function profileRoleChecks(db,who,own)
    if not window.roleRow then
        local row=CreateFrame("Frame",nil,window.page)
        row:SetPoint("TOPLEFT") row:SetSize(684,30)
        row.checks={}
        for i,entry in ipairs({{"AUTO","Automático"},{"TANK","Tanque"},{"HEALER","Sanador"},{"DAMAGER","Daño"}}) do
            local check=CreateFrame("CheckButton",nil,row,"UICheckButtonTemplate")
            check:SetSize(24,24) check:SetPoint("LEFT",(i-1)*132,0)
            local label=check:CreateFontString(nil,"OVERLAY","GameFontHighlight")
            label:SetPoint("LEFT",check,"RIGHT",2,0) label:SetText(entry[2])
            check.label=label
            check:SetHitRectInsets(0,-label:GetStringWidth()-4,0,0)
            row.checks[entry[1]]=check
        end
        window.roleRow=row
    end
    local row=window.roleRow
    local selected
    if own then selected=TisteltiJourneyDB.mainRole else selected=window.companionRoleFilter end
    row.checks.AUTO.label:SetText(own and "Automático" or "Todos los roles")
    for code,check in pairs(row.checks) do
        local value=code~="AUTO" and code or nil
        check:SetChecked(selected==value)
        check:SetScript("OnClick",function()
            if own then TisteltiJourneyDB.mainRole=value snapshot()
            else
                window.companionRoleFilter=value
                window.scroll:SetVerticalScroll(0)
            end
            refresh()
        end)
    end
    listing:ClearAllPoints() listing:SetPoint("TOPLEFT",window.page,"TOPLEFT",0,-34)
    row:Show()
end
refresh=function()
    if not window or not window:IsVisible() or not available() then return end
    local db=state()
    for _,card in ipairs(window.cards or {}) do card:Hide() end
    if ui.hideSeasonBoard then ui.hideSeasonBoard() end
    ui.hideCraft() ui.hideBank() ui.hideGear()
    if ui.hideMaterials then ui.hideMaterials() end
    if window.roleRow then window.roleRow:Hide() end
    listing:ClearAllPoints() listing:SetPoint("TOPLEFT",window.page,"TOPLEFT",0,0)
    local paper=tab==18
    window.paper:SetShown(paper)
    if paper then
        listing:SetTextColor(.12,.065,.025)
        listing:SetShadowOffset(0,0)
    else
        listing:SetTextColor(.95,.94,.90)
        listing:SetShadowOffset(1,-1)
    end
    local me=artisanKey(realmName("player"))
    if tab==23 and not guildLeader(db,me) then tab=17 end
    local section=sectionFor(tab)

    for ix,marker in pairs(window.navMarkers) do
        marker:SetShown(ix==section[1])
        ui.guildNavStyle(window.nav[ix],1,ix==section[1])
    end
    for i,b in ipairs(window.subtabs) do
        local spec=section[2][i]
        if spec and spec[1]==23 and not guildLeader(db,me) then spec=nil end
        b:SetShown(spec~=nil)
        if spec then
            local view=spec[1]
            b:SetText(spec[2])
            ui.guildNavStyle(b,1,view==tab)
            b:SetScript("OnClick",function() go(view) end)
        end
    end
    input:SetShown(tab==14 or tab==16)
    if window.rankFrameCheck then window.rankFrameCheck:Hide() end
    if window.frameSelectors then window.frameSelectors:Hide() end
    if window.orderFilter then window.orderFilter:Hide() end
    for _,row in ipairs(window.orderRows or {}) do row:Hide() end
    listing:Show()
    window.scroll:SetShown(tab~=2 and tab~=21 and tab~=7 and tab~=9)
    window.scroll:ClearAllPoints()
    window.scroll:SetPoint("TOPLEFT",window,"TOPLEFT",30,(tab==14 or tab==16 or tab==3) and -150 or -115)
    window.scroll:SetPoint("BOTTOMRIGHT",window,"BOTTOMRIGHT",-52,68)
    if window.lastTab~=tab then window.scroll:SetVerticalScroll(0) window.lastTab=tab end
    rows={} title:SetText(names[tab])
    for _,b in ipairs(actions) do b:Hide() end
    window.member:Hide()
    local function action(i,label,fn)
        local b=actions[i] b:SetText(label) b:SetScript("OnClick",fn) b:Show()
    end
    local scene=section[1]==7 and "Banco" or section[1]==15 and "JcJ" or tab==10 and "Puerto" or ((tab==9 or tab==11 or tab==12) and "Cubierta" or "Ciudad")

    local contrast=db.contrast or 2
    if window.scene~=scene or window.contrast~=contrast then
        window.paintScene(scene,({.34,.53,.72})[contrast])
        window.scene,window.contrast=scene,contrast
    end
    window.rail:SetBackdropColor(.023,.046,.075,({.38,.55,.72})[contrast])
    window.gridShade:SetAlpha(tab==11 and 1 or ({.45,.75,1})[contrast])
    local _,class=UnitClass("player")
    local tint=RAID_CLASS_COLORS and RAID_CLASS_COLORS[class] or {r=1,g=.82,b=.45}
    local palettes={{tint.r,tint.g,tint.b},{1,.82,.45},{.65,.85,1},{.92,.78,1}}
    local paletteNames={"Clase","Dorado","Azul","Lila"}
    local profileStyle=(db.profileStyles or {})[me] or 1
    local c=palettes[profileStyle] or palettes[1]
    window.identity:SetBackdropBorderColor(c[1],c[2],c[3],.9)
    window.identityText:SetTextColor(.42+.58*c[1],.42+.58*c[2],.42+.58*c[3])
    window.identityText:SetText(ui.short(me or "").."\n"..(UnitClass("player") or "").." · "..UnitLevel("player"))
    if SetPortraitTexture then SetPortraitTexture(window.identityFace,"player") end
    if tab==4 or tab==12 or tab==14 then
        local names,seen={},{}
        local function include(n) if n and not seen[n] then seen[n]=true names[#names+1]=n end end
        for n in pairs(db.gear or {}) do include(n) end
        for _,w in pairs(db.wishes or {}) do include(w.who) end
        for n in pairs(db.members or {}) do include(n) end
        for n in pairs(db.roster or {}) do include(n) end
        table.sort(names)
        if not seen[window.gearWho] then window.gearWho=nil end
        window.member:SetText(window.gearWho and ui.short(window.gearWho) or (tab==14 and ui.short(me) or "Todos los personajes"))
        window.member:SetScript("OnClick",function()
            local nextIndex=1
            for i,n in ipairs(names) do if n==window.gearWho then nextIndex=i+1 break end end
            window.gearWho=names[nextIndex]
            window.scroll:SetVerticalScroll(0)
            refresh()
        end)
        window.member:Show()
    end
    if tab==21 or tab==7 then
        action(3,db.splitBags and "Bolsas: separadas" or "Bolsas: juntas",function()
            db.splitBags=not db.splitBags refresh()
        end)
    end
    if section[1]==15 then
        action(3,window.honorLegend and "Cerrar leyenda" or "Leyenda de rangos",function() window.honorLegend=not window.honorLegend refresh() end)
        if window.honorLegend then
            hint:SetText("Rangos de hermandad · Mérito acumulado")
            local cards={}
            for i,label in ipairs(ui.rankLegend()) do
                cards[#cards+1]={title=i==1 and "Cómo puntúas" or label,text=i==1 and label or ""}
            end
            drawCards(cards,2) return
        end
    end
    if tab==10 then
        title:SetText((GetGuildInfo("player")) or "TisteltiGuild")
        hint:SetText("Actividad reciente de la hermandad")
        drawNews(db) return
    elseif tab==11 then
        hint:SetText("Filtra por rol. Perfil, equipo y objetivos se despliegan en su propia tarjeta.")
        profileRoleChecks(db,nil,false)
        window.companionExpanded=window.companionExpanded or {}
        local expanded=window.companionExpanded
        local cards=ui.companionCards(db,me,window.companionRoleFilter,expanded,function(who,mode)
            expanded[who]=expanded[who]~=mode and mode or nil
            refresh()
        end)
        drawCards(cards,1) return
    elseif tab==18 then
        hint:SetText("Perfiles registrados por personaje · "..(db.share and IsInGuild() and "Sincronización de hermandad activa" or "Modo local"))
        local who=me
        local guild=(db.roster or {})[who]
        local profile=(db.members or {})[who]
        local level,role
        if profile then level,role=profile.body:match("^(%d+);([^;]*);") end
        if who and (profile or guild) then
            local identity={ui.short(who)}
            if guild and guild.label then identity[#identity+1]=guild.label end
            level=(guild and guild.level and guild.level>0 and guild.level) or level
            if level then identity[#identity+1]="Nivel "..level end
            if guild and guild.rank and guild.rank~="" then identity[#identity+1]=guild.rank end
            if guild then identity[#identity+1]=guild.online and "Conectado" or "Desconectado" end
            line(table.concat(identity," · "))
            local roles={TANK="Tanque",HEALER="Sanador",DAMAGER="Daño"}
            local spec=(db.specs or {})[who]
            if spec and (not guild or spec~=guild.label) then line("Especialización · "..spec) end
            local season=ui.guildSeason(time())
            local honor=((db.seasons or {})[season] or {})[who]
            if honor then
                local position,total=ui.guildHonorStanding(db,season,who)
                if honor.lifetime then line("Bajas con honor totales · "..honor.lifetime) end
                if honor.honorName then line("Rango de honor · "..honor.honorName) end
                if position then line(ui.rankLabel(ui.totalMerit(db,who)).." · "..ui.guildPoints(honor).." puntos · Puesto "..position.."/"..total) end
            end
            role=ui.primaryRole(db,who,role)
            profileRoleChecks(db,who,tab==18)
            line((tab==18 and "Rol principal · " or "Rol en mi vista · ")..(roles[role] or "Sin confirmar"))
            local stats=(db.stats or {})[who]
            if stats then
                local visits,bosses=stats.body:match("^(%d+),(%d+),")
                line("Expediciones registradas · "..visits.."     Jefes registrados · "..bosses)
                if tonumber(bosses)>0 then line("Hito de Tistelti · Primer jefe registrado") end
            end
            local profs=ui.profileProfessions(db,who)
            if profs~="" then line("Oficios · "..profs) end
            if profile and profile.t then line("Último registro · "..date("%d/%m %H:%M",profile.t)) end
        end
        if tab==18 then action(1,db.share and "Dejar de compartir" or "Compartir mi perfil",function() db.share=not db.share wipe(queue) snapshot() refresh() end) end
        if tab==18 then
            action(3,"Mi JcJ",function() go(20) end)
            action(2,"Color · "..paletteNames[profileStyle],function()
                db.profileStyles=db.profileStyles or {}
                db.profileStyles[me]=profileStyle%#palettes+1
                refresh()
            end)
        end
        if not profile and not guild then line("Esperando perfiles de compañeros con TisteltiGuild conectado.") end
    elseif tab==24 then
        ui.recordFrameGoals(db,me)
        hint:SetText("Recompensas de "..ui.short(me))
        drawCards(ui.frameAchievements(),2)
        return
    elseif tab==23 then
        local edit
        if guildLeader(db,me) then
            edit=function(code)
                if state()~=db or not guildLeader(db,me) then return end
                db.heraldry=code
                send("L","1",code)
                ui.applyCrests() refresh()
            end
        end
        hint:SetText(edit and "Elige el marco y el acabado de cada rango JcJ." or "Escudos de rango elegidos por la jefatura de hermandad.")
        drawCards(ui.guildCrestCards(db,edit),2)
        return
    elseif tab==22 then
        hint:SetText("")
        if not window.rankFrameCheck then
            local check=CreateFrame("CheckButton",nil,window,"UICheckButtonTemplate")
            check:SetSize(24,24)
            check:SetPoint("LEFT",hint,"LEFT")
            local caption=check:CreateFontString(nil,"OVERLAY","GameFontHighlight")
            caption:SetPoint("LEFT",check,"RIGHT",3,0)
            caption:SetText("Mostrar marcos de rango")
            check:SetHitRectInsets(0,-caption:GetStringWidth()-6,0,0)
            check:SetScript("OnClick",function(self)
                TisteltiJourneyDB.hideRankFrames=not self:GetChecked()
                ui.applyCrests()
            end)
            window.rankFrameCheck=check
        end
        window.rankFrameCheck:SetChecked(TisteltiJourneyDB.hideRankFrames==false)
        window.rankFrameCheck:Show()
        ui.recordFrameGoals(db,me)
        local unit=window.frameUnit or "player"
        action(1,unit=="player" and "Vista: mi personaje" or "Vista: objetivo",function()
            window.frameUnit=unit=="player" and "target" or "player"
            refresh()
        end)
        action(2,"Ver logros",function() go(24) end)
        listing:Hide()
        if not window.frameSelectors then window.frameSelectors=CreateFrame("Frame",nil,window.page) end
        local panel=window.frameSelectors
        panel:SetPoint("TOPLEFT",0,-8) panel:SetSize(820,220) panel:Show()
        ui.personalFrameSelectors(panel,unit,refresh)
        window.page:SetHeight(240)
        return
    elseif tab==17 then
        hint:SetText("Contraste del paisaje y de los paneles")
        local modes={"Suave","Medio","Alto"}
        drawCards({{title="Contraste del paisaje y de los paneles",text="Contraste actual · "..modes[contrast],actions={{"Cambiar contraste",function() db.contrast=contrast%3+1 refresh() end},{"Restablecer",function() db.contrast=2 refresh() end}}}},1)
        return
    elseif tab==20 then
        hint:SetText("Tu historial personal · Los marcadores se guardan al terminar un campo de batalla.")
        local current=ui.guildSeason(time())
        local season=math.min(window.pvpSeason or current,current)
        local cards={}
        ui.personalPvP(function(label,value) cards[#cards+1]={title=label,text=value} end,season,db,me)
        drawCards(cards,2)
        if season>0 then action(1,"Anterior",function() window.pvpSeason=season-1 refresh() end) end
        if season<current then action(2,"Siguiente",function() window.pvpSeason=season+1 refresh() end) end
        return
    elseif tab==15 or tab==19 then
        if not window.pvpTracked then
            local world=tab==19
            hint:SetText("Histórico oficial del juego · No son puntos ni rangos de Tistelti.")
            action(1,"Ver temporada Tistelti",function() window.pvpTracked=true refresh() end)
            action(2,"Pedir actualización",function() snapshot() send("H","1","?") refresh() end)
            window.member:SetText(world and (window.pvpOfficialTotal and "Orden: HK totales" or "Orden: HK mundo") or
                (window.pvpOfficialTotal and "Orden: BG jugados" or "Orden: HK en BG"))
            window.member:SetScript("OnClick",function() window.pvpOfficialTotal=not window.pvpOfficialTotal refresh() end)
            window.member:Show()
            local board=ui.officialPvPBoard(db,me,world,window.pvpOfficialTotal)
            listing:Hide()
            ui.seasonBoard(window.page,board,0,
                "— = estadística desconocida, no cero. Cada compañero debe usar 0.13.3 o posterior y compartir su perfil.\nLos totales oficiales se leen del panel de estadísticas y se conservan con su fecha de actualización.",world,true)
            return
        end
        local current=ui.guildSeason(time())
        local season=math.min(window.pvpSeason or current,current)
        local order=tab==15 and "bg" or (window.worldSeasonOnly and "world" or "lifetime")
        if tab==19 then
            window.member:SetText(order=="world" and "Orden: HK de temporada" or "Orden: HK totales")
            window.member:SetScript("OnClick",function() window.worldSeasonOnly=not window.worldSeasonOnly refresh() end)
            window.member:Show()
        end
        hint:SetText(order=="lifetime" and "Puesto por bajas con honor de toda la trayectoria. Los puntos corresponden al mundo abierto en esta temporada."
            or order=="world" and "Puesto por bajas con honor registradas en mundo abierto durante la temporada."
            or "Puesto por puntos de temporada en campos de batalla: 20 por campo jugado y 2 por remate.")
        line("Temporada "..season.." · "..ui.seasonDates(season))
        line("Cuenta desde la primera lectura de cada personaje. Los campos y duelos requieren estadísticas disponibles.")
        local board={}
        local seasonRows=(db.seasons or {})[season] or {}
        local members={}
        if season==current then
            for who in pairs(db.roster or {}) do members[who]=true end
            members[me]=true
        end
        for who in pairs(seasonRows) do
            if season~=current or not next(db.roster or {}) or db.roster[who] then members[who]=true end
        end
        for who in pairs(members) do
            local r=seasonRows[who] or {}
            local n=r.world
            if tab==15 then n=r.bgDeaths end
            board[#board+1]={who=who,r=r,n=n,merit=ui.totalMerit(db,who,season)}
        end
        ui.orderHonorBoard(board,order)
        listing:Hide()
        ui.seasonBoard(window.page,board,season,ui.seasonDates(season),tab==19)
        action(3,"Ver histórico oficial",function() window.pvpTracked=false refresh() end)
        if season>0 then action(1,"Anterior",function() window.pvpSeason=season-1 refresh() end) end
        if season<current then action(2,"Siguiente",function() window.pvpSeason=season+1 refresh() end) end
        return
    elseif tab==14 then
        local lootCards={}
        local function lootCard(hit,valuation)
            local id=hit.id
            local _,_,quality=C_Item.GetItemInfo(id)
            lootCards[#lootCards+1]={title=hit.name,itemID=id,icon=C_Item.GetItemIconByID(id) or 134400,
                color=ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality],
                text="Procedencia · "..hit.source.."\nValoración · "..valuation,
                actions={{"Marcar en busca",function() input:SetText(tostring(id)) record("wishes","W") end}}}
        end
        hint:SetText("Estimación por casilla, nivel de objeto y atributos del personaje. Elige una pieza para marcarla para ti.")
        if value()=="" then
            local target=window.gearWho or me
            line("|cffffd588Mejoras estimadas para "..ui.short(target).."|r")
            local options,reason=ui.suggestLoot(db,target,me)
            for i=1,math.min(10,#options) do
                local hit=options[i]
                lootCard(hit,hit.guide and "Catálogo por nivel y armadura; mejora sin confirmar" or ("+%.1f estimados para clase y rol"):format(hit.rank))
            end
            if #options==0 then line(reason or "Sin mejoras confirmadas para el equipo registrado. Puedes buscar otra pieza por nombre o jefe.") end
        elseif window.lootQuery and window.lootQuery==value() then
            line("|cffffd588Botín encontrado|r")
            for _,hit in ipairs(window.lootHits) do
                lootCard(hit,"Resultado de búsqueda; mejora sin confirmar")
            end
            if #window.lootHits==0 then line("Sin coincidencias. También puedes guardar el nombre o ID de la pieza.") end
        end
        action(1,db.share and IsInGuild() and "Compartir objetivo" or "Guardar objetivo local",function()
            local id=value():match("item:(%d+)")
            if id then input:SetText(id) end
            record("wishes","W")
        end)
        if #lootCards>0 then drawCards(lootCards,1) return end
    elseif tab==12 then
        hint:SetText("Piezas buscadas por personaje. Pulsa un objetivo tuyo para marcarlo conseguido.")
        local cards,marked={},{}
        local target=window.gearWho or me
        local sources=ui.gearSources(db)
        for _,w in pairs(db.wishes) do
            if not w.done and (not window.gearWho or window.gearWho==w.who) then
                local id=tonumber(w.text:match("item:(%d+)") or w.text) or C_Item.GetItemInfoInstant(w.text)
                local wish=w
                if w.who==target then marked[id or w.text]=true end
                cards[#cards+1]={title=(id and C_Item.GetItemInfo(id)) or w.text,itemID=id,icon=id and C_Item.GetItemIconByID(id),
                    text=ui.short(w.who)..(id and (" · "..ui.wishHelp(id,sources)) or ""),
                    actions=w.who==me and {{"Conseguido",function() wish.done=true send("D",wish.id,"W") refresh() end}} or nil}
            end
        end
        table.sort(cards,function(a,b) return a.title<b.title end)
        local options,reason=ui.suggestLoot(db,target,me)
        local shown=0
        for _,hit in ipairs(options) do
            local id=hit.id
            if not marked[id] then
                cards[#cards+1]={title=hit.name,icon=C_Item.GetItemIconByID(id) or 134400,itemID=id,
                    text="Sugerencia · "..ui.short(target).."\n"..hit.source,
                    actions=target==me and {{"Marcar en busca",function() input:SetText(tostring(id)) record("wishes","W") end}} or nil}
                shown=shown+1
                if shown==6 then break end
            end
        end
        if #cards>0 then drawCards(cards,1) return end
        line(reason or "Sin objetivos para este personaje.")
    elseif tab==2 or tab==9 then
        hint:SetText(tab==9 and "Elige una receta e introduce tus aportaciones. Se usa el menor entre vendedor, última subasta y media de los días más baratos." or "Elige un oficio y una receta para consultar el coste, los materiales y sus artesanos.")
        ui.craft(window,db,me,"",refresh,function(recipe,target,record,spellID)
            local cart=cartFor(db,me)
            cart[#cart+1]={recipe=recipe,target=target,spellID=spellID,mats=record.mats,reagents=record.reagents}
            hint:SetText("Añadido al carrito · "..recipe.." · "..ui.short(target))
        end,tab==9)
    elseif tab==13 then
        hint:SetText("Revisa cada fabricación y su artesano. El encargo se crea al pulsar Enviar.")
        local cart=cartFor(db,me)
        local cards={}
        local sum,incomplete=0,false
        for i,r in ipairs(cart) do
            local quote=ui.quoteRecipe(r)
            local total,_,_,partial=ui.recipeTotals(quote,1,{})
            sum=sum+total
            incomplete=incomplete or partial
            local breakdown={}
            for _,m in ipairs(quote) do
                breakdown[#breakdown+1]=m.qty.." × "..m.name.." · "..(m.price and (ui.materialMoney(m.price).."/u") or ("precio pendiente\n   |cffcfbf9f"..(m.help or "").."|r"))
            end
            local entry=r
            cards[#cards+1]={title=r.recipe.."   "..(partial and "Sin cotizar" or ui.materialMoney(total)),
                text=ui.short(r.target).."\n"..table.concat(breakdown,"   ·   "),
                actions=sendingCart~=cart and {{"Quitar",function()
                    if sendingCart==cart then return end
                    for index,r in ipairs(cart) do if r==entry then table.remove(cart,index) break end end
                    refresh()
                end}} or nil}
        end
        if #cart>0 then
            if sendingCart~=cart then
                action(2,"Enviar carrito ("..#cart..")",function() sendCart(db,me,cart) end)
                action(3,"Vaciar carrito",function() if sendingCart~=cart then wipe(cart) refresh() end end)
            else
                hint:SetText("Enviando encargos · "..#cart.." en el carrito")
                drawCards(cards,1) return
            end
            hint:SetText("Coste del carrito · "..(incomplete and "Sin cotizar" or ui.materialMoney(sum)))
            drawCards(cards,1) return
        end
        line("Tu carrito está vacío. Elige una receta y su artesano para añadirla.")
    elseif tab==8 then
        window.scroll:Hide()
        local settings=window.materialSettings
        hint:SetText(settings and "Ajusta los bordes de oficio y los avisos de subasta. Los cambios se aplican al momento." or "Elige un material y marca tus destinatarios favoritos con la estrella.")
        title:SetText(settings and "Repartir materiales · Ajustes" or "Repartir materiales")
        ui.materials(window,db,refresh,settings)
        action(3,settings and "Volver al reparto" or "Ajustes del reparto",function()
            window.materialSettings=not settings
            refresh()
        end)
    elseif tab==21 then
        hint:SetText("Objetos que llevas contigo")
        ui.bank(window,nil,nil,refresh,ui.inventoryBags(),db.splitBags)
        return
    elseif tab==7 then
        hint:SetText("Contenido de la última visita. Abre el banco para actualizar sus casillas.")
        local shared={}
        for _,tabs in pairs(db.bank or {}) do
            for id,page in pairs(tabs) do
                if not shared[id] or (page.t or 0)>(shared[id].t or 0) then shared[id]=page end
            end
        end
        ui.bank(window,(db.personalBank or {})[me],shared,refresh,nil,db.splitBags)
        return
    elseif tab==3 then
        hint:SetText("Los encargos se crean desde Profesiones. Cada artesano puede marcar los suyos como hechos.")
        action(1,window.showClosedOrders and "Ocultar hechos" or "Mostrar hechos",function() window.showClosedOrders=not window.showClosedOrders refresh() end)
        displayOrders(db)
        return
    elseif tab==4 then
        hint:SetText("Equipo guardado por personaje. La cara se actualiza al tenerlo disponible.")
        action(1,"Actualizar fichas",function() snapshot() send("H","1","?") refresh() end)
        local populated=ui.gear(window.page,db,artisanKey,window.gearWho,refresh)
        listing:SetShown(not populated)
        listing:SetText("Todavía no hay equipo registrado.")
        return
    end
    draw()
    if paper then window.paper:SetHeight(math.min(449,math.max(72,listing:GetStringHeight()+34))) end
end
function GestionGuildAbrir()
    if not available() then return end
    updateRoster()
    local request=C_GuildInfo and C_GuildInfo.GuildRoster or GuildRoster
    if request and IsInGuild() then request() end
    if not window then
        local shell=CreateFrame("Frame","GestionGuildPanel",UIParent,"BackdropTemplate")
        shell:SetSize(1100,631)
        shell:SetScale(math.min(1,UIParent:GetWidth()/1120,UIParent:GetHeight()/675))
        shell:SetPoint("CENTER")
        shell:SetFrameStrata("DIALOG")
        shell:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
        shell:SetBackdropColor(.035,.056,.078,.98)
        shell:SetBackdropBorderColor(.57,.44,.25,1)
        ui.panel(shell,true)
        local header=CreateFrame("Frame",nil,shell,"BackdropTemplate")
        header:SetPoint("TOPLEFT",shell,"TOPLEFT",2,-2)
        header:SetPoint("TOPRIGHT",shell,"TOPRIGHT",-2,-2)
        header:SetHeight(29)
        header:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8"})
        header:SetBackdropColor(.035,.05,.075,.96)
        local icon=header:CreateTexture(nil,"ARTWORK")
        icon:SetTexture("Interface\\AddOns\\TisteltiGuild\\Media\\Assassin")
        icon:SetSize(26,26)
        icon:SetPoint("LEFT",header,"LEFT",8,0)
        local brand=header:CreateFontString(nil,"OVERLAY","GameFontNormal")
        brand:SetPoint("LEFT",icon,"RIGHT",6,0)
        local meta=(C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
        brand:SetText("TisteltiGuild   ·   "..(meta and meta("TisteltiGuild","Version") or "desarrollo"))
        -- Dibuja la insignia sobre la cabecera exterior.
        local logo=header:CreateTexture(nil,"OVERLAY")
        logo:SetTexture("Interface\\AddOns\\TisteltiGuild\\Media\\Assassin")
        logo:SetSize(62,62) logo:SetPoint("CENTER",header,"CENTER",0,7)
        shell:EnableMouse(true) shell:SetMovable(true) shell:SetClampedToScreen(true)
        shell:RegisterForDrag("LeftButton")
        shell:SetScript("OnDragStart",shell.StartMoving) shell:SetScript("OnDragStop",shell.StopMovingOrSizing)
        window=CreateFrame("Frame",nil,shell)
        window:SetSize(940,596)
        window:SetPoint("TOPRIGHT",-2,-33)
        table.insert(UISpecialFrames,"GestionGuildPanel")
        local function font(x,y,width,style)
            local f=window:CreateFontString(nil,"OVERLAY",style) f:SetPoint("TOPLEFT",x,y) f:SetWidth(width) f:SetJustifyH("LEFT") return f
        end
        title=font(16,-16,600,"GameFontNormalLarge")
        window.paintScene=ui.guildBackdrop(shell)
        window.navMarkers,window.nav={},{}
        local sidebar=CreateFrame("Frame",nil,shell,"BackdropTemplate")
        window.rail=sidebar
        sidebar:SetSize(154,596)
        sidebar:SetPoint("TOPLEFT",2,-33)
        sidebar:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
        sidebar:SetBackdropColor(.023,.046,.075,.98)
        sidebar:SetBackdropBorderColor(.63,.48,.24,1)
        local crest=sidebar:CreateFontString(nil,"OVERLAY","GameFontNormal")
        crest:SetPoint("TOPLEFT",9,-9)
        crest:SetText("HERMANDAD")
        local identity=button(sidebar,"",138,8,-30,function() go(18) end)
        identity:SetHeight(43)
        window.identity=identity
        local face=identity:CreateTexture(nil,"OVERLAY")
        face:SetSize(32,32)
        face:SetPoint("LEFT",4,0)
        local mask=identity:CreateMaskTexture()
        mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
        mask:SetAllPoints(face)
        face:AddMaskTexture(mask)
        window.identityFace=face
        local text=identity:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        text:SetPoint("LEFT",face,"RIGHT",4,0)
        text:SetPoint("RIGHT",identity,"RIGHT",-3,0)
        text:SetJustifyH("LEFT")
        window.identityText=text
        if STANDARD_TEXT_FONT then title:SetFont(STANDARD_TEXT_FONT,23,"") end
        for i,ix in ipairs({10,4,2,3,7,15,17}) do
            local target=ix
            local icons={[10]="INV_Misc_Book_09",[4]="INV_Chest_Chain_04",[2]="Trade_BlackSmithing",[3]="INV_Letter_15",[7]="INV_Box_02",[15]="INV_Sword_04",[17]="Trade_Engineering"}
            local b=button(sidebar,"|TInterface\\Icons\\"..icons[ix]..":15|t "..names[ix],134,9,-83-(i-1)*38,function() tab=target==15 and 20 or target offset=0 input:SetText("") refresh() end)
            b:SetHeight(32)
            local marker=b:CreateTexture(nil,"OVERLAY")
            marker:SetColorTexture(1,.77,.30,1)
            marker:SetPoint("TOPLEFT",0,0)
            marker:SetPoint("BOTTOMLEFT",0,0)
            marker:SetWidth(3)
            window.navMarkers[ix],window.nav[ix]=marker,b
        end
        window.subtabs={}
        for i=1,4 do window.subtabs[i]=button(window,"",173,16+(i-1)*177,-46,function() end) end
        window.member=button(window,"",182,736,-46,function() end)
        window.gridShade=ui.guildSurface(window,10,-77,920,494,.35)
        window.paper=window:CreateTexture(nil,"BACKGROUND",nil,6)
        window.paper:SetTexture("Interface\\QuestFrame\\QuestBG")
        window.paper:SetTexCoord(.03,.56,.04,.59)
        window.paper:SetPoint("TOPLEFT",16,-102)
        window.paper:SetSize(874,200)
        window.paper:SetAlpha(.90)
        hint=font(18,-84,894,"GameFontHighlightSmall")
        input=CreateFrame("EditBox",nil,window,"InputBoxTemplate")
        input:SetSize(888,24) input:SetPoint("TOPLEFT",22,-110) input:SetAutoFocus(false) input:SetMaxLetters(150)
        input:SetScript("OnEnterPressed",function(self) self:ClearFocus()
            if tab==14 then window.lootQuery=value() window.lootHits=ui.findGuildLoot(value()) end
            refresh()
        end)
        window.scroll=CreateFrame("ScrollFrame",nil,window,"UIPanelScrollFrameTemplate")
        window.page=CreateFrame("Frame",nil,window.scroll)
        window.page:SetSize(845,1)
        window.scroll:SetScrollChild(window.page)
        listing=window.page:CreateFontString(nil,"OVERLAY","GameFontHighlight")
        listing:SetPoint("TOPLEFT")
        listing:SetWidth(842)
        listing:SetJustifyH("LEFT")
        listing:SetSpacing(2)
        listing:SetShadowOffset(1,-1)
        if window.page.SetHyperlinksEnabled then window.page:SetHyperlinksEnabled(true)
        window.page:SetScript("OnHyperlinkEnter",function(self,link)
            if link:match("^tgmark:") then link=link:gsub("^tgmark:","item:") end
            if link:match("^tisteltiwish:") or link:match("^tgcart:") then return end
            link=link:gsub("^tisteltiloot:","item:")
            GameTooltip:SetOwner(self,"ANCHOR_CURSOR")
            GameTooltip:SetHyperlink(link)
            GameTooltip:Show()
        end)
        window.page:SetScript("OnHyperlinkClick",function(_,link)
            local mark=link:match("^tgmark:(%d+)$")
            if mark and tab==12 then
                local me=artisanKey(realmName("player"))
                if window.gearWho and window.gearWho~=me then return end
                for _,w in pairs(state().wishes) do if w.who==me and not w.done and w.text==mark then return end end
                input:SetText(mark) record("wishes","W") return
            end
            local loot=link:match("^tisteltiloot:(%d+)$")
            if loot and tab==14 then input:SetText(loot) refresh() return end
            local id=link:match("^tisteltiwish:(%d+%-%d+)$")
            if tab~=12 or not id then return end
            local me=artisanKey(realmName("player"))
            local wish=me and state().wishes[me..":"..id]
            if wish and not wish.done then wish.done=true send("D",id,"W") refresh() end
        end)
        window.page:SetScript("OnHyperlinkLeave",function() GameTooltip:Hide() end) end
        actions={}
        for i=1,3 do actions[i]=button(window,"",150,402+(i-1)*153,-11,function() end) end
        local close=CreateFrame("Button",nil,header,"UIPanelCloseButton")
        close:SetSize(28,28)
        close:SetPoint("RIGHT",header,"RIGHT",-3,0)
        close:SetScript("OnClick",function() shell:Hide() end)
        header:EnableMouse(true)
        header:RegisterForDrag("LeftButton")
        header:SetScript("OnDragStart",function() shell:StartMoving() end)
        header:SetScript("OnDragStop",function() shell:StopMovingOrSizing() end)
    end
    snapshot()
    send("H","1","?")
    GestionGuildPanel:Show() refresh()
end
SLASH_GESTIONGUILD1="/guildpanel"
SLASH_GESTIONGUILD2="/tisteltiguild"
SlashCmdList.GESTIONGUILD=GestionGuildAbrir
local buckets={O="orders",G="goals",W="wishes",T="trips"}
local lastGearReply=-5
local function receive(p,msg,ch,sender)
    if p~=prefix or ch~="GUILD" or #msg>245 then return end
    local pvp=msg:match("^[UVZI]\t")
    if not available() and not (pvp and realmName("player") and UnitFactionGroup("player")) then return end
    if not state().share then return end
    if not sender:find("-",1,true) then sender=sender.."-"..guildRealm() end
    if artisanKey(sender)==artisanKey(realmName("player")) then return end
    local kind,id,body=msg:match("^([PROGWDTJQASEFHCVXYZKNUBLI])\t([^\t]+)\t(.+)$")
    if not kind then return end
    local db=state()
    db.trips=db.trips or {}
    if kind=="S" and body:match("^%d+,%d+,%d+$") then
        db.stats=db.stats or {} db.stats[artisanKey(sender)]={body=body,t=time()}
    elseif kind=="X" and body=="?" and id:match("^%d+$") and #id<=9 then
        local price,source,n=ui.observedPrice(tonumber(id))
        if price then send("Y",id,math.ceil(price)..","..(source:find("Vendedor",1,true) and "V" or "A")..","..(n or 1)) end
    elseif kind=="Y" and id:match("^%d+$") and #id<=9 then
        local value,source,n=body:match("^(%d+),([VA]),([1-7])$")
        if value and #value<=12 and tonumber(value)>0 then
            db.guildQuotes=db.guildQuotes or {}
            local k=tonumber(id)
            local prior=db.guildQuotes[k]
            if not prior or prior.at<time()-86400 or tonumber(value)<prior.value then
                db.guildQuotes[k]={value=tonumber(value),source=source=="V" and "Vendedor · hermandad" or "Subasta · hermandad",at=time()}
            end
        end
    elseif kind=="L" and ui.validHeraldry(body) then
        if not guildLeader(db,artisanKey(sender)) then updateRoster() end
        if guildLeader(db,artisanKey(sender)) then db.heraldry=body ui.applyCrests() end
    elseif kind=="N" and body:match("^[%d=/,]+$") then
        db.professionRanks=db.professionRanks or {}
        db.professionRanks[artisanKey(sender)]=body
    elseif kind=="B" and id:match("^%d+$") then
        local t=tonumber(id)
        local boss,zone,group,who,class=body:match("^([^\t|%c]+)\t([^\t|%c]+)\t([^\t|%c]+)\t([^\t|%c]+)\t([A-Z]*)$")
        if boss and t and t<=time()+60 and t>=time()-86400 then bossReport(db,t,boss,zone,group,who,class) end
    elseif kind=="K" and #body<=80 and not body:find("[%c|]") then
        db.specs=db.specs or {} db.specs[artisanKey(sender)]=body
    elseif kind=="C" and body:match("^[A-Z]+$") and #body<=20 then
        db.classes=db.classes or {} db.classes[artisanKey(sender)]=body
    elseif kind=="I" then
        local me=artisanKey(realmName("player"))
        id=artisanKey(id)
        if id~=me and (id==artisanKey(sender) or (db.roster or {})[id]) then ui.acceptPvPStats(db,id,body) end
    elseif kind=="U" then
        local me=artisanKey(realmName("player"))
        if id~=me and (id==artisanKey(sender) or (db.roster or {})[id]) then
            if ui.acceptHonor(db,id,body) then ui.applyCrests() end
            local cached=((db.seasons or {})[ui.guildSeason(time())] or {})[id]
            if cached and cached.updated and ui.packHonor(ui.guildSeason(time()),cached)==body then honorReplay[id]=nil end
        end
    elseif kind=="V" or kind=="Z" then
        local who=artisanKey(sender)
        if who~=artisanKey(realmName("player")) and ui.acceptParticipation(db,who,kind,id,body) then ui.applyCrests() end
    elseif kind=="Q" and id:match("^%d+$") and #id<=9 and (not requests[sender] or requests[sender].id~=id or time()-requests[sender].t>=5) then
        requests[sender]={id=id,t=time()} send("A",id,score(id))
    elseif kind=="A" and responses[id] then
        sender=artisanKey(sender)
        if recentLoot[id] and GetTime()-recentLoot[id]<60 and not responses[id][sender] and (body:find("Mejora según Pawn",1,true)==1 or body=="Posible mejora por nivel de objeto") then
            print("TisteltiGuild · "..ui.short(sender)..": "..body.." · "..(select(2,C_Item.GetItemInfo(tonumber(id))) or id))
        end
        responses[id][sender]=body
    elseif kind=="J" then
        local trip=db.trips[body..":"..id]
        if trip then trip.people=trip.people or {} trip.people[sender]=true end
    elseif kind=="H" and body=="?" then
        if GetTime()-lastGearReply>=5 then
            lastGearReply=GetTime()
            C_Timer.After(1,function()
                if state()~=db then return end
                snapshot()
                local me=artisanKey(realmName("player"))
                if db.heraldry and guildLeader(db,me) then send("L","1",db.heraldry) end
                local season=ui.guildSeason(time())
                for who,row in pairs(db.pvpStats or {}) do
                    if who~=me and row.updated and (db.roster or {})[who] then send("I",who,ui.packPvPStats(row)) end
                end
                for who,r in pairs((db.seasons or {})[season] or {}) do
                    if who~=me and r.updated and (db.roster or {})[who] then honorReplay[who]=db end
                end
                for _,wish in pairs(db.wishes) do
                    if wish.who==me then
                        if wish.done then send("D",wish.id,"W") else send("W",wish.id,wish.text) end
                    end
                end
                refresh()
            end)
        end
    elseif kind=="F" then
        local race,sex=body:match("^([%a]+),([23])$")
        if race and #race<=40 then
            db.gearFaces=db.gearFaces or {}
            db.gearFaces[artisanKey(sender)]={race=race,sex=tonumber(sex)}
        end
    elseif kind=="E" and body:match("^[%d,=]+$") then db.gear=db.gear or {} db.gear[artisanKey(sender)]=body=="0" and "" or body
    elseif kind=="P" then
        if body:match("^%d+;[%u]*;[%d,]*;[%d,=]*$") then db.members=db.members or {} db.members[artisanKey(sender)]={body=body,t=time(),primary=id=="main"} end
    elseif kind=="R" then
        local prof,mats=body:match("^([^\t]+)\t(.*)$")
        if prof then sender=artisanKey(sender) db.recipes[sender..":"..id]={who=sender,name=id,prof=prof,mats=mats} if ui.invalidateMaterials then ui.invalidateMaterials() end end
    elseif id:match("^%d+%-%d+$") then
        local bucket=buckets[kind] or (kind=="D" and buckets[body])
        if bucket then
            sender=ownerKey(bucket,sender)
            local key=sender..":"..id
            if kind=="D" then if bucket~="orders" and db[bucket][key] then db[bucket][key].done=true end
            elseif not db[bucket][key] then db[bucket][key]={who=sender,id=id,text=body,expires=kind=="G" and time()+604800 or nil} end
        end
    end
    refresh()
end
events:RegisterEvent("MERCHANT_SHOW")
events:RegisterEvent("AUCTION_HOUSE_CLOSED")
events:RegisterEvent("PLAYER_LOGIN")
for _,e in ipairs({"PVP_MATCH_COMPLETE","UPDATE_BATTLEFIELD_SCORE","PVP_MATCH_ACTIVE"}) do pcall(events.RegisterEvent,events,e) end
events:RegisterEvent("PLAYER_ENTERING_WORLD")
pcall(events.RegisterEvent,events,"PLAYER_PVP_KILLS_CHANGED")
for _,e in ipairs({"HONOR_CURRENCY_UPDATE","PLAYER_PVP_RANK_CHANGED","CRITERIA_UPDATE"}) do pcall(events.RegisterEvent,events,e) end
events:RegisterEvent("GUILD_ROSTER_UPDATE")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_GUILD_UPDATE")
events:RegisterEvent("CHAT_MSG_ADDON")
events:RegisterEvent("GROUP_ROSTER_UPDATE")
events:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
for _,e in ipairs({"PLAYER_SPECIALIZATION_CHANGED","PLAYER_TALENT_UPDATE","PLAYER_ROLES_ASSIGNED"}) do pcall(events.RegisterEvent,events,e) end
events:RegisterEvent("GET_ITEM_INFO_RECEIVED")
events:RegisterEvent("UNIT_PORTRAIT_UPDATE")
events:RegisterEvent("PLAYER_TARGET_CHANGED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("UNIT_MODEL_CHANGED")
events:RegisterEvent("TRADE_SKILL_SHOW")
events:RegisterEvent("TRADE_SKILL_LIST_UPDATE")
for _,event in ipairs({"BANKFRAME_OPENED","BANKFRAME_CLOSED","BAG_UPDATE_DELAYED","PLAYERBANKSLOTS_CHANGED","BANK_TABS_CHANGED","GUILDBANK_UPDATE_TABS","GUILDBANKFRAME_OPENED","GUILDBANKFRAME_CLOSED","GUILDBANKBAGSLOTS_CHANGED","CHAT_MSG_LOOT"}) do pcall(events.RegisterEvent,events,event) end
local pending,windowGuildSync
local function guildShortcut()
    local host=CommunitiesFrame or GuildFrame
    if not host or host.tisteltiGuildLink or InCombatLockdown() then return end
    local link=ui.button(host)
    link:SetSize(112,22)
    link:SetPoint("TOPRIGHT",host,"TOPRIGHT",-48,-4)
    link:SetText("TisteltiGuild")
    link:SetScript("OnClick",function() tab=11 GestionGuildAbrir() end)
    host.tisteltiGuildLink=link
end
events:SetScript("OnEvent",function(_,event,...)
    if event=="ADDON_LOADED" then
        if ...=="Blizzard_Communities" or ...=="Blizzard_GuildUI" then guildShortcut() end
        return
    elseif event=="PVP_MATCH_COMPLETE" or event=="UPDATE_BATTLEFIELD_SCORE" or event=="PVP_MATCH_ACTIVE" then
        if ui.trackBattleground(event) and UnitFactionGroup("player") then
            local who=realmName("player")
            if who then
                local season,row=ui.observeParticipation(state(),artisanKey(who))
                if row then
                    local score=table.concat({season,row.bg or "-",row.remates or "-",row.bgDeaths or "-"},";")
                    if row.lastSentMatch~=score then
                        ui.captureHonor(row)
                        send("U",artisanKey(who),ui.packHonor(season,row))
                        sendOfficial(artisanKey(who))
                        row.lastSentMatch=score
                    end
                end
            end
            if tab==20 or tab==15 or tab==19 then refresh() end
        end
    elseif event=="PLAYER_ENTERING_WORLD" or event=="PLAYER_PVP_KILLS_CHANGED" or event=="HONOR_CURRENCY_UPDATE" or event=="PLAYER_PVP_RANK_CHANGED" or event=="CRITERIA_UPDATE" then
        if event=="PLAYER_ENTERING_WORLD" then ui.applyCrests() ui.resetWorldBaseline() ui.trackBattleground(event) end
        local who=realmName("player")
        if UnitFactionGroup("player") and who then
            local season,row=ui.observeParticipation(state(),artisanKey(who))
            if row then
                ui.captureHonor(row)
                ui.applyCrests()
                send("U",artisanKey(who),ui.packHonor(season,row))
                sendOfficial(artisanKey(who))
            end
        end
        if tab==19 or tab==15 or tab==20 or tab==11 or tab==18 then refresh() end
    elseif event=="PLAYER_LOGIN" then
        guildShortcut()
        local api=Auctionator and Auctionator.API and Auctionator.API.v1
        if api and api.RegisterForDBUpdate then pcall(api.RegisterForDBUpdate,"TisteltiGuild",refreshPrices) end
        if C_ChatInfo then C_ChatInfo.RegisterAddonMessagePrefix("TisteltiOrder") C_ChatInfo.RegisterAddonMessagePrefix(prefix) C_ChatInfo.RegisterAddonMessagePrefix(recipePrefix) C_ChatInfo.RegisterAddonMessagePrefix("TisteltiRec1") C_Timer.NewTicker(.45,recipeTick) end
        local function attach()
            if CharacterFrame and not CharacterFrame.tisteltiSnapshot then
                CharacterFrame:HookScript("OnShow",snapshot)
                CharacterFrame.tisteltiSnapshot=true
            end
        end
        attach()
        if ToggleCharacter and hooksecurefunc then hooksecurefunc("ToggleCharacter",function() attach() end) end
        C_Timer.After(4,partyStory)
        C_Timer.After(4,function()
            local request=C_GuildInfo and C_GuildInfo.GuildRoster or GuildRoster
            if request and IsInGuild() then request() end
            updateRoster() snapshot() send("H","1","?") refresh()
        end)
        C_Timer.NewTicker(120,snapshot)
        C_Timer.NewTicker(.7,function()
            if #queue==0 then
                local who,owner=next(honorReplay)
                if who then
                    honorReplay[who]=nil
                    local season=ui.guildSeason(time())
                    local r=((owner.seasons or {})[season] or {})[who]
                    if owner==state() and (owner.roster or {})[who] and r and r.updated then send("U",who,ui.packHonor(season,r)) end
                end
            end
            if #queue>0 and available() and state().share and IsInGuild() then C_ChatInfo.SendAddonMessage(prefix,table.remove(queue,1),"GUILD") end
        end)
    elseif event=="PLAYER_GUILD_UPDATE" then
        if IsInGuild() and available() and windowGuildSync~=state() then
            windowGuildSync=state() wipe(queue) snapshot() send("H","1","?") refresh()
        end
    elseif event=="GUILD_ROSTER_UPDATE" then updateRoster() ui.applyCrests() refresh()
    elseif event=="GROUP_ROSTER_UPDATE" then partyStory() refresh()
    elseif event=="PLAYER_EQUIPMENT_CHANGED" or event=="PLAYER_TALENT_UPDATE" or event=="PLAYER_ROLES_ASSIGNED" or (event=="PLAYER_SPECIALIZATION_CHANGED" and ...=="player") then snapshot() refresh()
    elseif event=="PLAYER_REGEN_ENABLED" then ui.applyCrests() if pendingSnapshot then snapshot() refresh() end
    elseif event=="UNIT_PORTRAIT_UPDATE" or event=="UNIT_MODEL_CHANGED" or event=="PLAYER_TARGET_CHANGED" then
        if event=="PLAYER_TARGET_CHANGED" then ui.applyCrests() end
        local token=event=="PLAYER_TARGET_CHANGED" and "target" or ...
        if token and UnitIsPlayer(token) then
            ui.captureGearPortrait(state(),artisanKey(realmName(token)),token)
            if token=="player" then snapshot() end
        end
        if tab==4 then refresh() end
    elseif event=="MERCHANT_SHOW" or event=="AUCTION_HOUSE_CLOSED" then
        if event=="MERCHANT_SHOW" then ui.rememberMerchant() end
        C_Timer.After(1,refresh)
    elseif event=="GET_ITEM_INFO_RECEIVED" then
        if tab==4 or tab==11 or tab==12 or tab==14 or tab==2 or tab==9 or tab==13 then
            if not window or window.itemRefresh then return end
            window.itemRefresh=true
            C_Timer.After(.4,function() window.itemRefresh=nil refresh() end)
        end
    elseif event=="BANKFRAME_OPENED" then personalOpen=true queueBankRead()
    elseif event=="BANKFRAME_CLOSED" then personalOpen=false
    elseif event=="BAG_UPDATE_DELAYED" or event=="PLAYERBANKSLOTS_CHANGED" or event=="BANK_TABS_CHANGED" then
        if personalOpen then queueBankRead() end
        if tab==21 then refresh() end
    elseif event=="GUILDBANKFRAME_OPENED" then
        bankOpen=true
        local index=GetCurrentGuildBankTab and GetCurrentGuildBankTab()
        if index and index>0 and QueryGuildBankTab then QueryGuildBankTab(index) end
        queueBankRead()
    elseif event=="GUILDBANKFRAME_CLOSED" then bankOpen=false
    elseif event=="GUILDBANKBAGSLOTS_CHANGED" or event=="GUILDBANK_UPDATE_TABS" then if bankOpen then queueBankRead() end
    elseif event=="CHAT_MSG_LOOT" then captureLoot(...)
    elseif event=="CHAT_MSG_ADDON" then local p,msg,ch,who=... if p=="TisteltiOrder" and ch=="GUILD" then
        local owner,closedID=msg:match("^DONE\t([^\t]+)\t(%d+%-%d+)$")
        if owner then
            local db=state()
            local order=db.orders[artisanKey(owner)..":"..closedID]
            if order and assignedTo(order,db)==artisanKey(who) then order.done=true refresh() end
            return
        end
        local id,target,recipe=msg:match("^(%d+%-%d+)\t([^\t]+)\t([^\t]+)$")
        if id then
            if not who:find("-",1,true) then who=who.."-"..guildRealm() end
            local db=state()
            who=artisanKey(who)
            local key=who..":"..id
            if not db.orders[key] then
                db.orders[key]={id=id,who=who,text=recipe.." → "..ui.short(target),recipe=recipe,target=artisanKey(target)}
                if artisanKey(target)==artisanKey(realmName("player")) then
                    print("|cffffd26aTisteltiGuild|r · "..ui.short(who).." te encarga "..recipe)
                    if UIErrorsFrame then UIErrorsFrame:AddMessage("Nuevo encargo: "..recipe,1,.8,.3) end
                end
                refresh()
            end
        end
        elseif p==recipePrefix or p=="TisteltiRec1" then if receiveRecipe(msg,ch,who) then refresh() end else receive(...) end
    elseif not pending then
        pending=true C_Timer.After(.6,function() pending=false scan() refresh() end)
    end
end)














