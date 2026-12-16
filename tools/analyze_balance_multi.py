#!/usr/bin/env python3
"""Resume as linhas JSON de tests/tools/balance_multi.gd.

Uso: python3 tools/analyze_balance_multi.py <arquivos.jsonl...>
"""
import collections
import json
import sys


def pct(a, b):
    return 100.0 * a / b if b else 0.0


rows = []
for path in sys.argv[1:]:
    for line in open(path):
        if line.strip():
            rows.append(json.loads(line))
if not rows:
    sys.exit("sem partidas")

by_kind = collections.defaultdict(list)
for r in rows:
    by_kind["%s %dp" % (r["kind"], r["n"])].append(r)

GRAV = ("singularity_projector", "repulsor_cannon", "gravity_torpedo")
for kind, rs in sorted(by_kind.items()):
    rounds = sorted(r["rounds"] for r in rs)
    print("=== %s: %d partidas · rodadas média %.1f (min %d, máx %d) · %.0f s/partida"
          % (kind, len(rs), sum(rounds) / len(rounds), rounds[0], rounds[-1], sum(r["ms"] for r in rs) / len(rs) / 1000))
    print("  motivos:", dict(collections.Counter(r["reason"] for r in rs)))
    print("  rejeitados:", sum(r["rejected"] for r in rs))
    fury = [r for r in rs if r.get("fury_round", -1) >= 0]
    if fury:
        after = [r["rounds"] - r["fury_round"] for r in fury]
        print("  fúria solar: %d/%d partidas · começou na rodada %.1f em média · fim %.1f rodadas depois · motivos %s"
              % (len(fury), len(rs), sum(r["fury_round"] for r in fury) / len(fury), sum(after) / len(after),
                 dict(collections.Counter(r["reason"] for r in fury))))
    seat = collections.Counter()
    for r in rs:
        for w in r["winners"]:
            seat[w] += 1
    print("  vitórias por posição na ordem de turno:", dict(sorted(seat.items())))
    if rs[0]["n"] > 2:
        print("  alianças: propostas %d, formadas %d, rompidas %d, vitórias de aliança %d"
              % (sum(r["alliance_proposals"] for r in rs), sum(r["alliances"] for r in rs),
                 sum(r["alliances_broken"] for r in rs), sum(r["reason"] == "alliance_victory" for r in rs)))
    games = collections.Counter()
    wins = collections.Counter()
    techs = collections.Counter()
    for r in rs:
        for i, p in enumerate(r["per"]):
            games[p["arch"]] += 1
            techs[p["arch"]] += p["techs"]
            if i in r["winners"]:
                wins[p["arch"]] += 1
    print("  arquétipo: vitórias/jogos · tecnologias por partida")
    for a in sorted(games):
        print("    %-12s %2d/%2d (%3.0f%%) · %.1f" % (a, wins[a], games[a], pct(wins[a], games[a]), techs[a] / games[a]))
    weapons = collections.Counter()
    ships = collections.Counter()
    built = collections.Counter()
    sieges = siege_attacks = wells = 0
    for r in rs:
        for p in r["per"]:
            for k, v in p["weapons"].items():
                weapons[k.split(".")[-1]] += v
            for k, v in p["ships"].items():
                ships[k.split(".")[-1]] += v
            for k, v in p["built"].items():
                built[k.split(".")[-1]] += v
            sieges += p["sieges"]
            siege_attacks += p["siege_attacks"]
            wells += p["wells"]
    total_shots = sum(weapons.values())
    print("  disparos por arma:", dict(weapons.most_common()))
    print("  disparos gravitacionais: %d (%.1f%%) · poços abertos %d"
          % (sum(weapons[g] for g in GRAV), pct(sum(weapons[g] for g in GRAV), total_shots), wells))
    print("  naves lançadas:", dict(ships.most_common()), "· cercos %d (ataques %d)" % (sieges, siege_attacks))
    lost = collections.Counter()
    for r in rs:
        for k, v in r["ships_lost"].items():
            lost[k.split(".")[-1]] += v
    print("  naves abatidas:", dict(lost.most_common()))
    print("  estruturas concluídas:", dict(built.most_common(14)))
    researched = collections.Counter(t for r in rs for p in r["per"] for t in p.get("tech_ids", []))
    if researched:
        print("  tecnologias concluídas:", dict(researched.most_common(16)))
    hit = sum(p["hits"] for r in rs for p in r["per"])
    shots = sum(p["shots"] for r in rs for p in r["per"])
    print("  precisão geral: %.0f%% de %d disparos" % (pct(hit, shots), shots))
