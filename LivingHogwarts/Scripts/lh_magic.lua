-- Spell names are normalized from the actual SpellTool.GetSpellType FName.
-- Unknown types remain unclassified; do not guess from substrings.
local M={}
local groups={
 charms={'Accio','Depulso','Lumos','Reparo','WingardiumLeviosa','Levioso','ArrestoMomentum','Disillusionment','Invisica','Alohomora','Descendo','Revelio'},
 defence={'Expelliarmus','Protego','Stupefy','Confringo','Incendio','Diffindo','Bombarda','Glacius','Flipendo','AvadaKedavra','Crucio','Imperio','PetrificusTotalus'},
 transfiguration={'Transformation','Transfiguration','TransfiguraVerto','Conjuration','Alteration','Evanesco'},
 beasts={'BeastPettingBrush','BeastFeed','BeastCapture'}
}
local names={AvadaKedavra='avada_kedavra',WingardiumLeviosa='wingardium_leviosa',ArrestoMomentum='arresto_momentum',PetrificusTotalus='petrificus_totalus'}
local lookup={}
function M.normalize(s) if type(s)=='string' then return s:lower():gsub('[ _%-]','') end end
for subject,list in pairs(groups) do
  for _,name in ipairs(list) do lookup[M.normalize(name)]={spell=names[name] or name:lower(),subject=subject} end
end
function M.resolve(name) return lookup[M.normalize(name) or ''] end
function M.assignment(c,l)
  if l and (l[3]=='charms' or l[3]=='defence' or l[3]=='transfiguration') then
    local key=c.day..':'..l[3]..':practice'
    return {id='assignment:'..key,kind='assignment',day=c.day,minute=c.minute,subject=l[3],reason='practice'}
  end
end
function M.completion(state,c,subject)
  local key=c.day..':'..subject
  if state.assignments[key..':practice']~='open' then return nil end
  local n=0 for _ in pairs(state.successful[key] or {}) do n=n+1 end
  if n<2 then return nil end
  return {id='assignment_done:'..key..':practice',kind='assignment_done',day=c.day,minute=c.minute,subject=subject,reason='practice',amount=5}
end
return M
