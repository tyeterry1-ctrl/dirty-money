local UI=require("hud")
-- Bag payments, money reset, and repair of transfers that were cut off.
-- Every change is written to save.json as a pending record before the game is touched.
return function(c)
    local E={}
    local stage,ask,journal,bagNeed,haul
    local money,beat,reading=false,0,nil -- money: the plugin is connected
    local bagOn=vh.store.get("bagPayments",false)==true
    local sweepOn=vh.store.get("sweepBuckMe",true)==true
    local savingsOn=vh.store.get("resetSavings",false)==true
    local note,key,dollars=c.note,c.key,c.dollars
    local function nextId()
        local id=(vh.kept("extrasSequence") or 1000000)+1
        vh.keep("extrasSequence",id)
        return id
    end
    local function whole(x) return math.type(x)=="integer" and x>=0 end
    local function credit() return c.get().lootCredit or 0 end
    local function strip(d)
        d.pending,d.walletTransfer,d.lootTransfer,d.moneyReset=nil,nil,nil,nil
        return d
    end
    local function clone(d) return vh.json.decode(vh.json.encode(d)) end
    -- Save d as the settled state. If even that fails, stay locked.
    local function settle(d)
        if not pcall(c.write,d) then c.lock(true) note("Save failed. Stash locked. Check save.json.") return false end
        c.set(d)
        c.flight(nil)
        journal=nil
        c.lock(false)
        return true
    end
    local function uncertain(why)
        c.uncertain(why)
    end
    local function begin(nextData,field,info)
        local j=c.copy()
        j.pending=nextData
        j[field]=info
        if not pcall(c.write,j) then c.lock(true) note("Save failed. Nothing was taken.") return false end
        return true
    end
    local function later(id,ms)
        vh.after(ms,function() local f=c.flight() if f and f.id==id then uncertain() end end)
    end

    -- Paying with loot ---------------------------------------------------------
    function E.on() return bagOn end
    function E.ready() return money end
    -- Switches shown both in the phone app and in the mod menu
    local switches={
        bag={get=function() return bagOn end,set=function(on) bagOn=on vh.store.set("bagPayments",on)
            note(on and "Bag payments on. Press B when buying a property." or "Bag payments off.") end},
        sweep={get=function() return sweepOn end,set=function(on) sweepOn=on vh.store.set("sweepBuckMe",on) end},
        savings={get=function() return savingsOn end,set=function(on) savingsOn=on vh.store.set("resetSavings",on) end}}
    function E.switch(name,on)
        local s=switches[name]
        if on~=nil then s.set(on==true) end
        return s.get()
    end
    function E.hint() return bagOn and "   [B] Use bag" or "" end
    function E.active() return stage~=nil or ask~=nil or haul~=nil end
    function E.cancel() stage,ask,haul=nil,nil,nil end
    -- p: name, price, apply(d) adds the property to a copy of the save
    function E.buy(p,pos)
        if not bagOn then return end
        if not money then return note("Bag plugin not connected.") end
        local id=nextId()
        stage={id=id,buy=p,x=pos.x,y=pos.y,z=pos.z,credit=credit()}
        vh.after(15000,function() if stage and stage.id==id and not stage.quote then stage=nil note("The bag could not be read in time.") end end)
        if not vh.emit("hardmode:loot:quote",{id=id,price=p.price,credit=stage.credit}) then stage=nil note("Bag Pay is not running.") end
    end
    local function bundleValid(stacks,total)
        if not whole(total) or total>100000000 then return false end
        local missing,minimum=0,0
        for _,s in ipairs(stacks) do
            if not whole(s.each) or not whole(s.qty) or s.qty<1 or s.qty>200 or s.each>total then return false end
            if s.each==0 then missing=missing+s.qty end
            minimum=minimum+s.qty*math.max(1,s.each)
        end
        return missing>0 and minimum<=total
    end
    local function checked(q)
        if type(q)~="table" or not whole(q.loot) or not whole(q.creditAfter) or type(q.take)~="table" or type(q.stacks)~="table"
            or type(q.guid)~="table" or #q.guid~=4 then return false end
        local have,sum,units={},0,0
        for _,s in ipairs(q.stacks) do
            if not whole(s.id) or not whole(s.qty) or have[s.id] then return false end
            have[s.id]=s.qty
        end
        local seen={}
        for _,t in ipairs(q.take) do
            if not whole(t.id) or not whole(t.qty) or t.qty<1 or not whole(t.each) or (t.each<1 and q.bundle~=true) or seen[t.id] or not have[t.id] or t.qty>have[t.id] then return false end
            seen[t.id]=t
            sum,units=sum+t.qty*t.each,units+t.qty
        end
        if q.bundle==true then
            for _,s in ipairs(q.stacks) do
                local t=seen[s.id]
                if not t or t.qty~=s.qty or t.each~=s.each then return false end
            end
            return bundleValid(q.stacks,q.loot),units,seen
        end
        return sum==q.loot,units,seen
    end
    vh.on("hardmode:loot:quoted",function(_,q)
        if type(q)~="table" or not stage or stage.quote or q.id~=stage.id then return end
        if not q.ok then stage=nil return note("Can't pay with the bag: "..tostring(q.why)) end
        local ok,units,take=checked(q)
        if not ok or q.creditAfter~=stage.credit+q.loot-stage.buy.price then stage=nil return note("The bag quote didn't add up. Nothing was taken.") end
        if units>200 then stage=nil return note("That would take over 200 items. Nothing was taken.") end
        stage.quote,stage.units,stage.take=q,units,take
    end)
    local function pay(s)
        local q=s.quote
        if credit()~=s.credit then return note("Loot credit changed. Try again.") end
        local d=c.copy()
        local ok,why=pcall(s.buy.apply,d)
        if not ok then return note("That property can't be bought now.") end
        d.lootCredit=q.creditAfter
        if not pcall(c.valid,clone(d)) then return note("That property can't be bought now.") end
        if s.units==0 then
            if c.commit(d) then c.success("Bought "..s.buy.name.." with loot credit | Credit "..dollars(q.creditAfter)) end
            return
        end
        local before,request={},{s.id,q.guid[1],q.guid[2],q.guid[3],q.guid[4],#q.stacks}
        for _,x in ipairs(q.stacks) do
            local t=s.take[x.id]
            before[#before+1]={id=x.id,qty=x.qty,take=t and t.qty or 0,each=t and t.each or 0}
            for _,v in ipairs({x.id,x.qty,t and t.qty or 0}) do request[#request+1]=v end
        end
        if not begin(d,"lootTransfer",{id=s.id,stacks=before,bundleTotal=q.bundle and q.loot or nil}) then return end
        c.flight({id=s.id,kind="loot",nextData=d,before=before,message="Bought "..s.buy.name.." with "..dollars(q.loot).." of loot | Credit "..dollars(q.creditAfter)})
        later(s.id,20000+s.units*5000)
        local okay,sent=pcall(vh.emit,"hardmode:bag:request",request)
        if not okay then return uncertain() end
        if not sent then settle(strip(c.copy())) return note("The request could not be sent. Nothing was taken.") end
    end
    -- Putting the loot itself in a stash house: it becomes cash there. The items are gone for good.
    -- p: id and name of the place, room (dollars left), add(d,value) puts the money in a copy of the save
    function E.stash(p,pos)
        if stage or haul or ask then return end
        if not money then return note("Bag plugin not connected.") end
        local id=nextId()
        haul={id=id,to=p,x=pos.x,y=pos.y,z=pos.z}
        vh.after(15000,function() if haul and haul.id==id and not haul.take then haul=nil note("The backpack could not be read in time.") end end)
        if not vh.emit("hardmode:loot:read",{id=id}) then haul=nil note("Bag Pay is not running.") end
    end
    local function readHaul(v)
        local h=haul
        local good=type(v.stacks)=="table" and type(v.guid)=="table" and #v.guid==4
        local seen,list={},{}
        for _,s in ipairs(good and v.stacks or {}) do
            if type(s)~="table" or not whole(s.id) or not whole(s.qty) or not whole(s.each) or seen[s.id] then good=false break end
            seen[s.id]=true
            list[#list+1]=s
        end
        if not v.ok then haul=nil return note("Can't read the backpack: "..tostring(v.why)) end
        if not good then haul=nil return note("The backpack could not be read clearly. Nothing was taken.") end
        if v.bundle then
            if not bundleValid(list,v.bundle) then haul=nil return note("Check the whole bag value in Bag Pay.") end
            local take,units={},0
            for _,s in ipairs(list) do take[s.id]=s.qty units=units+s.qty end
            if units>200 or v.bundle>h.to.room then haul=nil return note("The whole bag must fit. Check stash space and the 200 item limit.") end
            h.stacks,h.guid,h.take,h.units,h.value,h.odd,h.left,h.bundle=list,v.guid,take,units,v.bundle,0,0,true
            return
        end
        local sorted={table.unpack(list)}
        table.sort(sorted,function(a,b) if a.each~=b.each then return a.each>b.each end return a.id<b.id end)
        local take,units,value,odd,left={},0,0,0,0
        for _,s in ipairs(sorted) do
            if s.each==0 then odd=odd+s.qty
            else
                local n=math.min(s.qty,(h.to.room-value)//s.each,200-units)
                if n>0 then take[s.id]=n units=units+n value=value+n*s.each end
                left=left+s.qty-math.max(0,n)
            end
        end
        if units==0 and not (odd>0 and left==0) then
            haul=nil
            return note(left>0 and "Not enough room in this stash." or "Your backpack is empty.")
        end
        h.stacks,h.guid,h.take,h.units,h.value,h.odd,h.left=list,v.guid,take,units,value,odd,left
    end
    -- New kinds of loot have no price until the player types what the game says the bag is worth
    local lesson
    local function teach(h)
        haul=nil
        lesson={id=h.id,to=h.to,pos={x=h.x,y=h.y,z=h.z}}
        note("Type the bag value the game shows, digits only.")
        if not vh.emit("hardmode:loot:teach",{id=h.id}) then lesson=nil note("Bag Pay is not running.") end
    end
    vh.on("hardmode:loot:taught",function(_,v)
        local l=lesson
        if type(v)~="table" or not l or v.id~=l.id then return end
        lesson=nil
        if v.all and not c.flight() then E.stash(l.to,l.pos) end
    end)
    local function putAway(h)
        if h.to.valid and not h.to.valid() then return note("Pickup unavailable. Nothing was taken.") end
        local d=c.copy()
        if not pcall(h.to.add,d,h.value) or not pcall(c.valid,clone(d)) then return note("That stash can't take it now. Nothing was taken.") end
        local before,request={},{h.id,h.guid[1],h.guid[2],h.guid[3],h.guid[4],#h.stacks}
        for _,s in ipairs(h.stacks) do
            local n=h.take[s.id] or 0
            before[#before+1]={id=s.id,qty=s.qty,take=n,each=s.each}
            for _,v in ipairs({s.id,s.qty,n}) do request[#request+1]=v end
        end
        if not begin(d,"lootTransfer",{id=h.id,stacks=before,bundleTotal=h.bundle and h.value or nil}) then return end
        c.flight({id=h.id,kind="loot",nextData=d,before=before,add=h.to.add,receipt=h.to.receipt,
            message=h.to.receipt and h.to.receipt(h.value) or "Stashed "..dollars(h.value).." of loot in "..h.to.name})
        later(h.id,20000+h.units*5000)
        local okay,sent=pcall(vh.emit,"hardmode:bag:request",request)
        if not okay then return uncertain() end
        if not sent then settle(strip(c.copy())) return note("The request could not be sent. Nothing was taken.") end
    end
    local function partial(list,left)
        -- left(s): how many of stack s remain. nil when the bag makes no sense for this payment.
        local value,all,none,unpriced=0,true,true,false
        for _,s in ipairs(list) do
            local gone=s.qty-left(s)
            if gone<0 or gone>s.take then return nil end
            if gone~=s.take then all=false end
            if gone~=0 then none=false end
            if gone>0 and s.each==0 then unpriced=true end
            value=value+gone*s.each
        end
        if not all and unpriced then return "unpriced",value end
        return all and "new" or none and "old" or "part",value
    end
    local function keepAsCredit(value)
        local d=strip(c.copy())
        d.lootCredit=(d.lootCredit or 0)+value
        return d
    end
    vh.on("hardmode:bag:result",function(_,v)
        local f=c.flight()
        if not f or f.kind~="loot" or type(v)~="table" or v[1]~=f.id then return end
        local gone={}
        for i=3,#v,2 do gone[v[i]]=v[i+1] end
        local ok,verdict,value=pcall(partial,f.before,function(s) return s.qty-(gone[s.id] or 0) end)
        if not ok then return uncertain() end
        if v[2]==0 then
            if v[3] and verdict~="old" then return uncertain() end
            if settle(strip(c.copy())) then note(f.add and "The loot could not be moved. Nothing was taken." or "The bag payment was refused. Nothing was taken.") end
        elseif v[2]==1 and verdict=="new" then
            if settle(f.nextData) then c.success(f.message) end
        elseif v[2]==3 and verdict=="part" and f.add then
            local d=strip(c.copy())
            local added=pcall(f.add,d,value)
            if not added then d=keepAsCredit(value) end
            if settle(d) then
                if not added then note("Stopped partway. "..dollars(value).." saved as loot credit.")
                elseif f.receipt then note("Partial pickup. "..f.receipt(value))
                else note("Stopped partway. "..dollars(value).." of loot was stashed, the rest is still in your backpack.") end
            end
        elseif v[2]==3 and verdict=="part" then
            if settle(keepAsCredit(value)) then note("Payment stopped partway. "..dollars(value).." is now loot credit. Nothing was bought.") end
        else uncertain() end
    end)

    -- Money reset --------------------------------------------------------------
    vh.on("hardmode:bag:ready",function(_,v)
        if v~=1 then return end
        money=true
        beat=beat+1
        local mine=beat
        vh.after(6000,function() if beat==mine then money=false end end)
    end)
    -- Reads the real accounts once, then calls done({wallet,BuckMe,savings}) or done(nil).
    local function readMoney(done)
        local id=nextId()
        reading={id=id,done=done}
        local function fail() if reading and reading.id==id then reading=nil done(nil) end end
        if not vh.emit("hardmode:money:read",{id}) then return fail() end
        vh.after(5000,fail)
    end
    vh.on("hardmode:money:balances",function(_,v)
        if type(v)~="table" or not reading or v[1]~=reading.id then return end
        local done=reading.done
        reading=nil
        done(v[2]==1 and whole(v[3]) and whole(v[4]) and whole(v[5]) and {v[3],v[4],v[5]} or nil)
    end)
    function E.askReset(career)
        if c.locked() or c.flight() then return note("Stash busy or locked. Try again later.") end
        if not money then return note("Money reset needs the bag plugin and offline story mode.") end
        stage=nil
        local id=nextId()
        ask={id=id,step=1,career=career==true}
        readMoney(function(m)
            if not ask or ask.id~=id then return end
            if not m then ask=nil return note("Your accounts could not be read. Nothing was changed.") end
            ask.money=m
        end)
        vh.after(20000,function() if ask and ask.id==id then ask=nil end end)
    end
    local function doReset(m,career)
        local d=c.copy()
        for _,p in ipairs(d.properties) do p.balance,p.wash,p.washes=0,nil,nil end
        d.clean,d.payouts=nil,nil
        d.lootCredit,d.carry,d.held,d.resetCount=0,0,0,d.resetCount+1
        if career then
            local ok=pcall(vh.write_file,"save.before-career.json",vh.json.encode(c.copy()))
            if not ok then return note("Your old stash could not be backed up. Nothing was changed.") end
            d.properties,d.visited,d.totalEarned,d.slots,d.career=vh.json.decode("[]"),{},0,2,true
            d.world,d.goals,d.heists=nil,nil,nil
        end
        local id=nextId()
        if not begin(d,"moneyReset",{id=id,before=m,savings=savingsOn}) then return end
        c.flight({id=id,kind="reset",nextData=d})
        later(id,60000)
        local ok,sent=pcall(vh.emit,"hardmode:money:request",{id,m[1],m[2],m[3],savingsOn and 1 or 0})
        if not ok then return uncertain() end
        if not sent then settle(strip(c.copy())) return note("The request could not be sent. Nothing was changed.") end
    end
    -- In a career BuckMe is no place to keep money: it is moved to your stash, waiting to be picked up.
    local lastSweep=-1e9
    function E.sweep()
        if not c.get().career or not sweepOn or not money or c.locked() or c.flight() or E.active() or reading then return end
        if vh.ticks()-lastSweep<120000 then return end
        lastSweep=vh.ticks()
        readMoney(function(m)
            if not m or m[2]<=1 or c.locked() or c.flight() or E.active() then return end
            local d=c.copy()
            -- Laundered money stays. What was spent from BuckMe since is no longer there to protect.
            local keep=math.max(1,math.min(d.clean or 0,m[2]))
            if d.clean then d.clean=math.min(d.clean,m[2]) end
            if m[2]<=keep then
                if d.clean~=c.get().clean then c.commit(d) end
                return
            end
            d.held=(d.held or 0)+m[2]-keep
            local id=nextId()
            if not begin(d,"moneyReset",{id=id,before=m,sweep=true}) then return end
            c.flight({id=id,kind="sweep",nextData=d,amount=m[2]-keep})
            later(id,60000)
            local ok,sent=pcall(vh.emit,"hardmode:money:request",{id,m[1],m[2],m[3],2,keep})
            if not ok then return uncertain() end
            if not sent then settle(strip(c.copy())) end
        end)
    end
    -- Buying a place with clean money: BuckMe pays all of it, if it has the price and the dollar the account keeps.
    -- Otherwise other() runs instead (the bag and wallet, or a message).
    function E.buckPay(d,cost,message,other)
        if not money or not whole(cost) or cost<=0 or c.locked() or c.flight() or E.active() or reading then return other() end
        readMoney(function(m)
            if not m or m[2]<=cost or c.locked() or c.flight() or E.active() then return other() end
            local clean=math.max(0,math.min(d.clean or 0,m[2])-cost)
            d.clean=clean>0 and clean or nil
            local id=nextId()
            if not begin(d,"moneyReset",{id=id,before=m,spend=cost}) then return end
            c.flight({id=id,kind="buck",nextData=d,amount=cost,message=message})
            later(id,60000)
            local ok,sent=pcall(vh.emit,"hardmode:money:request",{id,m[1],m[2],m[3],2,m[2]-cost})
            if not ok then return uncertain() end
            if not sent then settle(strip(c.copy())) note("BuckMe could not be reached. Nothing was bought.") end
        end)
    end
    -- Laundering: a business turns cash from a stash into BuckMe money, in game time. Its batches are in p.washes.
    -- What a business earned itself is clean already and is never laundered.
    -- d.clean is how much of BuckMe is clean. The sweep above leaves that much alone.
    local BATCHES,LEAST=3,1000
    local DAY=86400
    local function clock()
        local ok,t=pcall(c.native,"CLOCK::VI_GET_CLOCK_EPOCH_SECONDS")
        return ok and whole(t) and t>0 and t or nil
    end
    E.clock=clock
    local washTimes={[24]="1 day",[12]="12 hours",[6]="6 hours"}
    local function washHours() local h=vh.store.get("washHours",24) return washTimes[h] and h or 24 end
    function E.washTime(change)
        if change then vh.store.set("washHours",({[24]=12,[12]=6,[6]=24})[washHours()]) end
        return washTimes[washHours()]
    end
    -- Somebody drives the cash from the stash to the business: 5 percent, at least $50. The business keeps 10 percent.
    local function moveCost(n) return math.max(50,n//20) end
    local function washPay(n) return n-n//10-moveCost(n) end
    local function washLimit(p) return math.max(5000,p.paid or 0) end
    local function wait(left) return left==0 and "Now" or left<3600 and math.ceil(left/60).." min" or math.ceil(left/3600).." h" end
    local function shop(d,id) for i,x in ipairs(d.properties) do if x.id==id and x.paid and c.business(x) then return x,i end end end
    function E.washRows(i)
        local p=c.get().properties[i]
        local now=clock()
        if not p or not p.paid or not now then return {} end
        local out={}
        for _,w in ipairs(p.washes or {}) do
            out[#out+1]={title="Laundering "..dollars(w.amount),sub=dollars(w.pay).." goes to BuckMe when done",right=wait(math.min(DAY,math.max(0,w.ready-now))),go=function() end}
        end
        if #out>=BATCHES then return out end
        if #E.washFrom(p.id)==0 then out[#out+1]={title="Launder cash",sub="Store at least "..dollars(LEAST).." in a stash first",right="Up to "..dollars(washLimit(p)),go=function() end}
        else out[#out+1]={title=#out==0 and "Launder cash" or "Launder more cash",sub="Pick a stash, then how much",right="Up to "..dollars(washLimit(p)),page="washfrom"} end
        return out
    end
    -- The stashes a business can launder from, fullest first
    function E.washFrom(id)
        local out={}
        local d=c.get()
        if not shop(d,id) then return out end
        for i,x in ipairs(d.properties) do if not c.business(x) and x.balance>=LEAST then out[#out+1]={id=x.id,name=c.name(i),balance=x.balance} end end
        table.sort(out,function(a,b) if a.balance~=b.balance then return a.balance>b.balance end return a.id<b.id end)
        return out
    end
    -- What can be laundered from that stash: name, least, most, time, pay(n). Nil when it can't be done now
    function E.washDeal(id,from)
        local p=shop(c.get(),id)
        if not p or #(p.washes or {})>=BATCHES or not clock() then return end
        for _,x in ipairs(E.washFrom(id)) do if x.id==from then
            return {name=x.name,least=LEAST,most=math.min(washLimit(p),x.balance),time=washTimes[washHours()],pay=washPay,move=moveCost}
        end end
    end
    function E.wash(id,from,n)
        if c.locked() or c.flight() or E.active() then return note("The stash is busy. Try again in a moment.") end
        local now=clock()
        if not now then return note("The game's clock could not be read.") end
        local deal=E.washDeal(id,from)
        if not deal or not whole(n) or n<deal.least or n>deal.most then return note("That can't be laundered here now.") end
        local d=c.copy()
        local p,at=shop(d,id)
        for _,x in ipairs(d.properties) do if x.id==from then x.balance=x.balance-n end end
        p.washes=p.washes or {}
        p.washes[#p.washes+1]={amount=n,pay=washPay(n),ready=now+washHours()*3600}
        if c.commit(d) then c.success("Laundering "..dollars(n).." at "..c.name(at)..". "..dollars(washPay(n)).." goes to BuckMe in "..washTimes[washHours()].." of game time.") return true end
    end
    function E.banks() return money end
    -- Clean money to BuckMe right now. take(d) removes it from the copy and says how much. other(): BuckMe can't be read.
    function E.collect(i,take,other)
        if c.locked() or c.flight() or E.active() or reading then return note("The stash is busy. Try again in a moment.") end
        if c.native("PLAYER::IS_PLAYER_ONLINE") then return note("Offline story mode only.") end
        readMoney(function(m)
            if not m then return other() end
            if c.locked() or c.flight() or E.active() then return end
            local d=c.copy()
            local n=take(d)
            if not n then return end
            d.clean=math.min(d.clean or 0,m[2])+n
            local req=nextId()
            if not begin(d,"moneyReset",{id=req,before=m,deposit=n}) then return end
            c.flight({id=req,kind="launder",nextData=d,amount=n,name=c.name(i),collect=true})
            later(req,60000)
            local ok,sent=pcall(vh.emit,"hardmode:deposit:request",{req,m[1],m[2],m[3],n})
            if not ok then return uncertain() end
            if not sent then settle(strip(c.copy())) note("BuckMe could not be reached. The money is still there.") end
        end)
    end
    -- Heist money on its way, shown at the villa
    function E.payoutRows()
        local out,now={},clock()
        for _,x in ipairs(c.get().payouts or {}) do
            local left=now and math.min(DAY,math.max(0,x.ready-now))
            out[#out+1]={title="Heist money "..dollars(x.pay),sub="Goes to BuckMe, from "..x.name,
                right=not left and "" or left==0 and "Now" or left<3600 and math.ceil(left/60).." min" or math.ceil(left/3600).." h",go=function() end}
        end
        return out
    end
    local washWait,washTold=0,false
    function E.washTick()
        if vh.ticks()<washWait or not money or c.locked() or c.flight() or E.active() or reading then return end
        local now,id,batch
        for _,p in ipairs(c.get().properties) do for k,w in ipairs(p.washes or {}) do
            if not id then
                now=now or clock()
                if not now then return end
                if w.ready-now>DAY then -- the game's clock was set back: never longer than a day
                    local d=c.copy()
                    for _,x in ipairs(d.properties) do for _,y in ipairs(x.washes or {}) do y.ready=math.min(y.ready,now+DAY) end end
                    c.commit(d)
                    return
                end
                if now>=w.ready then id,batch=p.id,k end
            end
        end end
        local heist -- the first heist payout that is due, when no laundering is
        for k,x in ipairs(c.get().payouts or {}) do
            if not id and not heist then
                now=now or clock()
                if not now then return end
                if x.ready-now>DAY then -- the clock was set back
                    local d=c.copy()
                    d.payouts[k].ready=now+DAY
                    c.commit(d)
                    return
                end
                if now>=x.ready then heist=k end
            end
        end
        if not id and not heist then return end
        washWait=vh.ticks()+15000
        if c.native("PLAYER::IS_PLAYER_ONLINE") or not c.native("PLAYER::PLAYER_PED_ID") then return end
        readMoney(function(m)
            if not m or c.locked() or c.flight() or E.active() then return end
            local d=c.copy()
            local p,at
            for i,x in ipairs(d.properties) do if x.id==id then p,at=x,i end end
            local n,name
            if heist then
                local x=d.payouts and d.payouts[heist]
                if not x or x.ready>now then return end
                n,name=x.pay,x.name
                table.remove(d.payouts,heist)
                if not d.payouts[1] then d.payouts=nil end
            else
                local w=p and p.washes and p.washes[batch]
                if not w or w.ready>now then return end
                n,name=w.pay,c.name(at)
                table.remove(p.washes,batch)
                if not p.washes[1] then p.washes=nil end
            end
            d.clean=math.min(d.clean or 0,m[2])+n
            local req=nextId()
            if not begin(d,"moneyReset",{id=req,before=m,deposit=n}) then return end
            c.flight({id=req,kind="launder",nextData=d,amount=n,name=name,heist=heist~=nil})
            later(req,60000)
            local ok,sent=pcall(vh.emit,"hardmode:deposit:request",{req,m[1],m[2],m[3],n})
            if not ok then return uncertain() end
            if not sent then settle(strip(c.copy())) end
        end)
    end
    vh.on("hardmode:money:result",function(_,v)
        local f=c.flight()
        if f and f.kind=="launder" and type(v)=="table" and v[1]==f.id then
            if v[2]==1 then
                if settle(f.nextData) then washTold=false c.success(f.collect and "Collected "..dollars(f.amount).." from "..f.name.." into your BuckMe." or f.heist and dollars(f.amount).." from "..f.name.." is in your BuckMe." or dollars(f.amount).." laundered at "..f.name.." into BuckMe.") end
            elseif v[2]==0 and f.collect then
                if settle(strip(c.copy())) then note("BuckMe didn't take it. The money is still at "..f.name..".") end
            elseif v[2]==0 then
                washWait=vh.ticks()+120000
                if settle(strip(c.copy())) and not washTold then washTold=true note("BuckMe hasn't taken "..dollars(f.amount).." yet. Retrying.") end
            else uncertain() E.fix() end
            return
        end
        if f and f.kind=="buck" and type(v)=="table" and v[1]==f.id then
            if v[2]==1 then
                if settle(f.nextData) then c.success(f.message.." with BuckMe") end
            elseif v[2]==0 then
                if settle(strip(c.copy())) then note("BuckMe refused the payment. Nothing was bought.") end
            else uncertain() E.fix() end
            return
        end
        if f and f.kind=="sweep" and type(v)=="table" and v[1]==f.id then
            if v[2]==1 then
                if settle(f.nextData) then note(dollars(f.amount).." from BuckMe is waiting at your stash.") end
            elseif v[2]==0 then settle(strip(c.copy()))
            else uncertain() E.fix() end
            return
        end
        if not f or f.kind~="reset" or type(v)~="table" or v[1]~=f.id then return end
        if v[2]==1 then
            if settle(f.nextData) then c.career() c.success("New career started.") end
        elseif v[2]==0 then
            if settle(strip(c.copy())) then note("Money reset was refused. Nothing was changed.") end
        elseif v[2]==3 then
            if settle(strip(c.copy())) then note("Money reset stopped partway. Stash kept. Run it again to finish.") end
        else uncertain() end
    end)

    -- Drawing ------------------------------------------------------------------
    local function box(title,text,colour)
        UI.box(0.22,0.80,0.56,0.093,0x101A21ED)
        UI.title(title,0.23,0.811,0.020,colour or 0xFFD05AFF)
        UI.text(text,0.23,0.849,0.019,0xFFFFFFFF)
    end
    function E.frame(pos,ped)
        if ask then
            if key("Q") then ask=nil return true end
            local m=ask.money
            if not m then box("HARD RESET","Reading your accounts...   [Q] Cancel",0xFF6168FF) return true end
            local what="Wallet "..dollars(m[1])..", BuckMe "..dollars(m[2])..(savingsOn and ", Savings "..dollars(m[3]) or "")..(ask.career and ", stash cash and ALL your properties" or " and all stash cash")
            if ask.step==1 then
                box((ask.career and "NEW CAREER   |   " or "HARD RESET   |   ")..what,"Wipe all of this?   [Y] Continue   [Q] Cancel",0xFF6168FF)
                if key("Y") then ask.step=2 end
            else
                box("HARD RESET   |   This cannot be undone","[Y] Wipe it all now   [Q] Cancel",0xFF6168FF)
                if key("Y") then local career=ask.career ask=nil doReset(m,career) end
            end
            return true
        end
        if haul then
            local h=haul
            if h.to.valid and not h.to.valid() then haul=nil note("Pickup unavailable. Nothing was taken.") return true end
            if key("Q") or (pos.x-h.x)^2+(pos.y-h.y)^2+(pos.z-h.z)^2>9 or c.native("PED::IS_PED_IN_ANY_VEHICLE",ped,false,false,false) then haul=nil return true end
            if not h.take then box("STASH YOUR LOOT   |   "..h.to.name,"Reading your backpack...   [Q] Cancel") return true end
            if h.units==0 then
                box("NEW KIND OF LOOT   |   "..h.odd.." items have no price yet","Type what the game says your bag is worth   [T] Type it   [Q] Cancel")
                if key("T") then teach(h) end
                return true
            end
            if h.odd>0 and key("T") then teach(h) return true end
            box((h.to.receipt and h.to.receipt(h.value) or "STASH YOUR LOOT   |   "..h.units.." items become "..dollars(h.value))..(h.left>0 and "   |   "..h.left.." won't fit" or "")..(h.odd>0 and "   |   "..h.odd.." have no price, [T] set it" or ""),
                h.bundle and "Deposit the WHOLE BAG permanently?   [Y] Yes   [Q] Cancel" or "The items are gone for good. Turn them into stash cash?   [Y] Yes   [Q] Cancel")
            if key("Y") then haul=nil putAway(h) end
            return true
        end
        if not stage then return false end
        if key("Q") or (pos.x-stage.x)^2+(pos.y-stage.y)^2+(pos.z-stage.z)^2>9
            or c.native("PED::IS_PED_IN_ANY_VEHICLE",ped,false,false,false) then stage=nil return true end
        local q=stage.quote
        local title=stage.buy.name.."   |   "..dollars(stage.buy.price)
        if not q then box(title,"Reading the bag...   [Q] Cancel") return true end
        local text=(q.bundle and "WHOLE BAG "..dollars(q.loot) or q.loot>0 and "Take "..stage.units.." items worth "..dollars(q.loot) or "Use loot credit only")
            .."   Credit "..dollars(stage.credit).." > "..dollars(q.creditAfter).."   [Y] Pay   [Q] Cancel"
        box(title,text)
        if key("Y") then local s=stage stage=nil pay(s) end
        return true
    end

    -- Repair -------------------------------------------------------------------
    function E.recover(j) journal=j stage,ask,haul=nil,nil,nil end
    -- The state that belongs to a loaded game save. It also ends a transfer that was cut off.
    function E.restore(d) stage,ask,haul,bagNeed,reading=nil,nil,nil,nil,nil return settle(strip(d)) end
    function E.lockText()
        return journal and "Stash locked: unfinished transfer. Mod menu > Lua mods > Dirty Money > Tools > Fix unfinished transfer"
            or "Stash locked: saving failed. Check save.json, then reload the mod"
    end
    local function old() return strip(clone(journal)) end
    local function finish(d,text)
        if not pcall(c.valid,d) then return note("That record is damaged. Nothing was changed.") end
        if settle(d) then note(text) end
    end
    local function decide(verdict,value)
        if not journal then return end
        if verdict=="new" then finish(clone(journal.pending),"Fixed: the transfer had gone through.")
        elseif verdict=="old" then finish(old(),"Fixed: the transfer had not happened.")
        elseif verdict=="part" then
            local d=old()
            d.lootCredit=(d.lootCredit or 0)+value
            finish(d,"Fixed: "..dollars(value).." of loot was taken and is now loot credit.")
        else note("Can't tell what happened. Choose new or old balances below.") end
    end
    function E.fix()
        if not journal then return note("Nothing to fix.") end
        local w,l,m=journal.walletTransfer,journal.lootTransfer,journal.moneyReset
        if w then
            local ok,cash=pcall(c.cash)
            if not ok or not whole(cash) then return note("Wallet unavailable. Load your save first.") end
            decide(cash==w.after and "new" or cash==w.before and "old" or nil)
        elseif m then
            readMoney(function(now)
                if not now then return note("Your accounts could not be read. Load your save first.") end
                if not journal then return end
                local b=m.before
                if m.spend then return decide(now[2]==b[2]-m.spend and "new" or now[2]==b[2] and "old" or nil) end
                if m.deposit then return decide(now[2]==b[2]+m.deposit and "new" or now[2]==b[2] and "old" or nil) end
                if m.sweep then
                    local d=old()
                    d.held=(d.held or 0)+math.max(0,b[2]-now[2])
                    return finish(d,"Fixed: "..dollars(math.max(0,b[2]-now[2])).." from BuckMe is waiting at your stash.")
                end
                local goal={0,math.min(b[2],1),m.savings and math.min(b[3],1) or b[3]}
                local function is(x) return now[1]==x[1] and now[2]==x[2] and now[3]==x[3] end
                -- Only part of it went: keep the stash, and the reset can simply be run again.
                if is(goal) then decide("new") elseif is(b) then decide("old")
                else finish(old(),"Fixed: the reset had not finished. Stash kept. Run it again.") end
            end)
        elseif l then
            local id=nextId()
            bagNeed=id
            note("Checking the bag...")
            vh.after(15000,function() if bagNeed==id then bagNeed=nil note("The bag could not be read. Is Bag Pay on?") end end)
            vh.emit("hardmode:loot:read",{id=id})
        else decide(nil) end
    end
    vh.on("hardmode:loot:bag",function(_,v)
        if type(v)=="table" and haul and not haul.take and v.id==haul.id then return readHaul(v) end
        if type(v)~="table" or not bagNeed or v.id~=bagNeed then return end
        bagNeed=nil
        if not journal or not journal.lootTransfer then return end
        if not v.ok and tostring(v.why):find("No carried",1,true) then
            local all=true
            for _,s in ipairs(journal.lootTransfer.stacks) do if s.take~=s.qty then all=false end end
            if all then return note("Your bag is gone. If it disappeared when it was emptied, choose: It went through.") end
        end
        if not v.ok then return note("Can't check the bag: "..tostring(v.why)) end
        local have,known={},{}
        for _,s in ipairs(v.stacks or {}) do have[s.id]=s.qty end
        for _,s in ipairs(journal.lootTransfer.stacks) do known[s.id]=true end
        for id in pairs(have) do if not known[id] then return decide(nil) end end
        local ok,verdict,value=pcall(partial,journal.lootTransfer.stacks,function(s) return have[s.id] or 0 end)
        if ok and verdict=="unpriced" then
            local total=journal.lootTransfer.bundleTotal
            local rest=0
            for _,s in ipairs(v.stacks) do
                if not whole(s.each) or s.each==0 then
                    if not bundleValid(v.stacks,v.bundle) then return note("Enter the remaining bag value in Bag Pay, then check again.") end
                    rest=v.bundle
                    break
                end
                rest=rest+s.qty*s.each
            end
            if not whole(total) or rest<=0 or total-rest<=value then return decide(nil) end
            verdict,value="part",total-rest
        end
        decide(ok and verdict or nil,value)
    end)
    local function twice(page,label,fn)
        local armed=false
        page:action(label,function()
            if not journal then return note("Nothing to fix.") end
            if not armed then
                armed=true
                vh.after(8000,function() armed=false end)
                return note("Pick it again to confirm: "..label)
            end
            armed=false
            fn()
        end)
    end
    function E.pages(page,tools)
        local wipe=vh.page("Reset money")
        page:link("Reset money",wipe)
        wipe:action("Reset everything now",function() E.askReset() end)
        wipe:toggle("Include Family Savings",savingsOn,function(on) E.switch("savings",on==true) end)
        wipe:info("Empties wallet, BuckMe and stash cash. Asks twice first.")
        local start=vh.page("New career")
        page:link("New career",start)
        start:info("Start from nothing: $0, no properties, 2 slots, higher prices.")
        start:info("Your current stash is backed up first. Make a game save too.")
        start:action("Start a new career",function() E.askReset(true) end)
        start:toggle("Move BuckMe money to my stash",sweepOn,function(on) E.switch("sweep",on==true) end)
        page:toggle("Pay with bag loot",bagOn,function(on) E.switch("bag",on==true) end)
        local fix=vh.page("Fix unfinished transfer")
        tools:link("Fix unfinished transfer",fix)
        fix:action("Check the game and fix it",E.fix)
        twice(fix,"It went through: use new balances",function() decide("new") end)
        twice(fix,"It didn't happen: keep old balances",function() decide("old") end)
    end
    function E.status()
        return "Loot credit "..dollars(credit()).." | Bag payments "..(bagOn and (money and "on" or "on, plugin not connected") or "off")
    end
    return E
end
