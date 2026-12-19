#!/usr/bin/env python3
"""Writes every Egyptian phrase in Sirr's speaking contracts to one spreadsheet (CSV), for a native
speaker or tutor to check: the Arabic, how it's said, the meaning, the formal written twin, and an
empty column for their notes.

Run:  python3 tools/export_phrases.py [out.csv]      (default: sirr_phrases_to_check.csv)
"""
import csv, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from course import SPEAK  # noqa: E402

out = sys.argv[1] if len(sys.argv) > 1 else "sirr_phrases_to_check.csv"
with open(out, "w", encoding="utf-8-sig", newline="") as f:   # utf-8-sig: Excel opens the Arabic correctly
    w = csv.writer(f)
    w.writerow(["Contract", "Who says it", "Egyptian Arabic", "How it's said", "Meaning",
                "Formal written twin", "Correct? Notes"])
    n = 0
    for L in SPEAK:
        for row in L.get("p", []):
            w.writerow([L["t"], "", row[0], row[1], row[2], row[3] if len(row) > 3 and row[3] else "", ""])
            n += 1
        for row in L.get("d", []):
            who = "Rose (a woman)" if row[0] == "a" else L.get("who", "")
            w.writerow([L["t"] + " (conversation)", who, row[1], row[2], row[3], "", ""])
            n += 1
print("%d lines written to %s" % (n, out))
