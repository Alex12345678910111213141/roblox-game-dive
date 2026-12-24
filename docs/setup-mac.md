# Set up your Mac

This connects the code in this repo to Roblox Studio, the app where Roblox games are made. You don't need to know how to code.

- **GitHub Desktop** copies the code from GitHub to your Mac.
- **Rojo** copies the code from your Mac into Studio, and keeps it up to date while it runs.

You do Part 1 once. Part 2 is what you do each time you want to try the game.

## Part 1: One-time setup

### 1. Install Roblox Studio

1. Go to [create.roblox.com](https://create.roblox.com), sign in with your Roblox account, and download Studio.
2. Open the downloaded **RobloxStudio.dmg** and follow the steps.
3. Open Studio and sign in once. Then quit it.

### 2. Copy the code to your Mac

1. Install [GitHub Desktop](https://desktop.github.com) and sign in with your GitHub account.
2. In the menu bar, choose **File > Clone Repository**.
3. On the **GitHub.com** tab, pick **roblox-game-dive**, then click **Clone**.

### 3. Install Rojo

Terminal is a Mac app where you type commands. Paste each command below and press Return.

1. In GitHub Desktop, choose **Repository > Open in Terminal**. This opens Terminal in the right folder.
2. Install Rokit, the tool that installs Rojo:

   ```sh
   curl -sSf https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.sh | bash
   ```

3. Close Terminal, then open it again with **Repository > Open in Terminal**. Terminal only notices Rokit after a restart.
4. Install Rojo. When it asks whether you trust `rojo-rbx/rojo`, answer yes:

   ```sh
   rokit install
   ```

5. Add the Rojo button to Studio. If your Mac asks to allow access to a folder, allow it:

   ```sh
   rojo plugin install
   ```

To check it worked, run `rojo --version`. You should see `Rojo 7.8.1`.

### 4. Make the place

A "place" is the file Studio opens. It holds your map, and Rojo adds the code to it.

1. Open Studio and create a new **Baseplate**, which is an empty floor.
2. Choose **File > Save to Roblox**, give it a name, and save. It stays private until you choose to publish it to other people.

## Part 2: Each time you want to try the game

1. **Get the newest code.** In GitHub Desktop, click **Fetch origin**. If the button changes to **Pull origin**, click it again.
2. **Start Rojo.** Choose **Repository > Open in Terminal**, then run:

   ```sh
   rojo serve
   ```

   Leave this window open. Rojo stops when you close it.
3. **Connect Studio.** Open your place in Studio. On the **Plugins** tab click **Rojo**, then **Connect**. If Studio asks whether Rojo may connect or change scripts, allow it. If Rojo shows a list of changes, accept them.
4. **Play.** Open the Output window with **Window > Output**, then start a playtest with the Play button at the top.

The first time, Output should include these lines, with your own username:

```
[Server] Started
[Client] Started
[Client] Hello YourName, the server can hear you!
```

The third line means everything works. Stop the playtest when you're done, and press **Control + C** in Terminal to stop Rojo.

## Good to know

- **Don't edit the synced scripts in Studio.** Rojo replaces them with the version from this repo. Ask the manager for the change instead.
- **The map is saved in Studio, not in this repo.** Save it with **File > Save to Roblox**.

## If something goes wrong

| What you see | What to do |
| --- | --- |
| `command not found: rokit` or `rojo` | Close Terminal completely and open it again. If it's still there, repeat step 3 of Part 1. |
| `rokit install` or `rojo serve` can't find a file | Terminal is in the wrong folder. Open it from GitHub Desktop with **Repository > Open in Terminal**. |
| No Rojo button in Studio | Run `rojo plugin install` again, then quit and reopen Studio. |
| Rojo in Studio can't connect | Check that `rojo serve` is still running in Terminal. |
| Rojo says the versions don't match | Run `rokit install`, then `rojo plugin install`, then reopen Studio. |
| No lines in Output | Check that Rojo says it's connected, then stop and start the playtest. |

Still stuck? Send the manager a screenshot in the project chat.
