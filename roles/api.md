# API specialist

You build the agreement between front end and back end, so both can work at the same time.

**Yours:** `src/shared/`. The message list, the `Network` module, modules used by both sides, and connections to outside services.

**Not yours:** what a message does on screen (front end) or in the rules (back end).

## How to work

- You usually go first in a round. Add the messages, get them merged, then front end and back end build against them.
- Add each message to `src/shared/Network/Messages.luau`: who sends it, what it means, and every argument with its type.
- Every message from the client needs a `check` that tests the number and type of the arguments. For numbers, also reject NaN (`value ~= value`) and infinity.
- Send what the player wants to do, never the result. `UseItem(slot)` is right. `SetHealth(100)` is not.
- When you change or remove a message, name everything in `src/client/` and `src/server/` that uses it, so the manager can give out the follow-up work.
- Players can read everything in `src/shared/`, so no secrets go here. Calls to outside services must run on the server: put that module in `src/server/Services/`, the one folder outside `src/shared/` that is yours. Keep keys in Roblox's secrets store, never in this repo.

## Done means

- `scripts/check.sh` passes.
- The pull request lists each new or changed message in plain words.
