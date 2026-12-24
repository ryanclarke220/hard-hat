# Hard Hat: Game Spec

A Roblox digging game where the ground fights back. Dig with an excavator, parry buried hazards with a timed bucket slam, and choose between banking your haul and pushing deeper.

- **Working title:** Hard Hat (Studio place: `HardHat`)
- **Players:** up to 6 per server, each with their own pit
- **Session:** short shifts, 4 minutes of digging at most (the timer pauses while choosing)
- **Pillars:** (1) digging feels great, (2) skill feeds luck, (3) one more shift

All numbers here are starting values. They live in `src/Shared/Config` and get tuned through playtesting.

## 1. Scope

### Vertical slice (v0.1)

| Feature | Amount |
|---|---|
| Pit layout | 1, copied for 6 plots |
| Digger | 1, fixed in place. The arm aims; it does not drive |
| Layers per shift | 3 |
| Hazards | 2 |
| Perks | 4 |
| Permanent upgrades | 3 |
| Ore variants | 4 |
| Operator classes | 5 |
| Saving | Cash, upgrades, classes, stats |

### Not in v0.1

Do not build these unless asked: driving, relic crates, enemies or bosses, extra sites, trading, leaderboards, game passes, developer products, daily rewards.

## 2. Core loop

1. **Start** a shift at your pit.
2. **Dig** by aiming and biting. Bites remove terrain and can uncover ore.
3. **Parry** hazards that some bites wake up.
4. **Clear the layer** by removing enough ground.
5. **Bank or push:** take the money, or pick 1 of 3 perks and go deeper.
6. **Spend** cash on upgrades and class rolls, then start again.

### Shift state machine (server-owned, one per player)

```
Idle -> Digging <-> HazardActive
           |
           v
        Choosing -> Digging   (perk picked, next layer)
           |
           v
        Results -> Idle
```

| State | Allowed requests | Shift timer |
|---|---|---|
| Idle | Start shift, buy upgrade, roll class, equip class | Stopped |
| Digging | Bite | Running |
| HazardActive | Parry | Running |
| Choosing | Bank or pick a perk | Paused |
| Results | None. Returns to Idle after 3 s | Stopped |

- Digging and HazardActive can both move straight to Results, on time up or a broken hull.
- If time runs out during a hazard, resolve the hazard first.
- Choosing lasts 15 s. No answer means bank.
- Clearing layer 3 banks automatically.
- After every bite, check for a layer clear before rolling for a hazard. A bite that clears the layer never wakes one.
- A parry can also clear the layer. The hazard resolves back to Digging first, then the clear check runs.

### How a shift ends

| Ending | Payout |
|---|---|
| Banked after layer 1 / 2 / 3 | Haul x1.0 / x1.5 / x2.25 |
| Time up | Haul x1.0 |
| Hull broken | Haul x0.5 |
| Player leaves mid-shift | Haul x0.5, saved on leave |
| Server shuts down mid-shift | Haul x1.0 |

Round the final payout down. A shift pays out exactly once.

## 3. Digging

- The dig volume is 48 x 48 studs and 16 deep. **The same volume is reused for every layer:** while the player is choosing, the server refills it with the next layer's material and the depth display goes up. The rig never moves down.
- A bite is one `Terrain:FillBall` with `Air`, run **on the server only**. Do not also carve on the client, because this can make terrain visibly roll back.
- The client hides the delay by starting the arm swing immediately. It measures how long holes take to appear and times the bucket, dust and sound to land at that moment (0.12 to 0.35 s after the click). Finds and rewards appear only after the server replies.
- The camera is fixed on your own pit, above and to one side so the boom does not block the view.
- A click in the last 0.2 s of the cooldown is remembered and fires when the cooldown ends. The server still enforces the full cooldown.
- **Until milestone 3:** players are seated when they spawn, and the pit refills 1.5 s after the layer would clear.

| Setting | Value |
|---|---|
| Bite radius | 7 studs |
| Bite cooldown | 0.8 s |
| Layer cleared at | 35% of the volume removed (expected 18 to 25 bites) |
| Minimum ground removed per bite | 100 cubic studs, otherwise the bite is rejected. Predicted before carving, so a rejected bite changes nothing |
| Shift timer | 240 s |
| Hull | 100, not restored between layers |

**Measuring progress:** read voxel occupancy inside the dig volume around the bite, before and after carving. Removed volume is the occupancy difference x 64 (one voxel is 4 x 4 x 4 studs).

### Layers

| Layer | Material | Ore value | Hazard bonus | Hazard windup |
|---|---|---|---|---|
| 1 | Ground | 3 | 5 | x1.0 |
| 2 | Sandstone | 5 | 8 | x0.9 |
| 3 | Basalt | 8 | 12 | x0.8 |

Each accepted bite has a 35% chance to uncover one ore.

## 4. Parrying

After an accepted bite there is a 50% chance to wake a hazard, with at least 3 hazard-free bites between hazards (about 4 hazards per layer). Digging is blocked until it resolves.

| Hazard | Windup | Damage | Tell |
|---|---|---|---|
| Boulder | 0.9 s | 15 | Steady shake, then a sharp flash as it leaps out |
| Gas pocket | 1.3 s | 22 | Inflates with a hiss, a fake pulse halfway, then the real flash as it balloons |

| Result | Timing | Effect |
|---|---|---|
| Perfect | within 80 ms | Full hazard bonus, combo +1, carves a free bite-sized hole |
| Good | within 180 ms | Half hazard bonus, combo unchanged |
| Miss | anything else, or no press | Damage, combo resets to 0 |

**The real flash comes 0.25 s before impact**, so players react to it instead of guessing. The windup is the total time and includes the flash. The real flash looks and sounds the same for every hazard, and fake pulses never use it. A ring appears with it and closes onto the hazard exactly at impact.

**Where it wakes:** the bite spot is already dug out, so the server checks 8 points 7 studs around it, at ground level and inside `DigVolume`, and picks the one with the most ground left. If they are all nearly empty it looks further out. A Perfect parry's free hole is carved at the same spot.

The free hole counts towards layer progress but does not roll for ore. It skips the 100 cubic stud minimum, so a Perfect always carves.

One attempt per hazard. Pressing early counts as a miss, so mashing never pays. "Too early" shows at once, but the damage lands at impact.

No hazard wakes while a refill is pending, and the pit never refills during a hazard.

**Until milestone 3:** a broken hull refills after 1.5 s and resets the combo. Digging stays open meanwhile, because the 3 hazard-free bites take longer than the refill.

### Judging fairly

1. The server sets `impactAt = workspace:GetServerTimeNow() + windup` and sends it in `HazardTell`.
2. The client lines the tell up with `impactAt` using the same clock.
3. The client sends `pressedAt` from `GetServerTimeNow()`.
4. The server rejects the request if it is malformed, the id is not the active hazard, an attempt was already used, `pressedAt` is more than 50 ms in the future, or it arrived more than 250 ms after `pressedAt`. **A rejected request does not use up the attempt.**
5. Otherwise the attempt is used, and the server judges `pressedAt` against `impactAt`. A valid but early press is a miss.
6. With no valid attempt, the server records a miss at `impactAt + Good window + 250 ms`.

The client plays the likely result as soon as the button is pressed, using the same judging code (`Shared/Logic/ParryLogic`). Hull and combo only change when the server replies, and the server's result wins if they differ.

**Known limit:** an exploiter can still forge a timestamp inside the 250 ms allowance. That is an accepted trade-off for fair play on normal connections. Damage, loot and combo stay on the server.

## 5. Luck and ore variants

**Skill feeds luck.** `luck = 1 + 0.1 x min(combo, 10)`, so a 10 combo doubles it. Class bonuses are added after that. The total is capped at 3.

| Variant | Base chance | Value |
|---|---|---|
| Normal | 89% | x1 |
| Shiny | 8% | x3 |
| Golden | 2.5% | x10 |
| Radioactive | 0.5% | x50 |

Multiply the Shiny, Golden and Radioactive chances by luck. Normal takes whatever is left.

## 6. Perks (reset every shift)

After layers 1 and 2, offer 3 different perks from the 4. Picking the same perk twice stacks it.

| Id | Name | Effect |
|---|---|---|
| `BlastRadius` | Blast Radius | Perfect parry holes are 3 studs wider in radius |
| `QuickHydraulics` | Quick Hydraulics | Bite cooldown -15% |
| `PatchKit` | Patch Kit | Repair 25 hull now, up to the maximum |
| `SteadyHands` | Steady Hands | Good window +60 ms |

## 7. Operator classes

A roll costs **100 cash**. Classes are kept once unlocked, and one can be equipped at a time. New players start with none. A duplicate refunds 25 cash.

| Rarity | Chance | Class | Effect |
|---|---|---|---|
| Common | 60% | Labourer | Ore and hazard loot +10% |
| Uncommon | 25% | Mechanic | Maximum hull +25 |
| Rare | 11% | Prospector | Luck +0.5 |
| Epic | 3.5% | Demolitionist | Perfect parries set off 2 extra explosions, each with its own 35% ore chance (see below) |
| Legendary | 0.5% | Daredevil | Ore and hazard loot x2, maximum hull halved |

- **Demolitionist explosions** are bite-sized holes at random points near the hazard, always inside the dig volume. They count towards layer progress.
- **Pity:** Epic or better is guaranteed within 50 rolls. If the last 49 rolls had none, the next is forced: 87.5% Epic, 12.5% Legendary. Any Epic or Legendary resets the counter.
- **Class rolls always use the listed odds.** Parry luck affects ore variants only, so the odds shown on screen stay true.
- Show the odds and the pity counter next to the roll button, read from the same config the server rolls with.
- A Legendary is announced to everyone in the server.

**Rolls are earned through play only.** Never sell rolls, luck or cash for Robux. Doing so would bring in Roblox's paid random item rules.

## 8. Permanent upgrades

Cost of the next level: `floor(150 x 1.6 ^ currentLevel)`, up to level 10. The first five cost 150, 240, 384, 614 and 983.

| Id | Effect per level |
|---|---|
| `bucket` | Bite radius +0.5 studs |
| `engine` | Bite cooldown x0.96 |
| `hull` | Maximum hull +10 |

**Order for maximum hull:** (base + upgrade + Mechanic bonus), then Daredevil halving.

**Balance target:** an early shift banked after layer 2 averages about 190 cash, and a full 3-layer clear about 535. These come from a simulation with no upgrades, class or perks, 20 bites per layer, and a player who parries 45% Perfect, 30% Good and 25% Miss. Rare variants pull the average up, so a typical shift pays a little less.

## 9. Feedback ("juice")

| Moment | Feedback |
|---|---|
| Bite | Arm weight, dust, crunch, small camera kick |
| Ore found | Pop, value number, sound pitched by variant |
| Rare variant | Coloured glow through the dirt before the reveal |
| Perfect parry | 60 to 80 ms visual freeze, camera kick, shatter, pitch rises with combo |
| Miss | Dull thud, red edge, combo text breaks |
| Class roll | Slowing reel. The server decides the result before it spins |
| Payout | Count-up with the multiplier landing last |

The freeze is client-side visuals only; never pause server time. Tells use shape and sound as well as colour. Avoid rapid full-screen flashing.

## 10. Controls and UI

| Action | PC | Touch | Gamepad |
|---|---|---|---|
| Aim | Mouse | Tap position | Right stick |
| Bite | Left click | Tap the ground | R2 |
| Parry | F | Large button | X |

During a shift the character stays seated at the rig, with jumping disabled.

| Screen | Contents |
|---|---|
| HUD | Hull, timer, depth, layer progress, combo and luck, haul |
| Choice | Bank value, 3 perks, countdown |
| Results | How it ended, best find, haul, multiplier, payout |
| Shop | 3 upgrades with level, effect and cost |
| Classes | Roll button, odds, pity counter, owned classes |

## 11. World setup (Studio)

| Tag | On | Purpose |
|---|---|---|
| `PitPlot` | Model | One player plot |
| `DigVolume` | Part inside a plot | Invisible, anchored, no collision. Defines the diggable box |
| `DiggerRig` | Model inside a plot | The excavator |
| `OperatorSeat` | Seat inside a plot | Where the player sits |

- `DigVolume` must be unrotated, 48 x 16 x 48 studs, with its edges on the 4-stud voxel grid.
- The pit's walls and floor are **Parts, not terrain**, so large bites cannot break through them.
- Terrain is drawn about 2 studs above the top of `DigVolume`. Leave room for that when building the rim.
- `DiggerRig` needs parts named `Base`, `Boom`, `Stick` and `Bucket`, and an attachment named `Shoulder` in `Base`. Code poses the arm, with Boom and Stick lengths read from their Z size. Set `CanQuery` off on every rig part.
- Set `ModelStreamingMode` to `Persistent` on each `PitPlot`.
- The server sets two attributes on each `PitPlot`: `OwnerUserId` and `Refilling`.
- Leave at least 40 studs between dig volumes.
- The default Baseplate must not run through a pit.

UI is found by tag as well: `UI_Hud`, `UI_Choice`, `UI_Results`, `UI_Shop`, `UI_Classes`.

### Models (Blender)

Final 3D models are made in **Blender** and imported into Studio in milestone 6. Until then, everything stays grey-box: Studio parts, plus the hazards the client builds in code.

| Model | Replaces | Must keep |
|---|---|---|
| Digger | The parts in `DiggerRig` | Separate meshes named `Base`, `Boom`, `Stick` and `Bucket`, and the `Shoulder` attachment |
| Boulder, gas pocket | The balls made in `HazardVisual` | About 6.5 studs across, centred on their origin |
| Pit surround | The visible walls and deck | The simple wall and floor parts stay as invisible collision |

- **The code poses the digger, not Blender.** No bones or animations are needed.
- Boom and Stick run along their Z axis, joint to joint, and are currently 34 studs long. Code reads each length from the mesh's Z size, so nothing may stick out past the joints.
- The Bucket hangs from the middle of its top, with the teeth at the bottom. Code reads its height from its Y size.
- The gas pocket needs to look right when it inflates and flashes, because code changes its size, colour and material.
- The ground stays as Roblox terrain so it can be dug. Dust, gas and the timing ring stay as Studio effects.
- Each mesh must be under Roblox's limit of 20,000 triangles, and watertight. Aim far lower, since up to 6 pits are on screen.
- Imports often arrive at the wrong scale or rotation, so check the size in studs, anchor the parts and turn `CanQuery` off.
- Swapping in the hazard meshes needs a small change to `HazardVisual`, done in milestone 6.

## 12. RemoteEvents

Everything is a `RemoteEvent`; there are no RemoteFunctions. The server creates them from one list in `Shared/Net.luau`, so they are version-controlled.

### Client to server (requests)

| Name | Arguments | Server checks |
|---|---|---|
| `ClientReady` | none | Once per join. Server replies with the current state and profile |
| `RequestStartShift` | none | Profile loaded, state is Idle, player owns a plot |
| `RequestBite` | `target: Vector3` | State, cooldown (100 ms tolerance), finite numbers, inside own dig volume, enough ground, no active hazard |
| `RequestParry` | `hazardId: string, pressedAt: number` | Section 4 rules |
| `RequestChoice` | `choice: string` | State is Choosing, and choice is `"Bank"` or an offered perk id |
| `RequestBuyUpgrade` | `upgradeId: string` | State is Idle, known id, below max level, enough cash |
| `RequestRollClass` | none | State is Idle, enough cash |
| `RequestEquipClass` | `classId: string` | State is Idle, class owned. `""` unequips |

The client never sends prices, rewards, damage, odds or results.

### Server to client (events)

| Name | Sent to | Payload |
|---|---|---|
| `ShiftState` | Owner | `state, layer, endsAt, timeLeft, hull, maxHull, haul, combo, luck, progress`. Until milestone 3, only `hull, maxHull, combo` |
| `BiteResult` | Everyone | `userId, source, position, radius, find?` where `source` is `"Bite"`, `"Parry"` or `"Explosion"` and `find` is `{ variant, value }`. Sent once per hole |
| `HazardTell` | Owner | `hazardId, kind, position, impactAt` |
| `HazardResult` | Owner | `hazardId, result, damage, combo, hull`. `bonus` joins in milestone 3 |
| `ChoiceOffered` | Owner | `perkIds, bankValue, expiresAt` |
| `ShiftEnded` | Owner | `ending, haul, multiplier, payout, bestFind?` |
| `RollResult` | Owner | `classId, rarity, isDuplicate, refund, sinceEpic` |
| `ProfileChanged` | Owner | `cash, upgrades, classes, rolls, stats` |
| `Announce` | Everyone | `userId, classId` |
| `Rejected` | Owner | `request, reason` |

## 13. DataStore schema

- **Store:** `HardHat_v1` when live, `HardHat_dev` in Studio, so testing never touches live saves
- **Key:** `player_<UserId>`

```lua
{
    version = 1,
    cash = 0,
    upgrades = { bucket = 0, engine = 0, hull = 0 },
    classes = {
        owned = {},      -- [classId] = times rolled
        equipped = "",   -- "" means none
    },
    rolls = { total = 0, sinceEpic = 0 },
    stats = {
        shifts = 0,
        bestLayer = 0,
        bestCombo = 0,
        perfectParries = 0,
        totalEarned = 0,
    },
    session = { jobId = "", updatedAt = 0 },  -- save lock, never sent to clients
}
```

### Saving rules

1. Use `UpdateAsync` for loads and saves, inside `pcall`, with retries and increasing waits.
2. **If a load fails, never fall back to a blank profile.** Kick with a friendly message, so a real save cannot be overwritten.
3. Loading claims the session lock. If another server updated it within the last 150 s, retry for about 30 s, then take it over.
4. Only write if this server still holds the lock. If it was lost, stop saving and kick the player.
5. Save every 60 s, after a shift ends (at most once per 10 s), on leave, and in `BindToClose`. Release the lock on the last save.
6. On load, fill in missing fields from the defaults and run migrations by `version`.
7. Shift state is never saved. Only its payout is.

## 14. Build order

| # | Milestone | Done when |
|---|---|---|
| 1 | **Dig feel:** grey-box pit, bite, dust, sound, camera | Digging for a minute is fun with no rewards |
| 2 | **Parry:** both hazards, judging, combo, feedback | Perfect parries feel great and misses feel fair |
| | **Stop and playtest. If it isn't fun yet, fix it before going on.** | |
| 3 | **Shift loop:** states, layers, haul, perks, bank or push, payouts | A full shift works from start to results |
| 4 | **Saving and upgrades** | Cash and upgrades survive a rejoin |
| 5 | **Rolling:** variants, classes, pity, odds screen | Rolls match the listed odds in a simulated test |
| 6 | **Polish and publish:** Blender models, UI, mobile and gamepad, multiplayer test | No grey-box models are left, and two players can play side by side without errors |

If time runs short, ship milestones 1 to 4 as v0.1 and add rolling straight after.

## 15. Later ideas

Relic crates opened after a shift, new sites and hazards, more classes and perks, drivable diggers, boss layers, leaderboards, cosmetic game passes sold directly.
