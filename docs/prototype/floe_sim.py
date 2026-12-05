"""Floe Post rules prototype.

Rules engine + exact BFS solver + seeded level generator, used to prove the
rules before the GDD and to bake the campaign and daily pool.
The Dart engine (lib/engine/) must match this file: same tile codes, same
step order. Levels are baked here, never generated on the device.

Run:
  python docs/prototype/floe_sim.py report          per-route measurements
  python docs/prototype/floe_sim.py bake OUT.json [DAILY_FROM.json]
                                          bake campaign (+ daily pool, or keep
                                          the daily pool of DAILY_FROM.json)
  python docs/prototype/floe_sim.py name OUT.json   add titles, ids, finale flags
  then copy OUT.json to assets/levels/floes.json
"""
from __future__ import annotations

import json
import sys
import time
from collections import deque

# ------------------------------------------------------------------ RNG
class Mulberry32:
    def __init__(self, seed: int):
        self.a = seed & 0xFFFFFFFF

    def next_u32(self) -> int:
        self.a = (self.a + 0x6D2B79F5) & 0xFFFFFFFF
        t = self.a
        t = ((t ^ (t >> 15)) * (t | 1)) & 0xFFFFFFFF
        t ^= (t + (((t ^ (t >> 7)) * (t | 61)) & 0xFFFFFFFF)) & 0xFFFFFFFF
        return (t ^ (t >> 14)) & 0xFFFFFFFF

    def next(self) -> float:
        return self.next_u32() / 4294967296.0

    def int(self, n: int) -> int:
        return int(self.next() * n)


# ------------------------------------------------------------------ tiles
# Layout characters (one string per row, top row first):
#  .  ice          #  rock (blocks)          *  snowdrift (sled stops ON it)
#  ~  open water   -  thin ice (water once the sled leaves it)
#  o  loose ice block (pushed, slides until stopped; fills water)
#  1 2 3  igloos (block; bumping one delivers its parcels)
#  a b c  parcels for igloo 1 2 3 (on ice; picked up when the sled passes)
#  S T  sleds (S = Pip, T = Juno). Sleds start on ice.
# The floe's edge and open water stop the sled (it never goes in).
DIRS = {"U": (0, -1), "D": (0, 1), "L": (-1, 0), "R": (1, 0)}


class Level:
    def __init__(self, rows: list[str]):
        self.rows = rows
        self.h = len(rows)
        self.w = len(rows[0])
        self.base = {}  # (x,y) -> '.', '#', '*', '~', '-', '1'..'3'
        self.parcels = {}  # (x,y) -> igloo index 0..2
        self.blocks = set()
        self.sleds = []
        sleds = {}
        for y, row in enumerate(rows):
            assert len(row) == self.w
            for x, ch in enumerate(row):
                p = (x, y)
                if ch in "abc":
                    self.parcels[p] = "abc".index(ch)
                    self.base[p] = "."
                elif ch == "o":
                    self.blocks.add(p)
                    self.base[p] = "."
                elif ch in "ST":
                    sleds[ch] = p
                    self.base[p] = "."
                else:
                    self.base[p] = ch
        self.sleds = [sleds[k] for k in sorted(sleds)]

    def start(self):
        # state = (sleds, carried, parcels, water_extra, filled, blocks)
        carried = tuple((0, 0, 0) for _ in self.sleds)
        return (
            tuple(self.sleds),
            carried,
            frozenset(self.parcels.items()),
            frozenset(),  # thin ice that has become water
            frozenset(),  # water cells filled by a block (now ice)
            frozenset(self.blocks),
        )


def tile(level: Level, state, p):
    """Effective tile at p ('X' = off board)."""
    x, y = p
    if not (0 <= x < level.w and 0 <= y < level.h):
        return "X"
    _, _, _, broke, filled, _ = state
    if p in filled:
        return "."
    if p in broke:
        return "~"
    return level.base[p]


def move(level: Level, state, who: int, d: str):
    """Apply one slide. Returns (new_state, info) or None if refused.

    Step order (the Dart engine must match), repeated cell by cell:
      Look at the next cell n in the slide direction.
      - off the floe, open water, rock, or the other sled -> stop.
      - igloo -> stop; deliver every carried parcel addressed to it.
      - loose ice block -> push it, then stop. The block slides until the
        cell ahead is off-floe/rock/igloo/block/sled/parcel (it stays put),
        or snow (it moves in and stays), or open water (it sinks in and that
        cell becomes ice). A block that cannot move leaves the sled stopped.
      - otherwise enter n. If the sled just left thin ice, that cell turns to
        open water. Pick up a parcel on n. If n is snow, stop.
    A slide that moved 0 cells, delivered nothing and pushed nothing is
    refused (it does not count as a slide).
    """
    sleds, carried, parcels, broke, filled, blocks = state
    sleds = list(sleds)
    carried = [list(c) for c in carried]
    parcels = dict(parcels)
    broke = set(broke)
    filled = set(filled)
    blocks = set(blocks)
    dx, dy = DIRS[d]
    pos = sleds[who]
    start = pos
    steps = 0
    delivered = 0
    pushed = False
    path = [pos]

    def cur_tile(p):
        x, y = p
        if not (0 <= x < level.w and 0 <= y < level.h):
            return "X"
        if p in filled:
            return "."
        if p in broke:
            return "~"
        return level.base[p]

    while True:
        n = (pos[0] + dx, pos[1] + dy)
        t = cur_tile(n)
        if t in "X~#":
            break
        if n in sleds:
            break
        if t in "123":
            ig = "123".index(t)
            if carried[who][ig]:
                delivered += carried[who][ig]
                carried[who][ig] = 0
            break
        if n in blocks:
            # push: block slides until next cell is not free ice-ish
            b = n
            moved_block = False
            while True:
                nb = (b[0] + dx, b[1] + dy)
                tb = cur_tile(nb)
                if tb == "~":
                    # fills the water: block becomes ice there
                    blocks.discard(n)
                    filled.add(nb)
                    broke.discard(nb)
                    moved_block = True
                    b = None
                    break
                if tb in "X#123" or nb in blocks or nb in sleds or nb in parcels:
                    break
                b = nb
                moved_block = True
                if tb == "*":
                    break  # blocks also stop in snow
            if b is not None and b != n:
                blocks.discard(n)
                blocks.add(b)
            pushed = moved_block
            break
        # enter n
        if cur_tile(pos) == "-":
            broke.add(pos)
        pos = n
        steps += 1
        path.append(pos)
        if n in parcels:
            carried[who][parcels.pop(n)] += 1
        if t == "*":
            break
    if steps == 0 and not delivered and not pushed:
        return None
    sleds[who] = pos
    new = (
        tuple(sleds),
        tuple(tuple(c) for c in carried),
        frozenset(parcels.items()),
        frozenset(broke),
        frozenset(filled),
        frozenset(blocks),
    )
    return new, {"steps": steps, "delivered": delivered, "pushed": pushed, "path": path}


def won(state) -> bool:
    _, carried, parcels, *_ = state
    return not parcels and all(sum(c) == 0 for c in carried)


def solve(level: Level, limit_states=400_000, count_opt=True):
    """BFS. Returns (par, n_optimal_solutions, one_solution_moves, states)."""
    s0 = level.start()
    if won(s0):
        return 0, 1, [], 1
    nsleds = len(level.sleds)
    dist = {s0: 0}
    ways = {s0: 1}
    parent = {s0: None}
    q = deque([s0])
    best = None
    goal_states = []
    while q:
        s = q.popleft()
        ds = dist[s]
        if best is not None and ds >= best:
            continue
        for who in range(nsleds):
            for d in "UDLR":
                r = move(level, s, who, d)
                if r is None:
                    continue
                ns, _ = r
                if ns not in dist:
                    dist[ns] = ds + 1
                    ways[ns] = ways[s]
                    parent[ns] = (s, who, d)
                    if won(ns):
                        if best is None:
                            best = ds + 1
                        goal_states.append(ns)
                    else:
                        q.append(ns)
                    if len(dist) > limit_states:
                        return None, 0, None, len(dist)
                elif dist[ns] == ds + 1:
                    ways[ns] += ways[s]
    if best is None:
        return None, 0, None, len(dist)
    n_opt = sum(ways[g] for g in goal_states)
    g = goal_states[0]
    moves = []
    while parent[g] is not None:
        s, who, d = parent[g]
        moves.append((who, d))
        g = s
    moves.reverse()
    return best, n_opt, moves, len(dist)


# ------------------------------------------------------------------ routes
# Dials per route (chapter). par is the solver-proven fewest slides.
ROUTES = [
    # name, levels, w, h, igloos, parcels, rocks, snow, thin, water, blocks, sleds, par range
    dict(name="Harbour Floe", n=8, w=(5, 6), h=(6, 7), ig=(1, 2), pc=(1, 3), rock=(3, 6),
         snow=(0, 0), thin=(0, 0), water=(0, 2), blocks=(0, 0), sleds=1, par=(4, 7), need=None),
    dict(name="Drift Shore", n=12, w=(6, 6), h=(7, 8), ig=(2, 2), pc=(2, 4), rock=(3, 6),
         snow=(2, 4), thin=(0, 0), water=(0, 2), blocks=(0, 0), sleds=1, par=(4, 10), need="*"),
    dict(name="Crackle Bay", n=13, w=(6, 7), h=(7, 8), ig=(2, 3), pc=(2, 4), rock=(3, 6),
         snow=(0, 3), thin=(3, 7), water=(0, 2), blocks=(0, 0), sleds=1, par=(5, 12), need="-"),
    dict(name="Bergwater Sound", n=13, w=(6, 7), h=(7, 9), ig=(2, 3), pc=(2, 4), rock=(3, 6),
         snow=(0, 2), thin=(0, 3), water=(2, 4), blocks=(1, 2), sleds=1, par=(5, 13), need="o"),
    dict(name="Aurora Run", n=14, w=(6, 7), h=(7, 8), ig=(2, 3), pc=(3, 4), rock=(3, 6),
         snow=(0, 3), thin=(0, 3), water=(0, 3), blocks=(0, 1), sleds=2, par=(5, 15), need="T"),
]


def rr(rng: Mulberry32, lo_hi):
    lo, hi = lo_hi
    return lo + rng.int(hi - lo + 1)


def gen_candidate(rng: Mulberry32, r: dict, t: float):
    """t in 0..1 = position within the route (ramps the dials)."""
    def ramp(lo_hi):
        lo, hi = lo_hi
        base = lo + (hi - lo) * t
        v = int(base + rng.next() * 1.0)
        return max(lo, min(hi, v))

    w = rr(rng, r["w"]) if r["w"][0] != r["w"][1] else r["w"][0]
    h = rr(rng, r["h"]) if r["h"][0] != r["h"][1] else r["h"][0]
    grid = [["." for _ in range(w)] for _ in range(h)]
    free = [(x, y) for y in range(h) for x in range(w)]

    def take():
        i = rng.int(len(free))
        return free.pop(i)

    n_ig = ramp(r["ig"])
    n_pc = max(n_ig, ramp(r["pc"]))
    for i in range(n_ig):
        x, y = take()
        grid[y][x] = "123"[i]
    for i in range(n_pc):
        x, y = take()
        grid[y][x] = "abc"[i % n_ig]
    for key, ch in (("rock", "#"), ("snow", "*"), ("thin", "-"), ("water", "~"), ("blocks", "o")):
        for _ in range(ramp(r[key])):
            if not free:
                break
            x, y = take()
            grid[y][x] = ch
    for k in range(r["sleds"]):
        x, y = take()
        grid[y][x] = "ST"[k]
    return ["".join(row) for row in grid]


def uses_mechanic(level: Level, moves, need) -> bool:
    if need is None:
        return True
    if need == "T":
        return len({w for w, _ in moves}) == 2
    s = level.start()
    for who, d in moves:
        ns, info = move(level, s, who, d)
        if need == "o" and info["pushed"]:
            return True
        if need in "*-":
            for p in info["path"][1:]:
                if level.base.get(p) == need:
                    return True
        s = ns
    return False


def accept(rows, r, par_lo, par_hi):
    lv = Level(rows)
    par, nopt, moves, nst = solve(lv, limit_states=40_000)
    if par is None or not (par_lo <= par <= par_hi):
        return None
    if nopt > (40 if r["sleds"] == 2 else 6):
        return None
    if not uses_mechanic(lv, moves, r["need"]):
        return None
    return dict(rows=rows, par=par, optimal=nopt, states=nst,
                solution="".join(("" if w == 0 else "2") + d for w, d in moves))


TUTORIALS = [
    [  # Harbour Floe: slide, pick up, bump to deliver; then turning; then rocks
        ("First Delivery", [".....", ".#...", "S.a.1", ".....", "....."]),
        ("Round the Corner", ["......", ".#....", "S...a.", "......", "......", ".....1"]),
        ("Rocks Make Stops", ["..#...", "......", "S.a..#", "......", ".#....", "......", "...1.."]),
    ],
    [("Soft Snow", ["......", "......", "S..*..", "...a..", "......", "...1.."])],
    [("Thin Ice", ["......", "S-....", "......", "..a...", "......", "..1..."])],
    [("Ice Bridge", [".......", "S.o~.a1", ".......", ".#.....", "......."])],
    [("Two Teams", ["#...#..", "S......", ".......", "...a...", ".......", "...1...", "....T.."])],
]


def gen_route(ri: int, seed: int, count: int, verbose=False):
    r = ROUTES[ri]
    rng = Mulberry32(seed)
    out = []
    tries = 0
    t0 = time.time()
    lo, hi = r["par"]
    for i in range(count):
        t = i / max(1, count - 1)
        # par target band ramps across the route; never drops
        tgt_lo = lo + int((hi - lo) * t * 0.75)
        tgt_hi = min(hi, tgt_lo + 2)
        if out:
            tgt_lo = max(tgt_lo, out[-1]["par"])
            tgt_hi = max(tgt_hi, tgt_lo)
        while True:
            tries += 1
            rows = gen_candidate(rng, r, t)
            a = accept(rows, r, tgt_lo, tgt_hi)
            if a:
                out.append(a)
                break
    return out, tries, time.time() - t0


def report():
    for ri, r in enumerate(ROUTES):
        out, tries, secs = gen_route(ri, 1000 + ri, r["n"])
        pars = [o["par"] for o in out]
        opts = [o["optimal"] for o in out]
        print(f"{r['name']:16s} levels={len(out):2d} tries={tries:5d} "
              f"accept={len(out)/tries:5.1%} secs={secs:5.1f} par={pars} opt={opts} "
              f"maxstates={max(o['states'] for o in out)}")


def bake(path, keep_daily_from=None):
    data = {"routes": [], "daily": []}
    for ri, r in enumerate(ROUTES):
        tut = []
        for title, rows in TUTORIALS[ri]:
            a = accept(rows, dict(r, need=None), 1, 99)
            assert a, title
            a["title"] = title
            a["tutorial"] = True
            tut.append(a)
        out, tries, secs = gen_route(ri, 1000 + ri, r["n"] - len(tut))
        data["routes"].append({"name": r["name"], "levels": tut + out})
        print(r["name"], "ok", tries, f"{secs:.1f}s", file=sys.stderr)
    if keep_daily_from:
        with open(keep_daily_from) as f:
            data["daily"] = json.load(f)["daily"]
        with open(path, "w") as f:
            json.dump(data, f, separators=(",", ":"))
        return
    # daily pool: 366 levels drawn from routes 1-4 mid dials, own stream
    rng_seed = 777
    daily = []
    for k in range(4):
        r = ROUTES[k]
        out, tries, secs = gen_route(k, rng_seed + k, 92)
        daily.extend(out)
        print("daily", r["name"], tries, f"{secs:.1f}s", file=sys.stderr)
    # interleave by route so consecutive days vary
    inter = []
    for i in range(92):
        for k in range(4):
            inter.append(daily[k * 92 + i])
    data["daily"] = inter[:366]
    with open(path, "w") as f:
        json.dump(data, f, separators=(",", ":"))


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "report"
    if cmd == "report":
        report()
    elif cmd == "bake":
        bake(sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else None)


# Hand-written names for the generated floes (route order; last = finale).
NAMES = [
    ["Gull Rock", "Kettle Cove", "Seal Steps", "Whalebone Bay", "The Long Quay"],
    ["Snowshoe Hollow", "Powder Flats", "Drift Fence", "Hare Tracks", "Frost Hedge",
     "Muffled Mile", "Flurry Bank", "Sastrugi Ridge", "White Hush", "Cornice Lane",
     "Blizzard Post"],
    ["Hairline", "Glass Shelf", "Crazed Pane", "Whisper Ice", "Frazil Field",
     "Pancake Shoal", "Meltwater Lane", "Brittle Bend", "Lead Crossing", "Spiderweb Floe", "Shatter Cove",
     "The Crackling Mile"],
    ["Brash Field", "Floe Raft", "Calving Edge", "Growler Gap", "Bergy Bit",
     "Pressure Ridge", "Ice Quay", "Blue Shelf", "Polynya", "Rafted Ice",
     "Tabular Point", "Bergwater Crossing"],
    ["Green Ribbon", "Night Relay", "Twin Tracks", "Polar Hush", "Star Harness",
     "Arc Light", "Curtain Fall", "Corona", "Pole Star Post", "Dancing Sky",
     "Magnetic North", "Polar Relay", "The Aurora Run"],
]


def name_levels(path):
    with open(path) as f:
        data = json.load(f)
    n = 0
    for ri, route in enumerate(data["routes"]):
        gen = [lv for lv in route["levels"] if not lv.get("tutorial")]
        assert len(gen) == len(NAMES[ri]), (ri, len(gen))
        for lv, name in zip(gen, NAMES[ri]):
            lv["title"] = name
        route["levels"][-1]["finale"] = True
        for lv in route["levels"]:
            n += 1
            lv["id"] = n
    with open(path, "w") as f:
        json.dump(data, f, separators=(",", ":"))
    print("named", n, "floes")


if __name__ == "__main__" and len(sys.argv) > 1 and sys.argv[1] == "name":
    name_levels(sys.argv[2])


def bake_report(path, out_md):
    """Writes the measured numbers of a baked file as Markdown."""
    with open(path) as f:
        data = json.load(f)
    lines = ["# Bake report", "", "Generated by `python docs/prototype/floe_sim.py report_md "
             "assets/levels/floes.json docs/prototype/BAKE_REPORT.md`.", ""]
    for route in data["routes"]:
        lines += [f"## {route['name']}", "", "| # | Floe | Size | Par | Optimal lines | States |", "|---|---|---|---|---|---|"]
        for lv in route["levels"]:
            size = f"{len(lv['rows'][0])}×{len(lv['rows'])}"
            tag = " (lesson)" if lv.get("tutorial") else (" (finale)" if lv.get("finale") else "")
            lines.append(f"| {lv['id']} | {lv['title']}{tag} | {size} | {lv['par']} | {lv['optimal']} | {lv['states']} |")
        lines.append("")
    ds = data["daily"]
    pars = [d["par"] for d in ds]
    lines += ["## Daily Dispatch pool", "", f"{len(ds)} floes, par {min(pars)}–{max(pars)}, "
              f"largest search {max(d['states'] for d in ds)} states.", ""]
    with open(out_md, "w", encoding="utf-8") as f:
        f.write("\n".join(lines))
    print("wrote", out_md)


if __name__ == "__main__" and len(sys.argv) > 1 and sys.argv[1] == "report_md":
    bake_report(sys.argv[2], sys.argv[3])


# ------------------------------------------------------------------ trace
# Writes swipe-by-swipe reference states for the Dart engine test
# (test/trace_test.dart). Only floes that never change on a re-bake are
# used: the hand-made lessons, the Primer cards' mini-floes (read from
# lib/data/routes.dart) and a fixed sample of the Daily Dispatch pool.
#   python docs/prototype/floe_sim.py trace test/fixtures/traces.json [FLOES.json]
TRACE_SEED = 20260204
TRACE_SWIPES = 30


def _primer_rows(path="lib/data/routes.dart"):
    import re
    with open(path, encoding="utf-8") as f:
        src = f.read()
    out = []
    for m in re.finditer(r"id:\s*'(\w+)'.*?rows:\s*\[([^\]]*)\]", src, re.S):
        rows = re.findall(r"'([^']*)'", m.group(2))
        out.append((m.group(1), rows))
    return out


def _cells(level: Level, ps):
    return [y * level.w + x for (x, y) in ps]


def _snap(level: Level, state):
    sleds, carried, parcels, broke, filled, blocks = state
    return {
        "sleds": _cells(level, sleds),
        "carried": [n for c in carried for n in c],
        "parcels": sorted([[y * level.w + x, ig] for (x, y), ig in parcels]),
        "broke": sorted(_cells(level, broke)),
        "filled": sorted(_cells(level, filled)),
        "blocks": sorted(_cells(level, blocks)),
    }


def _trace_seq(level: Level, moves):
    s = level.start()
    steps = []
    for who, d in moves:
        r = move(level, s, who, d)
        if r is None:
            steps.append({"who": who, "dir": d, "refused": True})
            continue
        s, info = r
        steps.append({"who": who, "dir": d, "refused": False,
                      "steps": info["steps"], "delivered": info["delivered"],
                      "pushed": info["pushed"], "path": _cells(level, info["path"]),
                      "won": won(s), "state": _snap(level, s)})
    return steps


def trace(out_path, floes_path="assets/levels/floes.json"):
    floes = []
    for ri, tuts in enumerate(TUTORIALS):
        for title, rows in tuts:
            floes.append(("lesson:" + title, rows))
    for pid, rows in _primer_rows():
        floes.append(("primer:" + pid, rows))
    with open(floes_path) as f:
        daily = json.load(f)["daily"]
    for k in range(31):  # every 12th day, cycling through the 4 dial sets
        i = k * 12 + k % 4
        floes.append((f"daily:{i}", daily[i]["rows"]))
    rng = Mulberry32(TRACE_SEED)
    out = []
    for name, rows in floes:
        lv = Level(rows)
        par, _, sol, _ = solve(lv)
        assert par is not None, name
        n = len(lv.sleds)
        # sequence 0: random swipes from the start;
        # sequence 1: half the optimal line, then random swipes.
        rand0 = [(rng.int(n), "UDLR"[rng.int(4)]) for _ in range(TRACE_SWIPES)]
        rand1 = [(rng.int(n), "UDLR"[rng.int(4)]) for _ in range(TRACE_SWIPES)]
        half = list(sol[: len(sol) // 2])
        seqs = [rand0, half + rand1[: TRACE_SWIPES - len(half)], list(sol)]
        if n == 2:  # two sleds: more random play
            for _ in range(4):
                seqs.append([(rng.int(n), "UDLR"[rng.int(4)]) for _ in range(TRACE_SWIPES)])
        out.append({"name": name, "rows": rows, "par": par,
                    "traces": [_trace_seq(lv, m) for m in seqs]})
    with open(out_path, "w") as f:
        json.dump({"seed": TRACE_SEED, "floes": out}, f, separators=(",", ":"))
    total = sum(len(t) for fl in out for t in fl["traces"])
    print("traced", len(out), "floes,", total, "swipes ->", out_path)


if __name__ == "__main__" and len(sys.argv) > 1 and sys.argv[1] == "trace":
    trace(sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else "assets/levels/floes.json")
