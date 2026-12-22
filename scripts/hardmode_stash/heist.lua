-- Heists, for the planning board and the heist mods: what is paid and set up, the setup cost and the payout.
-- All of it lives in the same save as the cash, so an older game save brings both back together. Real dirty money:
-- the bag pays first, then the wallet, then the vault in the villa. A payout is in BuckMe WAIT game hours later (extras.lua sends it, like laundered money).
return function(h)
    local H={}
    local NAMES={truck=true,outfits=true,papers=true,buyer=true,spray=true,block=true,gang=true,guard=true,cars=true} -- quiet, then loud; cars: the two of the roadblock are there, its place is not
    local PLACE={truck="parked",spray="shop",block="road"} -- setups that keep a place, and its name in the save
    local marks,due={},nil -- waiting until no other payment is under way
    local MOST=1000000
    local WAIT,TELL=12,24 -- hours until the money is there; minutes until the buyer texts about it (24 are 2 real ones)
    local COOL=7200 -- seconds of real time after a heist before the next one can be paid for
    local function cooling() -- what is left of it. More than all of it: the PC's clock was moved, so it does not count
        local n=h.get().heistNext n=math.type(n)=="integer" and n-os.time() or 0
        return n>0 and n<=COOL and n or 0
    end
    local function villa(d) for _,p in ipairs((d or h.get()).properties or {}) do if p.id=="site:villa" then return p end end end
    local function state()
        local s=h.get().heist or {}
        local t={villa=villa()~=nil,paid=s.paid==true,way=s.paid and (s.way or "quiet") or nil,parked=s.parked,shop=s.shop,road=s.road,cash=(h.get().carry or 0)+(h.wallet() or 0)+(villa() and villa().balance or 0),busy=due~=nil or not h.idle(),wait=not s.paid and cooling() or 0}
        for k in pairs(NAMES) do t[k]=s[k]==true end
        for _,m in ipairs(marks) do t[m.name]=m.on if PLACE[m.name] then t[PLACE[m.name]]=m.on and m.place or nil end end
        return t
    end
    local function buy(cost,way) -- way: "loud", or the quiet one
        if math.type(cost)~="integer" or cost<1 or cost>MOST then return false,"bad cost" end
        if not villa() then return false,"no villa" end
        if due or marks[1] or not h.idle() then return false,"busy" end
        if (h.get().heist or {}).paid then return false,"paid" end
        if cooling()>0 then return false,"cooldown" end
        if state().cash<cost then return false,"cash" end
        local d=h.copy()
        d.heist={paid=true,way=way=="loud" and "loud" or nil}
        local vault=villa(d)
        local bag,wallet=d.carry or 0,h.wallet() or 0
        local rest=math.max(0,cost-bag-wallet)
        -- over $20,000 the wallet can't be changed: the vault steps in if it has enough
        if wallet>20000 and vault.balance>=cost-bag then rest=math.max(0,cost-bag) end
        vault.balance=vault.balance-rest -- saved in one step with the bag and the wallet
        h.pay(d,cost-rest,"Heist setup paid: "..h.dollars(cost)..(rest>0 and " ("..h.dollars(rest).." from the villa)" or ""))
        return true
    end
    local function mark(name,on,place)
        if not NAMES[name] then return false end
        if type(place)~="table" then place=nil end
        marks[#marks+1]={name=name,on=on==true,place=place}
        return true
    end
    local function win(amount,text,name)
        if math.type(amount)~="integer" or amount<0 or amount>MOST or due or not (h.get().heist or {}).paid then return false end
        due={amount=amount,text=tostring(text),name=type(name)=="string" and name or "the heist"}
        return true
    end
    local function drop() -- called off for good: the setup cost and all setups are gone
        if due or not h.idle() then return false,"busy" end
        if not (h.get().heist or {}).paid then return false,"not paid" end
        local d=h.copy()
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
            d.heist=nil -- all of it is used up
            d.heistNext=os.time()+COOL
            local now=h.clock()
            if not now then d.carry=(d.carry or 0)+due.amount text=text.." | No game clock: the cash is in your bag" -- never lost
            elseif due.amount>0 then d.payouts=type(d.payouts)=="table" and d.payouts or {} d.payouts[#d.payouts+1]={pay=due.amount,ready=now+WAIT*3600,tell=now+TELL*60,name=due.name} end
        end
        marks,due={},nil -- never twice, also when the save fails
        if h.commit(d) and text then h.success(text) end
    end
    function H.forget() marks,due={},nil vh.emit("heist:loaded",{}) end -- another save was loaded
    vh.exports.heist_state,vh.exports.heist_buy,vh.exports.heist_mark,vh.exports.heist_win,vh.exports.heist_drop=state,buy,mark,win,drop
    return H
end
