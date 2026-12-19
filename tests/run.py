# Runs Sirr's core against the fake game in tests/mocks.lua (Lua 5.1, like the game), with the
# core's own made-up language (tests/fake_lang.lua). Language modules (Sirr: Arabic, ...) have their
# own tests in their repositories, which load this core the same way.
#   python3 tests/run.py
# Prints one line per check; any line with FAILED or Error means something broke.
import os, sys
from lupa.lua51 import LuaRuntime

HERE = os.path.dirname(os.path.abspath(__file__))
ADDON = os.path.dirname(HERE)  # the repository is the addon folder

toc = open(os.path.join(ADDON, "Sirr_Forever.toc"), encoding="utf-8").read()
files = [l.strip() for l in toc.splitlines() if l.strip().endswith(".lua") and not l.startswith("#")]

lua = LuaRuntime(unpack_returned_tuples=True)
# Lua's print and Python's print share one output: both write whole lines at once, so on
# GitHub's servers (other buffer sizes) a line is never split by the other's output.
sys.stdout.reconfigure(line_buffering=True)
lua.execute('io.stdout:setvbuf("line")')
load = lua.eval("function(src, name) local f, e = loadstring(src, '@' .. name); if not f then error(e) end; return f end")
load(open(os.path.join(HERE, "mocks.lua"), encoding="utf-8").read(), "mocks.lua")()
lua.globals().MOCK.addonDirs.Sirr = ADDON
ns = lua.table()
for f in files:
    load(open(os.path.join(ADDON, f), encoding="utf-8").read(), f)("Sirr", ns)
load(open(os.path.join(HERE, "fake_lang.lua"), encoding="utf-8").read(), "fake_lang.lua")()
# each toc's "## Version:", for the check that they match Sirr.version
import re
G = lua.globals()
G.TOC_VERSIONS = lua.table_from([
    (re.search(r"^## Version:\s*(\S+)", open(os.path.join(ADDON, t), encoding="utf-8").read(), re.M) or [None, "none"])[1]
    for t in ("Sirr.toc", "Sirr_Forever.toc")])
failed = load(open(os.path.join(HERE, "tests.lua"), encoding="utf-8").read(), "tests.lua")(ns)
sys.exit(1 if failed else 0)
