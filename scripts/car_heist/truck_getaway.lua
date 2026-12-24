-- A setup for the loud cash truck heist and the bank job, not needed: the getaway car. Any car the player likes, brought to the villa.
-- The heist starts there: they get in and drive it to the job (A.fetch in truck_loud.lua).
-- What is kept is the model, its parts (paint too), the plate and the place: V.place puts it back there on the day.
-- h: the same helpers as the yard, Y: the yard for Y.kit
return function(h,Y)
    local V={walk=12,see=55,own=30,size={w1=1.4,w2=2.7,l1=2.6,l2=7.2,high=3.4}} -- metres; see: never made nearer than this when it could be seen
    local K,native,me,there,at,far,aboard=Y.kit,h.native,h.me,h.there,h.at,h.far,h.aboard
    V.ours={stockade=true,mule=true,boxville=true} -- the trucks of the heists
    local buf=vh.buffer(64) local base=((function(p) return p and (buf.set_entity and ((p+31)&~15)-8 or p) end)(tonumber((tostring(buf):match("(%x+)%s*$") or "0"),16)) or 0)+8 local A=(base+15)&~15 -- the game wants 16 bytes
    local function stars() return native("PLAYER::GET_PLAYER_WANTED_LEVEL",me()) or 0 end
    local sizes={}
    local function size(key) -- width, length, height of a model, from the game
        if sizes[key]==nil then
            for i=0,28,4 do buf:set_u32(A-base+i,0) end
            local ok=pcall(native,"MISC::GET_MODEL_DIMENSIONS",key,A,A+16)
            local v={} if ok then for i=0,2 do v[i+1]=buf:f32(A-base+16+i*4)-buf:f32(A-base+i*4) end end
            sizes[key]=ok and v[1]>0 and v or false
        end
        return sizes[key]
    end
    local function mine() -- the car the player drives
        if native("PED::IS_PED_IN_ANY_VEHICLE",me(),false,false,false)~=true then return end
        local e=native("PED::GET_VEHICLE_PED_IS_USING",me(),false) if there(e) and aboard(e) then return e end
    end
    local function same_seat(e) return h.same(native("VEHICLE::GET_PED_IN_VEHICLE_SEAT",e,-1),me()) end
    function V.wrong(e) -- why this one can't be it, or nil
        local key=vh.model_key(e) local name=vh.model_name(key)
        if K.dead(e) then return "This one is wrecked" end
        if name and V.ours[name] then return "Use another car" end
        if native("PED::IS_PED_ON_ANY_BIKE",me())==true or native("VEHICLE::IS_THIS_MODEL_A_BOAT",key)==true or native("VEHICLE::IS_THIS_MODEL_A_TRAIN",key)==true then return "It has to be a car" end
        local d=size(key) if d then -- aircraft have no check of their own in this game: wings, tail or rotor make them too big
            if d[1]<V.size.w1 or d[2]<V.size.l1 then return "It has to be a car" end
            if d[1]>V.size.w2 or d[2]>V.size.l2 or d[3]>V.size.high then return "Too big, use a car" end
        end
        if not same_seat(e) then return "Get in the driver's seat" end
    end
    function V.bad(e) -- why it can't stay here, or nil
        local q=at(e)
        if native("ENTITY::IS_ENTITY_IN_WATER",e)==true then return "Not in the water" end
        if (native("INTERIOR::GET_INTERIOR_FROM_ENTITY",e) or 0)~=0 then return "Park it outside" end
        if native("ENTITY::GET_ENTITY_UPRIGHT_VALUE",e)<0.93 or not h.land(q) then return "Park it on flat ground" end
        -- At the kerb is fine. With road on both sides it stands in a lane
        local w=native("ENTITY::GET_ENTITY_HEADING",e) local cx,cy=math.cos(w),math.sin(w) local n=0
        for _,s in ipairs({-3.2,3.2}) do if native("PATHFIND::IS_POINT_ON_ROAD",{x=q.x+cx*s,y=q.y+cy*s,z=q.z},e)==true then n=n+1 end end
        if n==2 then return "Not in the middle of the road" end
        if far(q,V.near)>V.near.reach then return "Too far from the "..V.near.name end
    end
    function V.read(e) -- what the save needs to make the same car again
        local key=vh.model_key(e) local q=at(e)
        local parts,full=vh.vehicle_parts(e) local list
        if full and #parts<=400 then list={} for i,p in ipairs(parts) do list[i]=p&0xffffffff end end
        local function cut(n) return math.floor(n*1000+0.5)/1000 end
        local plate=vh.vehicle_plate and vh.vehicle_plate(e) or nil
        return {name=vh.model_name(key),key=("%016X"):format(key),parts=list,plate=type(plate)=="string" and plate or nil,x=cut(q.x),y=cut(q.y),z=cut(h.land(q) or q.z-0.5),h=cut(native("ENTITY::GET_ENTITY_HEADING",e))}
    end
    function V.valid(c) return type(c)=="table" and type(c.x)=="number" and type(c.y)=="number" and type(c.z)=="number" and type(c.h)=="number" and (type(c.key)=="string" and #c.key==16 and c.key:find("^%x+$")~=nil or type(c.name)=="string") end
    local function model(c) local k=c.name and vh.find_model(c.name) if k then return k end return type(c.key)=="string" and tonumber(c.key,16) or nil end
    -- done(car): called once with the table for the save
    -- near: {x,y,z,reach,name}: where it has to stand
    function V.start(free,done,near)
        V.near=near
        local r={setup="ride",yard=true,mod=V,free=free,done=done,step="find",s=near,foes={},site={},blacks={},alert={},health={}}
        vh.notify("Bring any car you like to the "..near.name..".")
        return r
    end
    function V.look(r,p) -- four times a second
        if native("ENTITY::IS_ENTITY_DEAD",me())==true then return h.finish(r,"Setup failed: you died") end
        if r.step=="find" then
            local e=mine() r.car=e r.why=e and V.wrong(e) or nil
            r.near=far(p,V.near)<=V.near.reach
            local goal=e and not r.why and not r.near
            if goal and not r.goal then r.goal=V.near h.pin(r,function() return vh.marker_add(V.near,"objective") end)
            elseif not goal and r.goal then r.goal=nil h.pin(r) end
            r.place=e and not r.why and r.near and V.bad(e) or nil
        elseif r.step=="walk" then
            if not there(r.car) or K.dead(r.car) then return h.finish(r,"Setup failed: the car was destroyed") end
            if aboard(r.car) then r.away=nil if far(at(r.car),r.saved)>2 then r.step="find" vh.log("Getaway car: moved again") end return end
            if far(at(r.car),r.saved)>4 then r.step="find" return end
            if far(p,at(r.car))>V.walk then
                vh.log(("Getaway car: %s at %.0f %.0f, %s parts"):format(r.saved.name or r.saved.key,r.saved.x,r.saved.y,r.saved.parts and #r.saved.parts or "no"))
                if r.done then r.done(r.saved) end
                h.finish(r,"Setup complete: Park the getaway car") -- the car itself is the player's: it is left alone
            end
        end
    end
    function V.frame() end
    local function leave(r)
        local e=r.car if not e or not there(e) then return end
        if V.wrong(e) or V.bad(e) then return end
        r.saved=V.read(e) r.step="walk" h.pin(r)
    end
    function V.ask(r)
        if r.step~="find" or not r.car or not aboard(r.car) then return end
        if r.why then return r.why end
        if not r.near then return end
        if stars()>0 then return "Lose the police first" end
        if (native("ENTITY::GET_ENTITY_SPEED",r.car) or 0)>0.6 then return "Stop to park the getaway car" end
        if r.place then return r.place end
        return "[E] Leave the getaway car here",leave
    end
    function V.line(r)
        if r.step=="walk" then return "Leave the car" end
        if not r.car or r.why then return "Get a getaway car" end
        if stars()>0 then return "Lose the police" end
        return r.near and "Park the getaway car" or "Drive to the "..V.near.name
    end
    -- On the day. In a thread: the car, and whether it is ours to clear away. nil and why when it can't stand there; nil,"wait" is never given,
    -- it waits by itself until the player can't see the place. on(): still wanted?
    function V.place(c,on)
        if not V.valid(c) then return nil,"nothing saved" end
        on=on or function() return true end
        local q={x=c.x+0.0,y=c.y+0.0,z=c.z+0.0}
        local fx,fy=-math.sin(c.h)*2.4,math.cos(c.h)*2.4
        while true do -- out of sight, or far enough off
            local d=far(at(me()),q)
            if c.now then break end -- back to the checkpoint: the screen is black
            if d>V.see and (d>150 or native("CAM::IS_SPHERE_VISIBLE",q,4.0)~=true) then break end
            if d>12 and h.villa and far(q,h.villa)<=h.villa.reach+10 then -- at the villa the player is close by, at the board: behind a wall is out of sight too
                local p=at(me()) if h.wall({x=p.x,y=p.y,z=p.z+0.7},{x=q.x,y=q.y,z=q.z+1.0}) and h.wall({x=p.x,y=p.y,z=p.z+0.7},{x=q.x,y=q.y,z=q.z+0.4}) or native("CAM::IS_SPHERE_VISIBLE",q,4.0)~=true then break end
            end
            vh.wait(500) if not on() then return nil,"over" end
        end
        local z for _=1,60 do z=h.land(q) if z then break end native("STREAMING::REQUEST_COLLISION_AT_COORD",q) vh.wait(0) if not on() then return nil,"over" end end
        if not z then return nil,"no ground" end
        local key=model(c) if not key then return nil,"no such model" end
        local a,b={x=q.x-fx,y=q.y-fy,z=z+0.9},{x=q.x+fx,y=q.y+fy,z=z+0.9}
        local was=h.sweep(a,b,0.8) if not on() then return nil,"over" end
        if was and vh.model_key(was)==key and not K.dead(was) and far(at(was),q)<2.5 and not there(native("VEHICLE::GET_PED_IN_VEHICLE_SEAT",was,-1)) then
            native("VEHICLE::SET_VEHICLE_DOORS_LOCKED",was,1) return was,false -- it never left
        end
        if not K.room(a,b) then return nil,"somebody is parked there" end
        if not on() then return nil,"over" end
        for try=1,2 do
            local e=vh.spawn_vehicle(key,{x=q.x,y=q.y,z=z+0.75},c.h+0.0) if not e then return nil,"no car" end
            if c.plate and vh.vehicle_plate_set then vh.vehicle_plate_set(e,c.plate) end -- only works right away
            if not on() then h.drop(e,true) return nil,"over" end
            native("PHYSICS::ACTIVATE_PHYSICS",e)
            if type(c.parts)=="table" and #c.parts>0 then
                local want,k={},0 for _,i in ipairs(c.parts) do want[i]=true end
                local function breathe() k=k+1 if k%6==0 then vh.wait(0) end return there(e) end
                for _,i in ipairs((vh.vehicle_parts(e))) do i=i&0xffffffff if not want[i] then vh.remove_part(e,i) if not breathe() then return nil,"gone" end end end
                vh.wait(100) if not there(e) then return nil,"gone" end
                local has={} for _,i in ipairs((vh.vehicle_parts(e))) do has[i&0xffffffff]=true end
                for _,i in ipairs(c.parts) do if not has[i] then vh.add_part(e,i) if not breathe() then return nil,"gone" end end end
            end
            vh.wait(1200)
            if not on() then h.drop(e,true) return nil,"over" end
            if there(e) and far(at(e),q)<1 and math.abs(at(e).z-z)<2 and native("ENTITY::GET_ENTITY_UPRIGHT_VALUE",e)>=0.93 then
                native("VEHICLE::SET_VEHICLE_DOORS_LOCKED",e,1) return e,true
            end
            h.delete(e) vh.wait(300) if not on() then return nil,"over" end
        end
        return nil,"it does not stand there"
    end
    -- The player's own car can come back with the street only when they get near, into the one made in V.place. In a thread:
    -- that car, or nil. e: ours, which the look passes through
    function V.twin(c,e)
        local key=model(c) if not key then return end
        local fx,fy=-math.sin(c.h)*3.2,math.cos(c.h)*3.2
        for _,up in ipairs({0.5,1.0}) do for _,s in ipairs({1,-1}) do
            local t=h.sweep({x=c.x-fx*s,y=c.y-fy*s,z=c.z+up},{x=c.x+fx*s,y=c.y+fy*s,z=c.z+up},1.3,e)
            if t and there(t) and not h.same(t,e) and vh.model_key(t)==key and not K.dead(t) and far(at(t),c)<8 and (not c.plate or vh.vehicle_plate and vh.vehicle_plate(t)==c.plate) then return t end
        end end
    end
    return V
end
