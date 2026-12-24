-- Bag Pay: reads the carried bag, learns loot prices, and works out payments. It never changes items or money.
local n,plan,book=vh.native,require("payment"),require("prices")
-- The carried bag is whatever bag sits in the bag slot. These are the kinds seen stored elsewhere too.
local BAGS={[0x0f8b3aa4]=true,[0x8c703474]=true}
local HOLDER,BAG_SLOT,LOOT_SLOT=0xadd53a2d,0x2a0de6f6,0xe2f17c38
-- Two HUD readings taken on 2026-12-20, either side of removing one faef2a6a.
local first={{stacks={faef2a6a=15,["4d394efd"]=6},total=5400},{stacks={faef2a6a=14,["4d394efd"]=6},total=5200}}
local function hex(id) return string.format("%08x",id) end
local function yes(x) return x==true or x==1 end
local readings=vh.store.get("readings")
local prices
local function refresh()
    prices={}
    for id,p in pairs(book.solve(readings) or {}) do prices[tonumber(id,16)]=p end
end
if readings==nil then readings=first vh.store.set("readings",readings)
elseif not book.valid(readings) then
    vh.store.set("readings_bad",readings)
    readings=first
    vh.store.set("readings",readings)
    vh.notify("Loot price list was damaged and has been reset.")
end
refresh()
local function inventory()
    if n("PLAYER::IS_PLAYER_ONLINE") then return nil end
    local ped=n("PLAYER::PLAYER_PED_ID")
    local inv=ped and n("INVENTORY::_INVENTORY_GET_INVENTORY_ID_FROM_PED",ped)
    if not inv or inv==0 or inv==-1 then return nil end
    return inv
end
local function child(inv,guid,i)
    local out=vh.buffer(512)
    if yes(n(0xd4c7c4bb3265b7a0,inv,guid,i,out)) then return out end
end
-- One full walk at a time, a slice per frame. Everyone waiting gets the same answer.
local waiting
local function scan(done)
    if waiting then waiting[#waiting+1]=done return end
    waiting={done}
    local function finish(bag,why)
        local list=waiting
        waiting=nil
        for _,f in ipairs(list) do f(bag,why) end
    end
    local inv=inventory()
    if not inv then return finish(nil,"Story mode inventory is not available.") end
    local root=vh.buffer(512)
    if not yes(n(0xe7a37576779202c1,inv,vh.buffer(512),0x48c58e62,0xa1212100,root)) or root:u32(0)~=0x80000000 then
        return finish(nil,"Inventory could not be read.")
    end
    local queue,head,total,bags,bag,odd,seen={{guid=root,depth=0,id=0}},1,0,0,{inv=inv,stacks={}},false,{}
    local function step()
        if inventory()~=inv then return finish(nil,"The character changed. Try again.") end
        for _=1,96 do
            local row=queue[head]
            if not row then
                if bags==0 then return finish(nil,"No carried stash bag found.") end
                if bags>1 or odd then return finish(nil,"The bag could not be read clearly.") end
                return finish(bag)
            end
            local out=child(inv,row.guid,row.index or 0)
            if not out then queue[head]=false head=head+1
            else
                total=total+1
                local name=string.format("%08x.%08x.%08x",out:u32(4),out:u32(8),out:u32(12))
                if out:u32(0)~=0x80000000 or total>4096 or seen[name] then return finish(nil,"Inventory could not be read.") end
                seen[name]=true
                row.index=(row.index or 0)+1
                local id,slot,qty=out:u32(16),out:u32(36),out:i64(48)
                local guid=vh.buffer(512)
                for k=0,12,4 do guid:set_u32(k,out:u32(k)) end
                -- A bag stored away from the character is skipped whole: only a carried one can pay.
                local worn=row.id==HOLDER and slot==BAG_SLOT
                local stored=BAGS[id] and not worn and not row.inBag
                if stored then
                elseif BAGS[id] and row.inBag then odd=true
                elseif worn then
                    bags=bags+1
                    bag.buffer,bag.guid=guid,{out:u32(0),out:u32(4),out:u32(8),out:u32(12)}
                elseif row.bag then
                    if slot~=LOOT_SLOT or qty<1 or qty>9999 then odd=true end
                    for _,s in ipairs(bag.stacks) do if s.id==id then odd=true end end
                    bag.stacks[#bag.stacks+1]={id=id,qty=qty}
                elseif row.inBag then odd=true end
                if row.depth<8 and not stored then
                    queue[#queue+1]={guid=guid,depth=row.depth+1,id=id,bag=worn,inBag=worn or row.inBag}
                end
            end
        end
        vh.after(15,step)
    end
    step()
end
local page=vh.page("Bag Pay")
local result=vh.page("Result")
local list=vh.page("Loot prices")
local function show(lines)
    result:clear()
    for _,l in ipairs(lines) do result:info(l) end
    result:open()
end
local function count(stacks)
    local out={}
    for _,s in ipairs(stacks) do out[hex(s.id)]=s.qty end
    return out
end
local rebuild
local function save(new)
    local ok=pcall(vh.store.set,"readings",new)
    if not ok then vh.notify("Prices could not be saved.") return false end
    readings=new
    refresh()
    rebuild()
    return true
end
rebuild=function()
    list:clear()
    list:info("Pick a price to forget it, if it was wrong.")
    local ids={}
    for id in pairs(prices) do ids[#ids+1]=id end
    table.sort(ids)
    for _,id in ipairs(ids) do
        local armed
        list:action(string.format("%08X  $%d each",id,prices[id]),function()
            if not armed then
                armed=true
                vh.after(6000,function() armed=false end)
                return vh.notify("Pick it again to forget this price.")
            end
            if save(book.forget(readings,hex(id))) then vh.notify("Price forgotten. Enter a bag value to learn it again.") end
        end)
    end
    for i,o in ipairs(readings) do
        local missing,units=false,0
        for id,n in pairs(o.stacks) do
            if not prices[tonumber(id,16)] then missing=true end
            units=units+n
        end
        if missing then
            local armed
            list:action(("Mix #%d   %d items   $%d"):format(i,units,o.total),function()
                if readings[i]~=o then return end
                if not armed then
                    armed=true
                    vh.after(6000,function() armed=false end)
                    return vh.notify("Pick again to forget this bag total.")
                end
                local copy={table.unpack(readings)}
                table.remove(copy,i)
                save(copy)
            end)
        end
    end
    if #readings==0 then list:info("No prices yet.") end
end
rebuild()
local function unknown(stacks)
    local out={}
    for _,s in ipairs(stacks) do if not prices[s.id] then out[#out+1]=s end end
    return out
end
local function mixed(stacks)
    if #unknown(stacks)==0 then return nil end
    local total=book.exact(readings,count(stacks))
    if not total or total>100000000 then return nil end
    local minimum=0
    for _,s in ipairs(stacks) do minimum=minimum+s.qty*(prices[s.id] or 1) end
    return total>=minimum and total or nil
end
local function quote(stacks,credit,price)
    local total=mixed(stacks)
    if not total then return plan(stacks,prices,credit,price) end
    if math.type(price)~="integer" or price<=0 or math.type(credit)~="integer" or credit<0 then return nil,"Invalid price or credit." end
    local cost=price>credit and total or 0
    if price-credit>total then return nil,"Not enough loot and credit." end
    local take={}
    if cost>0 then
        for _,s in ipairs(stacks) do take[#take+1]={id=s.id,qty=s.qty,each=prices[s.id] or 0} end
    end
    return {bundle=cost>0,take=take,loot=cost,creditBefore=credit,creditAfter=credit+cost-price,bag=total,bagAfter=total-cost}
end
local function teach(told)
    scan(function(before,why)
        if not before then return vh.notify(why) end
        vh.ask_text("Bag value on the HUD, digits only","",function(text)
            local total=text:match("^%s*(%d+)%s*$")
            total=total and #total<=9 and math.tointeger(tonumber(total))
            if not total then return vh.notify("Enter digits only.") end
            -- The bag must not have changed while the number was being typed.
            scan(function(bag,why2)
                if not bag then return vh.notify(why2) end
                local a,b=count(before.stacks),count(bag.stacks)
                for id,q in pairs(a) do if b[id]~=q then return vh.notify("The bag changed while typing. Try again.") end end
                for id in pairs(b) do if not a[id] then return vh.notify("The bag changed while typing. Try again.") end end
                local new,answer=book.observe(readings,b,total)
                if not new then return vh.notify(answer) end
                local missing=unknown(bag.stacks)
                if not save(new) then return end
                local lines,left={},#unknown(bag.stacks)
                for _,s in ipairs(missing) do
                    if prices[s.id] then lines[#lines+1]=string.format("Learned %08X = $%d each",s.id,prices[s.id]) end
                end
                if mixed(bag.stacks) then lines[#lines+1]="Whole bag saved for $"..total..". Enter a new total if the mix changes."
                elseif left>0 then lines[#lines+1]="Check your bag total in Loot prices."
                elseif #lines==0 then lines[1]="That matches every price. All good." end
                for _,l in ipairs(lines) do vh.log(l) end
                if told then vh.notify(lines[1]) return told(left==0 or mixed(bag.stacks)~=nil) end
                show(lines)
            end)
        end)
    end)
end
local function answer(id,fields)
    fields.id=id
    if not vh.emit("hardmode:loot:quoted",fields) then vh.log("Quote could not be sent") end
end
local function pack(bag)
    local stacks={}
    for _,s in ipairs(bag.stacks) do stacks[#stacks+1]={id=s.id,qty=s.qty,each=prices[s.id] or 0} end
    return stacks
end
-- Other mods ask for a quote or for the bag as it is now. Both always use a fresh full read.
vh.on("hardmode:loot:quote",function(_,q)
    if type(q)~="table" or math.type(q.id)~="integer" then return end
    scan(function(bag,why)
        local p
        if bag then p,why=quote(bag.stacks,q.credit,q.price) end
        if not p then return answer(q.id,{ok=false,why=why}) end
        local take={}
        for _,t in ipairs(p.take) do take[#take+1]={id=t.id,qty=t.qty,each=t.each} end
        answer(q.id,{ok=true,guid=bag.guid,stacks=pack(bag),take=take,loot=p.loot,creditAfter=p.creditAfter,bagAfter=p.bagAfter,bundle=p.bundle})
    end)
end)
vh.on("hardmode:loot:read",function(_,q)
    if type(q)~="table" or math.type(q.id)~="integer" then return end
    scan(function(bag,why)
        vh.emit("hardmode:loot:bag",bag and {id=q.id,ok=true,guid=bag.guid,stacks=pack(bag),bundle=mixed(bag.stacks)} or {id=q.id,ok=false,why=why})
    end)
end)
local credits,credit={0,100,200,300},0
local function preview(name,price)
    scan(function(bag,why)
        local p
        if bag then p,why=quote(bag.stacks,credit,price) end
        local lines={string.format("%s: $%d",name,price)}
        if p then
            if #p.take==0 then lines[2]="Takes no loot, credit covers it" end
            if p.bundle then lines[#lines+1]="Take the whole bag"
            else for _,t in ipairs(p.take) do lines[#lines+1]=string.format("Take %d of %d  %08X at $%d",t.qty,t.of,t.id,t.each) end end
            lines[#lines+1]=string.format("Loot taken: $%d",p.loot)
            lines[#lines+1]=string.format("Loot credit: $%d -> $%d",p.creditBefore,p.creditAfter)
            lines[#lines+1]=string.format("Bag: $%d -> $%d",p.bag,p.bagAfter)
        else lines[#lines+1]="Can't pay: "..why end
        lines[#lines+1]="Preview only. Nothing was taken."
        show(lines)
    end)
end
page:action("Enter bag value",function() teach() end)
vh.on("hardmode:loot:teach",function(_,q)
    if type(q)~="table" or math.type(q.id)~="integer" then return end
    teach(function(all) vh.emit("hardmode:loot:taught",{id=q.id,all=all}) end)
end)
page:action("What's in the bag",function()
    scan(function(bag,why)
        if not bag then return show({why}) end
        local lines,sum,known={},0,true
        for _,s in ipairs(bag.stacks) do
            local each=prices[s.id]
            if each then sum=sum+each*s.qty else known=false end
            lines[#lines+1]=string.format("%08X x%d  %s",s.id,s.qty,each and "$"..each.." each" or "price unknown")
        end
        local total=mixed(bag.stacks)
        lines[#lines+1]=total and ("Whole bag only: $"..total) or (known and "Total: $" or "Known loot only: $")..sum
        if known then lines[#lines+1]="If the HUD differs, use Enter bag value." end
        show(lines)
    end)
end)
page:link("Loot prices",list)
local shop=vh.page("Preview a payment")
page:link("Preview a payment",shop)
shop:choice("Loot credit to use",{"$0","$100","$200","$300"},1,function(i) credit=credits[i] end)
shop:action("Any amount",function()
    vh.ask_text("Payment amount","",function(text)
        local amount=text:match("^%d+$") and #text<=7 and math.tointeger(tonumber(text))
        if not amount then return vh.notify("Enter digits only.") end
        preview("Custom amount",amount)
    end)
end)
-- Cheap check every few seconds: only the bag's own children. A full walk only to find the bag again.
local current,told,idle=nil,{},0
-- What the note has asked about before: once per kind of loot, also after a restart
for _,x in ipairs(type(vh.store.get("asked"))=="table" and vh.store.get("asked") or {}) do local id=tonumber(x,16) if id then told[id]=true end end
local function asked() local t={} for id in pairs(told) do t[#t+1]=("%08x"):format(id) end table.sort(t) pcall(vh.store.set,"asked",t) end
local function watch()
    if waiting then return end
    local inv=inventory()
    if not inv then current=nil return end
    if current and current.inv==inv then
        local stacks={}
        for i=0,63 do
            local out=child(inv,current.buffer,i)
            if not out then break end
            stacks[#stacks+1]={id=out:u32(16),qty=out:i64(48)}
        end
        if #stacks>0 then
            local missing=unknown(stacks)
            if #missing>0 and not mixed(stacks) then
                local notify=false
                for _,s in ipairs(missing) do
                    if not told[s.id] then notify=s.id told[s.id]=true end
                end
                if notify then asked() vh.notify(("New loot %08X. Enter the total shown on the HUD in Bag Pay."):format(notify)) end
            end
            return
        end
        current=nil
    end
    idle=idle-1
    if idle>0 then return end
    idle=10
    scan(function(bag) current=bag end)
end
vh.every(3000,watch)
vh.log("Bag Pay ready, read-only")
