// Runs the tests: node run.js [path to Wuber's folder]. -v also shows what they print.
const fs = require('fs')
const path = require('path')
const { lua, lauxlib, lualib, to_luastring, to_jsstring } = require('fengari')

const args = process.argv.slice(2)
const verbose = args.includes('-v')
const addon = path.resolve(__dirname, '..')
const wuber = path.resolve(args.find(a => a !== '-v') || path.join(addon, '..', 'Wuber'))
if (!fs.existsSync(path.join(wuber, 'UI', 'Map', 'Map.lua'))) {
  console.error(`Wuber 3.0.0 or newer not found in ${wuber}`)
  process.exit(2)
}

const tests = [
  ['map', 'map_test.lua', {}, 'stub.lua'],
  ['old Wuber', 'map_test.lua', { OLDV: '2.9.33' }, 'stub.lua'],
  ['status', 'status_test.lua', {}, 'stub.lua'],
  ['speed and options', 'speed_test.lua', {}, 'stub.lua'],
  ['cache', 'cache_test.lua', {}],
]

let failed = 0
for (const [name, file, globals, before] of tests) {
  const L = lauxlib.luaL_newstate()
  lualib.luaL_openlibs(L)
  const setFunction = (key, fn) => { lua.lua_pushjsfunction(L, fn); lua.lua_setglobal(L, to_luastring(key)) }
  setFunction('READ', L => {
    lua.lua_pushstring(L, to_luastring(fs.readFileSync(to_jsstring(lua.lua_tostring(L, 1)), 'utf8')))
    return 1
  })
  if (!verbose) setFunction('print', () => 0)
  for (const [key, value] of Object.entries({ ADDON: addon, WUBER: wuber, ...globals })) {
    lua.lua_pushstring(L, to_luastring(value))
    lua.lua_setglobal(L, to_luastring(key))
  }
  const read = f => fs.readFileSync(path.join(__dirname, f), 'utf8')
  // (one chunk, so that the test sees the stand-in's locals)
  const source = to_luastring((before ? read(before) : '') + read(file))
  const bad = lauxlib.luaL_loadbuffer(L, source, null, to_luastring('@' + file)) || lua.lua_pcall(L, 0, 0, 0)
  if (bad) failed++
  console.log(bad ? `FAIL ${name}: ${to_jsstring(lua.lua_tostring(L, -1))}` : `ok   ${name}`)
}
process.exit(failed ? 1 : 0)
