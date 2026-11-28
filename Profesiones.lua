local _, ui = ...
local base = {"Alquimia","Desuello","Encantamiento","Herrería","Herboristería","Ingeniería","Minería","Peletería","Costura","Cocina","Pesca","Primeros auxilios"}
local books={["Alquimia"]=2259,["Encantamiento"]=7411,["Herrería"]=2018,["Ingeniería"]=4036,["Minería"]=2656,["Peletería"]=2108,["Costura"]=3908,["Cocina"]=2550,["Primeros auxilios"]=3273}
local skills={
    [171]={"Alquimia",2259}, [333]={"Encantamiento",7411}, [164]={"Herrería",2018},
    [202]={"Ingeniería",4036}, [186]={"Minería",2575}, [165]={"Peletería",2108},
    [197]={"Costura",3908}, [185]={"Cocina",2550}, [129]={"Primeros auxilios",3273},
    [393]={"Desuello",8613}, [182]={"Herboristería",2366}, [356]={"Pesca",7620},
}
local skillIDs={Desollar=393,Costura=197,["Botánica"]=182}
for id,skill in pairs(skills) do skillIDs[skill[1]]=id end
skillIDs["Sastrería"]=197

local art={[171]="Trade_Alchemy",[333]="Trade_Engraving",[164]="Trade_BlackSmithing",[202]="Trade_Engineering",
    [186]="Trade_Mining",[165]="Trade_LeatherWorking",[197]="Trade_Tailoring",[185]="INV_Misc_Food_15",
    [129]="Spell_Holy_SealOfSacrifice",[393]="INV_Misc_Pelt_Wolf_01",[182]="Trade_Herbalism",[356]="Trade_Fishing"}
function ui.professionIcon(name)
    local path=art[name] or art[skillIDs[name]]
    if path then return "Interface\\Icons\\"..path end
end
local function professionName(r)
    local skill=skills[tonumber(r.professionID)] or skills[skillIDs[r.prof]]
    return skill and skill[1] or r.prof
end
local function recipeIcon(r,id)
    local output=r.outputID or (ui.recipeOutputs or {})[id]
    local image=output and C_Item.GetItemIconByID(output)
    if image and image~=134400 then return image end
    local lookup=C_Item.GetItemInfoInstant or GetItemInfoInstant
    if lookup then
        local _,_,_,_,texture=lookup(output or r.name)
        if texture and texture~=134400 then return texture end
    end
    return ui.professionIcon(professionName(r))
end

function ui.readProfessionRanks()
    if not GetProfessions or not GetProfessionInfo then return end
    local entries={}
    for _,index in pairs({GetProfessions()}) do
        local name,_,rank,cap,_,_,id=GetProfessionInfo(index)
        id=skills[tonumber(id)] and tonumber(id) or skillIDs[name]
        if skills[id] and rank and rank>0 then
            entries[#entries+1]=id.."="..rank.."/"..(cap or 0)
        end
    end
    table.sort(entries)
    if #entries>0 then return table.concat(entries,",") end
end

function ui.profileProfessions(db,who)
    local list={}
    local ranks=(db.professionRanks or {})[who]
    if ranks then
        for id,rank,cap in ranks:gmatch("(%d+)=(%d+)/(%d+)") do
            local skill=skills[tonumber(id)]
            if skill then list[#list+1]=skill[1].." "..rank..(tonumber(cap)>0 and "/"..cap or "") end
        end
    else
        local known={}
        for _,r in pairs(db.recipes or {}) do
            if r.who==who and r.learned~=false and ui.hasProfession(r) then
                local skill=skills[tonumber(r.professionID) or skillIDs[r.prof]]
                local name=skill and skill[1] or r.prof
                local old=known[name]
                local rank=tonumber(r.rank) or 0
                if not old or (rank>0 and (old.rank==0 or (r.seen or 0)>=old.seen)) then
                    known[name]={rank=rank,seen=r.seen or 0}
                end
            end
        end
        for name,r in pairs(known) do list[#list+1]=name..(r.rank>0 and " "..r.rank or "") end
    end
    table.sort(list)
    return table.concat(list,", ")
end
local panel, selected, chosen, profession, query
local recipeState="learned"

local function icon(id) return "|T"..(id or 134400)..":18:18|t " end
local function sorted(set)
    local list={}
    for k in pairs(set) do list[#list+1]=k end
    table.sort(list)
    return list
end

local function list(parent,x,width,top)
    top=top or -29
    ui.guildSurface(parent,x-3,top+4,width+6,328,.58)
    local sc=CreateFrame("ScrollFrame",nil,parent,"UIPanelScrollFrameTemplate")
    sc:SetPoint("TOPLEFT",x,top)
    sc:SetSize(width,320)
    local child=CreateFrame("Frame",nil,sc)
    child:SetSize(width,1)
    sc:SetScrollChild(child)
    return {child=child,scroll=sc,width=width,buttons={}}
end
local function entry(column,i,text,enabled,checked,click)
    local b=column.buttons[i]
    if not b then
        b=ui.button(column.child)
        column.buttons[i]=b
        b:SetSize(column.width,24)
        b:SetPoint("TOPLEFT",0,-(i-1)*26)
    end
    b:SetText(text)
    b:SetEnabled(enabled)
    b:SetDisabledFontObject(GameFontDisableSmall)
    b:SetAlpha(enabled and 1 or .52)
    b:SetBackdropBorderColor(checked and 1 or .43,checked and .82 or .39,checked and .28 or .3,1)
    b:SetScript("OnClick",click)
    b:Show()
end
local function finish(column,n)
    for i=n+1,#column.buttons do column.buttons[i]:Hide() end
    column.child:SetHeight(math.max(1,n*26))
end
function ui.hideCraft()
    if panel then panel:Hide() end
end
function ui.craft(parent,db,selfName,search,refresh,order,calculator)
    local catalog={}
    for key,r in pairs(db.recipes) do if ui.hasProfession(r) then catalog[key]=r end end
    db={recipes=catalog,members=db.members}
    if not panel then
        panel=CreateFrame("Frame",nil,parent)
        panel:SetPoint("TOPLEFT",14,-106)
        panel:SetSize(906,385)
        panel.person=CreateFrame("Frame",nil,panel,"UIDropDownMenuTemplate")
        panel.person:SetPoint("TOPLEFT",-16,8)
        UIDropDownMenu_SetWidth(panel.person,190)
        panel.book=ui.button(panel)
        panel.book:SetSize(145,22)
        panel.book:SetPoint("TOPLEFT",0,-363)
        panel.book:SetText("Abrir mi libro de oficio")
        panel.prof=list(panel,0,145)
        panel.rec=list(panel,178,295,-58)
        panel.detail=list(panel,510,350)
        panel.maker=CreateFrame("Frame",nil,panel,"UIDropDownMenuTemplate")
        panel.maker:SetPoint("TOPLEFT",494,8)
        UIDropDownMenu_SetWidth(panel.maker,320)
        panel.learned=CreateFrame("CheckButton",nil,panel,"UIRadioButtonTemplate")
        panel.learned:SetPoint("TOPLEFT",178,-3)
        panel.learned.text=panel.learned:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        panel.learned.text:SetPoint("LEFT",panel.learned,"RIGHT",2,0)
        panel.learned.text:SetText("Aprendidas")
        panel.unlearned=CreateFrame("CheckButton",nil,panel,"UIRadioButtonTemplate")
        panel.unlearned:SetPoint("TOPLEFT",310,-3)
        panel.unlearned.text=panel.unlearned:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        panel.unlearned.text:SetPoint("LEFT",panel.unlearned,"RIGHT",2,0)
        panel.unlearned.text:SetText("Por aprender")
        panel.learned:SetScript("OnClick",function() recipeState="learned" refresh() end)
        panel.unlearned:SetScript("OnClick",function() recipeState="unlearned" refresh() end)
        panel.add=ui.button(panel)
        panel.add:SetSize(350,26)
        panel.add:SetPoint("TOPLEFT",510,-360)
        panel.add:SetText("Añadir al carrito")
        panel.text=panel.detail.child:CreateFontString(nil,"OVERLAY","GameFontHighlight")
        panel.text:SetPoint("TOPLEFT",2,-3)
        panel.text:SetWidth(345)
        panel.text:SetJustifyH("LEFT")
    end
    panel:Show()
    local people,all,known,items={},{},{},{}
    people[selfName]=true
    for _,p in ipairs(base) do all[p]=true end
    for _,r in pairs(db.recipes) do
        local name=professionName(r)
        if name then people[r.who]=true all[name]=true end
    end
    for who in pairs(db.members or {}) do people[who]=true end
    if selected and not people[selected] then selected=nil end
    local chars=sorted(people)
    UIDropDownMenu_Initialize(panel.person,function(self,level)
        local info=UIDropDownMenu_CreateInfo()
        info.text="Toda la hermandad" info.value="" info.checked=not selected
        info.func=function() selected=nil; profession,chosen=nil,nil; refresh() end
        UIDropDownMenu_AddButton(info,level)
        for _,char in ipairs(chars) do
            local name=char
            info=UIDropDownMenu_CreateInfo()
            info.text=ui.short(name) info.value=name info.checked=selected==name
            info.func=function() selected=name; profession,chosen=nil,nil; refresh() end
            UIDropDownMenu_AddButton(info,level)
        end
    end)
    UIDropDownMenu_SetText(panel.person,selected and ui.short(selected) or "Toda la hermandad")
    for _,r in pairs(db.recipes) do
        local name=professionName(r)
        if name and (not selected or r.who==selected) then known[name]=true end
    end
    local isKnown=IsSpellKnown or IsPlayerSpell
    if isKnown and (not selected or selected==selfName) then
        for p,id in pairs(books) do if isKnown(id) then known[p]=true end end
    end
    local profs=sorted(all)
    if not profession or not known[profession] then profession=sorted(known)[1] end
    local spell=books[profession]
    local cast=CastSpellByID or (C_Spell and C_Spell.CastSpell)
    panel.book:SetShown(spell~=nil and isKnown and isKnown(spell) and cast~=nil or false)
    panel.book:SetScript("OnClick",function() if spell and cast and not InCombatLockdown() then cast(spell) end end)
    for i,p in ipairs(profs) do
        local name=p
        entry(panel.prof,i,icon(ui.professionIcon(p))..p,known[p] or false,p==profession,function()
            profession,chosen=name,nil
            panel.rec.scroll:SetVerticalScroll(0)
            refresh()
        end)
    end
    finish(panel.prof,#profs)
    for key,r in pairs(db.recipes) do
        if profession and professionName(r)==profession and (not selected or r.who==selected) then
            local item=items[r.name] or {who={},mats=""}
            local id=tonumber(key:match(":(%d+)$"))
            if not item.icon or id then item.icon=recipeIcon(r,id) end
            items[r.name]=item
            if r.learned~=false then item.who[r.who]=true end
            item.id=item.id or id
            item.order=math.min(item.order or math.huge,r.bookOrder or math.huge)
            item.skill=item.skill or r.requiredSkill or (ui.recipeSkills and ui.recipeSkills[id])
            if not item.record or #r.mats>#item.mats or (#r.mats==#item.mats and r.reagents and not item.record.reagents) then
                item.mats,item.record=r.mats,r
            end
        end
    end
    local visible={}
    panel.learned:SetChecked(recipeState=="learned")
    panel.unlearned:SetChecked(recipeState=="unlearned")
    for name,item in pairs(items) do
        local haystack=name.." "..item.mats.." "..table.concat(sorted(item.who)," ")
        local learned=next(item.who)~=nil
        if learned==(recipeState=="learned") and haystack:lower():find(search,1,true) then visible[name]=true end
    end
    local recipes=sorted(visible)
    table.sort(recipes,function(a,b)
        local x,y=items[a],items[b]
        local ax,by=x.skill or -1,y.skill or -1
        if ax~=by then return ax>by end
        if x.order~=y.order then return x.order<y.order end
        return a<b
    end)
    if not chosen or not visible[chosen] then chosen=recipes[1] end
    if query~=search then panel.rec.scroll:SetVerticalScroll(0) query=search end
    for i,n in ipairs(recipes) do
        local name=n
        entry(panel.rec,i,icon(items[n].icon or ui.professionIcon(profession))..(items[n].skill and ("["..items[n].skill.."] ") or "")..n,true,n==chosen,function() chosen=name refresh() end)
    end
    finish(panel.rec,#recipes)
    local item=items[chosen]
    local costs=item and ui.quoteRecipe(item.record,item.id) or {}
    ui.hideCostEditor()
    panel.text:SetShown(not calculator)
    for _,control in ipairs({panel.maker,panel.add}) do control:SetShown(not calculator and item~=nil) end
    if calculator then
        finish(panel.detail,0)
        ui.showCostEditor(panel.detail,(profession or "").."/"..(chosen or ""),costs)
        return
    end
    local total,_,_,partial=ui.recipeTotals(costs,1,{})
    local makers=item and sorted(item.who) or {}
    local index=1
    for i,who in ipairs(makers) do if who==panel.artisan then index=i break end end
    panel.artisan=makers[index]
    local target=panel.artisan
    UIDropDownMenu_Initialize(panel.maker,function(self,level)
        for _,maker in ipairs(makers) do
            local name=maker
            local info=UIDropDownMenu_CreateInfo()
            info.text=ui.short(name) info.value=name info.checked=panel.artisan==name
            info.func=function() panel.artisan=name refresh() end
            UIDropDownMenu_AddButton(info,level)
        end
    end)
    UIDropDownMenu_SetText(panel.maker,target and ("Artesano · "..ui.short(target)) or "Sin artesano registrado")
    if #makers>1 then
        if UIDropDownMenu_EnableDropDown then UIDropDownMenu_EnableDropDown(panel.maker) end
    elseif UIDropDownMenu_DisableDropDown then UIDropDownMenu_DisableDropDown(panel.maker) end
    panel.add:SetEnabled(target~=nil)
    panel.add:SetScript("OnClick",function() if target then order(chosen,target,item.record,item.id) end end)
    local lines={}
    for _,m in ipairs(costs) do
        local amount=m.price and not m.unknownQty and ui.materialMoney(m.price*m.qty)
        lines[#lines+1]=(m.unknownQty and "?" or m.qty).." × "..m.name.."\n  "..(m.price and
            (ui.materialMoney(m.price).."/u · "..m.source..(amount and " · "..amount or "")) or (m.help or "Precio pendiente"))
    end
    local detail=item and (icon(item.icon or ui.professionIcon(profession)).."|cffffd26a"..chosen.."|r\n\n"..table.concat(lines,"\n\n")..
        "\n\nTotal · 1 fabricación   "..(partial and "Pendiente de cotizar" or ui.materialMoney(total))) or "Sin recetas registradas."
    if panel.text:GetText()~=detail then
        panel.text:SetText(detail)
        panel.detail.scroll:SetVerticalScroll(0)
    end
    local top=panel.text:GetStringHeight()+10
    finish(panel.detail,0)
    panel.detail.child:SetHeight(top)
end
