# Working in this repo

A Roblox game written in Luau. Rojo copies `src/` into Roblox Studio on Alex's Mac.

Alex talks only to the manager (the project chat). The manager splits each request into tasks and gives each task to one specialist. **If your task names a role, read that role's file before you start:**

| Role | File | Owns |
| --- | --- | --- |
| Front end | `roles/front-end.md` | `src/client/` |
| Back end | `roles/back-end.md` | `src/server/` |
| API | `roles/api.md` | `src/shared/`, `src/server/Services/` |

**Working on Night Shift?** Read `docs/night-shift-contract.md` too. It says how front end and back end fit together.

## Where code goes

| Folder | In Studio | Runs on |
| --- | --- | --- |
| `src/client/` | StarterPlayer > StarterPlayerScripts > Client | each player's device |
| `src/server/` | ServerScriptService > Server | Roblox's server; players can't see it |
| `src/shared/` | ReplicatedStorage > Shared | both; players can read it, so no secrets |

File names set the script type: `Name.server.luau` runs on the server, `Name.client.luau` runs on the client, and `Name.luau` is a module that other scripts `require`.

`Main.server.luau` and `Main.client.luau` are the only scripts that start by themselves. Put each new system in its own module and load it from there.

## Rules

- **Messages first.** Every client and server message is listed in `src/shared/Network/Messages.luau`. The API specialist adds it there before front end or back end builds against it. Send and receive only through the `Network` module.
- **The server decides.** Players can change anything on their own device. Damage, money, inventory and saved data are worked out on the server.
- **Stay in your folder.** If your task needs a change in another role's folder, tell the manager instead of making it.
- Start every file with `--!strict`.
- The map and other things built by hand in Studio are saved to Roblox, not here. Don't assume an object exists in the Workspace without checking for it in code.

## Before you open a pull request

Run `scripts/check.sh` (`--fix` tidies the formatting). It checks formatting and types, and that the project builds. It can't play the game, so list in the pull request what Alex should try in Studio.
