-- Broom practice measured from the controlled broom, never NPCs or scripted estimates.
local F={}
local Mount=require('lh_mount')
local function finite(n) return type(n)=='number' and n==n and math.abs(n)<100000000 end
local function pos(p) return p and finite(p.x) and finite(p.y) and finite(p.z) end
local function d(a,b) return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2) end
function F.new() return {previous=nil,metres=0,seconds=0,boost=0,hover=0} end
function F.reset(f) f.previous=nil; f.metres=0; f.seconds=0; f.boost=0; f.hover=0 end
local function eligible(s)
  return s and s.clock and s.travel=='broom' and s.flight and s.flight.actor and pos(s.pos) and type(s.wall)=='number' and s.flight.force_landing==false
end
function F.same_rider_transition(a,b)
  if not a or not b or not a.clock or not b.clock or not a.actor or a.actor~=b.actor or a.map~=b.map or not pos(a.pos) or not pos(b.pos) then return false end
  local function riding(v) return v.travel=='broom' or Mount.verified(v) end
  if not ((riding(a) and b.travel=='foot') or (a.travel=='foot' and riding(b))) then return false end
  local dt=b.clock.stamp-a.clock.stamp
  return dt>=0 and dt<=5 and b.wall>=a.wall and b.wall-a.wall<=6 and d(a.pos,b.pos)<=3000
end
function F.sample(f,s,seq)
  local p=f.previous
  if not eligible(p) or not eligible(s) or p.actor~=s.actor or p.flight.actor~=s.flight.actor or p.map~=s.map or p.clock.day~=s.clock.day then
    F.reset(f); f.previous=s; return nil
  end
  local dt=s.clock.stamp-p.clock.stamp
  local wall=s.wall-p.wall
  local distance=d(p.pos,s.pos)/100
  -- Broom can move faster than walking; reject gaps and improbable movement.
  if dt<0 or dt>5 or wall<0 or wall>6 or distance>math.max(15,wall*55) then
    F.reset(f); f.previous=s; return nil
  end
  f.previous=s
  if wall==0 then return nil end
  f.metres=f.metres+distance; f.seconds=f.seconds+wall
  if p.flight.boost==true and s.flight.boost==true then f.boost=f.boost+wall end
  if p.flight.hover==true and s.flight.hover==true then f.hover=f.hover+wall end
  if f.metres>=100 and f.seconds>=15 then
    local e={id='flight:'..s.clock.day..':'..seq,kind='flight',day=s.clock.day,minute=s.clock.minute,amount=math.floor(f.metres),score=math.floor(f.seconds),reason='broom'}
    f.metres=0; f.seconds=0; f.boost=0; f.hover=0
    return e
  end
  -- Bound the time accumulator during extended hovering.
  if f.seconds>300 then f.metres=0; f.seconds=0; f.boost=0; f.hover=0 end
end
return F
