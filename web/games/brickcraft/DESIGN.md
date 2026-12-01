# Brickcraft

Brickcraft is a breakout style game where bricks can supply raw materials. You smash the brick, catch the resources that might fall, then spend them at the workshop between levels to forge better balls, paddles, charms, and one-shot tools. Levels span five biomes which take you from the Clay Pits to the Deep Core.

## Overview

**Design Pillars**

1. **Easy Controls** Drag to move, tap to launch, flick up to use a tool. No on-screen buttons during play.
2. **Bricks Are Resources** What you break decides what you can forge, so where you aim matters.
3. **Forging Changes How You Play.** Ability to change the behavior of play and create new items that enhance the gameplay.
4. **Short And Satisfying** Casual and fun gameplay that doesn't require intensive focus or long hours.
5. **Mobile and Web Friendly** Designed to be mobile and web friendly, to work with either touch screens or keyboard and mouse.

## Core Loop

1. **Launch** the ball and break bricks...
2. **Catch** falling resources with the paddle...
3. **Clear** every breakable brick or lose all 3 balls (i.e. lives)...
4. **Forge** at the Workshop: craft, repair, upgrade, equip

## Controls

| Input | Action | Notes |
|---|---|---|
| Dra | Move Paddle | Relative movement at 1.25× gain; the bottom third is the thumb zone |
| Tap | Launch The ball | Under 8 pt of movement and 350 ms |
| Flick Up | Use Equipped Consumable | At least 60 pt in under 250 ms; the paddle glows when ready |
| Pause Icon | Pause | The only button in the UI |

Workshop screens use large bottom-sheet cards with 48 pt minimum tap targets, so every primary action is reachable by thumb.

## In-Level Collection

**How It Works** Breaking a brick releases resources that fall straight down at 140 pt/s. The ball travels at 340 pt/s or faster, so the paddle has time to do both jobs. Touch a resource with the paddle to collect it. Missed resources disappear.

**Rules**

- **Fixed Drops** Each brick has a set drop (see section 5), never a random amount, so players can plan hauls.
- **Haul Streak** Consecutive catches without a miss raise a quantity multiplier: ×1.25 at 5 catches, ×1.5 at 10, ×2 at 20. A miss resets it. Results round up.
- **Embers** Magma bricks drop red embers. Catching one shrinks the paddle 20% for 6 seconds, so you choose between dodging and catching nearby resources.
- **Magnet Pull** The Magnet Paddle and Tide Gem pull resources within a radius toward the paddle.

**Resources**

| Resource | Look | Source | Main uses | Rarity |
|---|---|---|---|---|
| Stone | Gray chip | Clay, Stone, Veins | Early balls, scaffolds | Common |
| Timber | Brown plank | Timber, Moss | Paddles, torches | Common |
| Coal | Black lump | Coal, Magma, Veins | Smelting, explosives | Common |
| Iron Ore | Rust nugget | Iron, Carts, Veins | Smelted into Iron Ingots | Uncommon |
| Gold Nugget | Yellow nugget | Gold bricks | Smelted into Gold Ingots | Rare |
| Crystal Shard | Blue triangle | Crystal, Veins (Lv 24+) | Gems, special balls | Rare |
| Voidstone | Purple diamond | Voidstone, bosses | Tier V gear | Very rare |

**Smelting (Forge).** 2 Iron Ore + 1 Coal → 1 Iron Ingot. 2 Gold Nuggets + 1 Coal → 1 Gold Ingot. 4 Crystal Shards → 1 Cut Gem (Gem Bench).

## 5. Brick Catalog

Every level is cleared by breaking all bricks except Granite. Codes are used in the layout grids.

| Brick | Code | HP | Behavior | Drops | Debut |
|---|---|---|---|---|---|
| Clay | C | 1 | Basic brick | 1 Stone | 1 |
| Stone | S | 2 | Basic brick | 2 Stone | 2 |
| Timber | T | 1 | Flammable: fire spreads to adjacent Timber and Moss | 1 Timber | 4 |
| Chest | B | 3 | Holds a blueprint, first break only | 1 Blueprint | 5 |
| Coal | K | 1 | Basic brick | 2 Coal | 6 |
| Powder Keg | P | 1 | Explodes in a 3×3 area; chains with other kegs | None | 8 |
| Iron | I | 3 | Tough | 1 Iron Ore | 11 |
| Ore Vein | V | 2 | Looks like Stone; sparkles after one hit or with a Lantern | 3 mixed shards | 13 |
| Moss | M | 1 | Regrows 8 s after breaking if a neighbor still stands; burns | 1 Timber | 15 |
| Gold | G | 2 | Glints | 1 Gold Nugget | 16 |
| Magma | L | 2 | Drops an Ember hazard | 1 Coal + Ember | 18 |
| Granite | X | ∞ | Indestructible bumper or wall | None | 21 |
| Kiln | N | 3 | Spawns a Clay brick in an adjacent empty cell every 6 s | 2 Stone | 23 |
| Crystal | Q | 1 | Brittle: breaking it also damages the bricks to its left and right | 1 Crystal Shard | 26 |
| Cart | R | 2 | Slides along its row at 40 pt/s, reverses at the edges | 1 Iron Ore | 28 |
| Warp | W | 2 | Comes in pairs; the ball exits from the twin | 1 Crystal Shard | 33 |
| Frost | F | 2 | Slows the ball 20% for 3 s on hit | 2 Stone | 36 |
| Voidstone | D | 5 | Bends the ball's path within 60 pt | 1 Voidstone | 41 |

Boss bricks use code H (head) and are described per level in the layout section.

## 6. The Workshop (Forging)

**Stations**

| Station | Unlocks | Function |
|---|---|---|
| Workbench | Level 1 | Craft Tier I gear and consumables |
| Forge | Level 6 | Smelt ingots (needs Coal); craft Tier II–III gear |
| Anvil | Level 16 | Upgrade tier, repair, salvage |
| Gem Bench | Level 26 | Cut Crystal into gems and socket gear |

**Forging flow**

1. Pick a recipe. Only blueprints you own appear.
2. Missing ingredients show in red with the level range where they drop.
3. **Strike:** tap three times as a hammer crosses a glowing zone. 0–1 hits makes **Rough** gear, 2 hits makes **Fine** (+15% effect), 3 hits makes **Flawless** (+30% effect). There is no failure state.
4. **Quick Forge** skips the minigame and always makes Rough gear.
5. Equip the item in a loadout slot.

**Durability.** Gear wears out by levels played, not bricks broken: Tier I lasts 8 levels, II 12, III 16, IV 20, V 25. Repairing costs half the recipe (rounded up). Salvaging refunds 60%. Relics never wear out.

**Loadout slots.** Ball 1, Paddle 1, Charm 2 (3 at level 20, 4 at level 40), Consumable 1 (2 at level 30), Relic 1 (from level 10, 2 at level 30).

**Tiers.** I Timber and Stone, II Iron, III Gold, IV Crystal, V Voidstone. Upgrading at the Anvil costs the next tier's ingredients and keeps the item's grade.

**Sockets and gems.** Fine gear has 1 socket, Flawless has 2. Gems: **Ember** (10% chance a hit ignites the brick), **Tide** (+30 pt magnet radius), **Echo** (10% chance a break releases a mini-ball for 4 s), **Glint** (+10% drops).

**Blueprints.** You start with Stone Ball, Oak Paddle, Pickaxe, and Scaffold. Everything else is discovered from Chest bricks, bosses, and star rewards (one blueprint per 12 stars).

## 7. Forgeable Items

Ingredient shorthand: Fe = Iron Ingot, Au = Gold Ingot.

**Balls**

| Item | Tier | Recipe | Effect |
|---|---|---|---|
| Pebble Ball | – | Free | Default. 1 damage |
| Stone Ball | I | 8 Stone | 2 damage to Clay, Stone, and Timber; 15% slower |
| Iron Ball | II | 6 Fe, 4 Stone | 2 damage to everything; normal speed |
| Gold Ball | III | 5 Au, 4 Fe | +50% drops from bricks it breaks |
| Magma Ball | III | 10 Coal, 4 Fe, 2 Crystal | Ignites bricks (1 damage per second for 3 s); fire spreads to Timber and Moss |
| Prism Ball | IV | 6 Crystal, 3 Au | Pierces the first brick after each bounce |
| Void Ball | V | 4 Voidstone, 4 Crystal, 2 Au | Curves gently toward the nearest brick |

**Paddles**

| Item | Tier | Recipe | Effect |
|---|---|---|---|
| Plank Paddle | – | Free | Default width |
| Oak Paddle | I | 10 Timber | +12% width |
| Spring Paddle | II | 8 Timber, 3 Fe | Every 5th bounce launches the ball 20% faster for 1 s |
| Iron Paddle | II | 6 Fe | Immune to Ember shrink |
| Magnet Paddle | III | 4 Fe, 3 Crystal | Pulls shards within 70 pt |
| Gilded Paddle | III | 4 Au, 4 Timber | One missed shard per level does not reset the Haul Streak |

**Charms** (passive)

| Item | Tier | Recipe | Effect |
|---|---|---|---|
| Pickaxe | I | 4 Timber, 2 Stone | The first brick broken after each launch drops double |
| Lantern | II | 3 Coal, 2 Fe | Shows a 2-bounce aim line and reveals Ore Veins |
| Backpack | II | 6 Timber, 2 Fe | Missed shards pile in a pit; recover 40% at level end |
| Hard Hat | II | 4 Fe, 4 Stone | The first ball lost each level bounces off the floor once |
| Fuse | II | 5 Coal, 3 Timber | Every 12th brick broken explodes in a 3×3 area |
| Grapple | II | 3 Fe, 3 Timber | Once per level, the ball sticks to the paddle on a catch; tap to relaunch |
| Horseshoe | III | 2 Fe, 1 Au | 15% chance a brick drops one bonus shard |

**Consumables** (flick up to use; each craft yields 2)

| Item | Tier | Recipe | Effect |
|---|---|---|---|
| Scaffold | I | 6 Timber | A floor appears for 6 s |
| Torch | I | 3 Timber, 1 Coal | Fireball for 8 s: pierces and burns |
| Powder Charge | II | 4 Coal, 2 Timber | The next brick hit detonates in a 5×5 area |
| Mine Cart | II | 4 Fe, 2 Timber | A cart sweeps the bottom for 5 s and collects every falling shard |
| Geode Burst | IV | 3 Crystal | The ball splits into 3 for 10 s |

## 8. Special Items

Special items are found, never forged.

**Boss relics** (never wear out)

| Relic | Source | Effect |
|---|---|---|
| Burrower's Tooth | Level 10 | The first hit on any brick with 3+ HP deals double damage |
| Warden's Seed | Level 20 | Moss stops regrowing and drops 2 Timber |
| Slag Heart | Level 30 | Embers become Coal pickups instead of hazards; unlocks the Magma Ball blueprint |
| Prism Core | Level 40 | Breaking a Crystal brick shatters all adjacent Crystal bricks; unlocks the Void Ball blueprint |
| Deep Core Heart | Level 50 | Unlocks Endless Deep mode; Voidstone drops ×2 |

**Chest relics** (found once each, from Chest bricks after level 25)

| Relic | Effect |
|---|---|
| Anvil Dust | Your first forge each Workshop visit is automatically Flawless |
| Cartographer's Map | Previews the next level's layout and reveals its hidden star goal |
| Spare Pickaxe | Start each level with a 4th ball |
| Foreman's Whistle | Haul Streak cap rises to ×3 |
| Glassblower's Lens | After a 10-catch streak, the next ball pierces 1 extra brick |

**Cursed items** come from Cracked Chests (levels 22, 34, and 44). Taking one is optional, and you can drop it by salvaging it at the Anvil.

| Item | Upside | Cost |
|---|---|---|
| Glass Ball | 2× damage | Losing the ball fails the level |
| Greedy Pick | +100% drops | Paddle 25% narrower |
| Fever Lamp | +50% drops | Ball 30% faster |

**Synergies** that make each run feel different:

- Torch or Magma Ball + Timber and Moss bricks: fire spreads across whole sections.
- Fuse + Powder Kegs: chain explosions.
- Grapple + Lantern: line up a precise shot at a single brick.
- Prism Core + Crystal Caverns levels: whole crystal sections collapse from one hit.
- Mine Cart + Haul Streak: build a long streak, then sweep up the leftovers.

## 9. Progression and Pacing

| Chapter | Levels | Typical haul per level | Gear tier available | Target fail rate |
|---|---|---|---|---|
| 1. Clay Pits | 1–10 | 30–45 shards | I | about 5% |
| 2. Ironwood Hollow | 11–20 | 40–60 | II | about 10% |
| 3. Ember Depths | 21–30 | 50–70 | II–III | about 15% |
| 4. Crystal Caverns | 31–40 | 55–80 | III–IV | about 18% |
| 5. The Deep | 41–50 | 60–90 | IV–V | about 22% |

Fail rate is the share of first attempts that run out of balls.

**Stars.** Every level has 3 stars: clear it, hit the resource quota, and clear it without losing a ball. That makes 150 stars in total, and every 12 stars earns a blueprint.

**Failure.** There is no energy system. Players retry immediately and keep 50% of the shards from the failed attempt.

**Checkpoint levels.** Levels 25 and 45 are Mixed Wall levels that use every brick unlocked so far. Earning all 3 stars on either awards a bonus blueprint.

**Economy check.** A Tier I item costs about one level of hauling, Tier III costs two to three levels, and Tier V costs four to five, plus Coal for smelting. Repairs cost half. The goal is that players are always one forge away from something they want.

## 10. Level Layouts, 1–50

Layouts use 7 columns and 4–10 rows. **Quota** is the target for the second star. A new brick always debuts in a gentle layout with only a few of them, then returns in tougher combinations later.

**Grid legend.** C Clay, S Stone, T Timber, B Chest, K Coal, P Powder Keg, I Iron, V Ore Vein, M Moss, G Gold, L Magma, X Granite, N Kiln, Q Crystal, R Cart, W Warp, F Frost, D Voidstone, H boss head or core, and a dot for an empty cell.

### Chapter 1: Clay Pits (levels 1–10)

Goal: teach the loop. Materials: Stone, Timber, Coal.

| Lvl | Layout | Bricks | New or twist | Quota |
|---|---|---|---|---|
| 1 | Solid wall, 4 rows | C | Tutorial: drag, tap to launch, catch shards. Drops fall slowly | 12 Stone |
| 2 | Solid wall, 5 rows | C, S | Stone bricks (2 HP). First forge: Stone Ball | 20 Stone |
| 3 | Checkerboard, 5 rows | C, S | Gaps teach angled shots and catching from the side | 22 Stone |
| 4 | Pyramid, 5 rows | C, S, T | Timber bricks. Forge goal: Oak Paddle | 12 Timber |
| 5 | Twin towers with a gap | C, S, T, B | First Chest brick and first blueprint | 18 Stone, 6 Timber |
| 6 | Staircase, 6 rows | C, S, T, K | Coal. Forge unlocks and smelting is explained | 10 Coal |
| 7 | Arch with an open center | S, T, K | The ball can reach the back row and ricochet | 14 Stone, 8 Timber |
| 8 | Cross with kegs | S, T, K, P | Powder Kegs and chain explosions (grid below) | 12 Coal |
| 9 | Alternating Timber and Stone bands | S, T, K, P | Torch becomes craftable; Timber bands burn from one hit | 16 Timber |
| 10 | Boss: The Burrower | S, H | A coiled worm that descends (grid below). Reward: Burrower's Tooth and the first Relic slot | 25 Stone |

**Level 8: Cross with kegs**

```
. . . S . . .
. . . T . . .
S T P K P T S
S T K K K T S
. . . T . . .
. . . S . . .
```

**Level 10: The Burrower.** The worm is made of Stone bricks. The whole wall drops one row every 15 seconds, and reaching the paddle row costs a ball. Break the head (H, 5 HP) to win. It is best approached from the open side, where the worm curls.

```
S S S S S S .
. . . . . S .
. S S S S S .
. S . . . . .
. S S S S S H
```

### Chapter 2: Ironwood Hollow (levels 11–20)

Goal: introduce Iron, hidden value, and timing pressure. Materials: Iron Ore, Gold, plus Timber and Coal.

| Lvl | Layout | Bricks | New or twist | Quota |
|---|---|---|---|---|
| 11 | Iron frame around a Stone core | I, S | Iron bricks (3 HP). Forge goal: Iron Ball | 8 Iron Ore |
| 12 | Alternating Iron and Clay columns | I, C, T | Tall lanes create narrow ricochets | 10 Iron Ore |
| 13 | Honeycomb, 6 rows | S, V, K | Ore Veins hide extra shards. Forge goal: Lantern | 6 Veins broken |
| 14 | Hourglass with a narrow neck | I, S, V, K | The neck forces precise shots | 12 Coal, 8 Iron Ore |
| 15 | Garden, 6 rows | M, T, S | Moss regrows; fire clears it | 20 Timber |
| 16 | Diagonal gold seam | G, S, I | Gold bricks. First Gold Ingots at the Forge | 6 Gold Nuggets |
| 17 | Zigzag, 7 rows | I, G, M, V | Mixed materials; forge a full Tier II loadout. Anvil unlocks | 10 Iron Ore, 4 Gold |
| 18 | Magma pockets | L, S, M | Magma and Embers: dodge or catch | 12 Coal |
| 19 | Diamond cage | I, G, V | A tough Iron shell hides a gold core | 8 Gold Nuggets |
| 20 | Boss: Root Warden | T, M, I, H | A tree boss (grid below). Reward: Warden's Seed and the 3rd Charm slot | 30 Timber |

**Level 20: Root Warden.** Break the Heartwood (H, 6 HP) at the center of the trunk. The canopy of Moss regrows every 6 seconds around it, so fire or speed is the answer. Iron roots at the base protect against shots from below.

```
. M M M M M .
M M M M M M M
. M M T M M .
. . . T . . .
. . . H . . .
. I . T . I .
I I I I I I I
```

### Chapter 3: Ember Depths (levels 21–30)

Goal: add pressure and hazards. Materials: Gold, Crystal (from Veins at first), Coal.

| Lvl | Layout | Bricks | New or twist | Quota |
|---|---|---|---|---|
| 21 | Granite pillars as bumpers | X, S, L | Granite is indestructible; angle shots around the pillars | 14 Stone, 8 Coal |
| 22 | Vault with a Cracked Chest | G, X, B | First cursed item offer | 8 Gold Nuggets |
| 23 | Furnace | N, C, K | Kilns respawn Clay, so break them first | 16 Coal |
| 24 | Lava river, diagonal band | L, S, V | Veins can now drop Crystal Shards | 4 Crystal |
| 25 | Mixed Wall pyramid (checkpoint) | S, I, G, L, N | Every brick so far in one layout | 10 Iron Ore, 6 Gold |
| 26 | Geode | Q, S, G | Crystal bricks. Gem Bench unlocks (grid below) | 8 Crystal |
| 27 | Cavern roof with gaps | X, S, I, K | A Granite ceiling hides the back row; ricochet through the gaps | 14 Coal, 10 Iron Ore |
| 28 | Rail yard with 2 rails | R, I, K | Cart bricks slide; time shots around them | 12 Iron Ore |
| 29 | Powder cellar | P, X, S, K | Granite dividers turn the kegs into a chain puzzle | 16 Coal |
| 30 | Boss: Slag Golem | S, G, N, L, I, H | A humanoid wall (grid below). Reward: Slag Heart, 2nd Relic slot, 2nd Consumable slot | 10 Gold Nuggets |

**Level 26: Geode**

```
. Q Q Q Q Q .
Q S S S S S Q
Q S G G G S Q
Q S S S S S Q
. Q Q Q Q Q .
```

**Level 30: Slag Golem.** Break the core (H, 8 HP) in the chest. The Kiln in its belly rebuilds Stone every 6 seconds, and the Magma arms drop Embers, so you must choose which shards to catch.

```
. . S S S . .
. . S H S . .
L S S S S S L
L . S N S . L
L . S S S . L
. . S . S . .
. . I . I . .
```

### Chapter 4: Crystal Caverns (levels 31–40)

Goal: spatial puzzles and angled play. Materials: Crystal, Gold.

| Lvl | Layout | Bricks | New or twist | Quota |
|---|---|---|---|---|
| 31 | Prism fan | Q, S, G | Crystal chains reward angled shots | 10 Crystal |
| 32 | Stalactites | S, Q, I | Hanging columns of different heights | 8 Crystal, 8 Iron Ore |
| 33 | Warp gate | W, S, Q | Warp bricks in pairs; the ball exits from the twin | 8 Crystal |
| 34 | Vault with a Cracked Chest | W, G, X, B | Second cursed item offer | 10 Gold Nuggets |
| 35 | Mirror room | Q, W | Symmetric layout with mirrored warp pairs | 12 Crystal |
| 36 | Frozen wall | F, I, S | Frost bricks slow the ball while shards keep falling at normal speed | 12 Stone, 6 Iron Ore |
| 37 | Crystal storm, 14 Crystal bricks | Q, M | Crystal breaks chain left and right; dense rows collapse in cascades | 14 Crystal |
| 38 | Rail and warp | R, W, F | Carts slide past Warp pairs, making timing shots | 10 Iron Ore, 8 Crystal |
| 39 | Gauntlet | X, Q, F | Granite lanes form narrow corridors | 12 Crystal, 6 Gold |
| 40 | Boss: Prism Weaver | Q, W, F, S, H | A spider web (grid below). Reward: Prism Core, Void Ball blueprint, 4th Charm slot | 16 Crystal |

**Level 40: Prism Weaver.** The Warp pair at the top and bottom swaps the ball between the web's halves, and Frost strands slow it. Break the body (H, 8 HP) at the center.

```
Q . . W . . Q
Q Q . F . Q Q
. Q F H F Q .
Q Q . S . Q Q
Q . . W . . Q
```

### Chapter 5: The Deep (levels 41–50)

Goal: everything together, with the biggest hauls in the game. Materials: Voidstone, plus all others.

| Lvl | Layout | Bricks | New or twist | Quota |
|---|---|---|---|---|
| 41 | Void seed, 3 Voidstone in a Stone shell | D, S | Voidstone bricks bend the ball's path | 3 Voidstone |
| 42 | Orbit | D, Q, G | Voidstone center ringed by Crystal and Gold | 3 Voidstone, 8 Crystal |
| 43 | Deep rails | R, F, L | Carts, Frost, and Magma in alternating rows | 12 Iron Ore, 10 Coal |
| 44 | Vault with a Cracked Chest | D, X, B | Third cursed item offer | 4 Voidstone |
| 45 | Collapsing roof (checkpoint) | All | Mixed Wall that descends one row every 20 s | 10 Iron Ore, 8 Gold, 6 Crystal |
| 46 | Void and fire | D, L, N, P | Kilns refill under fire; kegs cut a path through | 4 Voidstone |
| 47 | The maze | X, W, S | Granite walls with Warp shortcuts | 12 Crystal |
| 48 | Heart of ore | G, Q, D | The richest level in the game, 90+ shards available | 12 Gold, 12 Crystal |
| 49 | Last stand | N, L, I, F | A descending wall plus Kilns that refill it | 12 Iron Ore, 3 Voidstone |
| 50 | Boss: The Deep Core | I, L, N, D, X | Three layers (grid below). Reward: Deep Core Heart and Endless Deep mode | 6 Voidstone |

**Level 50: The Deep Core.** Three layers: an Iron shell, a Magma and Kiln mantle, and a Voidstone core (each D has 5 HP). The Kilns refill the mantle while you work toward the center, and the core's gravity bends your shots inward.

```
X I I I I I X
I L N L N L I
I N L D L N I
I L D D D L I
I N L D L N I
I L N L N L I
X I I I I I X
```

## Appendix: Open Questions and Next Steps

- **Feel tuning.** Test the ratio of shard fall speed to ball speed on a real iPhone 12. About 0.4 is the starting target.
- **Strike minigame.** Prototype it early. It has to feel good in three taps or players will use Quick Forge forever.
- **Endless Deep.** Decide whether it uses procedural layouts built from the brick sets above.
- **Monetization.** This document does not cover it; decide before locking the economy numbers.
- **Naming.** Run the trademark and App Store check on Brickcraft and the alternates.
- **Playtesting.** Validate fail rates and forging pace per chapter against the targets in section 9.
