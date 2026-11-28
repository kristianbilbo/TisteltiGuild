"""Ejecuta todas las pruebas en procesos aislados y devuelve error si falla alguna."""
from pathlib import Path
import subprocess
import sys
from lupa.lua51 import LuaRuntime

root = Path(__file__).resolve().parents[1]
failed = []
for test in sorted((root / "tests").glob("test_*.py")):
    if subprocess.run([sys.executable, str(test)], cwd=root).returncode:
        failed.append(test.name)
lua = LuaRuntime()
lua.globals().source = (root / "Gestion.lua").read_text(encoding="utf-8").split("local function value()")[0]
try:
    lua.execute((root / "tests/test_realm_empty.lua").read_text(encoding="utf-8-sig"))
except Exception as error:
    print(error)
    failed.append("test_realm_empty.lua")
if failed:
    sys.exit("Fallos: " + ", ".join(failed))
print("Todas las pruebas superadas (Lua 5.1).")
