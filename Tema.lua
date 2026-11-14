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

function ui.hasProfession(r)
    local id=tonumber(r.professionID)
    return id~=755 and id~=773 and r.prof~="Joyería" and r.prof~="Inscripción" and r.prof~="Jewelcrafting" and r.prof~="Inscription"
end
