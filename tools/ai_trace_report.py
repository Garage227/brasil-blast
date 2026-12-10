#!/usr/bin/env python3
"""AI trace report (AI plan phase 0, 2026-12-10).

Reads AITrace files (mission/ai_trace.gd: concatenated gzip members of JSON lines) and writes, per
run, a PNG with a top-down map and a timeline, plus one summary CSV for all runs. Dev tool, runs
in the cloud on traces copied from Daniel's PC (user://telemetry/ai_runs/).

    python3 tools/ai_trace_report.py <trace.jsonl.gz | folder> [...] --out <folder>

Needs matplotlib + numpy (pip install matplotlib numpy).
"""
import argparse
import collections
import csv
import gzip
import json
import math
import os
import sys

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402

TEAM_COL = {1: "#d9483b", 2: "#e8902a", 3: "#9a6bd6", 0: "#2f9e57", 4: "#9a9a9a"}
PED_STATES = ["idle", "alert", "dive", "lie", "getup", "down"]
ATTACK_M = 40.0
CONTACT_M = 60.0


def load(path):
    rows = []
    with gzip.open(path, "rt", encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if line:
                try:
                    rows.append(json.loads(line))
                except json.JSONDecodeError:
                    pass                          # a torn last line after a crash
    return rows


def analyse(rows):
    meta = next((r for r in rows if r["k"] == "meta"), {})
    end = next((r for r in rows if r["k"] == "end"), {})
    p = [r for r in rows if r["k"] == "p"]
    npc = collections.defaultdict(list)
    for r in rows:
        if r["k"] == "n":
            npc[r["id"]].append(r)
    spawns = {r["id"]: r for r in rows if r["k"] == "spawn"}
    hits = [r for r in rows if r["k"] == "hit"]
    wrecks = [r for r in rows if r["k"] == "wreck"]
    decs = [r for r in rows if r["k"] == "dec"]
    cev = [r for r in rows if r["k"] == "cev"]
    civ = [r for r in rows if r["k"] == "civ"]
    perf = [r for r in rows if r["k"] == "perf"]
    dives = [r for r in rows if r["k"] == "dive"]
    dur = p[-1]["t"] if p else 0.0

    # Nearest hostile and hostiles in attack range, per player sample time.
    # Keyed by NPC id per time, so samples repeated at one time (the countdown holds t at 0) count once.
    by_t = collections.defaultdict(dict)
    for nid, lst in npc.items():
        for r in lst:
            if r.get("tm") in (1, 2, 3) and not r.get("wr"):
                by_t[r["t"]][nid] = r["d"]
    near_t, nearest, attackers = [], [], []
    for t in sorted(by_t):
        ds = list(by_t[t].values())
        near_t.append(t)
        nearest.append(min(ds))
        attackers.append(sum(1 for d in ds if d < ATTACK_M))
    hot = [a for a, n in zip(attackers, nearest) if n < CONTACT_M]

    player_hits = [h for h in hits if h["by"] == 0 and h["on"] != 0]
    taken = [h for h in hits if h["on"] == 0 and h["by"] not in (0, -1)]
    civ_ids = {i for i, s in spawns.items() if s.get("role") == "traffic"}
    tactic_s = collections.Counter()
    for lst in npc.values():
        for r in lst:
            if r.get("tm") in (1, 2, 3) and not r.get("wr") and "m" in r:
                tactic_s["%s/%s" % (r["m"], r.get("tac", ""))] += 0.2
    in_cone = sum(1 for lst in npc.values() for r in lst if r.get("cone") and r.get("tm") in (1, 2, 3) and not r.get("wr"))
    hostile_samples = sum(1 for lst in npc.values() for r in lst if r.get("tm") in (1, 2, 3) and not r.get("wr"))
    fire = sum(1 for r in p if r["in"][4])
    pv = [abs(r["kmh"]) for r in p]
    calm = ("idle", "walk", "IDLE", "WALK")

    def reacting(p):
        if isinstance(p, dict):
            return sum(v for k, v in p.items() if k not in calm)
        return sum(p[1:])  # old traces: [IDLE, ALERT, DIVE, LIE, GETUP, DOWN]

    peds_max = max((c["peds"] for c in civ), key=reacting, default=[0] * 6)
    summary = {
        "file": "", "job": meta.get("job", ""), "type": meta.get("type", ""), "tier": meta.get("tier", ""),
        "camera": meta.get("camera", ""), "success": end.get("success", ""), "reason": end.get("reason", ""),
        "time_s": round(dur, 1),
        "first_contact_s": next((round(t, 1) for t, n in zip(near_t, nearest) if n < CONTACT_M), ""),
        "hot_share": round(len(hot) / max(len(p), 1), 2),
        "attackers_mean_hot": round(sum(hot) / len(hot), 2) if hot else 0,
        "attackers_max": max(attackers, default=0),
        "hostiles_seen": sum(1 for i, s in spawns.items() if s.get("team") in (1, 2, 3)),
        "player_wrecks": sum(1 for w in wrecks if w["by"] == 0 and w["id"] != 0),
        "player_wrecked": any(w["id"] == 0 for w in wrecks),
        "player_hits_on_civ": sum(1 for h in player_hits if h["on"] in civ_ids),
        "dmg_taken": round(sum(h["dmg"] for h in taken), 1),
        "fire_share": round(fire / max(len(p), 1), 2),
        "hostile_in_cone_share": round(in_cone / max(hostile_samples, 1), 2),
        "speed_mean_kmh": round(sum(pv) / max(len(pv), 1), 1),
        "decisions": len(decs),
        "decisions_per_hostile_min": round(len(decs) / max(1, summary_hostiles(spawns)) / max(dur / 60.0, 0.01), 2),
        "tactic_mix": " ".join("%s:%d" % (k, v) for k, v in tactic_s.most_common(5)),
        "dives": len(dives),
        "peds_reacting_max": reacting(peds_max),
        "peds_fled": max((c.get("fled") or 0 for c in civ), default=0),
        "peds_cowered": max((c.get("cowered") or 0 for c in civ), default=0),
        "peds_gawked": max((c.get("gawked") or 0 for c in civ), default=0),
        "traffic_moods": (civ[-1].get("traffic") or {}) if civ else {},
        "stimuli": dict(collections.Counter(r["kind"] for r in rows if r["k"] == "stim")),
        "ai_ms_max": max((r["ai_ms_max"] for r in perf), default=0),
        "fps_min": min((r["fps"] for r in perf), default=0),
        "combat_events": dict(collections.Counter(c["kind"] for c in cev)),
    }
    return dict(meta=meta, end=end, p=p, npc=npc, spawns=spawns, wrecks=wrecks, decs=decs, civ=civ,
                perf=perf, dives=dives, near_t=near_t, nearest=nearest, attackers=attackers, summary=summary,
                hits=hits, cev=cev)


def summary_hostiles(spawns):
    return sum(1 for s in spawns.values() if s.get("team") in (1, 2, 3))


def plot(a, out_png):
    s = a["summary"]
    fig = plt.figure(figsize=(16, 10), dpi=100)
    gs = fig.add_gridspec(3, 2, width_ratios=[1.15, 1], height_ratios=[1, 1, 1])
    ax = fig.add_subplot(gs[:, 0])
    # Map: x/z top-down (z down the page so north stays up the way the game's -Z faces).
    for nid, lst in a["npc"].items():
        tm = lst[0].get("tm", 1)
        xs = [r["pos"][0] for r in lst]
        zs = [r["pos"][2] for r in lst]
        ax.plot(xs, zs, "-", lw=0.9, alpha=0.7, color=TEAM_COL.get(tm, "#555"))
    px = [r["pos"][0] for r in a["p"]]
    pz = [r["pos"][2] for r in a["p"]]
    if px:
        sc = ax.scatter(px, pz, c=[abs(r["kmh"]) for r in a["p"]], cmap="viridis", s=4, zorder=3)
        fig.colorbar(sc, ax=ax, fraction=0.03, label="your speed km/h")
        ax.plot(px[0], pz[0], "o", color="#2f9e57", ms=9, zorder=4)
    for w in a["wrecks"]:
        ax.plot(w["at"][0], w["at"][2], "x", color="#000" if w["by"] == 0 else "#777", ms=10, mew=2, zorder=5)
    for d in a["dives"]:
        ax.plot(d["at"][0], d["at"][2], ".", color="#e8902a", ms=4, zorder=2)
    ax.set_aspect("equal")
    ax.invert_yaxis()
    ax.set_title("%s  (%s, tier %s, %s)  %s" % (s["job"], s["type"], s["tier"], s["camera"],
                 "WIN" if s["success"] else "LOSS: " + str(s["reason"])[:40]), fontsize=11)
    ax.text(0.01, 0.01, "you: dots by speed | red/orange/purple: hostiles | X black: your wrecks | orange dots: dives",
            transform=ax.transAxes, fontsize=8, color="#444")

    ax2 = fig.add_subplot(gs[0, 1])
    ax2.plot(a["near_t"], a["nearest"], color="#d9483b", lw=1, label="nearest hostile (m)")
    ax2.axhline(CONTACT_M, color="#d9483b", ls=":", lw=0.8)
    ax2.set_ylim(0, 260)
    ax2b = ax2.twinx()
    ax2b.step(a["near_t"], a["attackers"], where="post", color="#333", lw=1, label="hostiles within 40 m")
    ax2b.set_ylim(0, max(4, max(a["attackers"], default=0) + 1))
    for w in a["wrecks"]:
        ax2.axvline(w["t"], color="#000" if w["by"] == 0 else "#bbb", lw=0.8)
    ax2.set_title("Pressure: nearest hostile (red), attackers in 40 m (black), wrecks (lines)", fontsize=10)

    ax3 = fig.add_subplot(gs[1, 1])
    ax3.plot([r["t"] for r in a["p"]], [abs(r["kmh"]) for r in a["p"]], color="#2f6fb0", lw=0.8)
    ax3.fill_between([r["t"] for r in a["p"]], 0, [r["in"][4] * 30 for r in a["p"]], color="#e8902a", alpha=0.35, step="post")
    ax3.plot([r["t"] for r in a["p"]], [r["hp"][0] for r in a["p"]], color="#2f9e57", lw=1)
    ax3.set_ylim(0, 220)
    ax3.set_title("You: speed km/h (blue), chassis % (green), trigger held (orange)", fontsize=10)

    ax4 = fig.add_subplot(gs[2, 1])
    ax4.axis("off")
    lines = ["%s: %s" % (k, v) for k, v in s.items() if k not in ("file", "combat_events")]
    lines.append("combat events: %s" % ", ".join("%s %d" % kv for kv in sorted(s["combat_events"].items())))
    ax4.text(0, 1, "\n".join(lines), va="top", family="monospace", fontsize=8)
    fig.tight_layout()
    fig.savefig(out_png)
    plt.close(fig)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("inputs", nargs="+")
    ap.add_argument("--out", default="ai_report")
    args = ap.parse_args()
    files = []
    for i in args.inputs:
        if os.path.isdir(i):
            files += [os.path.join(i, n) for n in sorted(os.listdir(i)) if n.endswith(".jsonl.gz")]
        else:
            files.append(i)
    os.makedirs(args.out, exist_ok=True)
    rows_out = []
    for fpath in files:
        a = analyse(load(fpath))
        a["summary"]["file"] = os.path.basename(fpath)
        plot(a, os.path.join(args.out, os.path.basename(fpath).replace(".jsonl.gz", ".png")))
        rows_out.append(a["summary"])
        print(json.dumps(a["summary"], ensure_ascii=False))
    if rows_out:
        with open(os.path.join(args.out, "summary.csv"), "w", newline="", encoding="utf-8") as f:
            w = csv.DictWriter(f, fieldnames=list(rows_out[0].keys()))
            w.writeheader()
            for r in rows_out:
                w.writerow(r)
    return 0


if __name__ == "__main__":
    sys.exit(main())
