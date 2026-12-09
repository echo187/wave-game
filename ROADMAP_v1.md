# Sacred Geometry — Development Roadmap

_Last updated: 2026-11-28_

How to read this: **Maturity** = how fleshed out it is today (🟢 solid / 🟡 functional-but-thin / 🔴 stub).
**Impact** = how much it improves the game. **Effort** = S / M / L. Priority tiers are at the bottom.

---

## 1. System maturity matrix

| # | System | Maturity | Impact | Effort | Notes (grounded in code) |
|---|--------|----------|--------|--------|--------------------------|
| 1 | Player movement + weapon spread | 🟢 | High | S | `player.gd` 255L; multi-level spread, charge shot |
| 2 | Charge shot (Mega Man style) | 🟢 | Med | S | held-charge heavy blast, works |
| 3 | Shield + recharge | 🟢 | High | S | layered HP, Aegis 2× recharge |
| 4 | Lives + continues | 🟢 | High | S | base 3/3, continues prompt, autosave |
| 5 | Stamina / speed-boost | 🟡 | Med | S | SHIFT boost + regen; thin |
| 6 | Chrono / slow-mo | 🟡 | Med | M | meter drain/recharge; 3 upgrades; no tactical uses yet |
| 7 | XP / leveling (run) | 🟢 | High | S | level-ups unlock mods + scale stats |
| 8 | Score + high score | 🟢 | Low | S | present |
| 9 | Essence shards (run currency) | 🟢 | Med | S | collected, Gravity Well vacuum |
| 10 | Meta upgrades (12) | 🟢 | High | S | `meta.gd` 237L; shop, ranks, costs |
| 11 | Mods / equipment (3 slots) | 🟡 | Med | M | only 5 mods; unlock-by-level |
| 12 | Difficulty (E/N/H) | 🟢 | Med | S | just added; mults on HP/spawn/drop/essence/lives |
| 13 | Drops (7 powerup types) | 🟢 | Med | S | signature drops per enemy |
| 14 | Enemies (6 types) | 🟡 | High | M | great visuals (Fx3d); **behavior is thin** — mostly drift+home |
| 15 | **Boss** | 🔴 | **High** | **M** | 118L pretty shape; **no attack patterns, no phases** — just drifts |
| 16 | Wave design / escalation | 🟡 | High | M | linear spawn interval; types unlock at L2/3/4; no archetypes |
| 17 | Save / load / autosave | 🟢 | Med | S | slots + autosave |
| 18 | Juice (shake/hit-stop/flash/particles/banners) | 🟢 | High | S | solid; could push further |
| 19 | Music (procedural) | 🟡 | Med | L | static; no intensity layers |
| 20 | SFX (procedural) | 🟢 | Med | S | works |
| 21 | Background parallax | 🟢 | Low | S | scroller |
| 22 | Screens / UI (hangar/continue/gameover/HUD) | 🟢 | Med | S | complete |

**Read-out:** the meta/progression/juice scaffolding is strong. The two 🔴/🟡 combat-content rows — **Boss** and **Enemy behavior** — plus **Wave design** are where the game will feel empty first.

---

## 2. Priority tiers

### P0 — Quick wins (do first: high impact, small effort)
- [ ] **Kill-streak / combo system** — chain kills for score multiplier + juice (flash, SFX pitch). S effort, big feel bump.
- [ ] **Enemy behavior variety** — add 2–3 movement archetypes (sine-weave, strafe-burst, slow tank) to existing types. M effort.
- [ ] **Wave archetypes** — 3 set-piece wave flavors (wall gauntlet / swarm / nova storm) instead of pure linear spawn. M effort.
- [ ] **Boss: minimum viable combat** — 1 radial bullet pattern + 1 aimed spread, telegraphed. This alone fixes the "boss does nothing" hole. M effort.

### P1 — Core investment (the meat)
- [ ] **Boss phases** — 2–3 phases with distinct patterns, enrage at low HP, phase-transition telegraph + hit-stop. L effort.
- [ ] **Boss variety** — 2nd/3rd boss with different geometry + patterns, cycled per wave. L effort.
- [ ] **Wave director** — scripted escalation: intensity curve, mini-bosses, drop surges, difficulty-aware pacing. M–L effort.
- [ ] **Enemy AI depth** — targeting, dodge, formation behavior; sacred-geometry attack shapes (bullet patterns that mirror the enemy's shape). M effort.

### P2 — Depth & breadth
- [ ] **More mods** — 5 → 10+ with meaningful loadout tradeoffs. M effort.
- [ ] **Powerup tiers / stacking** — weapon/shield/energy scale up; rarity colors. M effort.
- [ ] **Chrono tactical uses** — slow-mo affects bullet speed, dodge windows, a "chrono burst" ability. M effort.
- [ ] **Dynamic music** — intensity layers that add/subtract with danger + boss state. L effort.
- [ ] **More meta upgrades** — new branches (e.g., start with a mod, double-drops, chrono start). S–M effort.

### P3 — Stretch / nice-to-have
- [ ] New enemy types (more platonic forms: icosahedron swarm, torus, etc.)
- [ ] Achievements / run stats screen
- [ ] Settings menu (audio vol, screen-shake toggle, colorblind palettes)
- [ ] New game+ / endless mode scaling

---

## 3. Workstreams (attack in parallel where the file sets don't collide)

| Stream | Systems touched | Files | Can batch with |
|--------|-----------------|-------|---------------|
| **A. Combat content** | Boss, enemy AI, wave director | `boss.gd`, `*_enemy.gd`, `main.gd` (spawn) | — (own the combat core) |
| **B. Juice & feedback** | combos, SFX, particles, shake | `main.gd`, `sfx.gd`, `hud.gd` | A (different funcs) |
| **C. Progression depth** | mods, powerups, upgrades | `meta.gd`, `powerup.gd`, `player.gd`, `hud.gd` | B |
| **D. Audio & presentation** | dynamic music, background | `music.gd`, `background*.gd` | C |

Suggested order: **A → B → C → D**, but B/C/D edits are largely independent of A and can be interleaved between combat passes.

---

## 4. Suggested next 3 tasks (start here)
1. **Boss: minimum viable combat** (P0) — radial + aimed patterns. Biggest single feel fix.
2. **Combo / kill-streak** (P0) — cheap, high payoff, feeds the score + juice.
3. **Enemy behavior variety** (P0) — 2–3 new movement archetypes so the field stops feeling uniform.

Each is a self-contained, testable unit. After these three, the game should feel dramatically more alive before we invest in boss phases + wave director.
