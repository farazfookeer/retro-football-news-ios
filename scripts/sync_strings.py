#!/usr/bin/env python3
"""Refreshes Manager0001/Resources/Localizable.xcstrings from the strings the compiler found.

Build the app first (the build writes one .stringsdata file per source file into build/), then run
this. New labels are added to the catalogue, labels no longer in the code are marked stale, and
existing translations are kept.
"""
import glob
import os
import subprocess
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
CATALOGUE = os.path.join(ROOT, "Manager0001", "Resources", "Localizable.xcstrings")
pattern = os.path.join(ROOT, "build", "Build", "Intermediates.noindex", "Manager0001.build", "Debug-iphonesimulator", "**", "*.stringsdata")
files = sorted(f for f in glob.glob(pattern, recursive=True) if "Manager0001Tests.build" not in f)
if not files:
    sys.exit("No .stringsdata files found. Build the app with -derivedDataPath build first.")
command = ["xcrun", "xcstringstool", "sync", CATALOGUE]
for f in files:
    command += ["--stringsdata", f]
subprocess.run(command, check=True)

# Labels with no words in them (symbols, bare numbers, data joined by punctuation) and lists of
# proper names are the same in every language: mark them so nobody is asked to translate them.
import json
import re

with open(CATALOGUE, encoding="utf-8") as f:
    catalogue = json.load(f)
SAME_EVERYWHERE = {"Premier League, La Liga, Serie A, Bundesliga, Ligue 1"}
for key, entry in catalogue["strings"].items():
    english = entry.get("localizations", {}).get("en", {}).get("stringUnit", {}).get("value", key)
    words = re.sub(r"%(\d+\$)?(lld|ld|d|@|lf|f)", "", english)
    if key in SAME_EVERYWHERE or not re.search(r"[A-Za-z]", words):
        entry["shouldTranslate"] = False
with open(CATALOGUE, "w", encoding="utf-8") as f:
    json.dump(catalogue, f, ensure_ascii=False, indent=2, sort_keys=True)
    f.write("\n")
print("synced", len(files), "files into", os.path.relpath(CATALOGUE, ROOT))
