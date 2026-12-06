#!/usr/bin/env python3
"""区間を選んで App/Sources/Model/SectionData.swift を書く。
使い方: cd scripts/sky && go build -o gen . && ./gen gen 7 9 400 > all.jsonl && python3 select.py all.jsonl
- 群れの形 4 つ × 区間 7 つ（北の湿地 → 南の湖）× 6 案。各組の 1 つ目が決まった旅（群れの形ごとに 1 本）、残り 5 つが毎日の旅の候補
- 1〜2 区間目（tier 0〜1）は風の数が少ないものから。鷹のいる区間は、でたらめに風を置くと鷹にさらわれる割合が 0.1 以上のもの
"""
import json, sys, collections
from pathlib import Path

rs = [json.loads(l) for l in open(sys.argv[1])]
seen, groups = set(), collections.defaultdict(list)
for r in rs:
    k = ''.join(r['rows']) + str((r['entry'], r['restTop'], r['restBot'], r['pattern']))
    if k in seen: continue
    seen.add(k)
    groups[(r['pattern'], r['tier'])].append(r)

chosen = []
for p in range(4):
    for t in range(7):
        pool = groups[(p, t)]
        if t >= 2:
            good = [r for r in pool if r['hawkHit'] < 0 or 0.1 <= r['hawkHit'] <= 0.8]
            pool = good + [r for r in pool if r not in good]
            pool = sorted(pool[:max(6, len(good))], key=lambda r: abs(r['hawkHit'] - 0.4) if r['hawkHit'] >= 0 else 0.3)
        else:
            pool = sorted(pool, key=lambda r: r['min'])
        assert len(pool) >= 6, (p, t, len(pool))
        chosen += pool[:6]

hawk = [r['hawkHit'] for r in chosen if r['hawkHit'] >= 0]
onp = sum(r['onPath'] for r in chosen) / sum(len(r['strays']) for r in chosen)
print(f'{len(chosen)} 区間。鷹のいる区間 {len(hawk)}、でたらめで鷹にさらわれる割合の平均 {sum(hawk)/len(hawk):.2f}、迷い鳥が道の上 {onp:.2f}')

def lit(r):
    rows = ', '.join(f'"{x}"' for x in r['rows'])
    sol = ', '.join(f'({c}, {k})' for c, k in r['sol'])
    strays = ', '.join(str(c) for c in r['strays'])
    return (f'        Sky(rows: [{rows}], entry: {r["entry"]}, restTop: {r["restTop"]}, restBot: {r["restBot"]}, '
            f'pattern: {r["pattern"]}, tier: {r["tier"]}, limit: {r["limit"]}, strays: [{strays}], solution: [{sol}]),')

out = ['// scripts/sky/select.py が書いた。手で直さない（区間を変えるときは scripts/sky で作り直す）',
       '// 群れの形 4 × 区間 7 × 6 案。各組の 1 つ目は決まった旅、2〜6 つ目は毎日の旅の候補。',
       '// solution は Go の解き手が見つけた風の置き方（マス, 1 上 2 下 3 追い風）。テストで全員が着くことを確かめる',
       '',
       'enum SkyData {',
       '    static let all: [Sky] = [']
out += [lit(r) for r in chosen]
out += ['    ]', '}', '']
Path(__file__).resolve().parent.parent.parent.joinpath('App/Sources/Model/SkyData.swift').write_text('\n'.join(out), encoding='utf-8')
