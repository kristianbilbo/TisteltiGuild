// Uso: node tests/test_realm_empty.cjs <fengari-web.js> [directorio instalado]
global.window = {};
const fs = require('fs'), path = require('path');
const f = require(path.resolve(process.argv[2]));
const root = path.resolve(__dirname, '..');
const installed = process.argv[3] && path.resolve(process.argv[3]);
const L = f.lauxlib.luaL_newstate();
f.lualib.luaL_openlibs(L);
const source = fs.readFileSync(path.join(root, 'Gestion.lua'), 'utf8').split('local function value()')[0];
f.lua.lua_pushstring(L, f.to_luastring(source));
f.lua.lua_setglobal(L, f.to_luastring('source'));
const test = fs.readFileSync(path.join(__dirname, 'test_realm_empty.lua'), 'utf8').replace(/^\uFEFF/, '');
if (f.lauxlib.luaL_dostring(L, f.to_luastring(test))) throw Error(f.lua.lua_tojsstring(L, -1));
// Valida el conjunto que se instalará, sin incorporar borradores ajenos al arreglo.
const base = installed || root;
for (const name of fs.readdirSync(base).filter(n => n.endsWith('.lua'))) {
    const folder = ['Gestion.lua', 'Equipo.lua'].includes(name) ? root : base;
    const code = fs.readFileSync(path.join(folder, name), 'utf8');
    if (f.lauxlib.luaL_loadbuffer(L, f.to_luastring(code), null, f.to_luastring(name))) throw Error(f.lua.lua_tojsstring(L, -1));
    f.lua.lua_settop(L, 0);
}
console.log('OK: sintaxis de todos los módulos del conjunto a instalar (Lua 5.3)');
