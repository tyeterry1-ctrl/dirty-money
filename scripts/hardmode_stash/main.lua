require("controller") -- first: prompts for the controller
UI=require("hud") UI.markers("DM_GOAL_GANGS")
local native, key, note = vh.native, vh.key_pressed, vh.notify
local cfg, data, menu, previous
local function uint(x)
    return math.type(x) == "integer" and x >= 0
end
local function valid(d)
    assert(type(d)=="table" and uint(d.totalEarned) and uint(d.resetCount) and type(d.properties)=="table")
    for _,k in ipairs({"lootCredit","carry","held","slots","clean"}) do assert(d[k]==nil or uint(d[k])) end
    assert(d.career==nil or type(d.career)=="boolean")
    if type(d.heist)~="table" then d.heist=nil end
    if not uint(d.heistNext) then d.heistNext=nil end
    -- Heist money on its way to BuckMe: {pay, ready (game clock), name}
    local coming={}
    for _,x in ipairs(type(d.payouts)=="table" and d.payouts or {}) do if type(x)=="table" and uint(x.pay) and x.pay>0 and uint(x.ready) and type(x.name)=="string" and (x.tell==nil or uint(x.tell)) then coming[#coming+1]=x end end
    d.payouts=coming[1] and coming or nil
    -- Finished heists, for the app: {name, job, way, pay, seen, find, at}
    local done={}
    for _,x in ipairs(type(d.heists)=="table" and d.heists or {}) do if type(x)=="table" and uint(x.pay) and uint(x.at) and type(x.name)=="string" and (x.find==nil or type(x.find)=="string") then done[#done+1]=x end end
    d.heists=done[1] and done or nil
    d.visited = d.visited or {}
    assert(type(d.visited)=="table")
    local ids, count = {}, 0
    for i,p in pairs(d.properties) do
        assert(uint(i) and i>0 and type(p.id)=="string" and not ids[p.id] and uint(p.balance))
        for j=1,3 do assert(type(p.coords[j])=="number" and math.abs(p.coords[j])<math.huge) end
        -- Batches being laundered here. Up to 0.43.1 there was one, in p.wash
        if p.wash~=nil then assert(type(p.wash)=="table" and p.washes==nil) p.washes,p.wash={p.wash},nil end
        assert(p.washes==nil or type(p.washes)=="table" and #p.washes>0)
        for _,w in ipairs(p.washes or {}) do assert(type(w)=="table" and uint(w.amount) and uint(w.pay) and uint(w.ready) and w.pay<=w.amount) end
        ids[p.id], d.visited[p.id], count = true,true,count+1
    end
    for i=1,count do assert(d.properties[i]) end
    return d
end
local function write(d)
    local s = vh.json.encode(d)
    vh.write_file("save.json",s)
    assert(vh.read_file("save.json")==s)
    -- The backup only ever holds a settled state, never a pending one.
    if not d.pending then pcall(vh.write_file,"save.bak.json",s) end
end
local locked = false
local extras
local heists -- heist_money.lua, for the history in the app
local gangs -- gangs.lua; nil when it could not start, and everything else goes on without it
-- Hand whatever pending record is on disk to the repair page.
local function repair()
    local ok,j=pcall(function() return vh.json.decode(vh.read_file("save.json")) end)
    if extras and ok and type(j)=="table" and type(j.pending)=="table" then extras.recover(j) end
end
local function commit(nextData, action)
    -- Leave a recovery record if the game changes but the final write fails.
    if action then
        local pending = vh.json.decode(vh.json.encode(data))
        pending.pending = nextData
        if not pcall(write,pending) then
            locked=true
            return note("Save failed. Game unchanged. Check save.json.")
        end
        local ok,done = pcall(action)
        if not ok or type(done)~="boolean" then
            locked=true
            repair()
            return note("Game result unknown. Check pending save.")
        end
        if not done then
            locked=not pcall(write,data)
            note("Game rejected the change.")
            return false
        end
    end
    if not pcall(write,nextData) then
        locked=true
        note("Save failed. Check save.json before continuing.")
        return false
    end
    data=nextData
    return true
end
local function copy() return vh.json.decode(vh.json.encode(data)) end
local function success(s)
    note(s)
    if cfg.soundEnabled then pcall(vh.audio.play,"stash.wav") end
end
local inspectCash
-- A new career starts with 2 places; older saves keep the limit from settings.json.
local function maxSlots() return data.slots or cfg.maxProperties end
-- Stash houses are free to keep: only businesses and homes use a slot.
local function usedSlots(d) local n=0 for _,p in ipairs(d.properties) do if not p.garage then n=n+1 end end return n end
local goals -- goals.lua; nil when it could not start
local slotPrices={10000,25000,50000,75000,100000,150000}
local function slotPrice() return slotPrices[maxSlots()-1] end
local function garageCost() return data.career and 1250 or 250 end
local function capacityOf(p)
    local cap=p.garage and (data.career and 15000 or 5000) or p.capacity
    return gangs and gangs.cap(p,cap) or cap
end
-- What a business earns a minute before upgrades, and nil for anything else
-- In a career every business pays for itself in about 40 minutes, also one bought before that rule.
local PAYBACK=40
local function baseRate(p)
    local r=p.id=="345857" and (p.paid and p.paid>=25000 and 50 or 25) or p.rate
    return r and data.career and uint(p.paid) and math.max(r,p.paid//PAYBACK) or r
end
local function rateOf(p) local b=baseRate(p) return b and gangs and gangs.rate(p,b) or b end
local function storeOf(p) local cap=p.capacity or (data.career and 45000 or 15000) return gangs and gangs.cap(p,cap) or cap end
-- Writes an entity handle into a 16-byte buffer, for the natives that want its address
local function handle(e,ref)
    local a,b=tostring(e):gsub("0[xX]",""):match("(%x+)%W+(%x+)%W*$")
    if not a or #a>16 or #b>16 then return false end
    a,b=("0"):rep(16-#a)..a,("0"):rep(16-#b)..b
    for i,s in ipairs({a,b}) do ref:set_u32(i*8-8,tonumber(s:sub(9),16)) ref:set_u32(i*8-4,tonumber(s:sub(1,8),16)) end
    return true
end
local ready,flight,heartbeat=false,nil,0
local function uncertain()
    flight=nil
    locked=true
    repair()
    note("Result uncertain. Stash locked. Use Tools > Fix unfinished transfer in the mod menu.")
end
-- instead: what to do when the wallet could not be changed and nothing was lost
local function sendWallet(d,w,delta,message,instead)
    if native("PLAYER::IS_PLAYER_ONLINE") or w>20000 or not ready then
        return note("Wallet unavailable. Use offline story mode.")
    end
    local id=(vh.kept("walletSequence") or 0)+1
    vh.keep("walletSequence",id)
    local journal=copy()
    journal.pending=d
    journal.walletTransfer={id=id,before=w,after=w-delta}
    if not pcall(write,journal) then
        locked=true
        return note("Save failed. Wallet unchanged.")
    end
    flight={id=id,nextData=d,target=w-delta,delta=delta,message=message,instead=instead}
    local ok,sent=pcall(vh.emit,"hardmode:wallet:request",{id,w,w-delta})
    if not ok then return uncertain() end
    if not sent then
        flight=nil
        locked=not pcall(write,data)
        if instead and not locked then return instead() end
        return note("Wallet request could not be queued.")
    end
    vh.after(10000,function()
        if flight and flight.id==id then uncertain() end
    end)
end
-- The carried bag pays first, the wallet covers the rest. Both are settled in one journalled step.
local function pay(d,cost,message)
    local bag=data.carry or 0
    local rest=math.max(0,cost-bag)
    d.carry=bag-(cost-rest)
    if rest==0 then
        if commit(d) then success(message) end
        return
    end
    local ok,w=pcall(inspectCash)
    if not ok or not uint(w) then return note("Wallet unavailable.") end
    if w<rest then return note(("You need $%d more."):format(rest-w)) end
    sendWallet(d,w,rest,message)
end
-- Buying a place: clean money from BuckMe first, if it has enough. Then the bag and wallet as always.
local function payPlace(d,cost,message)
    extras.buckPay(d,cost,message,function() pay(d,cost,message) end)
end
-- A slot: BuckMe first too, then the bag and wallet
local function paySlot(d,cost)
    extras.buckPay(d,cost,"You can now own "..d.slots.." places.",function()
        if cost>(data.carry or 0) and not ready then return note("Waiting for the wallet.") end
        pay(d,cost,"You can now own "..d.slots.." places.")
    end)
end
-- Pays the player into the wallet. If that can't take it (not ready, or over $20,000) the money goes into the bag.
local function earn(apply,amount,message)
    local d=copy()
    apply(d)
    local function bag()
        local b=copy()
        apply(b)
        b.carry=(b.carry or 0)+amount
        if commit(b) then success(message.." | In your bag (wallet full)") end
    end
    local ok,w=pcall(inspectCash)
    if not ready or not ok or not uint(w) or w+amount>20000 then return bag() end
    sendWallet(d,w,-amount,message,bag)
end
-- Puts money from place i into the carried bag.
-- amount: how much to take; nil takes it all. The bag has no limit, so a full wallet doesn't matter.
local function pickUp(i,held,amount)
    local d=copy()
    local n=held and (d.held or 0) or d.properties[i].balance
    if amount then n=math.min(n,amount) end
    if n<=0 then return note("Nothing to pick up.") end
    if held then d.held=d.held-n else d.properties[i].balance=d.properties[i].balance-n end
    if goals and not held and baseRate(data.properties[i]) then goals.bump(d,"took",n) end
    d.carry=(d.carry or 0)+n
    if commit(d) then success(("Picked up $%d."):format(n)) end
end
-- What a business earned is clean: it goes to BuckMe, not into the bag. Without the plugin for that: the bag, as before.
local function collect(i)
    local p=data.properties[i]
    if p.balance<=0 then return note("Nothing to collect yet.") end
    if not extras.banks() then return pickUp(i) end
    local id=p.id
    extras.collect(i,function(d)
        for _,x in ipairs(d.properties) do if x.id==id and x.balance>0 then
            local n=x.balance
            x.balance=0
            if goals then goals.bump(d,"took",n) end
            return n
        end end
    end,function() note("BuckMe can't be reached, so it went in your bag.") pickUp(i) end)
end
local function dropOff(i)
    local d=copy()
    local p=d.properties[i]
    local cap=capacityOf(p)
    local n=math.min(d.carry or 0,cap and cap-p.balance or math.huge)
    if n<=0 then return note((d.carry or 0)==0 and "You aren't carrying any cash." or "Storage full.") end
    p.balance,d.carry=p.balance+n,d.carry-n
    if commit(d) then success(("Dropped off $%d."):format(n)) end
end
local function walletResult(_,v)
    local tx=flight
    if not tx or tx.kind or type(v)~="table" or v[1]~=tx.id then return end
    if v[2]==0 then
        flight=nil
        locked=not pcall(write,data)
        if tx.instead and not locked then return tx.instead() end
        return note("Wallet rejected transfer. Check ViceHook.log.")
    end
    local ok,actual=pcall(inspectCash)
    if v[2]~=1 or not ok or actual~=tx.target then return uncertain() end
    if not pcall(write,tx.nextData) then return uncertain() end
    data,flight=tx.nextData,nil
    success((tx.message or ((tx.delta>0 and "Deposited $" or "Withdrew $")..math.abs(tx.delta))).." | Wallet $"..actual)
end
local function transfer(i,deposit,amount)
    if not uint(amount) or amount==0 then return note("Enter whole dollars above zero.") end
    local api=vh.import("hardmode_game")
    local reader=inspectCash
    if api then reader=api.wallet end
    local ok,w=pcall(reader)
    if not ok or not uint(w) then return note("Wallet unavailable.") end
    local d=copy()
    local p=d.properties[i]
    local cap=capacityOf(p)
    local space=cap and cap-p.balance or w
    if deposit and cap and space<=0 then return note("Storage full.") end
    local n=deposit and math.min(w,amount,space) or math.min(amount,p.balance,20000-w)
    if n<=0 then return note("No cash available or pocket full.") end
    local delta=deposit and n or -n
    p.balance=p.balance+delta
    if deposit then d.totalEarned=d.totalEarned+n end
    if p.balance<0 or d.totalEarned<0 then return note("Balance limit reached.") end
    if ready and not api then return sendWallet(d,w,delta) end
    if not api then
        return note(("Preview only: %s $%d | Cash $%d -> $%d | Stash $%d -> $%d"):format(
            deposit and "deposit" or "withdraw",n,w,w-delta,data.properties[i].balance,p.balance))
    end
    if commit(d,function()
        if api.wallet()~=w then return false end
        local changed=api.setWallet(w,w-delta)
        local actual=api.wallet()
        if changed==true and actual==w-delta then return true end
        if changed==false and actual==w then return false end
        error("Wallet update could not be confirmed")
    end) then
        success((deposit and "Deposited $" or "Withdrew $")..n)
    end
end
local function level(n)
    return n>=500000 and "Kingpin" or n>=100000 and "National" or
        n>=25000 and "Regional" or n>=5000 and "Local" or "Street"
end
local function rankName() return goals and data.career and goals.rank() or level(data.totalEarned) end
local function line(s,y)
    UI.text(s,0.227,y,0.022,0xFFFFFFFF)
end
local phoneOpen,phonePulse=false,0
local pin,pinned,stickHeld
local types={
    luxury={label="Luxury",colour=0xD1A2FFFF,tint="color_purple",style="safehouse",sprite="blip_location_bank",paint="purple"},
    stash={label="Stash house",colour=0xFF6168FF,tint="color_red",style="safehouse"},
    business={label="Business",colour=0xFFD05AFF,tint="color_gold",style="waypoint"}
}
local function category(p) return types[p.kind] or types.stash end
-- Existing GTA text keys. marker_name hashes raw strings as keys, not display text.
local categoryKeys={[types.business]=0x10170B53,[types.stash]=0x1E9157F6,[types.luxury]=0x6685ED43}
local placeKeys={
    neo=0x7BCE9D11,grime=0xC23300E3,["345857"]=0x52487483,["spin-t"]=0x69F52D9E,["spin-d"]=0x14D08AFA,waffle=0x10A83069,
    ["cafe-t"]=0xAC0EB327,["cafe-w"]=0x3EB14F60,["cafe-e"]=0x3EB14F60,["cafe-o"]=0x3EB14F60,
    boats=0x7DA1CE2E,marine=0x0C5970E0,eternity=0xFB39056D,borough=0x4F6038D0,
    southside=0x735AFFA3,seventh=0x1A31C7F5,persistence=0x95D1720A,bolt=0x19228492,
    wyatt=0x9BA1AEFE,vela=0x614FD9E8,bonita=0x9EB155FE,atlantic=0xB1D2DF11,
    station=0x70DDCD20,thompson=0x05ED16A9,fifteenth=0x42185437,pegassi=0x48312F2F,
    timbers=0x85091AD9,delrio=0x6EDEA84D,caledonia=0x5EEBE2FE,paradise=0xF9A969E8,shore=0xDB6118B4
}
-- Place names on the map unless the player chose the property type instead
local usePlaces=vh.kept("placeNames")
if usePlaces==nil then usePlaces=vh.store.get("placeNames",true)~=false end
local function namePin(h,kind,k)
    if not h or h==0 then return false end
    -- An icon name the game doesn't have shows nothing, and it never says so. This one is known to exist.
    if kind.sprite then pcall(vh.marker_sprite,h,kind.sprite) pcall(vh.marker_colour,h,kind.paint) end
    return vh.marker_name(h,(usePlaces and placeKeys[k]) or categoryKeys[kind])
end
local function tintPin(id,kind)
    local ok,accepted=pcall(native,"MAP::_0xB8122E322D15FD34",id,true,vh.joaat(kind.tint))
    return ok and accepted and accepted~=0
end
local selected,tilted,mouseHeld=1,false,false
local pendingRelease,xHeld,yHeld
local defaultNames={["573441"]="Gym",["83457"]="Neo Paloma A",["102657"]="Neo Paloma B"}
local function propertyName(i)
    local p=data.properties[i]
    return p.name or (cfg.propertyNames or {})[p.id] or defaultNames[p.id] or "Property "..i
end
local function editName(i)
    vh.ask_text("Property "..i.." name (16 characters)",propertyName(i),function(text)
        if locked or flight then return note("Stash busy. Try again later.") end
        text=text:match("^%s*(.-)%s*$")
        if #text<1 or #text>16 then return note("Use 1 to 16 characters.") end
        local nextData=copy()
        nextData.properties[i].name=text
        if commit(nextData) then note("Property renamed to "..text) end
    end)
end
local function setPin(i,refresh)
    if (i==pinned and not refresh) or not data.properties[i] then
        if pin then vh.marker_remove(pin) end
        pin,pinned=nil,nil
        return note("Stash pin cleared.")
    end
    local c=data.properties[i].coords
    local kind=category(data.properties[i])
    local nextPin=vh.marker_add({x=c[1],y=c[2],z=c[3]},kind.style)
    if not nextPin or nextPin==0 then return note("Could not place stash pin.") end
    namePin(nextPin,kind,data.properties[i].id:gsub("^%w+:",""))
    tintPin(nextPin,kind)
    if pin then vh.marker_remove(pin) end
    pin,pinned=nextPin,i
    note("Map pin: "..propertyName(i))
end
local function phoneFocus(_,state)
    if state==1 and not phoneOpen then
        pendingRelease=nil
        local pad=vh.pad() or {}
        xHeld,yHeld=pad.x,pad.y
        vh.log("Stash phone focused")
        stickHeld=(vh.pad() or {}).rs
        mouseHeld=(vh.mouse() or {}).left
        selected,tilted=pinned or 1,false
    end
    phoneOpen=state==1
    if not phoneOpen then pendingRelease=nil end
    phonePulse=phonePulse+1
    local pulse=phonePulse
    if phoneOpen then
        menu=nil
        vh.after(1500,function()
            if pulse==phonePulse then phoneOpen=false pendingRelease=nil end
        end)
    end
end
local function dollars(n)
    local digits=tostring(n):reverse():gsub("(%d%d%d)","%1,"):reverse():gsub("^,","")
    return "$"..digits
end
local function releaseRequest(i)
    local p=data.properties[i]
    return {index=i,id=p.id,name=propertyName(i),amount=p.balance}
end
local function releaseProperty(req)
    local i=req.index
    local p=data.properties[i]
    if p and p.washes then return note("Wait until the laundering there is done.") end
    if locked or flight or not p or p.id~=req.id or p.balance~=req.amount or propertyName(i)~=req.name then
        return note("Property changed. Review it again.")
    end
    local d=copy()
    table.remove(d.properties,i)
    d.visited[p.id]=nil
    if not commit(d) then return end
    if pinned==i then
        vh.marker_remove(pin)
        pin,pinned=nil,nil
    elseif pinned and pinned>i then pinned=pinned-1 end
    selected=math.max(1,math.min(i,#data.properties))
    note(("Released %s. Lost %s. %d/%d owned."):format(req.name,dollars(req.amount),usedSlots(data),maxSlots()))
end
local slotArmed=false
local function phonePanel(pos)
    vh.pad_skip()
    vh.block_input("E")
    local draw=vh.draw
    local mint,white,muted=0x78F1BDFF,0xF4FAF9FF,0xACC4C9FF
    local left,right,top=0.470,0.707,0.295
    local count,total=#data.properties,0
    local step=math.min(0.067,0.40/math.max(1,count))
    local pad,mouse=vh.pad() or {},vh.mouse()
    local pressX,pressY=pad.x and not xHeld,pad.y and not yHeld
    xHeld,yHeld=pad.x,pad.y
    if pendingRelease then
        local req=pendingRelease
        local onButtons=mouse and mouse.inside and mouse.x>=left and mouse.x<=right and mouse.y>=top+0.171 and mouse.y<=top+0.216
        local click=onButtons and mouse.left and not mouseHeld
        mouseHeld=mouse and mouse.left
        vh.block_input("mouse")
        vh.block_input("Y")
        vh.block_input("Q")
        draw.rect(left-0.015,top-0.013,right-left+0.030,0.252,0x0B191FFF)
        draw.text("Release this property?",left,top,0.024,white)
        draw.text(req.name,left,top+0.035,0.021,mint)
        draw.text("You will permanently lose",left,top+0.078,0.018,white)
        draw.text(dollars(req.amount).." in stash cash.",left,top+0.103,0.021,0xFF8585FF)
        draw.text("No payout. This cannot be undone.",left,top+0.137,0.016,muted)
        draw.rect(left,top+0.171,0.111,0.045,0x285148FF)
        draw.rect(right-0.111,top+0.171,0.111,0.045,0x913638FF)
        draw.text("Cancel [Q]",left+0.055,top+0.181,0.018,white,1)
        draw.text("Release [Y]",right-0.055,top+0.181,0.018,white,1)
        if onButtons then draw.rect(mouse.x-0.003,mouse.y-0.005,0.006,0.010,white) end
        if key("Q") or pad.b or (click and mouse.x<=left+0.111) then
            pendingRelease=nil
        elseif key("Y") or pressY or (click and mouse.x>=right-0.111) then
            pendingRelease=nil
            releaseProperty(req)
        end
        return
    end
    local axis=pad.ry or 0
    if count>0 and not tilted and math.abs(axis)>0.65 then
        selected=(selected-1+(axis<0 and 1 or -1))%count+1
        tilted=true
    elseif math.abs(axis)<0.35 then tilted=false end
    local hover
    if mouse and mouse.inside and mouse.x>=left and mouse.x<=right then
        local row=math.floor((mouse.y-top-0.121)/step)+1
        if row>=1 and row<=count then
            hover=row
            vh.block_input("mouse")
        end
    end
    local overRelease=hover and mouse.x>=right-0.057 and mouse.y>=top+0.121+(hover-1)*step+0.031
    if count>0 and (pressX or key("E") or (overRelease and mouse.left and not mouseHeld)) then
        if overRelease and mouse.left then selected=hover end
        pendingRelease=releaseRequest(selected)
    elseif hover and mouse.left and not mouseHeld then
        selected=hover
        setPin(hover)
    elseif count>0 and pad.rs and not stickHeld then
        setPin(selected)
    else
        for i=1,math.min(count,9) do
            vh.block_input(tostring(i))
            if key(tostring(i)) then selected=i setPin(i) break end
        end
    end
    stickHeld,mouseHeld=pad.rs,mouse and mouse.left
    for _,p in ipairs(data.properties) do total=total+p.balance end
    local bottom=top+0.133+step*math.max(count,1)
    draw.rect(left-0.015,top-0.013,right-left+0.030,bottom-top+0.072,0x0B191FF7)
    draw.rect(left-0.015,top-0.013,right-left+0.030,0.004,mint)
    draw.text("MY PROPERTIES",left,top+0.004,0.018,mint)
    draw.text(usedSlots(data).." / "..maxSlots(),right,top+0.004,0.018,muted,2)
    draw.text(dollars(total),left,top+0.029,0.041,white)
    draw.text("Stored across all properties",left,top+0.079,0.017,muted)
    if count==0 then draw.text("No properties claimed yet",left,top+0.136,0.019,white) end
    for i,p in ipairs(data.properties) do
        local y=top+0.121+(i-1)*step
        if hover==i or selected==i then
            draw.rect(left-0.006,y,right-left+0.012,step,0x19423FFF)
        end
        local c=p.coords
        local dist=math.sqrt((pos.x-c[1])^2+(pos.y-c[2])^2+(pos.z-c[3])^2)
        local name=propertyName(i)
        local range=dist<1000 and ("%.0f m"):format(dist) or ("%.1f km"):format(dist/1000)
        draw.rect(left,y,right-left,0.001,0x365057FF)
        local label="["..i.."] "..name
        local size=math.min(0.021,step*0.5)
        local width=vh.text_width(label,size)
        if width>0.15 then size=size*0.15/width end
        local kind=category(p)
        draw.text(label,left,y+0.007,size,kind.colour)
        draw.text(dollars(p.balance),right,y+0.007,math.min(0.021,step*0.5),mint,2)
        local role=p.garage and "Garage / "..dollars(capacityOf(p)) or kind.label
        if p.rate then role="$"..rateOf(p).."/min" elseif p.capacity then role="Luxury / "..dollars(capacityOf(p)) end
        if step>0.05 then draw.text((pinned==i and "PINNED   " or "")..role.."   "..range,left,y+0.034,0.016,muted) end
        if step>0.05 then draw.text("Release",right,y+0.034,0.016,overRelease and hover==i and white or 0xFF9292FF,2) end
    end
    local cost=slotPrice()
    if cost then
        vh.block_input("N")
        draw.text((slotArmed and "Press N again to pay " or "[N] Extra property slot  ")..dollars(cost),left,bottom+0.027,0.017,slotArmed and 0xFFD05AFF or white)
        if key("N") then
            if not slotArmed then
                slotArmed=true
                vh.after(5000,function() slotArmed=false end)
            else
                slotArmed=false
                local d=copy()
                d.slots=maxSlots()+1
                paySlot(d,cost)
            end
        end
    end
    draw.text("Pin: click / RS     Release: E / pad X",left,bottom+0.007,0.016,muted)
    if hover then
        draw.rect(mouse.x-0.003,mouse.y-0.005,0.006,0.010,white)
    end
end
local places=require("places") -- every location the mod knows
local sites,listings,garages=places.sites,places.listings,places.garages
local function listingOwner(site)
    for i,p in ipairs(data.properties) do
        if p.id=="site:"..site[1] then return i,p end
    end
end
local function nearbyListing(pos)
    for _,s in ipairs(listings) do
        if (pos.x-s[3])^2+(pos.y-s[4])^2<=20^2 and math.abs(pos.z-s[5])<=10 then return s end
    end
end
-- Why this place can't be bought yet, or nil
local function listingLock(s)
    if s.rank and rankName()~=s.rank then return s.rank.." only   |   Your rank: "..rankName() end
end
local listingPin,review,elapsed=nil,nil,{}
local function pinListing(s)
    if listingPin then vh.marker_remove(listingPin) listingPin=nil end
    if not s then return end
    local _,owned=listingOwner(s)
    local c=owned and owned.coords or {s[3],s[4],s[5]}
    local kind=s[7]>0 and types.business or types.luxury
    listingPin=vh.marker_add({x=c[1],y=c[2],z=c[3]},kind.style)
    if not listingPin or listingPin==0 then listingPin=nil return note("Map pin unavailable.") end
    namePin(listingPin,kind,s[1])
    tintPin(listingPin,kind)
    note(s[2].." | "..(owned and "Owned" or dollars(s[6])))
end
local function listingPanel(s,pos,ped,id)
    if not s then review=nil return false end
    local i,p=listingOwner(s)
    local business=s[7]>0
    if p and not business then review=nil return false end
    if not p then
        for _,other in ipairs(data.properties) do
            if other.id==id then review=nil return false end
        end
    end
    menu=nil
    if review and (review.site~=s or review.id~=id or
        (pos.x-review.x)^2+(pos.y-review.y)^2+(pos.z-review.z)^2>9) then review=nil end
    if native("PED::IS_PED_IN_ANY_VEHICLE",ped,false,false,false) then review=nil return true end
    local kind=business and types.business or types.luxury
    local title=s[2].."   |   "..(business and dollars(s[7]).."/min" or "Luxury").."   |   "..dollars(s[8]).." capacity"
    local text
    local hp=native("ENTITY::GET_ENTITY_HEALTH",ped)
    local max=native("PED::GET_PED_MAX_HEALTH",ped)
    if hp<=0 or (cfg.combatBlock and (max<=0 or hp*2<max)) then
        review=nil text="Unavailable - low health"
    elseif not ready then
        review=nil text="Waiting for offline wallet connection"
    elseif p then
        review=nil
        text="Owned   |   "..dollars(p.balance).." earned   |   "..(extras.banks() and "[E] Transfer to BuckMe" or "[E] Take it in a bag")
        if key("E") then
            collect(i)
        end
    elseif listingLock(s) then
        review=nil text=dollars(s[6]).."   |   "..listingLock(s)
    elseif usedSlots(data)>=maxSlots() then
        review=nil text="No free property slots   |   Price "..dollars(s[6])
    elseif review then
        text="Buy for "..dollars(s[6]).."?   [Y] Confirm (BuckMe first)"..extras.hint().."   [Q] Cancel"
        if key("Q") then review=nil
        elseif extras.on() and key("B") then
            review=nil
            extras.buy({name=s[2],price=s[6],apply=function(d)
                assert(usedSlots(d)<maxSlots())
                local entry={id="site:"..s[1],name=s[2],paid=s[6],balance=0,
                    kind=business and "business" or "luxury",capacity=s[8],coords=s.vault or {pos.x,pos.y,pos.z}}
                if business then entry.rate=s[7] elapsed[entry.id]=0 end
                table.insert(d.properties,entry)
            end},pos)
        elseif key("Y") then
            review=nil
            do
                local d=copy()
                local entry={id="site:"..s[1],name=s[2],paid=s[6],balance=0,
                    kind=business and "business" or "luxury",capacity=s[8],coords=s.vault or {pos.x,pos.y,pos.z}}
                if business then entry.rate=s[7] elapsed[entry.id]=0 end
                table.insert(d.properties,entry)
                payPlace(d,s[6],"Purchased "..s[2].." for "..dollars(s[6]))
            end
        end
    else
        text="[E] Buy for "..dollars(s[6])..(business and "   |   Collect on site" or s.vault and "   |   Vault in the kitchen" or "   |   Vault at this spot")
        if key("E") then review={site=s,id=id,x=pos.x,y=pos.y,z=pos.z} end
    end
    UI.box(0.22,0.80,0.46,0.093,0x101A21ED)
    UI.title(title,0.23,0.811,0.020,kind.colour)
    UI.text(text,0.23,0.849,0.019,0xFFFFFFFF)
    return true
end
local scouting,scoutPins,lastVisit=vh.kept("scoutSites") or -1,{},nil
local garage={x=-1402.5,y=-1227.8,z=3.4}
local garagePin,garageAttempted
local price,buying=5000,false
local scaled,rebuildShops=false,nil
local function applyTerms()
    if data.career and not scaled then
        scaled=true
        for _,s in ipairs(listings) do s[9]=s[7] s[6],s[8]=s[6]*5,s[8]*3 if s[7]>0 then s[7]=s[6]//PAYBACK end end
        price=25000
    elseif not data.career and scaled then -- an older save from before the career was loaded
        scaled=false
        for _,s in ipairs(listings) do s[6],s[7],s[8]=s[6]//5,s[9],s[8]//3 end
        price=5000
    end
    if rebuildShops then rebuildShops() end
end
local function fupo()
    for i,p in ipairs(data.properties) do
        if p.id=="345857" then return i,p end
    end
end
local function atEntrance(pos,id)
    return id=="0" and ((pos.x+1374.3)^2+(pos.y+1230.8)^2+(pos.z-3.7)^2<=100 or
        (pos.x+1365.03)^2+(pos.y+1222.21)^2+(pos.z-3.54)^2<=64)
end
local function businessTick()
    if locked or flight or extras.active() or not ready or pendingRelease or not native("PLAYER::PLAYER_PED_ID") then return end
    local d
    for i,p in ipairs(data.properties) do
        local rate=baseRate(p)
        local cap=storeOf(p)
        if rate and p.paid and p.balance<cap then
            elapsed[p.id]=(elapsed[p.id] or 0)+1
            if elapsed[p.id]>=60 then
                elapsed[p.id]=0
                d=d or copy()
                d.properties[i].balance=math.min(cap,p.balance+(gangs and gangs.earn(d,p,rate) or rate))
            end
        end
    end
    if d and commit(d) then vh.log("Business earnings saved") end
end
local function businessPanel(pos,id,ped)
    local i,p=fupo()
    local entrance=atEntrance(pos,id)
    local inside=id=="345857"
    if not entrance or p then buying=false end
    if not entrance and not inside then return false end
    menu=nil
    local text
    local hp=native("ENTITY::GET_ENTITY_HEALTH",ped)
    local max=native("PED::GET_PED_MAX_HEALTH",ped)
    if p and entrance then
        text="FUPO owned   |   "..dollars(p.balance).." ready   |   Collect inside the garage"
    elseif not p and inside then
        text="FUPO for sale   |   Buy at the front entrance for "..dollars(price)
    elseif hp<=0 or (cfg.combatBlock and (max<=0 or hp*2<max)) then
        buying=false
        text="FUPO unavailable - low health"
    elseif not ready then
        buying=false
        text="FUPO   |   Waiting for offline wallet connection"
    elseif p then
        text="FUPO   |   "..dollars(p.balance).." earned   |   "..(extras.banks() and "[E] Transfer to BuckMe" or "[E] Take it in a bag")
        if key("E") then
            collect(i)
        end
    elseif usedSlots(data)>=maxSlots() then
        buying=false
        text="FUPO   |   No free property slots"
    elseif buying then
        text="Buy FUPO for "..dollars(price).."?   [Y] Confirm"..extras.hint().."   [Q] Cancel"
        if key("Q") then buying=false
        elseif extras.on() and key("B") then
            buying=false
            extras.buy({name="FUPO Auto Parts",price=price,apply=function(d)
                assert(usedSlots(d)<maxSlots())
                table.insert(d.properties,{id="345857",name="FUPO Auto Parts",kind="business",
                    paid=price,coords={garage.x,garage.y,garage.z},balance=0})
                d.visited["345857"]=true
                elapsed["345857"]=0
            end},pos)
        elseif key("Y") then
            buying=false
            do
                local d=copy()
                table.insert(d.properties,{id="345857",name="FUPO Auto Parts",kind="business",
                    paid=price,coords={garage.x,garage.y,garage.z},balance=0})
                d.visited["345857"]=true
                elapsed["345857"]=0
                payPlace(d,price,"Purchased FUPO Auto Parts for "..dollars(price))
            end
        end
    else
        text="[E] Buy FUPO   |   "..dollars(price).."   |   Earn "..dollars(data.career and price//PAYBACK or 25).."/min"
        if key("E") then buying=true end
    end
    UI.box(0.22,0.83,0.46,0.062,0x101A21ED)
    UI.text(text,0.23,0.846,0.021,types.business.colour)
    return true
end
local function garageMarker(show)
    if show and not garageAttempted then
        garageAttempted=true
        garagePin=vh.marker_add(garage,"objective")
        if garagePin==0 then garagePin=nil end
        namePin(garagePin,types.business,"345857")
        vh.log(garagePin and "FUPO garage marker placed" or "FUPO garage marker unavailable")
    elseif not show then
        if garagePin then vh.marker_remove(garagePin) end
        garagePin,garageAttempted=nil,nil
    end
end
-- Only the places the player owns are on the map to begin with, so the job marker stands out. The choice is remembered.
-- Before 0.31.2 the start was "off": that is moved to "owned" once.
local mapMode=vh.store.get("mapPins","owned")
if mapMode=="off" and vh.store.get("mapOwnedOnce",false)~=true then mapMode="owned" pcall(vh.store.set,"mapPins","owned") end
pcall(vh.store.set,"mapOwnedOnce",true)
if vh.kept("propertyMap")=="scout" then mapMode="scout" elseif not ({owned=1,all=1,business=1,stash=1,luxury=1,off=1})[mapMode] then mapMode="owned" end
local function showSites(choice)
    mapMode="scout"
    vh.keep("propertyMap",mapMode)
    garageMarker(false)
    for _,handle in pairs(scoutPins) do vh.marker_remove(handle) end
    scoutPins,lastVisit,scouting={},nil,choice
    vh.keep("scoutSites",choice)
    if choice==0 then return note("Scouting pins hidden.") end
    local shown=0
    for i,s in ipairs(sites) do
        if i>2 and (choice==-1 or choice==i) then
            local kind=types[s[2]]
            local handle=vh.marker_add({x=s[3],y=s[4],z=s[5]},(choice==-1 or i==3) and kind.style or "objective")
            if handle and handle~=0 then
                scoutPins[i]=handle
                namePin(handle,kind,({"neo","grime","345857","southside","waffle","eternity","borough"})[i])
                shown=shown+1
            end
        end
    end
    if choice==3 then
        garageMarker(true)
        note("FUPO: green pin = front | pink dot = collection garage")
    elseif choice==-1 then note("Property scouting: "..shown.."/"..(#sites-2).." pins near Tequesta")
    elseif shown==1 then note("Scouting: "..sites[choice][1])
    else note("Map unavailable. Retry in Property scouting.") end
end
-- The place info sits on the left, below the game's own health and status corner
local infoY=0.30
local function scoutPanel(pos,id)
    if scouting==0 then return end
    local closest,range=nil,60
    for i,s in ipairs(sites) do
        local dist=math.sqrt((pos.x-s[3])^2+(pos.y-s[4])^2+(pos.z-s[5])^2)
        if i>2 and (scouting==-1 or scouting==i) and dist<range then closest,range=i,dist end
    end
    garageMarker(scouting==3 or mapMode=="scout" and closest==3)
    if not closest then lastVisit=nil return end
    local s=sites[closest]
    local kind=types[s[2]]
    local label=s[1].."  |  "..math.floor(range).." m  |  Interior "..id
    if lastVisit~=closest..":"..id then
        lastVisit=closest..":"..id
        vh.log(("Scouting near %s | position %.1f, %.1f, %.1f"):format(label,pos.x,pos.y,pos.z))
    end
    if closest==3 then
        local dx,dy=garage.x-pos.x,garage.y-pos.y
        local distance=math.sqrt(dx^2+dy^2+(garage.z-pos.z)^2)
        local atGate=atEntrance(pos,id)
        local title=fupo() and "FUPO AUTO PARTS  /  Owned" or "FUPO AUTO PARTS  /  Not owned  /  "..dollars(price)
        local front=atGate and "At front entrance" or ("Front entrance   %d m"):format(math.floor(range))
        local hint
        if id=="345857" then
            hint="Inside the garage   |   Earnings pickup"
        elseif distance<=5 then
            hint="Step inside the small garage at the pink dot"
        else
            local dirs={"E","NE","N","NW","W","SW","S","SE"}
            local direction=dirs[math.floor(math.atan(dy,dx)*4/math.pi+0.5)%8+1]
            hint=("Collection garage   %d m %s   |   %s"):format(math.ceil(distance),direction,
                garagePin and "pink dot" or "small garage")
        end
        if UI.native then
            if id~="345857" then UI.title("FUPO Auto Parts") UI.text(fupo() and "Collect in the garage behind it" or dollars(price).." at the front entrance") end
            return
        end
        vh.draw.rect(0.018,infoY,0.395,0.112,0x101A21ED)
        vh.draw.text(title,0.028,infoY+0.008,0.019,kind.colour)
        vh.draw.text(front.."   |   Interior "..id,0.028,infoY+0.039,0.018,0xFFFFFFFF)
        vh.draw.text(hint,0.028,infoY+0.070,0.019,0xFF98BFFF)
        return
    end
    if UI.native then UI.title(s[1]) UI.text(kind.label) return end
    vh.draw.rect(0.018,infoY,0.355,0.080,0x101A21ED)
    local status="SCOUTING   /   Potential "..kind.label
    for i,p in ipairs(data.properties) do
        if id==p.id then status="OWNED INTERIOR   /   "..propertyName(i) break end
    end
    vh.draw.text(status,0.028,infoY+0.008,0.018,kind.colour)
    vh.draw.text(label,0.028,infoY+0.038,0.020,0xFFFFFFFF)
end
-- Where gang jobs can be: the garages and the places for sale
local function jobPlaces()
    local out={}
    for _,list in ipairs({garages,listings}) do for _,g in ipairs(list) do if not g.rank then out[#out+1]=g end end end
    return out
end
local offer,garageGuide
local function nearestGarage(pos)
    local best,dist
    for _,g in ipairs(garages) do
        local d=(pos.x-g[3])^2+(pos.y-g[4])^2
        if not dist or d<dist then best,dist=g,d end
    end
    return best,math.sqrt(dist)
end
local function garageOwned(g)
    for _,p in ipairs(data.properties) do
        if p.id=="garage:"..g[1] then return p end
    end
end
-- Share the scouting handle list so switching maps removes only our markers.
local function showProperties(mode,quiet)
    mapMode=mode
    vh.keep("propertyMap",mode)
    if vh.store.get("mapPins","owned")~=mode then pcall(vh.store.set,"mapPins",mode) end
    garageMarker(false)
    for _,h in pairs(scoutPins) do vh.marker_remove(h) end
    scoutPins,lastVisit,scouting={},nil,mode=="off" and 0 or -1
    if listingPin then vh.marker_remove(listingPin) listingPin=nil end
    if garageGuide then vh.marker_remove(garageGuide) garageGuide=nil end
    if mode=="off" then return note("Property markers hidden.") end
    local requested,tinted,named=0,0,0
    local function add(s,role,owned)
        if mode=="owned" and not owned or mode~="all" and mode~="owned" and mode~=role then return end
        requested=requested+1
        local c=owned and owned.coords or {s[3],s[4],s[5] or 0}
        local kind=types[role]
        local h=vh.marker_add({x=c[1],y=c[2],z=c[3]},kind.style)
        if h and h~=0 then
            scoutPins[#scoutPins+1]=h
            if namePin(h,kind,s==sites[3] and "345857" or s[1]) then named=named+1 end
            if tintPin(h,kind) then tinted=tinted+1 end
        end
    end
    local fupo
    for _,p in ipairs(data.properties) do if p.id=="345857" then fupo=p end end
    add(sites[3],"business",fupo)
    for _,s in ipairs(listings) do
        local _,owned=listingOwner(s)
        add(s,s[7]>0 and "business" or "luxury",owned)
    end
    for _,g in ipairs(garages) do add(g,"stash",garageOwned(g)) end
    local msg=("Property map %s: %d/%d placed, %d custom colours accepted"):format(mode,#scoutPins,requested,tinted)
    vh.log(msg.." | labels applied: "..named)
    if not quiet then note(mode=="owned" and "Map: your places only" or "Property map: "..named.." labels applied") end
end
local function guideGarage(g)
    if garageGuide then vh.marker_remove(garageGuide) garageGuide=nil end
    if not g then return end
    local owned=garageOwned(g)
    local c=owned and owned.coords or {g[3],g[4],0}
    garageGuide=vh.marker_add({x=c[1],y=c[2],z=c[3]},"safehouse")
    namePin(garageGuide,types.stash,g[1])
    note(garageGuide and ("Map pin: "..g[2]) or "Could not place the pin.")
end
local function garageOffer(g,pos,ped,id)
    if not g or garageOwned(g) then offer=nil return false end
    for _,p in ipairs(data.properties) do
        if id==p.id or (pos.x-p.coords[1])^2+(pos.y-p.coords[2])^2<25 then
            offer=nil return false
        end
    end
    menu=nil
    if offer and (offer.site~=g or offer.interior~=id or
        (pos.x-offer.x)^2+(pos.y-offer.y)^2+(pos.z-offer.z)^2>9) then offer=nil end
    if native("PED::IS_PED_IN_ANY_VEHICLE",ped,false,false,false) then offer=nil return true end
    local text="[G] Install stash here   "..dollars(garageCost()).."   |   Holds "..dollars(capacityOf({garage=true}))
    local hp=native("ENTITY::GET_ENTITY_HEALTH",ped)
    local max=native("PED::GET_PED_MAX_HEALTH",ped)
    if hp<=0 or (cfg.combatBlock and (max<=0 or hp*2<max)) then
        offer=nil text="Stash unavailable - low health"
    elseif not ready then
        offer=nil text="Waiting for offline wallet connection"
    elseif offer then
        text="Spend "..dollars(garageCost()).." for a stash at this spot?   [Y] Buy"..extras.hint().."   [Q] Cancel"
        if key("Q") then offer=nil
        elseif extras.on() and key("B") then
            offer=nil
            extras.buy({name=g[2].." stash",price=garageCost(),apply=function(d)
                table.insert(d.properties,{id="garage:"..g[1],name=g[2],kind="stash",
                    garage=true,paid=garageCost(),coords={pos.x,pos.y,pos.z},balance=0})
            end},pos)
        elseif key("Y") then
            offer=nil
            do
                local d=copy()
                table.insert(d.properties,{id="garage:"..g[1],name=g[2],kind="stash",
                    garage=true,paid=garageCost(),coords={pos.x,pos.y,pos.z},balance=0})
                pay(d,garageCost(),"Installed "..g[2].." stash for "..dollars(garageCost()))
            end
        end
    elseif key("G") then offer={site=g,interior=id,x=pos.x,y=pos.y,z=pos.z} end
    UI.box(0.22,0.80,0.42,0.093,0x101A21ED)
    UI.title(g[2].."  /  Stash house",0.23,0.811,0.020,types.stash.colour)
    UI.text(text,0.23,0.849,0.019,0xFFFFFFFF)
    return true
end
local lostBag,jailed=false,false
-- Heat from the gang side of the save: 0 to 100
local function heatOf()
    local w=data.world
    local h=type(w)=="table" and math.floor(tonumber(w.heat) or 0) or 0
    return math.max(0,math.min(100,h))
end
local lastGame,lastMoved
local function checkBag()
    local bag=data.carry or 0
    if bag==0 then lostBag=false return end
    if not lostBag and native("PLAYER::IS_PLAYER_BEING_ARRESTED",native("PLAYER::PLAYER_PED_ID"),true)==true then lostBag,jailed=true,true end
    if lostBag then
        local arrested=jailed
        lostBag,jailed=false,false
        local d=copy()
        d.carry=0
        if commit(d) then
            note("You lost the bag and "..dollars(bag).." with it.")
            if gangs then gangs.lost(bag,native("ENTITY::GET_ENTITY_COORDS",native("PLAYER::PLAYER_PED_ID"),false),arrested) end
        end
        return
    end
    -- Hidden while the game is paused, as on the pause map: the game clock stops there
    local gt=vh.game_time and vh.game_time()
    if gt then
        if gt~=lastGame then lastGame,lastMoved=gt,vh.ticks() end
        if vh.ticks()-(lastMoved or 0)>150 then return end
    end
    -- Left side: the top middle is the compass, the top left is health. The place info starts below this at infoY.
    -- Heat beside it: a big bag and high heat bring tip-offs
    local text="CARRYING  "..dollars(bag)
    local heat=heatOf()
    if UI.native then UI.status("Carrying "..dollars(bag).."  -  Heat "..heat) return end
    local ok,w=pcall(vh.text_width,text,0.024)
    w=ok and type(w)=="number" and w or 0.15
    local hot="HEAT "..heat
    local ok2,hw=pcall(vh.text_width,hot,0.020)
    hw=ok2 and type(hw)=="number" and hw or 0.06
    vh.draw.rect(0.018,0.250,w+hw+0.045,0.042,0x101A21DC)
    vh.draw.text(text,0.028,0.258,0.024,0x78F1BDFF)
    vh.draw.text(hot,0.028+w+0.017,0.261,0.020,heat>=60 and 0xFF6168FF or heat>=30 and 0xFFD05AFF or 0xFFE2F2FF)
end
local app
local here={x=0,y=0,z=0}
local function buySlot()
    local cost=slotPrice()
    if not cost then return end
    local d=copy()
    d.slots=maxSlots()+1
    paySlot(d,cost)
end
-- The settings page of the phone app. Each row: title, what it does, its state, and what a press does.
local mapNames={owned="Your places",all="All",business="Businesses",stash="Stashes",luxury="Homes",off="Hidden",scout="Scouting"}
local mapNext={owned="all",all="business",business="stash",stash="luxury",luxury="off",off="owned",scout="owned"}
local function changeLabels(enabled)
    usePlaces=enabled
    vh.keep("placeNames",enabled)
    pcall(vh.store.set,"placeNames",enabled)
    if mapMode=="scout" then showSites(scouting)
    elseif mapMode~="off" then showProperties(mapMode,true) end
    if pinned then setPin(pinned,true) end
end
local function option(name)
    cfg[name]=not cfg[name]
    local ok,why=pcall(vh.write_file,"settings.json",vh.json.encode(cfg))
    if not ok then cfg[name]=not cfg[name] vh.log("Settings not saved: "..tostring(why)) note("That setting could not be saved.") end
end
local function settingRows()
    local function onOff(v) return v and "On" or "Off" end
    local function flip(name) return function() extras.switch(name,not extras.switch(name)) end end
    local rows={
        {title="Map",sub="Pins and place names",rows={
            {title="Map pins",sub="Which places show on the map",right=mapNames[mapMode] or "Your places",go=function() showProperties(mapNext[mapMode] or "owned") end},
            {title="Place names on map",sub="Off shows the property type",right=onOff(usePlaces),go=function() changeLabels(not usePlaces) end}}},
        {title="Money",sub="Paying, BuckMe and laundering",rows={
            {title="Pay with bag loot",sub="Press B when you buy a place",right=onOff(extras.switch("bag")),go=flip("bag")},
            {title="Collect BuckMe money",sub="Laundered money always stays",right=onOff(extras.switch("sweep")),go=flip("sweep")},
            {title="Laundering time",sub="In game time, for the next batch",right=extras.washTime(),go=function() extras.washTime(true) end}}},
        {title="Gangs and jobs",sub="Ambushes, raids, texts and supplies",rows={
            {title="Gang jobs",sub="Random jobs use your reputation",right=gangs and gangs.jobMode() or "Off",go=function() if gangs then gangs.jobMode(true) end end}}},
        {title="General",sub="Sounds and stash lock",rows={
            {title="Sounds",sub="Plays when you move cash",right=onOff(cfg.soundEnabled),go=function() option("soundEnabled") end},
            {title="Lock when badly hurt",sub="No stash use below half health",right=onOff(cfg.combatBlock),go=function() option("combatBlock") end}}},
        {title="Start over",sub="New career or empty your accounts",red=true,rows={
            {title="Reset savings too",sub="Also empties Family Savings",right=onOff(extras.switch("savings")),go=flip("savings")},
            {title="Start a new career",sub="From nothing, with 2 slots",red=true,ask={text="Start a new career?",detail="You confirm once more on screen",yes="Continue"},
            go=function() extras.askReset(true) end},
            {title="Reset all money",sub="Wallet, BuckMe and stash cash",red=true,ask={text="Reset all your money?",detail="You confirm once more on screen",yes="Continue"},
            go=function() extras.askReset() end}}}}
    for _,x in ipairs(gangs and gangs.settings() or {}) do table.insert(rows[3].rows,x) end
    return rows
end
local function phoneApp()
    return require("phone")({dollars=dollars,note=note,slot=buySlot,pin=function(i) setPin(i) end,
        settings=settingRows,
        heists=function(short) if not heists then return end if short then return heists.summary() end return heists.rows() end,
        gangs=gangs and gangs.rows,
        pickup=gangs and gangs.pickupRows,
        messages=gangs and gangs.messages,
        unread=gangs and gangs.unread,
        markRead=gangs and gangs.markRead,
        goal=function() return goals and data.career and goals.current() or nil end,
        goals=function() return goals.rows() end,
        upgrades=function(i) local p=data.properties[i]             local out=p and (p.id=="site:villa" and extras.payoutRows() or baseRate(p) and extras.washRows(i)) or {}
            -- What a business earned can go to BuckMe from anywhere. Cash in a stash has to be fetched, or laundered.
            if p and p.balance>0 and baseRate(p) and extras.banks() then table.insert(out,1,{title="Transfer to BuckMe",sub=dollars(p.balance),go=function() collect(i) end}) end
            for _,r in ipairs(gangs and p and gangs.place(p,baseRate(p)) or {}) do out[#out+1]=r end
            return out
        end,

        washFrom=extras.washFrom,washDeal=extras.washDeal,wash=extras.wash,
        busy=function() return locked or flight~=nil or extras.active() end,
        home=function()
            local h={rows={},total=0,carry=data.carry or 0,held=data.held or 0,heat=heatOf(),used=usedSlots(data),slots=maxSlots(),slot=slotPrice()}
            for i,p in ipairs(data.properties) do
                local rate=rateOf(p)
                local far=math.sqrt((here.x-p.coords[1])^2+(here.y-p.coords[2])^2+(here.z-p.coords[3])^2)
                far=math.floor(far/50)*50
                h.total=h.total+p.balance
                h.rows[i]={id=p.id,name=propertyName(i),balance=p.balance,capacity=rate and storeOf(p) or capacityOf(p),
                    pinned=pinned==i,colour=category(p).colour,range=far<1000 and far.." m" or ("%.1f km"):format(far/1000),
                    role=rate and "Business, earns "..dollars(rate).." a minute" or category(p).label}
            end
            return h
        end,
        release=function(i,id,amount)
            local req=releaseRequest(i)
            if req.id~=id or req.amount~=amount then return note("Property changed. Review it again.") end
            releaseProperty(req)
        end,
        shops=function()
            local out={}
            for k,s in ipairs(listings) do
                out[k]={key=k,name=s[2],price=s[6],owned=listingOwner(s)~=nil,colour=(s[7]>0 and types.business or types.luxury).colour,
                    info=s.rank and not listingOwner(s) and s.rank.." only, plan heists here" or s[7]>0 and "Earns "..dollars(s[7]).." a minute" or "Home, holds "..dollars(s[8])}
            end
            return out
        end,
        -- Nearest first, as seen when the page is opened
        stashes=function()
            local out={}
            for k,g in ipairs(garages) do
                local far=math.sqrt((here.x-g[3])^2+(here.y-g[4])^2)
                out[k]={key=k,name=g[2],far=far,price=garageCost(),owned=garageOwned(g)~=nil,colour=types.stash.colour,
                    info="Holds "..dollars(capacityOf({garage=true}))..", "..(far<1000 and math.floor(far/50)*50 .." m" or ("%.1f km"):format(far/1000)).." away"}
            end
            table.sort(out,function(a,b) return a.far<b.far end)
            return out
        end,
        pinStash=function(k) guideGarage(garages[k]) end,
        pinShop=function(k) pinListing(listings[k]) end,
        -- From the phone, anywhere: only BuckMe can pay, as a bank would
        buyShop=function(k)
            local s=listings[k]
            if not s then return end
            if listingOwner(s) then return note("You own "..s[2].." already.") end
            if listingLock(s) then return note(s[2]..": "..listingLock(s)) end
            if usedSlots(data)>=maxSlots() then return note("No free property slots.") end
            local d=copy()
            local entry={id="site:"..s[1],name=s[2],paid=s[6],balance=0,kind=s[7]>0 and "business" or "luxury",capacity=s[8],coords=s.vault or {s[3],s[4],s[5]}}
            if s[7]>0 then entry.rate=s[7] elapsed[entry.id]=0 end
            table.insert(d.properties,entry)
            extras.buckPay(d,s[6],"Purchased "..s[2].." for "..dollars(s[6]),function()
                note("BuckMe needs more than "..dollars(s[6])..".")
            end)
        end})
end
local function frame()
    if app and (locked or flight) then app.close() end
    if locked then return line(extras.lockText(),0.90) end
    if flight then return line(flight.kind=="loot" and "Moving your loot. Stay put and don't touch your backpack..." or flight.kind=="reset" and "Resetting money..." or flight.kind=="sweep" and "Moving BuckMe cash to your stash..." or flight.kind=="buck" and "Paying from BuckMe..." or "Verifying wallet transfer...",0.90) end
    local ped=native("PLAYER::PLAYER_PED_ID")
    if not ped and app then app.close() end
    if not ped then menu,previous,buying,offer,review=nil,nil,false,nil,nil extras.cancel() return end
    checkBag()
    if locked then return end
    local news=gangs and gangs.line()
    if news then
        UI.goal(news)
        UI.box(0.36,0.078,0.28,0.036,0x3A1030DC)
        UI.old(news,0.5,0.085,0.021,0xFFD2ECFF,1)
    end
    local pos=native("ENTITY::GET_ENTITY_COORDS",ped,false)
    here=pos
    if app and app.frame() then menu,buying,offer,review=nil,false,nil,nil return end
    if phoneOpen and not app then buying=false offer=nil review=nil extras.cancel() return phonePanel(pos) end
    if extras.active() then menu,buying,offer,review=nil,false,nil,nil if extras.frame(pos,ped) then return end end
    local id=tostring(native("INTERIOR::GET_INTERIOR_FROM_ENTITY",ped))
    local site=nearbyListing(pos)
    if not site then scoutPanel(pos,id) else garageMarker(scouting==3) end
    local g,dist=nearestGarage(pos)
    local onJob=gangs and gangs.busy()
    if dist>20 or id=="345857" or onJob then g=nil end
    if onJob and site and not listingOwner(site) then site=nil end
    if previous~=id then
        previous,menu=id,nil
    end
    if businessPanel(pos,id,ped) then offer=nil review=nil return end
    if listingPanel(site,pos,ped,id) then offer=nil return end
    if garageOffer(g,pos,ped,id) then return end
    local total,near,best=0,nil,cfg.proximityRadius^2
    for i,p in ipairs(data.properties) do
        total=total+p.balance
        local c=p.coords
        local dist=(pos.x-c[1])^2+(pos.y-c[2])^2+(pos.z-c[3])^2
        if not p.rate and p.id~="345857" and dist<=best and (p.garage or p.capacity or id=="0" or id==p.id) then near,best=i,dist end
    end
    if not near then menu=nil return end
    local carStash=data.properties[near].garage or data.properties[near].capacity
    if carStash and native("PED::IS_PED_IN_ANY_VEHICLE",ped,false,false,false) then menu=nil return end
    if menu and menu.index~=near then menu=nil end
    UI.box(0.217,0.82,0.47,0.135,0x101A21DC)
    line(carStash and (dollars(data.properties[near].balance).." / "..dollars(capacityOf(data.properties[near]))) or "STASH: "..dollars(data.properties[near].balance),0.83)
    if (data.held or 0)>0 then UI.old((menu and "[H] " or "")..dollars(data.held).." from BuckMe waiting here",0.669,0.868,0.019,0x78F1BDFF,2) end
    local kind=category(data.properties[near])
    if UI.native then UI.title(propertyName(near)) if (data.held or 0)>0 then UI.text(dollars(data.held).." from BuckMe waiting") end end
    UI.old("Owned: "..propertyName(near).."  /  "..kind.label,0.669,0.83,0.019,kind.colour,2)
    if not UI.native then line(menu and not menu.mode and not menu.release and extras.ready() and "[L] Turn your backpack loot into stash cash" or "Total earned: $"..data.totalEarned.."   "..rankName(),0.865) end
    local hp=native("ENTITY::GET_ENTITY_HEALTH",ped)
    local max=native("PED::GET_PED_MAX_HEALTH",ped)
    if hp<=0 or (cfg.combatBlock and (max<=0 or hp*2<max)) then
        menu=nil
        return line("Stash locked - low health",0.905)
    end
    if not menu then
        line("[E] Open stash",0.905)
        if key("E") then menu={index=near,preview=not ready and not vh.import("hardmode_game")} end
    elseif key("Q") then menu=nil
    elseif menu.release then
        line("Release "..menu.release.name.."? Lose "..dollars(menu.release.amount).." permanently. [Y] Yes [Q] Cancel",0.905)
        if key("Y") then
            local req=menu.release
            menu=nil
            releaseProperty(req)
        end
    elseif not menu.mode then
        -- the rest (name, type, release) is in the phone app
        if UI.native then UI.text(((data.carry or 0)>0 and "[B] Drop bag   " or "").."[T] Take in a bag   [1] Deposit   [2] Withdraw   "..((data.held or 0)>0 and "[H] Take BuckMe cash   " or "")..(extras.ready() and "[L] Sell backpack loot   " or "").."[Q] Close") end
        UI.old(((data.carry or 0)>0 and "[B] Drop bag   " or "").."[T] Take   [1] Deposit   [2] Withdraw   [4] Name   "..(carStash and "" or "[5] Type   ").."[6] Release   [Q] Close",0.227,0.905,0.018,0xFFFFFFFF)
        if key("1") or key("2") then
            menu.mode,menu.amount=key("1") and "Deposit" or "Withdraw",""
        elseif (data.carry or 0)>0 and key("B") then menu=nil dropOff(near)
        elseif key("T") then menu.mode,menu.amount="Take",""
        elseif (data.held or 0)>0 and key("H") then menu=nil pickUp(near,true)
        elseif extras.ready() and key("L") then
            local p=data.properties[near]
            local id,cap=p.id,capacityOf(p)
            menu=nil
            extras.stash({name=propertyName(near),room=cap and math.max(0,cap-p.balance) or 1000000000,add=function(d,value)
                for _,x in ipairs(d.properties) do if x.id==id then x.balance=x.balance+value return end end
                error("no such place")
            end},pos)
        elseif key("4") then menu=nil editName(near)
        elseif key("6") then
            menu.release=releaseRequest(near)
        elseif not carStash and key("5") then
            local d=copy()
            local p=d.properties[near]
            p.kind=p.kind=="business" and "stash" or "business"
            if commit(d) then
                if pinned==near then setPin(near,true) end
                note(propertyName(near).." - "..category(p).label)
            end
        end
    else
        local verb=menu.preview and "Preview" or "Confirm"
        local take=menu.mode=="Take"
        line((take and "Take into your bag $" or menu.mode.." $")..menu.amount.."_   [E] "..(take and (menu.amount=="" and "Take all" or "Take") or verb).."   [Q] Cancel",0.905)
        for n=0,9 do
            if key(tostring(n)) and #menu.amount<10 then menu.amount=menu.amount..n end
        end
        if key("R") then menu.amount=menu.amount:sub(1,-2) end
        menu.amount=vh.pad_amount(menu.amount)
        if key("E") then
            if take then
                local n=tonumber(menu.amount)
                if menu.amount~="" and (not n or n<=0) then note("Enter whole dollars above zero.") else pickUp(near,false,n) end
            elseif menu.preview and (ready or vh.import("hardmode_game")) then
                note("Wallet changed. Reopen stash.")
            else
                transfer(near,menu.mode=="Deposit",tonumber(menu.amount))
            end
            menu=nil
        end
    end
end
-- Read only. Compare against the HUD before assuming this excludes bank cash.
inspectCash=function()
    local ped=native("PLAYER::PLAYER_PED_ID")
    if not ped then return end
    local inv=native("INVENTORY::_INVENTORY_GET_INVENTORY_ID_FROM_PED",ped)
    if not inv or inv==0 or inv==-1 then return end
    return native("INVENTORY::_INVENTORY_GET_INVENTORY_ITEM_COUNT_WITH_ITEMID",inv,0x7C407083,true)
end

local watch
local function toggleWatch()
    if watch then
        vh.cancel(watch)
        watch=nil
        return note("Cash watch stopped.")
    end
    local ok,last=pcall(inspectCash)
    if not ok or not uint(last) then return note("Cash unavailable.") end
    local ticks=0
    watch=vh.every(1000,function()
        ticks=ticks+1
        local validRead,current=pcall(inspectCash)
        if not validRead or not uint(current) then
            note("Cash unavailable.")
            return toggleWatch()
        end
        if current~=last then
            note(("Inventory cash: $%d -> $%d (%+d)"):format(last,current,current-last))
            last=current
        end
        if ticks>=180 then toggleWatch() end
    end)
    note("Cash watch started at $"..last.." (3 min, read only)")
end

local function onLoad()
    cfg=assert(vh.json.decode(vh.read_file("settings.json") or ""))
    assert(uint(cfg.maxProperties) and cfg.maxProperties>0 and cfg.proximityRadius>0
        and type(cfg.soundEnabled)=="boolean" and type(cfg.combatBlock)=="boolean")
    local function open(name)
        local raw=vh.read_file(name)
        if not raw then return nil end
        local ok,d=pcall(function()
            local x=valid(assert(vh.json.decode(raw)))
            if x.pending then valid(x.pending) end
            return x
        end)
        return ok and d or false,raw
    end
    local loaded,raw=open("save.json")
    local said
    if not loaded then
        local spare=open("save.bak.json")
        if loaded==false then
            vh.write_file("save.bad.json",raw)
            assert(spare,"save.json is damaged and there is no backup")
        end
        loaded=spare or {properties={},totalEarned=0,resetCount=0,visited={}}
        if spare then said="Stash save was missing or damaged. Backup restored." end
        write(loaded)
    end
    local cut=loaded.pending and loaded
    data=loaded
    data=copy()
    data.pending,data.walletTransfer,data.lootTransfer,data.moneyReset=nil,nil,nil,nil
    extras=require("money")({business=function(p) return baseRate(p)~=nil end,note=note,key=key,native=native,dollars=dollars,copy=copy,write=write,valid=valid,commit=commit,
        success=success,uncertain=uncertain,name=propertyName,cash=function() return inspectCash() end,
        get=function() return data end,set=function(d) data=d end,
        locked=function() return locked end,lock=function(v) locked=v end,
        career=applyTerms,
        flight=function(...) if select("#",...)>0 then flight=(...) end return flight end})
    local made,g=pcall(function()
        return require("gangs")({clock=extras.clock,note=note,dollars=dollars,copy=copy,commit=function(d) return commit(d) end,pay=pay,buck=payPlace,
            buckOnly=function(d,cost,text) extras.buckPay(d,cost,text,function() note("BuckMe needs more than "..dollars(cost).." for that.") end) end,earn=earn,places=jobPlaces(),handle=handle,count=function(d,k) if goals then goals.bump(d,k) end end,
            get=function() return data end,name=propertyName,close=function() if app then app.close() end end,chat=function() return app and app.talking() end,
            capacity=capacityOf,loot=extras.stash,
            fit=function(me)
                local hp=native("ENTITY::GET_ENTITY_HEALTH",me)
                local max=native("PED::GET_PED_MAX_HEALTH",me)
                return hp and hp>0 and (not cfg.combatBlock or max and max>0 and hp*2>=max)
            end,
            busy=function() return locked or flight~=nil or extras.active() end,
            phoneOpen=function() return phoneOpen or app~=nil and app.active() end,
            turf=function(p,list)
                local n=0
                for k=1,#p.id do n=(n*31+p.id:byte(k))%65521 end
                return list[n%#list+1][1]
            end})
    end)
    if made then gangs=g else vh.log("Gangs are off: "..tostring(g)) end
    local set,gl=pcall(function()
        return require("goals")({dollars=dollars,earn=earn,slots=maxSlots,get=function() return data end,
            isBusiness=function(p) return baseRate(p)~=nil and p.paid~=nil end,
            idle=function() return ready and not locked and not flight and not extras.active() and not (app and app.active())
                and not native("PLAYER::IS_PLAYER_ONLINE") and native("PLAYER::PLAYER_PED_ID")~=nil end})
    end)
    if set then goals=gl else vh.log("Goals are off: "..tostring(gl)) end
    local heist
    local able,hs=pcall(function()
        return require("heist_money")({clock=extras.clock,dollars=dollars,pay=pay,copy=copy,commit=commit,success=success,get=function() return data end,
            wallet=function() local ok,w=pcall(inspectCash) return ready and ok and uint(w) and w or nil end,
            idle=function() return not locked and not flight and not extras.active() and not native("PLAYER::IS_PLAYER_ONLINE") and native("PLAYER::PLAYER_PED_ID")~=nil end})
    end)
    if able then
        heist,heists=hs,hs
        vh.every(250,function()
            if not heist then return end
            local ok,why=pcall(heist.tick)
            if not ok then vh.log("Heists stopped: "..tostring(why)) heist=nil end
        end)
    else vh.log("Heists are off: "..tostring(hs)) end
    local linked,why=pcall(function()
        require("saves")({pins=function() if mapMode~="scout" and mapMode~="off" then showProperties(mapMode,true) end end,note=note,valid=valid,copy=copy,get=function() return data end,
            locked=function() return locked end,flying=function() return flight~=nil end,
            busy=function() return locked or flight~=nil end,
            restore=function(d)
                if app then app.close() end
                if gangs then pcall(gangs.forget) end
                if not extras.restore(d) then return false end
                if heist then pcall(heist.forget) end
                lostBag,jailed,menu,buying,offer,review,pendingRelease=false,false,nil,false,nil,nil,nil
                if pin then vh.marker_remove(pin) end
                pin,pinned,selected=nil,nil,1
                applyTerms()
                if mapMode~="scout" and mapMode~="off" then showProperties(mapMode,true) end
                return true
            end})
    end)
    if not linked then vh.log("The stash does not follow game saves: "..tostring(why)) end
    if cut then locked=true extras.recover(cut) said="An unfinished transfer was found. Open Tools > Fix unfinished transfer in the mod menu."
    elseif not vh.read_file("save.bak.json") then pcall(vh.write_file,"save.bak.json",vh.json.encode(data)) end
    vh.on("hardmode:wallet:ready",function(_,state)
        ready=state==1
        heartbeat=heartbeat+1
        local n=heartbeat
        vh.after(5000,function() if heartbeat==n then ready=false end end)
    end)
    vh.on("hardmode:wallet:result",walletResult)
    vh.on("player_died",function() lostBag=(data.carry or 0)>0 end)
    vh.on("save_done",extras.sweep)
    vh.every(1000,businessTick)
    vh.every(1000,extras.washTick)
    local function guarded(name)
        if not gangs or locked or native("PLAYER::IS_PLAYER_ONLINE") then return end
        local ok,why=pcall(gangs[name])
        if ok then return why end
        vh.log("Gangs stopped: "..tostring(why))
        note("Gang features stopped. See ViceHook.log.")
        pcall(gangs.clear)
        gangs=nil
    end
    vh.every(1000,function() guarded("tick") end)
    vh.every(1000,function()
        if not goals then return end
        local ok,why=pcall(goals.tick)
        if not ok then vh.log("Goals stopped: "..tostring(why)) goals=nil end
    end)
    vh.on("hardmode:phone:focus",phoneFocus)
    -- Observations only. A save event cannot tell us which slot will load next.
    local function logBalances(reason)
        local ok,cash=pcall(inspectCash)
        local total=0
        for _,p in ipairs(data.properties) do total=total+p.balance end
        vh.log(("Balance check (%s) | Wallet %s | Stash %s"):format(
            reason,ok and uint(cash) and dollars(cash) or "unavailable",dollars(total)))
    end
    vh.after(10000,function() logBalances("10s after mod load") end)
    vh.on("save_done",function() logBalances("autosave finished") end)
    vh.hotkey(cfg.resetKey,function() extras.askReset() end)
    local page=vh.page("Dirty Money")
    local places,tools=vh.page("Properties"),vh.page("Tools")
    local map=vh.page("Property map")
    page:link("Properties",places)
    extras.pages(page,tools)
    page:link("Tools",tools)
    places:link("Property map",map)
    map:action("Your places only",function() showProperties("owned") end)
    map:action("Show all properties",function() showProperties("all") end)
    map:action("Use place names",function() changeLabels(true) end)
    map:action("Use property types",function() changeLabels(false) end)
    map:action("Businesses only",function() showProperties("business") end)
    map:action("Garage stashes only",function() showProperties("stash") end)
    map:action("Luxury homes only",function() showProperties("luxury") end)
    map:action("Hide property markers",function() showProperties("off") end)
    local shops=vh.page("Businesses")
    local homes=vh.page("Luxury homes")
    places:link("Businesses",shops)
    places:link("Luxury homes",homes)
    rebuildShops=function()
    for _,list in ipairs({shops,homes}) do list:clear() list:action("Clear listing pin",function() pinListing(nil) end) end
    for _,s in ipairs(listings) do
        local list=s[7]>0 and shops or homes
        local info=s[7]>0 and (dollars(s[7]).."/min") or (dollars(s[8]).." vault")
        list:action(s[2].." | "..dollars(s[6]).." | "..info,function() pinListing(s) end)
    end
    end
    applyTerms()
    local lots=vh.page("Garage stashes")
    places:link("Garage stashes",lots)
    lots:action("Pin nearest garage",function()
        local ped=native("PLAYER::PLAYER_PED_ID")
        if ped then guideGarage(nearestGarage(native("ENTITY::GET_ENTITY_COORDS",ped,false))) end
    end)
    lots:action("Clear garage pin",function() guideGarage(nil) end)
    for _,g in ipairs(garages) do
        lots:action(g[2],function() guideGarage(g) end)
    end
    local tour=vh.page("Property scouting")
    places:link("Property scouting",tour)
    tour:action("Show all candidates",function() showSites(-1) end)
    tour:action("Hide scouting pins",function() showSites(0) end)
    for i,s in ipairs(sites) do
        if i>2 then tour:action((i-2)..". "..s[1].." - "..types[s[2]].label,function() showSites(i) end) end
    end
    vh.after(1500,function()
        if next(scoutPins) or mapMode=="off" then return end
        if mapMode~="scout" then showProperties(mapMode,true)
        elseif scouting~=0 then showSites(scouting) end
    end)
    -- A place bought or lost: the map of your places follows
    local ownedNow
    vh.every(2000,function()
        local ids={}
        for _,p in ipairs(data.properties) do ids[#ids+1]=tostring(p.id) end
        local key=table.concat(ids,",")
        if ownedNow and key~=ownedNow and mapMode=="owned" then showProperties("owned",true) end
        ownedNow=key
    end)
    page:action("Stash status",function()
        local total=0
        for _,property in ipairs(data.properties) do total=total+property.balance end
        note(("Properties %d/%d | Stash $%d | %s"):format(usedSlots(data),maxSlots(),total,rankName()))
        if not vh.import("hardmode_game") then
            note(ready and "Wallet connected. Real transfers enabled." or "Wallet offline. Preview only.")
        end
        note(extras.status())
    end)
    tools:action("Current interior",function()
        local ped=native("PLAYER::PLAYER_PED_ID")
        if not ped then return note("Player unavailable.") end
        local id=tostring(native("INTERIOR::GET_INTERIOR_FROM_ENTITY",ped))
        if id=="0" or id=="-1" then return note("Outside an interior.") end
        for i,p in ipairs(data.properties) do
            if p.id==id then return note("Owned: "..propertyName(i).." | Interior "..id) end
        end
        note("Interior "..id.." | Not owned")
    end)
    tools:action("Check cash (read only)",function()
        local ok,n=pcall(inspectCash)
        if ok and uint(n) then
            note("Inventory cash: $"..n.." | Compare with pocket cash on HUD")
        else
            note("Inventory cash unavailable. No changes made.")
        end
    end)
    tools:action("Start/stop cash watch",toggleWatch)
    -- The phone app comes last, on its own. Drawing on the phone makes ViceHook hook the game's picture, and with Steam's overlay
    -- in the game too that freezes it. HardmodeScreen.asi says every second whether the overlay is there: 1 yes, 0 no.
    -- An older one says nothing, then the app comes after 8 seconds or so.
    local steam,coming,tapped=false,false,nil
    local function startApp()
        if app or steam then return end
        app=phoneApp()
        if app then vh.log("Phone app ready") end
    end
    local function appOff() note("The phone app is off: a custom radio plugin might break the game. Take it out and restart.") end
    vh.on("hardmode:screen",function(_,v)
        if v==1 and not steam then
            steam=true
            if app then app.close() app=nil end
            vh.log("Phone app off: Steam's overlay is in the game")
            appOff()
        elseif v==0 and not steam and not coming then coming=true vh.after(2500,startApp) end
    end)
    vh.on("hardmode:phone:app",function(_,v) -- its tile was pressed all the same
        local n=type(v)=="table" and v[2]
        if math.type(n)~="integer" then return end
        if steam and tapped and n>tapped then appOff() end
        tapped=n
    end)
    vh.after(8200,startApp)
    vh.on_frame(function() if guarded("frame")~=true then frame() end end)
    note(said or "Dirty Money loaded.")
end
local ok,err=pcall(onLoad)
if not ok then note("Dirty Money could not start. Check settings/save: "..tostring(err)) end




