# Getting set up to work on Reggie's Retail and Repair

This gets you everything you need to work on the game together:
- **VS Code** to see and edit the game's files,
- **Live Share** to edit together live (you see each other's cursors, like Google Docs),
- **Godot** to run the game and edit scenes,
- **GitHub Desktop** to get the project and save your changes to the shared copy,
- **Claude** inside VS Code, to help you build things just by asking.

It takes about 20-30 minutes. Do the steps in order.

---

## 1. Install the programs

Download and install these (all free, all Windows):

1. **VS Code**: https://code.visualstudio.com (you're probably doing this already).
2. **Godot 4.8**: https://godotengine.org/download
   - Get the **standard** version, *not* the ".NET" one.
   - It's a zip. Unzip it somewhere easy, like `C:\Godot`. There's nothing to install, you just run the `.exe` inside.
   - It has to be **4.8** so the project opens the same for both of you.
3. **GitHub Desktop**: https://desktop.github.com
4. A **GitHub account** if you don't have one: https://github.com (free).

## 2. Get access to the project

1. Send your GitHub username to the project owner.
2. They add you to the **Mech-Game** repo (GitHub > the repo > Settings > Collaborators > Add people).
3. You'll get an email invite from GitHub. Click **Accept**.

## 3. Download the project

1. Open **GitHub Desktop** and sign in with your GitHub account.
2. **File > Clone repository**, pick **Mech-Game**, choose where to put it (for example `Documents\Mech-Game`), click **Clone**.

You now have your own copy of the whole game.

## 4. Open it in Godot once

1. Run Godot (the `.exe` you unzipped).
2. Click **Import**, go to the project folder, pick **project.godot**, then **Import & Edit**.
3. The first time, Godot takes a few minutes to load all the art. Let it finish.
4. Press **F5** (or the ▶ play button at the top right) to play. That's the game.

## 5. Set up VS Code

1. Open **VS Code**.
2. **File > Open Folder**, and pick the project folder.
3. If it asks **"Do you trust the authors?"**, click **Yes**.
4. A popup in the bottom right says the project **recommends some extensions**. Click **Install** (or **Show Recommendations** and install each one). These are:
   - **Live Share** (live editing together)
   - **godot-tools** (Godot support: colors for the code, run the game from VS Code)
   - **Claude Code** (Claude inside VS Code)

   If the popup doesn't show: click the **Extensions** icon on the left (four little squares), search each name above, and click **Install**.
5. Tell godot-tools where Godot is:
   - **File > Preferences > Settings**, search **godot4 editor path**.
   - Under **Godot Tools > Editor Path: Godot4**, paste the full path to your Godot `.exe`
     (for example `C:\Godot\Godot_v4.8-stable_win64.exe`).

## 6. Set up Claude

1. You need a **Claude** account with a plan that includes **Claude Code** (Pro or higher): https://claude.ai
2. In VS Code, click the **Claude** icon (on the left or top right of the editor) and **sign in** when it asks.
3. That's it. When you open this project, Claude automatically reads the file **CLAUDE.md**, which explains the game, how the code is organized, and the rules we follow (like never rewording the story). So you don't need to explain any of that.

**How to ask Claude for things:** just talk normally.
- "Help me add a new customer that wants their brakes done."
- "The guard in the junkyard walks through the wall, can you fix it?"
- "Make the oil change mini-game a little easier."
- "What does Scene 13 do?"

Claude will look at the code, make the change, test it, and tell you what it did. If it asks you a question, just answer it.

---

## Working together

### Live, at the same time (Live Share)
One person **hosts** (shares their project); the other **joins**.

**To host:**
1. Open the project in VS Code.
2. Click **Live Share** in the bottom bar (or the Live Share icon on the left), then **Share**. Sign in with GitHub the first time.
3. A link is copied. Send it to the other person (Discord, text, whatever).

**To join:**
1. Click the link (or in VS Code: Live Share > **Join**, and paste it).
2. You're now in the host's project. You see their files and cursor, and you can both type at the same time.

Good to know:
- While you're joined, you're editing the **host's** copy. When the host stops sharing, the changes stay on the host's computer, so the **host** saves them to GitHub (see below).
- To play the game while joined, the host presses F5 in Godot and shares their screen on Discord. Or you both play the latest itch.io build.
- Scenes you drag things around in (the visual editor) only work in Godot itself, not in Live Share. Most of this game is built in code, so that's rarely a problem.

### On your own (GitHub Desktop)
When you work alone, save your work to the shared copy so the other person gets it:

1. **Before you start:** in GitHub Desktop, click **Fetch origin**, then **Pull origin** if it appears. This gets the other person's latest changes.
2. Work on the game.
3. **When you're done:** in GitHub Desktop, write a short summary bottom left (like "Made the junkyard guard slower"), click **Commit to main**, then **Push origin**.

Tips so you don't step on each other:
- Pull before you start and push when you finish, every time.
- Don't both edit the same scene file at the same time when working separately. Split the work ("you do the night missions today, I'll do the shop").
- If GitHub Desktop says there's a **conflict**, don't panic. Ask Claude: "GitHub Desktop says there's a merge conflict, can you help me fix it?"

---

## Quick reference

| I want to... | Do this |
|---|---|
| Play the game | Godot, press F5 |
| Get the other person's changes | GitHub Desktop: Fetch, then Pull |
| Save my changes for the other person | GitHub Desktop: Commit, then Push |
| Edit together live | VS Code: Live Share > Share, send the link |
| Get help building something | Ask Claude in VS Code, in normal words |
| Make a new browser build for itch.io | Ask Claude: "make a new web build" (see docs/WEB_BUILD.md) |
