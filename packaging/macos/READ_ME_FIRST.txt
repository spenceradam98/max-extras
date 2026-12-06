MAX Extras @VERSION@ - the add-on tier for MAX Engines
=====================================================

MAX Engines is the main suite (the MAX Tracker synth engines and FX units, its own installer).
MAX Extras adds @COUNT@ more instruments, effects, MIDI tools and DJ tools on top of it. The two installers never touch
each other's files: install, update or uninstall either one on its own. MAX Extras also works without MAX Engines.

Needs macOS 11 Big Sur or newer, Intel or Apple Silicon.

INSTALL
1. Right-click (or Control-click) "Install MAX Extras.pkg" and choose Open, then Open again.
   (The installer isn't notarised by Apple yet, so a plain double-click says it "can't be opened".)
2. Click through. "Customize" lists every plugin under its folder, so you can leave out whole folders or single plugins.
3. Restart your DAW and rescan plugins.

WHERE THINGS GO
  VST3          /Library/Audio/Plug-Ins/VST3/MAX Extras/<folder>/   (e.g. .../MAX Extras/FX/Space/Tapehead Echo.vst3)
  Audio Units   /Library/Audio/Plug-Ins/Components/                 (macOS only reads this folder, so AUs can't be sorted)
  Apps          /Applications/MAX Extras/                            (DeckRig)
Hosts that show the VST3 folder layout (Reaper, Bitwig, Live's Plug-Ins browser, Studio One) show the folders.

If macOS still blocks it: System Settings > Privacy & Security > "Open Anyway".

UNINSTALL: double-click "Uninstall MAX Extras.command" (asks for your password). It only removes MAX Extras;
MAX Engines stays installed.
