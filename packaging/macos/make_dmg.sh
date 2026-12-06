#!/bin/bash
# Packs the built plugins into dist/MAX-Extras-<version>-macOS.dmg: one installer (.pkg) whose Customize screen
# lists every plugin under its folder (Instruments / Synths, FX / Space, MIDI ...), plus a read-me and an uninstaller.
#   packaging/macos/make_dmg.sh <built-plugins-dir> [version]      (run from the repository root)
# <built-plugins-dir> holds one folder per plugin as scripts/build_plugin.sh leaves it: <slug>/{VST3,AU,App}.
#
# Installs next to MAX Engines without touching it:
#   VST3  -> /Library/Audio/Plug-Ins/VST3/MAX Extras/<folder>/<name>.vst3   (hosts scan VST3 sub-folders)
#   AU    -> /Library/Audio/Plug-Ins/Components/<name>.component            (macOS only scans this folder flat)
#   apps  -> /Applications/MAX Extras/<name>.app                             (plugins that are apps, e.g. DeckRig)
# Package ids are com.maxaudio.extras.*, MAX Engines uses com.maxaudio.engines.*, and no bundle here starts
# with "MAX ", the pattern the MAX Engines uninstaller removes.
set -euo pipefail
BUILT="$(cd "$1" && pwd)"
VERSION="${2:-}"
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"
[[ "$VERSION" =~ ^[0-9] ]] || VERSION="$(tr -d '[:space:]' < VERSION)"
WORK="$(mktemp -d)"
mkdir -p "$WORK/pkgs" "$WORK/res" "$WORK/scripts" "$WORK/dmg" dist
xml() { sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g' -e 's/"/\&quot;/g' <<<"$1"; }

cat > "$WORK/scripts/postinstall" <<'POST'
#!/bin/bash
# make Logic / GarageBand pick up the new Audio Units
killall -9 AudioComponentRegistrar >/dev/null 2>&1 || true
exit 0
POST
chmod +x "$WORK/scripts/postinstall"

included=(); missing=()
outline=""; body=""; open_folder=""
nv=0; na=0; napp=0
REMOVE="$WORK/remove.txt"; : > "$REMOVE"
while IFS=$'\t' read -r slug repo folder desc; do
  [[ -z "$slug" || "$slug" == \#* ]] && continue
  src="$BUILT/$slug"
  if ! compgen -G "$src/*/*" >/dev/null; then missing+=("$slug"); continue; fi
  r="$WORK/roots/$slug"; names=()
  shopt -s nullglob
  for b in "$src"/VST3/*.vst3; do
    d="$r/Library/Audio/Plug-Ins/VST3/MAX Extras/$folder"; mkdir -p "$d"; ditto "$b" "$d/$(basename "$b")"
    names+=("$(basename "$b" .vst3)"); nv=$((nv + 1))
  done
  for b in "$src"/AU/*.component; do
    d="$r/Library/Audio/Plug-Ins/Components"; mkdir -p "$d"; ditto "$b" "$d/$(basename "$b")"
    echo "/Library/Audio/Plug-Ins/Components/$(basename "$b")" >> "$REMOVE"; na=$((na + 1))
  done
  for b in "$src"/App/*.app; do
    d="$r/Applications/MAX Extras"; mkdir -p "$d"; ditto "$b" "$d/$(basename "$b")"
    names+=("$(basename "$b" .app)"); napp=$((napp + 1))
  done
  shopt -u nullglob
  while IFS= read -r -d '' b; do
    case "$(basename "$b")" in "MAX "*) echo "::error::$b starts with 'MAX ' and would clash with MAX Engines"; exit 1 ;; esac
    codesign --force --deep --timestamp=none -s - "$b"   # ad-hoc: Apple Silicon refuses unsigned code
  done < <(find "$r" \( -name '*.vst3' -o -name '*.component' -o -name '*.app' \) -prune -print0)

  # keep bundles where we put them (by default Installer "relocates" a bundle to any copy it finds elsewhere)
  pkgbuild --analyze --root "$r" "$WORK/$slug.plist" >/dev/null
  i=0; while /usr/libexec/PlistBuddy -c "Set :$i:BundleIsRelocatable false" "$WORK/$slug.plist" 2>/dev/null; do i=$((i + 1)); done
  pkgbuild --root "$r" --component-plist "$WORK/$slug.plist" --identifier "com.maxaudio.extras.$slug" \
    --version "$VERSION" --install-location / --scripts "$WORK/scripts" "$WORK/pkgs/$slug.pkg" >/dev/null

  title="${names[0]:-$slug}"
  # plugins.tsv is sorted by folder: open a parent choice (a folder) each time the folder changes
  if [ "$folder" != "$open_folder" ]; then
    [ -z "$open_folder" ] || outline+="    </line>"$'\n'
    id="folder-$(tr 'A-Z /' 'a-z--' <<<"$folder")"
    outline+="    <line choice=\"$id\">"$'\n'
    body+="  <choice id=\"$id\" title=\"$(xml "${folder//\// / }")\" description=\"Everything in the $(xml "$folder") folder.\"/>"$'\n'
    open_folder="$folder"
  fi
  outline+="      <line choice=\"$slug\"/>"$'\n'
  body+="  <choice id=\"$slug\" title=\"$(xml "$title")\" description=\"$(xml "${desc:-$folder}")\"><pkg-ref id=\"com.maxaudio.extras.$slug\"/></choice>"$'\n'
  body+="  <pkg-ref id=\"com.maxaudio.extras.$slug\">$slug.pkg</pkg-ref>"$'\n'
  included+=("$slug|$title|$folder|${desc:-}|$(cat "$src/COMMIT" 2>/dev/null || echo '?')")
done < plugins.tsv
echo "plugins: ${#included[@]}  VST3: $nv  AU: $na  apps: $napp  missing: ${#missing[@]}"
[ "${#included[@]}" -gt 0 ] || { echo "no plugins built"; exit 1; }

outline+="    </line>"$'\n'

sed "s/@VERSION@/$VERSION/g; s/@COUNT@/${#included[@]}/g" packaging/macos/welcome.html > "$WORK/res/welcome.html"
cat > "$WORK/distribution.xml" <<DIST
<?xml version="1.0" encoding="utf-8"?>
<installer-gui-script minSpecVersion="2">
  <title>MAX Extras $VERSION (add-on for MAX Engines)</title>
  <welcome file="welcome.html" mime-type="text/html"/>
  <os-version min="11.0"/>
  <options customize="allow" require-scripts="false" hostArchitectures="x86_64,arm64"/>
  <domains enable_localSystem="true"/>
  <choices-outline>
$outline  </choices-outline>
$body</installer-gui-script>
DIST
productbuild --distribution "$WORK/distribution.xml" --resources "$WORK/res" --package-path "$WORK/pkgs" \
  "$WORK/dmg/Install MAX Extras.pkg"

# read-me with the plugin list, and an uninstaller that only removes what this installer put down
{
  sed "s/@VERSION@/$VERSION/g; s/@COUNT@/${#included[@]}/g" packaging/macos/READ_ME_FIRST.txt
  echo; echo "WHAT'S IN THIS VERSION (${#included[@]} plugins)"
  last=""
  for e in "${included[@]}"; do
    IFS='|' read -r slug title folder desc commit <<<"$e"
    [ "$folder" = "$last" ] || { echo; echo "$folder"; last="$folder"; }
    echo "  $title - $desc"
  done
} > "$WORK/dmg/READ ME FIRST.txt"
{
  sed -n '1,/^# @REMOVE@/p' packaging/macos/uninstall.command | sed '$d'
  while IFS= read -r p; do printf 'sudo rm -rf %q\n' "$p"; done < "$REMOVE"
  sed -n '/^# @REMOVE@/,$p' packaging/macos/uninstall.command | sed '1d'
} > "$WORK/dmg/Uninstall MAX Extras.command"
chmod +x "$WORK/dmg/Uninstall MAX Extras.command"

# build report (also used for the job summary)
{
  echo "MAX Extras $VERSION: ${#included[@]} plugins (VST3 $nv, AU $na, apps $napp)"
  for e in "${included[@]}"; do IFS='|' read -r slug title folder desc commit <<<"$e"; echo "  ok      $slug ($folder) @ $commit"; done
  for m in "${missing[@]+"${missing[@]}"}"; do echo "  FAILED  $m"; done
} | tee dist/build-report.txt

OUT="dist/MAX-Extras-$VERSION-macOS.dmg"
rm -f "$OUT"
hdiutil create -volname "MAX Extras $VERSION" -srcfolder "$WORK/dmg" -fs HFS+ -format UDZO -ov "$OUT"
echo "Made $OUT"
