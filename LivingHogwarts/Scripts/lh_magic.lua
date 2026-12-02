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
  if not l then return nil end
  local reason
  if l[3]=='charms' or l[3]=='defence' or l[3]=='transfiguration' then reason='practice'
  elseif l[3]=='potions' or l[3]=='herbology' then reason='craft'
  elseif l[3]=='beasts' then reason='care' end
  if reason then
    local key=c.day..':'..l[3]..':'..reason
    return {id='assignment:'..key,kind='assignment_v2',day=c.day,minute=c.minute,subject=l[3],reason=reason}
  end
end
function M.advanced(state,c,cfg)
  if not state.academy.completed then return {} end
  local out={}
  local enabled={charms=cfg.observe_spell_effect,defence=cfg.observe_spell_effect,transfiguration=cfg.observe_spell_effect,potions=cfg.observe_crafting,herbology=cfg.observe_crafting,beasts=cfg.observe_beasts}
  for _,sub in ipairs({'charms','defence','transfiguration','potions','herbology','beasts'}) do
    local e=M.assignment(c,{0,0,sub})
    if enabled[sub] and not state.assignments[c.day..':'..sub..':'..e.reason] then e.kind='assignment_advanced'; out[#out+1]=e end
  end
  return out
end
function M.completion(state,c,subject)
  local key=c.day..':'..subject
  local reason=subject=='beasts' and 'care' or ((subject=='potions' or subject=='herbology') and 'craft' or 'practice')
  local full=key..':'..reason
  if state.assignments[full]~='open' then return nil end
  local progress=state.assignment_progress and state.assignment_progress[full]
  local n=0 for _ in pairs(progress or state.successful[key] or {}) do n=n+1 end
  if n<2 then return nil end
  return {id='assignment_done:'..full,kind=progress and 'assignment_done_v2' or 'assignment_done',day=c.day,minute=c.minute,subject=subject,reason=reason,amount=5}
end
return M
