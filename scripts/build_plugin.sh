#!/bin/bash
# Builds one plugin repo for macOS (universal Intel + Apple Silicon, macOS 11+) and collects its bundles.
#   scripts/build_plugin.sh <slug> <github-repo-name> <out-dir>
# Puts VST3s and AUs in <out-dir>/<slug>/{VST3,AU}. A plugin that ships no VST3 or AU (a standalone app such as
# DeckRig) has its .app collected in <out-dir>/<slug>/App instead.
set -euo pipefail
SLUG="$1"; REPO="$2"; OUT="$3"
OWNER="${OWNER:-spenceradam98}"
SRC="$(mktemp -d)/src"
git clone --depth 1 --recurse-submodules --shallow-submodules "https://github.com/$OWNER/$REPO.git" "$SRC"
echo "commit: $(git -C "$SRC" rev-parse --short HEAD)"

# the CMake project sits at the root of most repos, one folder down in a few
DIR="$SRC"
if [ ! -f "$DIR/CMakeLists.txt" ]; then
  DIR="$(dirname "$(find "$SRC" -mindepth 2 -maxdepth 2 -name CMakeLists.txt -not -path '*/.git/*' | head -1)")"
  [ -f "$DIR/CMakeLists.txt" ] || { echo "::error::no CMakeLists.txt in $REPO"; exit 1; }
fi

GEN=(); command -v ninja >/dev/null && GEN=(-G Ninja)
cmake -S "$DIR" -B "$SRC/build" "${GEN[@]}" -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_OSX_ARCHITECTURES="x86_64;arm64" -DCMAKE_OSX_DEPLOYMENT_TARGET=11.0 \
  -DFETCHCONTENT_BASE_DIR="${FETCHCONTENT_BASE_DIR:-$SRC/fc}"
cmake --build "$SRC/build" --config Release --parallel "$(sysctl -n hw.ncpu)"

DEST="$OUT/$SLUG"; mkdir -p "$DEST"
n=0
while IFS= read -r -d '' b; do
  case "$b" in
    *.vst3) sub=VST3 ;;
    *.component) sub=AU ;;
  esac
  mkdir -p "$DEST/$sub"; ditto "$b" "$DEST/$sub/$(basename "$b")"; n=$((n + 1))
done < <(find "$SRC/build" -path '*_artefacts/*' \( -name '*.vst3' -o -name '*.component' \) -prune -print0)

if [ "$n" -eq 0 ]; then
  # no plugin formats: ship the app (skip test / snapshot / render console tools)
  while IFS= read -r -d '' b; do
    case "$(basename "$b")" in *Test*|*Snapshot*|*Render*|*Tool*) continue ;; esac
    mkdir -p "$DEST/App"; ditto "$b" "$DEST/App/$(basename "$b")"; n=$((n + 1))
  done < <(find "$SRC/build" -path '*_artefacts/*' -name '*.app' -not -path '*/Standalone/*' -prune -print0)
fi
[ "$n" -gt 0 ] || { echo "::error::$SLUG built no VST3, AU or app"; exit 1; }

# every binary must carry both architectures and run on macOS 11
fail=0
while IFS= read -r -d '' f; do
  file "$f" | grep -q 'Mach-O' || continue
  archs=$(lipo -archs "$f")
  case " $archs " in *x86_64*) ;; *) echo "::error::$f has no Intel slice"; fail=1 ;; esac
  case " $archs " in *arm64*) ;; *) echo "::error::$f has no Apple Silicon slice"; fail=1 ;; esac
  minos=$(otool -arch all -l "$f" | awk '/LC_BUILD_VERSION/{m=1} m&&$1=="minos"{print $2; m=0}' | sort -V | tail -1)
  if [ -n "$minos" ] && [ "$(printf '%s\n11.0\n' "$minos" | sort -V | tail -1)" != "11.0" ]; then
    echo "::error::$f needs macOS $minos"; fail=1
  fi
done < <(find "$DEST" -path '*/Contents/MacOS/*' -type f -print0)
[ "$fail" -eq 0 ] || exit 1

git -C "$SRC" rev-parse --short HEAD > "$DEST/COMMIT"
find "$DEST" -maxdepth 2 | sed "s|$OUT/||"
