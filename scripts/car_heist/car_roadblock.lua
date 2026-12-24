-- The roadblock as a plan: drawn over the road in lines, so nobody takes it for the real cars.
return function(native,colour)
    local P={}
    local buf=vh.buffer(48)
    local base=((function(p) return p and (buf.set_entity and ((p+31)&~15)-8 or p) end)(tonumber((tostring(buf):match("(%x+)%s*$") or "0"),16)) or 0)+8
    local A=(base+15)&~15 local O=A-base
    local function seen(p) -- where on the screen, 0 to 1; nil when it is not on it
        if native("GRAPHICS::GET_SCREEN_COORD_FROM_WORLD_COORD",p,A,A+16)~=true then return end
        return buf:f32(O),buf:f32(O+16)
    end
    P.seen=seen
    local function line(a,b,w,c) -- in pieces, so that a line half out of view stays half
        local n=math.max(1,math.min(6,math.ceil(math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2)/1.5)))
        local lx,ly
        for i=0,n do
            local k=i/n
            local x,y=seen({x=a.x+(b.x-a.x)*k,y=a.y+(b.y-a.y)*k,z=a.z+(b.z-a.z)*k})
            if x and lx then vh.draw.line(lx,ly,x,y,w,c) end
            lx,ly=x,y
        end
    end
    -- side: across (to the right), on: ahead, up
    local function spot(s,side,on,up) return {x=s.x+math.cos(s.h)*side-math.sin(s.h)*on,y=s.y+math.sin(s.h)*side+math.cos(s.h)*on,z=s.z+(up or 0)} end
    local function car(s,c)
        local function ring(w,back,front,up)
            local t={spot(s,-w,back,up),spot(s,w,back,up),spot(s,w,front,up),spot(s,-w,front,up)}
            for i=1,4 do line(t[i],t[i%4+1],0.0028,c) end
            return t
        end
        local low,mid=ring(1.0,-2.9,2.9,0.35),ring(1.0,-2.9,2.9,1.05)
        local top=ring(0.8,-0.7,0.9,1.8)
        local foot={spot(s,-1.0,-0.9,1.05),spot(s,1.0,-0.9,1.05),spot(s,1.0,1.6,1.05),spot(s,-1.0,1.6,1.05)}
        for i=1,4 do line(low[i],mid[i],0.0028,c) line(foot[i],top[i],0.0028,c) end
    end
    -- cars: {x,y,z,h} each, hit: where they meet, on the road
    function P.draw(cars,hit)
        local blink=0.75+0.25*math.sin(vh.ticks()/350)
        local c=(colour<<8)|math.floor(255*blink)
        for _,s in ipairs(cars) do
            car(s,c)
            local dx,dy=hit.x-s.x,hit.y-s.y local l=math.sqrt(dx*dx+dy*dy)
            if l>1 then
                dx,dy=dx/l,dy/l
                local a={x=s.x+dx*math.min(3.2,l*0.5),y=s.y+dy*math.min(3.2,l*0.5),z=s.z+0.15}
                local b={x=hit.x-dx*0.9,y=hit.y-dy*0.9,z=hit.z+0.15}
                line(a,b,0.004,c)
                for _,w in ipairs({-0.6,0.6}) do line(b,{x=b.x-dx*0.9-dy*w,y=b.y-dy*0.9+dx*w,z=b.z},0.004,c) end
            end
        end
        for _,w in ipairs({-1,1}) do line({x=hit.x-0.7,y=hit.y-0.7*w,z=hit.z+0.15},{x=hit.x+0.7,y=hit.y+0.7*w,z=hit.z+0.15},0.005,0xFFFFFFFF) end
        local x,y=seen({x=hit.x,y=hit.y,z=hit.z+2.4})
        if x then vh.draw.text("THE PLAN",x,y,0.026,c,1) end
    end
    return P
end
