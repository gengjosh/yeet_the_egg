# Project rules

These apply to every session and every agent.

## Never interrupt the user's main monitor
The user plays League of Legends on the main monitor while work goes on.

- Open Studio and Blender only with `tools/open_studio.ps1` (`-File <full path>`, `-App Blender`). Never start them another way. It opens them on the second monitor without keeping focus, or minimized if there is only one monitor, and its watcher does the same for playtest windows and popups.
- Use up to 2 Studio windows: one main window for building, and one (`-Extra -File <copy>`) for testing on a separate copy of the place. Open the second only when a test needs it. Keep both on the second monitor and reuse them; switch places through the Studio connection (`close_place`, `open_place`). Don't close and relaunch them unless you have to.
- Only the lead applies changes to the main window. Never open the same place file in both. Agents don't open Studio unless the lead gives them the test window.
- If memory runs low (`-Status` shows it), or League is running and the computer is struggling, go down to 1 window.
- When the user says "I'm done playing", up to 4 windows may be used for testing (`-Max 4`), until they say they are playing again.
- Prefer Blender's background mode (`blender -b`), which has no window.
- Run `tools/open_studio.ps1 -Status` before any test. While it says League is running (the client counts), use no mouse or keyboard control (`computer-use`, `user_mouse_input`, `user_keyboard_input`), and nothing else that needs Studio in focus. Test with scripts, command line tools or the Studio connection.
- Write tests that need real clicks in `docs/CLICK_TESTS.md`, and run them when the user has finished playing.
- Move only Studio and Blender windows. Never touch, script or send input to League, the Riot Client or its anti-cheat.
- If `-Status` shows that focus was taken, say so in your report.

## Everything else
Read `docs/AGENTS.md` (contracts, style, who owns which file) and `docs/DECISIONS.md` first.
