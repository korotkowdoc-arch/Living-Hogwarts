-- Shared station occupation, based on native current-station references for both participants.
local L={}
local function near(a,b,limit)
  if not a or not b then return false end
  return (a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2<=limit^2
end
function L.new() return {} end
function L.reset(l) l.previous=nil; l.minutes=0; l.seconds=0; l.partner=nil; l.partner_key=nil; l.planned=nil; l.shared_minutes=0; l.shared_seconds=0 end
local function eligible(s)
  return s and s.clock and s.station and s.station.key and s.station.kind and s.combat==false and s.travel=='foot' and s.asleep==false
end
function L.sample(l,s)
  local out={}
  local p=l.previous
  if not eligible(p) or not eligible(s) or s.actor~=p.actor or s.map~=p.map or s.clock.day~=p.clock.day or s.station.key~=p.station.key or s.station.kind~=p.station.kind or not near(s.pos,p.pos,250) then
    L.reset(l); l.previous=s; return out
  end
  local dt=s.clock.stamp-p.clock.stamp; local wall=s.wall-p.wall
  if dt<0 or dt>5 or wall<0 or wall>6 then L.reset(l); l.previous=s; return out end
  l.previous=s
  l.minutes=(l.minutes or 0)+dt; l.seconds=(l.seconds or 0)+wall
  local kind=s.station.kind
  if l.minutes>=5 and l.seconds>=20 then
    out[#out+1]={id='station:'..s.clock.day..':'..kind,kind='station_life',day=s.clock.day,minute=s.clock.minute,reason=kind,amount=math.min(60,l.minutes)}
    l.minutes=0; l.seconds=0
  end
  local partner=s.station.partner
  local partner_key=s.station.partner_key
  if not partner or not partner_key or partner~=p.station.partner or partner_key~=p.station.partner_key or partner~=l.partner or partner_key~=l.partner_key or s.station.planned~=p.station.planned or s.station.planned~=l.planned then
    l.partner=partner; l.partner_key=partner_key; l.planned=s.station.planned; l.shared_minutes=0; l.shared_seconds=0; return out
  end
  l.shared_minutes=(l.shared_minutes or 0)+dt; l.shared_seconds=(l.shared_seconds or 0)+wall
  if l.shared_minutes>=5 and l.shared_seconds>=20 then
    local activity=kind=='library' and 'study' or kind=='dining' and 'meal' or kind=='lounge' and 'relax' or nil
    if activity then
      local planned=s.station.planned==true
      out[#out+1]={id=(planned and 'station_meeting:' or 'station_shared:')..s.clock.day..':'..partner..':'..activity,kind=planned and 'station_meeting' or 'social',activity=activity,npc=partner,day=s.clock.day,minute=s.clock.minute}
    end
    l.shared_minutes=0; l.shared_seconds=0
  end
  return out
end
return L
