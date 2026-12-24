-- The loud car heist: in armed, the alarm, take the car, out through the glass, through the roadblock that shuts behind
-- the player, without police to the Pay n Spray of the setup, deliver.
-- The more the car is damaged, the less it pays. Free for now (J.loud()): it takes and pays nothing until its setups exist.
return function(h)
    local L={share=0.7,least=0.3,stars=3,reach=14, -- what it pays next to quiet; the least a wreck still pays
        door=16,drop={900,1600},
        posts={{-1613.5,-1882.0},{-1621.5,-1885.5},{-1611.5,-1889.5},{-1617.0,-1896.0}}} -- where the guards stand, in the showroom
    -- The game's own Pay 'n' Sprays (interior int_pns_2_gfa_bespoke), found in a scan of the map
    L.sprays={{x=-1574.5,y=-1635.7,z=3.6}, -- Salton, in front of its door
        {x=-637.4,y=-253.1,z=2.0},{x=-1833.7,y=357.8,z=2.3},{x=-2956.8,y=-3443.1,z=8.0},{x=124.6,y=289.3,z=2.0},{x=-1129.0,y=1208.7,z=4.3},{x=1831.9,y=916.0,z=2.9},
        {x=1478.2,y=2146.3,z=4.4},{x=-6308.2,y=-669.1,z=6.6},{x=-6451.6,y=3253.0,z=3.7},{x=-6576.4,y=3905.1,z=6.6},{x=-6432.8,y=-6282.4,z=1.6}}
    L.driver="a_m_x_aa_genpoppatriots_casual_mixed_mid_00" L.second={400,900} -- who drives the two cars; how far off the second one waits
    L.gangs={"guardia","polillanegra","m7mara","san4san"} L.deal=5000 L.waves={3,4} -- what the gang wants; how many come for the buyer
    -- ViceMenu's paints, main and second colour. Each is a part of the car, so the damage stays as it is
    L.paints={{"Harbor Grey",0x1e999670,0xb0a8ab70},{"Mahogany",0xbd7415b9,0xfa3e35a5},{"Yellow Bird",0x05f909b9,0xa999392e},{"Dark Beige",0xad4290f0,0xec6a476b},
        {"Pistachio Green",0x61474f9a,0x72f3a38b},{"Dark Blue",0xb0682ddc,0xcfb2612e},{"Harbor Blue",0xf2e0d1bb,0x011c9f39},{"Pure Violet",0x157f8ff3,0x41439184}}
    local native,me,there,at,far,aboard=h.native,h.me,h.there,h.at,h.far,h.aboard
    local GUARDS=vh.joaat("DM_HEIST_GUARDS")
    local plan=require("car_roadblock")(native,0xFF4FB4)
    -- People who are down and bleeding out (the yellow hit marker) count as dead
    local function dead(e) return not there(e) or native("ENTITY::IS_ENTITY_DEAD",e)==true or native("ENTITY::IS_ENTITY_A_PED",e)==true and native("PED::IS_PED_FATALLY_INJURED",e)==true end
    local function stars() return (native("PLAYER::GET_PLAYER_WANTED_LEVEL",me()) or 0)>0 end
    local function slow(e) return native("ENTITY::GET_ENTITY_SPEED",e)<=0.6 end
    -- The worst it has been in: a repair on the way does not bring the money back
    local function shape(r)
        if there(r.car) then r.worst=math.min(r.worst or 1,h.worth(r.car)) end
        return math.max(0,r.worst or 1)
    end
    local function price(r) return math.floor(r.pay*math.max(L.least,shape(r))/1000+0.5)*1000 end

    function L.start(c,gate,spray,help) -- help: gang, what was agreed with them; guard, the buyer pays more
        local r={loud=true,help=help or {},block_at=gate,shop_at=spray,c=c,step="go",spent=help and help.gang or 0,foes={},pay=math.floor(c.pay*L.share*(help and help.guard or 1)*(0.88+math.random()*0.24)/1000+0.5)*1000}
        h.pin(r,function() return vh.marker_add(h.shop,"objective") end)
        return r
    end
    -- Parked cars between the car and the road are out of the way for the heist. Never the player's own
    local function clear(r)
        if r.clearing or r.cleared and vh.ticks()-r.cleared<4000 then return end -- again and again: they load late
        r.clearing=true
        h.guard(r,"way out of the showroom",function()
            local n=0
            for y=-1897,-1885,1.5 do
                for _=1,4 do
                    if h.now()~=r then return end
                    local e=h.sweep({x=-1623,y=y,z=5.1},{x=-1641,y=y,z=5.1})
                    if not e or h.same(e,r.car) or h.same(e,r.mine) or aboard(e) then break end
                    local driver=native("VEHICLE::GET_PED_IN_VEHICLE_SEAT",e,-1)
                    if there(driver) then break end
                    h.hide(e) n=n+1
                end
            end
            r.clearing,r.cleared=nil,vh.ticks()
            if n>0 then vh.log("Car heist: "..n.." cars out of the way") end
        end)
    end
    local function guards(r)
        if r.posted then return end
        r.posted=true
        h.guard(r,"guards",function()
            pcall(native,"PED::ADD_RELATIONSHIP_GROUP",GUARDS,h.aligned)
            local mine=native("PED::GET_PED_RELATIONSHIP_GROUP_HASH",me())
            native("PED::SET_RELATIONSHIP_BETWEEN_GROUPS",5,GUARDS,mine) native("PED::SET_RELATIONSHIP_BETWEEN_GROUPS",5,mine,GUARDS)
            local key=vh.find_model("s_m_x_aa_securityguard_00")
            for i,q in ipairs(L.posts) do
                if h.now()~=r then return end
                local z=h.ground({x=q[1],y=q[2],z=h.shop.z})
                -- only where the showroom's floor is: not on a car, a desk or outside
                if key and z and math.abs(z-h.shop.z)<0.4 then
                    local ped=vh.spawn_ped(key,{x=q[1],y=q[2],z=z+1},math.atan(-(h.floor.x-q[1]),h.floor.y-q[2]))
                    if ped then
                        if h.now()==r then r.foes[#r.foes+1]=ped else h.drop(ped) return end
                        native("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS",ped,true)
                        vh.wait(200) h.clip(ped,"ambient@scenarios@stand@guard@unarmed@male_a@average@base")
                    end
                end
            end
            vh.log("Car heist: loud, guards "..#r.foes)
        end)
    end
    local function alarm(r)
        local mad=r.foes -- the list itself: getting in the car empties r.foes in the same moment
        r.alarm=vh.ticks()
        if there(r.car) then pcall(native,"VEHICLE::SET_VEHICLE_ALARM",r.car,true) end
        native("PLAYER::VI_RAISE_PLAYER_WANTED_LEVEL",me(),r.help.gang and L.stars-1 or L.stars)
        vh.notify(r.help.gang and "The alarm is on. The gang keeps some of the police busy." or "The alarm is on. The police are coming.")
        h.guard(r,"alarm",function()
            local n=0
            for _,g in ipairs(mad) do
                if not dead(g) then
                    n=n+1
                    native("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS",g,false)
                    native("PED::SET_PED_RELATIONSHIP_GROUP_HASH",g,GUARDS)
                    for _,n in ipairs({6,7,43,107}) do native("PED::SET_PED_COMBAT_ATTRIBUTES",g,n,true) end
                    native("PED::SET_PED_ACCURACY",g,25)
                    vh.give_weapon(g,"weapon_pistol")
                    native("WEAPON::SET_CURRENT_PED_WEAPON",g,vh.joaat("weapon_pistol"),true,0,false,false,0)
                    native("PED::SET_PED_KEEP_TASK",g,true)
                    native("TASK::TASK_COMBAT_PED",g,me(),0,16,0,0)
                    vh.wait(math.random(150,450)) -- not all in the same moment
                end
            end
            vh.log("Car heist: alarm, "..n.." guards shoot")
        end)
    end
    -- The one a drive away from here, for the marker. The player may take any other
    local function shop(p)
        local near for _,s in ipairs(L.sprays) do if not near or far(p,s)<far(p,near) then near=s end end
        return near
    end
    -- The Pay n Spray the player is at
    local function inside(p) local s=shop(p) return far(p,s)<=L.door and math.abs(p.z-s.z)<=6 and s or nil end
    -- The roadblock, where the player put it in the setup. All of it is measured from the middle of the road: "side" to
    -- the right, "on" along the road. The road itself stays open: two cars wait beside it, one on each side, and drive into
    -- each other once the player is past.
    local function place(s,side,on) return {x=s.x+math.cos(s.h)*side-math.sin(s.h)*on,y=s.y+math.sin(s.h)*side+math.cos(s.h)*on,z=s.z} end
    local HALF=2.95 -- half the length of a car
    -- To one side: where the road ends, and how far the ground goes on from there until a wall, a drop or a rise.
    -- The game only calls the middle of a lane road, so the kerb is looked for after the last of it
    local function beside(s,way)
        local last,free,road,steps=s.z,0,0,{}
        for i=1,60 do
            local x=i*0.5
            local q=place(s,x*way,0) q.z=last
            local g=h.land(q)
            if not g or math.abs(g-last)>0.35 or math.abs(g-s.z)>1.5 then break end
            if h.wall(place({x=s.x,y=s.y,z=last+0.9,h=s.h},(x-0.5)*way,0),place({x=s.x,y=s.y,z=g+0.9,h=s.h},x*way,0)) then break end
            if x<=20 and native("PATHFIND::IS_POINT_ON_ROAD",{x=q.x,y=q.y,z=g},me())==true then road=x end
            if g-last>0.06 then steps[#steps+1]=x end
            last,free=g,x
        end
        local edge=road+1.5
        for _,x in ipairs(steps) do if x>road and x<=road+5 then edge=x break end end
        return math.max(edge,2.5),free
    end
    -- Where the two cars wait on this road. nil and the reason when it does not fit
    -- Nothing in the way of the whole width of a car, from where it waits to the middle: a pole, a sign, a tree
    local function lane(t,from,z,wide)
        for on=-wide,wide+0.01,0.3 do -- close together: a pole is thin
            for _,up in ipairs({0.5,1.1}) do
                local a,b=place(t,from,on),place(t,0,on) a.z,b.z=z+up,t.z+up
                if h.wall(a,b) then return false end
            end
        end
        return true
    end
    local function fit(spot)
        local z=h.land(spot) if not z then return nil,"There is no room here" end
        local s={x=spot.x,y=spot.y,z=z,h=spot.h}
        local right,freeR=beside(s,1) local left,freeL=beside(s,-1)
        local mid=(right-left)/2 -- the middle of the road, not where the player stands
        local m=place(s,mid,0) z=h.land(m) if not z then return nil,"There is no room here" end
        local t={x=m.x,y=m.y,z=z,h=spot.h,edge=(right+left)/2,parts={}}
        for _,x in ipairs({{1,freeR-mid},{-1,freeL+mid}}) do
            local way,free=x[1],x[2]
            local side,turn=t.edge+HALF+0.4,t.h+math.pi/2*way -- its nose to the road
            local out,wide=HALF,1.25
            if free<side+HALF then side,turn,out,wide=t.edge+1.3,t.h+(way==1 and math.pi or 0),1.1,HALF end -- no room for that: along the kerb
            if free<side+1.1 then return nil,"There is no room beside the road here" end
            local g=h.land(place(t,side*way,0)) if not g then return nil,"There is no room beside the road here" end
            if not lane(t,(side+out)*way,g,wide) then return nil,"Something is in the way beside the road here" end
            t.parts[#t.parts+1]={name="bison",side=side*way,on=0,z=g,turn=turn,ram=way}
        end
        return t
    end
    -- There, or a little up or down the road
    local function measure(spot)
        local why
        for _,on in ipairs({0,1.5,-1.5,3,-3,4.5,-4.5,6,-6,8,-8,10,-10}) do
            local t,no=fit({x=spot.x-math.sin(spot.h)*on,y=spot.y+math.cos(spot.h)*on,z=spot.z,h=spot.h})
            if t then return t end
            why=why or no
            vh.wait(0)
        end
        return nil,why
    end
    -- A car where the two wait or on their way in. The player's own counts too
    local function taken(s)
        for _,x in ipairs(s.parts) do
            local a,b=place(s,2.5*x.ram,0),place(s,x.side+HALF*x.ram,0) a.z,b.z=x.z+0.9,x.z+0.9
            if h.sweep(a,b) then return true end
        end
    end
    -- Loose for a moment so they sit on their wheels, then fixed. A driver in each
    local function build(r,s)
        r.block,r.rams,r.crew={},{},{}
        for _,x in ipairs(s.parts) do
            local k,q=vh.find_model(x.name),place(s,x.side,x.on) q.z=x.z+0.6
            local e=k and vh.spawn_vehicle(k,q,x.turn)
            if e then
                if h.now()~=r then h.drop(e) return end
                r.block[#r.block+1]=e if x.ram then r.rams[#r.rams+1]={e=e,way=x.ram,turn=x.turn,z=x.z} end
                native("VEHICLE::SET_VEHICLE_DOORS_LOCKED",e,2) native("VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY",e,false,0,false)
                local who=vh.find_model(L.driver) who=who and vh.spawn_ped(who,{x=q.x,y=q.y,z=q.z+2.5},x.turn)
                if who then
                    if h.now()~=r then h.drop(who) return end
                    r.crew[#r.crew+1]=who
                    native("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS",who,true) native("PED::SET_PED_INTO_VEHICLE",who,e,-1)
                end
                vh.after(1500,function() if there(e) and not r.ramming then native("ENTITY::FREEZE_ENTITY_POSITION",e,true) end end)
            end
        end
        return true
    end
    local function barricade(r)
        if r.block or r.building or not h.land(r.gate) then return end -- the ground is not loaded yet: asked again
        r.building=true
        h.guard(r,"roadblock",function()
            for _,x in ipairs(r.gate.parts) do x.z=h.land(place(r.gate,x.side,x.on)) or x.z end -- the ground under each, now that it is there
            for _=1,12 do if h.now()~=r then return end if not taken(r.gate) then break end vh.wait(250) end -- traffic goes by
            if h.now()~=r then return end
            if build(r,r.gate) then vh.log(("Car heist: roadblock at %.0f %.0f z %.1f, %d things, %d rams"):format(r.gate.x,r.gate.y,r.gate.z,#r.block,#r.rams)) end
        end)
    end
    -- The two race in and hit nose to nose, across the middle of the road
    local function ram(r)
        r.ramming=true
        local s,T,t0=r.gate,900,vh.game_time() -- the game's own clock: it runs slower with the radio wheel open
        for _,m in ipairs(r.rams) do if there(m.e) then T=math.max(T,far(at(m.e),place(s,2.7*m.way,0))*125) end end -- about 16 m/s at the end
        local function goal(m) local q=place(s,2.7*m.way,0) return q end
        for _,m in ipairs(r.rams) do
            if there(m.e) then
                native("ENTITY::FREEZE_ENTITY_POSITION",m.e,false) native("VEHICLE::SET_VEHICLE_ENGINE_ON",m.e,true,true,false)
                m.from=at(m.e)
                m.swing=(s.h+math.pi/2*m.way-m.turn+math.pi)%(2*math.pi)-math.pi -- 0 when its nose is to the road already
            end
        end
        while vh.game_time()-t0<T do
            if h.now()~=r then return end
            local k=(vh.game_time()-t0)/T
            local n=math.min(1,k+0.08)^2 -- faster and faster
            for _,m in ipairs(r.rams) do
                if there(m.e) and m.from then
                    local g,p=goal(m),at(m.e)
                    local vx,vy=(m.from.x+(g.x-m.from.x)*n-p.x)/(0.08*T/1000),(m.from.y+(g.y-m.from.y)*n-p.y)/(0.08*T/1000)
                    local v=math.sqrt(vx*vx+vy*vy) if v>18 then vx,vy=vx*18/v,vy*18/v end
                    native("ENTITY::SET_ENTITY_HEADING",m.e,m.turn+m.swing*k)
                    -- stuck on something: carried along instead, as fast as it would have gone
                    local x,y=m.from.x+(g.x-m.from.x)*k*k,m.from.y+(g.y-m.from.y)*k*k
                    if m.stuck or k>0.3 and k<0.85 and far(p,{x=x,y=y})>1.2 and far(p,g)>far({x=x,y=y},g) then
                        if not m.stuck then m.stuck=true vh.log(("Car heist: a car is stuck at %.1f %.1f, carried"):format(p.x,p.y)) end
                        native("ENTITY::SET_ENTITY_COORDS_NO_OFFSET",m.e,{x=x,y=y,z=m.from.z+(s.z-(m.z or s.z))*k*k},false,false,false,0.0)
                    end
                    native("ENTITY::SET_ENTITY_VELOCITY",m.e,{x=vx,y=vy,z=-0.5})
                end
            end
            vh.wait(0)
        end
        vh.wait(1200) -- the crash
        local off={}
        for _,m in ipairs(r.rams) do
            if there(m.e) then
                local g=goal(m) local d=far(at(m.e),g) off[#off+1]=("%.1f"):format(d)
                if d>2.5 and far(at(me()),s)>12 then -- it did not get there
                    g.z=(h.land(g) or s.z)+0.6
                    native("ENTITY::SET_ENTITY_COORDS",m.e,g,false,false,false,false,0.0) native("ENTITY::SET_ENTITY_HEADING",m.e,s.h+math.pi/2*m.way)
                    native("VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY",m.e,false,0,false)
                end
                vh.after(800,function() if there(m.e) then native("ENTITY::FREEZE_ENTITY_POSITION",m.e,true) end end)
            end
        end
        for _,w in ipairs(r.crew or {}) do -- out of the wrecks and away
            vh.after(1500,function() if not dead(w) then native("TASK::TASK_LEAVE_ANY_VEHICLE",w,0,0) end end)
            vh.after(4000,function() if not dead(w) then native("TASK::TASK_FLEE_PED",w,me(),3,0) native("PED::SET_PED_KEEP_TASK",w,true) end end)
        end
        vh.log(("Car heist: roadblock shut, %.0f m behind, off by %s m"):format(far(at(me()),s),table.concat(off," and ")))
    end
    -- The setup: steal one of two cars while a driver takes the other, bring it to the second driver, then plan it on a
    -- road. got: the cars are there already, only the road is picked. gotten: remembers that they are
    function L.road(save,got,gotten)
        if got then return {loud=true,road=true,step="pick",save=save} end
        local r={loud=true,road=true,cars=true,kind="rams",step="find",save=save,gotten=gotten}
        vh.after(0,function() h.guard(r,"the two cars",function()
            local s=h.area(at(me()),h.sites[1],h.sites[2])
            if h.now()~=r then return end
            if not s then return h.finish(r,"Setup failed: no road found") end
            r.area=s h.pin(r,function() return vh.marker_add(s,"objective") end)
        end) end)
        return r
    end
    -- He gets in and drives off. Gone once the player is far away
    local function leave(r,who,car)
        if dead(who) or not there(car) then return end
        native("VEHICLE::SET_VEHICLE_DOORS_LOCKED",car,1) native("ENTITY::FREEZE_ENTITY_POSITION",car,false)
        native("TASK::CLEAR_PED_TASKS",who,true,false) vh.wait(100)
        native("TASK::TASK_ENTER_VEHICLE",who,car,10000,-1,2.0,0)
        local t=vh.ticks()
        local function sits() local d=native("VEHICLE::GET_PED_IN_VEHICLE_SEAT",car,-1) return there(d) and h.same(d,who) end
        while vh.ticks()-t<9000 and not sits() do if dead(who) or not there(car) then return end vh.wait(100) end
        if not sits() then
            if dead(who) or not there(car) or aboard(car) then return end
            native("PED::SET_PED_INTO_VEHICLE",who,car,-1)
        end
        native("VEHICLE::SET_VEHICLE_ENGINE_ON",car,true,true,false)
        local p,to=at(car),nil
        for _=1,12 do local a=math.random()*2*math.pi to=h.node({x=p.x+math.cos(a)*700,y=p.y+math.sin(a)*700,z=p.z}) if to and far(to,p)>300 then break end end
        if to then native("TASK::TASK_VEHICLE_DRIVE_TO_COORD",who,car,to,16.0,0,native("ENTITY::GET_ENTITY_MODEL",car) or 0,786468,10.0,-1.0) end
        native("PED::SET_PED_KEEP_TASK",who,true)
    end
    local head
    local function carsLook(r,p)
        local t=r.truck
        if t and (not there(t) or dead(t)) then return h.finish(r,"Setup failed: the car was destroyed") end
        if (r.step=="find" or r.step=="bring" or r.step=="out") and r.man and dead(r.man) then return h.finish(r,"Setup failed: your driver died") end
        if r.step=="find" then
            if r.area and far(p,r.area)<105 then h.site(r) end
            if r.goal and dead(r.pickup) then return h.finish(r,"Setup failed: the car was destroyed") end
            if r.goal and aboard(r.pickup) then
                local mate,other=r.man,r.other
                r.truck,r.step,r.other,r.man=r.pickup,"wait",nil,nil
                for i=#r.site,1,-1 do if r.site[i].e==r.truck then table.remove(r.site,i) end end
                h.pin(r) h.call(r) vh.notify("Somebody called the police. Your driver takes the other car.")
                h.guard(r,"first driver",function() leave(r,mate,other) end)
                h.guard(r,"way to the second driver",function() head(r,"mate","bring",L.second) end)
            end
        elseif r.step=="bring" then
            if far(p,r.area)<105 then h.site(r) end
            local on=aboard(t)
            if on~=r.onb or r.shown~=(r.goal or r.area) then
                r.onb,r.shown=on,r.goal or r.area
                h.pin(r,function() return not on and vh.marker_add_for(t,"objective") or r.goal and vh.marker_add_for(r.goal,"objective") or vh.marker_add(r.area,"objective") end)
            end
        elseif r.step=="out" and not aboard(t) then
            r.step="wait"
            local man=r.man
            h.guard(r,"second driver",function()
                vh.wait(900) -- out of the door first
                leave(r,man,t)
                if h.now()~=r then return end
                if dead(man) then return h.finish(r,"Setup failed: your driver died") end
                h.drop(t,true) for _,x in ipairs(r.site or {}) do h.drop(x.e,x.drives) end
                r.truck,r.site,r.man,r.goal,r.pickup,r.area,r.cars=nil,nil,nil,nil,nil,nil,nil
                r.gotten() r.step="pick" vh.log("Car heist: both cars and drivers are there")
                vh.notify("Both drivers are ready. Now plan where they block the road.")
            end)
        end
    end
    local function carsAsk(r)
        if r.step~="bring" or not r.goal or not there(r.goal) or not aboard(r.truck) or far(at(r.truck),at(r.goal))>L.reach then return end
        if stars() then return "Lose the police first" end
        if not slow(r.truck) then return "Stop to hand it over" end
        return "[E] Hand over the car",function(r)
            r.step="out" h.pin(r) native("VEHICLE::SET_VEHICLE_ENGINE_ON",r.truck,false,true,true)
        end
    end
    local function carsLine(r)
        if r.step=="find" then return r.goal and far(at(me()),r.s)<40 and "Steal the car, your driver takes the other" or "Go to the two cars" end
        if r.step=="out" then return "Get out of the car" end
        if r.step=="wait" and not aboard(r.truck) then return "" end
        return not aboard(r.truck) and "Get back in the car" or stars() and "Lose the police" or "Bring the car to your second driver"
    end
    local function here(r) -- the road under the player
        local p=at(me()) local n=h.node(p)
        if not n or far(n,p)>14 or math.abs(n.z-p.z)>3 then return end
        return {x=p.x,y=p.y,z=p.z,h=n.h}
    end
    local function put(r)
        local spot=r.spot if not spot or r.step=="placing" then return end
        local was=r.step r.step="placing"
        h.guard(r,"place the roadblock",function()
            local s,why=measure(spot)
            if s and taken(s) then s,why=nil,"A car is in the way" end
            if h.now()~=r then return end
            if not s then r.step=was return vh.notify(why) end
            r.gate,r.step=s,"keep" -- only drawn: the real cars come in the heist
            r.plan={} for i,x in ipairs(s.parts) do local q=place(s,x.side,x.on) r.plan[i]={x=q.x,y=q.y,z=x.z,h=x.turn} end
            do vh.log(("Car heist: roadblock put at %.0f %.0f, road %.1f m wide, cars at %.1f and %.1f"):format(s.x,s.y,s.edge*2,s.parts[1].side,s.parts[2].side)) end
        end)
    end
    -- A look at it: the two cars on a road close by, seen from above the road. The camera always goes back
    local cam
    local function camBack()
        if not cam then return end
        pcall(native,"CAM::RENDER_SCRIPT_CAMS",false,false,0,true,false,0)
        pcall(native,"CAM::SET_CAM_ACTIVE",cam,false) pcall(native,"CAM::DESTROY_CAM",cam,false)
        cam=nil
    end
    L.camBack=camBack
    local function watch(s)
        local c=place(s,5,17) c.z=(h.land(c) or s.z)+5
        cam=native("CAM::CREATE_CAMERA",vh.joaat("DEFAULT_SCRIPTED_CAMERA"),false)
        if not cam then return end
        local dx,dy,dz=s.x-c.x,s.y-c.y,s.z+0.8-c.z
        native("CAM::SET_CAM_COORD",cam,c,false)
        native("CAM::SET_CAM_ROT",cam,{x=math.atan(dz,math.sqrt(dx*dx+dy*dy)),y=0,z=math.atan(-dx,dy)},2,false)
        native("CAM::SET_CAM_FOV",cam,62)
        native("CAM::SET_CAM_ACTIVE",cam,true) native("CAM::RENDER_SCRIPT_CAMS",true,false,0,true,false,0)
        vh.after(12000,camBack)
    end
    function L.show()
        local r={loud=true,road=true,show=true,step="show"}
        vh.after(0,function() h.guard(r,"show",function()
            local s,why
            for i=1,60 do
                local p=at(me()) local a,d=math.random()*2*math.pi,25+math.random()*35
                local n=h.node({x=p.x+math.cos(a)*d,y=p.y+math.sin(a)*d,z=p.z})
                if n and far(n,p)>20 and far(n,p)<75 and math.abs(n.z-p.z)<4 then
                    s,why=measure(n)
                    if s and (taken(s) or far(s,at(me()))<18) then s=nil end
                end
                if h.now()~=r then return end
                if s then break end
                if i%5==0 then vh.wait(0) end
            end
            if not s then return h.finish(r,"No good road near you. Drive on a bit and try again.") end
            r.gate=s
            if not build(r,s) then return end
            vh.wait(1700) watch(s) vh.wait(1500) ram(r) vh.wait(2500)
            for _,t in ipairs({r.crew,r.block}) do for _,e in ipairs(t) do h.delete(e) end end
            h.finish(r,"That is the roadblock.")
        end) end)
        return r
    end
    -- The Pay n Spray setup: steal a work truck, take it to any shop. That shop is the one of the heist
    function L.paint(save)
        local r={loud=true,road=true,paint=true,kind="spray",step="find",save=save}
        vh.after(0,function() h.guard(r,"work truck",function()
            local s=h.area(at(me()),h.sites[1],h.sites[2])
            if h.now()~=r then return end
            if not s then return h.finish(r,"Setup failed: no road found") end
            r.area=s h.pin(r,function() return vh.marker_add(s,"objective") end)
        end) end)
        return r
    end
    local function unmark(r) for _,m in ipairs(r.shops or {}) do vh.marker_remove(m) end r.shops=nil end
    L.unmark=unmark
    local function book(r)
        local s=inside(at(r.truck)) if not s then return end
        r.save(s) vh.log(("Car heist: Pay n Spray set up at %.0f %.0f"):format(s.x,s.y))
        r.step="out" unmark(r) h.pin(r)
        native("VEHICLE::SET_VEHICLE_ENGINE_ON",r.truck,false,true,true)
    end
    local function paintLook(r,p)
        local t=r.truck
        if t and (not there(t) or dead(t)) then return h.finish(r,"Setup failed: the truck was destroyed") end
        if r.step=="find" then
            if r.area and far(p,r.area)<105 then h.site(r) end
            if r.goal and dead(r.pickup) then return h.finish(r,"Setup failed: the truck was destroyed") end
            if r.goal and aboard(r.pickup) then
                r.truck,r.step=r.pickup,"bring"
                for i=#r.site,1,-1 do if r.site[i].e==r.truck then table.remove(r.site,i) end end
                h.pin(r) h.call(r) vh.notify("The worker called the police.")
                r.shops={} for _,s in ipairs(L.sprays) do r.shops[#r.shops+1]=vh.marker_add(s,"objective") end
            end
        elseif r.step=="bring" then
            local on=aboard(t)
            if on~=r.onb then r.onb=on h.pin(r,not on and function() return vh.marker_add_for(t,"objective") end or nil) end
            r.at=on and inside(at(t)) or nil
        elseif r.step=="out" and not aboard(t) then
            native("VEHICLE::SET_VEHICLE_DOORS_LOCKED",t,2) -- it is theirs now
            h.finish(r,"Setup complete: Set up the Pay n Spray")
        end
    end
    -- Pay off a gang: their man waits by his car. Help the buyer: two waves of people come for him
    function L.job(id,save)
        local r={loud=true,road=true,job=id,kind=id,step="find",save=save,foes={},gang=L.gangs[math.random(#L.gangs)]}
        vh.after(0,function() h.guard(r,"setup",function()
            local s=h.area(at(me()),h.sites[1],h.sites[2])
            if h.now()~=r then return end
            if not s then return h.finish(r,"Setup failed: no road found") end
            r.area=s h.pin(r,function() return vh.marker_add(s,"objective") end)
        end) end)
        return r
    end
    local function deal(r)
        r.step="talking" h.pin(r) h.face(me(),at(r.goal)) h.face(r.goal,at(me()))
        h.guard(r,"gang",function()
            vh.wait(2200) if h.now()~=r then return end
            r.save() h.finish(r,"Setup complete: Pay off a gang")
        end)
    end
    local FOES=vh.joaat("DM_HEIST_FOES")
    local function wave(r,n)
        for _=1,n do
            local c=at(r.goal) local spot
            for i=1,40 do
                local a,d=math.random()*2*math.pi,45+math.random()*25
                local q=h.node({x=c.x+math.cos(a)*d,y=c.y+math.sin(a)*d,z=c.z})
                if q and far(q,c)>40 and far(q,c)<80 and far(q,at(me()))>40 and math.abs(q.z-c.z)<5 then
                    q={x=q.x+math.random()*4-2,y=q.y+math.random()*4-2,z=q.z} local z=h.land(q)
                    if z then spot={x=q.x,y=q.y,z=z+1} break end
                end
                if i%8==0 then vh.wait(0) end
            end
            if h.now()~=r then return end
            local key=vh.find_model("g_m_m_"..r.gang.."_00")
            local e=spot and key and vh.spawn_ped(key,spot,math.atan(-(c.x-spot.x),c.y-spot.y))
            if e then
                if h.now()~=r then h.drop(e) return end
                r.foes[#r.foes+1]=e
                native("PED::SET_PED_RELATIONSHIP_GROUP_HASH",e,FOES)
                for _,k in ipairs({6,7,43,107}) do native("PED::SET_PED_COMBAT_ATTRIBUTES",e,k,true) end
                native("PED::SET_PED_ACCURACY",e,20) vh.give_weapon(e,"weapon_pistol")
                native("WEAPON::SET_CURRENT_PED_WEAPON",e,vh.joaat("weapon_pistol"),true,0,false,false,0)
                native("PED::SET_PED_KEEP_TASK",e,true)
                -- the first of each wave goes for the buyer, the others for the player
                native("TASK::TASK_COMBAT_PED",e,_==1 and r.goal or me(),0,16,0,0)
                r.marks[#r.marks+1]={e=e,m=vh.marker_add_for(e,"objective"),since=vh.ticks()}
                vh.marker_colour(r.marks[#r.marks].m,"red")
            end
        end
    end
    local function protect(r)
        r.step="fight" r.marks={} h.pin(r)
        h.guard(r,"buyer",function()
            pcall(native,"PED::ADD_RELATIONSHIP_GROUP",FOES,h.aligned)
            local mine=native("PED::GET_PED_RELATIONSHIP_GROUP_HASH",me())
            native("PED::SET_RELATIONSHIP_BETWEEN_GROUPS",5,FOES,mine) native("PED::SET_RELATIONSHIP_BETWEEN_GROUPS",5,mine,FOES)
            h.pin(r,function() return require("hud").mark(vh.marker_add_for(r.goal,"friendly")) end)
            native("ENTITY::SET_ENTITY_MAX_HEALTH",r.goal,800) native("ENTITY::SET_ENTITY_HEALTH",r.goal,800,me(),false,false) -- he can take some
            r.coming=true vh.notify("They found him. Keep the buyer alive.")
            native("TASK::CLEAR_PED_TASKS",r.goal,true,false) native("TASK::TASK_COWER",r.goal,-1,me(),0) -- down on his knees, he stays where he is
            vh.wait(2500)
            for n,size in ipairs(L.waves) do
                if h.now()~=r then return end
                local before=#r.foes wave(r,size) r.coming=nil
                if h.now()~=r then return end
                vh.log(("Car heist: wave %d, %d of %d came"):format(n,#r.foes-before,size))
                while h.now()==r and L.alive(r)>0 do vh.wait(250) end
                if n<#L.waves then r.coming=true vh.wait(3000) end
            end
            if h.now()~=r then return end
            if #r.foes==0 then return h.finish(r,"Setup failed: nobody came") end
            native("TASK::CLEAR_PED_TASKS",r.goal,true,false) -- he gets up again
            r.save() h.finish(r,"Setup complete: Help the buyer")
        end)
    end
    function L.alive(r)
        local n=0
        for _,x in ipairs(r.marks) do
            if x.m then
                local e=x.e
                -- one who got lost is not looked for
                local lost=there(e) and not dead(e) and vh.ticks()-x.since>45000 and far(at(e),at(r.goal))>85
                if not there(e) or dead(e) or lost then vh.marker_remove(x.m) x.m=nil if lost then h.delete(e) end else n=n+1 end
            end
        end
        return n
    end
    local function jobLook(r,p)
        if r.step=="find" and r.area and far(p,r.area)<105 then h.site(r) end
        if r.goal and dead(r.goal) then return h.finish(r,r.job=="guard" and "Setup failed: the buyer died" or "Setup failed: their man died") end
        if r.step=="fight" and far(p,at(r.goal))>130 then return h.finish(r,"Setup failed: you left the buyer") end
    end
    local function jobAsk(r)
        if r.step~="find" or not r.goal or not there(r.goal) or native("PED::IS_PED_IN_ANY_VEHICLE",me(),false,false,false)==true or far(at(me()),at(r.goal))>2.2 then return end
        if stars() then return "Lose the police first" end
        if r.job=="gang" then return "[E] Pay the gang   "..h.dollars(L.deal).." from the payout",deal end
        return "[E] Talk to the buyer",function(r) h.calm(r,true) protect(r) end
    end
    local function jobLine(r)
        if r.step=="talking" then return "Pay the gang" end
        if r.step=="fight" then
            local n=0 for _,x in ipairs(r.marks) do if x.m then n=n+1 end end
            return n>0 and ("Protect the buyer   %d left"):format(n) or "Protect the buyer"
        end
        local by=r.goal and far(at(me()),r.s)<40
        return r.job=="gang" and (by and "Pay the gang" or "Meet the gang") or by and "Talk to the buyer" or "Find the buyer"
    end
    local function roadLook(r,p)
        if native("ENTITY::IS_ENTITY_DEAD",me())==true then return h.finish(r,"Setup failed: you died") end
        if r.show then return end
        if r.paint then
            return paintLook(r,p)
        end
        if r.job then return jobLook(r,p) end
        if r.cars then return carsLook(r,p) end
        r.near=far(p,h.shop)<90
        r.spot=not r.near and here(r) or nil
        if r.step=="keep" and far(p,r.gate)>60 then r.save(r.gate) h.finish(r,"Setup complete: Block the roads") end
    end
    local function roadAsk(r)
        if r.job then return jobAsk(r) end
        if r.cars then return carsAsk(r) end
        if r.paint then
            if not r.at then return end
            if r.step~="bring" then return end
            if stars() then return "Lose the police first" end
            if not slow(r.truck) then return "Stop to deliver" end
            return "[E] Deliver the truck to this Pay n Spray",book
        end
        if not r.spot or r.step=="placing" or r.step=="keep" and far(at(me()),r.gate)<10 then return end
        return r.step=="keep" and "[E] Move the plan here" or "[E] Plan the roadblock here",put
    end
    local function roadLine(r)
        if r.show then return "" end
        if r.job then return jobLine(r) end
        if r.cars then return carsLine(r) end
        if r.paint then
            if r.step=="find" then return r.goal and far(at(me()),r.s)<40 and "Steal the work truck" or "Go to the work truck" end
            if r.step=="out" then return "Get out of the truck" end
            return not aboard(r.truck) and "Get back in the truck" or stars() and "Lose the police" or "Deliver the truck to any Pay n Spray"
        end
        return r.step=="keep" and "Leave the area to keep this plan" or r.step=="placing" and "" or r.near and "Go further from the showroom" or r.spot and "Plan it on this road or find another one" or "Find a road for the roadblock"
    end
    local function ignore(r,on)
        if r.ignored==on then return end
        r.ignored=on
        -- Clearing alone is not enough: an officer who sees the player gives the stars straight back. So none can be given
        if on then
            local most=native("PLAYER::GET_MAX_WANTED_LEVEL")
            if most and most>0 then L.most=most native("PLAYER::SET_MAX_WANTED_LEVEL",0) end
        elseif L.most then native("PLAYER::SET_MAX_WANTED_LEVEL",L.most) L.most=nil end
        native("PLAYER::SET_POLICE_IGNORE_PLAYER",me(),on)
    end
    h.calm=ignore -- no police in a fight of the setups
    function L.over(r) L.camBack() L.unmark(r) for _,x in ipairs(r.marks or {}) do if x.m then vh.marker_remove(x.m) x.m=nil end end if r.ignored then ignore(r,false) end end -- however it ends
    local function through(r,p)
        local s=r.gate
        local on=-(p.x-s.x)*math.sin(s.h)+(p.y-s.y)*math.cos(s.h)
        local side=(p.x-s.x)*math.cos(s.h)+(p.y-s.y)*math.sin(s.h)
        if math.abs(side)>25 or math.abs(on)>60 then r.from=nil return end
        if not r.from then if math.abs(on)>4 then r.from=on>0 and 1 or -1 end return end
        return on*r.from<-5 -- the car is past them, and they need a moment to get to the middle
    end
    local function shut(r)
        r.step,r.area,r.onb="spray",r.shop,nil
        ignore(r,true) native("PLAYER::CLEAR_PLAYER_WANTED_LEVEL",me())
        vh.notify("The road is shut behind you. The police lost you. Get to the Pay n Spray.")
        h.guard(r,"roadblock shuts",function()
            for _=1,40 do if r.rams and #r.rams==2 then break end vh.wait(50) end
            if h.now()==r and r.rams then ram(r) end
        end)
    end
    -- Police that come close on that way are taken off the road. Told by their model: only ever the police
    local function police(e) local n=there(e) and vh.model_name(vh.model_key(e)) or nil return n and (n:find("police",1,true) or n:find("swat",1,true) or n:find("sheriff",1,true) or n=="polmav" or n=="riot") and true or false end
    L.police=police
    local function wipe(r,e)
        native("ENTITY::SET_ENTITY_AS_MISSION_ENTITY",e,true,true) h.delete(e)
        r.wiped=(r.wiped or 0)+1
        if there(e) then r.kept=(r.kept or 0)+1 h.vanish(e) end -- not deleted: out of sight and out of the way at least
    end
    local function wipeCar(r,v)
        if aboard(v) or h.same(v,r.car) then return end
        for seat=-1,3 do
            local who=native("VEHICLE::GET_PED_IN_VEHICLE_SEAT",v,seat)
            if there(who) and not h.same(who,me()) then wipe(r,who) end
        end
        wipe(r,v)
    end
    local near=vh.buffer(64)
    local N=((((function(p) return p and (near.set_entity and ((p+31)&~15)-8 or p) end)(tonumber((tostring(near):match("(%x+)%s*$") or "0"),16)) or 0)+8+15)&~15)
    local nbase=((function(p) return p and (near.set_entity and ((p+31)&~15)-8 or p) end)(tonumber((tostring(near):match("(%x+)%s*$") or "0"),16)) or 0)+8
    -- Cars are found with a shape test: the game's own GET_CLOSEST_VEHICLE crashed inside again and again (2026-12-22)
    function L.sweep(r,p) -- a third of the ring each time, all of it within a second
        if r.sweeping then return end
        r.sweeping=true
        h.guard(r,"police",function() L.ring(r,p) r.sweeping=nil end)
    end
    function L.ring(r,p)
        r.turn=((r.turn or 0)+1)%9
        local spin=r.turn//3*math.pi/12 -- the sweeps are narrow: turned a little each second, they cover all round
        for i=r.turn%3,8,3 do
            local a=i*math.pi/4+spin local d=i==8 and 0 or 32
            local q={x=p.x+math.cos(a)*d,y=p.y+math.sin(a)*d,z=p.z}
            local v=i<8 and h.sweep({x=p.x+math.cos(a)*7,y=p.y+math.sin(a)*7,z=p.z+0.8},{x=p.x+math.cos(a)*50,y=p.y+math.sin(a)*50,z=p.z+0.8},3.0) or nil
            if h.now()~=r or not r.ignored then return end
            if there(v) and (police(v) or police(native("VEHICLE::GET_PED_IN_VEHICLE_SEAT",v,-1))) then wipeCar(r,v) end
            for k=0,28,4 do near:set_u32(k,0) end
            if native("PED::GET_CLOSEST_PED",q,24.0,true,true,N,false,false,false,true)==true then
                local who=near:entity(N-nbase)
                if police(who) then
                    local in_=native("PED::GET_VEHICLE_PED_IS_USING",who,false)
                    if there(in_) then wipeCar(r,in_) end
                    if there(who) then wipe(r,who) end
                end
            end
        end
    end
    -- From the roadblock to the respray there are no police. The game puts its own limit back after a while (seen: 5 again
    -- within 10 s), so it is asked every frame
    function L.frame(r)
        if r.road and r.step=="keep" and r.plan and far(at(me()),r.gate)<90 then plan.draw(r.plan,r.gate) end
        if not r.ignored then return end
        local most=native("PLAYER::GET_MAX_WANTED_LEVEL")
        if most and most>0 then L.most=L.most or most native("PLAYER::SET_MAX_WANTED_LEVEL",0) r.resets=(r.resets or 0)+1 end
        if stars() then
            r.cleared_stars=(r.cleared_stars or 0)+1
            if r.cleared_stars==1 then vh.log("Car heist: police after the roadblock, cleared") end
            native("PLAYER::CLEAR_PLAYER_WANTED_LEVEL",me())
        end
    end
    -- To a place some way off, with somebody waiting at the kerb
    head=function(r,kind,step,range)
        local s=h.area(at(me()),range[1],range[2]) or h.area(at(me()),300,900)
        if h.now()~=r then return end
        if not s then return h.finish(r,(r.road and "Setup" or "Heist").." failed: no road found") end
        if r.site then for _,x in ipairs(r.site) do h.drop(x.e,x.drives) end end
        r.site,r.goal,r.pickup,r.looking,r.checked,r.moves,r.bad,r.man=nil,nil,nil,nil,nil,nil,nil,nil
        r.kind,r.area,r.step,r.onb=kind,s,step,nil
    end
    -- Four times a second
    function L.look(r,p)
        if r.road then return roadLook(r,p) end
        if native("ENTITY::IS_ENTITY_DEAD",me())==true then return h.finish(r,"Heist failed: you died") end
        local v=native("PED::GET_VEHICLE_PED_IS_USING",me(),false) if there(v) and not h.same(v,r.car) then r.mine=v end
        if r.car and dead(r.car) then return h.finish(r,"Heist failed: the "..r.c.title.." was destroyed") end
        if r.ignored then L.sweep(r,p) end
        if r.step=="go" and far(p,h.shop)<90 then
            h.show(r)
            if r.car then
                if not r.open then r.open=true native("VEHICLE::SET_VEHICLE_DOORS_LOCKED",r.car,1) end
                guards(r)
                if far(p,h.shop)<20 then r.step="take" h.pin(r,function() return vh.marker_add_for(r.car,"objective") end) end
            end
        end
        if (r.step=="go" or r.step=="take") and r.car and not aboard(r.car) then h.ontop(r) clear(r) end
        if (r.step=="go" or r.step=="take") and not r.alarm and r.car then
            local loud=aboard(r.car) or far(p,h.shop)<45 and native("PED::IS_PED_SHOOTING",me())==true
            for _,g in ipairs(r.foes) do loud=loud or dead(g) end
            if loud then alarm(r) end
        end
        if r.step=="take" and aboard(r.car) then
            r.on=true
            for _,g in ipairs(r.foes) do h.drop(g) end r.foes={} -- they go once the player is far away
            r.shop,r.onb=r.shop_at,nil
            r.gate,r.area,r.step=r.block_at,r.block_at,"gate"
        elseif r.step=="gate" or r.step=="spray" or r.step=="deliver" then
            if r.step=="gate" then
                if far(p,r.gate)<150 then barricade(r) end
                if aboard(r.car) and through(r,p) then shut(r) end
            end
            if r.goal and dead(r.goal) then return h.finish(r,"Heist failed: the "..r.kind.." died") end
            shape(r)
            if r.step=="deliver" and far(p,r.area)<105 then h.site(r) end
            local on=aboard(r.car)
            if on~=r.onb or r.shown~=(r.goal or r.area) then
                r.onb,r.shown=on,r.goal or r.area
                h.pin(r,function() return not on and vh.marker_add_for(r.car,"objective") or r.goal and vh.marker_add_for(r.goal,"objective") or vh.marker_add(r.area,"objective") end)
            end
        elseif r.step=="out" and not aboard(r.car) then
            native("VEHICLE::SET_VEHICLE_DOORS_LOCKED",r.car,2) native("VEHICLE::SET_VEHICLE_UNDRIVEABLE",r.car,true) -- it is his now
            h.won(r)
        end
    end
    local function respray(r)
        r.step="painting"
        h.fade(600,2400,800)
        h.guard(r,"respray",function()
            h.pin(r) native("ENTITY::FREEZE_ENTITY_POSITION",r.car,true)
            vh.wait(900) -- it is black now
            if h.now()==r and there(r.car) then
                local x=L.paints[math.random(#L.paints)]
                local a,b=vh.add_part(r.car,x[2]),vh.add_part(r.car,x[3])
                vh.log(("Car heist: resprayed %s: %s %s"):format(x[1],tostring(a),tostring(b)))
                pcall(native,"VEHICLE::SET_VEHICLE_ALARM",r.car,false)
                native("PLAYER::CLEAR_PLAYER_WANTED_LEVEL",me())
            end
            vh.wait(1900)
            if there(r.car) then native("ENTITY::FREEZE_ENTITY_POSITION",r.car,false) end
            ignore(r,false) vh.log(("Car heist: police kept away, limit set again %d times, stars cleared %d times, %d taken away, %d only hidden"):format(r.resets or 0,r.cleared_stars or 0,r.wiped or 0,r.kept or 0))
            for _,t in ipairs({r.crew or {},r.block or {}}) do for _,e in ipairs(t) do h.drop(e) end end r.block,r.crew={},{}
            if h.now()~=r then return end
            head(r,"fence","deliver",L.drop)
        end)
    end
    local function hand(r)
        r.final,r.shape=price(r),math.floor(shape(r)*100+0.5)
        r.step="out" h.pin(r)
        native("VEHICLE::SET_VEHICLE_ENGINE_ON",r.car,false,true,true)
    end
    -- What E does here
    function L.ask(r)
        if r.road then return roadAsk(r) end
        if r.step=="take" and there(r.car) and not aboard(r.car) and native("PED::IS_PED_IN_ANY_VEHICLE",me(),false,false,false)~=true and far(at(me()),at(r.car))<3.2 then
            if r.entering and vh.ticks()-r.entering<5000 then return end
            return "[E] Get in the "..r.c.title,function() -- the game's own way did not work with the Thrax
                r.entering=vh.ticks() native("TASK::TASK_ENTER_VEHICLE",me(),r.car,-1,-1,2.0,0)
            end
        end
        if not (r.step=="spray" or r.step=="deliver") or not aboard(r.car) then return end
        if r.step=="spray" then
            local q=at(r.car)
            if far(q,r.shop)>L.door or math.abs(q.z-r.shop.z)>6 then return end
            if not slow(r.car) then return "Stop to respray" end
            return "[E] Respray the "..r.c.title,respray
        end
        if not r.goal or not there(r.goal) or far(at(r.car),at(r.goal))>L.reach then return end
        if stars() then return "Lose the police first" end
        if not slow(r.car) then return "Stop to deliver" end
        return "[E] Deliver the "..r.c.title,hand
    end
    function L.line(r)
        if r.road then return roadLine(r) end
        if r.step=="go" then return "Go to the showroom"
        elseif r.step=="take" then return "Steal the "..r.c.title
        elseif r.step=="out" then return "Get out of the car"
        elseif r.step=="gate" or r.step=="spray" or r.step=="deliver" then
            if not aboard(r.car) then return "Get back in the "..r.c.title end
            local shape=("   %d%%"):format(math.floor(shape(r)*100+0.5))
            if r.step=="gate" then return "Drive between the two cars"..shape end
            if r.step=="spray" then return "Go to the Pay n Spray"..shape end
            return stars() and "Lose the police" or "Deliver the "..r.c.title..shape
        end
        return ""
    end
    return L
end
