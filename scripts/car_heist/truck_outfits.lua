-- A setup for the loud cash truck heist: the suits. A gang planned the same job and keeps them in a van at its lockup.
-- Steal them, quiet or loud: seen means they shoot and like you less, unseen means they never know. No police of ours.
-- Or buy them from a gang that is friendly (its page in the Dirty Money app), then just pick them up.
-- h: the same helpers as the yard, and grab, bank. Y: the yard, whose guards see and walk the same way (Y.kit)
return function(h,Y)
    local L={build=400,clear=120,wave=4,first=9000,chase=75000,reach=1.6,price=10000,friend=40,rep=-15} -- metres, dollars, reputation; wave: how many come in a car, first: ms until the first one, chase: ms they stay on you
    local K,native,me,there,at,far=Y.kit,h.native,h.me,h.there,h.at,h.far
    local E,N,W,S=-math.pi/2,0,math.pi/2,math.pi
    -- posts {x,y,facing,walk={x,y}}, zones {x1,y1,x2,y2} as in the yard; pals: where a friendly gang stands; bag: from the middle of the van
    L.lots={{name="lockup",gates={},x=-1327,y=-886,z=2.5,van={-1327,-885.9,1.22},back=3.0,bag={x=0.4,y=-2.6,z=0.18},
        posts={{-1332.5,-884.2,W+0.3},{-1342.5,-877,S,walk={-1335,-888.6}},{-1328.5,-880.6,S+0.6},{-1352,-896.5,E,walk={-1334,-901.6}},{-1311,-885,W},{-1325.3,-889.4,E},{-1314.5,-882.6,S-0.5}},
        pals={{-1321.8,-885.2,W},{-1323.2,-890,N+0.4}},
        zones={{-1349,-892,-1302,-874},{-1359,-905,-1322,-892},{-1324,-905,-1304,-890}},
        props={{"prop_am_pallet_01a",-1318.6,-890.5,0.4},{"prop_am_box_cardboard_01a",-1321.6,-888.9,0.9},{"prop_am_toolbox_01a",-1323.1,-884.6,2}}},
        {name="container court",x=-2350,y=699,z=2.3,van={-2350,700,E},back=3.0,bag={x=0.4,y=-2.6,z=0.18}, -- between the containers at Leonida Carrier; its gate stands open while this runs
        gates={{x=-2354.46,y=679.53,z=2.34,open=-5.5,ajar=-5.5,dir={0.986,-0.168},a={-2350,675},b={-2350,683}}},
        posts={{-2354.5,702.3,W},{-2346.5,697,S,walk={-2348,684}},{-2351,696.6,S+0.5},{-2367,700,E,walk={-2358,697.5}},{-2345.8,703,S-0.4},{-2355.5,697.5,W+0.6},{-2351.5,682.5,S}},
        pals={{-2356,699.6,E},{-2354.5,704,-2.3}},
        zones={{-2374,692,-2340,707},{-2353,680,-2340,692}},
        props={{"prop_am_pallet_01a",-2347.5,704.5,0.4},{"prop_am_box_cardboard_01a",-2356.8,702.6,0.9},{"prop_am_toolbox_01a",-2354.2,698.2,2}}},
        {name="Big House lot",x=-625,y=781,z=2.2,gates={},van={-625,783,N},back=3.0,bag={x=0.4,y=-2.6,z=0.18}, -- the fenced lot with the yellow trucks, open on the street side
        posts={{-627.8,779,W},{-631,768.5,W,walk={-622,768.5}},{-622.3,781,S+0.6},{-630,793,S,walk={-621.5,793}},{-621,786.5,W},{-625.5,788.2,N},{-622,774.5,S-0.5}},
        pals={{-625,776.6,N},{-628.4,779.4,-0.785}},
        zones={{-637,766,-613,799}},
        props={{"prop_am_pallet_01a",-621.8,779,0.4},{"prop_am_box_cardboard_01a",-628.2,781.8,0.9},{"prop_am_toolbox_01a",-627,779.9,2}}},
        {name="Keep Safe Storage",x=-2095,y=351,z=2.5,gates={},van={-2092,351,E},back=3.0,bag={x=0.4,y=-2.6,z=0.18}, -- the strip between the hall and its fence
        posts={{-2095.8,353.4,W},{-2102,352,N,walk={-2113,352}},{-2097.5,348.4,W},{-2087.5,348.8,N},{-2088,354,N},{-2092.5,354.2,N},{-2103.5,348.2,N+0.5}},
        pals={{-2098,351,E},{-2096.5,354,-2.3}},
        zones={{-2116,346.5,-2083,355.6}},
        props={{"prop_am_pallet_01a",-2098.8,347.6,0.4},{"prop_am_box_cardboard_01a",-2095.6,348.3,0.9},{"prop_am_toolbox_01a",-2096.4,349.2,2}}}}
    local GUARD,PHONE="ambient@scenarios@stand@guard@unarmed@male_a@average@base","ambient@scenarios@stand@cellphone@male_a@average@base"
    local pins,owed={},nil -- marks on the angry ones; a gang that was paid and whose suits were not picked up yet
    local function stars() return native("PLAYER::GET_PLAYER_WANTED_LEVEL",me()) or 0 end
    local function gangs() local b=h.bank() local ok,l=false,nil if b and b.gang_list then ok,l=pcall(b.gang_list) end return ok and type(l)=="table" and #l>0 and l or {{id="m7mara",name="M7 Mara",rep=0}} end
    function L.tidy() Y.shut(L.lots) for _,p in ipairs(pins) do vh.marker_remove(p.pin) end pins={} end
    function L.forget() owed=nil end
    local function red(g) if K.dead(g) then return end local p=vh.marker_add_for(g,"objective") if p then vh.marker_colour(p,"red") pins[#pins+1]={pin=p,ped=g} end end
    -- Backup: a car with four of them, from a road where the player does not look. They get out near you, or stay on you when you drive
    local CARS={"baller2","granger","buccaneer"}
    local function backup(r)
        r.waves=(r.waves or 0)+1
        h.guard(r,"backup",function()
            local function mine() return h.now()==r end
            local p,best=at(me()),nil
            for a=0,330,30 do
                for _,d in ipairs({80,110}) do
                    local n=h.node({x=p.x+math.cos(math.rad(a))*d,y=p.y+math.sin(math.rad(a))*d,z=p.z})
                    local m=n and far(n,p)
                    if m and m>65 and m<140 and math.abs(n.z-p.z)<10 and (not best or m<best.d) and h.wall({x=p.x,y=p.y,z=p.z+0.6},{x=n.x,y=n.y,z=n.z+1.2}) then n.d=m best=n end
                end
                vh.wait(0) if not mine() then return end
            end
            if not best then vh.log("Heist suits: no road for the backup") return end
            local k=vh.find_model(CARS[1+(r.waves-1)%#CARS]) local car=k and vh.spawn_vehicle(k,{x=best.x,y=best.y,z=best.z+0.6},best.h)
            if not car then return end
            if not mine() then return h.drop(car,true) end
            r.site[#r.site+1]={e=car,drives=true}
            local c={car=car,crew={},born=vh.ticks()}
            for i=1,L.wave do
                local m=vh.find_model("g_m_m_"..r.gang.id..(i%3==0 and "_grd_00" or "_00")) or vh.find_model("g_m_m_"..r.gang.id.."_00")
                local ped=m and vh.spawn_ped(m,{x=best.x+2.5,y=best.y+i,z=best.z+0.5},best.h)
                if ped then
                    if not mine() then return h.drop(ped) end
                    r.foes[#r.foes+1]=ped c.crew[#c.crew+1]=ped
                    K.arm(ped,true) native("PED::SET_PED_INTO_VEHICLE",ped,car,#c.crew-2) red(ped)
                end
                vh.wait(100) if not mine() then return end
            end
            if #c.crew==0 then return end
            native("VEHICLE::SET_VEHICLE_ENGINE_ON",car,true,true,false) native("PED::SET_DRIVER_ABILITY",c.crew[1],1.0)
            r.cars=r.cars or {} r.cars[#r.cars+1]=c
            vh.log(("Heist suits: backup %d, %d of them, %d m away"):format(r.waves,#c.crew,math.floor(best.d)))
        end)
    end
    local function ride(r,c,p) -- twice a second
        local now=vh.ticks() if c.out or now<(c.next or 0) then return end c.next=now+500
        local driver,car=c.crew[1],c.car
        local driving=native("PED::IS_PED_IN_ANY_VEHICLE",me(),false,false,false)==true
        local d=there(car) and far(at(car),p) or 0
        local speed=there(car) and native("ENTITY::GET_ENTITY_SPEED",car) or 0
        c.still=speed<1.5 and now-c.born>4000 and (c.still or now) or nil
        if K.dead(driver) or K.dead(car) or d<28 and not driving or c.still and now-c.still>4000 then
            c.out=true
            for _,g in ipairs(c.crew) do if not K.dead(g) then native("TASK::TASK_LEAVE_ANY_VEHICLE",g,0,0) end end
            h.guard(r,"backup on foot",function() vh.wait(1400) if h.now()==r then K.fight(r,c.crew,true) end end)
            return
        end
        if c.driving==nil or driving~=c.driving or now-(c.told or 0)>2500 then
            local first=c.driving~=driving c.driving,c.told=driving,now
            if driving then if first then native("TASK::TASK_VEHICLE_CHASE",driver,me(),0) end
            else native("TASK::TASK_VEHICLE_DRIVE_TO_COORD",driver,car,p,27.0,0,native("ENTITY::GET_ENTITY_MODEL",car) or 0,786468,8.0,-1.0) end
        end
    end
    local function hunted(r,p) -- a car of theirs is still on you
        if vh.ticks()-(r.took or 0)>L.chase then return false end
        for _,c in ipairs(r.cars or {}) do if not c.out and not K.dead(c.crew[1]) and there(c.car) and far(at(c.car),p)<130 then return true end end
        return false
    end
    local function caught(r,why)
        if r.alarm then return end
        r.alarm=vh.ticks() vh.log("Heist suits: "..why)
        if r.free then vh.notify(r.gang.name.." saw you.")
        else
            local b=h.bank() local ok,done=false,nil if b and b.gang_mark then ok,done=pcall(b.gang_mark,r.gang.id,L.rep) end
            vh.notify(r.gang.name.." saw you."..(ok and done and " "..L.rep.." reputation" or ""))
        end
        for _,g in ipairs(r.foes) do red(g) end
        K.fight(r,r.foes,true)
        if not r.bought then r.more=vh.ticks()+L.first end -- one car now, one when the bag is gone
    end
    -- free: a test, nothing is taken from the save
    local last
    L.heavy={name="heavy gear"} -- with the body armor in it
    local function what(r) return r.goods and r.goods.name or "outfits" end
    local function it(r) return what(r):find("gear") and "it" or "them" end
    function L.start(free,n,o) -- n: which lockup, for tests. o: L.heavy for the loud bank job
        local list,cold,warm=gangs(),{},nil
        for _,g in ipairs(list) do if g.rep<L.friend then cold[#cold+1]=g elseif not warm or g.rep>warm.rep then warm=g end end
        if #cold==0 then cold=list end
        local p,from=at(me()),{} for i,q in ipairs(L.lots) do if far(p,q)>=150 then from[#from+1]=i end end
        if #from>1 then for k,i in ipairs(from) do if i==last then table.remove(from,k) break end end end
        n=L.lots[n] and n or from[math.random(math.max(1,#from))]
        local s=n and L.lots[n]
        if not s or far(p,s)<150 then vh.notify("You are at the lockup already. Come back from further away.") return end
        last=n
        local r={setup="suits",yard=true,mod=L,step="go",s=s,lot=n,free=free,gang=owed or cold[math.random(#cold)],goods=o,bought=owed~=nil,seller=free and "any gang" or warm and warm.name or nil,foes={},site={},blacks={},alert={},health={},caught=caught}
        h.pin(r,function() return vh.marker_add(s,"objective") end)
        if r.bought then vh.notify(r.gang.name.." has the "..what(r).." ready at the lockup.")
        else vh.notify(r.gang.name.." has the "..what(r).." you need. "..(r.seller and "Steal "..it(r)..", or buy "..it(r).." from "..r.seller.."." or "Steal "..it(r)..". A gang with "..L.friend.." reputation would sell you some.")) end
        return r
    end
    -- For the app: is there something to buy, and what it costs. Only until the gang at the lockup is there
    function L.deal() local r=h.now() if r and r.mod==L and r.step=="go" and not r.building and not r.bought then return {price=r.free and 0 or L.price} end end
    function L.buy(id,name)
        if not L.deal() then return false end
        local r=h.now() r.gang,r.bought={id=id,name=name,rep=L.friend},true
        if not r.free then owed=r.gang end
        vh.notify(name.." has the outfits ready. Pick them up at the lockup.") vh.log("Heist suits: bought from "..id)
        return true
    end
    local function build(r)
        r.building=true
        h.guard(r,"lockup",function()
            local s=r.s
            local function mine() return h.now()==r end
            local function ground(x,y)
                local q={x=x+0.0,y=y+0.0,z=s.z}
                for _=1,40 do local z=h.land(q) if z then return z end native("STREAMING::REQUEST_COLLISION_AT_COORD",q) vh.wait(0) if not mine() then return s.z end end
                return s.z
            end
            local function keep(e,drives) if not e then return end if mine() then r.site[#r.site+1]={e=e,drives=drives} else h.drop(e,drives) end return mine() and e or nil end
            K.calm({x=s.x-35.0,y=s.y-25.0,z=s.z-5},{x=s.x+25.0,y=s.y+15.0,z=s.z+12})
            local v=s.van local fx,fy=-math.sin(v[3]),math.cos(v[3]) local z=ground(v[1],v[2])
            if not K.room({x=v[1]-fx*2.6,y=v[2]-fy*2.6,z=z+1.1},{x=v[1]+fx*2.6,y=v[2]+fy*2.6,z=z+1.1}) then return h.finish(r,"Setup failed: the lockup is blocked") end
            local k=vh.find_model("speedo") local van=k and keep(vh.spawn_vehicle(k,{x=v[1]+0.0,y=v[2]+0.0,z=z+0.7},v[3]),true)
            if not van then return mine() and h.finish(r,"Setup failed: no van") end
            native("PHYSICS::ACTIVATE_PHYSICS",van) native("VEHICLE::SET_VEHICLE_DOORS_LOCKED",van,2)
            vh.wait(1000) if not mine() then return end
            native("VEHICLE::SET_VEHICLE_DOOR_OPEN",van,3,false,true) -- the right one at the back; the van brings its own load, so the bag lies at the very edge
            k=vh.find_model("prop_am_con_bag_player_duffle_01a") local bag=k and keep(vh.spawn_object(k,{x=v[1]+0.0,y=v[2]+0.0,z=z+4}))
            if not bag then return mine() and h.finish(r,"Setup failed: no bag") end
            native("ENTITY::ATTACH_ENTITY_TO_ENTITY",bag,van,0,s.bag,{x=0,y=0,z=0},false,false,false,false,2) native("ENTITY::SET_ENTITY_COLLISION",bag,false,false,false)
            r.van,r.bag,r.spot=van,bag,{x=v[1]-fx*s.back,y=v[2]-fy*s.back,z=z}
            for _,q in ipairs(s.props) do
                k=vh.find_model(q[1]) local e=k and keep(vh.spawn_object(k,{x=q[2]+0.0,y=q[3]+0.0,z=ground(q[2],q[3])}))
                if not mine() then return end
                if e then native("ENTITY::SET_ENTITY_HEADING",e,q[4]) native("ENTITY::FREEZE_ENTITY_POSITION",e,true) end
            end
            K.enemies()
            for i,q in ipairs(r.bought and s.pals or s.posts) do
                local m=vh.find_model("g_m_m_"..r.gang.id..(i%3==0 and "_grd_00" or "_00")) or vh.find_model("g_m_m_"..r.gang.id.."_00")
                local ped=m and vh.spawn_ped(m,{x=q[1]+0.0,y=q[2]+0.0,z=ground(q[1],q[2])},q[3])
                if ped then
                    if not mine() then h.drop(ped) return end
                    r.foes[#r.foes+1]=ped native("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS",ped,true)
                    vh.wait(150)
                    r.health[ped]=native("ENTITY::GET_ENTITY_HEALTH",ped)
                    if q.walk then h.guard(r,"patrol",function() K.patrol(r,ped,{{x=q[1]+0.0,y=q[2]+0.0,z=s.z},{x=q.walk[1]+0.0,y=q.walk[2]+0.0,z=s.z}}) end)
                    else h.clip(ped,i==3 and PHONE or GUARD) end
                end
            end
            if not mine() then return end
            if #r.foes==0 then return h.finish(r,"Setup failed: nobody there") end
            vh.log(("Heist suits: %s, %d of them, %s"):format(r.gang.id,#r.foes,r.bought and "bought" or "to steal"))
            r.step="yard" h.pin(r,function() return vh.marker_add_for(bag,"objective") end)
        end)
    end
    function L.look(r,p)
        if native("ENTITY::IS_ENTITY_DEAD",me())==true then return h.finish(r,"Setup failed: you died") end
        for i=#pins,1,-1 do if K.dead(pins[i].ped) then vh.marker_remove(pins[i].pin) table.remove(pins,i) end end
        if r.step=="go" then if not r.building and far(p,r.s)<L.build then build(r) end return end
        if r.step=="yard" and r.bag then h.stow(r.bag,r.van,r.s.bag) end
        if not r.alarm then
            if r.bought then -- they are on your side, until you hurt one
                for _,g in ipairs(r.foes) do local hp=native("ENTITY::GET_ENTITY_HEALTH",g) if K.dead(g) or hp and r.health[g] and hp<r.health[g] then caught(r,"a friend was hurt") break end end
            else K.look(r,p) end
        end
        if r.alarm and not r.bought then
            if (r.waves or 0)<1 and r.more and vh.ticks()>r.more or (r.waves or 0)==1 and r.step=="clear" and far(p,r.s)<L.clear then backup(r) end
            for _,c in ipairs(r.cars or {}) do ride(r,c,p) end
        end
        r.hunted=r.alarm and not r.bought and hunted(r,p) or false
        if r.step=="clear" and far(p,r.s)>L.clear and stars()==0 and not r.hunted then
            if r.bought then owed=nil end
            vh.log("Heist suits: done, "..(r.bought and "bought" or r.alarm and "seen" or "unseen"))
            h.finish(r,"Setup complete: "..(r.bought and "Pick up the "..what(r) or "Steal the "..what(r)))
        end
    end
    local then_
    function L.frame(r)
        if r.step~="go" and #r.s.gates>0 then -- the yard code moves gates itself, but only for the gang you steal from
            local now=vh.ticks() local dt=math.min(0.1,(now-(then_ or now))/1000) then_=now
            if r.bought then Y.gates(r.s,function(g) return g.opened and 1 or g.ajar and math.abs(g.ajar/g.open) or 0 end,dt) end
        end
        if not r.bought then Y.frame(r) end
    end
    local function take(r)
        r.step="taking"
        h.guard(r,"outfits",function()
            h.grab(there(r.bag) and at(r.bag) or r.spot,function() h.delete(r.bag) r.bag=nil end)
            if h.now()==r then r.step,r.took="clear",vh.ticks() h.pin(r) end
        end)
    end
    function L.ask(r)
        if r.step~="yard" or not r.spot or native("PED::IS_PED_IN_ANY_VEHICLE",me(),false,false,false)==true then return end
        local p=at(me()) if far(p,r.spot)<L.reach and math.abs(p.z-r.spot.z)<2.5 then return "[E] Take the "..what(r),take end
    end
    function L.line(r)
        if r.step=="go" then return r.bought and "Pick up the "..what(r) or "Go to the lockup" end
        if r.step=="taking" then return "" end
        if r.seen and not r.alarm then return r.seen=="A guard sees you" and "They see you" or r.seen end
        if r.step=="yard" then return r.bought and "Pick up the "..what(r) or "Steal the "..what(r) end
        if far(at(me()),r.s)<=L.clear then return "Leave the area" end
        return stars()>0 and "Lose the police" or "Lose the gang"
    end
    return L
end
