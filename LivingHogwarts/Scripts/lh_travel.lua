-- Read-only journeys between actual available travel landmarks; no fast-travel credit.
local T={}
local Mount=require('lh_mount')
local modes={foot=12,broom=55,mount_ground=30,mount_air=55}
local function mode(v)
  if not v then return nil end
  if v.travel=='foot' then return 'foot' end
  if v.travel=='broom' and v.flight and type(v.flight.actor)=='string' and v.flight.force_landing==false then return 'broom' end
  if v.mount_safe==true then return Mount.mode(v) end
end
local function num(n) return type(n)=='number' and n==n and math.abs(n)<10000000000 end
local function pos(p) return p and num(p.x) and num(p.y) and num(p.z) end
local function dist(a,b) return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2)/100 end
local function id(s) return type(s)=='string' and #s<=60 and s:match('^[%w_:%-%.]+$')~=nil end
local function int(n,a,b) return num(n) and n==math.floor(n) and n>=a and n<=b end
local function good(v)
  return v and v.clock and int(v.clock.day,0,110000) and num(v.clock.stamp) and num(v.wall) and pos(v.pos) and type(v.actor)=='string' and type(v.map)=='string' and mode(v)~=nil
end
local function mapkey(map)
  local h=0; for i=1,#map do h=(h*131+map:byte(i))%2147483647 end
  return 'map'..h
end
local function closest(rows,v)
  local counts={}
  for _,l in ipairs(rows or {}) do if id(l.id) and l.available==true and l.map==v.map and pos(l.pos) then counts[l.id]=(counts[l.id] or 0)+1 end end
  local best,d
  for _,l in ipairs(rows or {}) do
    if id(l.id) and counts[l.id]==1 and l.available==true and l.map==v.map and pos(l.pos) then
      local m=dist(v.pos,l.pos)
      if m<=20 and (not d or m<d or m==d and l.id<best.id) then best,d=l,m end
    end
  end
  return best
end
function T.new() return {} end
function T.reset(t) t.previous=nil; t.start=nil; t.metres=0; t.next_scan=nil end
function T.due(t,v)
  return good(v) and (not t.next_scan or v.wall>=t.next_scan or t.previous and v.wall<t.previous.wall)
end
function T.sample(t,v,rows,seq)
  if not good(v) then T.reset(t); return end
  local p=t.previous
  if p then
    local dt=v.clock.stamp-p.clock.stamp; local wall=v.wall-p.wall; local d=dist(p.pos,v.pos)
    local limit=modes[mode(v)]
    if p.actor~=v.actor or p.map~=v.map or mode(p)~=mode(v) or p.clock.day~=v.clock.day or (v.travel=='broom' and p.flight.actor~=v.flight.actor) or (v.travel=='mount' and not Mount.same(p,v)) or dt<0 or dt>5 or wall<0 or wall>6 or (wall==0 and d>2) or d>math.max(3,wall*limit) then T.reset(t)
    elseif t.start then
      t.metres=t.metres+d
      if v.wall-t.start.wall>900 or t.metres>30000 then T.reset(t) end
    end
  end
  t.previous=v
  if rows==nil then return end
  t.next_scan=v.wall+10
  local anchor=closest(rows,v)
  if not anchor then return end
  local start=t.start
  if not start or start.id==anchor.id then
    t.start={id=anchor.id,pos={x=anchor.pos.x,y=anchor.pos.y,z=anchor.pos.z},wall=v.wall}; t.metres=0; return
  end
  local seconds=v.wall-start.wall
  local metres=t.metres
  t.start={id=anchor.id,pos={x=anchor.pos.x,y=anchor.pos.y,z=anchor.pos.z},wall=v.wall}; t.metres=0
  if seconds<10 or seconds>900 or metres<60 or metres>30000 or dist(start.pos,anchor.pos)<60 then return end
  return {id='journey:'..v.clock.day..':'..seq,kind='journey',day=v.clock.day,minute=v.clock.minute,reason=mode(v),activity=mapkey(v.map),subject=start.id,spell=anchor.id,amount=math.floor(metres),score=math.floor(seconds)}
end
function T.apply(s,e)
  if not modes[e.reason] or not id(e.activity) or not e.activity:match('^map%d+$') or not id(e.subject) or not id(e.spell) or e.subject==e.spell or not int(e.amount,60,30000) or not int(e.score,10,900) or not int(e.minute,0,1439) or (s.journey_daily[e.day] or 0)>=6 then return false,'invalid journey or daily cap' end
  local total=s.journey_totals[e.reason] or {count=0,metres=0,seconds=0}
  s.journey_totals[e.reason]=total
  total.count=total.count+1; total.metres=total.metres+e.amount; total.seconds=total.seconds+e.score
  s.journey_daily[e.day]=(s.journey_daily[e.day] or 0)+1
  for d in pairs(s.journey_daily) do if e.day-d>13 then s.journey_daily[d]=nil end end
  local recent=s.journeys
  recent[#recent+1]={day=e.day,minute=e.minute,mode=e.reason,from=e.subject,to=e.spell,metres=e.amount,seconds=e.score}
  if #recent>20 then table.remove(recent,1) end
  return true
end
function T.lines(s)
  local labels={foot='Пешком',broom='На метле',mount_ground='На ездовом существе по земле',mount_air='На крылатом существе'}
  local out={'Только непрерывные перемещения между реально доступными ориентирами. Телепортация и неизвестные виды транспорта не учитываются.'}
  for _,mode in ipairs({'foot','broom','mount_ground','mount_air'}) do local t=s.journey_totals[mode] or {count=0,metres=0}; out[#out+1]=labels[mode]..': '..t.count..' поездок | '..t.metres..' м' end
  for i=#s.journeys,math.max(1,#s.journeys-7),-1 do
    local t=s.journeys[i]
    out[#out+1]=labels[t.mode]..' | '..t.from..' → '..t.to..' | '..t.metres..' м / '..t.seconds..' сек.'
  end
  return out
end
return T
