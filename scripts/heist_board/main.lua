-- The planning board of Dirty Money: a real board in the world, the camera moves up to it, and notes lie exactly on it.
-- E near the board opens it. Left and right pick, Enter chooses or pays, Backspace goes back. Changes nothing that is saved,
-- and the quiet car heist costs real dirty money, taken by Dirty Money itself.
-- B is global on purpose: the console can tune it ("lua @heist_board B.place('name')").
B={model="prop_am_ld_mission_whiteboard_01a",turn=0,lift=0,dist=2.6,fov=42,scale=1,lag=0,alpha=1,bright=1,grid=false,cash=0,shade=0.30}
local native=vh.native
local function me() return native("PLAYER::PLAYER_PED_ID") end
local function at(e) return native("ENTITY::GET_ENTITY_COORDS",e,true) end
local buf=vh.buffer(64)
local base=(tonumber((tostring(buf):match("(%x+)%s*$") or "0"),16) or 0)+8
local A=(base+15)&~15 -- the game wants addresses on 16 bytes
local function f(off) return buf:f32(A-base+off) end
local tex={}
local file={cars="showroom",quiet="towjob",loud="barrier",photo="cashtruck",vault="bank"} -- the others are named as they are
for _,n in ipairs({"note1","note2","sticky","cars","quiet","loud","map","done","vault","photo","tag","paid","must","tick","truck","outfits","papers","buyer","spray","block","gang","guard"}) do
    local id,why=vh.texture((file[n] or n)..".png") tex[n]=id
    if not id then vh.log("Heist board: no picture "..n.." "..tostring(why)) end
end
local pen=vh.font("Ink Free",700) or 0
-- How wide each letter of that font is, from the space on, in thousandths of its size: the game only measures its own font
local wide_as,first={},32
for w in ("287 200 339 608 550 986 640 212 405 405 358 472 212 340 212 364 564 440 687 695 698 553 583 587 693 624 212 212 484 494 484 499 1000 622 690 548 654 592 591 725 684 663 582 575 575 808 690 716 556 705 625 550 705 648 548 709 388 486 598 405 364 405 484 472 460 529 508 371 475 464 420 542 559 218 218 484 200 749 460 428 521 475 414 445 494 499 535 713 388 425 529 407 364 407 574"):gmatch("%d+") do wide_as[first]=tonumber(w)/1000 first=first+1 end
local function long(t) local n=0 for i=1,#t do n=n+(wide_as[t:byte(i)] or 0.7) end return n*1.24*1.04 end -- for size 1, as write draws it

local obj,face,cam,view
local page,cards,sel,chosen,sure -- the page shown, what is on it, the picked one, the heist, asked to pay
local function handle(e,ref)
    local a,b=tostring(e):gsub("0[xX]",""):match("(%x+)%W+(%x+)%W*$")
    if not a or #a>16 or #b>16 then return false end
    a,b=("0"):rep(16-#a)..a,("0"):rep(16-#b)..b
    for i,s in ipairs({a,b}) do ref:set_u32(i*8-8,tonumber(s:sub(9),16)) ref:set_u32(i*8-4,tonumber(s:sub(1,8),16)) end
    return true
end
local clip -- the inspection light clipped to the top of the board
local function drop()
    if clip and native("ENTITY::DOES_ENTITY_EXIST",clip)==true then
        local ref=vh.buffer(16)
        if handle(clip,ref) then native("ENTITY::DELETE_ENTITY",ref) end
    end
    clip=nil
    if obj and native("ENTITY::DOES_ENTITY_EXIST",obj)==true then
        local ref=vh.buffer(16)
        if handle(obj,ref) then native("ENTITY::DELETE_ENTITY",ref) end
    end
    obj,face=nil,nil
end
function B.close()
    if cam then
        pcall(native,"CAM::RENDER_SCRIPT_CAMS",false,false,0,true,false,0)
        pcall(native,"CAM::SET_CAM_ACTIVE",cam,false)
        pcall(native,"CAM::DESTROY_CAM",cam,false)
    end
    cam,view,page=nil,nil,nil
    if B.hid then pcall(native,"ENTITY::SET_ENTITY_VISIBLE",me(),true) B.hid=nil end
end
-- Puts the board in front of the player, facing them. ok: the size the game gives for it is logged
local function put()
    if not obj then return end
    native("ENTITY::SET_ENTITY_COORDS_NO_OFFSET",obj,{x=face.x,y=face.y,z=face.ground-face.min.z+B.lift},false,false,false,0.0)
    native("ENTITY::SET_ENTITY_HEADING",obj,face.heading+math.rad(B.turn))
    native("ENTITY::FREEZE_ENTITY_POSITION",obj,true)
end
-- spot: on the floor. h: the way someone looks who stands in front of it
local making
function B.stand(spot,h)
    B.close() drop()
    making=true
    vh.after(0,function()
        local ok,why=pcall(function()
            local key=vh.find_model(B.model)
            local o=key and vh.spawn_object(key,{x=spot.x,y=spot.y,z=spot.z+0.05})
            if not o then return vh.log("Heist board: the game refused "..B.model) end
            obj=o
            local fx,fy=-math.sin(h),math.cos(h)
            -- n: from the board to who looks at it, r: to the right as they see it
            face={x=spot.x,y=spot.y,ground=spot.z,min={z=0},max={z=0},heading=h,n={x=-fx,y=-fy},r={x=fy,y=-fx}}
            put()
            B.hang()
            vh.log(("Heist board: stands at %.2f %.2f %.2f, %.0f degrees"):format(spot.x,spot.y,spot.z,math.deg(h)))
        end)
        making=nil
        if not ok then vh.log("Heist board: "..tostring(why)) end
    end)
end
-- For trying it anywhere: in front of the player
function B.place(name)
    B.model=name or B.model
    local p,h=at(me()),native("ENTITY::GET_ENTITY_HEADING",me())
    local above=native("ENTITY::GET_ENTITY_HEIGHT_ABOVE_GROUND",me(),false) or 1
    B.home=nil
    B.stand({x=p.x-math.sin(h)*B.dist,y=p.y+math.cos(h)*B.dist,z=p.z-above},h)
end
-- Its own place, where it always stands once F9 has put it there. It is made when the player comes near

B.home={x=651.59493828334041,y=1145.6560464453285,z=2.7780699729919434,h=4.9966015815734863} -- in the villa
local kept=vh.read_file("home.json")
if kept then local ok,t=pcall(vh.json.decode,kept) if ok and type(t)=="table" and t.h then B.home={x=t.x,y=t.y,z=t.z,h=t.h} end end
-- F9: from now on it stands here, in front of the player, facing them
local function settle()
    local p,h=at(me()),native("ENTITY::GET_ENTITY_HEADING",me())
    local above=native("ENTITY::GET_ENTITY_HEIGHT_ABOVE_GROUND",me(),false) or 1
    if above>1.5 then return vh.notify("Stand on the floor first") end
    local t={x=p.x-math.sin(h)*B.dist,y=p.y+math.cos(h)*B.dist,z=p.z-above,h=h}
    B.home=t
    vh.write_file("home.json",vh.json.encode(t))
    B.stand(t,h)
    vh.notify("The board stays here now")
end
-- How dark the paper is, and the colour of the light, by the clock: hour, darkness, colour
local light={{0,0.55,0x0B0E1C},{5.5,0.52,0x0E1020},{7,0.34,0x1E141A},{9,0.24,0x14121C},{16.5,0.26,0x18121A},{18.5,0.40,0x300F18},{20,0.46,0x1C1020},{21.5,0.55,0x0B0E1C},{24,0.55,0x0B0E1C}}
local function shine()
    local hour=(native("CLOCK::GET_CLOCK_HOURS") or 12)+(native("CLOCK::GET_CLOCK_MINUTES") or 0)/60
    for i=2,#light do
        local a,b=light[i-1],light[i]
        if hour<=b[1] then
            local k=(hour-a[1])/(b[1]-a[1])
            local c=0 for _,o in ipairs({16,8,0}) do local x,y=(a[3]>>o)&255,(b[3]>>o)&255 c=c|(math.floor(x+(y-x)*k)<<o) end
            B.shade,B.tone=a[2]+(b[2]-a[2])*k,c return
        end
    end
end
-- F10: the next place to look at (only for choosing one)
B.keys=vh.read_file("test-keys.txt")~=nil -- F9 and F10 only work with this file in the folder: not in the release
B.tour={{"Showroom 1 of 4",-1617.2,-1884.7,4.3},{"Showroom 2 of 4",-1632.9,-1798.2,4.3},{"Showroom 3 of 4",-1645.5,-1735.7,4.4},{"Showroom 4 of 4",-559.8,1466.4,2.0},{"Your villa",648.8,1144.6,2.8}}
local going
function B.next(k)
    if going then return end
    B.at=k or (B.at or 0)%#B.tour+1
    local t=B.tour[B.at] going=true
    vh.notify("Going to: "..t[1])
    vh.after(0,function()
        local ped=me()
        local ok,why=pcall(function()
            native("ENTITY::FREEZE_ENTITY_POSITION",ped,true)
            native("ENTITY::SET_ENTITY_COORDS",ped,{x=t[2],y=t[3],z=t[4]+0.3},false,false,false,true,0.0)
            -- held in the air until the floor is there
            local z for _=1,60 do vh.wait(250) buf:set_f32(A-base,-999.0)
                if native("MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD",{x=t[2],y=t[3],z=t[4]+0.9},A,A+16)==true and math.abs(buf:f32(A-base)-t[4])<1.5 then z=buf:f32(A-base) break end end
            vh.wait(700)
            if z then native("ENTITY::SET_ENTITY_COORDS",ped,{x=t[2],y=t[3],z=z+0.05},false,false,false,true,0.0) end
            vh.log(("Heist board: at %s, floor %s"):format(t[1],tostring(z)))
        end)
        native("ENTITY::FREEZE_ENTITY_POSITION",ped,false)
        going=nil
        if not ok then vh.log("Heist board: "..tostring(why)) end
    end)
end
local function floor(p)
    buf:set_f32(A-base,-999.0)
    return native("MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD",{x=p.x,y=p.y,z=p.z+0.8},A,A+16)==true and buf:f32(A-base) or nil
end
vh.every(1000,function()
    local t=B.home
    if not t or making or cam then return end
    local p=at(me()) local d=math.sqrt((p.x-t.x)^2+(p.y-t.y)^2+(p.z-t.z)^2)
    if obj then if d>90 then drop() end return end
    if d>60 then return end
    local z=floor(t)
    if z and math.abs(z-t.z)<0.7 then B.stand({x=t.x,y=t.y,z=z},t.h) end -- only once the room is there
end)
function B.move() put() end
-- What lies on the board, in metres from its middle: pic, x, y, w, text {line, below the middle, height, colour}, stamp
B.w,B.h,B.cu,B.cv,B.skin=2.32,1.42,0,1.47,0.02
local INK,RED,BLUE=0x2A2622,0xA3201C,0x1F3F8F
-- Where the pin is, from the middle of the picture, in picture widths
local pins={map={0.007,0.3317},cars={-0.009,0.3247},quiet={0.008,0.3247},loud={-0.009,0.3247},vault={0.007,0.3247},photo={-0.009,0.3247},note1={-0.0123,0.32},note2={0.010,0.32}}
local snaps={truck=-2.0,outfits=1.6,papers=-1.2,buyer=1.9,spray=-1.8,block=1.4,gang=-1.3,guard=1.7} -- the photo of each setup, and its tilt in degrees
for k,d in pairs(snaps) do pins[k]={math.sin(math.rad(d))*0.3249,math.cos(math.rad(d))*0.3249} end
-- says: what a setup changes, without it and with it
B.heists={
    {pic="cars",name="THE CAR HEIST",cost=20000,take=330000,open=true,ways={
        -- must: how many of the first setups it can't be done without
        {key="quiet",pic="quiet",name="QUIET",title="JUST A TOW JOB",cost=20000,take=200000,must=2,setups={"STEAL A|TOW TRUCK","GET THE|OUTFITS","GET THE|PAPERWORK","FIND|A BUYER"},done={},ids={"truck","outfits","papers","buyer"},
            says={{2,"outfits: no","outfits: yes"},{3,"gate: pay","gate: papers"},{4,"buyer: no","buyer: found"}}},
        -- redo: setups that can be done again, to pick another place
        {key="loud",pic="loud",name="LOUD",title="SMASH AND GRAB",cost=15000,take=140000,must=2,setups={"SET UP THE|PAY N SPRAY","BLOCK|THE ROADS","PAY OFF|A GANG","HELP|THE BUYER"},done={},ids={"spray","block","gang","guard"},redo={spray=true,block=true},
            says={{2,"roads: open","roads: shut"},{3,"cops: lots","cops: fewer"},{4,"buyer: in trouble","buyer: pays more"}}}}},
    {pic="photo",name="THE CASH TRUCK",cost=10000,take=60000,setups={"SCOUT|THE ROUTE","GET|A ROADBLOCK","GET THE|EXPLOSIVES","PAY OFF|A COP"},done={},
        says={{1,"guards: many","guards: few"},{3,"doors: slow","doors: quick"},{4,"police: early","police: late"}}},
    {pic="vault",name="THE BANK JOB",cost=15000,take=90000,setups={"SCOUT|THE BANK","GET THE|DRILL","STEAL A|FAST CAR","CUT THE|ALARM"},done={},
        says={{1,"guards: many","guards: few"},{2,"vault: slow","vault: quick"},{4,"police: early","police: late"}}}}
-- Both ways are real: the car heist mod says what is done, and starts what is picked here
local ways=B.heists[1].ways
local fill
vh.on("heist:state",function(_,v)
    if type(v)~="table" then return end
    for _,h in ipairs(ways) do
        local on=(v.way or "quiet")==h.key
        h.running=on and v.running~="" and v.running or nil
        for i,id in ipairs(h.ids) do h.done[i]=on and v[id]==true or nil end
    end
    if cards and page=="plan" then fill() end
end)
-- Dirty Money knows the cash and whether it is paid. nil when it is not there
local function bank() local ok,m=pcall(vh.import,"hardmode_stash") return ok and m and m.heist_state and m or nil end
local function left() local m=math.ceil((B.wait or 0)/60) return m>=60 and (m//60).."H "..(m%60).."M" or m.." MIN" end -- of the cooldown
local function money_now()
    local b=bank() local ok,s if b then ok,s=pcall(b.heist_state) end
    s=ok and type(s)=="table" and s or {cash=0,busy=true,none=true}
    local was=tostring(B.heists[1].paid)..tostring(B.cash)..left()
    B.wait=math.type(s.wait)=="integer" and s.wait or 0
    B.cash,B.busy,B.none,B.mine=s.cash or 0,s.busy,s.none,s.villa==true B.heists[1].paid=nil
    for _,h in ipairs(ways) do h.paid=s.paid and (s.way or "quiet")==h.key or nil if h.paid then B.heists[1].paid=h end end
    return was~=tostring(B.heists[1].paid)..tostring(B.cash)..left()
end
vh.every(400,function() if view and money_now() and cards then fill() end end)
vh.emit("heist:ask",{})
local function money(n) return "$"..tostring(n):reverse():gsub("(%d%d%d)","%1,"):reverse():gsub("^,","") end
local function count(t) local n=0 for _ in pairs(t) do n=n+1 end return n end
local plan -- what the plan page is about: one way of doing the chosen heist
local function ready(h) for i=1,h.must or 0 do if not h.done[i] then return false end end return true end
local strings -- {from, to, under}: under the pictures or over them
function fill()
    local c={}
    if page=="choose" then
        for i,h in ipairs(B.heists) do
            local x=(i-2)*0.755
            c[#c+1]={pic=h.pic,x=x,y=0.175+(i==2 and -0.02 or 0),w=0.71,text={{h.name,0.196,0.050}},off=not h.open,stamp=h.paid and {"paid",0.17,-0.16,0.26},pick=i}
            c[#c+1]={pic="tag",x=x+0.01,y=-0.42,w=0.68,text=h.open and {{h.paid and "PAID "..money(h.paid.cost) or B.wait>0 and "READY IN "..left() or "FROM "..money(h.cost),-0.040,0.062},{"PAYS UP TO "..money(h.take),0.044,0.042}}
                or {{"COMING SOON",0,0.060}},pick=i}
        end
        strings={}
        B.title={"PICK A JOB",-1.08,0.605,0.105,BLUE}
    elseif page=="way" then
        for i,h in ipairs(chosen.ways) do
            local x=(i-1.5)*1.02
            c[#c+1]={pic=h.pic,x=x,y=0.155,w=0.80,text={{h.name,0.222,0.062}},pick=i}
            c[#c+1]={pic="tag",x=x+0.01,y=-0.46,w=0.66,text={{"SETUP "..money(h.cost),-0.040,0.062},{"PAYS ABOUT "..money(h.take),0.044,0.042}},pick=i}
        end
        strings={}
        B.title={"QUIET OR LOUD?",-1.08,0.605,0.105,BLUE}
    else
        local h=plan
        c[1]={pic="map",x=-0.755,y=0.185,w=0.66}
        c[2]={pic=chosen.pic,x=0,y=0.185,w=0.71,text={{chosen.name,0.196,0.050}}}
        local n=count(h.done)
        local function said(i) local t=h.says[i] return {t[h.done[t[1]] and 3 or 2],-0.092+i*0.066,0.050} end
        c[3]={pic="sticky",x=0.755,y=0.195,w=0.54,pick=1,text=h.paid and sure and {{"CANCEL IT?",-0.115,0.056},{"LOSE "..money(h.cost),-0.030,0.060,RED},{"and every setup",0.045,0.046},{"X again to cancel",0.105,0.046,RED}} or h.paid and {{n.." OF 4 DONE",-0.108,0.052},said(1),said(2),said(3)}
            or B.wait>0 and {{"COOLDOWN",-0.115,0.052},{left(),-0.028,0.088,RED},{"lay low for now",0.075,0.046}}
            or {{"SETUP COST",-0.115,0.052},{money(h.cost),-0.028,0.088,RED},{sure and "enter again to pay" or "in dirty cash",0.075,0.046}},stamp=h.paid and not sure and {"paid",0.10,-0.185,0.22} or nil}
        for i,t in ipairs(h.setups) do
            local a,b=t:match("(.*)|(.*)") local id=h.ids and h.ids[i] local x,y=-0.81+(i-1)*0.54,-0.42-(i%2)*0.01
            local must=i<=(h.must or 0) and not h.done[i]
            if id and snaps[id] then -- its name on the white edge
                local name=a.." "..b
                c[3+i]={pic=id,x=x,y=y,w=0.585,text={{name,0.166,0.044}},stamp=h.done[i] and {"tick",0.165,-0.105,0.13} or must and {"must",-0.135,-0.135,0.19} or nil,pick=1+i,off=not h.paid}
            else
                c[3+i]={pic=i%2==1 and "note1" or "note2",x=x,y=y,w=0.47,text={{a,-0.046,0.049},{b,0.012,0.049},must and {"must do",0.076,0.038,RED} or nil},stamp=h.done[i] and {"done",-0.02,0.077,0.19},pick=1+i,off=not h.paid}
            end
        end
        strings={{2,4,true},{2,5,true},{2,6,true},{2,7,true},{1,2}}
        B.title={h.title or "FRIDAY NIGHT",-1.08,0.605,0.105,BLUE}
    end
    for i,x in ipairs(c) do x.k=cards and cards[i] and cards.page==page and cards[i].k or 0 end
    c.page=page
    cards=c
end
local function turn(to) view.next=to end -- the notes go, and the others come
local function picks() return page=="choose" and #B.heists or page=="way" and #chosen.ways or 5 end
local function enter()
    if page=="choose" then
        local h=B.heists[sel]
        if not h.open then view.nope=vh.ticks()+350 return end
        chosen,plan,sure=h,h.paid or h,nil
        return turn(h.ways and not h.paid and "way" or "plan") -- once paid for, there is no other way
    end
    if page=="way" then plan,sure=chosen.ways[sel],nil return turn("plan") end
    local h=plan
    if not h.paid then
        if sel~=1 then sel=1 sure=nil
        elseif B.wait>0 or B.cash<h.cost or B.busy then sure=nil view.nope=vh.ticks()+350
        elseif not sure then sure=true
        else -- Dirty Money takes it; the page turns to paid once the save says so
            sure=nil
            local b=bank() local ok,yes,why if b then ok,yes,why=pcall(b.heist_buy,h.cost,h.key) end
            if not ok or not yes then vh.log("Heist board: not paid: "..tostring(why or yes)) view.nope=vh.ticks()+350 end
            money_now()
        end
    elseif h.running then vh.emit("heist:stop",{}) -- one thing at a time: this calls it off
    elseif sel==1 then
        if not ready(h) then view.nope=vh.ticks()+350 elseif h.ids then vh.emit("heist:go",{id="heist"}) return B.close() end
    elseif h.ids then
        if h.done[sel-1] and not (h.redo and h.redo[h.ids[sel-1]]) then view.nope=vh.ticks()+350 else vh.emit("heist:go",{id=h.ids[sel-1]}) return B.close() end
    else h.done[sel-1]=not h.done[sel-1] or nil end -- only here: in the game this starts the job
    fill()
end
-- The whole heist off: asks first, then the setup money and the setups are gone
local function cancel()
    if not sure then sel=1 sure=true return fill() end
    sure=nil
    if plan.running then vh.emit("heist:stop",{}) end
    local b=bank() local ok,yes,why if b then ok,yes,why=pcall(b.heist_drop) end
    if not ok or not yes then vh.log("Heist board: not cancelled: "..tostring(why or yes)) view.nope=vh.ticks()+350 end
    money_now() vh.emit("heist:ask",{}) fill()
end
-- The sheet itself in each picture: its tilt in degrees, its width and height in picture widths
local sheet={map={1.2,560/648,470/648},cars={-1.6,620/708,500/708},quiet={1.5,620/708,500/708},loud={-1.7,620/708,500/708},vault={1.3,620/708,500/708},photo={-1.6,620/708,500/708},sticky={1.4,380/460,340/460},
    note1={-2.2,420/500,360/500},note2={1.8,420/500,360/500},tag={-0.9,460/532,250/532}}
local shape={map=0.861,cars=0.8305,quiet=0.8305,loud=0.8305,vault=0.8305,photo=0.8305,tag=0.6053,sticky=0.913,note1=0.88,note2=0.88}
for k,d in pairs(snaps) do sheet[k]={d,620/708,500/708} shape[k]=0.8305 end
local function middle() return face.ground-face.min.z+B.lift+(face.min.z+face.max.z)/2+B.cv end
local function wide() return math.max(B.w/1.62,B.h/0.86)/2/math.tan(math.rad(B.fov/2)) end
function B.open()
    if not obj or cam then return end
    cam=native("CAM::CREATE_CAMERA",vh.joaat("DEFAULT_SCRIPTED_CAMERA"),false)
    if not cam or cam<=0 then cam=nil return vh.log("Heist board: no camera") end
    local c,rot=native("CAM::GET_GAMEPLAY_CAM_COORD"),native("CAM::GET_GAMEPLAY_CAM_ROT",2)
    local dx,dy=c.x-face.x,c.y-face.y
    local want=math.atan(-face.n.x*-1,-face.n.y) -- looking along -n: -sin z = -n.x, cos z = -n.y
    local turn=(rot.z-want+math.pi)%(2*math.pi)-math.pi
    view={t=0,from={u=dx*face.r.x+dy*face.r.y,v=c.z-middle(),d=dx*face.n.x+dy*face.n.y,p=rot.x,y=turn,fov=native("CAM::GET_GAMEPLAY_CAM_FOV") or 50},want=want,last=vh.ticks(),d=wide(),show=0,sum=1}
    page,sel,sure,cards="choose",1,nil,nil
    B.hid=true native("ENTITY::SET_ENTITY_VISIBLE",me(),false) -- the camera flies through where they stand
    money_now() vh.emit("heist:ask",{})
    if B.lamp.on then B.shade,B.tone=0.20,0x1A120C else pcall(shine) end -- under the lamp it always looks the same
    fill()
    vh.log(("Heist board: camera %d, rot %.2f %.2f, looks %.2f, fov %.1f, u %.2f v %.2f d %.2f, to %.2f"):format(cam,rot.x,rot.z,want,view.from.fov,view.from.u,view.from.v,view.from.d,view.d))
end
local function ease(x) x=math.max(0,math.min(1,x)) return x*x*x*(x*(x*6-15)+10) end
local function lerp(a,b,k) return a+(b-a)*k end
local old
local function step()
    local now=vh.ticks() local dt=math.min(0.1,(now-view.last)/1000) view.last=now
    view.t=math.min(1,view.t+dt/1.7)
    -- first it turns to the board, then it goes straight up to it: only then flat pictures fit exactly
    local a,b=ease(view.t/0.72),ease(view.t)
    local past=view.from.u<0 and -1 or 1 -- round the player's shoulder, not through their head
    local u=lerp(view.from.u,0,b)+math.sin(math.pi*b)*past*0.45*math.max(0,1-math.abs(view.from.u)/2)
    local v=lerp(view.from.v,-0.035,b)
    local d,fov=lerp(view.from.d,view.d,b),lerp(view.from.fov,B.fov,b)
    local r,n=face.r,face.n
    local pos={x=face.x+r.x*(u+B.cu)+n.x*(d+B.skin),y=face.y+r.y*(u+B.cu)+n.y*(d+B.skin),z=middle()+v}
    native("CAM::SET_CAM_COORD",cam,pos,false)
    native("CAM::SET_CAM_ROT",cam,{x=lerp(view.from.p,0,a),y=0,z=view.want+lerp(view.from.y,0,a)},2,false)
    native("CAM::SET_CAM_FOV",cam,fov)
    if not view.on then view.on=true native("CAM::SET_CAM_ACTIVE",cam,true) native("CAM::RENDER_SCRIPT_CAMS",true,false,0,true,false,0) end
    -- Pictures only while the camera stands still: they are drawn in a window over the game, a moment before or after its picture
    if view.t>=0.95 then
        if view.next then
            view.show=math.max(0,view.show-dt/0.13)
            if view.show==0 then page,view.next=view.next,nil sel=1 fill() end
        else view.show=math.min(1,view.show+dt/0.3) end
    end
    for _,x in ipairs(cards) do x.k=lerp(x.k,x.pick and x.pick==sel and 1 or 0,1-math.exp(-dt*14)) end
    return {u=u,v=v,d=d,fov=fov,flat=view.show,pos=pos}
end
-- A mechanic's light lies along the top middle of the board, and a real light shines from there.
-- up, out: where the prop is, from the middle of the board. The light itself is a little further out, or it would only burn a spot
B.lamp={on=true,model="prop_am_worklight_04a",up=0.755,out=0.05,roll=math.pi/2,tilt=0,r=255,g=232,b=200,lout=0.75,lup=1.0,range=6.5,power=115.0}
local function spot(out,up,u) return {x=face.x+face.n.x*out+face.r.x*(u or 0),y=face.y+face.n.y*out+face.r.y*(u or 0),z=middle()+up} end
function B.hang()
    local l=B.lamp
    if not l.on or not face then return end
    if not clip then local key=vh.find_model(l.model) clip=key and vh.spawn_object(key,spot(l.out,l.up)) or nil end
    if not clip then return vh.log("Heist board: no lamp") end
    native("ENTITY::FREEZE_ENTITY_POSITION",clip,true)
    native("ENTITY::SET_ENTITY_COORDS_NO_OFFSET",clip,spot(l.out,l.up),false,false,false,0.0)
    native("ENTITY::SET_ENTITY_ROTATION",clip,{x=l.tilt,y=l.roll,z=face.heading},2,true)
end
local function lamp()
    local l=B.lamp
    if l.on and face then native("GRAPHICS::DRAW_LIGHT_WITH_RANGE",spot(l.lout,l.lup),l.r,l.g,l.b,l.range,l.power) end
end
local function draw(q)
    if q.flat<=0 then return end
    local sw,sh=vh.screen() local ar=(sw and sh and sh>0) and sw/sh or 16/9
    local half=q.d*math.tan(math.rad(q.fov/2))
    local function X(u) return 0.5+0.5*(u-q.u)/(half*ar) end
    local function Y(v) return 0.5-0.5*(v-q.v)/half end
    local function W(w) return 0.5*w/(half*ar) end
    local function H(h) return 0.5*h/half end
    local al=q.flat*B.alpha
    local function tint(c,a) return (c<<8)|math.floor(255*al*(a or 1)) end
    if B.grid then -- the measured edge of the board
        vh.draw.outline(X(-B.w/2),Y(B.h/2),W(B.w),H(B.h),0.003,0x00FF00FF)
        vh.draw.rect(X(0)-0.002,Y(0)-0.003,0.004,0.006,0x00FF00FF)
    end
    local nope=view.nope and vh.ticks()<view.nope and math.sin(vh.ticks()/22)*0.008 or 0 -- shakes its head
    local function where(c) return c.x+c.k*nope,c.y+c.k*0.012,c.w*(1+c.k*0.07) end
    local function pin(c) local x,y,w=where(c) local p=pins[c.pic] or {0,0.3} return x+p[1]*w,y+p[2]*w end
    local function string(s)
        local x1,y1=pin(cards[s[1]]) local x2,y2=pin(cards[s[2]])
        local px,py=x1,y1
        for i=1,14 do
            local t=i/14 local x,y=lerp(x1,x2,t),lerp(y1,y2,t)-0.05*4*t*(1-t)
            vh.draw.line(X(px+0.008),Y(py-0.012),X(x+0.008),Y(y-0.012),H(0.0085),tint(0x000000,0.20))
            vh.draw.line(X(px),Y(py),X(x),Y(y),H(0.0062),tint(B.shade>0.15 and 0x7E1B19 or 0x9E1F1B))
            px,py=x,y
        end
    end
    local function write(t,x,y,size,colour,align,a) vh.draw.text(t,X(x),Y(y+size*0.62),H(size)*1.24,tint(colour,a or 0.92),align,pen) end
    write(B.title[1],B.title[2],B.title[3],B.title[4],B.title[5],0,0.88)
    write("YOU HAVE "..money(B.cash),1.07,0.605,0.062,B.cash<(plan and page=="plan" and not plan.paid and plan.cost or 0) and RED or INK,2,0.85)
    for _,s in ipairs(strings) do if s[3] then string(s) end end
    local function one(c)
        local x,y,w=where(c) local z=w/c.w local h=w*shape[c.pic]
        if c.k>0.02 then -- lifted off the board: a wider, softer shadow
            for i=1,5 do local g=0.012*i*c.k vh.draw.rect(X(x-w*0.44+0.018*c.k-g),Y(y+h*0.42-0.03*c.k+g),W(w*0.88+g*2),H(h*0.84+g*2),tint(0x000000,0.055*c.k)) end
        end
        if tex[c.pic] then vh.draw.image(tex[c.pic],X(x-w/2),Y(y+h/2),W(w),H(h),al) end
        -- The game's light doesn't reach the paper, so it is darkened by hand to match where the board stands
        if B.shade>0 then
            local g=sheet[c.pic] local a=math.rad(-g[1]) local q={}
            for _,e in ipairs({{-1,1},{1,1},{1,-1},{-1,-1}}) do
                local ex,ey=e[1]*g[2]*w/2,e[2]*g[3]*w/2
                q[#q+1]=X(x+ex*math.cos(a)-ey*math.sin(a)) q[#q+1]=Y(y+ex*math.sin(a)+ey*math.cos(a))
            end
            local dark=B.shade
            if B.lamp.on then dark=math.min(0.42,0.06+0.17*math.sqrt(c.x*c.x+(c.y-0.74)^2)) end -- darker the further from the lamp
            if c.off then dark=dark+(snaps[c.pic] and 0.10 or 0.22) end -- not there yet
            vh.draw.poly(q,tint(B.tone or 0x14121C,dark))
        end
        for _,t in ipairs(c.text or {}) do write(t[1],x,y-t[2]*z,math.min(t[3],0.87*sheet[c.pic][2]*c.w/long(t[1]))*z,t[4] or INK,1,c.off and (snaps[c.pic] and 0.7 or 0.45) or 0.92) end
        local m=c.stamp
        if m and tex[m[1]] then local r=m[1]=="done" and 0.5 or m[1]=="tick" and 1 or 170/420 vh.draw.image(tex[m[1]],X(x+(m[2]-m[4]/2)*z),Y(y-(m[3]-m[4]*r/2)*z),W(m[4]*z),H(m[4]*r*z),al) end
    end
    for _,c in ipairs(cards) do if c.pick~=sel then one(c) end end
    for _,s in ipairs(strings) do if not s[3] then string(s) end end
    for _,c in ipairs(cards) do if c.pick==sel then one(c) end end
    local tip=page=="choose" and (B.heists[sel].open and "[Left / Right] Choose   [Enter] Plan this heist   [Backspace] Leave" or "[Left / Right] Choose   [Backspace] Leave")
        or page=="way" and "[Left / Right] Choose   ".."[Enter] Plan it this way   [Backspace] Other heists"
        or not plan.paid and B.none and "Dirty Money is not running   [Backspace] Back" or not plan.paid and B.wait>0 and "Next heist in "..left():lower().."   [Backspace] Back" or not plan.paid and B.cash<plan.cost and "You need "..money(plan.cost-B.cash).." more   [Backspace] Back" or not plan.paid and sure and "[Enter] Pay "..money(plan.cost).." dirty cash. You don't get it back if you cancel   [Backspace] Back"
        or plan.paid and sure and "Cancel the heist? You lose the "..money(plan.cost).." and every setup you did   [X] Cancel it   [Backspace] Keep it"
        or not plan.paid and "[Enter] Pay "..money(plan.cost).." dirty cash   [Backspace] Back" or plan.running and (plan.running=="heist" and "[Enter] Stop the heist" or "[Enter] Stop this setup")..", you keep your money   [X] Cancel the heist   [Backspace] Back" or "[Left / Right] Choose   "..(sel>1 and (not plan.done[sel-1] and "[Enter] Do this setup" or plan.redo and plan.redo[plan.ids[sel-1]] and "[Enter] Pick another place" or "Done") or ready(plan) and "[Enter] Start the heist" or "Do the red ones first").."   [X] Cancel the heist   [Backspace] Other heists"
    vh.draw.rect(0,0.955,1,0.045,tint(0x000000,0.62)) vh.draw.text(tip,0.5,0.963,0.024,tint(0xFFFFFF,1),1)
    if B.night and B.night>0 then vh.draw.rect(X(-B.w/2),Y(B.h/2),W(B.w),H(B.h),0x0A1020*256+math.floor(255*B.night*al)) end
end
-- The villa's front door is locked and nothing can unlock it: the owner goes through it behind a short fade
B.door={out={x=632.8,y=1140.2,z=2.8},inn={x=636.7,y=1141.3,z=2.8},h=4.98} -- h: looking into the house
local through
local function door()
    if through then
        local t=vh.ticks()-through.at
        if t>=350 and not through.moved then
            through.moved=true
            native("ENTITY::SET_ENTITY_COORDS",me(),{x=through.to.x,y=through.to.y,z=through.to.z+0.05},false,false,false,true,0.0)
            native("ENTITY::SET_ENTITY_HEADING",me(),through.h)
        end
        if t>1100 then through=nil return end
        vh.draw.rect(0,0,1,1,math.floor(255*math.min(1,t/350,(1100-t)/350)+0.5))
        return
    end
    local p,d=at(me()),B.door
    if math.abs(p.z-d.out.z-1)>1.6 or (p.x-d.inn.x)^2+(p.y-d.inn.y)^2>10^2 then return end
    if not B.asked or vh.ticks()-B.asked>1000 then B.asked=vh.ticks() money_now() end
    if not B.mine or native("PED::IS_PED_IN_ANY_VEHICLE",me(),false,false,false)==true or native("ENTITY::IS_ENTITY_DEAD",me())==true then return end
    local inside=(p.x-d.inn.x)^2+(p.y-d.inn.y)^2<1.5^2
    if not inside and (p.x-d.out.x)^2+(p.y-d.out.y)^2>1.8^2 then return end
    vh.draw.rect(0.34,0.86,0.32,0.05,0x3A1030DC)
    if not inside and (native("PLAYER::GET_PLAYER_WANTED_LEVEL",me()) or 0)>0 then return vh.draw.text("Lose the police first",0.5,0.872,0.024,0xFFFFFFFF,1) end
    vh.draw.text(inside and "[E] Go out" or "[E] Go in",0.5,0.872,0.024,0xFFFFFFFF,1)
    if vh.key_pressed("E") then through={at=vh.ticks(),to=inside and d.out or d.inn,h=inside and d.h-math.pi or d.h} end
end
local function hit(k) return vh.key_pressed(k) or B.fake==k end -- B.fake: a key from the console
-- The game's clock stands still while the game is paused, as on the pause map: nothing is drawn or pressed then
local clock,moved
local function paused()
    local g,t=vh.game_time(),vh.ticks()
    if g~=clock then clock,moved=g,t end
    return t-(moved or t)>150
end
vh.on_frame(function()
    if paused() then return end
    if B.keys and not cam and vh.key_pressed("F9") then return settle() end
    if B.keys and not cam and vh.key_pressed("F10") then return B.next() end
    if not cam then door() end
    if not obj then return end
    lamp()
    if native("ENTITY::DOES_ENTITY_EXIST",obj)~=true then B.close() obj,face=nil,nil return end
    if not cam then
        local p=at(me()) local d=math.sqrt((p.x-face.x)^2+(p.y-face.y)^2)
        if d<4 and math.abs(p.z-face.ground)<2.5 and (p.x-face.x)*face.n.x+(p.y-face.y)*face.n.y>0.3 then -- in front of it
            if not B.asked or vh.ticks()-B.asked>1000 then B.asked=vh.ticks() money_now() end
            vh.draw.text(B.mine and "[E] Look at the board" or B.none and "Dirty Money is not running" or "Buy the villa to plan heists here",0.5,B.mine and 0.86 or 0.915,0.028,0xFFFFFFFF,1)
            if B.mine and hit("E") then B.open() end
        end
        return
    end
    if native("ENTITY::IS_ENTITY_DEAD",me())==true then return B.close() end
    if view.t>=0.95 and not view.next then
        local n=picks()
        if hit("RIGHT") then sel=sel%n+1 sure=nil fill() elseif hit("LEFT") then sel=(sel-2)%n+1 sure=nil fill() end
        if hit("RETURN") then if page=="plan" and plan.paid and sure then sure=nil fill() else enter() end end
        if hit("X") and page=="plan" and plan.paid and plan.ids then cancel() end
        if hit("BACK") then if page=="plan" and plan.paid and sure then sure=nil fill() elseif page=="plan" then sure=nil turn(chosen.ways and not chosen.paid and "way" or "choose") elseif page=="way" then turn("choose") else return B.close() end end
    elseif hit("BACK") then return B.close() end
    vh.block_input("keyboard") vh.block_input("mouse")
    B.fake=nil
    if not cam then return end
    local q=step()
    draw(B.lag>0 and old or q)
    old=q
end)
vh.on_unload(function() B.close() drop() end)
function B.off() B.close() drop() end
vh.log("Heist board: ready")
