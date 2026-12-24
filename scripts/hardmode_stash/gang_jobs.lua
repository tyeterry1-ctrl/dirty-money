-- Jobs only one gang has, written as steps that follow each other. gangs.lua does the fighting, driving and paying.
--   visit: go to n places and press E.  timed: against the clock.  trap: rivals wait at one of them ("last": the last one)
--   fight: waves at a place, or here.  guards: the first wave is there already.  allies, hard, boss as in gangs.lua
--   van:   drive a van to a drop-off.  chases: how often rivals come after it.  stars: the police do too
--          fragile: every crash costs pay, and there is a clock.  have: the player is in it already (after a hunt)
--   cops:  lose that many stars
--   hold:  a place to hold for secs while more and more of them come
--   hunt:  a rival's van that is driving through the city: stop it, beat the crew (and more, who come to help), get in
--   escort: the gang's own van drives home, rivals attack it (attacks) and the player keeps them off
--   boat:  an airboat to n loads floating in the water and back. other: the step instead, if there is no boat or water
-- hud shows on screen. In text, %s is the place; a visit to more than one place starts with "1 of 3".
return function(h)
    local J={}
    local native,note=vh.native,h.note
    local list={
        -- Guardia
        hold={title="Hold the block",sub="Two fights, across town in time",pay=14000,gain=14,hit=8,steps={
            {"fight",text="hold the block at %s",hud="Get to the block",press="[E] Hold the block",allies=2,waves={5}},
            {"fight",timed=true,text="they're at %s too. Hurry!",hud="Get to the other block",press="[E] Hold the block",allies=2,waves={6,6}}}},
        convoy={title="The cartel convoy",sub="One van, two chases, one last fight",pay=24000,gain=18,hit=8,pals=6,steps={
            {"van",text="get the cartel's van at %s",chases=2},
            {"fight",here=true,note="They followed the van. Protect the load!",waves={7}}}},
        -- La Polilla Negra
        packages={title="Hidden packages",sub="Find 4 in time, lose the police",pay=13000,gain=14,hit=5,steps={
            {"visit",n=4,timed=true,text="find the package near %s",hud="Package",press="[E] Pick up the package"},
            {"cops",stars=2,note="Someone reported you. Lose the police!"},
            {"visit",n=1,text="bring the packages to %s",hud="Bring them the packages",press="[E] Hand over the packages"}}},
        moth={title="Black Moth contract",sub="A big target, then 3 stars",pay=25000,gain=18,hit=14,steps={
            {"fight",text="the target is at %s",hud="Find the target",press="[E] Go after the target",guards=true,hard=3,boss=true,waves={6,8}},
            {"cops",stars=3,note="The police are coming. Disappear!"}}},
        -- M7
        smash={title="Smash two hangouts",sub="Hit both before word gets out",pay=14000,gain=14,hit=10,steps={
            {"fight",text="smash up their hangout at %s",hud="Get to the hangout",press="[E] Smash it up",guards=true,waves={5}},
            {"fight",timed=true,text="now the one at %s, before they're warned",hud="Get to the next hangout",press="[E] Smash it up",guards=true,waves={7}}}},
        wipeout={title="Wipeout",sub="Three rival spots, one after another",pay=26000,gain=18,hit=16,steps={
            {"fight",text="wipe them out at %s",hud="First spot",press="[E] Wipe them out",guards=true,waves={5}},
            {"fight",timed=true,text="next spot: %s",hud="Second spot",press="[E] Wipe them out",guards=true,waves={6}},
            {"fight",timed=true,text="last one, and their boss: %s",hud="Last spot",press="[E] Finish it",guards=true,hard=2,boss=true,waves={5,6}}}},
        -- San4San
        sneakers={title="Sneaker drops",sub="5 quick drops, one is watched",pay=13000,gain=14,hit=5,steps={
            {"visit",n=1,text="pick up the sneaker boxes at %s",hud="Get the sneaker boxes",press="[E] Take the boxes"},
            {"visit",n=5,far=1100,timed=true,trap=true,text="drop a box at %s",hud="Box",press="[E] Drop off the box"}}},
        tapes={title="The stolen tapes",sub="Get the label's music back",pay=23000,gain=18,hit=12,steps={
            {"fight",text="our master tapes are at %s",hud="Find the stolen tapes",press="[E] Take the tapes back",guards=true,hard=1,waves={5,7}},
            {"visit",n=1,timed=true,trap="last",text="you've got the tapes. Take them to the studio at %s",hud="Get to the studio",press="[E] Hand over the tapes"}}},
        -- Kingfishers
        hotcargo={title="Hot cargo",sub="By airboat, 4 loads in the water",pay=14000,gain=14,hit=5,steps={
            {"boat",n=4,text="the airboat is waiting near %s",other={"visit",n=4,timed=true,text="find the load hidden near %s",hud="Load",press="[E] Take the load"}}}},
        bighaul={title="The big haul",sub="Stop their moving van and take it",pay=24000,gain=18,hit=12,steps={
            {"hunt",text="their van was seen near %s. Bring a car",more=4},
            {"van",have=true}}},
        -- Kolt & Associates
        doctor={title="Doctor's orders",sub="Fragile pills: crashes cut your pay",pay=14000,gain=14,hit=6,steps={
            {"visit",n=2,trap="last",text="collect the pills at %s",hud="Clinic",press="[E] Collect the pills"},
            {"van",text="load them into the van at %s",fragile=true}}},
        overseas={title="Overseas shipment",sub="Hold it for 3 minutes, no driving",pay=25000,gain=18,hit=10,steps={
            {"hold",text="the shipment is at %s",hud="Get to the shipment",press="[E] Guard the shipment",note="Someone talked. Hold on until the truck comes!",allies=3,secs=180}}},
        -- Final Chapter
        protection={title="Protection round",sub="4 shops, one won't pay",pay=13000,gain=14,hit=5,steps={
            {"visit",n=4,trap=true,text="collect the payment at %s",hud="Shop",press="[E] Collect the payment"}}},
        clubrun={title="Club run",sub="Rob them, then guard the club's van",pay=25000,gain=18,hit=14,steps={
            {"fight",text="ride with us to %s",hud="Meet the club",press="[E] Hit their stash",allies=3,waves={7}},
            {"escort",attacks=3}}}}
    J.list=list
    local function now() return vh.ticks() end
    local function step(r) return r.swap or list[r.kind].steps[r.step] end
    local function me() return native("PLAYER::PLAYER_PED_ID") end
    local function where() local p=native("ENTITY::GET_ENTITY_COORDS",me(),false) return {x=p.x,y=p.y,z=p.z} end
    local function stars() return native("PLAYER::GET_PLAYER_WANTED_LEVEL",me()) or 0 end
    local function raise(n) if stars()<n then native("PLAYER::VI_RAISE_PLAYER_WANTED_LEVEL",me(),n) end end
    local function count(s,r) return (s.n or 1)>1 and ("%d of %d"):format(r.i,s.n) or nil end
    -- Sends the player to a new place, with a clock when the step has one
    local function place(r,s)
        local from=r.to or where()
        local to=h.pickPlace(from,300,s.far or (r.step==1 and 2500 or 1600),r.from)
        r.from=to
        r.till=s.timed and (r.step>1 or r.i>1) and now()+100000+math.floor(h.flat(from,{x=to[3],y=to[4]})*85) or nil
        local text=s.text:format(to[2])
        if r.step==1 and r.i<=1 then text=h.gname(r.gang).." job: "..text
        else text=text:sub(1,1):upper()..text:sub(2) end
        local n=count(s,r)
        h.aim(to[3],to[4],0,n and text.."  ("..n..")" or text)
    end
    local function wave(r)
        local s=step(r)
        local n=r.wave+1
        local more=n<#s.waves
        r.next=nil
        local ok=h.start({gang=r.foe,kind="spec",cars=true,count=s.waves[n],guards=n==1 and r.pre and r.pre.foes or nil,at=r.at,away=s.away or 26,ally=r.gang,
            allies=n==1 and math.max(0,(s.allies or 0)-(r.pre and #r.pre.allies or 0)) or 0,friends=n==1 and r.pre and r.pre.allies or r.friends,
            more=more,run=r,boss=s.boss and not more,hard=s.hard and s.hard*n,done=function(won,friends)
                if h.run()~=r then return end
                r.friends=more and friends or nil
                if won==nil then h.stopRun() return note("Nobody turned up. The job is off.") end
                if not won then return h.failJob(r,"You left the fight.") end
                r.fought=true
                if more then
                    r.next=now()+6000
                    return note(s.boss and "The guards are down. Here comes the boss, in yellow!" or ("Wave %d of %d beaten. More are coming."):format(n,#s.waves))
                end
                J.advance(r)
            end})
        if ok then r.wave=n r.friends=nil if n==1 then r.pre=nil end else r.next=now()+3000 end
    end
    local function openFight(r)
        if not h.freeNow() then
            if step(r).here then r.next=now()+3000 r.open=true r.wave=0 return end
            return note("Finish what you're doing in the story first.")
        end
        h.unpin(r)
        r.at,r.wave,r.open,r.till=where(),0,true,nil
        note(step(r).note or "Here they come!")
        wave(r)
    end
    local function begin(r)
        local s=step(r)
        r.i,r.open,r.next,r.wave,r.till,r.taken,r.friends=1,nil,nil,nil,nil,nil,nil
        r.trap=s.trap and (s.trap=="last" and s.n or math.random(1,s.n)) or nil
        if s[1]=="cops" then
            if not h.police() then return J.advance(r) end
            h.unpin(r)
            r.cops,r.seen,r.again,r.quiet=now(),nil,nil,nil
            raise(s.stars)
            note(s.note)
        elseif s[1]=="fight" and s.here then
            r.at=where()
            openFight(r)
        elseif s.here then
            local at=r.at or where()
            h.aim(at.x,at.y,at.z,s.text:sub(1,1):upper()..s.text:sub(2)..".")
        elseif s.have then r.taken,r.runs,r.to=true,1,where() h.nextStop(r) -- a good drive from here, not from where it began
        elseif s[1]=="escort" then r.state,r.again,r.hits="call",now()+3000,0 h.unpin(r) note("The load is yours. The club's van is coming, so get a car.")
        elseif s[1]=="boat" then J.boat(r,s)
        else r.state=nil place(r,s) end
    end
    function J.advance(r)
        r.step,r.swap=r.step+1,nil
        if step(r) then return begin(r) end
        local j=list[r.kind]
        h.stopRun()
        h.payJob(r,j.gain,j.hit,r.fought,j.pals)
    end
    function J.start(kind,gang,foe)
        local r={kind=kind,spec=true,gang=gang,foe=foe,step=1,stage=1}
        h.setRun(r)
        begin(r)
    end
    -- Visits
    local function visited(r)
        local s=step(r)
        if r.trap==r.i and not h.fighting() and h.freeNow() then
            local at=where()
            r.trap=nil
            if h.start({gang=r.foe,kind="trap",cars=true,count=5,at=at,away=22,run=r,done=function(won)
                if h.run()~=r then return end
                if won==false then return h.failJob(r,"They chased you off.") end
                r.fought=r.fought or won
                if r.till then r.till=now()+120000 end
                note("That's all of them. Finish up here.")
            end}) then return note("It's a trap! "..h.gname(r.foe).." are here.") end
        end
        if r.i>=(s.n or 1) then return J.advance(r) end
        r.i=r.i+1
        place(r,s)
    end
    -- Vans
    local function take(r)
        h.fadeTo(function()
            if h.run()~=r or r.taken then return end
            local s=step(r)
            r.taken,r.began,r.chased,r.called,r.out,r.runs=true,nil,nil,nil,nil,1
            r.near=(s.chases or 0)>1 and 1800 or nil
            h.takeVan(r)
            if h.run()==r and s.fragile and r.stop then
                r.till=now()+90000+math.floor(h.flat(where(),r.to)*130)
                note("These pills break easily. Every crash costs you money, so drive carefully.")
            end
        end)
    end
    local function unload(r)
        h.fadeTo(function()
            if h.run()~=r or not r.taken then return end
            for _=1,6 do
                if not r.van or not h.inVan(me(),r.van) then break end
                native("PED::_WARP_PED_OUT_OF_VEHICLE",me())
                vh.wait(250)
            end
            if h.run()~=r then return end
            if r.good and r.good<1 then r.loot=math.floor(h.base(r.kind)*r.good) end
            if r.full then vh.log(("Fragile load: van body %s of %s, %d%% left"):format(tostring(r.body),tostring(r.full),math.floor((r.good or 1)*100))) end
            if r.van then pcall(h.remove,r.van,h.inVan(me(),r.van) and "ENTITY::SET_VEHICLE_AS_NO_LONGER_NEEDED" or nil) end
            r.van,r.taken=nil,nil
            J.advance(r)
        end)
    end
    local function vanTick(r,s,pos)
        if not r.taken or h.fading() or not r.stop then return end
        local van=r.van
        if van then
            if not h.alive(van) then return h.failJob(r,"The van is wrecked.") end
            if h.flat(native("ENTITY::GET_ENTITY_COORDS",van,false),pos)>400 then return h.failJob(r,"You left the van behind.") end
            local out=not h.inVan(me(),van)
            if out~=(r.out or false) then
                r.out=out
                h.unpin(r)
                if out then r.pin=vh.marker_add_for(van,"objective") note("Get back in the van.") else h.aim(table.unpack(r.stop)) end
            end
            if out then return end
        end
        r.began=r.began or {x=pos.x,y=pos.y}
        if s.fragile and van then
            local body=native("VEHICLE::GET_VEHICLE_BODY_HEALTH",van)
            if type(body)=="number" and body>0 then
                r.full,r.body=r.full or body,body
                local good=math.max(0.4,math.min(1,1-(r.full-body)/r.full*2)) -- never less than 40%
                if good<=(r.good or 1)-0.1 then note(("Careful! %d%% of the pills are left."):format(math.floor(good*100+0.5))) r.good=good end
            end
        end
        if s.stars and not r.called and h.police() and h.flat(r.began,pos)>250 then
            r.called=true
            raise(s.stars)
            note("The police know about the load. Lose them!")
        end
        if not s.chases or not van then return end
        if r.chased and not h.fighting() and r.runs<s.chases then r.runs,r.chased,r.began=r.runs+1,nil,{x=pos.x,y=pos.y} end
        h.vanChase(r,pos)
    end
    -- Vans that drive themselves: the rival's one to hunt, the club's one to guard
    local function crewVan(r,gang,friend)
        r.making=true
        vh.after(0,function()
            local crew,van={},nil
            local ok,why=pcall(function()
                local spot=h.roadSpot(me(),function() vh.wait(15) end,true)
                if h.run()~=r or not spot then return end
                local key
                for _,n in ipairs({"speedo","burrito","rumpo","boxville","youga2"}) do key=key or vh.find_model(n) end
                van=key and vh.spawn_vehicle(key,{x=spot.x,y=spot.y,z=spot.z+0.5},spot.heading)
                if not van then return end
                native("ENTITY::SET_ENTITY_AS_MISSION_ENTITY",van,true,true)
                native("VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY",van,false,0,false)
                h.relations(me())
                for i=1,2 do
                    local x=h.spawn(gang,i==2,{x=spot.x+2.5,y=spot.y+i,z=spot.z+0.5},friend,me(),friend and 0 or 1,true,not friend)
                    if x then
                        h.unpin(x)
                        crew[#crew+1]=x
                        native("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS",x.ped,true)
                        native("PED::SET_PED_INTO_VEHICLE",x.ped,van,#crew-2)
                        if friend then native("ENTITY::SET_ENTITY_MAX_HEALTH",x.ped,700) native("ENTITY::SET_ENTITY_HEALTH",x.ped,700,me(),false,false) end
                    end
                    vh.wait(100)
                end
                if friend then native("VEHICLE::SET_VEHICLE_TYRES_CAN_BURST",van,false) end
                native("VEHICLE::SET_VEHICLE_ENGINE_ON",van,true,true,false)
            end)
            r.making=nil
            if not ok then vh.log("Van on the road: "..tostring(why)) end
            if ok and h.run()==r and van and crew[1] then
                r.van,r.crew,r.mark,r.off=van,crew,nil,nil
                r.pre={foes=crew,allies={}} -- so they go when the job does
                vh.log("Van on the road: there, crew "..#crew)
                h.unpin(r) -- its own marker: J.pins
                return
            end
            for _,x in ipairs(crew) do pcall(h.remove,x.ped) end
            if van then pcall(h.remove,van) end
            r.misses,r.again=(r.misses or 0)+1,now()+2500
        end)
    end
    local function at(e) return native("ENTITY::GET_ENTITY_COORDS",e,false) end
    local function driver(r) local x=r.crew and r.crew[1] return x and h.alive(x.ped) and h.inVan(x.ped,r.van) and x.ped or nil end
    local function drive(r,speed,style)
        local who=driver(r)
        if who then native("TASK::TASK_VEHICLE_DRIVE_TO_COORD",who,r.van,r.goal,speed,0,native("ENTITY::GET_ENTITY_MODEL",r.van) or 0,style or 786476,12.0,-1.0) end
    end
    local function goal(r,from,near,far) local p=h.pickPlace(from,near,far,r.from) r.from,r.goal,r.goalName=p,{x=p[3],y=p[4],z=5.0},p[2] end
    -- A car on this piece of road? Three lines along it at the height of a door. Not GET_CLOSEST_VEHICLE: that one crashes
    -- inside the game now and then (34 times in 2 minutes, 2026-12-22)
    local ray
    local function blocked(s,face)
        if not ray then
            local b=vh.buffer(160) local base=(function(p) return p and (b.set_entity and ((p+31)&~15)-8 or p) end)(tonumber(tostring(b):match("(%x+)%s*$"),16))+8
            ray={b=b,at=(base+15)&~15} ray.off=ray.at-base
        end
        local ax,ay=-math.sin(face),math.cos(face)
        for _,side in ipairs({0,-0.8,0.8}) do
            local x,y=s.x+ay*side,s.y-ax*side
            local id=native("SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE",{x=x-ax*6,y=y-ay*6,z=s.z+0.7},{x=x+ax*6,y=y+ay*6,z=s.z+0.7},2,me(),7)
            for i=0,152,4 do ray.b:set_u32(i,0) end
            native("SHAPETEST::GET_SHAPE_TEST_RESULT",id,ray.at,ray.at+16,ray.at+32,ray.at+48,false)
            if ray.b:u32(ray.off)~=0 then return true end
        end
        return false
    end
    -- The nearest free piece of road further on towards where the van is going
    local function ahead(r,here,wide)
        local my=where()
        local dx,dy=r.goal.x-here.x,r.goal.y-here.y
        local d=math.max(1,math.sqrt(dx*dx+dy*dy))
        dx,dy=dx/d,dy/d
        for _,turn in ipairs({0,0.5,-0.5,1,-1}) do
            for _,far in ipairs(wide and {40,60,90,130,180} or {60,90,130}) do
                local a=math.atan(dy,dx)+turn
                local s,face=h.nodeNear({x=here.x+math.cos(a)*far,y=here.y+math.sin(a)*far,z=here.z})
                if s and h.flat(s,here)>(wide and 20 or 35) and h.flat(s,r.goal)<d-15 and h.flat(s,my)<250 then
                    local ok,car=pcall(blocked,s,face)
                    if not (ok and car) then
                        if -math.sin(face)*dx+math.cos(face)*dy<0 then face=face+math.pi end
                        return s,face
                    end
                end
            end
        end
    end
    -- In a jam: less than 12 m in 4 seconds, or creeping along (less than 35 m in 10). First it backs up and drives round it,
    -- then it is put on the road past it. put: it may be moved. Only a stretch of good driving ends the jam (n back to 0).
    local ROUND=788012 -- also the wrong way, in reverse and round parked cars
    local function moving(r,here,pace,put)
        local t=now()
        local m=r.mark
        if not m then r.mark={x=here.x,y=here.y,at=t,n=0,from={x=here.x,y=here.y,at=t}} return end
        if m.back then
            if t<m.back then return end
            vh.log(("Van on the road: backed up %.0f m, going round"):format(h.flat(m,here)))
            m.back,m.x,m.y,m.at=nil,here.x,here.y,t
            m.from={x=here.x,y=here.y,at=t}
            return drive(r,pace,ROUND)
        end
        local creeping
        local span=m.n>0 and 5000 or 10000 -- once it is in a jam it is looked at sooner
        if t-m.from.at>=span then
            creeping=h.flat(m.from,here)<span*0.0035
            m.from={x=here.x,y=here.y,at=t}
            if not creeping and m.n>0 then
                m.n=0
                vh.log("Van on the road: out of the jam")
                drive(r,pace)
            end
        end
        creeping=creeping and put -- slowed down by the player is not a jam
        if h.flat(m,here)>12 then m.x,m.y,m.at=here.x,here.y,t if not creeping then return end end
        if not creeping and t-m.at<4000 then return end
        m.n,m.at=m.n+1,t
        if m.n>=2 and put then
            local s,face=ahead(r,here,m.n>2)
            if s then
                native("ENTITY::SET_ENTITY_COORDS",r.van,{x=s.x,y=s.y,z=s.z+0.4},false,false,false,false,0.0)
                native("ENTITY::SET_ENTITY_HEADING",r.van,face)
                native("VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY",r.van,false,0,false)
                -- not out of it until it drives well: standing still again moves it on right away
                r.mark={x=s.x,y=s.y,at=t,n=1,from={x=s.x,y=s.y,at=t}}
                vh.log(("Van on the road: in a jam, moved %.0f m on"):format(h.flat(s,here)))
                return drive(r,pace)
            end
        end
        vh.log("Van on the road: "..(creeping and "creeping" or "in a jam")..", try "..m.n)
        local who=driver(r)
        if who and pcall(native,"TASK::TASK_VEHICLE_TEMP_ACTION",who,r.van,3,1500) then m.x,m.y,m.back=here.x,here.y,t+1600 -- 3: back up
        else drive(r,pace,ROUND) end
    end
    -- Every frame: few cars on the road while a van drives itself, so it doesn't end up in a jam
    function J.frame(r)
        local s=step(r)
        if r.calm==false or not s or s[1]~="hunt" and s[1]~="escort" then return end
        local ok,why=pcall(function()
            local few=r.mark and r.mark.n>0 and 0.0 or 0.2 -- none are added while it is stuck
            native("VEHICLE::SET_VEHICLE_DENSITY_MULTIPLIER_THIS_FRAME",few)
            native("VEHICLE::SET_RANDOM_VEHICLE_DENSITY_MULTIPLIER_THIS_FRAME",few)
        end)
        if not ok then r.calm=false vh.log("Less traffic: "..tostring(why)) end
    end
    -- The van's marker stays on the minimap however far off it is
    function J.pins(mark)
        local r=h.run()
        local s=r and r.spec and r.van and r.crew and step(r)
        if not s or s[1]~="hunt" and s[1]~="escort" or not h.alive(r.van) then return end
        local colour=s[1]=="escort" and "green" or "red"
        local p=at(r.van)
        -- Moved along by hand: one tied to the van didn't show up in the game. No marker_scale: with it both markers became "Stunt Flight"
        if r.pin and r.own==r.pin then vh.marker_move(r.pin,p)
        else
            h.unpin(r)
            r.pin=vh.marker_add(p,"objective")
            local first=not r.own
            r.own=r.pin
            if r.pin then pcall(vh.marker_sprite,r.pin,"blip_car") vh.marker_colour(r.pin,colour) end
            if first then
                local ok,i=pcall(vh.marker_info,r.pin)
                vh.log("Van marker: "..tostring(r.pin)..(ok and type(i)=="table" and (", sprite %x, style %x, scale %s"):format(i.sprite or 0,i.style or 0,tostring(i.scale)) or ""))
            end
        end
        mark(r,r.van,colour)
    end
    local function gap(r)
        local p=r.van and h.alive(r.van) and at(r.van)
        if not p then return "" end
        local me,side=where(),""
        local look=native("CAM::GET_GAMEPLAY_CAM_ROT",2)
        if look then
            local a=(math.atan(p.y-me.y,p.x-me.x)-look.z-1.5708+math.pi)%(2*math.pi)-math.pi
            side=math.abs(a)<0.5 and " ahead" or math.abs(a)>2.5 and " behind you" or a>0 and " left" or " right"
        end
        return ("   %d m"):format(math.floor(h.flat(p,me)/10+0.5)*10)..side
    end
    -- An order given the moment the driver appears can get lost, so it is given again until the van moves
    local function depart(r,pace)
        if not r.off then r.off={at=now(),n=0} end
        if r.off.n<3 and now()-r.off.at>=1500*(r.off.n+1) then
            r.off.n=r.off.n+1
            if (native("ENTITY::GET_ENTITY_SPEED",r.van) or 0)<2 then r.mark=nil drive(r,pace) end
        end
    end
    local function huntTick(r,s,pos)
        if not r.van then
            if r.making or now()<(r.again or 0) or h.flat(r.to,pos)>150 or not h.freeNow() then return end
            if (r.misses or 0)>=8 then h.stopRun() return note("The van never showed up. The job is off.") end
            return crewVan(r,r.foe,false)
        end
        if not h.alive(r.van) then return h.failJob(r,"The van and its load are wrecked.") end
        local here=at(r.van)
        local d=h.flat(here,pos)
        if not r.state then
            r.state="run"
            goal(r,here,1500,5000) drive(r,17.0)
            return note("There's their van, the red marker on your map! Ram it or shoot the driver.")
        end
        if r.state=="run" then
            if d>500 then return h.failJob(r,"Their van got away.") end
            if d>280 and not r.warned then r.warned=true note("You're losing the van!") elseif d<200 then r.warned=nil end
            local speed=native("ENTITY::GET_ENTITY_SPEED",r.van) or 0
            if h.flat(r.goal,here)<60 then goal(r,here,1500,5000) drive(r,17.0) end
            depart(r,17.0)
            r.held=(not driver(r) or d<25) and speed<2 and (r.held or now()) or nil
            if r.held and now()-r.held>=(driver(r) and 3000 or 1000) then
                r.state,r.next="crew",now()+1500
                for _,x in ipairs(r.crew) do
                    if h.alive(x.ped) and h.inVan(x.ped,r.van) then native("TASK::TASK_LEAVE_ANY_VEHICLE",x.ped,0,0) end
                end
                return note("It's stopped! Deal with the crew. More are on their way.")
            end
            if not r.held then moving(r,here,17.0,d>40) end
        elseif r.state=="crew" then
            if now()<r.next or h.fighting() then return end
            local left={}
            for _,x in ipairs(r.crew) do if h.alive(x.ped) then left[#left+1]=x end end
            local function free()
                r.state="free"
                native("VEHICLE::SET_VEHICLE_FIXED",r.van)
                native("VEHICLE::SET_VEHICLE_ENGINE_HEALTH",r.van,1000.0)
                native("VEHICLE::SET_VEHICLE_UNDRIVEABLE",r.van,false)
                note("The van is yours. Get in!")
            end
            if h.start({gang=r.foe,kind="spec",cars=true,count=#left+s.more,guards=left,at=pos,away=26,run=r,done=function(won)
                if h.run()~=r then return end
                if won==false then return h.failJob(r,"You left the fight.") end
                r.fought=r.fought or won
                if h.alive(r.van) then free() end
            end}) then r.state,r.pre="fight",nil else r.next=now()+2000 end
        elseif r.state=="free" then
            if h.inVan(me(),r.van) then h.unpin(r) return J.advance(r) end
            if d>400 then return h.failJob(r,"You left the van behind.") end
        end
    end
    local function escortTick(r,s,pos)
        if not r.van then
            if r.making or now()<(r.again or 0) or not h.freeNow() then return end
            if (r.misses or 0)>=8 then h.stopRun() return note("The club's van never came. The job is off.") end
            return crewVan(r,r.gang,true)
        end
        if not h.alive(r.van) then return h.failJob(r,"The club's van is wrecked.") end
        if not h.alive(r.crew[1].ped) then return h.failJob(r,"The driver is dead.") end
        local here=at(r.van)
        local d=h.flat(here,pos)
        if d>(r.state=="call" and 500 or 380) then return h.failJob(r,"You left the club's van on its own.") end
        if r.state=="call" then
            if not r.told then r.told=true note("The van is on the map in green. Drive up to it.") end
            if d>45 or not h.driving(me()) then return end
            r.state,r.prey,r.nextHit="go",r.crew[1].ped,now()+20000
            goal(r,here,1500,3000) drive(r,15.0)
            return note("Stay with the van to "..r.goalName..", and keep them off it!")
        end
        if d>200 and not r.warned then r.warned=true note("Get back to the van!") elseif d<120 then r.warned=nil end
        if not driver(r) then native("PED::SET_PED_INTO_VEHICLE",r.crew[1].ped,r.van,-1) return drive(r,15.0) end
        local left=h.flat(r.goal,here)
        if left<50 then
            if h.fighting() then return end
            local van,crew=r.van,r.crew
            r.van,r.crew,r.pre,r.prey=nil,nil,nil,nil
            h.unpin(r)
            for _,x in ipairs(crew) do pcall(h.remove,x.ped,"ENTITY::SET_PED_AS_NO_LONGER_NEEDED") end
            pcall(h.remove,van,"ENTITY::SET_VEHICLE_AS_NO_LONGER_NEEDED")
            return J.advance(r)
        end
        depart(r,15.0)
        moving(r,here,15.0,true)
        if r.hits<s.attacks and not h.fighting() and now()>=r.nextHit and left>300 and h.freeNow() then
            r.nextHit=now()+8000
            h.ambush(r.foe,4,"chase",function(won)
                if h.run()~=r then return end
                r.fought,r.nextHit=r.fought or won,now()+20000
                note(won and "They're down. Stay with the van." or "You shook them off. Stay with the van.")
            end,function(yes)
                if not yes or h.run()~=r then return end
                r.hits=r.hits+1
                note(h.gname(r.foe).." are going for the van!")
            end,r)
        end
    end
    -- Holding out: they keep coming until the time is up, then the last ones have to go
    local function more(r,s)
        local ok=h.start({gang=r.foe,kind="spec",cars=true,count=4,at=r.at,away=28,ally=r.gang,hard=1,more=true,run=r,friends=r.pre and r.pre.allies or r.friends,
            allies=not r.first and math.max(0,s.allies-(r.pre and #r.pre.allies or 0)) or 0,done=function(won,friends)
                if h.run()~=r then return end
                r.friends=friends
                if won==false and now()<r.ends then return h.failJob(r,"You left the shipment.") end
                r.fought,r.next=r.fought or won,now()+4000
            end})
        if ok then r.first,r.friends,r.pre,r.extra=true,nil,nil,now()+30000 else r.next=now()+3000 end
    end
    local function openHold(r)
        if not h.freeNow() then return note("Finish what you're doing in the story first.") end
        local s=step(r)
        h.unpin(r)
        r.at,r.open,r.ends,r.next=where(),true,now()+s.secs*1000,nil
        note(s.note)
        more(r,s)
    end
    local function holdTick(r,s,pos)
        if not r.open then return h.fighting() or h.prep(r,r.to,pos,{gang=r.foe,ally=r.gang,foes=0,allies=s.allies,away=24}) end
        if h.flat(r.at,pos)>120 then return h.failJob(r,"You left the shipment.") end
        if now()>=r.ends then
            if not r.late then r.late=true if h.fighting() then note("The truck is here! Finish them off.") end end
            if not h.fighting() then return J.advance(r) end
        elseif h.fighting() then
            if now()>=r.extra and now()<r.ends-15000 and (h.left() or 9)<=3 then r.extra=now()+30000 h.reinforce(4,r.at,28,1) note("More of them!") end
        elseif now()>=(r.next or 0) and now()<r.ends-8000 and h.freeNow() then more(r,s) end
    end
    -- The boat. The game knows for every point on the map whether there is water.
    local buf,base,spotAt
    local function water(x,y)
        if not buf then
            buf=vh.buffer(48)
            base=(function(p) return p and (buf.set_entity and ((p+31)&~15)-8 or p) end)(tonumber(tostring(buf):match("(%x+)%s*$"),16))
            spotAt=(base+8+15)&~15
        end
        if native("WATER::GET_WATER_HEIGHT",{x=x,y=y,z=30.0},spotAt)~=true then return nil end
        return buf:f32(spotAt-base-8) or 0.0
    end
    -- Open water near a place, and loads floating where a boat can get to from there. Spread over many frames.
    local CELL=60
    local function chart(from,n)
        local start
        for ring=1,11 do
            for i=0,15 do
                local a=i*math.pi/8
                local x,y,open=from.x+math.cos(a)*ring*CELL,from.y+math.sin(a)*ring*CELL,0
                if water(x,y) then for k=0,7 do if water(x+math.cos(k*0.785)*30,y+math.sin(k*0.785)*30) then open=open+1 end end end
                if open==8 then start={x=x,y=y} break end
            end
            if start then break end
            vh.wait(15)
        end
        if not start then return end
        local far,queue={["0,0"]=0},{{0,0}}
        local i,good=1,{}
        while queue[i] do
            local q=queue[i]
            local d=far[q[1]..","..q[2]]
            local around=0
            for _,s in ipairs({{1,0},{-1,0},{0,1},{0,-1}}) do
                local cx,cy=q[1]+s[1],q[2]+s[2]
                local k=cx..","..cy
                if far[k]==nil then
                    local x,y=start.x+cx*CELL,start.y+cy*CELL
                    far[k]=cx*cx+cy*cy<=400 and water(x,y) and water(x-s[1]*20,y-s[2]*20) and water(x-s[1]*40,y-s[2]*40) and d+CELL or false
                    if far[k] then queue[#queue+1]={cx,cy} end
                end
                if far[k] then around=around+1 end
            end
            if around==4 and d>=360 and d<=1300 then good[#good+1]={x=start.x+q[1]*CELL,y=start.y+q[2]*CELL} end
            i=i+1
            if i%40==0 then vh.wait(10) end
        end
        local loads={}
        for _,apart in ipairs({400,250}) do
            for _=1,60 do
                local p=#loads<n and good[1] and good[math.random(1,#good)]
                local free=p
                for _,o in ipairs(p and loads or {}) do if h.flat(o,p)<apart then free=nil end end
                if free then loads[#loads+1]=p end
            end
        end
        if #loads<n then return end
        -- The nearest one first, and so on
        local at,order=start,{}
        while #loads>0 do
            table.sort(loads,function(a,b) return h.flat(a,at)<h.flat(b,at) end)
            at=table.remove(loads,1)
            order[#order+1]=at
        end
        return {start=start,loads=order}
    end
    local docks={paradise=true,marine=true,["spin-d"]=true,pegassi=true,fifteenth=true,wyatt=true,bonita=true,station=true,shore=true,delrio=true}
    local boats={"airgator","dinghy","squalo"}
    function J.boat(r,s)
        local pos,near=where(),{}
        for _,p in ipairs(h.places) do
            if docks[p[1]] and not h.mine(p) then
                local d=h.flat(pos,{x=p[3],y=p[4]})
                near[#near+1]={p,p[1]=="paradise" and d<5000 and -1 or d} -- the Grassrivers, when that isn't too far
            end
        end
        table.sort(near,function(a,b) return a[2]<b[2] end)
        h.unpin(r)
        note(h.gname(r.gang).." are getting the airboat ready...")
        vh.after(0,function()
            local ok,why=pcall(function()
                local model
                for _,n in ipairs(boats) do model=model or vh.find_model(n) end
                for i=1,model and math.min(4,#near) or 0 do
                    local p=near[i][1]
                    local sea=chart({x=p[3],y=p[4]},s.n)
                    if h.run()~=r then return end
                    if sea then
                        r.sea,r.boat=sea,model
                        vh.log(("Boat run: %s, water %.0f m away"):format(p[2],h.flat(sea.start,{x=p[3],y=p[4]})))
                        return h.aim(p[3],p[4],0,h.gname(r.gang).." job: "..s.text:format(p[2]))
                    end
                end
            end)
            if not ok then vh.log("Boat run: "..tostring(why)) end
            if h.run()==r and not r.sea then r.swap=s.other place(r,s.other) vh.log("Boat run: no boat or water, on land instead") end
        end)
    end
    local function nextLoad(r,s)
        local l=r.sea.loads[r.i]
        local from=r.i==1 and r.sea.start or r.sea.loads[r.i-1]
        if l then
            r.till=now()+60000+math.floor(h.flat(from,l)*110)
            return h.aim(l.x,l.y,water(l.x,l.y) or 0,("Pick up the load in the water  (%d of %d)"):format(r.i,s.n))
        end
        r.till=nil
        h.aim(r.sea.start.x,r.sea.start.y,0,"That's all of it. Bring the boat back.")
    end
    local function board(r)
        h.fadeTo(function()
            if h.run()~=r or r.taken or not r.sea then return end
            local s,a,b=step(r),r.sea.start,r.sea.loads[1]
            r.shore=where()
            local boat=vh.spawn_vehicle(r.boat,{x=a.x,y=a.y,z=(water(a.x,a.y) or 0)+0.6},math.atan(a.x-b.x,b.y-a.y))
            if boat then
                if h.run()~=r then return h.remove(boat) end
                native("ENTITY::SET_ENTITY_AS_MISSION_ENTITY",boat,true,true)
                for _=1,4 do
                    native("PED::SET_PED_INTO_VEHICLE",me(),boat,-1)
                    vh.wait(400)
                    if h.inVan(me(),boat) then break end
                end
                vh.log("Boat run: boat there, player inside: "..tostring(h.inVan(me(),boat)))
                if h.run()~=r then return pcall(h.remove,boat,h.inVan(me(),boat) and "ENTITY::SET_VEHICLE_AS_NO_LONGER_NEEDED" or nil) end
                if h.inVan(me(),boat) then
                    native("VEHICLE::SET_VEHICLE_ENGINE_ON",boat,true,true,false)
                    r.van,r.taken,r.i=boat,true,1
                    return nextLoad(r,s)
                end
                pcall(h.remove,boat)
            end
            r.swap=s.other
            place(r,s.other)
        end)
    end
    local function land(r)
        h.fadeTo(function()
            if h.run()~=r or not r.taken then return end
            for _=1,6 do
                if not h.inVan(me(),r.van) then break end
                native("PED::_WARP_PED_OUT_OF_VEHICLE",me())
                vh.wait(250)
            end
            if h.run()~=r then return end
            native("ENTITY::SET_ENTITY_COORDS",me(),{x=r.shore.x,y=r.shore.y,z=r.shore.z+0.2},false,false,false,false,0.0)
            vh.wait(300)
            pcall(h.remove,r.van,h.inVan(me(),r.van) and "ENTITY::SET_VEHICLE_AS_NO_LONGER_NEEDED" or nil)
            r.van,r.taken=nil,nil
            J.advance(r)
        end)
    end
    local function boatTick(r,s,pos)
        if not r.taken or h.fading() then return end
        if not h.alive(r.van) then return h.failJob(r,"The boat is wrecked.") end
        if h.flat(at(r.van),pos)>150 then return h.failJob(r,"You left the boat behind.") end
        local out=not h.inVan(me(),r.van)
        if out~=(r.out or false) then
            r.out=out
            local to=r.to
            h.unpin(r)
            if out then r.pin=vh.marker_add_for(r.van,"objective") note("Get back in the boat.") else r.pin=vh.marker_add(to,"objective") end
        end
        if not out and r.i<=s.n and h.flat(r.to,pos)<22 then r.i=r.i+1 nextLoad(r,s) end
    end
    -- Once a second
    function J.tick(r,pos)
        if h.caught() then return h.failJob(r,"You got arrested.") end
        local s=step(r)
        if r.till and not h.fighting() and now()>r.till then return h.failJob(r,"Too slow.") end
        if s[1]=="van" then return vanTick(r,s,pos) end
        if s[1]=="boat" then return boatTick(r,s,pos) end
        if s[1]=="hunt" then return huntTick(r,s,pos) end
        if s[1]=="escort" then return escortTick(r,s,pos) end
        if s[1]=="hold" then return holdTick(r,s,pos) end
        if s[1]=="cops" then
            if stars()>0 then r.seen,r.quiet=true,nil return end
            if now()-r.cops<4000 then return end
            if not r.seen and not r.again then r.again,r.cops=true,now() return raise(s.stars) end -- it doesn't always take
            r.quiet=r.quiet or now()
            if now()-r.quiet>=2000 then J.advance(r) end
        elseif s[1]=="fight" then
            if not r.open then
                if (s.guards or s.allies) and not h.fighting() then
                    h.prep(r,r.to,pos,{gang=r.foe,ally=r.gang,foes=s.guards and s.waves[1] or 0,allies=s.allies,hard=s.hard,away=24})
                end
            elseif h.flat(r.at,pos)>120 then h.failJob(r,"You left them to it.")
            elseif r.next and now()>=r.next and not h.fighting() and h.freeNow() then wave(r) end
        end
    end
    -- What the prompt says and what a press does
    function J.prompt(r,ped,pos)
        local s=step(r)
        if h.fighting() or s[1]=="cops" or s[1]=="hunt" or s[1]=="escort" or r.open or not r.to then return end
        local far=h.flat(r.to,pos)
        if s[1]=="boat" then
            if not r.sea then return end
            if not r.taken then
                if far>25 then return end
                if h.driving(ped) then return "Get out of your car" end
                if stars()>0 then return "Lose the police first" end
                return "[E] Take the airboat",board
            end
            if r.i<=s.n or far>35 or r.out then return end
            if native("ENTITY::GET_ENTITY_SPEED",r.van)>5 then return "Slow down to hand it over" end
            return "[E] Hand over the load",land
        end
        if s[1]=="van" and r.taken then
            if far>30 or not r.stop or r.van and not h.inVan(ped,r.van) then return end
            if stars()>0 then return "Lose the police first" end
            if r.van and native("ENTITY::GET_ENTITY_SPEED",r.van)>3 then return "Stop to deliver" end
            return r.van and "[E] Deliver the van" or "[E] Deliver",unload
        end
        if far>25 then return end
        if h.driving(ped) then return "Get out of your car" end
        if s[1]=="van" then return "[E] Take the van",take end
        if h.raiding() then return "Your own place is being raided" end
        if s[1]=="fight" then return s.press,openFight end
        if s[1]=="hold" then return s.press,openHold end
        if stars()>0 then return "Lose the police first" end
        return s.press,visited
    end
    -- The line at the top of the screen
    function J.line(r,clock)
        local s=step(r)
        if s[1]=="cops" then return "Lose the police" end
        if s[1]=="van" then
            if not r.taken then return s.here and "Take the van" or "Get to the van" end
            if s.fragile and not r.out then return ("Pills %d%%"):format(math.floor((r.good or 1)*100+0.5))..(r.till and "   "..clock(r.till) or "") end
            return r.out and "Get back in the van" or s.stars and r.called and stars()>0 and "Lose the police" or "Deliver the van"
        end
        if s[1]=="boat" then
            if not r.taken then return r.sea and "Get to the airboat" or "Finding water" end
            return r.out and "Get back in the boat" or r.i<=s.n and ("Load %d of %d   "):format(r.i,s.n)..clock(r.till) or "Bring the boat back"
        end
        if s[1]=="hunt" then
            return not r.van and "Look for their van" or r.state=="free" and "Get in the van" or (r.state=="crew" or r.state=="fight") and "Deal with the crew" or "Stop their van"..gap(r)
        end
        if s[1]=="escort" then return (r.state~="go" and "Meet the club's van" or "Guard the van")..gap(r) end
        if s[1]=="hold" and r.open then return now()<r.ends and "Hold on   "..clock(r.ends) or "Finish them off" end
        if r.open then return r.next and "Next wave   "..clock(r.next) or "They're coming" end
        local n=count(s,r)
        return s.hud..(n and " "..n or "")..(r.till and "   "..clock(r.till) or "")
    end
    return J
end
