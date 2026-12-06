"""Build the talent trees for the stats page's talent planner.

Usage:
    python tools/talents.py

Writes download-page/talents.json: for every class, its three trees in the
game's order, each talent's position, ranks, per-rank text, icon, the points
its tier needs and the talent it requires, plus the icons as data: URIs (the
artifact viewer doesn't load separate images).

Everything comes from Wowhead's Forever talent calculator data
(nether.wowhead.com/data/talents-classic, dataEnv=16), so it follows Forever's
reworked trees rather than original Classic's. talents.json holds Blizzard's
text and art, so it's gitignored and only published with the private page.
Icons are cached in dist/talent-icons/.

Needs network access to nether.wowhead.com and wow.zamimg.com.
"""
import base64
import json
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "download-page" / "talents.json"
ICONS = ROOT / "dist" / "talent-icons"
DATA = "https://nether.wowhead.com/data/talents-classic?dataEnv=16&locale=0"
UA = {"User-Agent": "Mozilla/5.0 (stats page talent build)"}

# tree ids in the game's tab order, with their names
TREES = {
    "WARRIOR": [(161, "Arms"), (164, "Fury"), (163, "Protection")],
    "PALADIN": [(382, "Holy"), (383, "Protection"), (381, "Retribution")],
    "HUNTER": [(361, "Beast Mastery"), (363, "Marksmanship"), (362, "Survival")],
    "ROGUE": [(182, "Assassination"), (181, "Combat"), (183, "Subtlety")],
    "PRIEST": [(201, "Discipline"), (202, "Holy"), (203, "Shadow")],
    "SHAMAN": [(261, "Elemental"), (263, "Enhancement"), (262, "Restoration")],
    "MAGE": [(81, "Arcane"), (41, "Fire"), (61, "Frost")],
    "WARLOCK": [(302, "Affliction"), (303, "Demonology"), (301, "Destruction")],
    "DRUID": [(283, "Balance"), (281, "Feral Combat"), (282, "Restoration")],
}


def get(url):
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=30) as r:
        return r.read()


def main():
    raw = get(DATA).decode("utf-8")
    data, _ = json.JSONDecoder().raw_decode(raw[raw.index(",") + 1:])
    talents = data["talents"]
    out, icons = {}, set()
    for cls, trees in TREES.items():
        out[cls] = []
        for tid, name in trees:
            T = talents[str(tid)]
            pos = {t["id"]: (t["row"], t["col"]) for t in T.values()}
            rows = []
            for t in sorted(T.values(), key=lambda t: (t["row"], t["col"])):
                req = t.get("requires") or []
                pre = pos.get(req[0]["id"]) if req else None
                descs = t.get("descriptions") or {}
                rows.append({
                    "n": t["name"], "row": t["row"], "col": t["col"], "max": len(t["ranks"]),
                    "need": t.get("requiredPoints", t["row"] * 5),
                    "pre": [pre[0], pre[1], req[0].get("qty", 1)] if pre else None,
                    "icon": t.get("icon"), "spell": t["ranks"][0] if t["ranks"] else None,
                    "ranks": [descs.get(str(i + 1), "") for i in range(len(t["ranks"]))],
                })
                if t.get("icon"):
                    icons.add(t["icon"])
            out[cls].append({"id": tid, "name": name, "talents": rows})
        print(f"{cls}: " + ", ".join(f"{T['name']} {len(T['talents'])}" for T in out[cls]))
    ICONS.mkdir(parents=True, exist_ok=True)
    icon_data, failed = {}, 0
    for name in sorted(icons):
        path = ICONS / f"{name}.jpg"
        if not path.exists():
            try:
                path.write_bytes(get(f"https://wow.zamimg.com/images/wow/icons/medium/{name}.jpg"))
            except Exception:
                failed += 1
                continue
        icon_data[name] = "data:image/jpeg;base64," + base64.b64encode(path.read_bytes()).decode()
    OUT.write_text(json.dumps({"source": "Wowhead's Forever talent calculator data", "classes": out,
                               "iconData": icon_data}, separators=(",", ":")), encoding="utf-8")
    print(f"{OUT.relative_to(ROOT)}: {sum(len(v) for v in out.values())} trees, {len(icon_data)} icons"
          + (f", {failed} icons failed" if failed else ""))


if __name__ == "__main__":
    main()
