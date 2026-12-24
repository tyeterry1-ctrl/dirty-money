-- A setup for the quiet bank job, not needed: a mechanic makes the drill faster. While he works, the road crew it was stolen from comes for it in trucks,
-- with bats and hammers: keep him alive.
-- It happens on the lots of truck_outfits.lua (L) that have no gate
return function(h,Y,L)
    local M={build=250,near=30,reach=2.0,clear=80,work=60000,trucks=2,hp=700} -- metres, ms he needs, trucks at a time (all seats taken), what he can take
    M.waves={0.15,0.5} -- how far he is when they come
    local K,native,me,there,at,far=Y.kit,h.native,h.me,h.there,h.at,h.far
    local GUARD="ambient@scenarios@stand@guard@unarmed@male_a@average@base"
    local TOOLS={"weapon_melee_bat","weapon_melee_crowbar","weapon_melee_sledgehammer","weapon_melee_hammer"}
    local CREW=vh.joaat("DM_YARD_GUARDS") -- the enemies of truck_yard.lua
    local SHOP=vh.joaat("DM_MECHANIC")
    local pins,kneeling={},nil
    local function unmark() for _,q in ipairs(pins) do vh.marker_remove(q.pin) end pins={} end
    function M.tidy() unmark() if kneeling and vh.bone_rotation_clear and there(kneeling) then vh.bone_rotation_clear(kneeling) end kneeling=nil end
    local last
    local function stars() return native("PLAYER::GET_PLAYER_WANTED_LEVEL",me()) or 0 end
    local function onFoot() return native("PED::IS_PED_IN_ANY_VEHICLE",me(),false,false,false)~=true end
    function M.start(free,n) -- n: which lot, for tests
        local p,from=at(me()),{} for i,s in ipairs(L.lots) do if #s.gates==0 and far(p,s)>=150 then from[#from+1]=i end end
        if #from>1 then for k,i in ipairs(from) do if i==last then table.remove(from,k) break end end end
        n=n or from[math.random(math.max(1,#from))]
        local s=n and L.lots[n]
        if not s or far(p,s)<150 then vh.notify("You are at the mechanic already. Come back from further away.") return end
        last=n
        local r={setup="tune",yard=true,mod=M,free=free,step="go",s=s,lot=n,foes={},site={},blacks={},alert={},health={},prey={},out={},cars={},done=0,wave=0}
        h.pin(r,function() return vh.marker_add(s,"objective") end)
        vh.notify("A mechanic can make the drill faster. Bring it to him.")
        return r
    end
    local function ground(r,x,y)
        local q={x=x+0.0,y=y+0.0,z=r.s.z}
        for _=1,40 do local z=h.land(q) if z then return z end native("STREAMING::REQUEST_COLLISION_AT_COORD",q) vh.wait(0) if h.now()~=r then return r.s.z end end
        return r.s.z
    end
    local function build(r)
        r.building=true
        h.guard(r,"mechanic",function()
            local s=r.s local q=s.pals[1]
            K.calm({x=s.x-25.0,y=s.y-25.0,z=s.z-5},{x=s.x+25.0,y=s.y+25.0,z=s.z+12})
            local k=vh.find_model("s_m_x_aa_genmechanic_00") local z=ground(r,q[1],q[2]) if h.now()~=r then return end
            local g=k and vh.spawn_ped(k,{x=q[1]+0.0,y=q[2]+0.0,z=z},q[3])
            if not g then return h.finish(r,"Setup failed: nobody there") end
            if h.now()~=r then return h.drop(g) end
            r.site[#r.site+1]={e=g} r.man=g
            native("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS",g,true) native("ENTITY::SET_ENTITY_MAX_HEALTH",g,M.hp) native("ENTITY::SET_ENTITY_HEALTH",g,M.hp,me(),false,false)
            pcall(native,"PED::ADD_RELATIONSHIP_GROUP",SHOP,h.aligned) native("PED::SET_PED_RELATIONSHIP_GROUP_HASH",g,SHOP)
            h.clip(g,GUARD)
            for _,x in ipairs(s.props) do
                k=vh.find_model(x[1]) local e=k and vh.spawn_object(k,{x=x[2]+0.0,y=x[3]+0.0,z=ground(r,x[2],x[3])})
                if e then if h.now()~=r then return h.drop(e) end r.site[#r.site+1]={e=e,q=x} native("ENTITY::SET_ENTITY_HEADING",e,x[4]) native("ENTITY::FREEZE_ENTITY_POSITION",e,true) end
                if h.now()~=r then return end
            end
            vh.log("Drill upgrade: "..s.name) r.step="meet" h.pin(r,function() return vh.marker_add_for(g,"objective") end)
        end)
    end
    local function settle(r) -- from far away the ground was not there yet: the things stood in the air
        for _,x in ipairs(r.site) do if x.q and there(x.e) then
            local z=h.land({x=x.q[2]+0.0,y=x.q[3]+0.0,z=r.s.z}) if not z then return end
            native("ENTITY::SET_ENTITY_COORDS_NO_OFFSET",x.e,{x=x.q[2]+0.0,y=x.q[3]+0.0,z=z},false,false,false,0.0)
        end end
        r.settled=true
    end
    -- On one knee at the drill. The game's kneeling clips only move the arms of someone spawned, so he ducks and his arms are turned here
    local function bend(g,name,z) if vh.bone_rotation then vh.bone_rotation(g,"SKEL_"..name,0,0,z) end end
    local function kneel(r)
        r.bent=vh.ticks() kneeling=r.man native("TASK::CLEAR_PED_TASKS",r.man,true,false) native("TASK::TASK_DUCK",r.man,-1)
        bend(r.man,"SPINE3",20) bend(r.man,"HEAD",25)
    end
    local function let(r) if r.bent then r.bent=nil if vh.bone_rotation_clear and there(r.man) then vh.bone_rotation_clear(r.man) end end end
    local function hands(r,now) -- a few turns at the drill, a look at it, again
        if not r.bent or now-(r.hands or 0)<30 then return end r.hands=now
        local t=now/1000 local busy=t%5<3.6 and 1 or 0.15
        bend(r.man,"R_UPPERARM",60+8*busy*math.sin(t*7)) bend(r.man,"R_FOREARM",10+14*busy*math.sin(t*7+1.2)) bend(r.man,"L_UPPERARM",60+3*math.sin(t*1.7))
    end
    local function mark(g) local q=vh.marker_add_for(g,"objective") if q then vh.marker_colour(q,"red") pins[#pins+1]={pin=q,ped=g} end end
    local function worker(r,x,y,z,head,i)
        local k=vh.find_model("s_m_x_aa_constructionworker_00") or vh.find_model("s_m_x_aa_sanitationworker_00") local g=k and vh.spawn_ped(k,{x=x,y=y,z=z},head)
        if not g then return end
        if h.now()~=r then return h.drop(g) end
        r.foes[#r.foes+1]=g r.prey[g]=i%3==0 and "man" or "me" -- every third one is after the mechanic
        native("PED::SET_PED_RELATIONSHIP_GROUP_HASH",g,CREW)
        for _,n in ipairs({5,6,7,43,46,107}) do native("PED::SET_PED_COMBAT_ATTRIBUTES",g,n,true) end
        local w=TOOLS[1+(#r.foes-1)%#TOOLS] vh.give_weapon(g,w) native("WEAPON::SET_CURRENT_PED_WEAPON",g,vh.joaat(w),true,0,false,false,0)
        return g
    end
    local function attack(r,g)
        if K.dead(g) then return end
        native("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS",g,false)
        native("TASK::TASK_COMBAT_PED",g,r.prey[g]=="man" and there(r.man) and r.man or me(),0,16,0,0) r.out[g]=true
    end
    local function foot(r) -- no road near: from where the player can't see it
        local p,t=at(me()),{}
        for _,q in ipairs(r.s.posts) do
            local w={x=q[1]+0.0,y=q[2]+0.0,z=r.s.z+1}
            if far(p,w)>12 and far(at(r.man),w)>9 and (h.wall({x=p.x,y=p.y,z=p.z+0.5},w) or native("CAM::IS_SPHERE_VISIBLE",w,1.5)~=true) then t[#t+1]=q end
        end
        local q=#t>0 and t[math.random(#t)] or r.s.posts[#r.s.posts]
        for i=1,6 do
            local x,y=q[1]+(i%2)*0.9,q[2]+math.floor(i/2)*0.8 local g=worker(r,x+0.0,y+0.0,ground(r,x,y),q[3],i)
            vh.wait(300) if h.now()~=r then return end
            if g then attack(r,g) mark(g) end
        end
    end
    local function roads(r) -- the nearest ones the player can't see, 70 to 140 m off
        local p,t=at(me()),{}
        for a=0,330,30 do
            for _,d in ipairs({85,115}) do
                local n=h.node({x=p.x+math.cos(math.rad(a))*d,y=p.y+math.sin(math.rad(a))*d,z=p.z})
                local m=n and far(n,p)
                if m and m>70 and m<140 and math.abs(n.z-p.z)<10 and h.wall({x=p.x,y=p.y,z=p.z+0.6},{x=n.x,y=n.y,z=n.z+1.2}) then
                    local new=true for _,o in ipairs(t) do if far(o,n)<14 then new=false end end
                    if new then n.d=m t[#t+1]=n end
                end
            end
            vh.wait(0) if h.now()~=r then return {} end
        end
        table.sort(t,function(a,b) return a.d<b.d end) return t
    end
    local function truck(r,q)
        local k=vh.find_model("bison3800") or vh.find_model("contender") or vh.find_model("speedo") local car=k and vh.spawn_vehicle(k,{x=q.x,y=q.y,z=q.z+0.6},q.h)
        if not car then return end
        if h.now()~=r then return h.drop(car,true) end
        r.site[#r.site+1]={e=car,drives=true}
        local c={car=car,crew={},born=vh.ticks()}
        for i=1,math.min(6,(native("VEHICLE::GET_VEHICLE_MAX_NUMBER_OF_PASSENGERS",car) or 3)+1) do
            local g=worker(r,q.x+2.5,q.y+i,q.z+0.5,q.h,i) if h.now()~=r then return end
            if g then c.crew[#c.crew+1]=g native("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS",g,true) native("PED::SET_PED_INTO_VEHICLE",g,car,#c.crew-2) mark(g) end
            vh.wait(60) if h.now()~=r then return end
        end
        if #c.crew==0 then return end
        native("VEHICLE::SET_VEHICLE_ENGINE_ON",car,true,true,false) native("PED::SET_DRIVER_ABILITY",c.crew[1],1.0)
        r.cars[#r.cars+1]=c vh.log(("Drill upgrade: a truck with %d, %d m away"):format(#c.crew,math.floor(q.d)))
        return true
    end
    local function send(r)
        r.wave=r.wave+1 r.sending=true local first=r.wave==1
        h.guard(r,"crew",function()
            K.enemies() native("PED::SET_RELATIONSHIP_BETWEEN_GROUPS",5,CREW,SHOP)
            local t,came=roads(r),0 if h.now()~=r then return end
            for i=1,math.min(M.trucks,#t) do if truck(r,t[i]) then came=came+1 end if h.now()~=r then return end end
            if came==0 then foot(r) if h.now()~=r then return end end
            r.sending=false
            vh.log(("Drill upgrade: the crew is here, %d trucks"):format(came)) if first then vh.notify("The road crew wants its drill back.") end
        end)
    end
    local function ride(r,c) -- twice a second: to the lot, then everybody out
        local now=vh.ticks() if c.out or now<(c.next or 0) then return end c.next=now+500
        local driver,car,to=c.crew[1],c.car,at(r.man)
        local d=there(car) and far(at(car),to) or 0
        c.still=there(car) and native("ENTITY::GET_ENTITY_SPEED",car)<1.5 and now-c.born>4000 and (c.still or now) or nil
        if K.dead(driver) or K.dead(car) or d<24 or c.still and now-c.still>4000 or now-c.born>45000 then
            c.out=true
            for _,g in ipairs(c.crew) do if not K.dead(g) then native("TASK::TASK_LEAVE_ANY_VEHICLE",g,0,0) end end
            h.guard(r,"crew on foot",function()
                vh.wait(1400) for _,g in ipairs(c.crew) do if h.now()~=r then return end attack(r,g) vh.wait(math.random(60,200)) end
            end)
            return
        end
        local near=d<60
        if c.near~=near or now-(c.told or 0)>2500 then
            c.near,c.told=near,now native("TASK::TASK_VEHICLE_DRIVE_TO_COORD",driver,car,to,near and 10.0 or 18.0,0,native("ENTITY::GET_ENTITY_MODEL",car) or 0,786468,8.0,-1.0)
        end
    end
    local function living(r) -- one that ran far away does not count, and once the drill is done only those on the lot do
        local n,one=0
        for _,g in ipairs(r.foes) do if there(g) and not K.dead(g) and not (r.out[g] and far(at(g),r.s)>(r.done>=1 and 45 or 150)) then n=n+1 one=one or g end end
        return n,one
    end
    function M.look(r,p) -- four times a second
        if native("ENTITY::IS_ENTITY_DEAD",me())==true then return h.finish(r,"Setup failed: you died") end
        if r.step=="go" then if not r.building and far(p,r.s)<M.build then build(r) end return end
        if r.step=="clear" then if far(p,r.s)>M.clear and stars()==0 then h.finish(r,"Setup complete: Upgrade the drill") end return end
        if not there(r.man) or K.dead(r.man) then let(r) return h.finish(r,"Setup failed: the mechanic died") end
        if r.step=="meet" and r.building and not r.settled and far(p,r.s)<60 then settle(r) end
        for i=#pins,1,-1 do if K.dead(pins[i].ped) then vh.marker_remove(pins[i].pin) table.remove(pins,i) end end
        if r.step~="work" then return end
        for _,c in ipairs(r.cars) do ride(r,c) end
        if vh.ticks()-(r.again or 0)>8000 then r.again=vh.ticks() -- those that wandered off are sent back
            for _,g in ipairs(r.foes) do if r.out[g] and there(g) and not K.dead(g) and far(at(g),r.s)>25 then attack(r,g) end end
        end
        local now,hp=vh.ticks(),native("ENTITY::GET_ENTITY_HEALTH",r.man) or 0
        if r.hp and hp<r.hp then r.hurt=now let(r) end r.hp=hp -- hit: he gets up, and goes on when they leave him alone
        if r.done<1 and not r.bent and now-(r.hurt or -9999)>3000 and native("PED::IS_PED_RAGDOLL",r.man)~=true and native("PED::GET_PED_IS_BEING_GRAPPLED",r.man)~=true then kneel(r) end
        local n=living(r)
        local w=M.waves[r.wave+1] if w and r.done>=w and not r.sending then send(r) end
        if r.done>=1 then
            if r.bent then let(r) h.guard(r,"up again",function() native("TASK::CLEAR_PED_TASKS",r.man,true,false) vh.wait(700) if h.now()==r then h.clip(r.man,GUARD) end end) end
            if n==0 and not r.sending then r.step="ready" unmark() end
        end
    end
    function M.frame(r)
        if r.step~="work" then return end
        local now=vh.ticks() local gap=math.min(now-(r.was or now),500) r.was=now
        if far(at(me()),r.s)<M.near and r.bent then r.done=math.min(1,r.done+gap/M.work) end -- he stops when he is left alone or attacked
        if there(r.man) then hands(r,now) end
    end
    function M.ask(r)
        if r.step~="meet" and r.step~="ready" or not onFoot() or not there(r.man) or far(at(me()),at(r.man))>M.reach then return end
        if r.step=="meet" then
            if stars()>0 then return "Lose the police first" end
            return "[E] Hand over the drill",function()
                r.step="giving" h.guard(r,"hand over",function()
                    h.grab(at(r.man),function() local q=r.s.pals[1] local k=vh.find_model("prop_am_ld_bank_drill_01a") -- on the ground in front of him
                        local x,y=q[1]-math.sin(q[3])*0.75,q[2]+math.cos(q[3])*0.75 local e=k and vh.spawn_object(k,{x=x,y=y,z=ground(r,x,y)+0.02})
                        if e then r.site[#r.site+1]={e=e} r.drill=e native("ENTITY::FREEZE_ENTITY_POSITION",e,true) native("ENTITY::SET_ENTITY_COLLISION",e,false,false,false)
                            native("OBJECT::_0xCC3E4B57B7CE42AB",e,1.9) native("ENTITY::SET_ENTITY_HEADING",e,q[3]) end end) -- as big as in the vault
                    if h.now()==r then r.step="work" end
                end)
            end
        end
        return "[E] Take the drill",function()
            r.step="taking" h.guard(r,"take it back",function()
                h.grab(at(r.drill and there(r.drill) and r.drill or r.man),function() if r.drill then h.delete(r.drill) r.drill=nil end end)
                if h.now()==r then r.step="clear" h.pin(r) vh.log("Drill upgrade: done") end
            end)
        end
    end
    function M.hint(r) if r.step=="work" and r.done<1 then return far(at(me()),r.s)>=M.near and "He stopped working. Go back." or r.hurt and not r.bent and "They are on the mechanic" or ("Working on the drill: %d%%"):format(math.floor(r.done*100)) end end
    function M.line(r)
        if r.step=="go" then return "Go to the mechanic" end
        if r.step=="meet" then return "Give the mechanic the drill" end
        if r.step=="work" then return living(r)>0 and "Protect the mechanic" or r.done<1 and "Stay with the mechanic" or "" end
        if r.step=="ready" then return "Take the drill" end
        if r.step=="clear" then return far(at(me()),r.s)>M.clear and "Lose the police" or "Leave the area" end
        return ""
    end
    return M
end
