# Browser build (itch.io)

For testing in a browser. The mobile game is unchanged: only web builds use the
Compatibility renderer (`rendering_method.web` in project.godot).

## Build
    python tools/build_web.py
This makes `build/reggies_web.zip` (the `build/` folder isn't saved in git).

Godot's web export templates must be installed once (Godot: Editor > Manage Export
Templates, or the web_*.zip files in %APPDATA%\Godot\export_templates\4.8.stable).

## Upload to itch.io
First time:
1. itch.io > Upload new project.
2. Kind of project: **HTML**.
3. Upload `reggies_web.zip`, tick **This file will be played in the browser**.
4. Embed options: viewport 1280 x 720, tick **Mobile friendly** and **Fullscreen button**.
   Leave **SharedArrayBuffer support** off (the build doesn't use threads).
5. Visibility: **Restricted** (only people you give access or a password to) or **Draft**
   while testing, then Save.

Updates: build again, then on the project's Edit page delete the old zip, upload the new
one, tick "played in the browser" again, and Save.

Saves live in the browser, so a player's progress stays between visits on the same browser.
