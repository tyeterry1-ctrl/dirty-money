-- The third heist: the bank job. The vault of Lombank Downtown, quiet (past the guards, drill the vault) or loud (clear them, blow it open).
-- Both ways: in, the vault open, two bags from the trolley, away, to the buyer. Police, bags, getaway car and buyer are those of truck_loud.lua (A.kit, A.home).
-- help: scout = the back door is known too, ride = the getaway car as truck_getaway.lua saved it.
-- The doors are the game's own (its door system): unlocked for the job, everybody pushes them open, and locked again behind the player.
-- The drill runs on its own, loud and smoking. Guards come for it and switch it off: defend it.
return function(h,Y,A)
    local B={build=250,late=150,work=120000,reach=1.6,noise=10,ear=5,gun=60,fuse=6000,stars=3} -- metres, ms; noise: how far the drill is heard, ear: seconds until he comes to look; stars: when the quiet way goes wrong
    B.waves={0.12,0.38,0.64} B.pair=2 B.fast=0.6 B.home=2 B.off=3 B.armor={much=250,part=0.6} B.most=240 B.ease={time=4,near=1.3,body=4,busy=6,check=8000,stand=2500} -- ease: the quiet way: seconds until a guard is sure, how much faster from near, metres he sees a body from, ms until he tells and how long he stands at it, seconds for one who minds the drill
    -- how far the drill is when two more guards come, and the seconds one needs at it to switch it off
    local E,N,W,S=-math.pi/2,0,math.pi/2,math.pi -- facing
    -- EVERY PLACE OF THE HEIST. measured = seen or measured in the game, guess = worked out from the map of the walls: look at it
    -- a door: id its number in the game's door system, x,y,z its middle, out and inn: where you stand on each side, open: which way it swings
    B.banks={{name="Lombank Downtown",site=0x147CF385,x=-600,y=-297,z=2.45,gates={}, -- the middle of it, z the floor: measured
        front={x=-585.5,y=-309.9,z=3.4}, -- the street corner, from the game's list of places: measured (the doors are at -587.6,-309.3 and -586.2,-307.9)
        -- All of them opened in the game, 2026-12-23. free: not locked in the game either
        doors={
            front1={name="front door",id=0xB807E7CCA78D86D1,day=true,x=-587.6,y=-309.32,z=2.44,open=-1.0,out={x=-586.4,y=-310.1},inn={x=-588.1,y=-308.4}}, -- the game locks these two in the evening
            front2={name="front door",id=0x29287F342FD1A1AF,day=true,x=-586.18,y=-307.91,z=2.44,open=-1.0,out={x=-585.4,y=-309.1},inn={x=-587.1,y=-307.4}},
            vault={name="vault",id=0xBD87F04DE8CB3BDE,x=-606.7,y=-292.4,z=2.45,open=-1.0,out={x=-606.7,y=-291.2},inn={x=-606.8,y=-293.8},aside={x=-605.5,y=-289.6}},
            staff={name="staff door",id=0x4F1E9E136E167EB8,x=-592.06,y=-287.9,z=2.44,open=1.0,out={x=-590.9,y=-287.9},inn={x=-593.4,y=-288}}, -- the blue one next to the cash machines
            back={name="back door",id=0xC825605C570A8CFF,free=true,x=-620.56,y=-289.94,z=2.45,open=1.0,out={x=-622.4,y=-290},inn={x=-618.8,y=-290}}, -- the shutter on the loading dock
            restricted={name="door",id=0xA4564D3E91532924,x=-604.67,y=-288.4,z=2.44,open=-1.0,out={x=-603.5,y=-288.4},inn={x=-606,y=-288.4}}, -- from the corridor to the vault
            store={name="door",id=0x89A1DBD1DC269F7C,x=-608.87,y=-291.4,z=2.44,open=1.0,out={x=-610.2,y=-291.4},inn={x=-607.6,y=-291.4}}}, -- from the store room to the vault
        trolley={x=-607.3,y=-296.75,z=3.5,stand={x=-607.3,y=-295.8}}, -- our money trolley, at the back wall
        cage={x=-607.3,y=-296.75,z=2.42,h=S,solid=true,full="prop_am_ld_mission_air_cash_trolley_01b",empty="prop_am_ld_mission_air_cash_trolley_01a"}, -- the same trolley twice. Looked at in the game
        loot={x=-605.97,y=-296.2,z=3.5}, -- the game's own cash, on a cart that belongs to the building: it goes
        cash={[2842145467]=true,[1955861880]=true,[188723573]=true}, -- its bundles and the box they lie in
        drill={x=-606.7,y=-292.43,z=3.55,h=S,flat=true,scale=1.9}, -- its magnet foot flat on the door, the surface of the door is at y -292.429, nearly twice its size. Looked at in the game
        smoke={{"ent_amb_steam_pipe",-606.7,-292.28,3.6,1.0},{"veh_exhaust",-606.7,-292.18,3.6,1.5},{"ent_amb_steam_vent",-606.7,-292.28,3.4,0.5}}, -- name, where, how big
        arrive={{-618.5,-288.5,E},{-590.4,-300,N}}, -- the guards who come for the drill: inside the back door, and in the hall
        charge={x=-606.7,y=-292.2,z=3.75,h=S}, -- the explosives on it: guess
        -- behind the counter: where a visitor is not allowed. The look of the guards adds 1.5 m. The walls: measured, that nothing of the hall is in it: guess
        zones={{-621,-298,-603.5,-284},{-603.5,-292,-592.7,-284}},
        hall={{-603.5,-311,-583,-292},{-592.7,-292,-583,-284}}, -- the loud way: they mind you here as well: guess
        room={-608.7,-297.3,-604.8,-292.6}, -- the vault: measured
        shell={[2987427158]=true,[1679429906]=true,[2361418740]=true,[1449602673]=true}, -- the wall and the boxes themselves: they stay
        -- the deposit boxes that stand open: x,y,z and which way the wall is. Measured 2026-12-24
        boxes={{-608.34,-296.20,3.25,-1},{-608.34,-295.77,2.85,-1},{-608.34,-295.77,3.90,-1},{-608.34,-295.34,3.54,-1},{-608.34,-294.91,3.90,-1},{-608.34,-294.48,3.25,-1},{-608.34,-294.48,3.72,-1},
            {-605.19,-294.91,2.85,1},{-605.19,-294.90,3.90,1},{-605.19,-294.48,3.25,1},{-605.19,-294.05,3.54,1}},
        -- {x,y,facing,walk={{x,y},...}}, guess where nothing is said. Nobody near the vault for the whole time, or it can't be drilled
        quiet={{-602.5,-288,E,walk={{-597,-288}}},{-611,-290.5,S,walk={{-611,-287.5}}},{-616.5,-288.8,E},{-624,-287,W,walk={{-624,-297}}}}, -- the two behind the shutter: never facing it, so it can be done unseen. The room: measured
        loud={{-594.5,-300,S},{-589,-297,S+0.6},{-598,-288,E},{-606.5,-288,E},{-618.5,-288.5,W},{-624,-287,W}},
        -- the scouting: look: what to look at, near: from how close
        scout={{name="hall",x=-591.6,y=-303.8,z=3.6,near=7}, -- the round desk: measured
            {name="staff door",x=-592.06,y=-288.43,z=3.6,near=5}, -- measured
            {name="back door",x=-620.56,y=-289.94,z=3.6,near=7}}}} -- measured; that you can walk up to it from the street: guess
    -- A second bank: one more table like that. Its number then has to go into the save with the first setup, like the route of the cash truck (J.along in main.lua)
    B.at=1
    function B.use(n) if B.banks[n] then B.at=n end end
    function B.bank() return B.banks[B.at] end
    local K,native,me,there,at,far,kit=Y.kit,h.native,h.me,h.there,h.at,h.far,A.kit
    local DOORS,SHY={"vault","staff","back","restricted","store","front1","front2"},"ambient@scenarios@stand@drill@wall@male_a@average@base" -- SHY: hands up in front of the face
    local GRAB={"ambient@scenarios@stand@table@baggingpills@male_a@average@reach_right@base","ambient@scenarios@stand@table@baggingpills@male_a@average@reach_left@base"}
    local function onFoot() return native("PED::IS_PED_IN_ANY_VEHICLE",me(),false,false,false)~=true end
    local function show(r,key,make) if r.shown~=key then r.shown=key h.pin(r,make) end end
    local function spot(q) return function() return vh.marker_add(q,"objective") end end
    local function within(l,p) for _,q in ipairs(l) do if p.x>q[1] and p.y>q[2] and p.x<q[3] and p.y<q[4] then return true end end return false end
    local function behind(s,p) return math.abs(p.z-s.z)<4 and within(s.zones,p) end
    local function by(s,q,most) local p=at(me()) return onFoot() and far(p,q)<(most or B.reach) and math.abs(p.z-s.z)<2.5 end
    local function living(r) local n,near=0,nil local p=at(me()) for _,g in ipairs(r.foes) do if not K.dead(g) then n=n+1 if not near or far(at(g),p)<far(at(near),p) then near=g end end end return n,near end

    -- THE DOORS, by their numbers. The functions have no names in ViceHook's list: tools/native-names-doors.txt
    local LOCK,LOCKED,SWING,NOW=0x395269F19E3F424E,0x3ADEA79DDF95AD81,0xD86113579EC79365,0x568293CB26F4DBBC
    local touched,smoke,calm,shy -- something was unlocked: B.tidy looks after it. The smoke of the drill. The game's own police are held back. Who has the hands up
    local function ratio(d) return tonumber(native(NOW,d.id)) or 0 end
    local function unlock(d) touched=true d.mine=true d.closing=nil native(LOCK,d.id,true,1|2097152|524288|16777216,0,0) end
    local function swing(d,to,force) native(SWING,d.id,to+0.0,force==true,2) end -- force: also when something lies in the way
    local function open(d) unlock(d) swing(d,d.open) end
    local function free(r,d) -- a dead guard in the way of the door: aside. False while the player stands there
        local p=at(me()) if far(p,d)<1.8 and far(p,d.out)<far(p,d.inn) then return false end
        for _,g in ipairs(r.foes) do
            local q=there(g) and K.dead(g) and at(g)
            if q and far(q,d)<2 and far(q,d.out)<far(q,d.inn) then native("ENTITY::SET_ENTITY_COORDS",g,{x=d.aside.x,y=d.aside.y,z=q.z+0.1},false,false,false,true,0.0) end
        end
        return true
    end
    local function unlocked(s,p) for _,n in ipairs(DOORS) do local d=s.doors[n] if n~="vault" and far(p,d)<60 and native(LOCKED,d.id)==true then unlock(d) end end end
    function B.entry(p) local s=B.bank() for _,n in ipairs({"front1","front2"}) do local d=s.doors[n] if far(p,d)<60 and native(LOCKED,d.id)==true then unlock(d) end end end -- for the scouting
    local function daytime() local t=native("CLOCK::GET_CLOCK_HOURS") return t and t>=8 and t<18 end -- the bank is open then: guess
    local function lock(d) if not d.free and not (d.day and daytime()) then native(LOCK,d.id,true,16777217,16777217,0) end d.mine,d.closing=nil,nil end
    local function shut(d,now) -- first it swings shut, then it is locked
        if not d.mine then return true end
        local t=vh.ticks()
        if d.closing then if t-d.closing>4000 then lock(d) return true end
        elseif now or far(at(me()),d)>25 then d.closing=t swing(d,0) if now and math.abs(ratio(d))<0.05 then lock(d) return true end end
        return false
    end
    local function peace(on) -- the vault is a place where the game calls the police by itself. Not while nobody has seen the player
        if on and not calm and (native("PLAYER::GET_PLAYER_WANTED_LEVEL",me()) or 0)>0 then return end -- they were after the player before
        if on~=(calm==true) then calm=on or nil native("PLAYER::_SET_DISABLE_PLAYER_WANTED_LEVEL",me(),on) end
        if on and (native("PLAYER::GET_PLAYER_WANTED_LEVEL",me()) or 0)>0 then native("PLAYER::CLEAR_PLAYER_WANTED_LEVEL",me()) end -- the switch alone does not always hold
    end
    -- THE MOTION SENSOR. The game rings the bank's siren for anybody in the vault, seen or not, and that can't be switched off
    -- (tried 2026-12-23). So the quiet way has a sensor in there: the police are on their way, and the player has to be gone by then
    B.sensor={time=30000,away=60} -- ms from the first step into the vault, m from the middle of the bank
    local function sensor(r,p)
        if not r.hush or r.alarm then r.trip=nil return end
        if not r.tripped then
            if r.open and within({r.b.room},p) and math.abs(p.z-r.b.z)<2.5 then
                r.tripped,r.trip=true,vh.ticks()+B.sensor.time h.siren(r.b.site)
                vh.notify("You tripped the motion sensor. The police are on their way.") vh.log("Bank: the motion sensor")
            end
        elseif r.trip then
            if far(p,r.b)>B.sensor.away then
                vh.log(("Bank: away with %d s left"):format((r.trip-vh.ticks())//1000)) r.trip=nil vh.notify("You got away before the police came.")
            elseif vh.ticks()>=r.trip then r.trip=nil B.caught(r,"too slow","You took too long. The police are here.") end
        end
    end
    local function clear() -- no smoke
        for _,x in ipairs(smoke or {}) do native("GRAPHICS::STOP_PARTICLE_FX_LOOPED",x,false) end smoke=nil
    end
    local function puff(s) -- the smoke at the drill
        clear() smoke={}
        for _,q in ipairs(s.smoke) do
            native("GRAPHICS::USE_PARTICLE_FX_ASSET",vh.joaat("core"))
            local x=native("_UNNAMED::_0x98DF1D7AC33CD18C",vh.joaat(q[1]),{x=q[2],y=q[3],z=q[4]},{x=0.0,y=0.0,z=0.0},q[5]+0.0,false,false,false,false,0)
            if x and x~=0 then smoke[#smoke+1]=x end
        end
    end
    function B.tidy(now) -- after a run: doors shut and locked once the player is off. now: the mods stop
        clear() peace(false) if shy then vh.anim.stop(shy,SHY,"base",0.25) shy=nil end
        if not touched then return end
        local s=B.bank() if now and behind(s,at(me())) then return end -- nobody is locked in
        local all=true for _,n in ipairs(DOORS) do if not shut(s.doors[n],now) then all=false end end
        if all then touched=nil end
    end

    -- way: "quiet" or "loud"
    function B.start(way,help,free)
        local s=B.bank()
        if far(at(me()),s)<B.late then vh.notify("You are at the bank already. Come back from further away.") return end
        local loud=way=="loud"
        local r={setup="bank",yard=true,mod=B,way=loud and "loud" or "quiet",loud_=loud,hush=not loud,free=free,help=help or {},step="go",s=s,b=s,from=s,money=s.trolley,done=0,wave=0,pile={},foes={},old={},blacks={},alert={},health={},ear={},coming={},check={},ease=not loud and B.ease or nil} -- r.loud is the car heist's
        if loud then local z={} for _,l in ipairs({s.zones,s.hall}) do for _,q in ipairs(l) do z[#z+1]=q end end r.s=setmetatable({zones=z},{__index=s}) end -- b: the bank. s: the same, for the eyes of the guards, until the buyer: main.lua puts his place there
        native("STREAMING::REQUEST_NAMED_PTFX_ASSET",vh.joaat("core"))
        function r.caught(_,why) B.caught(r,why) end
        if r.help.tune then vh.log("Bank: the faster drill") end
        if loud and r.help.gear and h.suit then h.suit(r,"heavy") end
        show(r,"front",spot(s.front))
        return r
    end
    function B.caught(r,why,say)
        if r.alarm then return end
        r.alarm=vh.ticks() peace(false) vh.log("Bank: alarm, "..why) if say then vh.notify(say) else K.told(why) end
        kit.police(r,not r.loud_ and B.stars or nil) K.enemies() K.fight(r,r.foes,r.loud_)
    end
    -- The guards stand there before the player is near. The rooms may not be loaded yet: each one is held where he is until there is a floor under him
    local function build(r)
        r.building=true
        h.guard(r,"guards",function()
            local s=r.b K.enemies()
            if r.loud_ and r.help.gear then r.vest,r.hp=B.armor.much,nil vh.notify("Your body armor is on.") vh.log("Bank: body armor on") end
            local wait={}
            for i,q in ipairs(s[r.way]) do if not (r.help.shift and i==B.home) then -- one of them has the night off
                local k=vh.find_model("s_m_x_aa_securityguard_00") local g=k and vh.spawn_ped(k,{x=q[1]+0.0,y=q[2]+0.0,z=s.z},q[3])
                if g then
                    if h.now()~=r then return h.drop(g) end
                    r.foes[#r.foes+1]=g native("ENTITY::FREEZE_ENTITY_POSITION",g,true) native("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS",g,true) vh.wait(150)
                    if h.now()~=r then return end
                    r.health[g]=native("ENTITY::GET_ENTITY_HEALTH",g) wait[#wait+1]={g=g,q=q}
                end
            end end
            if #r.foes==0 then return h.finish(r,"Heist failed: nobody there") end
            vh.log(("Bank: %s, %d guards, %s"):format(s.name,#r.foes,r.way)) r.step="in"
            r.posts={} for _,x in ipairs(wait) do r.posts[x.g]=x.q end
            while #wait>0 do
                for i=#wait,1,-1 do
                    local x=wait[i] local w={x=x.q[1]+0.0,y=x.q[2]+0.0,z=s.z-1.0} local z=h.land(w) -- from 1.5 m over the floor: not from above the ceiling
                    if z and math.abs(z-s.z)<1 or far(at(me()),w)<15 then
                        table.remove(wait,i) if there(x.g) then native("ENTITY::FREEZE_ENTITY_POSITION",x.g,false) end
                        if x.q.walk then local way={{x=w.x,y=w.y,z=s.z}} for _,v in ipairs(x.q.walk) do way[#way+1]={x=v[1]+0.0,y=v[2]+0.0,z=s.z} end h.guard(r,"patrol",function() K.patrol(r,x.g,way) end)
                        else h.clip(x.g,"ambient@scenarios@stand@guard@unarmed@male_a@average@base") end
                    else native("STREAMING::REQUEST_COLLISION_AT_COORD",{x=w.x,y=w.y,z=s.z}) end
                    if h.now()~=r then return end
                end
                vh.wait(250) if h.now()~=r then return end
            end
            vh.log("Bank: all guards have a floor")
        end)
    end

    -- THE DRILL: guards who are near hear it, and pairs of them are sent to it. Whoever stands at it for a moment switches it off
    local function come(r,g)
        r.coming[g]=true vh.log("Bank: a guard heard the drill")
        h.guard(r,"noise",function()
            local function on() return h.now()==r and not r.alarm and not K.dead(g) and not r.check[g] end
            local function to(q)
                native("TASK::TASK_GO_TO_COORD_ANY_MEANS",g,{x=q.x+0.0,y=q.y+0.0,z=r.b.z},1.0,nil,false,0,0.0)
                local from=vh.ticks() while on() and far(at(g),q)>1.4 and vh.ticks()-from<20000 do vh.wait(200) end
            end
            to(r.b.doors.vault.out)
            local from=vh.ticks() while on() and vh.ticks()-from<3500 do vh.wait(200) end
            local q=r.posts and r.posts[g]
            if q and r.run then q=nil end -- he stays while it runs
            if q and not q.walk and on() then to({x=q[1],y=q[2]}) if on() then native("ENTITY::SET_ENTITY_HEADING",g,q[3]) h.clip(g,"ambient@scenarios@stand@guard@unarmed@male_a@average@base") end end
            r.coming[g],r.ear[g]=nil,0
        end)
    end
    local function hear(r) -- four times a second
        for _,g in ipairs(r.foes) do
            local near=r.run and not r.alarm and not K.dead(g) and far(at(g),r.b.doors.vault)<B.noise
            r.ear[g]=math.max(0,(r.ear[g] or 0)+(near and 0.25 or -0.25))
            if near and r.ear[g]>=B.ear and not r.coming[g] then come(r,g) end
        end
    end
    local function send(r) -- two more, from where the player can't see it. Not there yet: asked again a moment later
        local p,pick=at(me()),nil
        for i=0,#r.b.arrive-1 do
            local q=r.b.arrive[(r.wave+i)%#r.b.arrive+1] local w={x=q[1]+0.0,y=q[2]+0.0,z=r.b.z+1}
            if far(p,w)>9 and (h.wall({x=p.x,y=p.y,z=r.b.z+1},w) or native("CAM::IS_SPHERE_VISIBLE",w,1.5)~=true) then pick=q break end
        end
        if not pick then return end
        r.wave=r.wave+1
        h.guard(r,"more guards",function()
            for i=1,r.help.shift and 1 or B.pair do
                local k=vh.find_model("s_m_x_aa_securityguard_00") local g=k and vh.spawn_ped(k,{x=pick[1]+(i-1)*0.9,y=pick[2]+(i-1)*0.5,z=r.b.z},pick[3])
                if g then
                    if h.now()~=r then return h.drop(g) end
                    r.foes[#r.foes+1]=g r.clear=nil native("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS",g,true) vh.wait(300)
                    if h.now()~=r then return end
                    r.health[g]=native("ENTITY::GET_ENTITY_HEALTH",g)
                    if r.alarm then K.fight(r,{g},r.loud_) else come(r,g) end
                end
            end
            vh.log("Bank: more guards on their way to the drill")
        end)
    end
    local function off(r) -- four times a second: does one of them switch it off?
        local near for _,g in ipairs(r.foes) do if not K.dead(g) and native("PED::IS_PED_RAGDOLL",g)~=true and far(at(g),r.b.doors.vault.out)<1.8 then near=true end end
        r.touch=near and (r.touch or 0)+0.25 or 0
        if r.touch>=B.off then r.run,r.touch=false,0 clear() vh.log("Bank: a guard switched the drill off") end
    end
    -- THE CASH is the game's own. It could be picked up into the player's bag: blocked, and gone a few at a time when the bags are filled.
    -- Never put copies of it there: the game fills those with loot again, and swapping them without end crashed it (2026-12-23)
    local function bundles(r)
        local seen,list,c={},{},r.b.loot
        local function try(a,b)
            local e=h.thing(a,b) if not e then return end
            for _,o in ipairs(seen) do if h.same(o,e) then return end end seen[#seen+1]=e
            local m=native("ENTITY::GET_ENTITY_MODEL",e) if math.type(m)=="integer" and r.b.cash[m&0xffffffff] then list[#list+1]=e end
        end
        local jx,jy=math.random()*0.1-0.05,math.random()*0.1-0.05 -- other spots each time: small ones lay between the same ones for ever (2026-12-23)
        for i=-5,5 do for j=-5,5 do local x,y=c.x+i*0.1+jx,c.y+j*0.1+jy try({x=x,y=y,z=c.z+0.8},{x=x,y=y,z=c.z-0.8}) end vh.wait(0) if h.now()~=r then return {} end end
        for i=0,24 do local a=i/25*math.pi*2 for _,z in ipairs({-0.03,0.05,0.12}) do try({x=c.x+math.cos(a)*0.75,y=c.y+math.sin(a)*0.75,z=c.z+z},{x=c.x,y=c.y,z=c.z+z}) end end
        return list
    end
    local function boxes(r) -- the same cash in the deposit boxes that stand open in the walls of the vault (seen 2026-12-23). One upright row of looks each frame
        local seen,list,q={},{},r.b.room
        local function try(a,b)
            local e=h.thing(a,b) if not e then return end
            for _,o in ipairs(seen) do if h.same(o,e) then return end end seen[#seen+1]=e
            local m=native("ENTITY::GET_ENTITY_MODEL",e) if math.type(m)~="integer" then return end m=m&0xffffffff
            if r.b.cash[m] then list[#list+1]=e else r.odd=r.odd or {} if not r.odd[m] then r.odd[m]=true vh.log("Bank: something else in the vault wall, "..m) end end
        end
        local function row(ax,ay,bx,by) for z=r.b.z+0.1+math.random()*0.07,r.b.z+2.0,0.08 do try({x=ax,y=ay,z=z},{x=bx,y=by,z=z}) end vh.wait(0) return h.now()==r end
        for y=q[2]+0.05+math.random()*0.07,q[4]-0.05,0.08 do
            if not row(q[3]-0.5,y,q[3]+0.6,y) or not row(q[1]+0.5,y,q[1]-0.6,y) then return {} end -- the east and the west wall
        end
        return list
    end
    local function loose(e,b) -- jewelry and what else lies in a box: an object right there, not a part of the room
        local p=native("ENTITY::IS_ENTITY_AN_OBJECT",e)==true and at(e)
        return p and math.abs(p.x-b[1]-b[4]*0.2)<0.5 and math.abs(p.y-b[2])<0.25 and math.abs(p.z-b[3])<0.25
    end
    local function inside(r) -- what lies in those boxes: the wall and the box itself cover it, so look through one thing after the other
        local seen,list,kinds={},{},{}
        for i,b in ipairs(r.b.boxes) do
            for n,up in ipairs({-0.14,-0.13,-0.1,-0.06,-0.02,0.02,0.06,0.1}) do for dy=-0.13,0.14,0.05 do
                local a,q,past={x=b[1]-b[4]*0.5,y=b[2]+dy,z=b[3]+up},{x=b[1]+b[4]*0.9,y=b[2]+dy,z=b[3]+up},me()
                for deep=1,5 do
                    local e,x=h.thing(a,q,past) if not e or h.same(e,past) then break end
                    local m=native("ENTITY::GET_ENTITY_MODEL",e) m=math.type(m)=="integer" and m&0xffffffff or 0
                    if deep>1 then kinds[m]=(kinds[m] or 0)+1 end
                    local known for _,o in ipairs(seen) do known=known or h.same(o,e) end
                    if not known then seen[#seen+1]=e if r.b.cash[m] or not r.b.shell[m] and loose(e,b) then list[#list+1]=e end end
                    past=e if x and (x-a.x)*b[4]>0 then a={x=x+b[4]*0.004,y=a.y,z=a.z} end
                end
            end if n%2==0 then vh.wait(0) if h.now()~=r then return {} end end end
        end
        if not r.kinds then local t={} for m,n in pairs(kinds) do t[#t+1]=m.." x"..n end table.sort(t) r.kinds=true vh.log("Bank: in the open boxes: "..#list.." things to take away, seen "..table.concat(t,", ")) end
        return list
    end
    local function put(r,name,q) -- something at the vault door, in a thread
        local k=vh.find_model(name) local e=k and vh.spawn_object(k,{x=q.x,y=q.y,z=q.z},q.h)
        for _=1,3 do if e or not k or h.now()~=r then break end vh.wait(200) e=vh.spawn_object(k,{x=q.x,y=q.y,z=q.z},q.h) end -- the game can be slow to load it
        if not e then return end
        if h.now()~=r then h.drop(e) return end
        r.old[#r.old+1]={e=e} native("ENTITY::SET_ENTITY_HEADING",e,q.h) native("ENTITY::FREEZE_ENTITY_POSITION",e,true) if not q.solid then native("ENTITY::SET_ENTITY_COLLISION",e,false,false,false) end
        native("ENTITY::SET_ENTITY_COORDS_NO_OFFSET",e,{x=q.x,y=q.y,z=q.z},false,false,false,0.0)
        if q.scale then native("OBJECT::_0xCC3E4B57B7CE42AB",e,q.scale) end
        if q.flat then native("ENTITY::SET_ENTITY_ROTATION",e,{x=math.pi/2,y=0.0,z=q.h},2,true) end
        return e
    end
    local function clean(r,find) -- the game's own cash goes, so nobody picks it up. It only goes when it is made ours first. Never put copies there: those are loot again, for ever
        for _,e in ipairs((find or bundles)(r)) do -- one that was taken away before and lies there again: again
            if #r.pile>=B.most then return end
            for _,o in ipairs(r.pile) do if h.same(o,e) then r.again=(r.again or 0)+1 break end end
            r.pile[#r.pile+1]=e native("ENTITY::SET_ENTITY_AS_MISSION_ENTITY",e,true,true) h.delete(e)
        end
    end
    local INSIDE={["in"]=true,placing=true,bore=true,fuse=true,loot=true,taking=true} -- the money is still in there
    local function mind(r) -- in a thread, until the money is taken: our full trolley, and none of the game's cash
        if r.minding then return end r.minding=true
        h.guard(r,"cash",function()
            while h.now()==r and (INSIDE[r.step] or r.step=="escape") and #r.pile<B.most do
                if r.step~="taking" and far(at(me()),r.b.trolley)<(r.step=="escape" and 25 or 12) then -- on the way out as well: some came back (2026-12-23)
                    if not r.full and r.step~="escape" then r.full=put(r,r.b.cage.full,r.b.cage) end if h.now()~=r then return end
                    for _=1,4 do local n=#r.pile clean(r,bundles) if h.now()~=r then return end if #r.pile==n then break end end -- what lay underneath as well, at once
                    if r.step~="escape" and vh.ticks()-(r.walls or -99999)>6000 then local n=#r.pile clean(r,inside) if h.now()~=r then return end clean(r,boxes) r.walls=vh.ticks() if h.now()~=r then return end
                        if #r.pile>n then vh.log("Bank: "..#r.pile-n.." more out of the deposit boxes") end end
                    if #r.pile>0 and not r.told then r.told=true vh.log("Bank: "..#r.pile.." of the game's bundles taken away") end
                    if r.again and r.again~=r.said then r.said=r.again vh.log("Bank: "..r.again.." bundles were there again, "..#r.pile.." taken away") end
                end
                vh.wait(1000)
            end
        end)
    end
    local function opened(r)
        r.open,r.step,r.run=true,"loot",false r.shown=nil clear()
        h.delete(r.bit) r.bit=nil open(r.b.doors.vault) mind(r)
        vh.log("Bank: the vault is open")
    end
    local function bore(r) -- sets it up, or switches it on again
        r.step="placing"
        h.guard(r,"drill",function()
            h.grab(r.b.charge,function() if not r.bit then r.bit=put(r,"prop_am_ld_bank_drill_01a",r.b.drill) end end) if h.now()~=r then return end
            r.step,r.run,r.touch="bore",true,0 puff(r.b) vh.log(("Bank: the drill runs, %d%%"):format(math.floor(r.done*100)))
        end)
    end
    local function shield(r,now) -- close to the running drill: hands up against the smoke, until the player moves
        local who,p,d=me(),at(me()),r.b.drill
        local near=r.run and onFoot() and far(p,d)<1.9 and math.abs(p.z-r.b.z)<2.5 and not h.moves() and native("WEAPON::IS_PED_ARMED",who,7)~=true
        if near and not shy then for _,g in ipairs(r.foes) do if not K.dead(g) and far(at(g),p)<8 then near=false end end end
        if not near then
            r.near=nil if shy then vh.anim.stop(shy,SHY,"base",0.25) shy=nil end
        elseif not shy then
            r.near=r.near or now
            local head=native("ENTITY::GET_ENTITY_HEADING",who) local l=math.max(0.1,far(p,d))
            if now-r.near>500 and (-(d.x-p.x)*math.sin(head)+(d.y-p.y)*math.cos(head))/l>0.3 and vh.anim.play(who,SHY,"base",{loop=true,blend_in=0.3}) then shy=who end
        end
    end
    local function take(r) -- a few grabs, then the trolley is empty and the two bags are there
        r.step="taking"
        h.guard(r,"cash",function()
            local who=me() native("TASK::TASK_TURN_PED_TO_FACE_COORD",who,{x=r.b.trolley.x,y=r.b.trolley.y,z=r.b.trolley.z},600) vh.wait(600)
            for i=1,6 do
                if h.now()~=r then break end
                for _=1,20 do if vh.anim.play(who,GRAB[i%2+1],"base",{loop=true,blend_in=0.2}) then break end vh.wait(50) end
                vh.wait(900)
            end
            local bare=h.now()==r and put(r,r.b.cage.empty,r.b.cage) if bare then h.delete(r.full) r.full=nil end
            vh.anim.stop(who,GRAB[1],"base",0.25)
            if h.now()==r then clean(r) end
            if h.now()==r then kit.take(r) end
        end)
    end
    -- THE EXPLOSIVES
    local function charge(r)
        r.step="placing" mind(r) -- before the door is open: it takes a few seconds, and nobody should see it
        h.guard(r,"charge",function()
            h.grab(r.b.charge,function() r.bomb=put(r,"prop_am_cs_shapecharge_01a",r.b.charge) if not r.bomb and h.now()==r then error("no charge",0) end end)
            if h.now()==r then r.step,r.ends="fuse",vh.ticks()+B.fuse end
        end)
    end
    local function blow(r)
        r.ends=nil h.delete(r.bomb) r.bomb=nil
        native("FIRE::ADD_EXPLOSION",{x=r.b.charge.x,y=r.b.charge.y,z=r.b.charge.z},A.blast,A.power,true,false,0.6)
        B.caught(r,"the explosion") opened(r)
    end

    function B.look(r,p) -- four times a second
        if native("ENTITY::IS_ENTITY_DEAD",me())==true then return h.finish(r,"Heist failed: you died") end
        if r.help.ride and not r.riding and far(p,r.help.ride)<A.ride then kit.ride(r) end
        local s=r.b
        if r.step=="go" then
            if not r.building and far(p,s)<B.build then build(r) end
            if not A.fetch(r,p) then show(r,"front",spot(s.front)) end return
        end
        -- where the getaway car stands, for the checkpoint: near the bank, the last place they got out of it
        local car=r.ride if car and there(car) and not K.dead(car) and far(at(car),s)<200 and (not r.spot or not h.aboard(car)) then local q=at(car) r.spot={x=q.x,y=q.y,z=q.z-0.5,h=native("ENTITY::GET_ENTITY_HEADING",car)} end
        if r.step~="deliver" then
            unlocked(s,p)
            local v=s.doors.vault local wide,rest=math.abs(ratio(v)),vh.ticks()-(r.swung or 0)>4000
            if r.open then if wide<0.9 and rest then r.swung=vh.ticks() unlock(v) swing(v,v.open,free(r,v)) end -- it did not get there by itself
            elseif wide>0.05 then if rest then r.swung=vh.ticks() unlock(v) swing(v,0) end -- still open from before
            elseif v.mine then lock(v) end
        end
        sensor(r,p)
        peace(r.hush and not r.alarm and r.step~="deliver" and behind(s,p)) -- the loud way has its police anyway
        if not r.alarm and (INSIDE[r.step] or r.step=="escape") and far(p,s)<70 then K.look(r,p) if h.now()~=r then return end else r.seen=nil end
        if INSIDE[r.step] and far(p,s)>A.lost then return h.finish(r,"Heist failed: you left the money") end
        if r.step=="in" or r.step=="placing" or r.step=="bore" then
            hear(r)
            if r.run then
                off(r) local w=B.waves[r.wave+1] if w and r.done>=w then send(r) end
                if r.done>0.8 then mind(r) end
            end
            local n,g=living(r)
            if r.loud_ and r.alarm and n>0 then show(r,g,function() return vh.marker_add_for(g,"objective") end)
            elseif r.loud_ or behind(s,p) then show(r,"vault",spot(s.doors.vault))
            else local d=s.doors.staff if r.help.scout and far(p,s.doors.back)<far(p,d) then d=s.doors.back end show(r,d.name,spot(d)) end
        elseif r.step=="fuse" then show(r,"none")
        elseif r.step=="loot" then show(r,"money",spot(s.trolley))
        elseif r.step=="escape" and behind(s,p) and not kit.left(r) then show(r,"out",spot(s.doors.back))
        elseif r.step=="escape" or r.step=="deliver" then A.home(r,p) end
    end
    -- The body armor. The game's own armor needs a vest piece worn (checked 2026-12-23: every part stays at -1), so: it gives back a part of each hit until it is used up
    local function vest(r)
        local e=me() local hp=native("ENTITY::GET_ENTITY_HEALTH",e) or 0
        if native("ENTITY::IS_ENTITY_DEAD",e)==true or hp<=0 then r.hp=nil return end
        if r.hp and hp<r.hp then
            local back=math.min(r.vest,math.floor((r.hp-hp)*B.armor.part+0.5))
            if back>0 then r.vest=r.vest-back hp=hp+back native("ENTITY::SET_ENTITY_HEALTH",e,hp,e,false,false) end
            if r.vest<=0 then r.vest=nil vh.notify("Your body armor is used up.") vh.log("Bank: body armor used up") end
        end
        r.hp=hp
    end
    B.lamp={up=2.1,r=255,g=236,b=210,range=7.0,power=25.0}
    function B.frame(r)
        if r.vest then vest(r) end
        local now=vh.ticks() local gap=math.min(now-(r.then_ or now),500) r.then_=now
        shield(r,now)
        if r.open and B.lamp then local l,q=B.lamp,r.b.room -- the vault has no light of its own
            local p=at(me()) if math.abs(p.z-r.b.z)<3 and p.x>q[1]-4 and p.x<q[3]+4 and p.y>q[2]-4 and p.y<q[4]+4 then native("GRAPHICS::DRAW_LIGHT_WITH_RANGE",{x=(q[1]+q[3])/2,y=(q[2]+q[4])/2,z=r.b.z+l.up},l.r,l.g,l.b,l.range,l.power) end end
        if r.run then r.done=math.min(1,r.done+gap/(B.work*(r.help.tune and B.fast or 1))) if r.done>=1 then opened(r) end
        elseif r.step=="fuse" and r.ends and now>=r.ends then blow(r) end
        if not r.alarm and (INSIDE[r.step] or r.step=="escape") and K.heard() and far(at(me()),r.b)<B.gun and (r.loud_ or living(r)>0) then B.caught(r,"a shot was heard") end
    end
    function B.ask(r)
        if r.step=="deliver" then local t,go=A.ask(r) if t then return t,go end end
        if r.step=="go" or r.step=="placing" or r.step=="taking" or r.step=="handing" or not onFoot() then return end
        if (r.step=="in" or r.step=="bore" and not r.run) and by(r.b,r.b.doors.vault.out) then
            if r.loud_ then return "[E] Place the explosives",charge end
            return r.step=="bore" and "[E] Restart the drill" or "[E] Set up the drill",bore
        elseif r.step=="loot" and by(r.b,r.b.trolley.stand) and within({r.b.room},at(me())) then return "[E] Take the money",take
        elseif r.step=="escape" and by(r.b,r.b.doors.back.inn,2) and ratio(r.b.doors.back)<0.3 then return "[E] Open the back door",function() open(r.b.doors.back) end end
    end
    function B.hint(r)
        if r.trip then return "The police get here in "..math.max(0,math.ceil((r.trip-vh.ticks())/1000)) end
        if r.step=="fuse" and r.ends then return "It blows in "..math.max(0,math.ceil((r.ends-vh.ticks())/1000)) end
        if r.step=="bore" then return (r.run and "Drilling   " or "Stopped at   ")..math.floor(r.done*100).."%"..(r.run and next(r.coming) and not r.alarm and "   Guards are coming" or "") end
        if r.step~="in" then return end
        if r.loud_ then local n=living(r) return r.alarm and n>0 and n..(n==1 and " guard left" or " guards left") or nil end
    end
    -- THE TIPS on the left: each one once in a run, when it is of use, and not any more after a few runs. now: it can't wait for the one before
    local quiet=function(r) return not r.loud_ and not r.alarm end
    B.tips={
        {now=true,say="There is a motion sensor in the vault. Once you step in, you have 30 seconds to get away.",on=function(r) return quiet(r) and r.open and not r.tripped end},
        {now=true,say="The guard is going to look at a body. Take him down before he calls it in.",on=function(r) return quiet(r) and next(r.check) end},
        {now=true,say="Get out of sight before the guard is sure he saw you.",on=function(r) return quiet(r) and r.seen=="A guard sees you" end},
        {now=true,say="You dropped a bag. Without it, the buyer pays less.",on=function(r) return (r.step=="escape" or r.step=="deliver") and kit.left(r) end},
        {say="Guards can't see behind them. Sneak up and take them down from behind.",on=function(r) return quiet(r) and r.step=="in" and living(r)>0 end},
        {say="Guards notice a body when they get close to it. Move it if it lies in their way.",on=function(r) if quiet(r) and (r.step=="in" or r.step=="bore") then for _,g in ipairs(r.foes) do if there(g) and K.dead(g) then return true end end end end},
        {say="Guards can hear the drill. Hide nearby and wait for them to come.",on=function(r) return quiet(r) and r.step=="bore" and r.run end},
        {say="Don't let a guard get to the drill. He switches it off.",on=function(r) return r.step=="bore" and next(r.coming) end}}
    B.tell=9000 B.often=3 -- ms, runs
    function B.tip(r)
        local now=vh.ticks() local on=r.tip if on and now-on.at>=B.tell then r.tip,on=nil,nil end
        r.tipped=r.tipped or {}
        for i,t in ipairs(B.tips) do
            if on and (on.t.now or not t.now) then break end
            if not r.tipped[i] and (t.shown or 0)<B.often and t.on(r) then r.tipped[i]=true t.shown=(t.shown or 0)+1 on={t=t,at=now} r.tip=on break end
        end
        return on and on.t.say
    end
    function B.line(r)
        if r.step=="go" then return r.get and "Get in the getaway car" or "Go to the bank" end
        if r.seen and not r.alarm then return r.seen end
        if r.step=="in" then
            if r.loud_ then return living(r)>0 and "Clear the guards" or "Blow the vault open" end
            return behind(r.b,at(me())) and "Drill the vault open" or "Get to the back rooms"
        end
        if r.step=="bore" then return r.run and "Defend the drill" or "Restart the drill" elseif r.step=="fuse" then return "Get away from the vault" elseif r.step=="loot" then return "Take the money" end
        if r.step=="escape" and behind(r.b,at(me())) and not kit.left(r) then return "Get out through the back" end
        return A.line(r)
    end
    return B
end
