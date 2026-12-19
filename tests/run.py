# Runs Sirr against the fake game in tests/mocks.lua (Lua 5.1, like the game).
#   python3 tests/run.py                 (the core with the fake language, then Arabic)
#   python3 tests/run.py --langs xx      (the core alone with the fake language: no Arabic files load)
#   python3 tests/run.py --langs xx,ar
# Prints one line per check; any line with FAILED or Error means something broke.
# The fake language (xx, tests/fake_lang.lua) is the core's own test fixture and always loads.
import argparse, os, sys
from lupa.lua51 import LuaRuntime

HERE = os.path.dirname(os.path.abspath(__file__))
ADDON = os.path.dirname(HERE)  # the repository is the addon folder

# The Arabic module's files (they move to Sirr_Arabic later); left out when "ar" isn't asked for.
ARABIC_FILES = {"Data.lua", "Letters.lua", "Trace.lua", "Arabic.lua"}

parser = argparse.ArgumentParser()
parser.add_argument("--langs", default="xx,ar", help="language definitions to load, e.g. xx or xx,ar")
langs = {l.strip() for l in parser.parse_args().langs.split(",") if l.strip()}
langs.add("xx")

toc = open(os.path.join(ADDON, "Sirr_Forever.toc"), encoding="utf-8").read()
files = [l.strip() for l in toc.splitlines() if l.strip().endswith(".lua")]
if "ar" not in langs:
    files = [f for f in files if f not in ARABIC_FILES]

lua = LuaRuntime(unpack_returned_tuples=True)
load = lua.eval("function(src, name) local f, e = loadstring(src, '@' .. name); if not f then error(e) end; return f end")
load(open(os.path.join(HERE, "mocks.lua"), encoding="utf-8").read(), "mocks.lua")()
lua.globals().LANGS = lua.table_from({l: True for l in langs})
ns = lua.table()
for f in files:
    load(open(os.path.join(ADDON, f), encoding="utf-8").read(), f)("Sirr", ns)
load(open(os.path.join(HERE, "fake_lang.lua"), encoding="utf-8").read(), "fake_lang.lua")()
print("languages:", ",".join(sorted(langs)))
failed = load(open(os.path.join(HERE, "tests.lua"), encoding="utf-8").read(), "tests.lua")(ns)
sys.exit(1 if failed else 0)
