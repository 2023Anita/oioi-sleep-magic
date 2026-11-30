#!/usr/bin/env python3
"""Builds SleepMagic/Resources/copy.json from the three user-approved copy libraries
in docs/copy-library/{zh,en,ja}.md. The line text is copied verbatim; only the
{placeholders} are renamed to language-neutral keys the app fills in.

Run from anywhere:  python3 tools/build_copy.py          (writes copy.json)
                    python3 tools/build_copy.py --check  (fails if copy.json is stale)
"""
import json, pathlib, re, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SRC = ROOT / "docs" / "copy-library"
OUT = ROOT / "SleepMagic" / "Resources" / "copy.json"

# The 19 states, in the order their bold headers appear in every library.
STATES = [
    "S1.ok", "S1.short", "S1.long",
    "S2.good", "S2.fair", "S2.low",
    "S3.few", "S3.many",
    "S4.rem", "S4.deep",
    "R1.sri", "R2.jetlag",
    "A1.met", "A1.below",
    "A2.steps", "A3.daylight",
    "B1.same", "B1.different",
    "H1.rhr",
]

# language placeholder -> neutral key
PLACEHOLDERS = {
    "zh": {"时长": "duration", "差值": "gap", "效率": "efficiency", "醒着时长": "awake_time",
           "次数": "count", "REM时长": "rem_time", "REM占比": "rem_pct", "深睡时长": "deep_time",
           "SRI": "sri", "变化": "change", "小时数": "hours", "分钟": "minutes", "步数": "steps",
           "距离": "distance", "指标": "metric", "数值": "value"},
    "en": {k: k for k in ["duration", "gap", "efficiency", "awake_time", "count", "rem_time", "rem_pct",
                          "deep_time", "sri", "change", "hours", "minutes", "steps", "distance",
                          "metric", "value"]},
    "ja": {"時間": "duration", "差": "gap", "効率": "efficiency", "起きていた時間": "awake_time",
           "回数": "count", "REM時間": "rem_time", "REM割合": "rem_pct", "深睡時間": "deep_time",
           "SRI": "sri", "変化": "change", "時間差": "hours", "分": "minutes", "歩数": "steps",
           "距離": "distance", "指標": "metric", "数値": "value"},
}
PREFIX = re.compile(r"^(S\d|R\d|A\d|B\d|H\d|N\d)\s*[-·・]\s*")
# Section 7: local-notification reminders, in this order.
REMINDERS = ["bedtime", "morning", "weekly"]


def convert(text, lang):
    def rep(m):
        key = m.group(1)
        if key not in PLACEHOLDERS[lang]:
            raise SystemExit(f"[{lang}] unknown placeholder {{{key}}} in: {text}")
        return "{" + PLACEHOLDERS[lang][key] + "}"
    return re.sub(r"\{([^{}]+)\}", rep, text)


def parse(lang):
    lines = (SRC / f"{lang}.md").read_text(encoding="utf-8").splitlines()
    states, notices, reminders = [], [], []
    cur = None
    in_notices = False
    in_reminders = False
    for raw in lines:
        s = raw.strip()
        if s.startswith("## "):
            in_reminders = s.startswith("## 7") or s.startswith("## 七")
            in_notices = not in_reminders and (s.startswith("## 6") or "固定" in s or "Fixed notices" in s)
            cur = None
            continue
        if in_reminders:
            m = re.match(r"^\*\*(.+?)\*\*", s)
            if m:
                cur = {"title": PREFIX.sub("", m.group(1).strip()), "lines": []}
                reminders.append(cur)
                continue
            m = re.match(r"^(\d+)\.\s+(.*)$", s)
            if m and cur is not None:
                text = m.group(2).strip()
                if re.search(r"[0-9０-９{}]", text):
                    raise SystemExit(f"[{lang}] reminder lines must not contain numbers or placeholders: {text}")
                cur["lines"].append(text)
            continue
        if in_notices:
            if s.startswith("- "):
                notices.append(s[2:].strip())
            continue
        m = re.match(r"^\*\*(.+?)\*\*", s)
        if m:
            title = PREFIX.sub("", m.group(1).strip())
            cur = {"title": title, "lines": [], "note": None}
            states.append(cur)
            continue
        if cur is None:
            continue
        m = re.match(r"^(\d+)\.\s+(.*)$", s)
        if m:
            cur["lines"].append(convert(m.group(2).strip(), lang))
        elif s.startswith("注：") or s.startswith("Note:"):
            cur["note"] = s
    if len(states) != len(STATES):
        raise SystemExit(f"[{lang}] expected {len(STATES)} states, found {len(states)}")
    for st in states:
        if len(st["lines"]) != 4:
            raise SystemExit(f"[{lang}] state '{st['title']}' has {len(st['lines'])} lines, expected 4")
    if len(notices) != 3:
        raise SystemExit(f"[{lang}] expected 3 fixed notices, found {len(notices)}")
    if len(reminders) != len(REMINDERS) or any(len(r["lines"]) != 4 for r in reminders):
        raise SystemExit(f"[{lang}] expected 3 reminder types with 4 lines each in section 7")
    out = {}
    for sid, st in zip(STATES, states):
        d = {"title": st["title"], "lines": st["lines"]}
        if st["note"]:
            d["note"] = st["note"]
        out[sid] = d
    return {"states": out, "notices": notices,
            "reminders": {k: {"title": r["title"], "lines": r["lines"]} for k, r in zip(REMINDERS, reminders)}}


def build():
    data = {"version": 1, "source": "docs/copy-library/{zh,en,ja}.md (user-approved 2026-11-30)",
            "languages": {"zh-Hans": parse("zh"), "en": parse("en"), "ja": parse("ja")}}
    return json.dumps(data, ensure_ascii=False, indent=1, sort_keys=False) + "\n"


if __name__ == "__main__":
    text = build()
    if "--check" in sys.argv:
        if not OUT.exists() or OUT.read_text(encoding="utf-8") != text:
            raise SystemExit("copy.json is stale: run python3 tools/build_copy.py")
        print("copy.json is up to date")
    else:
        OUT.write_text(text, encoding="utf-8")
        print(f"wrote {OUT.relative_to(ROOT)}")
