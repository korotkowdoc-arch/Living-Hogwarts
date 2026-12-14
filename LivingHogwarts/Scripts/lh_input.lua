-- Debounce an opt-in native gamepad chord. Input is read only, never consumed.
local I={}
local allowed={
  Gamepad_LeftThumbstick=true,Gamepad_RightThumbstick=true,
  Gamepad_LeftShoulder=true,Gamepad_RightShoulder=true,
  Gamepad_DPad_Up=true,Gamepad_DPad_Down=true,Gamepad_DPad_Left=true,Gamepad_DPad_Right=true,
  Gamepad_Special_Left=true,Gamepad_Special_Right=true,
  Gamepad_FaceButton_Bottom=true,Gamepad_FaceButton_Right=true,
  Gamepad_FaceButton_Left=true,Gamepad_FaceButton_Top=true
}
function I.validate(cfg)
  if type(cfg)~='table' or type(cfg.keys)~='table' or #cfg.keys~=2 or cfg.keys[1]==cfg.keys[2] then return false end
  if not allowed[cfg.keys[1]] or not allowed[cfg.keys[2]] then return false end
  if type(cfg.hold)~='number' or cfg.hold~=cfg.hold or cfg.hold<0.7 or cfg.hold>2.5 then return false end
  return true
end
function I.new() return {armed=false} end
function I.reset(i) i.armed=false end
function I.sample(i,a,b,hold,ready)
  -- After load, pause or missing API, require complete release before arming.
  if type(a)~='number' or type(b)~='number' or a~=a or b~=b or a<0 or b<0 or not ready then
    I.reset(i); return false
  end
  if a==0 and b==0 then i.armed=true; return false end
  if i.armed and a>=hold and b>=hold then i.armed=false; return true end
  return false
end
return I
