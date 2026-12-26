# Gloamreach (Roblox)

An original turn-based roguelike RPG for Roblox. Gather a party of up to four at
camp, pick a path through the Gloam, fight turn-based battles, collect relics,
and beat the boss to unlock the next Gloom tier.

Everything (camp, arenas, enemies, UI) is built from code with plain parts, so
there are no assets to upload. Swap in real models and art whenever you like.

## Run it in Roblox Studio
1. Install [Rojo](https://rojo.space): the VS Code extension or the CLI, plus the Rojo Studio plugin.
2. In this folder run `rojo serve`, open a new Baseplate in Studio, and press **Connect** in the Rojo plugin.
3. Delete the default Baseplate part (the game builds its own ground).
4. Press **Play**. To test parties, use **Test > Clients and Servers** with 2-4 players.
5. To test saving, publish the place and turn on **Game Settings > Security > Enable Studio Access to API Services**.

## How a run works
1. At camp, use the **Training Post** (or the Character button) to pick a class and lineage.
2. Walk to the **Gloam Gate** (or press Party), start or join a party, and the leader presses **Embark**.
3. The leader picks a stop on each layer of the map: **Fight**, **Elite**, **Rest** (heal 40%) or **Shrine** (pick a relic).
4. Battles are turn-based. Speed sets initiative each round. Abilities cost mana, and you gain 2 mana per turn.
5. When an enemy attacks you, a ring shrinks onto a target. Press **Space** (or the Guard button) as they meet:
   a perfect guard blocks 60% of the damage, a good one 30%.
6. Beat the Stag Matron at the end to finish the run and unlock the next Gloom tier.
   HP carries between fights. Fallen allies get back up at 25% after a win.

## Content
| | |
|---|---|
| Classes | Vanguard (tank), Arcanist (caster), Stalker (striker), Mender (support) |
| Subclasses (level 5) | Ironwarden / Bloodreaver, Pyreweaver / Voidscribe, Duskblade / Snarewright, Dawnkeeper / Rotspeaker |
| Lineages | Human, Mossborn, Cinderkin, Veilfolk |
| Statuses | Burn, Bleed, Stun, Weaken, Empower, Regen, Taunt, Shield |
| Enemies | Rotling, Briar Hound, Fen Crone, Cairn Sentinel (elite), The Stag Matron (boss, acts twice per round) |
| Relics | 11, from stat boosts to lifesteal, thorns, crits and post-battle healing |
| Gloom | Tiers 0-10: tougher enemies, more elites and more XP |

## Code map
| File | What it does |
|---|---|
| `src/shared/Config.luau` | Title and every balance number |
| `src/shared/Data/*.luau` | Classes, lineages, abilities, enemies and encounter groups, relics |
| `src/shared/BattleEngine.luau` | Turn rules: initiative, mana, damage, statuses, guard, enemy AI. Pure Luau |
| `src/shared/UnitFactory.luau` | Turns a player's class, level, lineage and relics into a battle unit |
| `src/shared/RunGenerator.luau` | Builds the branching map and relic offers |
| `src/server/World.luau` | Camp hub, battle arenas, moving characters |
| `src/server/Profiles.luau` | Saved progress (DataStore): class levels, subclasses, Gloom unlocked |
| `src/server/Parties.luau` | Party board: create, join, Gloom, embark |
| `src/server/RunManager.luau` | Runs an expedition: map choices, rest, shrine, rewards |
| `src/server/BattleController.luau` | Runs a battle: asks players for actions, guard timing, streams state |
| `src/server/Net.luau` | The two remotes, plus waiting for a reply from one player |
| `src/client/*.luau` | HUD: character, party, map, relic and battle screens |

## Tests
The battle engine, unit builder and map generator run outside Roblox with the
[Luau CLI](https://github.com/luau-lang/luau/releases):

```
luau tests/battle.test.luau     # rules tests
luau tests/balance.sim.luau     # rough win rates from auto-played battles
```

## Known limits of this first build
- The guard timing is measured on the client, so a cheater could fake perfect guards. That's fine for co-op PvE.
- Figures are placeholder blocks, and there are no attack animations or sounds yet.
- There is one region and one boss. Talent trees, camp upgrades and a currency are not built yet.
