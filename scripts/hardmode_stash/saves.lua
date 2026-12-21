-- Keeps the stash in step with the game's own saves. HardmodeSave.asi says which save was loaded or written
-- (its slot number and version). The stash is remembered for each, and put back when that save is loaded.
-- c: get, copy, valid, busy(), restore(d), log, note
return function(c)
    local S={}
    local J=vh.json
    local book={slots={}}
    local ok,old=pcall(function() return J.decode(vh.read_file("saves.json")) end)
    if ok and type(old)=="table" and type(old.slots)=="table" then book=old end
    local function keep()
        local done,why=pcall(function() vh.write_file("saves.json",J.encode(book)) end)
        if not done then vh.log("Save links not written: "..tostring(why)) end
    end
    local function int(x) return math.type(x)=="integer" and x>=0 end
    local function same(a,b)
        if type(a)~="table" or type(b)~="table" then return a==b end
        for k,v in pairs(a) do if not same(v,b[k]) then return false end end
        for k in pairs(b) do if a[k]==nil then return false end end
        return true
    end
    local function ped() local p=vh.native("PLAYER::PLAYER_PED_ID") return p and tostring(p) end
    local load,wrote,first=nil,nil,true

    -- A save was finished: this is the stash that belongs to it.
    local function remember()
        local w=wrote
        if load and load.sure or c.busy() then return end
        -- The world that is running was just saved, so a save read before that was only looked at.
        if load then vh.keep("saveLoad",load.id) load=nil end
        wrote=nil
        book.slots[w.slot]={v=w.v,state=c.copy()}
        book.live=w.slot
        keep()
    end
    local function apply()
        local l=load
        load=nil
        vh.keep("saveLoad",l.id)
        local s=book.slots[l.slot]
        local state=type(s)=="table" and s.state
        local exact=state and s.v==l.v
        local from=book.live
        book.live=l.slot
        -- Without a record of exactly this save: the same slot keeps what there is, another slot gets its last record.
        if not state or (not exact and from==l.slot) then
            vh.log(("Save %s version %d was loaded. No stash is on record for it, so nothing changed"):format(l.slot,l.v))
            return keep()
        end
        local good,d=pcall(function() return c.valid(J.decode(J.encode(state))) end)
        if not good then vh.log("The stash on record for save "..l.slot.." is damaged. Nothing changed") return keep() end
        if same(d,c.get()) and not c.locked() then
            vh.log(("Save %s version %d was loaded. The stash already matches"):format(l.slot,l.v))
            return keep()
        end
        if not pcall(function() vh.write_file("save.before-load.json",J.encode(c.copy())) end) then
            return c.note("Your stash could not be backed up, so it was not matched to this save.")
        end
        if c.restore(d) then
            vh.log(("Save %s version %d was loaded. The stash was put back to match it"):format(l.slot,l.v))
            c.note("Your stash now matches the save you loaded.")
        end
        keep()
    end
    vh.on("hardmode:save:loaded",function(_,v)
        if type(v)~="table" or not int(v[1]) or not int(v[2]) or not int(v[3]) then return end
        if vh.kept("saveLoad")==v[1] or load and load.id==v[1] then first=false return end
        -- Reading a save is not enough: the world has to come up anew. At the start of the game it always does.
        load={id=v[1],slot=tostring(v[2]),v=v[3],ped=ped(),at=vh.ticks(),sure=first or load and load.sure}
        first=false
    end)
    vh.on("hardmode:save:written",function(_,v)
        if type(v)~="table" or not int(v[1]) or not int(v[2]) then return end
        wrote={slot=tostring(v[1]),v=v[2]}
    end)
    vh.after(5000,function() first=false end)
    vh.every(250,function()
        if load then
            local now=ped()
            if now~=load.ped then load.sure=true end
            if load.sure and now and not c.flying() then apply()
            elseif not load.sure and vh.ticks()-load.at>180000 then
                vh.log("Save "..load.slot.." was read but not loaded")
                vh.keep("saveLoad",load.id)
                load=nil
            end
        end
        if wrote then remember() end
    end)
    return S
end
