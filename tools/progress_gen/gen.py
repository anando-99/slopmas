import json, csv, sys, re, os
sys.path.insert(0, os.path.dirname(__file__))
from gen_items import *
from gen_kpis import *
from gen_misc import *

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../godot/")
text = {}

def num(s):
    try:
        f = float(s)
        return int(f) if f == int(f) and "." not in s else f
    except ValueError:
        return s

def icon(s):
    out = []
    for row in P(s):
        out.append([row[0]] + [num(x) for x in row[1:]])
    return out

def props(s):
    out = []
    for row in P(s):
        out.append([row[0]] + [num(x) if not re.fullmatch(r"[0-9a-f]{6}", x) else x for x in row[1:]])
    return out

items = []
slots = {}
for (id, name, flavor, ic, levels) in TOOLS:
    lv = []
    text["PG_I_" + id] = name
    text["PG_I_" + id + "_F"] = flavor
    for i, (price, cond, fx, desc) in enumerate(levels):
        d = {"price": price}
        d.update(cond)
        d["fx"] = fx
        lv.append(d)
        text["PG_I_%s_D%d" % (id, i + 1)] = desc
    items.append({"id": id, "kind": "tool", "icon": icon(ic), "levels": lv})

for (id, slot, name, flavor, price, cond, look, ic, desc) in LOOKS:
    text["PG_I_" + id] = name
    text["PG_I_" + id + "_F"] = flavor
    text["PG_I_" + id + "_D1"] = desc
    d = {"price": price}
    d.update(cond)
    it = {"id": id, "kind": "look", "slot": slot, "icon": icon(ic), "levels": [d]}
    if slot == "room":
        room = dict(look)
        room["props"] = props(room["props"])
        it["room"] = room
    else:
        it["look"] = look
    items.append(it)

for n, (id, name, flavor, price, cond, desc, pr, ic, line) in enumerate(JUNK):
    text["PG_I_" + id] = name
    text["PG_I_" + id + "_F"] = flavor
    text["PG_I_" + id + "_D1"] = desc
    text["PG_J_" + id] = line
    d = {"price": price}
    d.update(cond)
    items.append({"id": id, "kind": "junk", "icon": icon(ic), "levels": [d], "props": props(pr), "shelf": n})

def scale(p):
    if p < 800:
        return p
    if p < 2000:
        return int(round(p * 1.5 / 50) * 50)
    if p < 5000:
        return int(round(p * 2.5 / 100) * 100)
    return int(round(p * 4 / 500) * 500)

for it in items:
    for lv in it["levels"]:
        lv["price"] = scale(lv["price"])

# an endless sink for whoever has everything: each level is another joke about what Kevin bought
FUND = [(12000, "Kevin has bought a hat. It is a good hat. Kevin is wearing it wrong."), (16000, "Kevin has bought a second hat. For the first hat."),
        (22000, "Kevin has bought a van. Nobody knows where it is."), (30000, "Kevin has bought a van's worth of snacks."), (40000, "Kevin has bought a small island. It is a roundabout."),
        (55000, "Kevin has bought the roundabout's naming rights."), (75000, "Kevin has bought a statue of Kevin. It looks tired."), (100000, "Kevin has bought everything. Kevin is sorry.")]
text["PG_I_kevin_fund"] = "Kevin's Fund"
text["PG_I_kevin_fund_F"] = "A jar for Kevin. He asked for nothing. He is very good at it."
text["PG_J_kevin_fund"] = "Gretchen: 'Thank you for contributing to Kevin. He is going to put it somewhere safe. We hope.'"
for i, (p, d) in enumerate(FUND):
    text["PG_I_kevin_fund_D%d" % (i + 1)] = d
items.append({"id": "kevin_fund", "kind": "junk", "icon": icon("b,28,30,40,50,dff2ff;b,26,22,44,10,d3182b;c,48,56,10,ffd21a;c,40,64,7,ffd21a"),
    "levels": [dict(price=p, rank=5) for (p, d) in FUND],
    "props": props("cyl,0.2,0.26,0.2,0,0.13,0,dff2ff;cyl,0.22,0.04,0.22,0,0.28,0,d3182b;cyl,0.1,0.02,0.1,0.03,0.08,0.02,ffd21a,0.4;cyl,0.1,0.02,0.1,-0.04,0.12,-0.02,ffd21a,0.4;kface,0.18,1.0,0,0.42,0"), "shelf": 14})

gifts = []
for (id, rank, name, flavor, spec) in GIFTS:
    text["PG_I_" + id] = name
    text["PG_I_" + id + "_F"] = flavor
    text["PG_I_" + id + "_D1"] = RANK_GIFT_TEXT[rank]
    room = dict(spec)
    room["props"] = props(room["props"])
    items.append({"id": id, "kind": "gift", "rank": rank, "levels": [{"price": 0}], "room": room})

for s, n in {"mittens": "Mittens", "sleeves": "Sleeves", "brim": "Hat brim", "finger": "Foam finger", "room": "Workshop"}.items():
    text["PG_SLOT_" + s] = n

kpis = []
for (id, tier, t, spec) in K:
    d = {"id": id, "tier": tier}
    d.update(spec)
    kpis.append(d)
    text["PG_K_" + id] = t
for i, s in enumerate(DONE):
    text["PG_KDONE_%d" % (i + 1)] = s
for i, s in enumerate(BONUS):
    text["PG_KBONUS_%d" % (i + 1)] = s

ms = []
for (id, kind, key, n, reward, name, t) in MS:
    ms.append({"id": id, "kind": kind, "key": key, "n": n, "reward": reward})
    text["PG_M_" + id] = name
    text["PG_M_" + id + "_D"] = t

col = {}
for cat, rows in COL.items():
    col[cat] = [r[0] for r in rows]
    for (id, name, clue, blurb) in rows:
        text["PG_C_%s_%s" % (cat, id)] = name
        text["PG_C_%s_%s_CLUE" % (cat, id)] = clue
        text["PG_C_%s_%s_BLURB" % (cat, id)] = blurb
text["PG_C_memos_CLUE"] = MEMO_CLUE
text["PG_C_memos_BLURB"] = MEMO_BLURB
for c, n in CAT_NAMES.items():
    text["PG_CAT_" + c] = n

for k2, v in UI.items():
    text[("PG_" + k2) if not (k2.startswith("PG_") or k2.startswith("REASON_")) else k2] = v

BRL = ["Welcome to the break room. The break is the room. The room is the break.", "Spend freely. Your rank does not notice. We checked the rank.",
       "Nothing in the catalogue is a good idea. All of it is available.", "This is the part of the day where HR pretends to care about your needs.",
       "Press the big button to go back to work. It is the only button that does anything.", "I stocked up on aura-adjacent products. They are not aura. They are adjacent.",
       "A reminder that the break room is not a benefit. It is a room.", "Kevin was here earlier. He bought the chair. The chair was not for sale."]
for i, s in enumerate(BRL):
    text["PG_BR_LINE_%d" % (i + 1)] = s
RANKUP = {3: "Assistant to the Vibe. I have reviewed your vibe. It was fine.", 4: "Regional Rizz Manager. The region is this room. The rizz is a rumour.",
          5: "Sigma, fixed-term. The term is a mystery. The fixed part is you.", 6: "Him. We cannot explain it either. Please keep going.", 7: "Him, but with dental. Fully covered. We do not know by whom."}
for r, s in RANKUP.items():
    text["PG_RANKUP_%d" % r] = s
text["PG_RANKUP_1"] = "Background elf. Furniture, but promoted to the background."
text["PG_RANKUP_2"] = "Mid. It is a start."
text["PG_INTRO_1"] = "New: the Break Room. Between shifts you may spend aura here. It does not lower your rank. Nobody can explain why."
text["PG_INTRO_KPI"] = "New: KPIs. Three small targets per shift. HR calls them personal. They are not."
text["PG_KEEP"] = "(kept)"

cfg = {
    "kpi": {"slots": 3, "queue": 3, "bonus": 1500, "overtime_bonus": 900, "tier_pay": {"easy": 250, "tricky": 600, "silly": 400}, "recent": 8, "calm_wait": 0.0,
            "supply_at": [0.08, 0.4, 0.7], "poll": 0.25},
    "wallet": {"rate": 1.0},
    "break": {"page": 6, "showcase": 1.5},
    "stats": {"accepted": "shipped", "rejected": "rejected", "bananaslip": "falls", "bonked": "bonks", "fish": "fish", "cocoa": "cocoas", "snatched": "snatches",
              "heist": "heists", "bitten": "bites", "pressed": "presses", "taped": "taped", "glued": "glued", "lifted": "lifts", "threw": "throws"},
    "shelf": {"at": [2.15, 1.25, -4.42], "step": 0.44, "per_row": 5, "row_height": 0.47, "rows": 3},
    "props": {"ceiling": 3.42},
    "incidents": col["incidents"],
    "default": {"sleeve": "1f9a38", "mitten": "e61f26", "cuff": "f7f7f7"},
}
data = {"tuning": {"progress": dict(cfg, items=items, kpis=kpis, milestones=ms, collection=col)}}

# keep the json readable: one entry per line
def dump(v, depth=0, flat=2):
    pad = "\t" * depth
    if isinstance(v, dict):
        if depth >= flat:
            return json.dumps(v, ensure_ascii=False)
        return "{\n" + ",\n".join(pad + "\t" + json.dumps(k) + ": " + dump(x, depth + 1, flat) for k, x in v.items()) + "\n" + pad + "}"
    if isinstance(v, list):
        if not v or not isinstance(v[0], dict):
            return json.dumps(v, ensure_ascii=False)
        return "[\n" + ",\n".join(pad + "\t" + json.dumps(x, ensure_ascii=False) for x in v) + "\n" + pad + "]"
    return json.dumps(v, ensure_ascii=False)

with open(ROOT + "data/modules/progress.json", "w") as f:
    f.write(dump(data, 0, 3) + "\n")

with open(ROOT + "assets/text/progress.csv", "w", newline="") as f:
    w = csv.writer(f, lineterminator="\n")
    w.writerow(["keys", "en"])
    w.writerow(["MOD_progress", "ok"])
    for k2, v in text.items():
        w.writerow([k2, v])
print(len(items), "items", len(kpis), "kpis", len(ms), "ms", len(text), "strings")
