-- Something extra in the bank truck, about one heist in three. It takes a while to get it out, and that costs time:
-- loud, the police are on their way; quiet, the guards come back from lunch. Its worth goes on top of the payout.
-- J.finds="watch case" from the console: the next heists have exactly that. J.finds=false: none
return function(h)
    local F={odds=3,time=6000} -- one in so many; ms
    F.kinds={{"watch case",12,22},{"hard drive",10,18},{"stack of bonds",18,30}} -- name, worth in thousands: from, to
    function F.roll(r,want)
        if want==false then return end
        local k if want then for _,x in ipairs(F.kinds) do if x[1]==want then k=x end end end
        if not k and math.random(F.odds)==1 then k=F.kinds[math.random(#F.kinds)] end
        if k then r.find={name=k[1],worth=math.random(k[2],k[3])*1000} vh.log("Cash truck: an extra find, "..k[1].." "..r.find.worth) end
    end
    -- near: the player stands where it can be reached, on foot. What to show, and what E does
    function F.ask(r,near)
        local f=r.find if not f or f.got or not near then return end
        if f.at then return "Getting the "..f.name.." out   "..math.floor((f.done or 0)*100).."%" end
        return "[E] Grab the "..f.name,function() f.at=vh.ticks() end
    end
    function F.frame(r,near) -- every frame
        local f=r.find if not f or f.got then return end
        if near and not f.told then f.told=true vh.notify("There is a "..f.name.." in the truck. It takes a moment to get it out.") end
        if not f.at then return end
        if not near then f.at=nil return end -- walked off: what is done stays done
        local now=vh.ticks() f.done=math.min(1,(f.done or 0)+(now-f.at)/F.time) f.at=now
        if f.done>=1 then f.got,f.at=true,nil vh.notify("You got the "..f.name..".") vh.log("Cash truck: got the "..f.name) end
    end
    function F.got(r) return r.find and r.find.got and r.find or nil end
    return F
end
