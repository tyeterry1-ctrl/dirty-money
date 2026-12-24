local UI=require("hud")
-- A setup for the quiet cash truck heist: follow the bank truck on its round and see where the guards leave it. That is where it is swapped.
-- Too close for too long and they notice, too far for too long and it is gone. Nobody needs to get hurt.
-- h: the same helpers as the yard. Y: the yard, for Y.kit
return function(h,Y)
    local T={build=260,go=75,near=13,close=24,far=110,lost=170,patience=12000,speed=12.5,flags=786468,seen=70} -- metres; near, close: how quickly they get suspicious; patience: ms out of reach
    local K,native,me,there,at,far=Y.kit,h.native,h.me,h.there,h.at,h.far
    -- from: where it stands at the kerb. stops: road spot, and the door the second guard walks to. rest: where they leave it, both walk to the door
    -- real: where it stands during the heist itself, else the same as rest. table_: where the two guards stand then, their backs to the car park (third: which way they look, else west)
    -- line: the way it drives, for the getaway car. draft: not measured yet, only when asked for by number (J.want)
    T.routes={
        {name="Fleeca",from={x=-568.8,y=-307.0,z=2.3,h=-0.03},stops={{x=-945.8,y=-1118.4,z=1.8,door={x=-942.8,y=-1104.8,z=2.7}}},
            rest={x=-1173,y=-1209,z=2.0,h=1.87,into={x=-1147.5,y=-1214,z=2.0},door={x=-1198,y=-1216.5,z=2.0}}, -- one way from the east
            real={x=-1169,y=-1209,z=2.0,h=1.87},table_={{-1197.5,-1215.5},{-1197.9,-1218.3}},
            -- the way it really took (driven in the game 2026-12-23), then its own last stop
            line={{-569,-307},{-566,-229},{-540,-194},{-443,-206},{-441,-336},{-467,-529},{-527,-703},{-597,-809},{-707,-869},{-788,-934},{-828,-1009},{-865,-1123},{-945,-1119},{-1035,-1105},{-1075,-1216},{-1147,-1216}}},
        -- All of them driven in the game to the end, 2026-12-23
        {name="Fleeca Downtown",from={x=-725,y=-189.6,z=2.1,h=1.57},stops={{x=-652.6,y=479,z=2.2,door={x=-670,y=481.5,z=2.3}}},
            rest={x=-598,y=642,z=2.0,h=1.57,into={x=-586,y=634,z=2.0},door={x=-614,y=650,z=2.0}},table_={{-614,650.2,math.pi/4},{-612.4,648.4,math.pi/4}},line={{-725,-190},{-794,-190},{-794,62},{-668,62},{-665,155},{-685,292},{-696,418},{-655,446},{-653,523},{-568,521},{-564,630},{-598,642}}},
        {name="Fleeca VCIA",from={x=-1697.5,y=-504,z=1.8,h=2.44},stops={{x=-1695.6,y=424,z=2.0,door={x=-1710.5,y=419.3,z=2.1}}},
            rest={x=-1296,y=432,z=1.3,h=1.57,door={x=-1320,y=429,z=1.3}},table_={{-1319.5,430.2},{-1319.5,427.8}},line={{-1698,-504},{-1725,-541},{-1766,-561},{-1806,-538},{-1805,-492},{-1773,-408},{-1695,-354},{-1651,-278},{-1674,-191},{-1832,-90},{-1749,-53},{-1762,-9},{-1649,123},{-1712,195},{-1774,261},{-1810,344},{-1807,391},{-1698,416},{-1704,517},{-1687,560},{-1595,577},{-1558,491},{-1515,475},{-1395,540},{-1371,580},{-1300,518},{-1271,436},{-1292,433}}},
        {name="Sinfrontera",from={x=-914.9,y=-1265.2,z=2.3,h=2.81},stops={{x=-1305.7,y=-1801.1,z=2.9,door={x=-1318.5,y=-1803.2,z=2.9}}},
            rest={x=-1265,y=-1833,z=3,h=-1.57,into={x=-1286,y=-1839,z=3},door={x=-1248.5,y=-1827,z=3}},table_={{-1248,-1828.2,-math.pi/2},{-1248,-1826,-math.pi/2}},line={{-915,-1265},{-1031,-1575},{-1059,-1612},{-1237,-1674},{-1263,-1716},{-1304,-1798},{-1361,-1925},{-1176,-1903},{-1346,-1931},{-1301,-1836},{-1265,-1833}}},
    }
    for _,q in ipairs(T.routes) do local s=q.rest q.real=q.real or {x=s.x,y=s.y,z=s.z,h=s.h} end
    T.route=T.routes[1] -- the current one. The heists and the getaway car read it from here. at: its number, once one was picked
    function T.use(n) if T.routes[n] then T.route,T.at=T.routes[n],n end end -- never while something runs
    local function near(e,q,d) return there(e) and far(at(e),q)<d end
    local function speed(e) return there(e) and native("ENTITY::GET_ENTITY_SPEED",e) or 0 end
    function T.start(free)
        local s=T.route.from
        if far(at(me()),s)<150 then vh.notify("The bank truck starts here. Come back from further away.") return end
        local r={setup="tail",yard=true,mod=T,free=free,step="go",s=s,foes={},site={},blacks={},alert={},health={},leg=1,heat=0}
        h.pin(r,function() return vh.marker_add(s,"objective") end)
        vh.notify("Follow the bank truck. Not too close, or they notice.")
        return r
    end
    local function drive(r,q,fast)
        if K.dead(r.driver) or not there(r.truck) then return end
        r.told=vh.ticks() native("VEHICLE::SET_VEHICLE_ENGINE_ON",r.truck,true,true,false)
        native("TASK::TASK_VEHICLE_DRIVE_TO_COORD",r.driver,r.truck,{x=q.x,y=q.y,z=q.z},fast or T.speed,0,native("ENTITY::GET_ENTITY_MODEL",r.truck) or 0,T.flags,3.0,-1.0)
    end
    local function target(r) return T.route.stops[r.leg] or not r.into and T.route.rest.into or T.route.rest end -- into: the way in to the car park first
    local function build(r)
        r.building=true
        h.guard(r,"bank truck",function()
            local s=r.s
            local function mine() return h.now()==r end
            if not K.clear(r,{x=s.x+math.sin(s.h)*3.2,y=s.y-math.cos(s.h)*3.2,z=s.z+1.1},{x=s.x-math.sin(s.h)*3.2,y=s.y+math.cos(s.h)*3.2,z=s.z+1.1}) then return h.finish(r,"Setup failed: something is in the way") end
            local k=vh.find_model("stockade") local e=k and vh.spawn_vehicle(k,{x=s.x,y=s.y,z=s.z+0.8},s.h)
            if not e then return h.finish(r,"Setup failed: no truck") end
            if not mine() then return h.drop(e,true) end
            r.truck=e r.site[1]={e=e,drives=true}
            native("PHYSICS::ACTIVATE_PHYSICS",e) vh.wait(600) if not mine() then return end
            native("_UNNAMED::_0x6641A3E95C5A9BCF",e,Y.marked[1]) native("VEHICLE::SET_VEHICLE_DOORS_LOCKED",e,2)
            for i=1,2 do
                local m=vh.find_model("s_m_x_aa_armoredtruckdriver_00") local ped=m and vh.spawn_ped(m,{x=s.x+3,y=s.y+i,z=s.z+0.5},s.h)
                if not ped then return mine() and h.finish(r,"Setup failed: no guards") end
                if not mine() then return h.drop(ped) end
                r.foes[i]=ped native("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS",ped,true) native("PED::SET_PED_INTO_VEHICLE",ped,e,i-2)
                r.health[ped]=native("ENTITY::GET_ENTITY_HEALTH",ped)
            end
            r.driver,r.mate=r.foes[1],r.foes[2]
            r.step="wait" r.since=vh.ticks() h.pin(r,function() return vh.marker_add_for(e,"objective") end)
            vh.log("Bank truck: ready")
        end)
    end
    local function noticed(r,why) vh.log("Bank truck: noticed, "..why) drive(r,T.route.from,24.0) h.finish(r,"Setup failed: the guards noticed you") end
    local function walk(ped,q) native("TASK::TASK_GO_TO_COORD_ANY_MEANS",ped,{x=q.x,y=q.y,z=q.z},1.0,nil,false,0,0.0) end
    local function until_(r,ms,done) local from=vh.ticks() while h.now()==r and vh.ticks()-from<ms do if done() then return true end vh.wait(200) end return false end
    local function fade(g,out) -- through a door: fades away, or comes back
        if not there(g) then return end
        if not out then native("ENTITY::SET_ENTITY_ALPHA",g,0,false) native("ENTITY::SET_ENTITY_VISIBLE",g,true) end
        for i=1,12 do if not there(g) then return end native("ENTITY::SET_ENTITY_ALPHA",g,math.floor(255*(out and 12-i or i)/12),false) vh.wait(50) end
        if not there(g) then return end
        if out then native("ENTITY::SET_ENTITY_VISIBLE",g,false) end native("ENTITY::RESET_ENTITY_ALPHA",g)
    end
    local function visit(r) -- the second guard goes to the door and comes back
        r.step="stop"
        h.guard(r,"bank stop",function()
            local q=target(r).door local g=r.mate
            until_(r,4000,function() return speed(r.truck)<0.5 end) if h.now()~=r then return end
            native("TASK::TASK_LEAVE_ANY_VEHICLE",g,0,0) vh.wait(2000) if h.now()~=r then return end
            walk(g,q) until_(r,18000,function() return near(g,q,1.6) end) if h.now()~=r then return end
            local inside=near(g,q,1.6) if inside then fade(g,true) end until_(r,7000,function() return false end) if inside then fade(g,false) end
            if h.now()~=r then return end
            native("VEHICLE::SET_VEHICLE_DOORS_LOCKED",r.truck,1) -- its lock keeps him out too
            native("TASK::TASK_ENTER_VEHICLE",g,r.truck,25000,0,1.0,1)
            if not until_(r,25000,function() return native("PED::IS_PED_IN_VEHICLE",g,r.truck,false,false,false)==true end) and h.now()==r then native("PED::SET_PED_INTO_VEHICLE",g,r.truck,0) end
            if h.now()~=r then return end
            native("VEHICLE::SET_VEHICLE_DOORS_LOCKED",r.truck,2)
            r.leg=r.leg+1 r.step="follow" drive(r,target(r))
        end)
    end
    local function lunch(r) -- both get out and go in: the truck stands alone
        r.step="rest"
        h.guard(r,"lunch",function()
            until_(r,4000,function() return speed(r.truck)<0.5 end) if h.now()~=r then return end
            native("VEHICLE::SET_VEHICLE_ENGINE_ON",r.truck,false,true,false)
            for _,g in ipairs(r.foes) do native("TASK::TASK_LEAVE_ANY_VEHICLE",g,0,0) end vh.wait(2200) if h.now()~=r then return end
            -- one after the other through the door, and only then it is done
            local q=T.route.rest.door local men,gone={r.driver,r.mate},{} for _,g in ipairs(men) do walk(g,q) end
            local from=vh.ticks()
            while h.now()==r and #gone<#men and vh.ticks()-from<40000 do
                for i,g in ipairs(men) do if not gone[g] and near(g,q,gone[1] and 1.6 or 1.3) then
                    gone[g]=true gone[#gone+1]=g fade(g,true) if there(g) then native("ENTITY::SET_ENTITY_COLLISION",g,false,false,false) native("ENTITY::FREEZE_ENTITY_POSITION",g,true) end
                    if h.now()==r and men[3-i] and not gone[men[3-i]] then walk(men[3-i],q) end -- the way is free now
                end end
                vh.wait(150)
            end
            if h.now()==r then vh.log("Bank truck: they left it, "..#gone.." went in") h.finish(r,"Setup complete: Tail the bank truck") end
            for _,g in ipairs(gone) do if there(g) then h.delete(g) end end
        end)
    end
    local function stuck(r) -- traffic: told again, and helped along when nobody looks
        local now=vh.ticks()
        if speed(r.truck)>1.0 then r.still=nil return end
        r.still=r.still or now
        if now-r.still<12000 then return end
        r.still=now r.helped=(r.helped or 0)+1 vh.log("Bank truck: stands still, told again")
        if r.helped%3==0 and native("ENTITY::IS_ENTITY_ON_SCREEN",r.truck)~=true then
            local a,b=at(r.truck),target(r) local d=far(a,b)
            if d>50 then
                local n=h.node({x=a.x+(b.x-a.x)/d*30,y=a.y+(b.y-a.y)/d*30,z=a.z})
                if n and far(n,at(me()))>30 then native("ENTITY::SET_ENTITY_COORDS",r.truck,{x=n.x,y=n.y,z=n.z+0.6},false,false,false,false,0.0) native("ENTITY::SET_ENTITY_HEADING",r.truck,n.h) vh.log("Bank truck: helped along") end
            end
        end
        drive(r,target(r))
    end
    function T.look(r,p) -- four times a second
        if native("ENTITY::IS_ENTITY_DEAD",me())==true then return h.finish(r,"Setup failed: you died") end
        if r.step=="go" then if not r.building and far(p,r.s)<T.build then build(r) end return end
        if not there(r.truck) or K.dead(r.truck) then return h.finish(r,"Setup failed: the truck was destroyed") end
        local d=far(p,at(r.truck)) r.d=d
        for _,g in ipairs(r.foes) do local hp=native("ENTITY::GET_ENTITY_HEALTH",g) if K.dead(g) or hp and r.health[g] and hp<r.health[g]-5 and d<40 then return noticed(r,"a guard was hurt") end end
        if h.aboard(r.truck) then return noticed(r,"the player got in") end -- it is open while the guard gets back in
        if r.step=="wait" then if d<T.go then r.step="follow" drive(r,target(r)) vh.log("Bank truck: off it goes") end return end
        local body=native("VEHICLE::GET_VEHICLE_BODY_HEALTH",r.truck)
        if body and r.body and body<r.body-0.015 and d<9 then return noticed(r,"it was hit") end r.body=body
        -- Close behind it at a red light is nothing: that is only traffic
        local v=speed(r.truck) local slow=(r.step~="follow" or v<2) and 0.2 or 1
        r.heat=math.max(0,math.min(1,r.heat+(d<T.near and 0.25/4*slow or d<T.close and 0.25/11*slow or -0.25/8)))
        if r.heat>=1 then return noticed(r,"too close") end
        if d>T.lost then return h.finish(r,"Setup failed: you lost the truck") end
        if d>T.far then r.gone=r.gone or vh.ticks() if vh.ticks()-r.gone>T.patience then return h.finish(r,"Setup failed: you lost the truck") end else r.gone=nil end
        if r.step=="follow" then
            local q=target(r)
            if far(at(r.truck),q)<(q==T.route.rest and 5 or 9) then if T.route.stops[r.leg] then visit(r) elseif q~=T.route.rest then r.into=true drive(r,T.route.rest,5.0) else lunch(r) end
            else stuck(r) end
        end
    end
    function T.frame(r)
        if r.step=="go" or r.step=="wait" then return end
        if native("PED::IS_PED_SHOOTING",me())==true and (r.d or 999)<T.seen then return noticed(r,"a shot was heard") end
        if r.heat>0.05 then UI.bar(r.heat,r.heat>0.6 and 0xFF6168FF or 0xFFD05AFF) UI.box(0.42,0.118,0.16,0.008,0x000000A0) UI.box(0.42,0.118,0.16*r.heat,0.008,r.heat>0.6 and 0xFF6168FF or 0xFFD05AFF) end
    end
    function T.ask() end
    function T.line(r)
        if r.step=="go" then return "Go to the bank" end
        if r.step=="wait" then return "Find the bank truck" end
        if (r.d or 0)>T.far then return "You are losing them" end
        if r.heat>0.35 and (r.d or 99)<T.close then return "Too close, back off" end
        if r.step=="stop" then return "Wait for the guards" end
        return r.step=="rest" and "See where they go" or "Follow the bank truck"
    end
    return T
end
