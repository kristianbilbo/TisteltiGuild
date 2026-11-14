local _, ui = ...
-- Interfaz de hermandad para Forever 16001.
local events = CreateFrame("Frame")
local window, listing, input, hint, title, actions
local tab, offset, rows = 10, 0, {}
local prefix = "DiarioGuild2"
local names = {"Grupo", "Profesiones", "Encargos", "Equipo", "Aventuras", "Retos", "Banco", "Materiales", "Calculadora de materiales", "Inicio", "Perfil", "Objetivos de equipo", "Carrito", "Buscar botín", "PvP", "Calculadora PvP", "Ajustes", "Mi perfil", "Bajas en Azeroth", "Mi JcJ"}
-- Forever guarda el apellido en UnitFullName, pero el canal lo separa con un guion.
local function artisanKey(who)
    if not who then return end
    local realm=GetNormalizedRealmName()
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
    realm=(realm and realm~="") and realm or GetNormalizedRealmName()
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
    local currentRealm=GetNormalizedRealmName()
    local faction=UnitFactionGroup("player")
    if not currentRealm or currentRealm=="" or not faction or not realmName("player") then
        -- Durante cargas/traslados el reino puede ser nil. No crear perfiles
        -- persistentes con identidad incompleta ni migrar las claves guardadas.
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
    local realm=GetNormalizedRealmName()
    return not InCombatLockdown() and type(realm)=="string" and realm~=""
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
    if not who:find("-",1,true) then who=who.."-"..GetNormalizedRealmName() end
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
    if not state().share or not IsInGuild() or not C_ChatInfo or #queue>=120 then return end
    local msg=kind.."\t"..id.."\t"..body
    if #msg<=245 then queue[#queue+1]=msg end
end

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
        local name,rank,_,level,label,_,_,_,online,_,class=GetGuildRosterInfo(i)
        if name and not (issecretvalue and issecretvalue(name)) then
            local who=artisanKey(name)
            roster[who]={rank=rank,level=level,label=label,online=online}
            if class then db.classes[who]=class end
        end
    end
    if next(roster) then db.roster=roster end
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
    local body=table.concat({UnitLevel("player"),UnitGroupRolesAssigned("player") or "NONE",table.concat(qs,","),table.concat(gear,",")},";")
    db.members=db.members or {}
    db.members[artisanKey(realmName("player"))]={body=body,t=time()}
    db.gear=db.gear or {}
    local equipment=table.concat(ids,",")
    db.gear[artisanKey(realmName("player"))]=equipment
    send("E","1",equipment~="" and equipment or "0")
    send("P","1",body)
    local _,class=UnitClass("player")
    db.classes=db.classes or {}
    if class then db.classes[who]=class send("C","1",class) end
    local getIndex=GetSpecialization or (C_SpecializationInfo and C_SpecializationInfo.GetSpecialization)
    local getInfo=GetSpecializationInfo or (C_SpecializationInfo and C_SpecializationInfo.GetSpecializationInfo)
    local index=getIndex and getIndex()
    if index and getInfo then
        local _,spec=getInfo(index)
        if type(spec)=="string" and #spec>0 and #spec<=80 then
            db.specs=db.specs or {} db.specs[who]=spec send("K","1",spec)
        end
    end
    local season,row=ui.observeParticipation(db,who)
    if row then
        send("V",tostring(season),table.concat({row.hk,row.bg,row.duels},","))
        if row.world then send("Z",tostring(season),tostring(row.world)) end
    end
    local h=(TisteltiJourneyDB and TisteltiJourneyDB.history) or {}
    local kills=0
    for _,r in ipairs(h) do for _ in pairs(r.bosses or {}) do kills=kills+1 end end
    local stats=table.concat({#h,kills,#(db.epics or {})},",")
    db.stats=db.stats or {}
    db.stats[who]={body=stats,t=time()}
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
    window.page:SetHeight(math.max(1,listing:GetStringHeight()+16))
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
    {7,{{7,"Inventario"}}},
    {15,{{20,"Mi JcJ"},{15,"Hermandad · BG"},{19,"Hermandad · Mundo"}}},
    {17,{{17,"Apariencia"}}},
    {18,{{18,"Mi personaje"}}},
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
    for _,h in ipairs((TisteltiJourneyDB or {}).history or {}) do
        if h.name then add(h.start,"Expedición de "..ui.short(realmName("player")).." · "..h.name) end
    end
    table.sort(news,function(a,b) if a.t==b.t then return a.text<b.text end return a.t>b.t end)
    for i=1,math.min(30,#news) do line("|cff582a0d"..date("%d/%m %H:%M",news[i].t).."|r   "..news[i].text) end
    if #news==0 then line("Aún no hay actividad registrada. Aquí aparecerán encargos, objetivos y expediciones.") end
end
refresh=function()
    if not window or not window:IsVisible() or not available() then return end
    local db=state()
    if ui.hideSeasonBoard then ui.hideSeasonBoard() end
    ui.hideCraft() ui.hideBank() ui.hideGear()
    if ui.hideMaterials then ui.hideMaterials() end
    local paper=tab==10 or tab==18
    window.paper:SetShown(paper)
    if paper then
        listing:SetTextColor(.12,.065,.025)
        listing:SetShadowOffset(0,0)
    else
        listing:SetTextColor(.95,.94,.90)
        listing:SetShadowOffset(1,-1)
    end
    local section=sectionFor(tab)

    for ix,marker in pairs(window.navMarkers) do
        marker:SetShown(ix==section[1])
        ui.guildNavStyle(window.nav[ix],1,ix==section[1])
    end
    for i,b in ipairs(window.subtabs) do
        local spec=section[2][i]
        b:SetShown(spec~=nil)
        if spec then
            local view=spec[1]
            b:SetText(spec[2])
            ui.guildNavStyle(b,1,view==tab)
            b:SetScript("OnClick",function() go(view) end)
        end
    end
    input:SetShown(tab==14 or tab==16)
    if window.orderFilter then window.orderFilter:Hide() end
    for _,row in ipairs(window.orderRows or {}) do row:Hide() end
    listing:Show()
    window.scroll:SetShown(tab~=2 and tab~=7 and tab~=9)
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
    local scene=tab==10 and "Puerto" or ((tab==9 or tab==11 or tab==12) and "Cubierta" or "Ciudad")

    local me=artisanKey(realmName("player"))
    local contrast=db.contrast or 2
    if window.scene~=scene or window.contrast~=contrast then
        window.paintScene(scene,({.34,.53,.72})[contrast])
        window.scene,window.contrast=scene,contrast
    end
    window.rail:SetBackdropColor(.023,.046,.075,({.38,.55,.72})[contrast])
    window.gridShade:SetAlpha(({.45,.75,1})[contrast])
    local _,class=UnitClass("player")
    local tint=RAID_CLASS_COLORS and RAID_CLASS_COLORS[class] or {r=1,g=.82,b=.45}
    local palettes={{tint.r,tint.g,tint.b},{1,.82,.45},{.65,.85,1},{.92,.78,1}}
    local paletteNames={"Clase","Dorado","Azul","Lila"}
    local profileStyle=(db.profileStyles or {})[me] or 1
    local c=palettes[profileStyle] or palettes[1]
    window.identity:SetBackdropBorderColor(c[1],c[2],c[3],.9)
    window.identityText:SetTextColor(c[1],c[2],c[3])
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
    if tab==10 then
        title:SetText((GetGuildInfo("player")) or "TisteltiGuild")
        hint:SetText("Actividad reciente de la hermandad")
        drawNews(db)
    elseif tab==11 or tab==18 then
        hint:SetText("Perfiles registrados por personaje · "..(db.share and IsInGuild() and "Sincronización de hermandad activa" or "Modo local"))
        local people,seen={},{}
        for _,group in ipairs({db.roster or {},db.members or {}}) do
            for who in pairs(group) do if who~=me and not seen[who] then people[#people+1]=who seen[who]=true end end
        end
        table.sort(people)
        local who=tab==18 and me or window.profileWho
        if tab==11 and not seen[who] then who=people[1] end
        local guild=(db.roster or {})[who]
        if guild then line(ui.short(who).." · "..(guild.label or "Clase desconocida").." · Nivel "..(guild.level or "?").." · "..(guild.rank or "").." · "..(guild.online and "Conectado" or "Desconectado")) end
        local spec=(db.specs or {})[who]
        if spec then line("Especialización · "..spec) end
        local profile=(db.members or {})[who]
        if profile then
            local level,role=profile.body:match("^(%d+);([^;]*);")
            local roles={TANK="Tanque",HEALER="Sanador",DAMAGER="Daño"}
            line("|cff582a0d"..ui.short(who).."|r · Nivel "..(level or "?").." · "..(roles[role] or "Sin rol asignado"))
            local stats=(db.stats or {})[who]
            if stats then
                local visits,bosses=stats.body:match("^(%d+),(%d+),")
                line("Expediciones registradas · "..visits.."     Jefes registrados · "..bosses)
                if tonumber(bosses)>0 then line("|cff582a0dHito de Tistelti|r · Primer jefe registrado") end
            end
            local profs={}
            for _,r in pairs(db.recipes) do if r.who==who and r.learned~=false and ui.hasProfession(r) then profs[r.prof]=true end end
            local list={}
            for prof in pairs(profs) do list[#list+1]=prof end
            table.sort(list)
            if #list>0 then line("Oficios · "..table.concat(list,", ")) end
            line("Último registro · "..date("%d/%m %H:%M",profile.t))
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
        if tab==11 and who then action(1,"Ver objetivos",function() window.gearWho=who go(12) end) action(3,"Ver equipo",function() window.gearWho=who go(4) end) end
        if tab==11 and #people>1 then action(2,"Siguiente personaje",function()
            for i,n in ipairs(people) do if n==who then window.profileWho=people[i%#people+1] break end end
            refresh()
        end) end
    elseif tab==17 then
        hint:SetText("Contraste del paisaje y de los paneles")
        local modes={"Suave","Medio","Alto"}
        line("Contraste actual · "..modes[contrast])
        for i,label in ipairs(modes) do local v=i action(i,label,function() db.contrast=v refresh() end) end
    elseif tab==20 then
        hint:SetText("Tu historial personal · Los marcadores se guardan al terminar un campo de batalla.")
        local current=ui.guildSeason(time())
        local season=math.min(window.pvpSeason or current,current)
        ui.personalPvP(line,season)
        if season>0 then action(1,"Anterior",function() window.pvpSeason=season-1 refresh() end) end
        if season<current then action(2,"Siguiente",function() window.pvpSeason=season+1 refresh() end) end
    elseif tab==15 or tab==19 then
        local current=ui.guildSeason(time())
        local season=math.min(window.pvpSeason or current,current)
        hint:SetText("Participación de hermandad en Azeroth · Temporadas de 30 días")
        line("Temporada "..season.." · "..ui.seasonDates(season))
        line("Cuenta desde la primera lectura de cada personaje. Los campos y duelos requieren estadísticas disponibles.")
        local board={}
        for who,r in pairs((db.seasons or {})[season] or {}) do
            local n=r.world
            if tab==15 then n=r.bg end
            if n~=nil then board[#board+1]={who=who,r=r,n=n} end
        end
        table.sort(board,function(a,b) if a.n==b.n then return a.who<b.who end return a.n>b.n end)
        listing:Hide()
        ui.seasonBoard(window.page,board,season,ui.seasonDates(season),tab==19)
        if season>0 then action(1,"Anterior",function() window.pvpSeason=season-1 refresh() end) end
        if season<current then action(2,"Siguiente",function() window.pvpSeason=season+1 refresh() end) end
        return
    elseif tab==14 then
        hint:SetText("Estimación por casilla, nivel de objeto y atributos del personaje. Elige una pieza para marcarla para ti.")
        if value()=="" then
            local target=window.gearWho or me
            line("|cffffd588Mejoras estimadas para "..ui.short(target).."|r")
            local options,reason=ui.suggestLoot(db,target,me)
            for i=1,math.min(10,#options) do
                local hit=options[i]
                line("|Htisteltiloot:"..hit.id.."|h["..hit.name.."]|h · "..hit.source..(hit.guide and " · candidato por clase y nivel" or (" · +%.1f en la valoración"):format(hit.rank)))
            end
            if #options==0 then line(reason or "Sin mejoras confirmadas para el equipo registrado. Puedes buscar otra pieza por nombre o jefe.") end
        elseif window.lootQuery and window.lootQuery==value() then
            line("|cffffd588Botín encontrado|r")
            for _,hit in ipairs(window.lootHits) do
                line("|Htisteltiloot:"..hit.id.."|h["..hit.name.."]|h · "..hit.source)
            end
            if #window.lootHits==0 then line("Sin coincidencias. También puedes guardar el nombre o ID de la pieza.") end
        end
        action(1,db.share and IsInGuild() and "Compartir objetivo" or "Guardar objetivo local",function()
            local id=value():match("item:(%d+)")
            if id then input:SetText(id) end
            record("wishes","W")
        end)
    elseif tab==12 then
        hint:SetText("Piezas buscadas por personaje. Pulsa un objetivo tuyo para marcarlo conseguido.")
        line("|cffffd588Objetivos de la hermandad|r")
        local goals={}
        local sources=ui.gearSources(db)
        for _,w in pairs(db.wishes) do
            if not w.done and (not window.gearWho or window.gearWho==w.who) then
                local item=w.text:match("item:(%d+)") or w.text:match("^(%d+)$")
                item=tonumber(item) or (C_Item.GetItemInfoInstant and C_Item.GetItemInfoInstant(w.text))
                local name=item and C_Item.GetItemInfo(item)
                local caption=ui.short(w.who).." · "..(name or w.text)
                if w.who==me then caption="|Htisteltiwish:"..w.id.."|h["..caption:gsub("|","").."]|h" end
                if item then caption=caption.."\n"..ui.wishHelp(item,sources) end
                goals[#goals+1]=caption
            end
        end
        table.sort(goals)
        for _,g in ipairs(goals) do line(g) end
        if #goals==0 then line("Aún no se han marcado piezas para esta selección.") end
        local target=window.gearWho or me
        line("|cffffd588Objetivos sugeridos · "..ui.short(target).."|r")
        local options,reason=ui.suggestLoot(db,target,me)
        local marked={}
        for _,w in pairs(db.wishes) do if not w.done and w.who==target then marked[tonumber(w.text) or w.text]=true end end
        local shown=0
        for _,hit in ipairs(options) do
            if not marked[hit.id] then
                local mark=target==me and ("   |Htgmark:"..hit.id.."|h[Marcar en busca]|h") or ""
                line("|Hitem:"..hit.id.."|h["..hit.name.."]|h · "..hit.source..mark)
                shown=shown+1
                if shown==6 then break end
            end
        end
        if shown==0 and #options==0 then line(reason or "Sin candidatos para el nivel registrado.") end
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
            line("|cff582a0d"..r.recipe.."|r · "..ui.short(r.target).." · "..(partial and "Pendiente de cotizar" or ui.materialMoney(total))..
                "\n"..(#breakdown>0 and table.concat(breakdown,", ") or "Sin componentes registrados")..
                "\n|Htgcart:send:"..i.."|h[Enviar encargo]|h    |Htgcart:remove:"..i.."|h[Quitar]|h")
        end
        if #cart>0 then table.insert(rows,1,"Coste del carrito · "..(incomplete and "Pendiente de cotizar" or ui.materialMoney(sum)))
        else line("Tu carrito está vacío. En Recetas, elige qué fabricar y pulsa el nombre del artesano.") end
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
    elseif tab==7 then
        hint:SetText("Contenido de la última visita. Abre el banco para actualizar sus casillas.")
        local shared={}
        for _,tabs in pairs(db.bank or {}) do
            for id,page in pairs(tabs) do
                if not shared[id] or (page.t or 0)>(shared[id].t or 0) then shared[id]=page end
            end
        end
        ui.bank(window,(db.personalBank or {})[me],shared,refresh)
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
        local brand=header:CreateFontString(nil,"OVERLAY","GameFontNormal")
        brand:SetPoint("LEFT",12,0)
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
        window.paper:SetAlpha(.76)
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
            local op,index=link:match("^tgcart:(%a+):(%d+)$")
            if op and tab==13 then
                local db=state()
                local who=artisanKey(realmName("player"))
                local cart=cartFor(db,who)
                index=tonumber(index)
                local r=cart[index]
                if not r then return end
                if op=="send" then
                    if not IsInGuild() then hint:SetText("Necesitas una hermandad para enviar el encargo.") return end
                    db.seq=(db.seq or 0)+1
                    local id=time().."-"..db.seq
                    local msg=id.."\t"..r.target.."\t"..r.recipe
                    if #msg>245 then hint:SetText("El nombre del encargo supera el límite de envío.") return end
                    C_ChatInfo.SendAddonMessage("TisteltiOrder",msg,"GUILD")
                    db.orders[who..":"..id]={who=who,id=id,text=r.recipe.." → "..ui.short(r.target),recipe=r.recipe,target=r.target}
                elseif op~="remove" then return end
                table.remove(cart,index)
                refresh()
                return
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
    if p~=prefix or ch~="GUILD" or not available() or not state().share or #msg>245 then return end
    if not sender:find("-",1,true) then sender=sender.."-"..GetNormalizedRealmName() end
    if artisanKey(sender)==artisanKey(realmName("player")) then return end
    local kind,id,body=msg:match("^([PROGWDTJQASEFHCVXYZK])\t([^\t]+)\t(.+)$")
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
    elseif kind=="K" and #body<=80 and not body:find("[%c|]") then
        db.specs=db.specs or {} db.specs[artisanKey(sender)]=body
    elseif kind=="C" and body:match("^[A-Z]+$") and #body<=20 then
        db.classes=db.classes or {} db.classes[artisanKey(sender)]=body
    elseif kind=="V" and tonumber(id)==ui.guildSeason(time()) then
        local h,b,d=body:match("^(%d+),(%d+),(%d+)$")
        if h and #body<28 then
            local season=tonumber(id)
            db.seasons=db.seasons or {} db.seasons[season]=db.seasons[season] or {}
            local row=db.seasons[season][artisanKey(sender)] or {}
            row.hk,row.bg,row.duels=tonumber(h),tonumber(b),tonumber(d)
            db.seasons[season][artisanKey(sender)]=row
        end
    elseif kind=="Z" and tonumber(id)==ui.guildSeason(time()) and body:match("^%d+$") and #body<=9 then
        local season,who=tonumber(id),artisanKey(sender)
        db.seasons=db.seasons or {} db.seasons[season]=db.seasons[season] or {}
        local row=db.seasons[season][who] or {}
        row.world=tonumber(body)
        db.seasons[season][who]=row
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
        if body:match("^%d+;[%u]*;[%d,]*;[%d,=]*$") then db.members=db.members or {} db.members[artisanKey(sender)]={body=body,t=time()} end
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
events:RegisterEvent("GUILD_ROSTER_UPDATE")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_GUILD_UPDATE")
events:RegisterEvent("CHAT_MSG_ADDON")
events:RegisterEvent("GROUP_ROSTER_UPDATE")
events:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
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
        if ui.trackBattleground(event) and tab==20 then refresh() end
    elseif event=="PLAYER_ENTERING_WORLD" or event=="PLAYER_PVP_KILLS_CHANGED" then
        if event=="PLAYER_ENTERING_WORLD" then ui.resetWorldBaseline() ui.trackBattleground(event) end
        if available() and realmName("player") then ui.observeParticipation(state(),artisanKey(realmName("player"))) end
        if tab==19 then refresh() end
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
        C_Timer.After(4,function() snapshot() send("H","1","?") refresh() end)
        C_Timer.NewTicker(120,snapshot)
        C_Timer.NewTicker(.7,function()
            if #queue>0 and available() and state().share and IsInGuild() then C_ChatInfo.SendAddonMessage(prefix,table.remove(queue,1),"GUILD") end
        end)
    elseif event=="PLAYER_GUILD_UPDATE" then
        if IsInGuild() and available() and windowGuildSync~=state() then
            windowGuildSync=state() wipe(queue) snapshot() send("H","1","?") refresh()
        end
    elseif event=="GUILD_ROSTER_UPDATE" then updateRoster() refresh()
    elseif event=="GROUP_ROSTER_UPDATE" then partyStory() refresh()
    elseif event=="PLAYER_EQUIPMENT_CHANGED" then snapshot() refresh()
    elseif event=="PLAYER_REGEN_ENABLED" then if pendingSnapshot then snapshot() refresh() end
    elseif event=="UNIT_PORTRAIT_UPDATE" or event=="UNIT_MODEL_CHANGED" or event=="PLAYER_TARGET_CHANGED" then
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
        if tab==4 or tab==12 or tab==14 or tab==2 or tab==9 or tab==13 then
            if not window or window.itemRefresh then return end
            window.itemRefresh=true
            C_Timer.After(.4,function() window.itemRefresh=nil refresh() end)
        end
    elseif event=="BANKFRAME_OPENED" then personalOpen=true queueBankRead()
    elseif event=="BANKFRAME_CLOSED" then personalOpen=false
    elseif event=="BAG_UPDATE_DELAYED" or event=="PLAYERBANKSLOTS_CHANGED" or event=="BANK_TABS_CHANGED" then
        if personalOpen then queueBankRead() end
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
            if not who:find("-",1,true) then who=who.."-"..GetNormalizedRealmName() end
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














