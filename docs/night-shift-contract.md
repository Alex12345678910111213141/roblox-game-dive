# Night Shift: how front end and back end fit together

Round 1 is one store and one night for 1 to 4 players. This page covers what the code can't say by itself. The names, types and numbers are in the files.

## Where things are

| You need | File |
| --- | --- |
| Requests, and things that just happened | `src/shared/Network/Messages.luau` |
| Current values: phase, power, money, shelf stock | `src/shared/Attributes.luau` |
| Finding shelves, the register, the monster | `src/shared/World.luau` |
| Night length, pay, monster speed | `src/shared/Settings.luau` |
| Upgrade names, prices and effects | `src/shared/Upgrades.luau` |
| The allowed words, such as `"Working"` | `src/shared/Types.luau` |

**Current values are attributes, moments are messages.** A player who joins late sees every attribute, but has missed earlier messages. So draw the money total from the `Money` attribute, and use `JobDone` only for the "+$10" popup. A message and an attribute change may arrive in either order.

## The shift

| Phase | Starts when | `PhaseEndsAt` |
| --- | --- | --- |
| `Lobby` | The server starts, or results end | 0 until a player is ready, then when the night starts |
| `Night` | The lobby countdown ends | Sunrise |
| `Results` | Sunrise, or every working player is caught or has left | When the lobby returns |

- **Countdown:** it starts at `lobbyCountdown` when the first player readies up, and drops to `allReadyCountdown` once everyone has. If nobody is ready any more, it stops and `PhaseEndsAt` goes back to 0.
- **Who plays:** everyone in the server when the night starts becomes `Working`, ready or not. Anyone who joins later is `Waiting` until the next night.
- **Who has a character:** during the night, only `Working` players. Front end shows everyone else a teammate's view. Dying any other way, such as resetting, counts as caught.
- **After the night:** `Status` stays as it was through `Results`. In the lobby everyone is `Waiting`, with `Ready` off and a character.
- **Pay:** survivors get their `ShiftPay` plus `survivalBonus`. Caught players get nothing. Back end adds the money, then sends `NightEnded`.

## Using things in the store

Back end puts a prompt on each usable object with `World.addPrompt`. Roblox shows the button for touch, gamepad and keyboard, and tells the server when it is used, so **there is no message for using an object**. Front end can restyle prompts, and must not create any.

| Object | What using it does | Refused when |
| --- | --- | --- |
| `StockBox` | Fills the player's hands to `CarryLimit` | `HandsFull` |
| `Shelf` | Moves as many items as fit from hands to shelf. Pays per item | `HandsEmpty`, `ShelfFull` |
| `Register` | Serves the customer at the front of the line | `NoCustomer` |
| `PowerBox` | Sets power to full and turns the lights on | `PowerStillGood` |

A success that pays sends `JobDone`. A refusal sends `ActionRefused`. A player who isn't `Working` gets no answer.

A cheater can skip the hold time or use a prompt from across the map, so back end checks the time, distance and status itself.

## Power and the monster

1. Power drains all night. Now and then a surge drops it straight to 0.
2. At 0, `LightsOn` turns false. After `appearDelay`, the monster appears.
3. A repair turns `LightsOn` true. The monster switches to `Leaving`, can't catch anyone, and is soon removed.

## Who does what

| Thing | Back end | Front end |
| --- | --- | --- |
| Store lights | Sets `LightsOn`, tags each light part `StoreLight` | Switches the lights and plays the flicker |
| Flashlight | Tracks `FlashlightOn` and the battery, and switches it off at 0 | Draws the beam for every player |
| Customers and monster | Creates, moves and removes the models | Sounds, patience bar, chase effects |
| Walking speed and carry limit | Sets them from Settings plus upgrades | Shows them |
| Caught | Sets `Status`, removes the character, sends `PlayerCaught` | Jump scare, then the teammate's view |

For back end: set an object's attributes and children before adding its tag, so front end never sees it half made.

## The shop

- Open in `Lobby` and `Results`, and closed at `Night`.
- Every `BuyUpgrade` gets a `PurchaseResult`. The new `Money` and level arrive as attributes.
- If a player's save didn't load, `SaveStatus` is `Failed`. They can play, but buying answers `SaveUnavailable` and nothing is saved.

## Changing this

Ask the manager to send the change to the API specialist. Changing a number in `Settings.luau` or a price in `Upgrades.luau` is safe at any time. Renaming an upgrade id is not, because the ids are in players' saved data.
