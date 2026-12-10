#!/usr/bin/env python3
"""Checks the string catalogue: every label must have a Spanish, Italian, German and French
translation, with the same placeholders as the English key, and no em-dashes."""
import json
import os
import re
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
CATALOGUE = os.path.join(ROOT, "Manager0001", "Resources", "Localizable.xcstrings")
LANGUAGES = ["es", "it", "de", "fr"]
SPEC = re.compile(r"%(?:(\d+)\$)?(lld|ld|d|@|lf|f|%)")


def placeholders(text):
    """Placeholder types by position, so "%1$@ %2$lld" and "%@ %lld" compare equal."""
    found = [m for m in SPEC.finditer(text) if m.group(2) != "%"]
    if any(m.group(1) for m in found):
        return sorted((int(m.group(1) or 0), m.group(2)) for m in found)
    return [(i + 1, m.group(2)) for i, m in enumerate(found)]


catalogue = json.load(open(CATALOGUE, encoding="utf-8"))
problems = []
count = 0
for key, entry in sorted(catalogue["strings"].items()):
    if entry.get("extractionState") == "stale" or entry.get("shouldTranslate") is False:
        continue
    count += 1
    for language in LANGUAGES:
        unit = entry.get("localizations", {}).get(language, {}).get("stringUnit")
        if not unit or not unit.get("value"):
            problems.append("%s: missing for %r" % (language, key))
            continue
        value = unit["value"]
        english = entry.get("localizations", {}).get("en", {}).get("stringUnit", {}).get("value", key)
        if placeholders(value) != placeholders(english):
            problems.append("%s: placeholders differ for %r -> %r" % (language, key, value))
        if chr(0x2014) in value:
            problems.append("%s: em-dash in %r" % (language, value))
for line in problems:
    print(line)
print("%d labels, %d problems" % (count, len(problems)))
sys.exit(1 if problems else 0)
