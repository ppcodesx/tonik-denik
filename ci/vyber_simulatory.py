#!/usr/bin/env python3
"""Vybere iPhone a iPad simulátor s nejnovějším dostupným iOS runtime.

Vypíše řádky IPHONE_ID=..., IPAD_ID=..., IPHONE_NAME=..., IPAD_NAME=...
(vhodné pro $GITHUB_ENV).
"""
import json
import re
import subprocess
import sys

data = json.loads(subprocess.check_output(
    ["xcrun", "simctl", "list", "devices", "available", "-j"]))


def verze(runtime):
    m = re.search(r"\.iOS-(\d+)-(\d+)(?:-(\d+))?$", runtime)
    return tuple(int(x or 0) for x in m.groups()) if m else None


def poradi_iphone(jmeno):
    # Preferuj běžný model "iPhone NN Pro", pak "iPhone NN", pak ostatní.
    if re.fullmatch(r"iPhone \d+ Pro", jmeno):
        return 0
    if re.fullmatch(r"iPhone \d+", jmeno):
        return 1
    return 2


def poradi_ipad(jmeno):
    if jmeno.startswith("iPad Pro 11") or jmeno.startswith("iPad Pro (11"):
        return 0
    if jmeno.startswith("iPad Air"):
        return 1
    if jmeno.startswith("iPad Pro"):
        return 2
    return 3


runtimy = sorted(((verze(r), r) for r in data["devices"] if verze(r)), reverse=True)
for v, runtime in runtimy:
    zarizeni = data["devices"][runtime]
    iphony = sorted((poradi_iphone(d["name"]), d["name"], d["udid"])
                    for d in zarizeni if d["name"].startswith("iPhone"))
    ipady = sorted((poradi_ipad(d["name"]), d["name"], d["udid"])
                   for d in zarizeni if d["name"].startswith("iPad"))
    if iphony and ipady:
        print(f"IPHONE_ID={iphony[0][2]}")
        print(f"IPHONE_NAME={iphony[0][1]} (iOS {'.'.join(map(str, v))})")
        print(f"IPAD_ID={ipady[0][2]}")
        print(f"IPAD_NAME={ipady[0][1]} (iOS {'.'.join(map(str, v))})")
        sys.exit(0)

sys.exit("Nenalezen iOS runtime s iPhone i iPad simulátorem")
