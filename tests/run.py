# Runs Sirr against the fake game in tests/mocks.lua (Lua 5.1, like the game).
#   python3 tests/run.py
# Prints one line per check; any line with FAILED or Error means something broke.
import os, sys
from lupa.lua51 import LuaRuntime

HERE = os.path.dirname(os.path.abspath(__file__))
ADDON = os.path.dirname(HERE)  # the repository is the addon folder

toc = open(os.path.join(ADDON, "Sirr_Forever.toc"), encoding="utf-8").read()
files = [l.strip() for l in toc.splitlines() if l.strip().endswith(".lua")]

lua = LuaRuntime(unpack_returned_tuples=True)
load = lua.eval("function(src, name) local f, e = loadstring(src, '@' .. name); if not f then error(e) end; return f end")
load(open(os.path.join(HERE, "mocks.lua"), encoding="utf-8").read(), "mocks.lua")()
ns = lua.table()
for f in files:
    load(open(os.path.join(ADDON, f), encoding="utf-8").read(), f)("Sirr", ns)
load(open(os.path.join(HERE, "fake_lang.lua"), encoding="utf-8").read(), "fake_lang.lua")()
failed = load(open(os.path.join(HERE, "tests.lua"), encoding="utf-8").read(), "tests.lua")(ns)
sys.exit(1 if failed else 0)
