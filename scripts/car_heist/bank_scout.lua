-- A setup for the bank job, needed the quiet way: walk into the bank as a visitor and look at three things. No weapon in hand, no trouble.
-- h: the same helpers as the yard. V: the bank job, for the bank it is about (bank.lua holds all its places)
return function(h,Y,V)
    local O={time=15000,focus=6,away=60} -- ms to look at each, how many times faster with the game's Focus on, metres
    local native,me,at,far=h.native,h.me,h.at,h.far
    local function stars() return native("PLAYER::GET_PLAYER_WANTED_LEVEL",me()) or 0 end
    local function armed() return native("WEAPON::IS_PED_ARMED",me(),7)==true end -- 7: any kind, as in the older games
    -- The game's Focus: 1 is the one for looking around (seen in the game), 0 the one for aiming
    local function focused() return native("PLAYER::IS_SPECIAL_ABILITY_ACTIVE",me(),1)==true or native("PLAYER::IS_SPECIAL_ABILITY_ACTIVE",me(),0)==true end
    function O.start(free)
        local s=V.bank()
        local r={setup="scout",yard=true,mod=O,free=free,step="look",s=s,done={},foes={},old={},blacks={},alert={},health={}}
        vh.notify("Walk into the bank and look around. Keep your weapon away.")
        return r
    end
    local function next_(r) for i,q in ipairs(r.s.scout) do if (r.done[i] or 0)<O.time then return i,q end end end
    local function mark(r) -- the next thing to look at, or out of there
        local i,q=next_(r)
        if not i then r.step="leave" h.pin(r) return end
        if r.shown~=i then r.shown=i h.pin(r,function() return vh.marker_add(q,"objective") end) end
    end
    function O.look(r,p) -- four times a second
        if native("ENTITY::IS_ENTITY_DEAD",me())==true then return h.finish(r,"Setup failed: you died") end
        V.entry(p) -- also in the evening
        if r.step=="leave" then if far(p,r.s)>O.away and stars()==0 then h.finish(r,"Setup complete: Scout the bank") end return end
        local now=vh.ticks() local gap=math.min(now-(r.was or now),500) r.was=now
        r.now,r.armed=nil,nil
        if not r.shown then mark(r) end -- from the start, also in a car
        if stars()>0 or native("PED::IS_PED_IN_ANY_VEHICLE",me(),false,false,false)==true then return end
        for i,q in ipairs(r.s.scout) do -- in any order
            if (r.done[i] or 0)<O.time and far(p,q)<q.near and math.abs(p.z-q.z)<3 and native("CAM::IS_SPHERE_VISIBLE",{x=q.x,y=q.y,z=q.z},0.4)==true then
                if armed() then r.armed=true break end
                local on=focused() if on then r.focused=true
                elseif not r.focused and r.told~=i then r.told=i -- not the game's own icon: on the keyboard it names the keys of the two sticks, but each runner has its own key for Focus
                    vh.notify(vh.pad_on and vh.pad_on() and "Press both sticks in to focus and look around faster." or "Use Focus to look around faster.") end
                r.now=i r.done[i]=(r.done[i] or 0)+gap*(on and O.focus or 1)
                if r.done[i]>=O.time then vh.log("Scout: saw the "..q.name) end
                break
            end
        end
        mark(r)
    end
    function O.frame(r)
        if native("PED::IS_PED_SHOOTING",me())==true and far(at(me()),r.s)<50 then h.finish(r,"Setup failed: they know your face now") end
    end
    function O.ask() end
    function O.hint(r)
        if r.step~="look" then return end
        if r.armed then return "Put your weapon away" end
        if r.now then return ("Looking: %d%%"):format(math.min(99,math.floor(r.done[r.now]*100/O.time))) end
    end
    function O.line(r)
        if r.step=="leave" then return far(at(me()),r.s)>O.away and "Lose the police" or "Leave the bank" end
        if stars()>0 then return "Lose the police" end
        local _,q=next_(r) if not q then return "" end
        return far(at(me()),r.s)>80 and "Go to the bank" or "Look at the "..q.name
    end
    return O
end
