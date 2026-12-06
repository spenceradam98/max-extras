#!/bin/bash
# Removes MAX Extras only. MAX Engines (the "MAX *" plugins, com.maxaudio.engines.*) is left alone.
echo "Removing MAX Extras (your password may be asked for)..."
sudo rm -rf "/Library/Audio/Plug-Ins/VST3/MAX Extras" "/Applications/MAX Extras"
# @REMOVE@ (make_dmg.sh puts one line per Audio Unit here)
for id in $(pkgutil --pkgs | grep '^com\.maxaudio\.extras\.'); do sudo pkgutil --forget "$id" >/dev/null 2>&1; done
killall -9 AudioComponentRegistrar >/dev/null 2>&1
echo "Done."
