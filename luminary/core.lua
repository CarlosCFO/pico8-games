-- luminary/core.lua
-- luminary engine // core: game state machine + main loop + delays
-- author: yosef ben abraham
-- status: skeleton -- filled in S2 (extracted from toms)

-- the running game exposes its own update/draw via set_state()
game={state=0,update=nil,draw=nil}
delays={}

-- swap the active state and its update/draw hooks
function set_state(s,upd,drw)
 game.state=s
 game.update=upd
 game.draw=drw
end

-- run cb after n frames (one-shot)
function delay(frames,cb)
 add(delays,{t=frames,cb=cb})
end

-- call from _update(): ticks delays then the active state
function lum_update()
 for i=#delays,1,-1 do
  local d=delays[i]
  d.t-=1
  if d.t<=0 then d.cb() del(delays,d) end
 end
 if game.update then game.update() end
end

-- call from _draw()
function lum_draw()
 if game.draw then game.draw() end
end
