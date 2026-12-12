# Grim Wilds (Roblox)

Starter build of a dark-forest survival game. Survive each night in a cursed
forest: gather wood, stone and berries by day, build campfires, and fend off
wraiths after dark.

## Run it
1. Install [Rojo](https://rojo.space) (VS Code extension or CLI) and the Rojo Studio plugin.
2. In this folder run `rojo serve`, then press Connect in the Studio plugin.
3. Press Play. Everything (map, enemies, UI) is built from code; no assets needed.

## Systems
| File | What it does |
|---|---|
| `src/shared/Config.luau` | All balance numbers |
| `src/shared/Recipes.luau` | Craftable items and costs |
| `src/server/WorldGen.luau` | Ground, fog, trees, rocks, berry bushes |
| `src/server/Gathering.luau` | Hold-to-gather prompts, resource respawn |
| `src/server/DayNight.luau` | Clock, dusk/dawn events, night counter |
| `src/server/Survival.luau` | Hunger, sanity, leaderstats (Nights, Best), death |
| `src/server/Campfires.luau` | Placeable fires that burn down; add wood to refuel |
| `src/server/Wraiths.luau` | Night enemies that avoid firelight |
| `src/server/Tools.luau` | Torch and Spear |
| `src/server/Crafting.luau` | Server-checked crafting |
| `src/client/HUD.client.luau` | Bars, inventory, craft buttons, toasts (E to eat) |
