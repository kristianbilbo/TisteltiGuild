local _, ui = ...

local function read(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, value = pcall(fn, ...)
    if ok and not (issecretvalue and issecretvalue(value)) then return value end
end

local function observed(id)
    local api = Auctionator and Auctionator.API and Auctionator.API.v1
    if not api or not id then return nil, "Sin precio" end
    local vendor = read(api.GetVendorPriceByItemID, "TisteltiGuild", id)
    local db = Auctionator.Database
    local history = db and read(db.GetPriceHistory, db, tostring(id))
    local lows = {}
    for _, day in ipairs(history or {}) do
        if type(day.minSeen)=="number" and day.minSeen>0 then
            lows[#lows+1]=day.minSeen
            if #lows==7 then break end
        end
    end
    table.sort(lows)
    local count=math.ceil(#lows/2)
    local market,source
    if count>0 then
        local sum=0
        for i=1,count do sum=sum+lows[i] end
        market=math.max(1,math.floor(sum/count))
        source="Subasta · media baja ("..count.."/"..#lows.." días)"
    end
    local last=read(api.GetAuctionPriceByItemID,"TisteltiGuild",id)
    if type(last)=="number" and last>0 and (not market or last<market) then
        market,source,count=last,"Última subasta",1
    end
    if type(vendor)=="number" and vendor>0 and (not market or vendor<=market) then
        return vendor,"Vendedor",1
    end
    return market,source or "Sin precio",count
end

local function bestKnown(db,id)
    local price,source,n=observed(id)
    if id==2321 and (not price or price>100) then price,source,n=100,"Vendedor · precio base",1 end
    local vendor=(db.materialVendors or {})[id]
    if vendor and (not price or vendor.value<=price) then
        price,source,n=vendor.value,"Vendedor · "..(vendor.name or "registrado"),1
    end
    return price,source,n
end
function ui.observedPrice(id)
    local db=ui.guildState and ui.guildState() or {}
    local price,source,n=bestKnown(db,id)
    local cached=(db.materialQuotes or {})[id]
    if not price and cached and not cached.peer and not cached.source:find("hermandad",1,true) then
        return cached.value,cached.source,cached.samples or 1
    end
    return price,source,n
end
local requests=setmetatable({},{__mode="k"})
local function unitPrice(id)
    if not id or not ui.guildState then return observed(id) end
    local db=ui.guildState()
    db.materialQuotes=db.materialQuotes or {}
    local price,source,n=bestKnown(db,id)
    local cached=db.materialQuotes[id]
    if price then
        db.materialQuotes[id]={value=price,source=source,samples=n,at=time()}
    elseif cached and cached.value>0 then
        price,source=cached.value,cached.source.." · "..date("%d/%m",cached.at)
    end
    local peer=(db.guildQuotes or {})[id]
    if peer and (not price or (time()-peer.at<=86400 and peer.value<price)) then
        price,source=peer.value,peer.source.." · "..date("%d/%m",peer.at)
    end
    if price then return price,source end
    requests[db]=requests[db] or {}
    local now=time()
    local req=requests[db][id]
    if ui.askPrice and (not req or now>=req.retry) then
        local wait=ui.askPrice(id)
        req={retry=now+120,untilAt=wait and now+wait or now}
        requests[db][id]=req
    end
    return nil,"Precio pendiente",nil,req and now<req.untilAt
end

function ui.rememberMerchant()
    if not ui.guildState or not GetMerchantNumItems or not GetMerchantItemID then return end
    local map=read(C_Map and C_Map.GetBestMapForUnit,"player")
    local pos=map and read(C_Map.GetPlayerMapPosition,map,"player")
    local x,y
    if pos then x,y=pos:GetXY() end
    local name=UnitName and UnitName("npc")
    local db=ui.guildState()
    db.materialVendors=db.materialVendors or {}
    for i=1,GetMerchantNumItems() do
        local id=GetMerchantItemID(i)
        local price,stack,extended
        if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
            local info=read(C_MerchantFrame.GetItemInfo,i)
            if info then price,stack,extended=info.price,info.stackCount,info.hasExtendedCost end
        elseif GetMerchantItemInfo then
            local _,_,p,n,_,_,_,e=GetMerchantItemInfo(i)
            price,stack,extended=p,n,e
        end
        if id and not extended and price and price>0 and stack and stack>0 then
            local loc=x and y and x>0 and y>0 and {mapID=map,x=x,y=y,label=name or "Vendedor",markerType="location"}
            db.materialVendors[id]={value=math.ceil(price/stack),name=name,loc=loc or nil,at=time()}
        end
    end
end
local function guidance(id)
    if not id then return "Abre esta receta en tu libro de oficio para identificar el material." end
    local loader=QuestieLoader
    local q=loader and read(loader.ImportModule,loader,"QuestieDB")
    local z=loader and read(loader.ImportModule,loader,"ZoneDB")
    local item=q and read(q.GetItem,q,id)
    local function location(npcID)
        local npc=q and read(q.GetNPC,q,npcID)
        if not npc or npc.friendly==false then return end
        for area,points in pairs(npc.spawns or {}) do
            local map=z and read(z.GetUiMapIdByAreaId,z,area)
            local info=map and read(C_Map and C_Map.GetMapInfo,map)
            local pt=points[1]
            if info and pt and pt[1]>0 and pt[2]>0 and pt[1]<=100 and pt[2]<=100 then
                return {mapID=map,x=pt[1]/100,y=pt[2]/100,label=npc.name,markerType="location"},
                    ("%s · %s (%.0f, %.0f)"):format(npc.name,info.name,pt[1],pt[2])
            end
        end
    end
    local vendorKnown=false
    for _,v in ipairs(item and item.Sources or {}) do
        if v.Vendor then
            vendorKnown=true
            local loc,where=location(v.Id)
            if loc then return "Abre la tienda de "..where..".",loc end
        end
    end
    if vendorKnown then return "Abre la tienda del vendedor que ofrece este material. Consulta sus fuentes en Questie para localizarlo." end
    local horde=UnitFactionGroup and UnitFactionGroup("player")=="Horde"
    local loc,where=location(horde and 8673 or 15659)
    if not loc then
        loc=horde and {mapID=1454,x=.559,y=.627,label="Subasta de Orgrimmar",markerType="location"}
            or {mapID=1453,x=.611,y=.706,label="Subasta de Ventormenta",markerType="location"}
    end
    return "Busca este material con Auctionator en "..(where or (horde and "la subasta de Orgrimmar, Valle de la Fuerza" or "la subasta de Ventormenta, Distrito de Mercaderes")).." y espera los resultados.",loc
end
function ui.priceMap(loc)
    if not loc then return end
    local m=ForeverDungeonJournal_NS and ForeverDungeonJournal_NS.MapMarkers
    if m and m.ShowRecordedLocationOnMap then m.ShowRecordedLocationOnMap(loc,loc.label)
    elseif C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates then
        C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(loc.mapID,loc.x,loc.y))
        if OpenWorldMap then OpenWorldMap(loc.mapID) end
    end
end

-- El libro sincronizado conserva las ranuras en mats; la barra separa alternativas.
local legacyIDs={["Madeja de paño de lana"]=2997,["Hilo refinado"]=2321,["Tinte cerúleo"]=249409}
function ui.quoteRecipe(recipe,spellID)
    local ids, rows, byKey = {}, {}, {}
    for id in pairs(recipe.reagents or {}) do
        local name = read(C_Item and C_Item.GetItemNameByID, tonumber(id))
        if name then ids[name] = tonumber(id) elseif C_Item and C_Item.RequestLoadItemDataByID then read(C_Item.RequestLoadItemDataByID,tonumber(id)) end
    end
    local recipeID=spellID or recipe.spellID
    local schematic=recipeID and read(C_TradeSkillUI and C_TradeSkillUI.GetRecipeSchematic,recipeID,false)
    local slots={}
    for _,slot in ipairs(schematic and schematic.reagentSlotSchematics or {}) do
        if slot.required then slots[#slots+1]=slot end
    end
    local _,separators=(recipe.mats or ""):gsub(",","")
    if #slots~=separators+1 then slots={} end
    local index=0
    for slot in (recipe.mats or ""):gmatch("[^,]+") do
        local qty, choices = slot:match("^%s*(%d+)%s*×%s*(.+)$")
        index=index+1
        local best,alternative=nil,0
        for name in (choices or slot):gmatch("[^/]+") do
            name = name:match("^%s*(.-)%s*$")
            alternative=alternative+1
            local live=slots[index] and (slots[index].reagents or {})[alternative]
            local id = tonumber(name:match("^#(%d+)$")) or ids[name] or read(C_Item and C_Item.GetItemInfoInstant, name) or legacyIDs[name] or (live and live.itemID)
            local price, source, _, waiting = unitPrice(id)
            if not best or (price and (not best.price or price < best.price)) then
                best = {key=id or name, name=(id and read(C_Item and C_Item.GetItemNameByID,id)) or name,
                        price=price, source=source, waiting=waiting}
            end
        end
        if best then
            local row = byKey[best.key]
            if not row then
                row = best
                row.qty = 0
                byKey[row.key] = row
                rows[#rows+1] = row
            end
            row.qty = row.qty + (tonumber(qty) or 0)
            if not qty then row.unknownQty = true end
        end
    end
    for _,r in ipairs(rows) do
        if r.waiting then r.help="Consultando precios guardados por la hermandad…"
        elseif not r.price then r.help,r.loc=guidance(type(r.key)=="number" and r.key or nil) end
    end
    return rows
end

function ui.recipeTotals(rows, crafts, supplied)
    local total, saved, partial = 0, 0, #rows == 0
    for _, row in ipairs(rows) do
        local needed = row.qty * crafts
        if row.price and not row.unknownQty then
            total = total + needed * row.price
            saved = saved + math.min(needed, math.max(0, supplied[row.key] or 0)) * row.price
        else
            partial = true
        end
    end
    return total, saved, total - saved, partial
end

local pane, lastRecipe, offered, crafts
local function label(parent,x,y,w)
    local f=parent:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    f:SetPoint("TOPLEFT",x,y)
    f:SetWidth(w)
    f:SetJustifyH("LEFT")
    return f
end
local function numberBox(parent,x,y)
    local e=CreateFrame("EditBox",nil,parent,"InputBoxTemplate")
    e:SetPoint("TOPLEFT",x,y)
    e:SetSize(42,20)
    e:SetAutoFocus(false)
    e:SetNumeric(true)
    e:SetMaxLetters(5)
    e:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
    e:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    return e
end
function ui.hideCostEditor()
    if pane then pane:Hide() end
end
function ui.showCostEditor(column,recipeKey,rows)
    if not pane then
        pane=CreateFrame("Frame",nil,column.child)
        pane:SetPoint("TOPLEFT")
        pane:SetWidth(column.width)
        label(pane,2,-4,110):SetText("Fabricaciones")
        pane.batch=numberBox(pane,114,0)
        pane.summary=label(pane,2,-28,340)
        label(pane,2,-92,200):SetText("Componente y precio por unidad")
        label(pane,225,-92,66):SetText("Necesitas")
        label(pane,295,-92,54):SetText("Aportas")
        pane.lines={}
    end
    if lastRecipe~=recipeKey then
        lastRecipe, offered, crafts=recipeKey, {}, 1
        column.scroll:SetVerticalScroll(0)
    end
    local function update()
        local total,saved,due,partial=ui.recipeTotals(rows,crafts,offered)
        local money=ui.materialMoney
        local batch=crafts==1 and "1 fabricación" or crafts.." fabricaciones"
        pane.summary:SetText(#rows==0 and "Sin componentes registrados" or
            ("Total · "..batch.."   "..(partial and "Pendiente de cotizar" or money(total))..
             "\nAhorras   "..(partial and next(offered) and "Por determinar" or money(saved))..
             "\nTe falta gastar   "..(partial and "Por determinar" or money(due))))
        for i,row in ipairs(rows) do
            local subtotal=row.price and not row.unknownQty and money(row.price*row.qty*crafts)
            pane.lines[i].help:SetText(row.help or (subtotal and ("Importe · "..subtotal)) or "Cantidad pendiente")
            pane.lines[i].need:SetText(row.unknownQty and "?" or tostring(row.qty*crafts))
        end
    end
    pane.batch:SetScript("OnTextChanged",nil)
    pane.batch:SetText(tostring(crafts))
    pane.batch:SetScript("OnTextChanged",function(self) crafts=math.max(1,self:GetNumber()) update() end)
    for i,row in ipairs(rows) do
        local line=pane.lines[i]
        local y=-112-(i-1)*105
        if not line then
            line={name=label(pane,2,y,215),need=label(pane,225,y,62),box=numberBox(pane,298,y)}
            line.help=label(pane,2,y-32,337)
            line.help:SetTextColor(.84,.79,.68)
            line.map=ui.button(pane)
            line.map:SetSize(108,19)
            line.map:SetPoint("TOPLEFT",2,y-70)
            line.map:SetText("Ver en el mapa")
            pane.lines[i]=line
        end
        line.name:SetText(row.name.."\n"..row.source..(row.price and (" · "..ui.materialMoney(row.price)) or ""))
        line.help:SetText(row.help or "")
        line.map:SetScript("OnClick",function() ui.priceMap(row.loc) end)
        line.box:SetScript("OnTextChanged",nil)
        line.box:SetText(tostring(offered[row.key] or 0))
        local key=row.key
        line.box:SetScript("OnTextChanged",function(self) offered[key]=self:GetNumber() update() end)
    end
    for i,line in ipairs(pane.lines) do
        for _,widget in pairs(line) do widget:SetShown(i<=#rows) end
    end
    for i,r in ipairs(rows) do pane.lines[i].map:SetShown(r.loc~=nil) end
    pane:SetHeight(118+#rows*105)
    column.child:SetHeight(pane:GetHeight())
    pane:Show()
    update()
end
