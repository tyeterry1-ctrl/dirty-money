-- Heists, for the planning board and the heist mods: what is paid and set up, the setup cost and the payout.
-- All of it lives in the same save as the cash, so an older game save brings both back together. Real dirty money:
-- the bag pays first, then the wallet, then the vault in the villa. A payout is in BuckMe WAIT game hours later (money.lua sends it, like laundered money).
return function(h)
    local H={}
    local NAMES={truck=true,outfits=true,papers=true,buyer=true,spray=true,block=true,gang=true,guard=true,cars=true} -- quiet, then loud; cars: the two of the roadblock are there, its place is not
    -- The cash truck: quiet, then loud. Its names only count while it is the one paid for, the others only while it is not.
    -- job in the save: "truck"; none is the car heist, as in every save from before
    local TRUCK={yard=true,tail=true,keys=true,tracker=true,suits=true,bombs=true,ride=true,cop=true,route=true} -- route: no setup, it only keeps which route and hiding place this heist has
    for k in pairs(TRUCK) do NAMES[k]=true end
    -- The bank job, both ways. open: whether the heist mod says it can be played at all. Until it says so: not paid for, not paid out
    local BANK,JOBS,open={scout=true,drill=true,gear=true,blast=true,tune=true,shift=true,dash=true},{truck=true,bank=true},false
    for k in pairs(BANK) do NAMES[k]=true end
    if vh.on then vh.on("heist:state",function(_,v) if type(v)=="table" then open=v.bank==true end end) end
    local PLACE={dash="car",ride="car",truck="parked",spray="shop",block="road",route="plan"} -- setups that keep a place, and its name in the save
    local marks,due={},nil -- waiting until no other payment is under way
    local MOST=1000000
    local WAIT,TELL=12,24 -- hours until the money is there; minutes until the buyer texts about it (24 are 2 real ones)
    local KEEP=200 -- heists in the history
    local COOL=7200 -- seconds of real time after a heist before the next one can be paid for
    local testing=vh.read_file and vh.read_file("test-keys.txt")~=nil -- no cooldown with this file in the folder: not in the release
    local function cooling() if testing then return 0 end -- what is left of it. More than all of it: the PC's clock was moved, so it does not count
        local n=h.get().heistNext n=math.type(n)=="integer" and n-os.time() or 0
        return n>0 and n<=COOL and n or 0
    end
    local function villa(d) for _,p in ipairs((d or h.get()).properties or {}) do if p.id=="site:villa" then return p end end end
    local function state()
        local s=h.get().heist or {}
        local t={villa=villa()~=nil,car=s.car,paid=s.paid==true,way=s.paid and (s.way or "quiet") or nil,job=s.paid and (JOBS[s.job] and s.job or "cars") or nil,parked=s.parked,plan=s.plan,last=h.get().truckLast,shop=s.shop,road=s.road,cash=(h.get().carry or 0)+(h.wallet() or 0)+(villa() and villa().balance or 0),busy=due~=nil or not h.idle(),wait=not s.paid and cooling() or 0}
        for k in pairs(NAMES) do t[k]=s[k]==true end
        for _,m in ipairs(marks) do t[m.name]=m.on if PLACE[m.name] then t[PLACE[m.name]]=m.on and m.place or nil end end
        return t
    end
    local function take(d,cost,text) -- the bag, then the wallet, then the villa
        local vault=villa(d)
        local bag,wallet=d.carry or 0,h.wallet() or 0
        local rest=math.max(0,cost-bag-wallet)
        -- over $20,000 the wallet can't be changed: the vault steps in if it has enough
        if wallet>20000 and vault and vault.balance>=cost-bag then rest=math.max(0,cost-bag) end
        if vault then vault.balance=vault.balance-rest end -- saved in one step with the bag and the wallet
        h.pay(d,cost-rest,text..h.dollars(cost)..(rest>0 and " ("..h.dollars(rest).." from the villa)" or ""))
    end
    local function buy(cost,way,job) -- way: "loud", or the quiet one; job: "truck", "bank", or the car heist
        if job=="bank" and not open then return false,"closed" end
        if math.type(cost)~="integer" or cost<1 or cost>MOST then return false,"bad cost" end
        if not villa() then return false,"no villa" end
        if due or marks[1] or not h.idle() then return false,"busy" end
        if (h.get().heist or {}).paid then return false,"paid" end
        if cooling()>0 then return false,"cooldown" end
        if state().cash<cost then return false,"cash" end
        local d=h.copy()
        d.heist={paid=true,way=way=="loud" and "loud" or nil,job=JOBS[job] and job or nil}
        take(d,cost,"Heist setup paid: ")
        return true
    end
    local function spend(cost,text) -- something small for a heist
        if math.type(cost)~="integer" or cost<1 or cost>MOST then return false,"bad cost" end
        if due or marks[1] or not h.idle() then return false,"busy" end
        if state().cash<cost then return false,"cash" end
        take(h.copy(),cost,tostring(text)..": ")
        return true
    end
    local function mark(name,on,place)
        if not NAMES[name] then return false end
        local s=h.get().heist or {}
        local of=TRUCK[name] and "truck" or BANK[name] and "bank" or nil
        if s.paid and of~=(JOBS[s.job] and s.job or nil) or of and not s.paid then return false end
        if type(place)~="table" then place=nil end
        marks[#marks+1]={name=name,on=on==true,place=place}
        return true
    end
    local function win(amount,text,name,job,info) -- info: {seen, find}, for the history; job: only while this one is the heist that was paid for
        if job and (h.get().heist or {}).job~=job then return false end
        if (h.get().heist or {}).job=="bank" and (job~="bank" or not open) then return false,"closed" end
        if math.type(amount)~="integer" or amount<0 or amount>MOST or due or not (h.get().heist or {}).paid then return false end
        due={amount=amount,text=tostring(text),name=type(name)=="string" and name or "the heist",info=type(info)=="table" and info or {}}
        return true
    end
    local function drop() -- called off for good: the setup cost and all setups are gone
        if due or not h.idle() then return false,"busy" end
        if not (h.get().heist or {}).paid then return false,"not paid" end
        local d=h.copy()
        d.truckLast=state().plan or d.truckLast -- the next one goes another way
        d.heist=nil marks={}
        if not h.commit(d) then return false,"not saved" end
        h.success("Heist cancelled. The setup money is gone.")
        return true
    end
    function H.tick()
        if not (due or marks[1]) or not h.idle() then return end
        local d=h.copy()
        d.heist=type(d.heist)=="table" and d.heist or {}
        for _,m in ipairs(marks) do
            d.heist[m.name]=m.on or nil
            if PLACE[m.name] then d.heist[PLACE[m.name]]=m.on and m.place or nil end
        end
        local text=due and due.text
        if due then
            d.heists=type(d.heists)=="table" and d.heists or {}
            d.heists[#d.heists+1]={name=due.name,job=JOBS[d.heist.job] and d.heist.job or "cars",way=d.heist.way=="loud" and "loud" or "quiet",pay=due.amount,seen=due.info.seen==true,find=type(due.info.find)=="string" and due.info.find or nil,at=os.time()}
            if #d.heists>KEEP then table.remove(d.heists,1) end
            d.truckLast=d.heist.plan or d.truckLast -- the next one goes another way
            d.heist=nil -- all of it is used up
            d.heistNext=os.time()+COOL
            local now=h.clock()
            if not now then d.carry=(d.carry or 0)+due.amount text=text.." | No game clock: the cash is in your bag" -- never lost
            elseif due.amount>0 then d.payouts=type(d.payouts)=="table" and d.payouts or {} d.payouts[#d.payouts+1]={pay=due.amount,ready=now+WAIT*3600,tell=now+TELL*60,name=due.name} end
        end
        marks,due={},nil -- never twice, also when the save fails
        if h.commit(d) and text then h.success(text) end
    end
    -- The history page of the phone app. summary: only the line that opens it, nil when there is nothing to show yet
    local function title(x) return x.job=="cars" and "Car heist: "..x.name:gsub("^the ","") or x.name:gsub("^the ",""):gsub("^%l",string.upper) end
    local function day(x) return os.date and os.date("%d %b",x.at) or "" end
    local function best(test) local b for _,x in ipairs(h.get().heists or {}) do if test(x) and (not b or x.pay>=b.pay) then b=x end end return b end
    local function clean(x) return x.way=="quiet" and not x.seen end
    function H.summary()
        local n=#(h.get().heists or {})
        if n==0 and not villa() then return end
        return {title="Heist history",sub=n==0 and "Nothing here yet" or n.." done, best "..h.dollars(best(function() return true end).pay),right=">"}
    end
    function H.rows()
        local list,out,none,total=h.get().heists or {},{},function() end,0
        local top,tidy=best(function() return true end),best(clean)
        if top then out[1]={title="Best payout",sub=(title(top))..", "..day(top),right=h.dollars(top.pay),dot=0xD9A520FF,go=none} end
        if tidy then out[#out+1]={title="Cleanest job",sub=(title(tidy))..", nobody saw you",right=h.dollars(tidy.pay),dot=0x78C850FF,go=none} end
        for i=#list,1,-1 do local x=list[i] total=total+x.pay
            out[#out+1]={title=(title(x)),sub=day(x)..", "..(x.way=="loud" and "loud" or x.seen and "quiet, seen" or "quiet, unseen")..(x.find and ", "..x.find or ""),right=h.dollars(x.pay),go=none}
        end
        if #list==0 then out[1]={title="No heists yet",sub="Plan one on the board in your villa",go=none} end
        return out,{title="Heist history",sub=#list==0 and "Every heist you finish is kept here" or #list..(#list==1 and " heist, " or " heists, ")..h.dollars(total).." in total"}
    end
    function H.forget() marks,due={},nil vh.emit("heist:loaded",{}) end -- another save was loaded
    vh.exports.heist_state,vh.exports.heist_buy,vh.exports.heist_mark,vh.exports.heist_win,vh.exports.heist_drop,vh.exports.heist_spend=state,buy,mark,win,drop,spend
    return H
end
