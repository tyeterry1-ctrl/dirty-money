-- The heists themselves are in job.lua. They start a second after the save is there, so not every mod loads in the same moment.
-- The board and Dirty Money get by without them until then: job.lua tells them where things stand when it is ready.
vh.after(1000,function()
    require("job")
    vh.log("Heists ready")
end)
