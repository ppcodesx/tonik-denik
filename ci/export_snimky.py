#!/usr/bin/env python3
"""Zkopíruje přílohy exportované z .xcresult do složky s čitelnými názvy.

Použití: export_snimky.py <slozka_exportu> <cilova_slozka>
"""
import json
import pathlib
import re
import shutil
import sys

zdroj = pathlib.Path(sys.argv[1])
cil = pathlib.Path(sys.argv[2])
cil.mkdir(parents=True, exist_ok=True)

manifest = json.loads((zdroj / "manifest.json").read_text())
pocet = 0
for test in manifest:
    for priloha in test.get("attachments", []):
        soubor = zdroj / priloha["exportedFileName"]
        nazev = priloha.get("suggestedHumanReadableName") or soubor.name
        # "iPhone-01-Denik_0_<UUID>.png" -> "iPhone-01-Denik.png"
        nazev = re.sub(r"_\d+_[0-9A-Fa-f-]{36}(?=\.\w+$)", "", nazev)
        # Znaky, které upload-artifact nepovolí (", :, <, >, |, *, ?, konce řádků).
        nazev = re.sub(r'[":<>|*?\r\n]', "_", nazev)
        cesta = cil / nazev
        i = 2
        while cesta.exists():
            cesta = cil / f"{cesta.stem}-{i}{cesta.suffix}"
            i += 1
        shutil.copy(soubor, cesta)
        pocet += 1
print(f"Exportováno snímků: {pocet}")
