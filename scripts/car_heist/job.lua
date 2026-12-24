require("controller") -- first: prompts for the controller
local UI=require("hud") UI.markers("DM_GOAL_HEIST")
-- The car heist of Dirty Money: the quiet and the loud one and its setups, each a mission of its own.
-- All of it starts on the planning board (events heist:go, heist:stop, heist:state). U (J.key) held calls off what runs.
-- It looks like a Dirty Money job: what to do now in the bar at the top, E in the box below, results as notes.
-- Must: steal a tow truck and hide it in a yard, take a high-vis from a work site. Optional: a buyer (pays more), a tow order (the gate is free).
-- The heist: cut the cameras, pay off the receptionist, get the truck from the yard, past the guard at the gate, load the car behind a fade,
-- take it to the buyer (or a fence), then destroy the truck.
-- The money is real dirty money: Dirty Money (hardmode_stash) keeps what is paid and set up, takes the cost and pays out.
-- J is global on purpose: the console can tune it ("lua @car_heist J.start('thrax')", "J.setup('papers')").
J={key="U",shop={x=-1617.2,y=-1884.7,z=4.3},floor={x=-1618.30,y=-1891.34,z=4.9,h=2.32},bay={x=-1592,y=-1893,z=4.8},near=9,
    box={x=-1592.9,y=-1884.29,z=5.3,h=3.34},front={x=-1592.75,y=-1885.03,z=4.9}, -- the camera box on the back wall, and where to stand
    desk={x=-1607.7,y=-1886,z=5.3,h=1.57},counter={x=-1610.3,y=-1886,z=5.0},      -- she stands there, you stand here
    cut=5000,bribe=3000,
    hang={x=-0.45,y=-2.80,z=0.84},sites={900,1600},drop={1000,1800},clear=120, -- the vest on the pickup's tailgate; how far off a site is; how far to get away
    yard={x=-1752,y=-1808,z=4.2},hide=10,                    -- behind the warehouse: the tow truck waits here for the heist
    -- the way into the back lot: the hut and the guard on the driver's side, the arm that lets you in, the one that stays shut
    gate={stop={x=-1577,y=-1908.5,z=4.1},near=5,pay=4000,z=4.05,hut={x=-1582.2,y=-1901.5},arm={x=-1579.7,y=-1903.4},out={x=-1574.1,y=-1903.4},man={x=-1580.5,y=-1904.6,h=-1.57}},
    extra=1.25,wreck=0.8} -- what a buyer pays more; the least a favour car may be worth (1 is like new)
-- The setups in the order U shows them. must: no heist without it
J.setups={{id="truck",title="Steal a tow truck",must=true},{id="outfits",title="Get the outfits",must=true},
    {id="papers",title="Get the paperwork"},{id="buyer",title="Find a buyer"}}
-- And those of the loud way
J.louds={{id="spray",title="Set up the Pay n Spray",must=true},{id="block",title="Block the roads",must=true},{id="gang",title="Pay off a gang"},{id="guard",title="Help the buyer"}}
J.ready={} for _,t in ipairs({J.setups,J.louds}) do for _,x in ipairs(t) do J.ready[x.id]=false end end
-- J.parked: where the tow truck stands: x, y, z, h. J.paid: the setup cost is paid
local function bank() local ok,m=pcall(vh.import,"hardmode_stash") return ok and m and m.heist_state and m or nil end
-- The cash truck. J.cash: its way, while it is the heist that is paid for. J.marks: its finished setups, J.getaway: the car, all from the save
J.isTruck={yard=true,tail=true,keys=true,tracker=true,suits=true,bombs=true,ride=true,cop=true}
J.need={quiet={{"yard","Steal the black truck first."},{"tail","Tail the bank truck first."}},loud={{"suits","Get the outfits first."},{"bombs","Get the explosives first."}}}
J.quiets={yard=true,tail=true,keys=true,tracker=true} -- the others are loud
J.takes={136,160} -- thousands: from, to. The cash truck, quiet and loud alike, different each time
function J.free() return J.keys and not J.real and true or false end -- the test keys, not the board
J.marks,J.helped={},{} -- J.helped: what helps the next run. In free tests the ones done since the game started
local tell
local function sync() -- what Dirty Money's save says
    local b=bank() local ok,s if b then ok,s=pcall(b.heist_state) end
    if not ok or type(s)~="table" then J.paid,J.way,J.cash,J.vault=false,nil,nil,nil return false end
    for _,x in ipairs(J.setups) do J.ready[x.id]=s[x.id]==true end
    J.parked=type(s.parked)=="table" and s.parked.h and s.parked or nil
    if not J.parked then J.ready.truck=false end
    J.cash=s.paid==true and s.job=="truck" and (s.way or "quiet") or nil J.marks={}
    J.plan=J.cash and type(s.plan)=="table" and s.plan or nil J.last=type(s.last)=="table" and s.last or nil -- route and hiding place: of this heist, and of the one before
    if J.cash then
        for id in pairs(J.isTruck) do J.marks[id]=s[id]==true or nil end
        J.getaway=type(s.car)=="table" and s.car or nil if not J.getaway then J.marks.ride=nil end
        if J.old then J.carry(b) end
    end
    J.vault=s.paid==true and s.job=="bank" and (s.way or "quiet") or nil -- the bank job
    if J.vault then
        for id in pairs(J.isBank) do J.marks[id]=s[id]==true or nil end
        J.dash=type(s.car)=="table" and s.car or nil if not J.dash then J.marks.dash=nil end
    end
    J.paid=s.paid==true and not J.cash and not J.vault J.way=J.paid and (s.way or "quiet") or nil
    -- J.road: the roadblock where the player put it, J.spray: the Pay n Spray they picked
    local g=s.road J.road=type(g)=="table" and type(g.parts)=="table" and #g.parts==2 and g.edge and g.h and g or nil
    g=s.shop J.spray=type(g)=="table" and g.x and g.y and g.z and g or nil
    J.ready.spray,J.ready.block,J.ready.gang,J.ready.guard=J.spray~=nil,J.road~=nil,s.gang==true,s.guard==true
    J.ready.cars=s.cars==true -- the cars and drivers of the roadblock
    return true
end
local function ready(name,on,place)
    J.ready[name]=on
    local b=bank() if b then local ok,why=pcall(b.heist_mark,name,on,place or name=="truck" and J.parked or nil) if not ok then vh.log("Car heist: not saved: "..tostring(why)) end end
    tell()
end
-- The high-vis pieces, <variant><item>: HeistOutfit.asi puts one over the player's own clothes. By model: Lucia, Jason.
-- A piece is only there while somebody near wears it, so "from" is made for a moment, out of sight
J.vests={["6B13B6B43F959856"]={from="s_f_x_aa_parkingattendant_00","12340f8241242bbf","12340f82827963e3"},
    ["FBF1DAE41545B75D"]={from="s_m_x_aa_sanitationworker_00","12340f82b7c5501d","12340f82930170da"}}
-- The outfits of the loud heists: suit, gloves, shoes, (his) glasses, mask up. If a piece is refused: only suit, gloves and mask
J.looks={["6B13B6B43F959856"]={"44e21c9077da5ffb,4c281f72cfec6b4a,44e21c90af3b792a,ebfd59b5196f5a4f","44e21c9077da5ffb,4c281f72cfec6b4a,ebfd59b5196f5a4f"},
    ["FBF1DAE41545B75D"]={"44e21c907354430c,30f6ae8bbe0ca13f,44e21c90b4c7e277,44e21c90fcdebb38,ebfd59b575549c46","44e21c907354430c,30f6ae8bbe0ca13f,ebfd59b575549c46"}}

-- armor, helmet and gloves over the own clothes, then the suits
J.heavy={["6B13B6B43F959856"]={"05c36e72249d1f28,44e21c90e088ad64,44e21c90af3b792a,4c281f72cfec6b4a,44e21c90aa9decef,44e21c909e66f1b5","4c281f72cfec6b4a,44e21c90aa9decef,44e21c909e66f1b5"},
    ["FBF1DAE41545B75D"]={"dd6cf7ccbc75e802,44e21c901b3b55d9,44e21c90b4c7e277,30f6ae8bbe0ca13f,44e21c902a434c52,44e21c905c471e32","30f6ae8bbe0ca13f,44e21c902a434c52,44e21c905c471e32"}}
for who,list in pairs(J.heavy) do for _,i in ipairs(J.looks[who]) do list[#list+1]=i end end
-- y, z: where the car sits on the flat bed. pay: around this, a little different each time
-- z: measured, the top of the bed (0.213) and how high each stands on its wheels
J.cars={
    {name="emerus",title="EMERUS",pay=240000,y=-1.35,z=0.49},
    {name="thrax",title="THRAX",pay=210000,y=-1.30,z=0.52},
    {name="zorrusso",title="ZORRUSSO",pay=185000,y=-1.30,z=0.76},
    {name="furia",title="FURIA",pay=165000,y=-1.30,z=0.55},
    {name="vitello",title="VITELLO",pay=145000,y=-1.35,z=0.54},
    {name="tempesta",title="TEMPESTA",pay=120000,y=-1.25,z=0.53},
}
local native=vh.native
local function me() return native("PLAYER::PLAYER_PED_ID") end
local function there(e) return e and native("ENTITY::DOES_ENTITY_EXIST",e)==true end
local function at(e) return native("ENTITY::GET_ENTITY_COORDS",e,true) end
local function far(a,b) return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2) end
local function dollars(n) return "$"..tostring(n):reverse():gsub("(%d%d%d)","%1,"):reverse():gsub("^,","") end
local function aboard(e) return there(e) and native("PED::IS_PED_IN_VEHICLE",me(),e,false,false,false)==true end
local function delete(e)
    if not there(e) then return end
    local ref=vh.buffer(16)
    local a,b=tostring(e):gsub("0[xX]",""):match("(%x+)%W+(%x+)%W*$")
    if not a or #a>16 or #b>16 then return end
    a,b=("0"):rep(16-#a)..a,("0"):rep(16-#b)..b
    for i,s in ipairs({a,b}) do ref:set_u32(i*8-8,tonumber(s:sub(9),16)) ref:set_u32(i*8-4,tonumber(s:sub(1,8),16)) end
    native("ENTITY::DELETE_ENTITY",ref)
end

local run,last
function tell() vh.emit("heist:state",J.with{outfits=J.ready.outfits,truck=J.ready.truck,papers=J.ready.papers,buyer=J.ready.buyer,spray=J.ready.spray,block=J.ready.block,gang=J.ready.gang,guard=J.ready.guard,way=J.way,running=run and (run.setup or run.job or run.road and (run.paint and "spray" or "block") or "heist") or ""}) end
local left={} -- vehicles of a job that is over: they go once the player is away from them
local function pin(r,make) if r.pin then vh.marker_remove(r.pin) end r.pin=make and make() or nil end
-- A setup of the cash truck is done: into the save when it was paid for on the board, else only remembered
local function keep(r,text)
    local id=r.setup if J.isBank[id] then return J.stash(r,text) end if not J.isTruck[id] or not tostring(text):find("^Setup complete") then return end
    if not r.board then J.helped[id]=id~="ride" or J.getaway or nil if id=="ride" then J.tried.ride=J.T.at end return end
    J.marks[id]=true
    local b=bank() local ok,yes=false if b then ok,yes=pcall(b.heist_mark,id,true,id=="ride" and J.getaway or nil) end
    vh.log("Cash truck: "..id.." done, saved: "..tostring(ok and yes))
end
function J.with(t) -- what the board hears, with the cash truck's own
    if J.cash then t.job,t.way="truck",J.cash for id in pairs(J.isTruck) do t[id]=J.marks[id]==true end end
    t.bank=J.bank_open==true
    if J.vault then t.job,t.way="bank",J.vault for id in pairs(J.isBank) do t[id]=J.marks[id]==true end end
    if t.running=="swap" or t.running=="ambush" or t.running=="bank" then t.running="heist" end
    return t
end
-- Setups done before they were on the board: those of the way that is paid for go into its save, once
do local ok,t=pcall(function() return vh.json.decode(vh.read_file("truck-setups.json")) end) J.old=ok and type(t)=="table" and next(t) and t or nil end
function J.carry(b)
    local n=0
    for id in pairs(J.isTruck) do if J.old[id]==true and (J.quiets[id]==true)==(J.cash=="quiet") then
        local ok,yes=true,true if not J.marks[id] and id~="ride" then ok,yes=pcall(b.heist_mark,id,true) end
        if ok and yes then J.old[id]=nil n=n+1 if id~="ride" then J.marks[id]=true end end
    end end
    if n==0 then return end
    pcall(vh.write_file,"truck-setups.json",next(J.old) and vh.json.encode(J.old) or "{}") vh.log("Cash truck: "..n.." finished setups moved to the save")
    if not next(J.old) then J.old=nil end
end
local function finish(r,text,quiet)
    if run~=r then return end
    keep(r,text)
    pin(r) run=nil tell()
    J.retry=r.setup=="bank" and r.reached and tostring(text):find("^Heist failed") and vh.ticks()+120000 or nil -- Alt+R still works for a moment
    if J.retry then J.reset.way,J.reset.board,J.reset.car=r.way,r.board,J.parkedAt(r) end
    for _,k in ipairs({"car","truck","box","girl"}) do if r[k] and r.setup~="ride" and r.setup~="dash" then left[#left+1]={e=r[k],drives=k=="car" or k=="truck"} end end
    for _,x in ipairs(r.site or {}) do left[#left+1]=x end r.site=nil
    for _,x in ipairs(r.old or {}) do left[#left+1]=x end r.old=nil
    for _,b in ipairs(r.bags or {}) do pcall(delete,b) end r.bags=nil -- they hang on the player: never far enough away to be cleared with the rest
    if r.fav then left[#left+1]={e=r.fav,drives=true} end
    for _,g in ipairs(r.foes or {}) do left[#left+1]={e=g} end r.foes=nil
    for _,t in ipairs({r.crew or {},r.block or {}}) do for _,g in ipairs(t) do left[#left+1]={e=g} end end r.block,r.crew={},{}
    if r.loud then J.L.over(r) end
    if not quiet then vh.notify(text) end vh.log("Car heist: "..text)
end
local function guard(r,name,f) -- a thread that may wait; a fault ends the job, not the mod
    vh.after(0,function()
        local ok,why=pcall(f)
        if not ok then vh.log("Car heist: "..name.." stopped: "..tostring(why)) finish(r,"Something went wrong. Heist called off.") end
    end)
end

-- The nearest road spot 25 to 90 m from the player
local buf=vh.buffer(96)
local base=((function(p) return p and (buf.set_entity and ((p+31)&~15)-8 or p) end)(tonumber((tostring(buf):match("(%x+)%s*$") or "0"),16)) or 0)+8
local A=(base+15)&~15 -- the game wants addresses on 16 bytes
local function road(p)
    local best
    for a=0,330,30 do
        for _,d in ipairs({35,55,75}) do
            local q={x=p.x+math.cos(math.rad(a))*d,y=p.y+math.sin(math.rad(a))*d,z=p.z}
            if native("PATHFIND::GET_CLOSEST_VEHICLE_NODE_WITH_HEADING",q,A,A+32,1,3.0,false)==true then
                local s={x=buf:f32(A-base),y=buf:f32(A-base+4),z=buf:f32(A-base+8),h=buf:f32(A-base+32)}
                s.d=far(s,p)
                if s.d>25 and s.d<90 and math.abs(s.z-p.z)<12 and (not best or s.d<best.d) then best=s end
            end
        end
        vh.wait(0)
    end
    return best
end

-- The mule comes with different backs: this gives it the plain flat bed, part by part
local bed={}
for x in (vh.read_file("flat-parts.txt") or ""):gmatch("%x+") do bed[#bed+1]=tonumber(x,16) end
local function flat(truck)
    local want={} for _,i in ipairs(bed) do want[i]=true end
    local k=0
    local function breathe() k=k+1 if k%6==0 then vh.wait(0) end end
    for _,i in ipairs((vh.vehicle_parts(truck)) or {}) do i=i&0xffffffff if not want[i] then vh.remove_part(truck,i) breathe() end end
    vh.wait(100)
    if not there(truck) then return end
    local has={} for _,i in ipairs((vh.vehicle_parts(truck)) or {}) do has[i&0xffffffff]=true end
    for _,i in ipairs(bed) do if not has[i] then vh.add_part(truck,i) breathe() end end
end

local function pick(name)
    local from={}
    for _,c in ipairs(J.cars) do if name and c.name==name or not name and c~=last then from[#from+1]=c end end
    return from[math.random(#from)]
end
local function can() for _,x in ipairs(J.setups) do if x.must and not J.ready[x.id] then return x end end end -- the first must that is missing
function J.start(name)
    if run then return end
    local x=can() if x then return J.setup(x.id) end
    local c=pick(name) if not c then return end
    last=c
    run={c=c,step="cams",spent=0,pay=math.floor(c.pay*(J.ready.buyer and J.extra or 1)*(0.88+math.random()*0.24)/1000+0.5)*1000}
    pin(run,function() return vh.marker_add(J.front,"objective") end) tell()
end
-- The truck from the setup, where it was left. It is only made once the player is near: there the ground is loaded
local standing -- the stolen one, while it still stands there
local function fetch(r)
    r.step="fetch" pin(r,function() return vh.marker_add(J.parked,"objective") end)
end
local function bring(r)
    if r.bringing then return end
    r.bringing=true
    guard(r,"truck",function()
        local q=J.parked
        if there(standing) and native("ENTITY::IS_ENTITY_DEAD",standing)~=true and far(at(standing),q)<30 then
            r.truck=standing for i=#left,1,-1 do if left[i].e==standing then table.remove(left,i) end end
        else
            local key=vh.find_model("mule")
            q=J.room(q) if run~=r then return end
            r.truck=key and vh.spawn_vehicle(key,{x=q.x,y=q.y,z=q.z+0.3},q.h)
            if not r.truck then return finish(r,"Heist failed: no tow truck") end
            if run~=r then left[#left+1]={e=r.truck,drives=true} return end
            vh.wait(700)
            if there(r.truck) then flat(r.truck) native("VEHICLE::SET_VEHICLE_DOORS_LOCKED",r.truck,1) end
        end
        standing=nil
        if run~=r then return end
        r.step="truck" pin(r,function() return vh.marker_add_for(r.truck,"objective") end)
    end)
end
J.keys=vh.read_file("test-keys.txt") and {PAGEUP="next",PAGEDOWN="loud",DELETE="test"} or nil -- only with this file in the folder: not in the release
function J.stop() if run then finish(run,(run.setup and run.setup~="swap" and run.setup~="ambush" and run.setup~="bank" or run.road) and "Setup called off." or "Heist called off.") end end

-- The game's own car on the round carpet, found from above. nil while the showroom is not loaded
local rbuf=vh.buffer(160)
local rbase=((function(p) return p and (rbuf.set_entity and ((p+31)&~15)-8 or p) end)(tonumber((tostring(rbuf):match("(%x+)%s*$") or "0"),16)) or 0)+8
local R=(rbase+15)&~15
local function onCarpet()
    local f=J.floor
    for i=0,152,4 do rbuf:set_u32(i,0) end
    local h=native("SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE",{x=f.x,y=f.y,z=6.6},{x=f.x,y=f.y,z=3.5},511,me(),7)
    native("SHAPETEST::GET_SHAPE_TEST_RESULT",h,R,R+16,R+32,R+48,false)
    local e=rbuf:entity(R-rbase+48)
    if there(e) and far(at(e),f)<1 then return e end
end
local hidden={} -- the game's cars we took off the carpet: back once the player is away
local function hide(e,on)
    if not there(e) then return end
    native("ENTITY::SET_ENTITY_VISIBLE",e,not on)
    native("ENTITY::FREEZE_ENTITY_POSITION",e,on) -- it would sink into the ground
    native("ENTITY::SET_ENTITY_COLLISION",e,not on,not on,false)
    native("VEHICLE::SET_VEHICLE_IS_CONSIDERED_BY_PLAYER",e,not on) -- or the game may offer this one to get in, in place of ours
end
-- Ours takes its place, once the player is near
local function show(r)
    if r.car or r.showing then return end
    local old=onCarpet()
    if far(at(me()),J.shop)<40 then r.tries=(r.tries or 0)+1 end -- from further off it may not be loaded at all
    if not old and (r.tries or 0)<20 then return end -- 5 s for the showroom to load
    r.showing=true
    guard(r,"showroom",function()
        local key=vh.find_model(r.c.name) local f=J.floor
        if old then hide(old,true) hidden[#hidden+1]=old end
        local car=key and vh.spawn_vehicle(key,{x=f.x,y=f.y,z=f.z},f.h)
        r.showing=nil
        if not car then return finish(r,"Heist failed: no car") end
        r.car=car
        if run~=r then left[#left+1]={e=car,drives=true} return end
        native("VEHICLE::SET_VEHICLE_DOORS_LOCKED",car,2)
    end)
end

local function clip(ped,dict) -- asks until the game has it, 3 s at most
    for _=1,60 do
        if not there(ped) then return end
        if vh.anim.play(ped,dict,"base",{loop=true}) then return true end
        vh.wait(50)
    end
end
local HANDS="ambient@scenarios@prop@generator@repair@male_a@average@base"
local WAITS="ambient@scenarios@stand@wait@female_a@average@base"
local function scene(r)
    if r.box or r.setting then return end
    r.setting=true
    guard(r,"scene",function()
        local b,d=J.box,J.desk
        local key=vh.find_model("prop_am_electricbox_01a")
        local box=key and vh.spawn_object(key,{x=b.x,y=b.y,z=b.z},b.h)
        if not box then return finish(r,"Heist failed: no camera box") end
        r.box=box
        native("ENTITY::FREEZE_ENTITY_POSITION",box,true)
        native("ENTITY::SET_ENTITY_HEADING",box,b.h)
        native("ENTITY::SET_ENTITY_COORDS_NO_OFFSET",box,{x=b.x,y=b.y,z=b.z},false,false,false,0.0)
        key=vh.find_model("s_f_x_aa_officeworkersecurityreception_00")
        local girl=key and vh.spawn_ped(key,{x=d.x,y=d.y,z=d.z},d.h)
        if not girl then return finish(r,"Heist failed: no receptionist") end
        r.girl=girl
        if run~=r then left[#left+1]={e=box} left[#left+1]={e=girl} return end
        native("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS",girl,true)
        vh.wait(300) clip(girl,WAITS)
    end)
end
-- The game's own staff at the desk, and its own car if it comes back: out of sight
local function same(a,b) return a and b and tostring(a)==tostring(b) end
local function sweep(r)
    if r.sweeping or r.swept and vh.ticks()-r.swept<1500 then return end
    r.sweeping=true
    guard(r,"desk",function()
        for y=-1888.25,-1884,0.25 do
            if run~=r then break end
            for i=0,152,4 do rbuf:set_u32(i,0) end
            local h=native("SHAPETEST::START_SHAPE_TEST_CAPSULE",{x=-1609.2,y=y,z=5.75},{x=-1605.5,y=y,z=5.75},0.15,12,me(),7)
            for _=1,20 do if native("SHAPETEST::GET_SHAPE_TEST_RESULT",h,R,R+16,R+32,R+48,false)~=1 then break end vh.wait(0) end
            local e=rbuf:entity(R-rbase+48)
            if there(e) and native("ENTITY::IS_ENTITY_A_PED",e)==true and not same(e,r.girl) and not same(e,me()) and far(at(e),J.desk)<3 then
                hide(e,true) hidden[#hidden+1]=e
            end
        end
        local old=onCarpet()
        if r.car and old and not same(old,r.car) and not r.on then hide(old,true) hidden[#hidden+1]=old end
        r.sweeping,r.swept=nil,vh.ticks()
    end)
end

local function face(e,p) local q=at(e) native("ENTITY::SET_ENTITY_HEADING",e,math.atan(-(p.x-q.x),p.y-q.y)) end
-- A quick reach with the right hand. The game's clip is one pose: in, a moment there, out. "taken" runs with the hand on it
local REACH="ambient@scenarios@carry@pickup@drink@onbar@%s_a@average@base"
local function grab(p,taken)
    local who=me()
    local dict=REACH:format(vh.model_key(who)==0xFBF1DAE41545B75D and "male" or "female")
    face(who,p)
    for _=1,20 do if vh.anim.request(dict) then break end vh.wait(50) end
    local on=vh.anim.play(who,dict,"base",{loop=true,blend_in=0.2})
    vh.wait(350)
    local ok,why=pcall(taken)
    vh.wait(200)
    if on then vh.anim.stop(who,dict,"base",0.25) end
    if not ok then error(why,0) end
end
local function cut(r)
    r.step="cutting"
    guard(r,"cameras",function()
        local who=me()
        local ok,why=pcall(function()
            face(who,J.box) clip(who,HANDS)
            local from=vh.ticks()
            while run==r and vh.ticks()-from<J.cut do
                r.done=(vh.ticks()-from)/J.cut
                if far(at(who),J.front)>2.2 or native("ENTITY::IS_ENTITY_DEAD",who)==true then r.left=true break end
                vh.wait(50)
            end
        end)
        vh.anim.stop(who,HANDS,"base",0.25) r.done=nil
        if not ok then error(why,0) end
        if run~=r then return end
        if r.left then r.left=nil r.step="cams" return end
        r.step="desk" pin(r,function() return vh.marker_add(J.counter,"objective") end)
    end)
end
local function bribe(r)
    r.step="bribing"
    guard(r,"bribe",function()
        pin(r) grab(J.desk,function() end) vh.wait(900) -- the money goes over the desk
        if run~=r then return end
        r.spent=r.spent+J.bribe fetch(r)
    end)
end

-- The work site fits any road: a pickup at the kerb with a vest on its tailgate, cones behind it, two workers in front.
-- All places are measured from a road spot: "side" metres to the right of it, "on" metres up the road.
local function spot(s,side,on) return {x=s.x+math.cos(s.h)*side-math.sin(s.h)*on,y=s.y+math.sin(s.h)*side+math.cos(s.h)*on,z=s.z} end
local function ray(a,b,mask)
    for i=0,152,4 do rbuf:set_u32(i,0) end
    local h=native("SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE",a,b,mask or 511,me(),7)
    native("SHAPETEST::GET_SHAPE_TEST_RESULT",h,R,R+16,R+32,R+48,false)
    if rbuf:u32(R-rbase)~=0 then return rbuf:f32(R-rbase+24) end
end
local function ground(q) return ray({x=q.x,y=q.y,z=q.z+2.5},{x=q.x,y=q.y,z=q.z-3}) end
-- Where the asphalt ends on the right, when there is flat open ground beside it. nil at walls, bridges, ditches
local function kerb(s,on)
    local edge,last=nil,ground(spot(s,0,on))
    if not last then return end
    for i=1,40 do
        local side=i*0.5 local q=spot(s,side,on) q.z=last
        local z=ground(q)
        if not z or math.abs(z-last)>0.25 then return end
        q.z=z last=z
        if not edge then if native("PATHFIND::IS_POINT_ON_ROAD",q,me())~=true then edge=side end
        elseif side>=edge+2.5 then
            for x=edge+0.5,edge+7,0.5 do q=spot(s,x,on) q.z=last if native("PATHFIND::IS_POINT_ON_ROAD",q,me())==true then return end end -- a median, not a kerb
            return edge,z
        end
    end
end
-- Does anything stand between two places? Swept with a ball of that radius, so that a thin post is not missed
local function thick(s,x1,on1,x2,on2,radius,up,but)
    local a,b=spot(s,x1,on1),spot(s,x2,on2) a.z,b.z=(ground(a) or a.z)+up,(ground(b) or b.z)+up
    for i=0,152,4 do rbuf:set_u32(i,0) end
    local h=native("SHAPETEST::START_SHAPE_TEST_CAPSULE",a,b,radius,511,but or me(),7)
    local state for _=1,30 do state=native("SHAPETEST::GET_SHAPE_TEST_RESULT",h,R,R+16,R+32,R+48,false) if state~=1 then break end vh.wait(0) end
    return state~=2 or rbuf:u32(R-rbase)~=0 -- no answer counts as something
end
-- Room for the pickup, its whole width and height, with some to spare
local PICKUP,TRUCK={half=3.4,r=1.2,out=0.75},{half=4.4,r=1.35,out=1.0} -- half its length, its radius, how far off the edge
local function open(s,side,size,but) return not thick(s,side,-size.half,side,size.half,size.r,size.r+0.55,but) end
local STATIONS={-10,-5,0,4,7}
local function fits(s,size)
    local low,high
    for _,on in ipairs(STATIONS) do
        local e=kerb(s,on) if not e then return end
        low,high=math.min(low or e,e),math.max(high or e,e)
        if high-low>1 then return end -- a corner or a side street
        vh.wait(0)
    end
    local side=high+size.out -- the car: its road side wheels on the edge
    if not open(s,side,size) or thick(s,side-0.2,5.4,side+0.6,6.6,0.45,1.1) or thick(s,high+0.1,-9,side,-5,0.35,0.9) then return end
    return side,high
end
local function node(q)
    if native("PATHFIND::GET_CLOSEST_VEHICLE_NODE_WITH_HEADING",q,A,A+32,1,3.0,false)~=true then return end
    return {x=buf:f32(A-base),y=buf:f32(A-base+4),z=buf:f32(A-base+8),h=buf:f32(A-base+32)}
end
-- A road some way off, for the marker. Near it the exact spot is looked for: there the ground is loaded
-- Can you drive from there to the showroom? Some islands have roads but no bridge (the work truck stood on one)
local function linked(q)
    local ok,yes=pcall(function()
        local id=native("PATHFIND::_SIMULATED_ROUTE_CREATE",q,J.front)
        local t=vh.ticks()
        while native("PATHFIND::SIMULATED_ROUTE_IS_LOADED",id)~=true and vh.ticks()-t<2500 do vh.wait(0) end -- about half a second
        local found=native("PATHFIND::_SIMULATED_ROUTE_EXISTS",id)==true and native("PATHFIND::SIMULATED_ROUTE_GET_ETA",id)>0
        native("PATHFIND::_SIMULATED_ROUTE_DELETE",id)
        return found
    end)
    if not ok then vh.log("Car heist: no route check: "..tostring(yes)) return true end
    if not yes then vh.log(("Car heist: no way to drive from %.0f %.0f, looking on"):format(q.x,q.y)) end
    return yes
end
local function area(p,near,most)
    local cut=0 -- places without a way out; after three in a row it looks further away
    for i=1,240 do
        local a,d=math.random()*2*math.pi,near+math.random()*(most-near)
        local s=node({x=p.x+math.cos(a)*d,y=p.y+math.sin(a)*d,z=p.z})
        if s and far(s,p)>near*0.7 and far(s,p)<most*1.3 and math.abs(s.z-p.z)<25 then
            if linked(s) then return s end
            cut=cut+1
            if cut%3==0 then near,most=near+500,most+700 end
            if cut>=12 then return end
        end
        if i%6==0 then vh.wait(0) end
    end
end
local function search(r,c,size)
    local seen={}
    for d=0,75,15 do for a=0,d==0 and 0 or 315,45 do
        if run~=r then return end
        local s=node({x=c.x+math.cos(math.rad(a))*d,y=c.y+math.sin(math.rad(a))*d,z=c.z})
        local key=s and math.floor(s.x/4)..","..math.floor(s.y/4)
        if s and not seen[key] then
            seen[key]=true
            local away=far(s,at(me()))
            for _,b in ipairs(r.bad or {}) do if far(b,s)<12 then away=0 end end
            if away>35 and away<110 then
                local side,edge=fits(s,size) -- the way the traffic goes; the other side of the road has spots of its own
                if side then return s,side,edge end
            end
        end
        vh.wait(0)
    end end
end
local function again(r) -- this place is no good: all of it away, and another one
    for _,x in ipairs(r.site or {}) do delete(x.e) end
    r.bad=r.bad or {} r.bad[#r.bad+1]=r.at
    r.site,r.goal,r.pickup,r.looking=nil,nil,nil,nil
    pin(r,function() return vh.marker_add(r.area,"objective") end)
end
-- What stands at the kerb, by setup. car: its model, drives: it is for the player. dress: what is around it, gives back what to go to
local STAND,CELL="ambient@scenarios@stand@wait@male_a@average@base","ambient@scenarios@stand@cellphone@male_a@average@base"
local KIND={}
KIND.outfits={car="bison",size=PICKUP,dress=function(r,s,side,edge,car,keep,put)
    put("prop_am_roadcone_01a",edge+0.1,-9) put("prop_am_roadcone_01a",edge-0.4,-6.8,0.7)
    put("prop_am_roadcone_01a",side-1.5,-4.6,0.3) put("prop_am_roadcone_01a",side-1.5,4,1.1)
    put("prop_am_toolbox_01a",side+1.5,-2.6,1.4)
    for i,m in ipairs({"s_f_x_aa_parkingattendant_00","s_m_x_aa_sanitationworker_00"}) do keep.ped(m,side-0.9+i*0.7,5.4,i==1 and -0.7 or 0.6) end
    local k,q=vh.find_model("prop_am_safety_vest_hung_01a"),at(car)
    local v=k and there(car) and keep.one(vh.spawn_object(k,{x=q.x,y=q.y,z=q.z+3},s.h))
    if not v then return end
    native("ENTITY::ATTACH_ENTITY_TO_ENTITY",v,car,0,{x=J.hang.x,y=J.hang.y,z=J.hang.z},{x=0,y=0,z=0},false,false,false,false,2)
    native("ENTITY::SET_ENTITY_COLLISION",v,false,false,false)
    return v
end}
KIND.truck={car="mule",size=TRUCK,drives=true,dress=function(r,s,side,edge,car,keep,put)
    put("prop_am_roadcone_01a",edge-0.2,-7.6,0.4)
    r.man=keep.ped("s_m_x_aa_towtruckdriver_00",side+0.6,6.6,0.9,CELL)
    return car
end}
KIND.papers={car="bison",size=PICKUP,dress=function(r,s,side,edge,car,keep,put)
    put("prop_am_roadcone_01a",side-1.5,-4.6,0.3) put("prop_am_toolbox_01a",side+1.4,-2.8,1.4)
    r.man=keep.ped("s_m_x_aa_towtruckdriver_00",side+0.4,6.2,0.35,STAND)
    -- flat on the bonnet, the paper up
    local k,q=vh.find_model("prop_am_clipboard_01a"),at(car)
    local c=k and r.man and keep.one(vh.spawn_object(k,{x=q.x,y=q.y,z=q.z+3},s.h))
    if not c then return end
    native("ENTITY::ATTACH_ENTITY_TO_ENTITY",c,car,0,{x=0.5,y=1.85,z=0.765},{x=-1.65,y=0,z=0},false,false,false,false,2)
    native("ENTITY::SET_ENTITY_COLLISION",c,false,false,false)
    return c
end}
KIND.buyer={car="carbonizzare",size=PICKUP,dress=function(r,s,side,edge,car,keep)
    r.man=keep.ped("a_m_x_aa_wealthyoldmoney_mixed_mixed_high_00",side+0.2,5.4,2.6,STAND)
    return r.man
end}
KIND.fence={car="buffalo",size=PICKUP,dress=function(r,s,side,edge,car,keep)
    r.man=keep.ped("s_m_x_aa_genmechanic_00",side+0.2,5.4,2.6,STAND)
    return r.man
end}
KIND.spray={car="boxville",size=TRUCK,drives=true,dress=function(r,s,side,edge,car,keep,put) -- the work truck for the Pay n Spray
    put("prop_am_roadcone_01a",edge-0.2,-7.6,0.4) put("prop_am_toolbox_01a",side+1.7,-3.4,1.4)
    r.man=keep.ped("s_m_x_aa_genmechanic_00",side+0.6,6.6,0.9,CELL)
    return car
end}
KIND.rams={car="bison",size={half=7.5,r=1.2,out=0.75},drives=true,dress=function(r,s,side,edge,car,keep) -- the two cars of the roadblock
    local q=spot(s,side,-6.6) q.z=(ground(q) or q.z)+0.75
    local k=vh.find_model("bison") local other=keep.one(k and vh.spawn_vehicle(k,q,s.h),true)
    if not other then return end
    native("VEHICLE::SET_VEHICLE_DOORS_LOCKED",other,2) native("PHYSICS::ACTIVATE_PHYSICS",other) vh.wait(1200)
    if not there(other) or far(at(other),q)>0.5 or native("ENTITY::GET_ENTITY_UPRIGHT_VALUE",other)<0.95 then return false end
    r.other,r.man=other,keep.ped(J.L.driver,side+0.2,5.0,2.6,STAND) -- in front of the first one: beside the second he ended up on its roof
    return r.man and car
end}
KIND.mate={car="buffalo",size=PICKUP,dress=function(r,s,side,edge,car,keep)
    r.man=keep.ped(J.L.driver,side+0.2,5.4,2.6,CELL)
    return r.man
end}
KIND.gang={car="buccaneer",size=PICKUP,dress=function(r,s,side,edge,car,keep)
    r.man=keep.ped("g_m_m_"..r.gang.."_00",side+0.2,5.4,2.6,STAND) keep.ped("g_m_m_"..r.gang.."_00",side+1.2,4.6,1.9,CELL)
    return r.man
end}
KIND.guard=KIND.buyer
KIND.cop={car="stanier",size=PICKUP,dress=function(r,s,side,edge,car,keep) -- the dirty cop, by his own car
    r.man=keep.ped("s_m_m_dirtycops_00",side+0.2,5.4,2.6,STAND)
    return r.man
end}
KIND.proof={car="primo",size=PICKUP,drives=true,dress=function(_,_,_,_,car) return car end} -- the evidence he wants gone
KIND.favour={car="coquette",size=PICKUP,drives=true,dress=function(_,_,_,_,car) return car end}
KIND.drill={car="bison",size=PICKUP,dress=function(r,s,side,edge,car,keep,put) -- the crew with the drill for the bank's vault
    put("prop_am_roadcone_01a",edge-0.2,-7.6,0.4) put("prop_am_roadcone_01a",side-1.5,-4.6,0.3) put("prop_am_toolbox_01a",side+1.5,-0.6,1.4)
    r.man=keep.ped("s_m_x_aa_sanitationworker_00",side+0.4,6.2,0.35,STAND)
    local d=r.man and put("prop_am_ld_bank_drill_01a",side+1.6,-2.4,0.5)
    if d then native("ENTITY::SET_ENTITY_COLLISION",d,false,false,false) native("ENTITY::FREEZE_ENTITY_POSITION",d,true) end
    return d
end}
local function build(r,s,side,edge)
    local kind=KIND[r.kind]
    r.at=s
    r.site={} vh.log(("Car heist: %s site at %.1f %.1f %.1f heading %.2f side %.2f"):format(r.kind,s.x,s.y,s.z,s.h,side))
    local keep={}
    function keep.one(e,drives) if e then local x={e=e,drives=drives} if run==r then r.site[#r.site+1]=x else left[#left+1]=x end end return e end
    function keep.ped(m,x,on,turn,pose)
        local k,w=vh.find_model(m),spot(s,x,on) w.z=(ground(w) or w.z)+1
        w=keep.one(k and vh.spawn_ped(k,w,s.h+turn))
        if w then native("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS",w,true) if pose then vh.wait(200) clip(w,pose) end end
        return w
    end
    local function put(name,x,on,turn)
        local k,q=vh.find_model(name),spot(s,x,on) q.z=(ground(q) or q.z)+0.05
        return keep.one(k and vh.spawn_object(k,q,s.h+(turn or 0)))
    end
    local q=spot(s,side,0) q.z=(ground(q) or q.z)+0.75
    local k=vh.find_model(kind.car)
    local car=keep.one(k and vh.spawn_vehicle(k,q,s.h),true)
    if not car then return finish(r,"Heist failed: no car") end
    native("VEHICLE::SET_VEHICLE_DOORS_LOCKED",car,2) native("PHYSICS::ACTIVATE_PHYSICS",car)
    if kind.car=="mule" then vh.wait(700) if there(car) then flat(car) end end
    vh.wait(1200)
    if run~=r then return end
    local stands=there(car) and far(at(car),q)<=0.5 and native("ENTITY::GET_ENTITY_UPRIGHT_VALUE",car)>=0.95
    if not stands and r.home then delete(car) -- something is parked there by now: the buyer waits without his own car
    elseif not stands then vh.log("Car heist: the car did not stand well there") return again(r) end
    if not stands then
    elseif kind.drives then native("VEHICLE::SET_VEHICLE_DOORS_LOCKED",car,1)
    else native("ENTITY::FREEZE_ENTITY_POSITION",car,true) end -- it stays put, whatever drives into it
    local goal=kind.dress(r,s,side,edge,car,keep,put)
    if run~=r then return end
    if goal==false then vh.log("Car heist: the second car did not stand well there") return again(r) end
    if not goal then return finish(r,"Setup failed: nobody there") end
    r.goal,r.pickup,r.s,r.side,r.edge=goal,car,s,side,edge
    pin(r,function() return vh.marker_add_for(goal==r.man and goal or car,"objective") end)
end
-- Posts may only be there once the player is closer: the same look again at 60 and at 40 m
local function recheck(r)
    if r.kind=="rams" then return end -- it would take the second car for one in the way
    local d=far(at(me()),r.s)
    local want=d<40 and 2 or d<60 and 1 or 0
    if (r.checked or 0)>=want or r.checking then return end
    r.checking=true
    guard(r,"second look",function()
        -- under 35 m it stays: it would vanish before their eyes
        local fine=open(r.s,r.side,KIND[r.kind].size,r.pickup)
        r.checking=nil
        if run~=r or r.step~="find" and r.step~="deliver" and r.step~="bring" then return end
        if fine or far(at(me()),r.s)<35 then r.checked=want return end
        vh.log(("Car heist: something stands in the car, seen from %.0f m"):format(d))
        r.checked=nil again(r)
    end)
end
local function site(r)
    if r.goal then if r.home then return end return recheck(r) end
    if r.looking or r.site then return end
    r.looking=true
    guard(r,"work site",function()
        if r.home then return build(r,r.home.s,r.home.side,r.home.edge) end -- back at a place we know
        local s,side,edge=search(r,r.area,KIND[r.kind].size)
        if run~=r then return end
        if s then return build(r,s,side,edge) end
        -- no room on these streets: another one a little further
        r.moves=(r.moves or 0)+1
        vh.log("Car heist: no room near "..math.floor(r.area.x).." "..math.floor(r.area.y))
        local n=r.moves<8 and area(at(me()),120,260)
        if not n and (r.step=="deliver" or r.step=="bring") then n=area(at(me()),300,700) r.moves=0 end -- the job is not lost over this
        if not n then return finish(r,"Setup failed: no good place found") end
        r.area=n pin(r,function() return vh.marker_add(n,"objective") end)
        r.looking=nil
    end)
end
function J.setup(name,near) -- near: a place for it, for tests
    if run or not KIND[name] or J.ready[name]~=false then return end
    local r={setup=name,kind=name,step="find"} run=r tell()
    guard(r,"setup",function()
        local s=near or area(at(me()),J.sites[1],J.sites[2])
        if run~=r then return end
        if not s then return finish(r,"Setup failed: no road found") end
        r.area=s pin(r,function() return vh.marker_add(s,"objective") end)
    end)
end
local function done(r) ready(r.setup,true) local t for _,x in ipairs(J.setups) do if x.id==r.setup then t=x.title end end finish(r,"Setup complete: "..t) end
local function call(r) -- somebody saw it
    if (native("PLAYER::GET_PLAYER_WANTED_LEVEL",me()) or 0)<1 then native("PLAYER::VI_RAISE_PLAYER_WANTED_LEVEL",me(),1) end
end
local function take(r)
    r.step="taking"
    guard(r,"high-vis",function()
        r.from=at(me())
        grab(there(r.goal) and at(r.goal) or at(r.pickup),function() delete(r.goal) r.goal=nil end)
        if run~=r then return end
        r.step="clear" pin(r)
    end)
end
-- The tow driver: keeps an eye on his pickup, then turns away or strolls off on the phone. He sees whoever is in front of him
local function sees(r)
    local m,p=at(r.man),at(me()) local h=native("ENTITY::GET_ENTITY_HEADING",r.man)
    local d=far(m,p) if d<0.5 then return true end
    return d<14 and (-(p.x-m.x)*math.sin(h)+(p.y-m.y)*math.cos(h))/d>0.35 -- some 70 degrees to each side
end
local function watch(r)
    if r.watching or not r.man then return end
    r.watching=true
    vh.after(0,function()
        local ok,why=pcall(function()
            local man,s=r.man,r.s
            local function on() return run==r and r.step=="find" and there(man) and native("ENTITY::IS_ENTITY_DEAD",man)~=true end
            local function hold(ms) local from=vh.ticks() while on() and vh.ticks()-from<ms do r.sees=sees(r) vh.wait(50) end return on() end
            local function turn(q) native("TASK::TASK_TURN_PED_TO_FACE_COORD",man,q,2500) return hold(1500+math.random(0,500)) end
            local function walk(q)
                native("TASK::TASK_GO_TO_COORD_ANY_MEANS",man,q,1.0,nil,false,0,0.0)
                for _=1,14 do if not hold(400) then return end if far(at(man),q)<0.7 then break end end
                return on()
            end
            local post,away=at(man),false
            while on() do
                if away then
                    if math.random()<0.5 then -- off for a phone call
                        local q=spot(s,r.side+0.8+math.random()*1.2,9+math.random()*2) q.z=post.z
                        if not walk(q) then return end
                        clip(man,CELL) if not hold(math.random(3500,8000)) then return end
                        if not walk(post) then return end
                    else -- looks down the road
                        local a=s.h+(math.random()-0.5)*1.6
                        if not turn({x=post.x-math.sin(a)*8,y=post.y+math.cos(a)*8,z=post.z}) then return end
                        clip(man,math.random()<0.5 and CELL or STAND) if not hold(math.random(3500,8000)) then return end
                    end
                else
                    if r.pickup and not turn(at(r.pickup)) then return end
                    clip(man,STAND) if not hold(math.random(2500,6500)) then return end
                end
                away=not away
            end
        end)
        r.watching,r.sees=nil,nil
        if not ok then vh.log("Car heist: the driver stopped: "..tostring(why)) end
    end)
end
local function lift(r)
    local seen=r.sees
    r.step="taking"
    guard(r,"paperwork",function()
        r.from=at(me())
        grab(at(r.goal),function() delete(r.goal) r.goal=nil end)
        if run~=r then return end
        r.step="clear" pin(r)
        if seen then call(r) vh.notify("The driver saw you. Lose the police.") end
    end)
end
local function talk(r)
    r.step="talking"
    guard(r,"buyer",function()
        pin(r) face(me(),at(r.man)) face(r.man,at(me()))
        vh.wait(1500) if run~=r then return end
        local s=area(at(me()),J.sites[1],J.sites[2])
        if run~=r then return end
        if not s then return finish(r,"Setup failed: no road found") end
        -- the buyer waits here: his things go once the player is away, and stand here again on the way back
        r.meet={s=r.s,side=r.side,edge=r.edge} r.old=r.site
        r.site,r.goal,r.pickup,r.man,r.looking,r.checked,r.moves,r.bad=nil,nil,nil,nil,nil,nil,nil,nil
        r.kind,r.step,r.area="favour","find",s
        pin(r,function() return vh.marker_add(s,"objective") end)
    end)
end
local function part(r,what) -- drop things of this job: gone once the player is away
    for _,x in ipairs(what or {}) do left[#left+1]=x end
end
local function worth(e) return tonumber((native("VEHICLE::GET_VEHICLE_BODY_HEALTH",e))) or 1 end
local function hand(r)
    r.step="out" pin(r)
    native("VEHICLE::SET_VEHICLE_ENGINE_ON",r.fav,false,true,true)
end
local function leave(r)
    local q=at(r.truck)
    J.parked={x=q.x,y=q.y,z=q.z,h=native("ENTITY::GET_ENTITY_HEADING",r.truck)}
    r.step="walk" pin(r)
end
-- One look, four times a second, at a setup that runs
local function setups(r,p)
    if r.yard then return (r.mod or J.Y).look(r,p) end
    if r.step=="find" and r.area and far(p,r.area)<105 then site(r) end
    if r.old and r.meet and far(p,r.meet.s)>150 then part(r,r.old) r.old=nil end
    if r.step=="clear" then
        if far(p,r.from)>J.clear and (native("PLAYER::GET_PLAYER_WANTED_LEVEL",me()) or 0)==0 then
            done(r)
        end
    elseif r.setup=="truck" then
        local t=r.truck
        if t and (not there(t) or native("ENTITY::IS_ENTITY_DEAD",t)==true) then return finish(r,"Setup failed: the tow truck was destroyed") end
        if r.step=="find" and r.goal and aboard(r.pickup) then
            r.truck=r.pickup for i=#r.site,1,-1 do if r.site[i].e==r.truck then table.remove(r.site,i) end end
            r.step,r.since="lose",vh.ticks() pin(r) call(r)
            vh.notify("The driver called the police.")
        elseif r.step=="lose" and vh.ticks()-r.since>3000 and (native("PLAYER::GET_PLAYER_WANTED_LEVEL",me()) or 0)==0 then
            r.step,r.on="park",nil
        elseif r.step=="walk" and not aboard(t) and far(p,at(t))>20 then
            standing=t done(r)
        end
        if r.step=="park" then
            local on=aboard(t)
            if on~=r.on then r.on=on pin(r,function() if on then return vh.marker_add(J.yard,"objective") end return vh.marker_add_for(t,"objective") end) end
        end
    elseif r.setup=="buyer" and r.meet then
        local f=r.fav
        if f then
            if not there(f) or native("ENTITY::IS_ENTITY_DEAD",f)==true or r.step~="out" and worth(f)<J.wreck then return finish(r,"Setup failed: the buyer's car was wrecked") end
        end
        if r.step=="find" and r.goal and aboard(r.pickup) then
            r.fav=r.pickup for i=#r.site,1,-1 do if r.site[i].e==r.fav then table.remove(r.site,i) end end
            part(r,r.site) if r.old then part(r,r.old) r.old=nil end
            r.site,r.goal,r.pickup,r.looking=nil,nil,nil,nil r.kind,r.home,r.step="buyer",r.meet,"back"
            r.on=nil
        elseif r.step=="out" and not aboard(f) then
            native("VEHICLE::SET_VEHICLE_DOORS_LOCKED",f,2) native("VEHICLE::SET_VEHICLE_UNDRIVEABLE",f,true) -- it is his now
            return done(r) end
        if r.goal and (r.step=="find" or r.step=="back") and not (there(r.goal) and (r.step=="find" or native("ENTITY::IS_ENTITY_DEAD",r.goal)~=true)) then return finish(r,"Setup failed: the buyer is gone") end
        if r.step=="back" then
            -- his things from before may still be there: made again only when they are gone
            if far(p,r.meet.s)<85 and not r.goal then
                local still for _,x in ipairs(left) do if there(x.e) and far(at(x.e),r.meet.s)<15 then still=true delete(x.e) end end
                if not still then site(r) end
            end
            local on=aboard(f)
            if on~=r.on or r.shown~=r.goal then r.on,r.shown=on,r.goal pin(r,function() if on then return vh.marker_add(r.meet.s,"objective") end return vh.marker_add_for(f,"objective") end) end
        end
    end
    if r.setup=="papers" and r.step=="find" and r.goal then watch(r) end
end

-- Clothes: asks the plugin and waits for its answer. nil when there is no plugin
local answer
vh.on("heist:outfit:done",function(_,v) answer=v end)
local lost
local function outfit(op,items)
    local a,b=tostring(me()):gsub("0[xX]",""):match("(%x+)%W+(%x+)%W*$")
    if not a then return end
    answer=nil vh.emit("heist:outfit",{op=op,to=a..":"..b,items=items})
    local from=vh.ticks()
    while vh.ticks()-from<12000 do vh.wait(50) if answer and answer.op==op then return answer.ok==true end end
end
local worn,busy=true,nil -- worn: the vest is on, or may be: a reload in the middle of a job, off with it
-- Another mod or a shop took a piece off: the plugin has put the own clothes back already. Not tried again in this heist
vh.on("heist:outfit:lost",function(_,v) lost=true if not busy then worn=nil end vh.log("Car heist: something took the outfit off, own clothes back: "..tostring(v and v.ok)) end)
local function undress()
    busy=true
    vh.after(0,function()
        local ok,r=pcall(outfit,"back")
        if ok and r~=false then worn=nil else vh.log("Car heist: the high-vis is not off yet") vh.wait(3000) end
        busy=nil
    end)
end
local function suitUp(r) -- the whole outfit, for a run with r.suited
    r.dressed,busy,lost=true,true,nil
    vh.after(0,function()
        local ok,why=pcall(function()
            local list=(r.suited=="heavy" and J.heavy or J.looks)[string.format("%016X",vh.model_key(me()))]
            if not list then return vh.log("Car heist: no outfit for this character") end
            local on
            for n,i in ipairs(list) do worn=true on=outfit("wear",i) if on~=false then if n>1 then vh.log("Car heist: outfit "..n.." of "..#list) end break end end
            if on~=true then worn=nil vh.notify("The outfit didn't go on. You keep your own clothes.") end
            if lost then worn=nil end
            vh.log("Car heist: outfit on: "..tostring(on))
        end)
        if not ok then vh.log("Car heist: outfit stopped: "..tostring(why)) end
        busy=nil
    end)
end
local function dress(r)
    r.dressed,busy=true,true
    vh.after(0,function()
        local helper
        local ok,why=pcall(function()
            local list=J.vests[string.format("%016X",vh.model_key(me()))]
            if not list then return vh.log("Car heist: no high-vis for this character") end
            local p,k=at(me()),vh.find_model(list.from)
            helper=k and vh.spawn_ped(k,{x=p.x,y=p.y,z=p.z-6},0.0)
            if helper then
                native("ENTITY::FREEZE_ENTITY_POSITION",helper,true)
                native("ENTITY::SET_ENTITY_VISIBLE",helper,false) native("ENTITY::SET_ENTITY_COLLISION",helper,false,false,false)
            end
            vh.wait(1200)
            local on
            for _,i in ipairs(list) do worn=true on=outfit("wear",i) if on~=false then break end end
            if on~=true then worn=nil vh.log("Car heist: the high-vis did not go on") end
        end)
        if helper then delete(helper) end
        if not ok then vh.log("Car heist: high-vis stopped: "..tostring(why)) end
        busy=nil
    end)
end

-- The gate to the back lot
local function post(r)
    if r.post then return end
    r.post=true
    guard(r,"gate",function()
        local g=J.gate r.site=r.site or {}
        local function keep(e) if e then local x={e=e} if run==r then r.site[#r.site+1]=x else left[#left+1]=x end end return e end
        local function put(name,q,h)
            local k=vh.find_model(name) local z=ground({x=q.x,y=q.y,z=g.z}) or g.z
            local e=keep(k and vh.spawn_object(k,{x=q.x,y=q.y,z=z},h))
            if not e then error("no "..name,0) end
            native("ENTITY::FREEZE_ENTITY_POSITION",e,true) native("ENTITY::SET_ENTITY_HEADING",e,h)
            native("ENTITY::SET_ENTITY_COORDS_NO_OFFSET",e,{x=q.x,y=q.y,z=z},false,false,false,0.0)
            return e
        end
        put("prop_am_barrier_hut_01a",g.hut,0) put("prop_am_barrier_mechanical_03c",g.out,0)
        r.arm=put("prop_am_barrier_mechanical_03b",g.arm,0)
        local k=vh.find_model("s_m_x_aa_securityguard_00")
        r.man=keep(k and vh.spawn_ped(k,{x=g.man.x,y=g.man.y,z=(ground({x=g.man.x,y=g.man.y,z=g.z}) or g.z)+1},g.man.h))
        if not r.man then error("no guard",0) end
        native("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS",r.man,true)
        vh.wait(300) clip(r.man,"ambient@scenarios@stand@guard@unarmed@male_a@average@base")
    end)
end
local function pass(r)
    r.step="passing"
    guard(r,"guard",function()
        pin(r)
        if not J.ready.papers then r.spent=r.spent+J.gate.pay end
        vh.wait(1200)
        for i=1,45 do -- the arm swings in, away from the truck
            if not there(r.arm) then break end
            local k=i/45 native("ENTITY::SET_ENTITY_HEADING",r.arm,k*k*(3-2*k)*math.pi/2) vh.wait(30)
        end
        if run~=r then return end
        r.step="drive" pin(r,function() return vh.marker_add(J.bay,"objective") end)
    end)
end

local dark -- the fade: when it started, how long it stays black
local CAB=1.44 -- the back wall of the truck's cab, metres in front of its middle
-- How far forward the car on the bed reaches, measured with rays from the front. They go through the truck the player sits in
local function nose(r)
    local function w(y,z) return native("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS",r.truck,{x=0,y=y,z=z}) end
    local o,f=w(0,0),w(1,0) local best
    for z=0.4,1.0,0.1 do
        for i=0,152,4 do rbuf:set_u32(i,0) end
        local h=native("SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE",w(3.6,z),w(-2,z),2,me(),7)
        native("SHAPETEST::GET_SHAPE_TEST_RESULT",h,R,R+16,R+32,R+48,false)
        if rbuf:u32(R-rbase)~=0 and same(rbuf:entity(R-rbase+48),r.car) then
            local y=(rbuf:f32(R-rbase+16)-o.x)*(f.x-o.x)+(rbuf:f32(R-rbase+20)-o.y)*(f.y-o.y)
            if not best or y>best then best=y end
        end
    end
    return best
end
local function load(r)
    r.step="loading"
    dark={at=vh.ticks(),out=600,hold=2200,back=800} -- drawn by us
    guard(r,"loading",function()
        native("ENTITY::FREEZE_ENTITY_POSITION",r.truck,true)
        vh.wait(900) -- it is black now
        if run==r and there(r.car) and there(r.truck) then
            native("ENTITY::FREEZE_ENTITY_POSITION",r.car,false)
            local function seat(y) native("ENTITY::ATTACH_ENTITY_TO_ENTITY",r.car,r.truck,0,{x=0,y=y,z=r.c.z},{x=0,y=0,z=0},false,false,false,false,2) end
            seat(r.c.y) r.on=true
            vh.wait(200)
            local n=there(r.car) and there(r.truck) and nose(r)
            if n and n>CAB-0.8 and n<CAB+1.2 then seat(r.c.y+CAB-0.15-n) end -- its nose just behind the cab
        end
        vh.wait(1900)
        if there(r.truck) then native("ENTITY::FREEZE_ENTITY_POSITION",r.truck,false) end
        if run~=r then return end
        if not r.on then return finish(r,"Heist failed: the car is gone") end
        r.old=r.site r.site,r.goal,r.pickup,r.looking,r.checked,r.moves,r.bad,r.man=nil,nil,nil,nil,nil,nil,nil,nil
        r.kind=J.ready.buyer and "buyer" or "fence"
        local s=area(at(me()),J.drop[1],J.drop[2]) or area(at(me()),300,900)
        if run~=r then return end
        if not s then return finish(r,"Heist failed: no road found") end
        r.area,r.step=s,"deliver" pin(r,function() return vh.marker_add(s,"objective") end)
    end)
end

local function deliver(r)
    r.step="handing"
    dark={at=vh.ticks(),out=600,hold=1800,back=800}
    guard(r,"delivery",function()
        pin(r) native("ENTITY::FREEZE_ENTITY_POSITION",r.truck,true)
        vh.wait(900) -- it is black now
        if there(r.car) then native("ENTITY::DETACH_ENTITY",r.car,true,true) delete(r.car) end r.car=nil
        vh.wait(1300)
        if there(r.truck) then native("ENTITY::FREEZE_ENTITY_POSITION",r.truck,false) end
        if run==r then r.step="burn" end
    end)
end
local loud=require("car_loud")({native=native,me=me,there=there,at=at,far=far,aboard=aboard,dollars=dollars,pin=pin,finish=finish,guard=guard,
    show=show,site=site,area=area,clip=clip,ground=ground,
    call=call,sites=J.sites,face=face,won=function(r) J.won(r) end,
    vanish=function(e) hide(e,true) end,
    land=function(q) return ray({x=q.x,y=q.y,z=q.z+2.5},{x=q.x,y=q.y,z=q.z-3},1) end, -- the ground itself, never a car on it
    wall=function(a,b) return ray(a,b,17)~=nil end,worth=worth,shop=J.shop,floor=J.floor,
    ontop=function(r) -- the showroom's own car, when it came after ours: it lands on the roof
        local old=onCarpet()
        if not old or same(old,r.car) then return end
        for _,e in ipairs(hidden) do if same(e,old) then return end end -- done already
        hide(old,true) hidden[#hidden+1]=old native("VEHICLE::SET_VEHICLE_FIXED",r.car)
        vh.log("Car heist: the showroom's own car was on ours")
    end,aligned=A,node=node,same=same,hide=function(e) hide(e,true) hidden[#hidden+1]=e end,
    sweep=function(a,b,wide) -- the first car on the way from a to b
        for i=0,152,4 do rbuf:set_u32(i,0) end
        local t=native("SHAPETEST::START_SHAPE_TEST_CAPSULE",a,b,wide or 0.7,2,me(),7)
        for _=1,20 do if native("SHAPETEST::GET_SHAPE_TEST_RESULT",t,R,R+16,R+32,R+48,false)~=1 then break end vh.wait(0) end
        local e=rbuf:entity(R-rbase+48) return there(e) and native("ENTITY::IS_ENTITY_A_VEHICLE",e)==true and e or nil
    end,now=function() return run end,
    delete=delete,drop=function(e,drives) left[#left+1]={e=e,drives=drives} end,fade=function(out,hold,back) dark={at=vh.ticks(),out=out,hold=hold,back=back} end})
J.L=loud
local tools={wall=function(a,b) return ray(a,b,17)~=nil end,
    node=function(q) if native("PATHFIND::GET_CLOSEST_VEHICLE_NODE_WITH_HEADING",q,A,A+32,1,3.0,false)==true then return {x=buf:f32(A-base),y=buf:f32(A-base+4),z=buf:f32(A-base+8),h=buf:f32(A-base+32)} end end,
    grab=grab,bank=bank,hide=hide,site=site,area=function(p) return area(p,J.sites[1],J.sites[2]) end,paid=function(r) J.passed(r) end,
    thing=function(a,b,past) for i=0,152,4 do rbuf:set_u32(i,0) end local t=native("SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE",a,b,511,past or me(),0)
        native("SHAPETEST::GET_SHAPE_TEST_RESULT",t,R,R+16,R+32,R+48,false) if rbuf:u32(R-rbase)==0 then return end local e=rbuf:entity(R-rbase+48) if not there(e) then return end if past then return e,rbuf:f32(R-rbase+16) end return e end, -- past: what to look through, then also the x where it was hit
    native=native,me=me,there=there,at=at,far=far,aboard=aboard,pin=pin,finish=finish,guard=guard,clip=clip,same=same,aligned=A,sprays=loud.sprays,hiding=J.yard,delete=delete,
    land=function(q) return ray({x=q.x,y=q.y,z=q.z+2.5},{x=q.x,y=q.y,z=q.z-3},1) end,now=function() return run end,
    sweep=function(a,b,wide,past) for i=0,152,4 do rbuf:set_u32(i,0) end -- past: a car to look through
        local t=native("SHAPETEST::START_SHAPE_TEST_CAPSULE",a,b,wide,2,past or me(),7)
        for _=1,20 do if native("SHAPETEST::GET_SHAPE_TEST_RESULT",t,R,R+16,R+32,R+48,false)~=1 then break end vh.wait(0) end
        local e=rbuf:entity(R-rbase+48) return there(e) and native("ENTITY::IS_ENTITY_A_VEHICLE",e)==true and e or nil end,
    drop=function(e,drives) left[#left+1]={e=e,drives=drives} end,fade=function(out,hold,back) dark={at=vh.ticks(),out=out,hold=hold,back=back} end}
function tools.spend(cost,text) local b=bank() if not b or not b.heist_spend then return false end local ok,done,why=pcall(b.heist_spend,cost,text) return ok and done==true,why end
function tools.watch(r) watch(r) end
-- A bag that lies in a van. Sometimes the van does not take it, and it falls through the ground: then it is held in its place, four times a second
function tools.stow(bag,van,o,head)
    if not there(bag) or not there(van) or native("ENTITY::IS_ENTITY_ATTACHED",bag)==true then return end
    local q=native("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS",van,o) if not q or far(at(bag),q)<0.15 then return end
    native("ENTITY::FREEZE_ENTITY_POSITION",bag,true) native("ENTITY::SET_ENTITY_COLLISION",bag,false,false,false)
    native("ENTITY::SET_ENTITY_COORDS_NO_OFFSET",bag,q,false,false,false,0.0) native("ENTITY::SET_ENTITY_HEADING",bag,head or native("ENTITY::GET_ENTITY_HEADING",van) or 0)
end
function tools.call() call() end
local KEYS={"W","A","S","D","UP","DOWN","LEFT","RIGHT","SPACE"}
function tools.moves() -- the player wants to walk
    for _,k in ipairs(KEYS) do if vh.key_down(k) then return true end end
    local pad=vh.pad() return pad~=nil and math.abs(pad.lx or 0)+math.abs(pad.ly or 0)>0.25
end
function tools.siren(site) native("_UNNAMED::_0x458EBEB961382E0A",site,me()) end -- starts them
function tools.suit(r,which) r.suited=which or true end -- goes on as soon as the player is on foot, and off again after the job
J.Y=require("truck_yard")(tools)
J.K=require("truck_outfits")(tools,J.Y) -- the suits, a setup of the loud cash truck heist
J.T,J.G,J.B=require("truck_tail")(tools,J.Y),require("truck_keys")(tools,J.Y),require("truck_tracker")(tools,J.Y) -- setups of the quiet cash truck heist: the tail must be done, the keys and the tracker help
vh.exports.outfit_deal,vh.exports.outfit_buy=J.K.deal,J.K.buy -- for the app of Dirty Money
function J.suits() if run then return end run=J.K.start(J.free()) tell() end -- not on the board yet. With the test keys nothing is taken from the save
J.C=require("truck_cop")(tools,J.Y)
J.X=require("truck_bombs")(tools,J.Y) -- the explosives of the loud way
local QUIET={tail="T",keys="G",tracker="B",cop="C",bombs="X"}
J.F=require("truck_finds")(tools) tools.finds=J.F -- sometimes there is more in the truck than money
J.S=require("truck_quiet")(tools,J.Y,J.T) -- the quiet cash truck heist itself
J.A=require("truck_loud")(tools,J.Y,J.T) -- the loud one
-- Which route the bank truck drives and where the black truck is hidden, before anything starts that needs it.
-- A paid heist chooses once and keeps it in the save (J.plan). A test chooses every time, but the heist goes where its setup went (J.tried)
-- J.want={route=2,hide=3} from the console: tests take exactly those, drafts too
J.tried={}
local USES={yard="hide",bombs="hide",tail="route",ride="route",ambush="route",swap="both"}
local function draw(list,last) -- a finished one, not the last one again unless it is the only one
    local t={} for i,x in ipairs(list) do if not x.draft and i~=last then t[#t+1]=i end end
    return t[1] and t[math.random(#t)] or last or 1
end
function J.along(id)
    local use=USES[id] if not use then return end
    local R,H,route,hide=J.T.routes,J.Y.hidings,nil,nil
    if J.real then
        local p,l=J.plan or {},J.last or {}
        local function good(list,n) local x=list[n or 0] return x and not x.draft and n or nil end
        route,hide=good(R,p.route),good(H,p.hide)
        if not route or not hide then
            -- paid for before there was a choice: what is done already was done on the first route and at the first place
            local old=not J.plan
            route=route or old and (J.marks.tail or J.marks.ride) and 1 or draw(R,l.route) hide=hide or old and J.marks.yard and 1 or draw(H,l.hide)
            local b=bank() local ok,yes=false if b then ok,yes=pcall(b.heist_mark,"route",true,{route=route,hide=hide}) end
            if not (ok and yes) then route,hide=1,1 vh.log("Cash truck: the route was not saved, the first one it is") end -- an older Dirty Money: better always the same than a new one each time
            J.plan={route=route,hide=hide}
        end
    else
        local w,t=J.want or {},J.tried
        if use~="hide" then route=R[w.route or 0] and w.route or id=="swap" and t.tail or id=="ambush" and t.ride or draw(R,J.T.at) end
        if use~="route" then hide=H[w.hide or 0] and w.hide or id=="swap" and t.yard or draw(H,J.Y.at) end
        if id=="tail" then t.tail=route elseif id=="yard" then t.yard=hide end
    end
    if route then J.T.use(route) end if hide then J.Y.use(hide) end
    vh.log(("Cash truck: %s, route %s, hiding place %s"):format(id,route or "-",hide or "-"))
end
function J.ambush(help) if run then return end J.along("ambush") run=J.A.start(help,J.free()) if run then J.F.roll(run,J.finds) end tell() end
function J.swap(help) if run then return end J.along("swap") run=J.S.start(help,J.free()) if run then J.F.roll(run,J.finds) end tell() end
function J.quiet(id) if run then return end J.along(id) run=J[QUIET[id]].start(J.free()) tell() end -- not on the board yet
J.villa={x=632.8,y=1140.2,z=2.8,reach=90,name="villa"} tools.villa=J.villa -- where the getaway car is brought, and where the heists start
J.R=require("truck_getaway")(tools,J.Y) -- the getaway car of the loud cash truck heist and the bank job. J.R.place(saved,on) puts it back on the day
function J.ride() if run then return end J.along("ride") run=J.R.start(J.free(),function(c) J.getaway=c end,J.villa) tell() end -- J.getaway: goes into the save once this is on the board

-- J.bank("quiet") or J.bank("loud") and J.quiet("scout"), "drill", "gear", "blast", "dash" try it: always free, nothing in the save
J.bank_open=true
local function facts(r,find) return {seen=r.alarm~=nil and r.alarm~=false or r.noticed==true or r.wanted==true,find=find and find.name or nil} end -- for the history in the app
J.isBank={scout=true,drill=true,gear=true,blast=true,tune=true,shift=true,dash=true} -- names of their own in the save: gear, blast and dash are the suits, bombs and ride of the cash truck, shift is at the offices of its tracker
J.bankNeed={quiet={{"scout","Scout the bank first."},{"drill","Get the drill first."}},loud={{"scout","Scout the bank first."},{"blast","Get the explosives first."}}}
J.bankMore={quiet={tune=true,shift=true,dash=true},loud={gear=true,dash=true}} -- not needed, but they help
J.bankTakes={quiet=300000,loud=250000}
J.V=require("bank")(tools,J.Y,J.A) J.O=require("bank_scout")(tools,J.Y,J.V) J.D=require("bank_drill")(tools,J.Y)
J.prep={} -- like J.helped, for the bank
do
    local parked
    local function as(id,start) return {start=function() local r=start(not J.real) if r then r.setup=id end return r end} end
    J.B1=as("gear",function(free) return J.K.start(free,nil,J.K.heavy) end)
    J.U=require("bank_tune")(tools,J.Y,J.K) J.B4=as("shift",function(free) return J.B.start(free,nil,J.B.shift) end)
    local function elsewhere()
        local t={} for i,q in ipairs(J.Y.hidings or {}) do if not q.draft and i~=J.Y.at then t[#t+1]=i end end
        if t[1] then J.Y.use(t[math.random(#t)]) end -- another hiding place than the last time. The cash truck picks its own again
    end
    J.B2=as("blast",function(free) elsewhere() return J.X.start(free) end)
    J.B3=as("dash",function(free) return J.R.start(free,function(c) parked=c end,J.villa) end)
    for id,m in pairs({scout="O",drill="D",gear="B1",blast="B2",shift="B4",tune="U",dash="B3"}) do QUIET[id]=m end
    function J.stash(r,text) -- a setup of it is done: into the save when it was paid for on the board, else only remembered
        local id=r.setup if not tostring(text):find("^Setup complete") then return end
        if not r.board then J.prep[id]=id~="dash" or parked or nil return end
        if id=="dash" then J.dash=parked end J.marks[id]=true
        local b=bank() local ok,yes=false if b then ok,yes=pcall(b.heist_mark,id,true,id=="dash" and J.dash or nil) end
        vh.log("Bank job: "..id.." done, saved: "..tostring(ok and yes))
    end
end
function J.bank(way,help) if run then return end help=help or J.prep run=J.V.start(way,{scout=help.scout,gear=help.gear,tune=help.tune,shift=help.shift,ride=J.here or help.dash},not J.real) tell() end -- J.here: the car where it stood, for the checkpoint
-- Alt+R: back to the checkpoint. That is the bank, once the player has got there: before that nothing moves them, also not the start at the villa.
-- The bank as if nobody had been there: far away until the game has let go of the police and the bodies, then the street next to it.
-- Paid for on the board: the same heist again, nothing is paid twice. A test: a new free run. J.again(true) is for tests, without a checkpoint
J.reset={away={x=-1258,y=-1075,z=10.6},back={x=-619.2,y=-250.8,z=2.9,h=math.pi},gone=12000,load=20000,near=60}
function J.parkedAt(r) -- the getaway car as it was, at the place by the bank where they left it. nil: it never got there
    local c,q=r and r.help and r.help.ride,r and r.spot if not c or not q then return end
    local t={} for k,v in pairs(c) do t[k]=v end t.x,t.y,t.z,t.h,t.now=q.x,q.y,q.z,q.h,true return t
end
local again
local function loose() if again then again=nil dark=nil native("ENTITY::FREEZE_ENTITY_POSITION",me(),false) end end
J.loose=loose
function J.reached() -- the first objective is done
    if not run or run.setup~="bank" or run.reached or run.step=="go" or far(at(me()),run.b)>J.reset.near then return end
    run.reached=true if not run.back then vh.notify("Checkpoint. Alt+R brings you back here.") end vh.log("Bank: checkpoint")
end
function J.again(force)
    if not (run and run.setup=="bank" or not run and J.retry and vh.ticks()<J.retry) then return end -- only in the bank heist, or right after it failed
    if run and not run.reached and not force then return vh.notify("No checkpoint yet. Get to the bank first.") end
    local board if run then board=run.board else board=J.reset.board end
    if board and not J.vault then return end -- cancelled on the board since then
    local car if run then car=J.parkedAt(run) else car=J.reset.car end
    if again or native("ENTITY::IS_ENTITY_DEAD",me())==true or native("PLAYER::IS_PLAYER_BEING_ARRESTED",me(),true)==true then return end
    local way=run and run.setup=="bank" and run.way or J.reset.way or "quiet" J.reset.way=way
    local mine={} again=mine
    local function put(q) local e=me() native("ENTITY::FREEZE_ENTITY_POSITION",e,true) native("ENTITY::SET_ENTITY_COORDS",e,{x=q.x,y=q.y,z=q.z},false,false,false,true,0.0) if q.h then native("ENTITY::SET_ENTITY_HEADING",e,q.h) end end
    vh.after(1,function()
        local ok,why=pcall(function()
            if run then J.stop() end
            dark={at=vh.ticks(),out=500,hold=60000,back=800} vh.wait(600)
            native("PLAYER::CLEAR_PLAYER_WANTED_LEVEL",me())
            if native("PED::IS_PED_IN_ANY_VEHICLE",me(),false,false,false)==true then native("TASK::CLEAR_PED_TASKS_IMMEDIATELY",me(),false,false) vh.wait(200) end
            vh.after(1,function() -- no police stars all the way through, and for a moment after it: asking once was not enough (2026-12-24)
                local came=0
                -- what the police know (the red icons: car, clothes, face, gun) is kept apart from the stars: open reports and the crime record
                local function forget() pcall(native,0x26C0FED09E467C98,me()) pcall(native,0xDE5E897C76041647,me(),true) end
                forget()
                local function off() local n=native("PLAYER::GET_PLAYER_WANTED_LEVEL",me()) or 0 if n>0 then came=came+1 native("PLAYER::CLEAR_PLAYER_WANTED_LEVEL",me()) end return n end
                while again==mine do off() vh.wait(500) end
                for n=1,8 do if not run or run.setup~="bank" or run.alarm then break end off() if n==1 or n==6 then forget() end vh.wait(500) end
                vh.log("Bank: stars taken away "..came.." times, "..tostring(native("PLAYER::GET_PLAYER_WANTED_LEVEL",me())).." left")
            end)
            put(J.reset.away) vh.wait(J.reset.gone)
            if again~=mine then return end
            native("PLAYER::CLEAR_PLAYER_WANTED_LEVEL",me())
            local b=J.reset.back put(b)
            local from=vh.ticks() repeat native("STREAMING::REQUEST_COLLISION_AT_COORD",{x=b.x,y=b.y,z=b.z}) vh.wait(250) if again~=mine then return end until ray({x=b.x,y=b.y,z=b.z+1.5},{x=b.x,y=b.y,z=b.z-4},1) and vh.ticks()-from>2500 or vh.ticks()-from>J.reset.load
            local late=J.V.late J.V.late=0 J.here=car local fine,no if board then fine,no=pcall(J.rob,"heist") else fine,no=pcall(J.bank,way,{scout=true,drill=true,gear=J.prep.gear,tune=J.prep.tune,shift=J.prep.shift,dash=J.prep.dash}) end J.V.late,J.here=late,nil if not fine then error(no,0) end if run then run.back=true end
            vh.wait(1500) native("PLAYER::CLEAR_PLAYER_WANTED_LEVEL",me())
        end)
        if again==mine then loose() dark={at=vh.ticks()-500,out=500,hold=0,back=800} end
        if ok then vh.log("Bank: reset, "..way) else vh.log("Bank: reset failed: "..tostring(why)) vh.notify("The bank could not be reset.") end
    end)
end
function J.rob(id) -- paid for on the board: for real, like J.board
    if run or not J.vault then return end
    if not J.bank_open then return vh.notify("The bank job is not open yet.") end
    if id=="heist" then for _,x in ipairs(J.bankNeed[J.vault]) do if not J.marks[x[1]] then return vh.notify(x[2]) end end
    elseif not J.isBank[id] or J.marks[id] then return
    elseif id=="tune" and J.vault=="quiet" and not J.marks.drill then return vh.notify("Get the drill first.")
    elseif not J.bankMore[J.vault][id] then local mine for _,x in ipairs(J.bankNeed[J.vault]) do mine=mine or x[1]==id end if not mine then return end end
    J.real=true local ok,e=pcall(function() if id=="heist" then J.bank(J.vault,{scout=J.marks.scout,gear=J.marks.gear,tune=J.marks.tune,shift=J.marks.shift,dash=J.dash}) else J.quiet(id) end end) J.real=nil
    if not ok then error(e,0) end
    if run then run.board=true tell() else vh.log("Bank job: "..id.." did not start") end
end
function J.robbed(r) -- the buyer has the bags
    if not r.board then J.prep={} return finish(r,"Heist complete. A test: nothing is paid.") end
    local pay=math.floor(J.bankTakes[r.way]*(0.88+math.random()*0.24)*(r.part or 1)/1000+0.5)*1000
    local text="Heist passed: "..dollars(pay)..(r.part and " (the bank job, one bag)" or " (the bank job)")
    local b=J.bank_open and bank() local ok,won if b then ok,won=pcall(b.heist_win,pay,text,"the bank job","bank",facts(r)) end
    if not ok or not won then vh.log("Bank job: Dirty Money did not take the payout: "..tostring(won)) return finish(r,"Heist failed: the payout was refused") end
    J.marks,J.vault,J.dash={},nil,nil -- all of it is used up
    finish(r,text,true) -- Dirty Money shows the note once it is saved
end
J.order={"ambush","swap","tail","keys","tracker","yard","suits","bombs","cop","ride"}
J.names={ambush="The ambush (loud heist)",swap="The quiet heist",tail="Tail the bank truck",keys="Steal the keys",tracker="Kill the tracker",yard="Steal the black truck",suits="Get the outfits",bombs="Get the explosives",cop="Pay off a cop",ride="Get a getaway car"} local turn=0 -- the test key: one after the other
function tools.park(c,on) return J.R.place(c,on) end
function tools.twin(c,e) return J.R.twin(c,e) end
function J.test() turn=turn%#J.order+1 J.testing=true local ok,e=pcall(J.go,J.order[turn]) J.testing=nil if run then vh.notify("TEST "..turn.." of "..#J.order..": "..J.names[J.order[turn]]) end if not ok then error(e,0) end end -- always free
function J.passed(r) -- the buyer has the bags
    if run~=r then return end -- once only
    if r.setup=="bank" then return J.robbed(r) end
    if not r.board then J.helped,J.tried={},{} return finish(r,"Heist complete. A test: nothing is paid.") end
    local pay=math.floor(math.random(J.takes[1],J.takes[2])*(r.part or 1)+0.5)*1000 -- part: a bag was lost
    local find=J.F.got(r) if find then pay=pay+find.worth end
    local text="Heist passed: "..dollars(pay)..(find and " (the cash truck, "..dollars(find.worth).." of it for the "..find.name..")" or " (the cash truck)")
    local b=bank() local ok,won if b then ok,won=pcall(b.heist_win,pay,text,"the cash truck","truck",facts(r,find)) end
    if not ok or not won then vh.log("Cash truck: Dirty Money did not take the payout: "..tostring(won)) return finish(r,"Heist failed: the payout was refused") end
    J.marks,J.cash,J.getaway,J.plan={},nil,nil,nil -- all of it is used up
    finish(r,text,true) -- Dirty Money shows the note once it is saved
end
function J.board(id) -- paid for on the board: for real. Starts what J.go starts, but nothing is free and it counts
    if run then return end
    if id=="heist" then id=J.cash=="loud" and "ambush" or "swap" end
    if id=="swap" or id=="ambush" then
        if (id=="ambush")~=(J.cash=="loud") then return end
        for _,x in ipairs(J.need[J.cash]) do if not J.marks[x[1]] then return vh.notify(x[2]) end end
    elseif not J.isTruck[id] or J.marks[id] or (J.quiets[id]==true)~=(J.cash=="quiet") then return end
    local was,had=J.helped,J.getaway
    J.helped={} for k in pairs(J.marks) do J.helped[k]=true end if J.helped.ride then J.helped.ride=J.getaway end
    J.real=true local ok,e=pcall(J.go,id) J.real=nil J.helped=was
    if not ok then error(e,0) end
    if run then run.board=true tell() else vh.log("Cash truck: "..id.." did not start") end
end
function J.truck(n) if run then return end J.along("yard") run=J.Y.start(n) tell() end -- the cash truck, first setup: free for now, not on the board. n: which yard, for tests
function vh.pad_busy() return run~=nil end -- see controller.lua
function J.now() return run end -- for tests
function J.loud(name)
    if run then return end
    if not sync() or J.way~="loud" then return vh.notify("Pay for the loud heist on the board first.") end
    if not J.spray then return vh.notify("Set up the Pay n Spray first.") end
    if not J.road then return vh.notify("Block the roads first.") end
    local c=pick(name) if not c then return end
    last=c run=loud.start(c,J.road,J.spray,{gang=J.ready.gang and loud.deal or nil,guard=J.ready.guard and J.extra or nil}) tell()
end
function J.show() if run then return end run=loud.show() tell() end -- a look at the crash, on a road close by
function J.paint() -- a setup: pick the Pay n Spray
    if run then return end
    run=loud.paint(function(s) J.spray={x=s.x,y=s.y,z=s.z} ready("spray",true,J.spray) end) tell()
end
function J.job(id) -- the setups that are not needed: gang, guard
    if run or J.ready[id] then return end
    run=loud.job(id,function() ready(id,true) end) tell()
end
function J.next() -- the test key: the next setup that is missing, and the one after it while nothing has happened yet
    local was=run and run.road and not run.show and (run.step=="pick" or run.step=="find") and (run.paint and "spray" or run.job or "block") or nil
    if run and not was then return vh.notify("Hold U to stop this one first.") end
    local list,from={},0 for _,x in ipairs(J.louds) do if not J.ready[x.id] then list[#list+1]=x.id end end
    if #list==0 then list={"spray","block"} end -- those can be done again
    for i,id in ipairs(list) do if id==was then from=i end end
    if was then finish(run,"Setup called off.",true) end
    J.go(list[from%#list+1])
end
function J.block() -- its setup: put the roadblock on a road
    if run then return end
    run=loud.road(function(g) J.road=g ready("block",true,g) end,J.ready.cars or J.ready.block,function() ready("cars",true) end) tell()
end
local function sunk(e) return native("ENTITY::IS_ENTITY_IN_WATER",e)==true and (tonumber((native("ENTITY::GET_ENTITY_SUBMERGED_LEVEL",e))) or 0)>0.7 end
local function paid(r)
    local net=math.max(0,r.pay-r.spent)
    -- the buyer texts when the money comes (Dirty Money, Messages)
    local text="Heist passed: "..dollars(net).." ("..r.c.title.." "..dollars(r.pay)..", bribes "..dollars(r.spent)..")"
    if r.loud then text="Heist passed: "..dollars(net).." ("..r.c.title.." at "..r.shape.."%"..(r.spent>0 and ", the gang took "..dollars(r.spent) or "")..")" end
    local b=bank() local ok,won if b then ok,won=pcall(b.heist_win,net,text,"the "..r.c.title,nil,facts(r)) end
    if not ok or not won then vh.log("Car heist: Dirty Money did not take the payout: "..tostring(won)) return finish(r,"Heist failed: the payout was refused") end
    for _,t in ipairs({J.setups,J.louds}) do for _,x in ipairs(t) do J.ready[x.id]=false end end J.ready.cars=false J.parked,J.paid,J.way,J.road,J.spray=nil,false,nil,nil,nil
    finish(r,text,true) -- Dirty Money shows the note once it is saved
end

function J.won(r) r.pay=r.final return paid(r) end -- the loud one: worth what is left of the car
vh.every(250,function()
    local p=at(me())
    if J.Y and not (run and run.yard) then J.Y.tidy() J.K.tidy() J.A.tidy() J.V.tidy() J.U.tidy() end
    for i=#left,1,-1 do local e=left[i].e
        if not there(e) then table.remove(left,i)
        elseif not (left[i].drives and aboard(e)) and far(at(e),p)>120 then delete(e) table.remove(left,i) end
    end
    if far(p,J.shop)>120 and #hidden>0 and not (run and not run.on) then for _,e in ipairs(hidden) do hide(e,false) end hidden={} end
    if not busy and native("PED::IS_PED_IN_ANY_VEHICLE",me(),false,false,false)~=true and native("ENTITY::IS_ENTITY_DEAD",me())~=true then
        if run and run.suited then if not run.dressed then suitUp(run) end
        elseif run and not run.setup and not run.loud then if not run.dressed then dress(run) end
        elseif worn then undress() end
    end
    if run and not run.wanted and (native("PLAYER::GET_PLAYER_WANTED_LEVEL",me()) or 0)>0 then run.wanted=true end
    if run and run.setup then return setups(run,p) end
    if run and run.loud then return loud.look(run,p) end
    local r=run if not r or r.step=="loading" or r.step=="handing" then return end
    if r.step=="burn" then
        local t=r.truck
        if not there(t) or native("ENTITY::IS_ENTITY_DEAD",t)==true or sunk(t) then return paid(r) end
        local on=aboard(t) if on~=r.onb then r.onb=on pin(r,not on and function() return vh.marker_add_for(t,"objective") end or nil) end
        return
    end
    if r.truck and (not there(r.truck) or native("ENTITY::IS_ENTITY_DEAD",r.truck)==true) then return finish(r,"Heist failed: the tow truck was destroyed") end
    if r.girl and not r.on and (not there(r.girl) or native("ENTITY::IS_ENTITY_DEAD",r.girl)==true) then return finish(r,"Heist failed: the receptionist died") end
    if r.man and not r.on and (not there(r.man) or native("ENTITY::IS_ENTITY_DEAD",r.man)==true) then return finish(r,"Heist failed: the guard died") end
    if r.step=="fetch" and far(p,J.parked)<100 then bring(r) end
    if not r.on and far(p,J.shop)<90 then
        show(r) post(r)
        if r.car then scene(r) end -- the showroom is loaded by then
        if r.girl and far(p,J.shop)<60 then sweep(r) end
    end
    if r.step=="truck" and aboard(r.truck) then
        r.step="gate" pin(r,function() return vh.marker_add(J.gate.stop,"objective") end)
    elseif r.step=="deliver" then
        if r.old and far(p,J.shop)>150 then for _,x in ipairs(r.old) do left[#left+1]=x end r.old=nil end
        if r.goal and (not there(r.goal) or native("ENTITY::IS_ENTITY_DEAD",r.goal)==true) then return finish(r,"Heist failed: the "..r.kind.." died") end
        if far(p,r.area)<105 then site(r) end
    end
end)

local function stars() return (native("PLAYER::GET_PLAYER_WANTED_LEVEL",me()) or 0)>0 end
local function onFoot() return native("PED::IS_PED_IN_ANY_VEHICLE",me(),false,false,false)~=true end
-- What to do here, and what E does
local function ask(r)
    if r.loud then return loud.ask(r) end
    if r.yard then return (r.mod or J.Y).ask(r) end
    if r.setup then
        if r.step=="find" and r.goal and there(r.goal) and onFoot() then
            local d=far(at(me()),at(r.goal))
            if r.kind=="outfits" and d<1.4 then if stars() then return "Lose the police first" end return "[E] Steal the high-vis",take
            elseif r.kind=="buyer" and d<2.2 then if stars() then return "Lose the police first" end return "[E] Talk to the buyer",talk
            elseif r.kind=="papers" and d<1.7 then if stars() then return "Lose the police first" end return "[E] Steal the tow order",lift end
        elseif r.step=="park" and aboard(r.truck) and far(at(r.truck),J.yard)<J.hide then
            if stars() then return "Lose the police first" end
            if native("ENTITY::GET_ENTITY_SPEED",r.truck)>0.6 then return "Stop to park" end
            return "[E] Park the tow truck",leave
        elseif r.step=="back" and aboard(r.fav) and r.goal and there(r.goal) and far(at(r.fav),at(r.goal))<9 then
            if stars() then return "Lose the police first" end
            if native("ENTITY::GET_ENTITY_SPEED",r.fav)>0.6 then return "Stop to deliver" end
            return "[E] Deliver the car",hand
        end
        return
    elseif r.step=="cams" and r.box and onFoot() and far(at(me()),J.front)<1.6 then
        if stars() then return "Lose the police first" end
        return "[E] Cut the cameras",cut
    elseif r.step=="cutting" and r.done then return "Cutting   "..math.floor(r.done*100).."%"
    elseif (r.step=="desk" or r.step=="cams") and r.girl and onFoot() and far(at(me()),J.counter)<1.8 then
        if r.step=="cams" then return "Cut the cameras first" end
        if stars() then return "Lose the police first" end
        return "[E] Bribe the receptionist   "..dollars(J.bribe),bribe
    end
    if r.step=="deliver" and aboard(r.truck) and r.goal and there(r.goal) and far(at(r.truck),at(r.goal))<14 then
        if stars() then return "Lose the police first" end
        if native("ENTITY::GET_ENTITY_SPEED",r.truck)>0.6 then return "Stop to deliver" end
        return "[E] Deliver the "..r.c.title,deliver
    end
    if r.step=="gate" and aboard(r.truck) and r.arm and there(r.man) then
        if far(at(r.truck),J.gate.stop)<J.gate.near then
            if stars() then return "Lose the police first" end
            if native("ENTITY::GET_ENTITY_SPEED",r.truck)>0.6 then return "Stop at the gate" end
            return J.ready.papers and "[E] Show the tow order" or "[E] Bribe the guard   "..dollars(J.gate.pay),pass
        elseif far(at(r.truck),J.bay)<J.near then return "Go through the gate first" end
    end
    if r.step~="drive" or not aboard(r.truck) or far(at(r.truck),J.bay)>J.near then return end
    if stars() then return "Lose the police first" end
    if native("ENTITY::GET_ENTITY_SPEED",r.truck)>0.6 then return "Stop to deliver" end
    if not r.car then return end
    return "[E] Load the "..r.c.title,load
end
function J.go(id)
    if id=="test" then return J.test() end
    if not J.real and not J.testing and not run then
        sync()
        if J.cash then return J.board(id) end
        if J.vault then return J.rob(id) end
        if J.isBank[id] then return vh.notify("Pay for the heist on the board first.") end
        if not J.keys and (J.isTruck[id] or id=="swap" or id=="ambush") then return vh.notify("Pay for the heist on the board first.") end
    end
    if id=="suits" then return J.suits() end
    if QUIET[id] then return J.quiet(id) end
    if id=="ride" then return J.ride() end
    if id=="ambush" then return J.ambush(J.helped) end
    if id=="swap" then return J.swap(J.helped) end
    if id=="yard" then return J.truck() end
    if id=="next" and run then return J.next() end
    if run then return end
    if not sync() then return vh.notify("Dirty Money is not running.") end
    if not J.paid then return vh.notify("Pay for the heist on the board first.") end
    local isLoud=id=="loud" or id=="next" for _,x in ipairs(J.louds) do if x.id==id then isLoud=true end end
    if isLoud and J.way~="loud" then return vh.notify("Pay for the loud heist on the board first.") end
    if id=="next" then return J.next() end
    if id=="loud" or id=="heist" and J.way=="loud" then return J.loud() end
    if id=="heist" then return J.start() end
    if id=="spray" then return J.paint() elseif id=="block" then return J.block() elseif isLoud then return J.job(id) end
    if J.way=="quiet" then J.setup(id) end
end
vh.on("heist:go",function(_,v) if v and v.id then J.go(v.id) end end)
vh.on("heist:stop",function() J.stop() end)
vh.on("heist:ask",function() if not run then sync() end tell() end)
vh.on("heist:loaded",function() J.K.forget() if run then finish(run,"Heist called off: another save was loaded.") end sync() tell() end)
-- Where the tow truck was parked, or right beside it when a car stands there now
function J.room(q)
    local s,c=math.sin(q.h),math.cos(q.h)
    for _,o in ipairs({{0,0},{3.5,0},{-3.5,0},{0,10},{0,-10}}) do
        local p={x=q.x+c*o[1]-s*o[2],y=q.y+s*o[1]+c*o[2],z=q.z,h=q.h}
        local up=q.z+1
        if (o[1]==0 and o[2]==0 or not tools.wall({x=q.x,y=q.y,z=up},{x=p.x,y=p.y,z=up}))
            and not tools.sweep({x=p.x+s*3.5,y=p.y-c*3.5,z=up},{x=p.x-s*3.5,y=p.y+c*3.5,z=up},1.0) then return p end
    end
    return q
end
function J.tidy() for _,x in ipairs(left) do delete(x.e) end left={} end -- for tests
local held -- since when U is down
-- The line at the top: what to do now
local STEPS={taking="",talking="Meet the buyer",cutting="Cut the cameras",bribing="Bribe the receptionist",truck="Get in the tow truck",loading="",passing="Wait for the gate",handing="",out="Get out of the car",walk="Leave the tow truck",
    cams="Cut the cameras",desk="Bribe the receptionist",fetch="Get the tow truck"}
local GO={outfits={"Go to the work site","Steal the high-vis"},truck={"Go to the tow truck","Steal the tow truck"},papers={"Find the tow driver","Steal the tow order"},buyer={"Meet the buyer","Meet the buyer"},favour={"Find the buyer's car","Steal the buyer's car"}}
local function line(r)
    if r.loud then return loud.line(r) end
    if r.yard then return (r.mod or J.Y).line(r) end
    local st=stars()
    if r.step=="find" then
        local by=r.goal and far(at(me()),r.s)<40
        if by and st then return "Lose the police" end
        if by and r.kind=="papers" and r.sees and far(at(me()),at(r.goal))<14 then return "Wait until he looks away" end
        return GO[r.kind][by and 2 or 1]
    elseif r.step=="clear" then return far(at(me()),r.from)>J.clear and "Lose the police" or "Leave the area"
    elseif r.step=="lose" then return "Lose the police"
    elseif r.step=="park" then return not aboard(r.truck) and "Get back in the tow truck" or st and "Lose the police" or "Drive the tow truck to the yard"
    elseif r.step=="back" then return not aboard(r.fav) and "Get back in the car" or st and "Lose the police" or ("Deliver the car   %d%%"):format(math.floor(worth(r.fav)*100+0.5))
    elseif r.step=="gate" or r.step=="drive" then return not aboard(r.truck) and "Get back in the tow truck" or st and "Lose the police" or r.step=="gate" and "Drive the tow truck to the gate" or r.car and far(at(r.truck),J.bay)<J.near and "Load the "..r.c.title or "Drive to the back of the showroom"
    elseif r.step=="deliver" then return not aboard(r.truck) and "Get back in the tow truck" or st and "Lose the police" or "Deliver the "..r.c.title.." to the "..r.kind
    elseif r.step=="burn" then return "Destroy the tow truck" end
    return STEPS[r.step] or ""
end
local clock,moved
local function paused() -- the game's clock stands still on the pause map
    local g,t=vh.game_time(),vh.ticks()
    if g~=clock then clock,moved=g,t end
    return t-(moved or t)>150
end
-- Busted ends every setup and heist. Being moved far in one go is no sign of it: a menu's teleport does that too
local cop={}
local function busted()
    local e=me()
    if J.keys then -- for testing: what the game says around an arrest
        if cop.run~=run then cop={run=run} end
        local p,now=at(e),vh.ticks()
        if cop.p and now-cop.t<2000 and far(p,cop.p)>150 then vh.log("Car heist: the player was moved "..math.floor(far(p,cop.p)).." m in one go, faded "..tostring(native("CAM::IS_SCREEN_FADED_OUT"))) end
        cop.p,cop.t={x=p.x,y=p.y,z=p.z},now
        local s=tostring(native("PLAYER::IS_PLAYER_BEING_ARRESTED",e,true)).." "..tostring(native("PLAYER::IS_PLAYER_BEING_ARRESTED",e,false)).." "..tostring(native("TASK::IS_PED_BEING_ARRESTED",e)).." "..tostring(native("TASK::IS_PED_CUFFED",e))
        if cop.s and cop.s~=s then vh.log("Car heist: arrest signs "..s) end cop.s=s
    end
    return native("PLAYER::IS_PLAYER_BEING_ARRESTED",e,true)==true
end
vh.on_frame(function()
    if run and native("ENTITY::IS_ENTITY_DEAD",me())~=true then
        if busted() then finish(run,(run.setup and not ({bank=1,ambush=1,swap=1})[run.setup] and "Setup" or "Heist").." failed: you got busted") end
    end
    if worn then vh.hold_saves(1500) end -- the vest is not to end up in the save
    if paused() then return end
    J.reached()
    if vh.key_pressed("R") then local ok,alt=pcall(vh.key_down,"0x12") if ok and alt then J.again() end end -- 0x12 is Alt: it has no name here
    if vh.pad_restart and vh.pad_restart() and native("PED::IS_PED_IN_ANY_VEHICLE",me(),false,false,false)~=true then J.again() end -- LB and RB held, on foot: in a car they are the gun and the handbrake
    -- For testing, from anywhere
    if J.keys then
        for k,id in pairs(J.keys) do if vh.key_pressed(k) then if id=="next" then J.next() elseif run then vh.notify("Hold U to stop this one first.") else J.go(id) end break end end
    end
    if run and vh.key_down(J.key) then held=held or vh.ticks() if vh.ticks()-held>1500 then held=nil J.stop() end else held=nil end
    if dark then
        local t=vh.ticks()-dark.at
        local a=t<dark.out and t/dark.out or t<dark.out+dark.hold and 1 or 1-(t-dark.out-dark.hold)/dark.back
        if a<=0 and t>dark.out then dark=nil else vh.draw.rect(0,0,1,1,math.floor(255*math.max(0,math.min(1,a))+0.5)) end
    end
    if run and run.loud then loud.frame(run) end
    if run and run.yard then (run.mod or J.Y).frame(run) end
    local r=run local text,go
    if r then text,go=ask(r) end
    if r and not dark then
        local news=line(r)
        if news~="" then UI.goal(news) UI.box(0.36,0.078,0.28,0.036,0x3A1030DC) UI.old(news,0.5,0.085,0.021,0xFFD2ECFF,1) end
        local hint=r.mod and r.mod.hint and r.mod.hint(r) if hint then UI.extra(hint) UI.box(0.36,0.116,0.28,0.028,0x3A1030B4) UI.old(hint,0.5,0.121,0.016,0xFFD2ECFF,1) end
        local tip=r.mod and r.mod.tip and r.mod.tip(r) if tip then UI.status(tip,9000) end -- on the left, like the cash you carry
        if text then UI.ask(text) UI.box(0.34,0.86,0.32,0.05,0x3A1030DC) UI.old(text,0.5,0.872,0.024,0xFFFFFFFF,1) end
    end
    if go and vh.key_pressed("E") then go(r) end
end)
vh.on_unload(function()
    J.loose()
    J.Y.tidy() J.K.tidy() J.A.tidy() J.V.tidy(true) J.U.tidy()
    if run then local ok,why=pcall(finish,run,"stopped, the mods were reloaded",true) if not ok then vh.log("Car heist: reload: "..tostring(why)) end end
    for _,x in ipairs(left) do -- nobody looks after these any more. Not the one the player sits in
        if there(x.e) then if aboard(x.e) then native("ENTITY::FREEZE_ENTITY_POSITION",x.e,false) else pcall(delete,x.e) end end
    end
    left={}
    for _,e in ipairs(hidden) do pcall(hide,e,false) end hidden={}
end)
sync() tell()
