local _,ui=...
local panel,selected
function ui.hideBank()
    if panel then panel:Hide() end
end
function ui.inventoryBags()
    local tabs={}
    if not C_Container then return tabs end
    for bag=0,(NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do
        local size=C_Container.GetContainerNumSlots(bag) or 0
        if size>0 then
            local page={name=bag==0 and "Mochila" or "Bolsa "..bag,size=size,slots={},t=time()}
            tabs[bag]=page
            for slot=1,size do
                local info=C_Container.GetContainerItemInfo(bag,slot)
                if info and info.itemID then
                    page.slots[slot]={id=info.itemID,count=info.stackCount or 1,icon=info.iconFileID,link=info.hyperlink}
                end
            end
        end
    end
    return tabs
end
function ui.bank(parent,personal,guild,refresh,inventory,split)
    if not panel then
        panel=CreateFrame("Frame",nil,parent)
        panel:SetPoint("TOPLEFT",24,-110)
        panel:SetSize(890,420)
        ui.guildSurface(panel,-4,4,188,396,.56)
        ui.guildSurface(panel,192,4,671,396,.48)
        panel.tabs,panel.cells={},{}
        panel.scroll=CreateFrame("ScrollFrame",nil,panel,"UIPanelScrollFrameTemplate")
        panel.scroll:SetPoint("TOPLEFT",195,0)
        panel.scroll:SetSize(665,385)
        panel.canvas=CreateFrame("Frame",nil,panel.scroll)
        panel.canvas:SetSize(665,1)
        panel.scroll:SetScrollChild(panel.canvas)
        panel.note=panel:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        panel.note:SetPoint("BOTTOMLEFT",195,0)
        panel.note:SetWidth(665)
        panel.note:SetJustifyH("LEFT")
    end
    panel:Show()
    local pages={}
    local function collect(t,prefix)
        local ids={}
        for id in pairs(t or {}) do ids[#ids+1]=id end
        table.sort(ids)
        for _,id in ipairs(ids) do
            pages[#pages+1]={key=prefix..id,label=prefix.." · "..t[id].name,data=t[id]}
        end
    end
    if inventory then collect(inventory,"Inventario")
    else collect(personal and personal.tabs,"Personal") collect(guild,"Hermandad") end
    if not split then
        local all={slots={},size=0,t=0}
        for _,page in ipairs(pages) do
            all.t=math.max(all.t,page.data.t or 0)
            for slot=1,page.data.size or 0 do
                local item=(page.data.slots or {})[slot]
                if item then all.size=all.size+1 all.slots[all.size]=item end
            end
        end
        pages={{key="all",label="Mostrar todo",data=all}}
    end
    local chosen
    for _,p in ipairs(pages) do if p.key==selected then chosen=p end end
    chosen=chosen or pages[1]
    if selected~=(chosen and chosen.key) then panel.scroll:SetVerticalScroll(0) end
    selected=chosen and chosen.key
    for i,p in ipairs(pages) do
        local b=panel.tabs[i]
        if not b then
            b=ui.button(panel)
            b:SetSize(180,22)
            b:SetPoint("TOPLEFT",0,-(i-1)*24)
            panel.tabs[i]=b
        end
        local key=p.key
        b:SetText(p.label)
        b:SetScript("OnClick",function() selected=key panel.scroll:SetVerticalScroll(0) refresh() end)
        b:SetBackdropBorderColor(p.key==selected and 1 or .4,.65,.25)
        b:Show()
    end
    for i=#pages+1,#panel.tabs do panel.tabs[i]:Hide() end
    local data=chosen and chosen.data
    local count=data and data.slots and data.size or 0
    for i=1,count do
        local b=panel.cells[i]
        if not b then
            b=CreateFrame("Button",nil,panel.canvas,"BackdropTemplate")
            b:SetSize(42,42)
            b:SetPoint("TOPLEFT",((i-1)%14)*46,-math.floor((i-1)/14)*46)
            b:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
            b:SetBackdropColor(.025,.045,.08,1)
            b:SetBackdropBorderColor(.52,.43,.25,1)
            b.icon=b:CreateTexture(nil,"ARTWORK")
            b.icon:SetPoint("TOPLEFT",3,-3)
            b.icon:SetPoint("BOTTOMRIGHT",-3,3)
            b.count=b:CreateFontString(nil,"OVERLAY","NumberFontNormal")
            b.count:SetPoint("BOTTOMRIGHT",-3,3)
            b:SetScript("OnEnter",function(self)
                if not self.item then return end
                GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
                GameTooltip:SetHyperlink(self.item.link or ("item:"..self.item.id))
                local id=self.item.id or (self.item.link and tonumber(self.item.link:match("item:(%d+)")))
                if ui.addMaterialTooltip then ui.addMaterialTooltip(GameTooltip,id,{count=self.item.count}) end
                GameTooltip:Show()
            end)
            b:SetScript("OnLeave",function() GameTooltip:Hide() end)
            panel.cells[i]=b
        end
        local item=data.slots[i]
        local itemID=item and (item.id or (item.link and tonumber(item.link:match("item:(%d+)"))))
        b.item=item
        b.icon:SetTexture(item and (item.icon or (itemID and C_Item.GetItemIconByID(itemID)) or 134400))
        b.count:SetText(item and item.count>1 and item.count or "")
        if ui.materialBorder then ui.materialBorder(b,itemID) end
        b:Show()
    end
    for i=count+1,#panel.cells do panel.cells[i]:Hide() end
    panel.canvas:SetHeight(math.max(1,math.ceil(count/14)*46))
    if inventory then panel.note:SetText(count..(split and " casillas" or " casillas ocupadas").." · Inventario actual") return end
    panel.note:SetText(selected=="all" and (count.." casillas ocupadas · Banco personal y de hermandad registrados") or count>0 and ("Última lectura · "..date("%d/%m %H:%M",data.t).." · "..count.." casillas") or "Abre el banco para registrar la posición de los objetos y los huecos libres.")
end
