assert(arg and #arg>0,'Pass Lua source paths')
for _,path in ipairs(arg) do
  local chunk,err=loadfile(path)
  assert(chunk,path..': '..tostring(err))
end
print('PASS: syntax of '..#arg..' Lua files')
