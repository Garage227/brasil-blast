#!/usr/bin/env python3
"""AI squad sanity from AITrace files: do hostiles see each other?

Usage: python tools/ai_mates_report.py <trace.jsonl.gz or folder> [...]
Per run (hostile = NPC on a team other than the player's 0 and civilians' 4):
  ff_hits     hits one hostile landed on a hostile of the same team (crashes + bullets), dmg sum
  ff_wrecks   hostiles wrecked by their own side
  touch/min   samples where two moving (>10 km/h) same-team hostiles are within 3.6 m (bumper to bumper), per car-minute
  stack/min   samples where two same-team hostiles sit in one lane within 12 m, one behind the other
              (a queue: the back one is wasted), per car-minute
  same_tac    share of samples where two engaged hostiles within 40 m of the player run the same
              contact tactic (ram, pit, block, box_side) at once
  dec/min     tactic changes per car-minute (twitchy if high)
Written for the 2026-12-10 balancing pass (Daniel: "I don't think they see each other").
"""
import gzip, json, math, os, sys, zlib
from collections import defaultdict

CONTACT = {"ram", "pit", "block", "box_side"}


def lines(path):
    with gzip.open(path, "rt", encoding="utf-8") as f:
        for ln in f:
            ln = ln.strip()
            if ln:
                try:
                    yield json.loads(ln)
                except json.JSONDecodeError:
                    pass


def report(path):
    team, job = {}, "?"
    frames = defaultdict(list)       # t -> [rows]
    ff_hits = ff_dmg = ff_wrecks = 0
    decs = 0
    t_end = 0.0
    hits = []
    for r in lines(path):
        k = r.get("k")
        t_end = max(t_end, float(r.get("t", 0)))
        if k == "meta":
            job = r.get("job", "?")
        elif k == "spawn":
            team[r["id"]] = r.get("team", -1)
        elif k == "n":
            team.setdefault(r["id"], r.get("tm", -1))
            if not r.get("wr"):
                frames[round(r["t"], 1)].append(r)
        elif k == "hit":
            hits.append(r)
        elif k == "wreck":
            a, b = team.get(r.get("by")), team.get(r.get("id"))
            if a is not None and a == b and a not in (0, 4) and r.get("by") != r.get("id"):
                ff_wrecks += 1
        elif k == "dec":
            if team.get(r.get("id"), 4) not in (0, 4):
                decs += 1
    for h in hits:
        a, b = team.get(h.get("by")), team.get(h.get("on"))
        if a is not None and a == b and a not in (0, 4) and h.get("by") != h.get("on"):
            ff_hits += 1
            ff_dmg += float(h.get("dmg", 0))
    touch = stack = same = pairs_engaged = 0
    car_samples = 0
    for t, rows in frames.items():
        hs = [r for r in rows if r.get("tm") not in (0, 4, None)]
        car_samples += len(hs)
        for i in range(len(hs)):
            for j in range(i + 1, len(hs)):
                a, b = hs[i], hs[j]
                if a["tm"] != b["tm"]:
                    continue
                pa, pb = a["pos"], b["pos"]
                dx, dz = pa[0] - pb[0], pa[2] - pb[2]
                d = math.hypot(dx, dz)
                moving = a.get("kmh", 0) > 10 and b.get("kmh", 0) > 10
                if d < 3.6 and moving:      # parked or spawn-overlapped cars don't count
                    touch += 1
                # same lane, one behind the other: separation mostly along a's heading
                yaw = math.radians(a.get("yaw", 0))
                fx, fz = -math.sin(yaw), -math.cos(yaw)
                along = abs(dx * fx + dz * fz)
                side = abs(dx * fz - dz * fx)
                if d < 12.0 and side < 1.8 and along > 3.0 and moving:
                    stack += 1
                if a.get("d", 999) < 40 and b.get("d", 999) < 40:
                    pairs_engaged += 1
                    if a.get("tac") in CONTACT and a.get("tac") == b.get("tac"):
                        same += 1
    car_min = car_samples / 5.0 / 60.0
    per = lambda n: n / car_min if car_min > 0 else 0.0
    return {"run": os.path.basename(path), "job": job, "time": round(t_end, 1),
            "car_min": round(car_min, 2), "ff_hits": ff_hits, "ff_dmg": round(ff_dmg),
            "ff_wrecks": ff_wrecks, "touch_min": round(per(touch), 2), "stack_min": round(per(stack), 2),
            "same_tac": round(same / pairs_engaged, 2) if pairs_engaged else 0.0,
            "dec_min": round(per(decs), 1)}


def main(args):
    files = []
    for a in args:
        if os.path.isdir(a):
            files += sorted(os.path.join(a, f) for f in os.listdir(a) if f.endswith(".jsonl.gz"))
        else:
            files.append(a)
    cols = ["run", "job", "time", "car_min", "ff_hits", "ff_dmg", "ff_wrecks", "touch_min", "stack_min", "same_tac", "dec_min"]
    print("\t".join(cols))
    tot = defaultdict(float)
    for f in files:
        try:
            r = report(f)
        except (OSError, EOFError, zlib.error) as e:
            print(f"# skip {f}: {e}")
            continue
        if r["car_min"] <= 0:
            continue
        print("\t".join(str(r[c]) for c in cols))
        for c in cols[3:7]:
            tot[c] += r[c]
        tot["touch"] += r["touch_min"] * r["car_min"]
        tot["stack"] += r["stack_min"] * r["car_min"]
    if tot["car_min"]:
        print(f"TOTAL car_min {tot['car_min']:.1f} ff_hits {int(tot['ff_hits'])} ff_dmg {int(tot['ff_dmg'])} "
              f"ff_wrecks {int(tot['ff_wrecks'])} touch/min {tot['touch'] / tot['car_min']:.2f} "
              f"stack/min {tot['stack'] / tot['car_min']:.2f}")


if __name__ == "__main__":
    main(sys.argv[1:] or ["."])
