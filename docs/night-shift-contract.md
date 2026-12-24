# Night Shift: how front end and back end fit together

You work the night shift in a small kitchen with a back door. People come to the door to be fed. So do anomalies, which look almost like people. Feed the people, shoot the anomalies, and last until sunrise. For 1 to 4 players.

This page covers what the code can't say by itself. The names, types and numbers are in the files.

## Where things are

| You need | File |
| --- | --- |
| Requests, and things that just happened | `src/shared/Network/Messages.luau` |
| Current values: phase, power, money, a visitor's order | `src/shared/Attributes.luau` |
| Finding the pots, the door, visitors, the monster | `src/shared/World.luau` |
| Night length, pay, fines, scare timing | `src/shared/Settings.luau` |
| Recipes, and filling a bowl | `src/shared/Dishes.luau` |
| How to spot an anomaly, in words | `src/shared/Tells.luau` |
| Upgrade names, prices and effects | `src/shared/Upgrades.luau` |
| The allowed words, such as `"Working"` | `src/shared/Types.luau` |

**Current values are attributes, moments are messages.** A player who joins late sees every attribute, but has missed earlier messages. So draw the money total from the `Money` attribute, and use `JobDone` only for the "+$10" popup. A message and an attribute change may arrive in either order.

**The kitchen is built by hand in Studio** and saved in the place, not in this repo. Scripts find its parts by tag. The server calls `World.missing()` when it starts, prints anything on the list as a warning, and doesn't start a night until the list is empty. Streaming is off, so the whole kitchen is always there.

About the kitchen as built:
- `ServeSpot` is inside the `BackDoor` model, so it and its prompt swing with the door. Nobody can be served while it is open, so using it then answers `NobodyWaiting`.
- `FreezerDoor` can open about 80 degrees before it hits the cooker hood.
- The street light, the yard light, the red light over the power box and a faint glow in the alley have no tag. They stay on in a blackout.

## The shift

| Phase | Starts when | `PhaseEndsAt` |
| --- | --- | --- |
| `Lobby` | The server starts, or results end | 0 until a player is ready, then when the night starts |
| `Night` | The lobby countdown ends | Sunrise |
| `Results` | Sunrise, no strikes left, or every working player is caught or has left | When the lobby returns |

- **Countdown:** it starts at `lobbyCountdown` when the first player readies up, and drops to `allReadyCountdown` once everyone has. If nobody is ready any more, it stops and `PhaseEndsAt` goes back to 0.
- **Who plays:** everyone in the server when the night starts becomes `Working`, ready or not. Anyone who joins later is `Waiting` until the next night.
- **Who has a character:** during the night, only `Working` players. Front end shows everyone else a teammate's view. Dying any other way, such as resetting, counts as caught.
- **At the start of a night:** `Bowl` is empty, `Shells` is full, and `Strikes` and `ShiftPay` are 0.
- **After the night:** `Status` stays as it was through `Results`. In the lobby everyone is `Waiting`, with `Ready` off and a character.
- **Pay:** only on `Sunrise`, and only to players who weren't caught. They get `ShiftPay` plus `survivalBonus`. Back end adds the money, then sends `NightEnded`.

## Visitors

1. A visitor appears at `VisitorSpawn`, walks by `VisitorTurn`, and joins the line at the first free `VisitorPlace`. Place 1 is the serve spot.
2. On reaching place 1 they become `Waiting`, with `Order` and `PatienceEndsAt` set. Both people and anomalies order food.
3. Players look them over and choose: serve or shoot.
4. When they leave by `VisitorExit`, everyone behind moves up.

| At the door | Served | Shot | Patience runs out |
| --- | --- | --- | --- |
| **Person** | `Served`. Pays for `Serve` | `Shot`. Fine and a strike | `Angry`. No pay, no fine |
| **Anomaly** | `BreakingIn` | `Shot`. Pays for `Shoot` | `BreakingIn` |

Visitors further back in line can be shot too, with the same result, but not served.

**Never give an anomaly away in data.** Nothing on the model, its parts' names or a message may say what a visitor is before it is `Shot` or `BreakingIn`. Back end builds the tell into the body, using one from `Types.TellId`, and gives people and anomalies the same part names. `TooStill` is an anomaly without the small movements people have, so back end animates those for everyone else.

## Food

- Every player always carries a bowl. Each `IngredientPot` adds one ingredient to it.
- An order is right when the bowl holds exactly what is in the recipe. Use `Dishes.matches`.
- Serving empties the bowl. So does the `Bin`, for mistakes.

| Object | What using it does | Refused when |
| --- | --- | --- |
| `IngredientPot` | Adds its ingredient to the bowl | `AlreadyAdded` |
| `Bin` | Empties the bowl | `BowlEmpty` |
| `ServeSpot` | Serves the visitor at place 1 | `NobodyWaiting`, then `BowlEmpty`, then `WrongDish` |
| `ShellBox` | Refills shells to `ShellLimit` | `ShellsFull` |
| `PowerBox` | Sets power to full and turns the lights on | `PowerStillGood` |

Back end puts a prompt on each of these with `World.addPrompt`. Roblox shows the button for touch, gamepad and keyboard, and tells the server when it is used, so **there is no message for using an object**. Front end can restyle prompts, and must not create any.

A job that pays sends `JobDone`. A refusal sends `ActionRefused`. A player who isn't `Working` gets no answer. A cheater can skip the hold time or use a prompt from across the map, so back end checks the time, distance and status itself.

## Shooting

1. Front end sends `Shoot` with the spot in the world the player is aiming at.
2. Back end ignores it unless the player is `Working` in the `Night` phase, has a shell, and `secondsBetweenShots` has passed since their last shot. Allow a little for lag.
3. It uses one shell and draws its own line from the character's head towards the spot, up to `range`. Players don't stop shots or get hurt by them. Walls do.
4. Everyone gets `ShotFired`, for the sound, flash and hit effect.

Front end never decides what was hit. It can play the shooter's own bang and kick at once, and must then skip the ones from `ShotFired`. With no shells, play a click and send nothing.

## Mistakes

`MistakeMade` goes to everyone, so the team sees who did what and which tell they missed.

- **Shooting a person:** the shooter loses `personShotFine` from `ShiftPay`, and the team gets a strike. At `strikesAllowed` the night ends as `Fired`, and nobody is paid.
- **Serving or ignoring an anomaly:** it breaks in.

## A break-in

1. The visitor is `BreakingIn`. Everyone else in line, person or anomaly, is `Fleeing`, and nobody new comes.
2. After `breakInSeconds` the back door's `Open` turns true, and the visitor is replaced by the `Monster`, `Hunting` the nearest player.
3. It leaves when it catches one player, or is shot `hitsToBeat` times. Beating it pays nothing, so letting one in is never worth it.
4. While `Leaving` it can't catch anyone. Once it is outside, `Open` turns false and visitors come again.

## Power

Power drains all night, and now and then a surge drops it straight to 0. At 0, `LightsOn` turns false until a repair. Visitors keep coming in the dark, where they are much harder to read. **Darkness no longer brings the monster.**

## Jumpscares

Some come from what happens: a break-in, and being caught. The rest are random, and back end times them so that players can't predict or skip them.

- Each `Working` player has their own timer, between `shortestGap` and `longestGap`, starting after `quietStart`. That gives about 6 a night.
- When it runs out, back end picks a scare by `weights`, never the same one twice in a row for that player, and sends `JumpScare` to that player only.
- None while a monster is in, or within `restAfterFright` of a break-in or catch. The timer waits.
- Random scares never touch the rules. They can't hurt anyone, use up patience or change the power.
- Front end picks the `ScareSpot` and draws everything on that player's device. `Face` uses `Window`, `Hatch` or `Vent`, and `Figure` uses `Freezer` or `Alley`. If a visitor is at the door, don't use `Hatch`, so nobody shoots at a scare by mistake.
- Being caught plays the biggest one, from `PlayerCaught`.
- No fast flashing, for players with epilepsy: 3 flashes a second at most.

## Who does what

| Thing | Back end | Front end |
| --- | --- | --- |
| Kitchen lights | Sets `LightsOn` | Switches the `KitchenLight` lights, plays the flicker, owns all of `Lighting` |
| Flashlight | Tracks `FlashlightOn` and the battery, and switches it off at 0 | Draws the beam for every player |
| Visitors and monster | Creates, moves, poses and removes them | Order bubble, patience bar, sounds, chase effects |
| Bowl | Tracks `Bowl` | Shows it in hand and on screen |
| Gun | Shells, hits, results | The gun in hand, aiming, crosshair, flash, sound |
| Back door | Sets `Open`, and lets the monster through | Swings it. `HatchShutter` and `FreezerDoor` are for scares |
| Walking speed and shell limit | Sets them from Settings plus upgrades | Shows them |
| Caught | Sets `Status`, removes the character, sends `PlayerCaught` | Jumpscare, then the teammate's view |

- Front end puts players in first person during the night, so faces are seen up close.
- **No blood or gore.** Whatever is shot drops and fades out.
- For back end: set a visitor's attributes and children before adding its tag, so front end never sees it half made.

## The shop

- Open in `Lobby` and `Results`, and closed at `Night`.
- Every `BuyUpgrade` gets a `PurchaseResult`. The new `Money` and level arrive as attributes.
- If a player's save didn't load, `SaveStatus` is `Failed`. They can play, but buying answers `SaveUnavailable` and nothing is saved.

## What changed from the store version

| Stays | Changes | Goes |
| --- | --- | --- |
| Phases, readying up, caught players watching | Customers are now `Visitor`, and may be anomalies | The store, shelves, stock boxes and register |
| Money, saving, the shop | The monster comes from a break-in, not the dark. It can be shot, and leaves after one catch | The `Restock` job, `Carrying`, `CarryLimit` |
| Power, surges, the power box, flashlight | The `StockBelt` upgrade is now `ShellBelt` | Building the map in code |
| Prompts, tags, the message module | `StoreLight` is now `KitchenLight` | |
| | `NightSummary` has fines and mistakes, and can end in `Fired` | |

## Changing this

Ask the manager to send the change to the API specialist. Changing a number in `Settings.luau` or a price in `Upgrades.luau` is safe at any time. Renaming an upgrade id is not once the game is out, because the ids are in players' saved data.
