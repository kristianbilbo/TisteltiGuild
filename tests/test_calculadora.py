from pathlib import Path
from lupa.lua51 import LuaRuntime

root = Path(__file__).resolve().parents[1]
lua = LuaRuntime()
lua.execute("""
ui={}
C_Item={GetItemNameByID=function(id) return ({'Tela','Hilo','Seda'})[id] end}
Auctionator={API={v1={GetVendorPriceByItemID=function(_,id) if id==2 then return 15 end end}},
    Database={GetPriceHistory=function(_,id)
        if id=='1' then return {{minSeen=100},{minSeen=200}} end
        if id=='3' then return {{minSeen=250}} end
    end}}
""")
lua.execute("assert(loadstring(...))('TisteltiGuild',ui)", (root/'Calculadora.lua').read_text(encoding='utf-8'))
lua.execute("""
local recipe={mats='4 × Tela/Seda, 1 × Hilo',reagents={[1]=4,[2]=1,[3]=4}}
local rows=ui.quoteRecipe(recipe)
assert(#rows==2 and rows[1].price==100 and rows[2].price==15)
local total,saved,due,partial=ui.recipeTotals(rows,2,{[1]=3,[2]=9})
assert(total==830 and saved==330 and due==500 and not partial)
Auctionator=nil
rows=ui.quoteRecipe(recipe)
local _,_,_,partial=ui.recipeTotals(rows,2,{})
assert(partial and not rows[1].price)
""")
print("Calculadora: bolsa, alternativas, media, vendedor, lote, exceso y falta de precios correctos")

lua.execute("""
Auctionator={API={v1={GetAuctionPriceByItemID=function(_,id) if id==2997 then return 398 end end}},
 Database={GetPriceHistory=function(_,id)
   local rows={}
   for _,v in ipairs(({['2997']={398,275,310,378,418},['249409']={2000,3843,4500,4810}})[id] or {}) do rows[#rows+1]={minSeen=v} end
   return rows
 end}}
local db={}
ui.guildState=function() return db end
time=function() return 123 end
local rows=ui.quoteRecipe({mats='3 × Madeja de paño de lana, 1 × Hilo refinado, 1 × Tinte cerúleo'})
assert(rows[1].price==321 and rows[2].price==100 and rows[3].price==2921)
local total,saved,due,partial=ui.recipeTotals(rows,1,{[2997]=2})
assert(total==3984 and saved==642 and due==3342 and not partial)
""")

lua.execute("assert(loadstring(...))('TisteltiGuild',ui)", (root/'Participacion.lua').read_text(encoding='utf-8'))
lua.execute("""
local db={}
local hk,zone=200,'none'
GetPVPLifetimeStats=function() return hk end
IsInInstance=function() return zone~='none',zone end
local function observe() local _,r=ui.observeParticipation(db,'Jugador') return r.world end
assert(observe()==0)
hk=202 assert(observe()==2)
zone='pvp' ui.resetWorldBaseline() hk=208 assert(observe()==2)
zone='none' ui.resetWorldBaseline() hk=210 assert(observe()==2)
hk=211 assert(observe()==3)
""")
