-- The first setup of the quiet cash truck heist: a plain black truck out of a security yard.
-- Quiet or loud is up to the player: guards taken out without a sound means no alarm, a shot or a look too long means police.
-- Every yard is made for its place: its own trucks, posts, walks, gates and way in. All of it stands before the player is near.
return function(h)
    local Y={build=500,see=26,cone=0.45,time=2,body=18,stars=2,gun=60,door=16,hide=10} -- metres; time: seconds until a guard is sure
    Y.hidings={{x=-1626,y=-1651,z=6.0,h=0.0},
        {x=-2553,y=594,z=2.2,h=0.9}, -- the scrap yard, behind the long hall
        {x=-884,y=244,z=1.6,h=0.0}, -- the building site under the red crane
        {x=-1251,y=-112,z=1.2,h=-0.7}} -- the yard with the crates, behind the wall. h: how the truck stands there. draft: as in truck_tail.lua
    Y.hiding=Y.hidings[1] -- the current one, also for the explosives and the heist itself. at: its number, once one was picked
    function Y.use(n) if Y.hidings[n] then Y.hiding,Y.at=Y.hidings[n],n end end
    local E,N,W,S=-math.pi/2,0,math.pi/2,math.pi -- facing
    -- trucks {x,y,facing,black}, posts {x,y,facing,walk={x,y}}, zones {x1,y1,x2,y2}: where a stranger should not be,
    -- way: how to get in on foot. gates: the game's own, where the leaf hangs and how far it slides; ajar: open that much from the start (all the way, or it looks out of line)
    local DTH={name="DTH depot",x=-1799,y=-1031,z=3.55,way={x=-1888,y=-997,z=3.6},
        trucks={{-1805.1,-1015.3,E},{-1805.1,-1018.85,E},{-1805.1,-1022.35,E},{-1805.1,-1025.85,E},{-1788.3,-1020,N},{-1788.3,-1030,N},{-1807.5,-1046.3,E,true},{-1821,-1046.3,E,true}},
        posts={{-1796.8,-1008.5,N,gate=true},{-1797,-1014,S,walk={-1797,-1040}},{-1826,-1041,W,walk={-1862,-1043}},{-1812.5,-1037,S},{-1789.5,-1037.5,W},{-1802.5,-1030,E}},
        zones={{-1822,-1050,-1784,-1004.5},{-1898,-1050,-1822,-1036},{-1898,-1036,-1866,-996}},
        gates={{x=-1793.64,y=-1004.6,z=3.5,open=-5.6,a={-1790,-1007},b={-1790,-1002}},{x=-1885.6,y=-995.3,z=3.5,open=5.6,ajar=5.6,a={-1888.5,-998},b={-1888.5,-993}}},
        props={{"prop_am_barrier_hut_02a",-1800.6,-1008.2,N},{"prop_am_roadcone_01a",-1798.4,-1006.2,N},{"prop_am_roadcone_01a",-1798.4,-1010.4,N},{"prop_am_sign_restrictedarea_01a",-1883.5,-997.2,S}}}
    -- The mail depot: the trucks stand along the parking spaces, the black ones at the far end
    local MAIL={name="mail depot",x=-2178,y=434,z=2.4,way={x=-2184,y=468,z=2.4},
        trucks={{-2187.2,421,E},{-2187.2,425,E},{-2187.2,429,E},{-2187.2,433,E},{-2187.2,437,E},{-2187.2,441,E},{-2177.2,416,N,true},{-2180.8,416,N,true}},
        posts={{-2189,460.5,N},{-2179.5,456,S,walk={-2179.5,425}},{-2165.5,440,W},{-2183,445.5,N+0.5},{-2174,430.5,W},{-2179,421.5,N}},
        zones={{-2192,411,-2163,458}},gates={},
        props={{"prop_am_roadcone_01a",-2187,462,N},{"prop_am_roadcone_01a",-2176,462,N},{"prop_am_sign_restrictedarea_01a",-2190.5,462.5,N}}}
    -- The lot by the railway: one row in the parking strip, a lane on each side
    local RAIL={name="railway lot",x=-2270,y=590,z=2.5,way={x=-2265,y=622,z=2.5},
        trucks={{-2272.6,603,E},{-2272.6,599.2,E},{-2272.6,595.4,E},{-2272.6,591.6,E},{-2272.6,587.8,E},{-2272.6,584,E},{-2272.6,576.4,E,true},{-2272.6,572.6,E,true}},
        posts={{-2266,608,N},{-2264,600,S,walk={-2264,576}},{-2279,592,W,walk={-2279,574}},{-2266.5,588,E},{-2277.5,570.5,S},{-2267,579.5,N}},
        zones={{-2282,568,-2262,609}},gates={},
        props={{"prop_am_roadcone_01a",-2268,610,N},{"prop_am_roadcone_01a",-2262,610,N},{"prop_am_sign_restrictedarea_01a",-2270,611,N}}}
    -- The container dock: with their backs to the fence along the rails, which runs from north-west to south-east
    local NE,NW,SE=-math.pi/4,math.pi/4,-math.pi*3/4
    local DOCK={name="container dock",x=-1706,y=747,z=3.7,way={x=-1721,y=777,z=3.7},
        trucks={{-1716,752,NE},{-1713.4,749.4,NE},{-1710.8,746.8,NE},{-1708.2,744.2,NE},{-1705.6,741.6,NE},{-1703,739,NE},{-1700.4,736.4,NE,true},{-1697.8,733.8,NE,true}},
        posts={{-1719,770,NW},{-1709,758,SE,walk={-1695,744}},{-1713.5,759,NW},{-1703,747.5,NE},{-1699,742.5,NW},{-1693.5,740,SE}},
        zones={{-1722,744,-1696,762},{-1712,730,-1690,752}},gates={},
        props={{"prop_am_roadcone_01a",-1723,772,N},{"prop_am_roadcone_01a",-1716,772,N},{"prop_am_sign_restrictedarea_01a",-1715,771,NW}}}
    Y.lots={DTH,MAIL,RAIL,DOCK}
    Y.marked={0x0490E2EF,0x2B75F975,0x3D54D472,0x5896D292,0x756B5EA1,0x9F32E104,0xED2D2A0C,0xF3E24192,0xFADE2B21} Y.black={0x249BEBC5,0x61C4D9C5}
    local native,me,there,at,far,aboard=h.native,h.me,h.there,h.at,h.far,h.aboard
    local GUARDS=vh.joaat("DM_YARD_GUARDS") local last
    local function dead(e) return not there(e) or native("ENTITY::IS_ENTITY_DEAD",e)==true or native("ENTITY::IS_ENTITY_A_PED",e)==true and (native("PED::IS_PED_FATALLY_INJURED",e)==true or native("PED::WAS_PED_KNOCKED_OUT",e)==true) end
    -- grabbed, being taken down or lying there: he sees nothing and tells nobody
    local function held(g) return native("PED::GET_PED_IS_BEING_GRAPPLED",g)==true or native("PED::IS_PED_BEING_STEALTH_KILLED",g)==true or native("PED::IS_PED_RAGDOLL",g)==true end
    local function heard() return native("PED::IS_PED_SHOOTING",me())==true and native(0x272EFAD142263DCA,me())~=true end -- a shot, not a silenced one
    local function stars() return native("PLAYER::GET_PLAYER_WANTED_LEVEL",me()) or 0 end
    local function within(s,p,more)
        if math.abs(p.z-s.z)>8 then return false end
        if s.inside then return s.inside(p,more) end
        for _,q in ipairs(s.zones) do if p.x>q[1]-more and p.y>q[2]-more and p.x<q[3]+more and p.y<q[4]+more then return true end end
        return false
    end
    local function living(r) local n=0 for _,g in ipairs(r.foes) do if not dead(g) then n=n+1 end end return n end
    -- The gates: the game's own leaf, slid along. Closed again by the game when it loads anew, so looked at all the time
    local function way(g,i) return g.dir and g.dir[i] or i==1 and 1 or 0 end -- dir: which way it slides, along x if not given
    local function leaf(g)
        if g.e and there(g.e) then return g.e end
        g.e=nil
        local e=h.thing({x=g.a[1],y=g.a[2],z=g.z+1.5},{x=g.b[1],y=g.b[2],z=g.z+1.5})
        if e and far(at(e),g)<7 then local q=at(e) g.e,g.at=e,(q.x-g.x)*way(g,1)+(q.y-g.y)*way(g,2) end
        return g.e
    end
    local function gates(s,want,dt) -- want(g): how far open, 0 to 1
        for _,g in ipairs(s.gates) do
            if far(at(me()),g)<120 and leaf(g) then
                local to=g.open*want(g) local d=to-g.at
                if math.abs(d)>0.01 then
                    local step=math.min(math.abs(d),2.2*dt) g.at=g.at+(d>0 and step or -step)
                    native("ENTITY::SET_ENTITY_COORDS",g.e,{x=g.x+g.at*way(g,1),y=g.y+g.at*way(g,2),z=g.z},false,false,false,false,0.0)
                end
            end
        end
    end
    Y.gates,Y.thing=gates,h.thing
    function Y.shut(l) for _,s in ipairs(l or Y.lots) do for _,g in ipairs(s.gates) do if g.e and there(g.e) and math.abs(g.at)>0.01 and far(at(me()),g)>25 then native("ENTITY::SET_ENTITY_COORDS",g.e,{x=g.x,y=g.y,z=g.z},false,false,false,false,0.0) g.at=0 end end end end
    -- Parked cars of the city in a truck's place: out of sight while this runs, never the player's own
    local tucked={}
    function Y.tidy() Y.shut() if Y.off then native("VEHICLE::SET_ALL_VEHICLE_GENERATORS_ACTIVE_IN_AREA",Y.off[1],Y.off[2],true,true) Y.off=nil end for _,e in ipairs(tucked) do h.hide(e,false) end tucked={} end
    local function room(a,b) -- whatever the city parked there; false when somebody sits in it
        for _=1,4 do
            local e=h.sweep(a,b,1) if not e then break end
            if there(native("VEHICLE::GET_PED_IN_VEHICLE_SEAT",e,-1)) then return false end
            h.hide(e,true) tucked[#tucked+1]=e
        end
        return true
    end
    local function clear(r,a,b) -- the same, but waits for traffic to move on; false when the run is over or it stays blocked
        for _=1,20 do if h.now()~=r then return false end if room(a,b) then return h.now()==r end vh.wait(500) end return false
    end
    local function calm(a,b) Y.off={a,b} native("VEHICLE::SET_ALL_VEHICLE_GENERATORS_ACTIVE_IN_AREA",a,b,false,true) end -- no new parked cars there for now
    local function enemies()
        pcall(native,"PED::ADD_RELATIONSHIP_GROUP",GUARDS,h.aligned)
        local mygroup=native("PED::GET_PED_RELATIONSHIP_GROUP_HASH",me())
        native("PED::SET_RELATIONSHIP_BETWEEN_GROUPS",5,GUARDS,mygroup) native("PED::SET_RELATIONSHIP_BETWEEN_GROUPS",5,mygroup,GUARDS)
    end

    local function lot(p,not_these)
        local list={} for i,s in ipairs(Y.lots) do if not s.draft and not not_these[i] and far(p,s)>200 then list[#list+1]=i end end
        if #list>1 then for k,i in ipairs(list) do if i==last then table.remove(list,k) break end end end
        return #list>0 and list[math.random(#list)] or nil
    end
    function Y.start(n)
        local tried={} n=Y.lots[n] and n or lot(at(me()),tried)
        if not n then vh.notify("You are at the yard already. Come back from further away.") return end
        last=n
        local r={setup="yard",yard=true,step="go",lot=n,s=Y.lots[n],tried=tried,foes={},site={},blacks={},alert={},health={}}
        h.pin(r,function() return vh.marker_add(r.s.way or r.s,"objective") end)
        return r
    end
    local function build(r)
        if r.building then return end
        r.building=true
        h.guard(r,"yard",function()
            local s=r.s
            local function mine() return h.now()==r end
            local seen={}
            local function ground(x,y) -- the ground there; it loads in small patches
                local key=math.floor(x*10+0.5).."|"..math.floor(y*10+0.5) if seen[key] then return seen[key] end
                local q={x=x+0.0,y=y+0.0,z=s.z}
                for _=1,40 do
                    local z=h.land(q) if z then seen[key]=z return z end
                    native("STREAMING::REQUEST_COLLISION_AT_COORD",q) vh.wait(0) if not mine() then return end
                end
            end
            local function keep(e,drives) if not e then return end if mine() then r.site[#r.site+1]={e=e,drives=drives} else h.drop(e,drives) end return e end
            local function prop(q)
                local z=ground(q[2],q[3]) if q.fence then local b=ground(q[2]+math.cos(q[4])*3,q[3]+math.sin(q[4])*3) z=z and b and math.min(z,b) or z end
                if not mine() then return end
                local k=vh.find_model(q[1]) local e=keep(k and vh.spawn_object(k,{x=q[2]+0.0,y=q[3]+0.0,z=z or s.z}))
                if e then native("ENTITY::SET_ENTITY_HEADING",e,q[4]) native("ENTITY::FREEZE_ENTITY_POSITION",e,true) end -- spawn_object takes no heading
            end
            -- No new parked cars here for now, or they come inside the trucks
            calm({x=s.x-110.0,y=s.y-60.0,z=s.z-5},{x=s.x+30.0,y=s.y+45.0,z=s.z+12})
            local model,trucks=vh.find_model("stockade"),{}
            for _,q in ipairs(s.trucks) do
                local z=ground(q[1],q[2]) if not mine() then return end
                local fx,fy=-math.sin(q[3])*3.2,math.cos(q[3])*3.2 local a,b={x=q[1]-fx,y=q[2]-fy,z=(z or s.z)+1.1},{x=q[1]+fx,y=q[2]+fy,z=(z or s.z)+1.1}
                local free=z~=nil and room(a,b)
                if free and model then
                    local w={x=q[1]+0.0,y=q[2]+0.0,z=z+0.8}
                    local e=keep(vh.spawn_vehicle(model,w,q[3]),true)
                    if e then
                        native("VEHICLE::SET_VEHICLE_DOORS_LOCKED",e,2) native("PHYSICS::ACTIVATE_PHYSICS",e)
                        trucks[#trucks+1]={e=e,at=w,dark=q[4]}
                    end
                end
            end
            vh.wait(1200) if not mine() then return end
            local stand=0
            for _,t in ipairs(trucks) do
                if there(t.e) and far(at(t.e),t.at)<=0.8 and native("ENTITY::GET_ENTITY_UPRIGHT_VALUE",t.e)>=0.95 then
                    stand=stand+1
                    native("_UNNAMED::_0x6641A3E95C5A9BCF",t.e,t.dark and Y.black[1+#r.blacks%2] or Y.marked[math.random(#Y.marked)])
                    if t.dark then native("VEHICLE::SET_VEHICLE_DOORS_LOCKED",t.e,1) r.blacks[#r.blacks+1]=t.e end
                else h.delete(t.e) end
            end
            vh.log(("Cash truck: yard %d (%s), %d trucks stand, %d black, %d cars tucked away"):format(r.lot,s.name,stand,#r.blacks,#tucked))
            if #r.blacks==0 or stand<4 then -- another place
                for _,x in ipairs(r.site) do h.delete(x.e) end
                r.site,r.blacks={},{} r.tried[r.lot]=true Y.tidy()
                local n=lot(at(me()),r.tried) if not n then return h.finish(r,"Setup failed: no good place found") end
                last=n r.lot,r.s,r.building=n,Y.lots[n],nil h.pin(r,function() return vh.marker_add(r.s.way or r.s,"objective") end)
                return
            end
            local next,busy=0,6 -- six at a time, or it takes ten seconds
            for _=1,busy do h.guard(r,"props",function() while next<#s.props and mine() do next=next+1 prop(s.props[next]) end busy=busy-1 end) end
            while busy>0 and mine() do vh.wait(0) end
            if not mine() then return end
            -- The guards
            enemies()
            for i,q in ipairs(s.posts) do
                local k=vh.find_model(i%3==0 and "s_m_x_aa_armoredtruckdriver_00" or "s_m_x_aa_securityguard_00")
                local w={x=q[1]+0.0,y=q[2]+0.0,z=ground(q[1],q[2]) or s.z} if not mine() then return end
                local ped=k and vh.spawn_ped(k,w,q[3])
                if ped then
                    if not mine() then h.drop(ped) return end
                    r.foes[#r.foes+1]=ped if q.gate then r.porter=ped end native("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS",ped,true)
                    vh.wait(150)
                    r.health[ped]=native("ENTITY::GET_ENTITY_HEALTH",ped)
                    if q.walk then h.guard(r,"patrol",function() Y.patrol(r,ped,{{x=q[1]+0.0,y=q[2]+0.0,z=s.z},{x=q.walk[1]+0.0,y=q.walk[2]+0.0,z=s.z}}) end)
                    else h.clip(ped,"ambient@scenarios@stand@guard@unarmed@male_a@average@base") end
                end
            end
            vh.log(("Cash truck: %d guards, %d props"):format(#r.foes,#r.site-stand))
            if not mine() then return end
            if #r.foes==0 then return h.finish(r,"Setup failed: nobody there") end
            r.step="yard"
        end)
    end
    function Y.patrol(r,ped,points)
        local i=1
        local function busy() return (r.alert[ped] or 0)>0 or r.coming and r.coming[ped] or r.check and r.check[ped] end
        while h.now()==r and not r.alarm and r.step~="gone" and not dead(ped) do
            i=i%#points+1
            local q=points[i]
            native("TASK::TASK_GO_TO_COORD_ANY_MEANS",ped,q,1.0,nil,false,0,0.0)
            local from=vh.ticks()
            while h.now()==r and not r.alarm and not dead(ped) and far(at(ped),q)>1.2 and vh.ticks()-from<30000 do
                if busy() then break end
                vh.wait(200)
            end
            while h.now()==r and not r.alarm and not dead(ped) and busy() do vh.wait(200) end -- he looks at what he saw, or at the drill of the bank
            vh.wait(math.random(1500,3500))
        end
    end
    local BIG={"weapon_smg_micro","weapon_smg_compact"}
    local function arm(g,hard) -- hard: aims better, takes more, and every second one has a bigger gun
        native("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS",g,false) native("PED::SET_PED_RELATIONSHIP_GROUP_HASH",g,GUARDS)
        for _,n in ipairs({6,7,43,107}) do native("PED::SET_PED_COMBAT_ATTRIBUTES",g,n,true) end
        native("PED::SET_PED_ACCURACY",g,hard and 38 or 25)
        local gun=vh.joaat("weapon_pistol") vh.give_weapon(g,"weapon_pistol")
        if hard then
            local hp=native("ENTITY::GET_ENTITY_HEALTH",g) -- no armour call in this game: half as much health again
            if hp and hp>0 then hp=math.floor(hp*1.5) native("ENTITY::SET_ENTITY_MAX_HEALTH",g,hp) native("ENTITY::SET_ENTITY_HEALTH",g,hp,me(),false,false) end
            local big=vh.joaat(BIG[math.random(#BIG)])
            if math.random()<0.5 and native("WEAPON::IS_WEAPON_VALID",big)==true then gun=big vh.give_weapon(g,big) end
        end
        native("WEAPON::SET_CURRENT_PED_WEAPON",g,gun,true,0,false,false,0) native("PED::SET_PED_KEEP_TASK",g,true)
    end
    local function fight(r,mad,hard) -- all of them go for the player
        mad=mad or r.foes
        h.guard(r,"alarm",function()
            for _,g in ipairs(mad) do
                if h.now()~=r then return end
                if not dead(g) then
                    arm(g,hard) native("TASK::TASK_COMBAT_PED",g,me(),0,16,0,0)
                    vh.wait(math.random(150,450)) -- not all in the same moment
                end
            end
        end)
    end
    local function alarm(r,why)
        if r.alarm then return end
        r.alarm=vh.ticks() vh.log("Cash truck: alarm, "..why)
        for _,b in ipairs(r.blacks) do if there(b) then pcall(native,"VEHICLE::SET_VEHICLE_ALARM",b,true) end end
        if stars()<Y.stars then native("PLAYER::VI_RAISE_PLAYER_WANTED_LEVEL",me(),Y.stars) end
        Y.kit.told(why)
        fight(r)
    end
    -- Is that in front of him, near enough, with nothing in between?
    local function sees(g,e,most)
        local a,b=at(g),at(e) local d=far(a,b)
        if d>most or math.abs(a.z-b.z)>5 then return end
        local head=native("ENTITY::GET_ENTITY_HEADING",g)
        if (-(b.x-a.x)*math.sin(head)+(b.y-a.y)*math.cos(head))/math.max(d,0.1)<(d>1.5 and Y.cone or 0) then return end -- never behind him, however near
        return native("ENTITY::HAS_ENTITY_CLEAR_LOS_TO_ENTITY",g,e,true,false)==true and d or nil
    end
    -- He found a body: he walks to it and looks, then he tells. Time to take him down
    local function check(r,g,x)
        r.check[g]=true vh.log("A guard goes to look at a body")
        h.guard(r,"body",function()
            local z,from,got=r.ease,vh.ticks(),nil
            local function on() return h.now()==r and not r.alarm and not dead(g) end
            native("TASK::TASK_GO_TO_COORD_ANY_MEANS",g,at(x),1.0,nil,false,0,0.0)
            while on() and (vh.ticks()-from<z.check or not got or vh.ticks()-got<z.stand) do
                if held(g) then from,got=vh.ticks(),nil
                elseif not got and (not there(x) or far(at(g),at(x))<1.8 or vh.ticks()-from>z.check+4000) then got=vh.ticks() if there(x) then native("TASK::TASK_TURN_PED_TO_FACE_COORD",g,at(x),2500) end end
                vh.wait(200)
            end
            r.check[g]=nil
            if on() then vh.log("A guard found a body") return (r.caught or alarm)(r,"a guard found a body") end
        end)
    end
    local function look(r,p) -- four times a second
        r.seen=nil
        local inside=within(r.s,p,1.5)
        local z=r.ease -- the bank is easier on the player
        for _,g in ipairs(r.foes) do
            if held(g) then r.alert[g]=0
            elseif not dead(g) then
                local d=inside and sees(g,me(),Y.see)
                local why=d and "a guard saw the player" or nil
                local what,to="A guard sees you",p -- for the line on the screen, and where he looks
                local hp=native("ENTITY::GET_ENTITY_HEALTH",g)
                local hurt=r.health[g] and hp and hp<r.health[g] if hurt and not why then why,what="a guard was hurt","A guard is hurt" end
                if not why then for _,x in ipairs(r.foes) do if x~=g and dead(x) and there(x) and sees(g,x,z and z.body or Y.body) then if z then if not r.check[g] then check(r,g,x) end else why,d,what,to="a guard found a body",99,"A guard found a body",at(x) end break end end end
                local was=r.alert[g] or 0
                local most=z and (r.coming[g] and z.busy or z.time) or Y.time
                if why then
                    r.alert[g]=was+(hurt and most/16 or 0.25*(d<5 and (z and z.near or 1.7) or 1)) if not r.seen or to==p and not hurt then r.seen=what end -- hurt: 4 s to finish him, he is busy with the player
                    if was==0 then native("TASK::TASK_TURN_PED_TO_FACE_COORD",g,to,2500) end
                    if r.alert[g]>=most then vh.log(("Guard %d: %s, %.0f m"):format(_,why,far(at(g),to))) return (r.caught or alarm)(r,why) end
                else r.alert[g]=math.max(0,was-0.125) if z and r.check[g] and not r.seen then r.seen="A guard found a body" end end
            end
        end
        if not r.clear and living(r)==0 then r.clear=true if r.caught then vh.notify("All of them are down. Nobody saw you.") else vh.notify("All guards down. No alarm.") end end
    end
    local function markTruck(r,p) -- on the nearer of the black ones
        local near for _,b in ipairs(r.blacks) do if there(b) and (not near or far(at(b),p)<far(at(near),p)) then near=b end end
        if near and not (r.marked and h.same(near,r.marked)) then r.marked=near h.pin(r,function() return vh.marker_add_for(near,"objective") end) end
    end
    local function away(r) -- the yard goes once the player is far from it
        r.away=true
        for _,x in ipairs(r.site) do if not h.same(x.e,r.truck) then h.drop(x.e,x.drives) end end r.site={}
        for _,g in ipairs(r.foes) do h.drop(g) end r.foes={}
    end
    function Y.look(r,p)
        if native("ENTITY::IS_ENTITY_DEAD",me())==true then return h.finish(r,"Setup failed: you died") end
        if r.step=="go" then if far(p,r.s)<Y.build then build(r) end return end
        if r.step=="yard" then
            for i=#r.blacks,1,-1 do if dead(r.blacks[i]) then table.remove(r.blacks,i) end end
            if #r.blacks==0 then return h.finish(r,"Setup failed: the black trucks were destroyed") end
            for _,b in ipairs(r.blacks) do if aboard(b) then r.truck=b r.step="out" h.pin(r) end end
            if r.step=="yard" and (r.marked or not r.s.way or within(r.s,p,0)) then markTruck(r,p) end
            if not r.alarm then look(r,p) end
            return
        end
        if dead(r.truck) then return h.finish(r,"Setup failed: the truck was destroyed") end
        if r.step=="out" then
            if not r.alarm then look(r,p) end
            if not within(r.s,at(r.truck),8) then
                r.quiet=not r.alarm r.step="spray" vh.log("Cash truck: out of the yard, "..(r.quiet and "quiet" or "loud"))
                local near for _,s in ipairs(h.sprays) do if not near or far(p,s)<far(p,near) then near=s end end r.shop=near
            end
        end
        if not r.away and r.step~="out" and far(p,r.s)>120 then away(r) end
        local on=aboard(r.truck)
        local goal=r.step=="spray" and r.shop or r.step=="hide" and Y.hiding or nil
        if r.step~="painting" and (on~=r.onb or goal~=r.shown) then
            r.onb,r.shown=on,goal
            h.pin(r,function() if not on then return vh.marker_add_for(r.truck,"objective") end return goal and vh.marker_add(goal,"objective") end)
        end
        if r.step=="walk" and not on and far(p,at(r.truck))>15 then h.finish(r,"Setup complete: Steal the black truck") end
    end
    function Y.frame(r)
        -- The gates open for the black truck, and on foot once the porter is down
        if r.step~="go" and not r.away then
            local now=vh.ticks() local dt=math.min(0.1,(now-(r.then_ or now))/1000) r.then_=now
            local p=at(me())
            gates(r.s,function(g) return (r.truck and aboard(r.truck) and far(p,g)<30 or r.porter and dead(r.porter) and far(p,g)<9) and 1 or g.opened and 1 or g.ajar and math.abs(g.ajar/g.open) or 0 end,dt)
        end
        -- a shot is over before the next look
        if r.alarm or r.step~="yard" and r.step~="out" or not heard() then return end
        if far(at(me()),r.s)>Y.gun or living(r)==0 then return end
        (r.caught or alarm)(r,"a shot was heard")
    end
    local function respray(r)
        r.step="painting"
        h.fade(600,2400,800)
        h.guard(r,"respray",function()
            h.pin(r) native("ENTITY::FREEZE_ENTITY_POSITION",r.truck,true)
            vh.wait(900) -- it is black now
            if h.now()==r and there(r.truck) then
                native("_UNNAMED::_0x6641A3E95C5A9BCF",r.truck,Y.marked[1]) pcall(native,"VEHICLE::SET_VEHICLE_ALARM",r.truck,false)
            end
            vh.wait(1900)
            if there(r.truck) then native("ENTITY::FREEZE_ENTITY_POSITION",r.truck,false) end
            if h.now()==r then r.step,r.shown="hide",nil r.onb=nil end
        end)
    end
    local function park(r) r.step="walk" h.pin(r) end
    function Y.ask(r)
        if r.step~="spray" and r.step~="hide" or not aboard(r.truck) then return end
        local q,goal=at(r.truck),r.step=="spray" and r.shop or Y.hiding
        if far(q,goal)>(r.step=="spray" and Y.door or Y.hide) or math.abs(q.z-goal.z)>6 then return end
        if stars()>0 then return "Lose the police first" end
        if native("ENTITY::GET_ENTITY_SPEED",r.truck)>0.6 then return r.step=="spray" and "Stop to respray" or "Stop to park" end
        if r.step=="spray" then return "[E] Respray the truck",respray end
        return "[E] Hide the truck",park
    end
    function Y.line(r)
        if r.step=="go" then return "Go to the security yard" end
        if r.step=="yard" then if r.seen and not r.alarm then return r.seen end return r.marked and "Steal the black truck" or "Get into the yard" end
        if r.step=="painting" then return "" elseif r.step=="walk" then return "Leave the truck" end
        if not aboard(r.truck) then return "Get back in the truck" end
        if r.step=="out" then return not r.alarm and r.seen or "Get out of the yard" end
        if stars()>0 then return "Lose the police" end
        return r.step=="spray" and "Go to the Pay n Spray" or "Hide the truck"
    end
    -- THE BAGS: one can be lost on the way, by falling off a bike. Fetch it, or go on without it for less
    local function short(r) local n,p=0,at(me()) for _,b in ipairs(r.bags or {}) do if there(b) and far(at(b),p)>8 then n=n+1 end end return n end -- how many the player has not got
    local function left(r) -- the one that lies there, until the player is far from it
        local p,n=at(me()),short(r) if n==0 then return end
        local b for _,x in ipairs(r.bags) do local d=there(x) and far(at(x),p) or 0 if d>8 and (d<150 or n>=#r.bags) then b=x break end end
        if not b and not r.behind then r.behind=true vh.notify("You left a bag behind. The buyer pays less.") end
        return b
    end
    local WHY={["a guard saw the player"]="a guard saw you",["a guard found a body"]="a guard found a body",["a guard was hurt"]="you hurt a guard",["a shot was heard"]="they heard a shot",["the explosion"]="they heard the explosion"}
    local function told(why) vh.notify(WHY[why] and "You set off the alarm: "..WHY[why]..". The police are coming." or "You set off the alarm. The police are coming.") end
    Y.kit={told=told,left=left,short=short,dead=dead,heard=heard,patrol=Y.patrol,look=look,fight=fight,arm=arm,room=room,clear=clear,calm=calm,enemies=enemies} -- for the lockup
    return Y
end
