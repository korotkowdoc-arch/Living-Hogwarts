-- Exact reported room names, not guessed coordinates or entire wings of the castle.
local Z={}
local defaults={
  potions={'Potions Classroom','Класс зельеварения','Кабинет зельеварения'},
  defence={'Defence Against the Dark Arts Classroom','Defense Against the Dark Arts Classroom','Класс защиты от тёмных искусств','Класс защиты от темных искусств'},
  charms={'Charms Classroom','Класс заклинаний'},
  herbology={'Herbology Classroom','Класс травологии'},
  transfiguration={'Transfiguration Classroom','Класс трансфигурации'},
  beasts={'Beasts Classroom','Класс ухода за магическими существами'},
  astronomy={'Astronomy Classroom','Класс астрономии'}
}
local function normalize(s)
  if type(s)~='string' or #s>150 then return nil end
  -- ASCII only: Cyrillic variants are explicit labels, not guessed translations.
  return s:lower():gsub('[ _%-]','')
end
function Z.subject(name,overrides)
  local key=normalize(name)
  if not key then return nil end
  local found=nil
  for sub,list in pairs(defaults) do
    local choices=overrides and overrides[sub] or list
    if type(choices)=='table' then
      for _,v in ipairs(choices) do
        if key==normalize(v) then
          if found and found~=sub then return nil end
          found=sub
        end
      end
    end
  end
  return found
end
function Z.anchor(subject,rows,labels)
  local match=nil
  for _,v in ipairs(rows or {}) do
    if v.available==true and Z.subject(v.id,labels)==subject then
      if match then return nil end
      match=v
    end
  end
  return match
end
function Z.present(s,p,subject,school)
  if not school or school.auto_regions~=true or not s.room or not p.room then return false end
  if s.room.key~=p.room.key or s.room.name~=p.room.name then return false end
  if not s.room.key or not s.room.name then return false end
  return Z.subject(s.room.name,school.region_labels)==subject
end
return Z
