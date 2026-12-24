-- The quiet cash truck heist: your copy goes next to the bank truck while the guards have lunch, you drive off in the real one.
-- help: keys = no lock to break, tracker = nobody can follow the truck. The bags go to a buyer.
return function(h,Y,T)
    local S={build=280,near=70,lunch=150,room=20,lock=12000,rip=8000,notice=30000,away=70,hide=12,stars=2,gun=60,reach=4.5} -- metres, seconds for lunch, ms
    local K,native,me,there,at,far,aboard=Y.kit,h.native,h.me,h.there,h.at,h.far,h.aboard
    -- real: the bank truck, table_: where the guards stand, both of the current route. home: where the black truck was hidden
    setmetatable(S,{__index=function(_,k) if k=="home" then return Y.hiding elseif k=="real" or k=="table_" then return T.route[k] end end})
    local function stars() return native("PLAYER::GET_PLAYER_WANTED_LEVEL",me()) or 0 end
    local function police(n) if stars()<n then native("PLAYER::VI_RAISE_PLAYER_WANTED_LEVEL",me(),n) end end
    local function still(e) return (native("ENTITY::GET_ENTITY_SPEED",e) or 0)<=0.6 end
    local function onFoot() return native("PED::IS_PED_IN_ANY_VEHICLE",me(),false,false,false)~=true end
    function S.start(help,free)
        local r={setup="swap",yard=true,mod=S,free=free,help=help or {},step="go",s=S.real,foes={},old={},blacks={},alert={},health={}}
        h.pin(r,function() return vh.marker_add(S.home,"objective") end)
        return r
    end
    local function truck(r,q,look,name) -- in a thread
        local fx,fy=-math.sin(q.h)*3.2,math.cos(q.h)*3.2
        native("STREAMING::REQUEST_COLLISION_AT_COORD",{x=q.x,y=q.y,z=q.z})
        local z for _=1,60 do z=h.land(q) if z then break end vh.wait(0) end z=z or q.z
        if not K.clear(r,{x=q.x-fx,y=q.y-fy,z=z+1.1},{x=q.x+fx,y=q.y+fy,z=z+1.1}) then return h.finish(r,"Heist failed: something is in the way") end
        local k=vh.find_model("stockade") local e=k and vh.spawn_vehicle(k,{x=q.x,y=q.y,z=z+0.8},q.h)
        if not e then return h.finish(r,"Heist failed: no truck") end
        if h.now()~=r then return h.drop(e,true) end
        r.old[#r.old+1]={e=e,drives=true} r[name]=e
        native("PHYSICS::ACTIVATE_PHYSICS",e) vh.wait(600) if h.now()~=r then return end
        native("_UNNAMED::_0x6641A3E95C5A9BCF",e,look)
        return e
    end
    local function alarm(r,why)
        if r.alarm then return end
        r.alarm=vh.ticks() vh.log("Truck heist: alarm, "..why) vh.notify("The guards saw it. The police are coming.")
        police(3) K.enemies() K.fight(r)
    end
    local function lunch(r) -- the real one, and its two guards at the door
        r.set=true
        h.guard(r,"bank truck",function()
            local e=truck(r,S.real,Y.marked[1],"real") if not e then return end
            native("VEHICLE::SET_VEHICLE_DOORS_LOCKED",e,2)
            for _,q in ipairs(S.table_) do
                local w={x=q[1],y=q[2],z=S.real.z} local z=h.land(w) or w.z
                local m=vh.find_model("s_m_x_aa_armoredtruckdriver_00") local g=m and vh.spawn_ped(m,{x=w.x,y=w.y,z=z},q[3] or math.pi/2)
                if g then
                    if h.now()~=r then return h.drop(g) end
                    r.foes[#r.foes+1]=g native("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS",g,true) vh.wait(150)
                    r.health[g]=native("ENTITY::GET_ENTITY_HEALTH",g) h.clip(g,"ambient@scenarios@stand@guard@unarmed@male_a@average@base")
                end
            end
            vh.log("Truck heist: the bank truck stands there, "..#r.foes.." guards")
        end)
    end
    S.scene=lunch -- to look at the place without playing
    local function back(r) -- lunch is over: to their truck, or to your copy, which they take for it
        r.over=true vh.log("Truck heist: lunch is over")
        h.guard(r,"guards back",function()
            local from,goal=vh.ticks(),r.taken and r.copy or r.real
            for i,g in ipairs(r.foes) do if not K.dead(g) and there(goal) then local q=at(goal) native("TASK::TASK_GO_TO_COORD_ANY_MEANS",g,{x=q.x-3,y=q.y+i-1.5,z=q.z},1.0,nil,false,0,0.0) end end
            while h.now()==r and not r.alarm and vh.ticks()-from<40000 do
                vh.wait(300) if h.now()~=r then return end
                for _,g in ipairs(r.foes) do
                    if not K.dead(g) and far(at(g),S.real)<14 then
                        if not r.taken or not there(r.copy) or far(at(r.copy),S.real)>S.room+8 then return alarm(r,"they came back") end
                        vh.log("Truck heist: they took the copy for theirs") r.fooled=true return
                    end
                end
            end
        end)
    end
    local function show(r,key,make) if r.shown~=key then r.shown=key h.pin(r,make) end end
    local function onto(e) return function() return vh.marker_add_for(e,"objective") end end
    local function spot(q) return function() return vh.marker_add(q,"objective") end end
    local left=K.left
    function S.look(r,p) -- four times a second
        if native("ENTITY::IS_ENTITY_DEAD",me())==true then return h.finish(r,"Heist failed: you died") end
        if r.step=="go" then
            if not r.making and far(p,S.home)<S.build then r.making=true h.guard(r,"your truck",function() local e=truck(r,S.home,Y.marked[1],"copy") if e and h.now()==r then native("VEHICLE::SET_VEHICLE_DOORS_LOCKED",e,1) r.step="drive" end end) end
            return
        end
        if not r.taken and K.dead(r.copy) then return h.finish(r,"Heist failed: your truck was destroyed") end
        if r.set and r.real and r.step~="deliver" and r.step~="unload" and r.step~="handing" and K.dead(r.real) then return h.finish(r,"Heist failed: the bank truck was destroyed") end
        if not r.set and aboard(r.copy) and far(p,S.real)<S.build then lunch(r) end
        if not r.alarm and far(p,S.real)<S.away then for _,g in ipairs(r.foes) do local hp=there(g) and native("ENTITY::GET_ENTITY_HEALTH",g) if hp and not r.alarm and (K.dead(g) or hp and r.health[g] and hp<r.health[g]) then alarm(r,"a guard was hurt") end end end
        if r.real and not r.ends and far(p,S.real)<S.near then r.ends=vh.ticks()+S.lunch*1000 end
        if r.ends and not r.over and vh.ticks()>r.ends then back(r) end
        if r.step=="drive" then
            local on=aboard(r.copy) show(r,on and "real" or "copy",on and spot(S.real) or onto(r.copy))
        elseif r.step=="swap" or r.step=="lock" or r.step=="take" then
            show(r,"swap",onto(r.real))
            if r.step=="take" and aboard(r.real) then r.taken=vh.ticks() r.step="home" vh.log("Truck heist: in the bank truck, "..(r.help.keys and "with the keys" or "lock broken")) end
        elseif r.step=="home" or r.step=="rip" then
            local on=aboard(r.real) show(r,on and "home" or "onfoot",on and spot(S.home) or onto(r.real))
            if not r.help.tracker and not r.noticed and vh.ticks()-r.taken>S.notice and far(at(r.real),S.real)>S.away then
                r.noticed,r.tracked=true,true vh.log("Truck heist: tracked") vh.notify("They are tracking the truck. Stop and rip the tracker out.") police(S.stars)
            elseif r.tracked and stars()==0 then -- as long as it sends, they find you again
                r.calm=r.calm or vh.ticks() if vh.ticks()-r.calm>8000 then r.calm=nil police(S.stars) end
            else r.calm=nil end
        elseif r.step=="deliver" then
            if r.area and far(p,r.area)<105 then h.site(r) end
            if r.goal and K.dead(r.goal) then return h.finish(r,"Heist failed: the buyer died") end
            local b=left(r) if tostring(b)~=tostring(r.lost) then r.lost=b h.pin(r,b and onto(b) or r.goal and there(r.goal) and onto(r.goal) or spot(r.area)) end -- show the bag, then the buyer again
        end
    end
    local function extra(r) return r.step=="take" and there(r.real) and onFoot() and far(at(me()),at(r.real))<S.reach end -- unlocked, and the guards still have lunch
    function S.frame(r)
        h.finds.frame(r,r.find and extra(r))
        if (r.step=="lock" or r.step=="rip") then
            local now=vh.ticks() local lock=r.step=="lock" r.done=math.min(1,(r.done or 0)+(now-(r.at or now))/(lock and S.lock or S.rip)) r.at=now
            if lock and far(at(me()),at(r.real))>S.reach+1 or not lock and (not aboard(r.real) or not still(r.real)) then r.at=nil r.step=lock and "swap" or "home"
            elseif r.done>=1 then
                r.at,r.done=nil,nil
                if lock then r.step="take" native("VEHICLE::SET_VEHICLE_DOORS_LOCKED",r.real,1) vh.notify("The lock is open.") else r.step="home" r.tracked=false vh.notify("The tracker is out. Lose the police.") end
            end
        end
        if r.real and not r.alarm and #r.foes>0 and native("PED::IS_PED_SHOOTING",me())==true and far(at(me()),S.real)<S.gun then alarm(r,"a shot was heard") end
    end
    local function unload(r)
        r.step="unload" h.pin(r)
        h.guard(r,"bags",function()
            native("ENTITY::FREEZE_ENTITY_POSITION",r.real,true) native("TASK::TASK_LEAVE_ANY_VEHICLE",me(),0,0)
            for _=1,30 do if onFoot() then break end vh.wait(200) end vh.wait(800) if there(r.real) then native("ENTITY::FREEZE_ENTITY_POSITION",r.real,false) end if h.now()~=r then return end
            local k=vh.find_model("prop_am_con_bag_player_heist_01a") r.bags={}
            for _=1,2 do
                local q=at(me()) local e=k and vh.spawn_object(k,{x=q.x,y=q.y,z=q.z+0.4})
                if not e then return h.finish(r,"Heist failed: no bags") end
                if h.now()~=r then return h.drop(e) end
                r.bags[#r.bags+1]=e r.old[#r.old+1]={e=e} vh.wait(400) if h.now()~=r then return end
                native("ENTITY::SET_ENTITY_AS_MISSION_ENTITY",e,true,true)
                native("TASK::TASK_CARRIABLE",e,native("ENTITY::_GET_OPTIMAL_CARRY_CONFIG",e,0),me(),0,512) vh.wait(1800) if h.now()~=r then return end
            end
            local a=h.area(at(me())) if h.now()~=r then return end
            if not a then return h.finish(r,"Heist failed: no buyer found") end
            r.kind,r.area="fence",a r.site=nil r.step="deliver" r.shown=nil h.pin(r,spot(a)) vh.log("Truck heist: two bags, off to the buyer")
        end)
    end
    local function hand(r)
        r.step="handing" h.fade(600,1500,700)
        h.guard(r,"money",function() vh.wait(900) for _,b in ipairs(r.bags) do h.delete(b) end vh.wait(1300) if h.now()==r then h.paid(r) end end)
    end
    function S.ask(r)
        if r.step=="drive" and r.real and aboard(r.copy) and far(at(r.copy),S.real)<S.room then
            if not still(r.copy) then return "Stop to park" end
            return "[E] Leave your truck here",function() r.step="swap" native("TASK::TASK_LEAVE_ANY_VEHICLE",me(),0,0) end
        elseif r.step=="lock" then return "Breaking the lock   "..math.floor((r.done or 0)*100).."%"
        elseif r.step=="rip" then return "Ripping the tracker out   "..math.floor((r.done or 0)*100).."%"
        elseif r.step=="swap" and onFoot() and there(r.real) and far(at(me()),at(r.real))<S.reach then
            if r.help.keys then return "[E] Unlock the truck",function() r.step="take" native("VEHICLE::SET_VEHICLE_DOORS_LOCKED",r.real,1) end end
            return "[E] Break the lock",function() r.step,r.at="lock",nil end
        elseif r.find and extra(r) then return h.finds.ask(r,true)
        elseif r.step=="home" and aboard(r.real) then
            if r.tracked then return still(r.real) and "[E] Rip out the tracker" or "Stop to rip out the tracker",still(r.real) and function() r.step,r.at="rip",nil end or nil end
            if far(at(r.real),S.home)<S.hide then
                if stars()>0 then return "Lose the police first" end
                if not still(r.real) then return "Stop to unload" end
                return "[E] Unload the money",unload
            end
        elseif r.step=="deliver" and r.goal and there(r.goal) and onFoot() and far(at(me()),at(r.goal))<2.4 then
            if stars()>0 then return "Lose the police first" end
            local n=K.short(r) if n>=#r.bags then return "Pick up the bag" elseif n>0 then return "[E] Hand over one bag",function() r.part=1-n/#r.bags hand(r) end end
            return "[E] Hand over the money",hand
        end
    end
    function S.hint(r)
        if not r.ends or r.over or r.taken and far(at(me()),S.real)>S.away then return end
        local s=math.max(0,(r.ends-vh.ticks())//1000) return ("The guards come back in %d:%02d"):format(s//60,s%60)
    end
    function S.line(r)
        if r.step=="go" then return "Get your truck" end
        if r.step=="drive" then return not aboard(r.copy) and "Get in your truck" or far(at(r.copy),S.real)<S.near and "Park by the bank truck" or "Drive to the bank truck" end
        if r.step=="swap" then return "Get in the bank truck" elseif r.step=="lock" then return "Stay by the truck" elseif r.step=="take" then return "Get in the bank truck" end
        if r.step=="home" then return not aboard(r.real) and "Get back in the bank truck" or r.tracked and "Rip out the tracker" or stars()>0 and "Lose the police" or "Drive to the hiding place" end
        if r.step=="rip" then return "Stay in the truck" end
        if r.step=="deliver" then return left(r) and "Pick up the bag" or stars()>0 and "Lose the police" or "Take the money to the buyer" end
        return ""
    end
    return S
end
