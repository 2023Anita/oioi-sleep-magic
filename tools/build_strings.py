#!/usr/bin/env python3
"""Builds SleepMagic/Resources/Localizable.xcstrings and InfoPlist.xcstrings from
tools/strings_data.py, and checks that every LS("…") key used in Swift has a translation.

  python3 tools/build_strings.py          write the catalogs
  python3 tools/build_strings.py --check  fail if a key is missing or the catalogs are stale
"""
import json, pathlib, re, sys
sys.path.insert(0, str(pathlib.Path(__file__).parent))
from strings_data import T, INFO

root = pathlib.Path(__file__).resolve().parent.parent
res = root / "SleepMagic" / "Resources"


def unit(v):
    return {"stringUnit": {"state": "translated", "value": v}}


def build():
    strings = {}
    for k, (en, zh, ja) in T.items():
        strings[k] = {"extractionState": "manual",
                      "localizations": {"en": unit(en or k), "zh-Hans": unit(zh), "ja": unit(ja)}}
    loc = json.dumps({"sourceLanguage": "en", "strings": dict(sorted(strings.items())), "version": "1.0"},
                     ensure_ascii=False, indent=2) + "\n"
    istrings = {}
    for k, (en, zh, ja) in INFO.items():
        istrings[k] = {"comment": "Info.plist", "extractionState": "manual",
                       "localizations": {"en": unit(en), "zh-Hans": unit(zh), "ja": unit(ja)}}
    info = json.dumps({"sourceLanguage": "en", "strings": istrings, "version": "1.0"},
                      ensure_ascii=False, indent=2) + "\n"
    return loc, info


def used_keys():
    keys = set()
    for p in list(root.glob("SleepMagic/**/*.swift")) + list(root.glob("SleepMagicWidgets/**/*.swift")) + list(root.glob("Shared/*.swift")):
        for m in re.finditer(r'LS\("((?:[^"\\]|\\.)*)"\)', p.read_text(encoding="utf-8")):
            k = m.group(1)
            if "\\(" in k:
                continue  # dynamic keys (why.<rule>) are listed below
            keys.add(k)
    for r in ["S1", "S2", "S3", "S4R", "S4D", "R1", "R2", "A1", "A2", "A3", "B1", "H1"]:
        keys.add(f"why.{r}")
    return keys


if __name__ == "__main__":
    loc, info = build()
    missing = sorted(used_keys() - set(T))
    if missing:
        print("Missing translations:\n  " + "\n  ".join(missing))
        sys.exit(1)
    if "--check" in sys.argv:
        ok = (res / "Localizable.xcstrings").read_text(encoding="utf-8") == loc and \
             (res / "InfoPlist.xcstrings").read_text(encoding="utf-8") == info
        if not ok:
            sys.exit("String catalogs are stale: run python3 tools/build_strings.py")
        print("String catalogs are up to date")
    else:
        (res / "Localizable.xcstrings").write_text(loc, encoding="utf-8")
        (res / "InfoPlist.xcstrings").write_text(info, encoding="utf-8")
        print(f"Localizable: {len(T)} keys; InfoPlist: {len(INFO)} keys")
