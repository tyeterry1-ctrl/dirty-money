-- The loud cash truck heist: stop the bank truck on its round, blow the back open, take the money, lose the police.
-- help: cop = he keeps it at 2 stars, ride = {model,x,y,z,h}: the getaway car, at the villa. The heist starts with getting in.
-- h: the same helpers as truck_quiet.lua (area, site, paid), and suit(r) if there is one: puts the outfits on. T: the tail, for its route and how it drives
return function(h,Y,T)
    local A={build=260,go=75,far=250,lost=450,patience=20000,flee=24.0,block=5000,ram=0.12,hear=70,crew=2,reach=1.7,fuse=6000,away=100,stars=4,cop=2,ride=250} -- metres, m/s, ms; ram: how much of its body it can take before it stops
    -- From the middle of the truck: where to stand at the back, and where the charge sticks. doors: the back ones
    -- crew: both in the cab. Men in the back open its doors when they get out
    -- The escort car: gap metres behind the truck (its nose has to stay clear of the back doors), mode -1: right behind it
    A.escort={cars={"granger","baller2"},men=2,gap=14.0,mode=12,wait=50000,late=90}
    A.rear={x=0.0,y=-5.0,z=0.0} A.charge={x=0.15,y=-3.75,z=0.9} A.turn={x=0,y=0,z=0} A.doors={2,3} A.blast=0 A.power=0.6
    local K,native,me,there,at,far,aboard=Y.kit,h.native,h.me,h.there,h.at,h.far,h.aboard
    local function stars() return native("PLAYER::GET_PLAYER_WANTED_LEVEL",me()) or 0 end
    local function speed(e) return there(e) and native("ENTITY::GET_ENTITY_SPEED",e) or 0 end
    local function onFoot() return native("PED::IS_PED_IN_ANY_VEHICLE",me(),false,false,false)~=true end
    local function show(r,key,make) if r.shown~=key then r.shown=key h.pin(r,make) end end
    local function onto(e) return function() return vh.marker_add_for(e,"objective") end end
    local function spot(q) return function() return vh.marker_add(q,"objective") end end
    local function off(e,o) return native("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS",e,o) end
    local before -- how many stars the game allowed, while the cop holds it down
    function A.tidy() if before then native("PLAYER::SET_MAX_WANTED_LEVEL",before) before=nil end end
    local function police(r,n) -- n: how many, if not as here
        n=r.help.cop and A.cop or n or A.stars
        if r.help.cop and not before then before=native("PLAYER::GET_MAX_WANTED_LEVEL") or 0 if before<=n then before=nil else native("PLAYER::SET_MAX_WANTED_LEVEL",n) end end
        if stars()<n then native("PLAYER::VI_RAISE_PLAYER_WANTED_LEVEL",me(),n) end
    end
    function A.start(help,free)
        local s=T.route.from
        if far(at(me()),s)<150 then vh.notify("The bank truck starts here. Come back from further away.") return end
        local r={setup="ambush",yard=true,mod=A,free=free,help=help or {},step="go",s=s,foes={},old={},blacks={},alert={},health={},cab={},leg=1,dents=0} -- cab: the men in the truck, the first drives. foes: they and the escort
        if h.suit then h.suit(r) end
        h.pin(r,spot(s))
        return r
    end
    local function follow(r,fast) -- the escort car keeps behind the truck
        local c=r.escort if not c or c.out or K.dead(c.men[1]) or not there(c.car) or not there(r.truck) then return end
        native("VEHICLE::SET_VEHICLE_ENGINE_ON",c.car,true,true,false)
        native("TASK::TASK_VEHICLE_MISSION",c.men[1],c.car,r.truck,A.escort.mode,(fast or T.speed)+2.5,T.flags,A.escort.gap,5.0,true) -- TASK_VEHICLE_ESCORT only crawls (tried in the game)
    end
    local function drive(r,fast)
        follow(r,fast)
        if K.dead(r.driver) or not there(r.truck) then return end
        local q=T.route.stops[1]
        native("VEHICLE::SET_VEHICLE_ENGINE_ON",r.truck,true,true,false)
        native("TASK::TASK_VEHICLE_DRIVE_TO_COORD",r.driver,r.truck,{x=q.x,y=q.y,z=q.z},fast or T.speed,0,native("ENTITY::GET_ENTITY_MODEL",r.truck) or 0,T.flags,3.0,-1.0)
    end
    local function build(r)
        r.building=true
        h.guard(r,"bank truck",function()
            local s=r.s
            if not K.clear(r,{x=s.x+math.sin(s.h)*3.2,y=s.y-math.cos(s.h)*3.2,z=s.z+1.1},{x=s.x-math.sin(s.h)*3.2,y=s.y+math.cos(s.h)*3.2,z=s.z+1.1}) then return h.finish(r,"Heist failed: something is in the way") end
            local k=vh.find_model("stockade") local e=k and vh.spawn_vehicle(k,{x=s.x,y=s.y,z=s.z+0.8},s.h)
            if not e then return h.finish(r,"Heist failed: no truck") end
            if h.now()~=r then return h.drop(e,true) end
            r.old[#r.old+1]={e=e,drives=true}
            native("PHYSICS::ACTIVATE_PHYSICS",e) vh.wait(600) if h.now()~=r then return end
            native("_UNNAMED::_0x6641A3E95C5A9BCF",e,Y.marked[1]) native("VEHICLE::SET_VEHICLE_DOORS_LOCKED",e,2)
            for i=1,A.crew do
                local m=vh.find_model("s_m_x_aa_armoredtruckdriver_00") local g=m and vh.spawn_ped(m,{x=s.x+3,y=s.y+i,z=s.z+0.5},s.h)
                if g and h.now()~=r then return h.drop(g) end
                if g then
                    native("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS",g,true) native("PED::SET_PED_INTO_VEHICLE",g,e,i-2)
                    vh.wait(100) if h.now()~=r then return h.drop(g) end
                    if native("PED::IS_PED_IN_VEHICLE",g,e,false,false,false)==true then r.foes[#r.foes+1]=g r.cab[#r.cab+1]=g r.health[g]=native("ENTITY::GET_ENTITY_HEALTH",g) else h.delete(g) end -- no seat for him
                end
            end
            if #r.foes==0 then return h.finish(r,"Heist failed: no guards") end
            r.truck,r.driver=e,r.foes[1] r.body=native("VEHICLE::GET_VEHICLE_BODY_HEALTH",e)
            r.step="wait" show(r,"truck",onto(e)) vh.log("Ambush: the truck is ready, "..#r.foes.." guards")
            A.behind(r)
        end)
    end
    function A.behind(r) -- the escort car. Without room for it, or with the player too near already, the truck goes alone
        local s,o=r.s,A.escort local fx,fy=-math.sin(s.h),math.cos(s.h)
        local q={x=s.x-fx*o.gap,y=s.y-fy*o.gap,z=s.z}
        if not K.clear(r,{x=q.x-fx*3.2,y=q.y-fy*3.2,z=q.z+1.1},{x=q.x+fx*3.2,y=q.y+fy*3.2,z=q.z+1.1}) then return vh.log("Ambush: no room for the escort") end
        if r.step~="wait" or r.alarm or far(at(me()),q)<o.late then return vh.log("Ambush: too late for the escort") end
        local k for _,n in ipairs(o.cars) do k=k or vh.find_model(n) end
        local e=k and vh.spawn_vehicle(k,{x=q.x,y=q.y,z=(h.land(q) or q.z)+0.7},s.h) if not e then return vh.log("Ambush: no escort car") end
        if h.now()~=r then return h.drop(e,true) end
        r.old[#r.old+1]={e=e,drives=true}
        native("PHYSICS::ACTIVATE_PHYSICS",e) vh.wait(600) if h.now()~=r then return end
        if not there(e) or far(at(e),q)>1.5 or (native("ENTITY::GET_ENTITY_UPRIGHT_VALUE",e) or 1)<0.9 then h.delete(e) return vh.log("Ambush: the escort does not stand there") end
        local c={car=e,men={}}
        for i=1,o.men do
            local m=vh.find_model("s_m_x_aa_armoredtruckdriver_00") local g=m and vh.spawn_ped(m,{x=q.x+3,y=q.y+i,z=q.z+0.5},s.h)
            if g and h.now()~=r then return h.drop(g) end
            if g then
                native("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS",g,true) native("PED::SET_PED_INTO_VEHICLE",g,e,i-2)
                vh.wait(100) if h.now()~=r then return h.drop(g) end
                if native("PED::IS_PED_IN_VEHICLE",g,e,false,false,false)==true then c.men[#c.men+1]=g r.foes[#r.foes+1]=g r.health[g]=native("ENTITY::GET_ENTITY_HEALTH",g) else h.delete(g) end
            end
            if #c.men<i and i==1 then h.delete(e) return vh.log("Ambush: nobody to drive the escort") end
        end
        r.escort=c vh.log("Ambush: an escort car with "..#c.men.." guards")
        if r.step=="roll" then follow(r,r.alarm and A.flee or nil) elseif r.step~="wait" then A.out(r) end
    end
    function A.out(r,here) -- its men get out by their own doors and fight. here: at once, else they drive up to the truck first
        local c=r.escort if not c or c.out then return end c.out=true K.enemies()
        h.guard(r,"escort",function()
            local from=vh.ticks()
            while not here and h.now()==r and vh.ticks()-from<8000 and not K.dead(c.men[1]) and not K.dead(c.car) and there(r.truck) and far(at(c.car),at(r.truck))>A.escort.gap+4 and (speed(c.car)>1 or vh.ticks()-from<2500) do vh.wait(150) end
            if h.now()~=r then return end
            if not K.dead(c.men[1]) and there(c.car) then native("TASK::TASK_VEHICLE_TEMP_ACTION",c.men[1],c.car,27,4000) end
            from=vh.ticks() while h.now()==r and vh.ticks()-from<4000 and speed(c.car)>1.5 do vh.wait(150) end
            if h.now()~=r then return end
            for _,g in ipairs(c.men) do if not K.dead(g) then native("TASK::TASK_LEAVE_ANY_VEHICLE",g,0,0) end end
            vh.wait(1400) if h.now()==r then vh.log("Ambush: the escort is out") K.fight(r,c.men,true) end
        end)
    end
    local function ride(r) -- the player's own getaway car
        r.riding=true local q=r.help.ride
        h.guard(r,"getaway car",function()
            if h.park and (q.name or q.key) then -- as the setup saved it: its parts, its plate, out of sight
                local e,ours=h.park(q,function() return h.now()==r end)
                if not e then if ours~="over" then r.noride=true vh.log("Ambush: no getaway car: "..tostring(ours)) end return end
                r.ride=e if not ours then return end
                local mine={e=e,drives=true} r.old[#r.old+1]=mine
                -- one car, not two: if the player's own turns up in the same place, that is the getaway car and ours goes
                while h.twin and h.now()==r and there(e) and not aboard(e) and not r.rode do
                    local t=far(at(me()),q)<140 and h.twin(q,e)
                    if t and h.now()==r and not aboard(e) then
                        for i,x in ipairs(r.old) do if x==mine then table.remove(r.old,i) break end end
                        r.ride=t if r.shown=="ride" then r.shown=nil end h.delete(e)
                        native("VEHICLE::SET_VEHICLE_DOORS_LOCKED",t,1) vh.log("Ambush: the player's own car is there, the copy is gone") return
                    end
                    vh.wait(700)
                end
                return
            end
            local k=type(q.model)=="number" and q.model or vh.find_model(q.model)
            native("STREAMING::REQUEST_COLLISION_AT_COORD",{x=q.x+0.0,y=q.y+0.0,z=q.z+0.0})
            local z for _=1,60 do z=h.land(q) if z then break end vh.wait(0) end if h.now()~=r then return end
            local e=k and vh.spawn_vehicle(k,{x=q.x+0.0,y=q.y+0.0,z=(z or q.z)+0.7},(q.h or 0)+0.0)
            if not e then return vh.log("Ambush: no getaway car") end
            if h.now()~=r then return h.drop(e,true) end
            r.old[#r.old+1]={e=e,drives=true} r.ride=e native("VEHICLE::SET_VEHICLE_DOORS_LOCKED",e,1)
        end)
    end
    -- From the villa: first into the getaway car, then to the job in it. True while they still have to. Over when they are in, when there is
    -- no car after all, or when they went without it. Not for a car that was left somewhere else (an older save), nor back at the checkpoint
    function A.fetch(r,p)
        local q=r.help.ride r.get=nil
        if r.fetched or not q then return false end
        local car=r.ride r.asked=r.asked or vh.ticks()
        if q.now or not h.villa or far(q,h.villa)>h.villa.reach+10 or far(p,q)>220 or r.noride or car and (not there(car) or K.dead(car) or aboard(car)) or not car and vh.ticks()-r.asked>15000 then
            r.fetched=true return false
        end
        r.get=true show(r,car and "ride" or "soon",car and onto(car) or nil)
        return true
    end
    local function flee(r,why) if r.alarm then return end r.alarm=vh.ticks() vh.log("Ambush: they know, "..why) police(r) drive(r,A.flee) end
    local function stop(r,why)
        r.step="stopping" vh.log("Ambush: stopped, "..why)
        if not r.alarm then r.alarm=vh.ticks() end
        police(r) K.enemies() A.out(r)
        h.guard(r,"guards",function()
            if not K.dead(r.driver) then native("TASK::TASK_VEHICLE_TEMP_ACTION",r.driver,r.truck,27,4000) end -- on the brakes
            local from=vh.ticks() while h.now()==r and vh.ticks()-from<6000 and speed(r.truck)>1.5 do vh.wait(150) end
            if h.now()~=r then return end
            native("VEHICLE::SET_VEHICLE_ENGINE_ON",r.truck,false,true,false) native("VEHICLE::SET_VEHICLE_UNDRIVEABLE",r.truck,true)
            for _,g in ipairs(r.cab) do if not K.dead(g) then native("TASK::TASK_LEAVE_ANY_VEHICLE",g,0,0) end end
            r.step="fight" show(r,"back",onto(r.truck))
            vh.wait(1400) if h.now()==r then K.fight(r,r.cab,true) end
        end)
    end
    -- In its way: ahead of it, close and standing still. In a car it has to stand across the road or face the truck, or it is only a queue at a light
    local function blocked(r,p,d)
        if d>13 or speed(r.truck)>0.8 then return false end
        local t,w=at(r.truck),native("ENTITY::GET_ENTITY_HEADING",r.truck)
        local function ahead(q) local m=far(q,t) return m>0.5 and m<13 and (-(q.x-t.x)*math.sin(w)+(q.y-t.y)*math.cos(w))/m>0.7 end
        if onFoot() and ahead(p) then return true end
        local c=native("PLAYER::GET_PLAYERS_LAST_VEHICLE")
        if not there(c) or h.same(c,r.truck) or speed(c)>0.8 or not ahead(at(c)) then return false end
        return math.cos(native("ENTITY::GET_ENTITY_HEADING",c)-w)<0.75
    end
    local function burst(e) for i=0,5 do if native("VEHICLE::IS_VEHICLE_TYRE_BURST",e,i,false)==true then return true end end return false end
    local function nudged(r,t,d) -- the escort sits right at the truck, nearer than the player: that was its own bump
        local c=r.escort if not c or not there(c.car) then return false end
        local m=far(at(c.car),t) return m<8.5 and m<d
    end
    local function trail(r) -- the escort: out of the race, or held up by traffic
        local c=r.escort if not c or c.out then return end
        if K.dead(c.car) or K.dead(c.men[1]) or burst(c.car) then flee(r,"the escort is hit") return A.out(r,true) end
        -- the truck waits for it like a convoy does, but not forever: lights and traffic come between them
        local gap,now=far(at(c.car),at(r.truck)),vh.ticks()
        local want=not r.alarm and (c.slow or 0)<A.escort.wait and (gap>50 and 3.5 or gap>26 and 6.0) or nil
        if want then c.slow=(c.slow or 0)+math.min(1000,now-(c.tick or now)) end c.tick=now
        if want~=c.pace then c.pace=want if not r.alarm then native("TASK::SET_DRIVE_TASK_CRUISE_SPEED",r.driver,want or T.speed) end end
        if speed(c.car)>1 or speed(r.truck)<2 then c.still=nil else
            c.still=c.still or vh.ticks() if vh.ticks()-c.still>4000 then c.still=nil follow(r,r.alarm and A.flee or nil) end
        end
    end
    local function roll(r,p) -- four times a second, while it drives
        local t=at(r.truck) local d=far(p,t)
        if K.dead(r.driver) then return stop(r,"the driver is down") end
        if burst(r.truck) then return stop(r,"a tyre is flat") end
        local body=native("VEHICLE::GET_VEHICLE_BODY_HEALTH",r.truck) or r.body or 1
        if r.body and body<r.body-0.01 and d<10 and not onFoot() and not nudged(r,t,d) then
            r.dents=r.dents+r.body-body if r.dents>=A.ram then return stop(r,"rammed") end flee(r,"it was hit")
        end
        r.body=body
        for _,g in ipairs(r.foes) do local hp=native("ENTITY::GET_ENTITY_HEALTH",g) if K.dead(g) or hp and r.health[g] and hp<r.health[g] then flee(r,"a guard was hurt") break end end
        trail(r)
        if blocked(r,p,d) then r.held=r.held or vh.ticks() if vh.ticks()-r.held>A.block then return stop(r,"blocked") end else r.held=nil end
        if far(t,T.route.stops[1])<12 then return h.finish(r,"Heist failed: the truck reached its stop") end
        if d>A.lost then return h.finish(r,"Heist failed: the truck got away") end
        if d>A.far then r.gone=r.gone or vh.ticks() if vh.ticks()-r.gone>A.patience then return h.finish(r,"Heist failed: the truck got away") end else r.gone=nil end
        -- traffic: told again now and then
        if speed(r.truck)>1 then r.still=nil elseif not r.held then r.still=r.still or vh.ticks() if vh.ticks()-r.still>12000 then r.still=vh.ticks() drive(r,r.alarm and A.flee or nil) end end
    end
    local OUT={go=true,wait=true,roll=true,stopping=true,fight=true,placing=true,fuse=true,open=true,taking=true} -- the money is still in it
    local left=K.left
    function A.look(r,p)
        if native("ENTITY::IS_ENTITY_DEAD",me())==true then return h.finish(r,"Heist failed: you died") end
        if r.help.ride and not r.riding and far(p,r.help.ride)<A.ride then ride(r) end
        if r.step=="go" then if not r.building and far(p,r.s)<A.build then build(r) end if not A.fetch(r,p) and r.shown then show(r,"start",spot(r.s)) end return end
        if OUT[r.step] and (not there(r.truck) or K.dead(r.truck)) then return h.finish(r,"Heist failed: the truck was destroyed") end
        if r.step=="wait" then
            if far(p,r.s)<A.go or r.alarm then r.step="roll" drive(r,r.alarm and A.flee or nil) vh.log("Ambush: off it goes") end
        elseif r.step=="roll" then roll(r,p)
        elseif r.step=="fight" or r.step=="open" then
            if far(p,at(r.truck))>A.lost then return h.finish(r,"Heist failed: you left the money") end
        else A.home(r,p) end
    end
    function A.home(r,p) -- with the bags: away from r.from (or the truck), then to the buyer. Also for the bank
        if r.step=="escape" then
            local car=r.ride and not K.dead(r.ride) and r.ride or nil
            if car and aboard(car) then r.rode=true end
            local want=car and not r.rode -- in another car too, until they have been in it
            local bag=left(r) if bag then show(r,"bag "..tostring(bag),onto(bag)) else show(r,want and "ride" or "none",want and onto(car) or nil) end
            if stars()==0 and far(p,r.from or at(r.truck))>A.away and not bag and not r.asking then
                r.asking=true
                h.guard(r,"buyer",function()
                    local a=h.area(at(me())) if h.now()~=r then return end
                    if not a then return h.finish(r,"Heist failed: no buyer found") end
                    A.tidy() r.kind,r.area="fence",a r.site=nil r.step="deliver" r.shown=nil h.pin(r,spot(a)) vh.log("Ambush: lost the police, off to the buyer")
                end)
            end
        elseif r.step=="deliver" then
            if r.area and far(p,r.area)<105 then h.site(r) end
            if r.goal and K.dead(r.goal) then return h.finish(r,"Heist failed: the buyer died") end
            local b=left(r) if tostring(b)~=tostring(r.lost) then r.lost=b h.pin(r,b and onto(b) or r.goal and there(r.goal) and onto(r.goal) or spot(r.area)) end -- show the bag, then the buyer again
        end
    end
    local function blow(r)
        r.step="open" r.ends=nil
        h.guard(r,"blast",function()
            local q=off(r.truck,A.charge)
            native("ENTITY::SET_ENTITY_INVINCIBLE",r.truck,true) native("ENTITY::FREEZE_ENTITY_POSITION",r.truck,true) -- the money has to stay whole, and the blast would push the truck metres away
            h.delete(r.bomb) r.bomb=nil
            native("FIRE::ADD_EXPLOSION",q,A.blast,A.power,true,false,0.6)
            for _,i in ipairs(A.doors) do native("VEHICLE::SET_VEHICLE_DOOR_OPEN",r.truck,i,false,true) end
            vh.log("Ambush: the back is open") vh.wait(1500)
            if there(r.truck) then native("ENTITY::SET_ENTITY_INVINCIBLE",r.truck,false) native("ENTITY::FREEZE_ENTITY_POSITION",r.truck,false) end
        end)
    end
    local function behind(r) local q,p=off(r.truck,A.rear),at(me()) return onFoot() and far(p,q)<A.reach and math.abs(p.z-q.z)<3 end
    local function extra(r) return r.step=="escape" and there(r.truck) and behind(r) end -- both bags first: the police are called by then
    function A.frame(r)
        if r.mod==A then h.finds.frame(r,r.find and extra(r)) end
        if r.step=="fuse" and vh.ticks()>=r.ends then blow(r) end
        if (r.step=="wait" or r.step=="roll") and not r.alarm and native("PED::IS_PED_SHOOTING",me())==true and there(r.truck) and far(at(me()),at(r.truck))<A.hear then flee(r,"a shot was heard") end
    end
    local function place(r)
        r.step="placing"
        h.guard(r,"charge",function()
            h.grab(off(r.truck,A.charge),function()
                local k=vh.find_model("prop_am_cs_shapecharge_01a") local q=at(r.truck)
                local e=k and vh.spawn_object(k,{x=q.x,y=q.y,z=q.z+5})
                for _=1,3 do if e or not k or h.now()~=r then break end vh.wait(200) e=vh.spawn_object(k,{x=q.x,y=q.y,z=q.z+5}) end -- the game can be slow to load it
                if h.now()~=r then if e then h.drop(e) end return end
                if not e then error("no charge",0) end
                if h.now()~=r then return h.drop(e) end
                r.old[#r.old+1]={e=e} r.bomb=e
                native("ENTITY::ATTACH_ENTITY_TO_ENTITY",e,r.truck,0,A.charge,A.turn,false,false,false,false,2) native("ENTITY::SET_ENTITY_COLLISION",e,false,false,false)
            end)
            if h.now()==r then r.step="fuse" r.ends=vh.ticks()+A.fuse end
        end)
    end
    local function take(r)
        r.step="taking"
        h.guard(r,"bags",function()
            h.grab(r.money or off(r.truck,A.charge),function() end) if h.now()~=r then return end
            local k=vh.find_model("prop_am_con_bag_player_heist_01a") r.bags={}
            for _=1,2 do
                local q=at(me()) local e=k and vh.spawn_object(k,{x=q.x,y=q.y,z=q.z+0.4})
                if not e then return h.finish(r,"Heist failed: no bags") end
                if h.now()~=r then return h.drop(e) end
                r.bags[#r.bags+1]=e r.old[#r.old+1]={e=e} vh.wait(400) if h.now()~=r then return end
                native("ENTITY::SET_ENTITY_AS_MISSION_ENTITY",e,true,true)
                native("TASK::TASK_CARRIABLE",e,native("ENTITY::_GET_OPTIMAL_CARRY_CONFIG",e,0),me(),0,512) vh.wait(1800) if h.now()~=r then return end
            end
            if not r.hush then police(r) end r.step="escape" vh.log("Ambush: two bags, now away from here")
        end)
    end
    local function hand(r)
        r.step="handing" h.fade(600,1500,700)
        h.guard(r,"money",function() vh.wait(900) for _,b in ipairs(r.bags) do h.delete(b) end vh.wait(1300) if h.now()==r then h.paid(r) end end)
    end
    function A.ask(r)
        if r.step=="fight" and behind(r) then
            return "[E] Place the explosives",place
        elseif r.step=="open" and behind(r) then return "[E] Take the money",take
        elseif r.find and extra(r) then return h.finds.ask(r,true)
        elseif r.step=="deliver" and r.goal and there(r.goal) and onFoot() and far(at(me()),at(r.goal))<2.4 then
            if stars()>0 then return "Lose the police first" end
            local n=K.short(r) if n>=#r.bags then return "Pick up the bag" elseif n>0 then return "[E] Hand over one bag",function() r.part=1-n/#r.bags hand(r) end end
            return "[E] Hand over the money",hand
        end
    end
    function A.hint(r)
        if r.step=="fuse" then return "It blows in "..math.max(0,math.ceil((r.ends-vh.ticks())/1000)) end
    end
    function A.line(r)
        if r.step=="go" then return r.get and "Get in the getaway car" or "Go to the bank" end
        if r.step=="wait" then return "Find the bank truck" end
        if r.step=="roll" then return there(r.truck) and far(at(me()),at(r.truck))>A.far and "The truck is getting away" or "Stop the bank truck" end
        if r.step=="stopping" then return "Stop the bank truck" end
        if r.step=="fight" then return "Blow the back doors open" elseif r.step=="fuse" then return "Get away from the truck" end
        if r.step=="open" then return "Take the money" end
        if r.step=="escape" then
            if left(r) then return "Pick up the bag" end
            if r.shown=="ride" then return "Get to the getaway car" end
            return stars()>0 and "Lose the police" or "Leave the area"
        end
        if r.step=="deliver" then return left(r) and "Pick up the bag" or stars()>0 and "Lose the police" or "Take the money to the buyer" end
        return ""
    end
    A.kit={police=police,ride=ride,take=take,left=left} -- for the bank
    return A
end
