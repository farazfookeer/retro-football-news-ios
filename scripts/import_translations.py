#!/usr/bin/env python3
"""Puts a set of translations into the string catalogue.

Usage: python3 scripts/import_translations.py <language code> <file.json>
The JSON file maps each catalogue key to its translation. Keys that are not in the catalogue are
reported and skipped. Run scripts/check_localisation.py afterwards.
"""
import json
import os
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
CATALOGUE = os.path.join(ROOT, "Manager0001", "Resources", "Localizable.xcstrings")
language, path = sys.argv[1], sys.argv[2]
with open(CATALOGUE, encoding="utf-8") as f:
    catalogue = json.load(f)
with open(path, encoding="utf-8") as f:
    translations = json.load(f)
unknown = 0
for key, value in translations.items():
    entry = catalogue["strings"].get(key)
    if entry is None:
        print("not in the catalogue:", repr(key))
        unknown += 1
        continue
    entry.setdefault("localizations", {})[language] = {"stringUnit": {"state": "translated", "value": value}}
with open(CATALOGUE, "w", encoding="utf-8") as f:
    json.dump(catalogue, f, ensure_ascii=False, indent=2, sort_keys=True)
    f.write("\n")
print("imported %d %s translations, %d unknown keys" % (len(translations) - unknown, language, unknown))
