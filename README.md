# MAX Extras installer

One macOS installer (`MAX-Extras-<version>-macOS.dmg`) for the 60 plugins in the VSTs project: the **add-on tier**
that sits on top of [MAX Engines](https://github.com/spenceradam98/max-engines), the main suite.

MAX Extras installs alongside MAX Engines and never overwrites or removes its files:

| | MAX Engines (main suite) | MAX Extras (add-on) |
|---|---|---|
| Package ids | `com.maxaudio.engines.*` | `com.maxaudio.extras.*` |
| VST3 | `/Library/Audio/Plug-Ins/VST3/MAX *.vst3` | `/Library/Audio/Plug-Ins/VST3/MAX Extras/<folder>/*.vst3` |
| Audio Units | `/Library/Audio/Plug-Ins/Components/MAX *.component` | `/Library/Audio/Plug-Ins/Components/<name>.component` |
| Uninstaller removes | `MAX *` bundles | the `MAX Extras` folders and its own AUs, listed by name |

`make_dmg.sh` refuses any bundle whose name starts with `MAX `, so the MAX Engines uninstaller can never catch one.

## What's in the .dmg

- **Install MAX Extras.pkg**: macOS 11+, universal (Intel + Apple Silicon), ad-hoc signed like MAX Engines (not
  notarised). Its Customize screen lists every plugin under its folder, so whole folders or single plugins can be left
  out. VST3s land in folders on disk too:
  Instruments/Synths, Instruments/Bass, Instruments/Keys, Instruments/Drums and Samplers, MIDI, FX/Space, FX/Guitar,
  FX/Vocal, FX/Colour, FX/Modulation, FX/Rhythm, Mixing and Metering, DJ and Hardware, Utilities.
  Audio Units can't be put in folders (macOS only scans `Components` flat). DeckRig is a standalone app and goes in
  `/Applications/MAX Extras`.
- **READ ME FIRST.txt**: install steps and the list of plugins in this build.
- **Uninstall MAX Extras.command**.

## How it's built

[`.github/workflows/build-dmg.yml`](.github/workflows/build-dmg.yml):

1. Reads [`plugins.tsv`](plugins.tsv) (slug, GitHub repo, folder, one-line description).
2. Builds each plugin from the latest commit of its own repo in a parallel job
   ([`scripts/build_plugin.sh`](scripts/build_plugin.sh)): universal, macOS 11 minimum, checked with `lipo` / `otool`.
3. Packs whatever built into the .dmg ([`packaging/macos/make_dmg.sh`](packaging/macos/make_dmg.sh)). A plugin
   that fails to build is left out and listed as `FAILED` in the run summary and in `build-report.txt`.

**Get the .dmg**: Actions tab, *Build MAX Extras .dmg*, *Run workflow* (or enter a few slugs to build only those).
When it finishes, download **MAX-Extras-macOS-dmg** from the run's Artifacts. Pushing a tag such as `v1.0.0` also
attaches the .dmg to a GitHub Release.

To add a plugin, add a line to `plugins.tsv` (keep it grouped by folder). To bump the version, edit `VERSION`.
