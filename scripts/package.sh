#!/usr/bin/env bash
# Builds the diagnostic targets for Apple TV (arm64, unsigned) and packages six IPAs:
#   A-base               app only, no signature, no entitlements
#   B-framework          + embedded dynamic framework
#   C-topshelf           + Top Shelf app extension (needs a 2nd App ID)
#   D-appgroup           app only, ad-hoc signed WITH an App Group entitlement
#   E-full-appgroup      framework + Top Shelf, app AND extension ad-hoc signed WITH App Group entitlements
#   F-full-plain         framework + Top Shelf, no signature, no entitlements (the "fix" candidate)
#   G-example-bundleid   same as F but with com.example.* bundle IDs (the unchanged default in Orbrisa's
#                        Configs/Orbrisa.xcconfig when Local.xcconfig is missing)
# Then validates each IPA (structure, arm64 slices, MinimumOSVersion, frameworks, plug-ins, entitlements).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
OUT="$ROOT/out"
BUILD="$ROOT/build"
rm -rf "$OUT" "$BUILD"
mkdir -p "$OUT"

build_target() {
  xcodebuild -project SideloadDiag.xcodeproj -target "$1" -configuration Release -sdk appletvos \
    SYMROOT="$BUILD/$1" CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" build \
    | tee -a "$ROOT/build.log" | grep -E "error:|BUILD (SUCCEEDED|FAILED)" || true
  test -d "$BUILD/$1/Release-appletvos/SideloadDiag.app"
}

for target in DiagBase DiagFramework DiagTopShelf DiagFull; do
  echo "== Building $target"
  build_target "$target"
done

package() { # name source_app [sign_mode] [bundle_id_prefix]
  local name=$1 app=$2 mode=${3:-none} newid=${4:-}
  local stage="$BUILD/stage-$name"
  rm -rf "$stage" && mkdir -p "$stage/Payload"
  cp -R "$app" "$stage/Payload/"
  local bundle="$stage/Payload/SideloadDiag.app"
  if [ -n "$newid" ]; then
    /usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier $newid" "$bundle/Info.plist"
    for ext in "$bundle"/PlugIns/*.appex; do
      [ -e "$ext" ] && /usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier $newid.topshelf" "$ext/Info.plist"
    done
  fi
  if [ "$mode" = "appgroup" ]; then
    # Inside-out ad-hoc signing so the IPA carries entitlements, like a Beta build exported with them.
    for fw in "$bundle"/Frameworks/*.framework; do [ -e "$fw" ] && codesign --force --sign - "$fw"; done
    for ext in "$bundle"/PlugIns/*.appex; do
      [ -e "$ext" ] && codesign --force --sign - --entitlements Entitlements/AppGroup.entitlements "$ext"
    done
    codesign --force --sign - --entitlements Entitlements/AppGroup.entitlements "$bundle"
  fi
  (cd "$stage" && zip -qry "$OUT/SideloadDiag-$name.ipa" Payload)
}

package A-base          "$BUILD/DiagBase/Release-appletvos/SideloadDiag.app"
package B-framework     "$BUILD/DiagFramework/Release-appletvos/SideloadDiag.app"
package C-topshelf      "$BUILD/DiagTopShelf/Release-appletvos/SideloadDiag.app"
package D-appgroup      "$BUILD/DiagBase/Release-appletvos/SideloadDiag.app" appgroup
package E-full-appgroup "$BUILD/DiagFull/Release-appletvos/SideloadDiag.app" appgroup
package F-full-plain    "$BUILD/DiagFull/Release-appletvos/SideloadDiag.app"
package G-example-bundleid "$BUILD/DiagFull/Release-appletvos/SideloadDiag.app" none com.example.sldiag

# ---- Validation ----
REPORT="$OUT/validation.txt"
: > "$REPORT"
for ipa in "$OUT"/*.ipa; do
  name=$(basename "$ipa" .ipa)
  tmp="$BUILD/check-$name"; rm -rf "$tmp"; mkdir -p "$tmp"
  unzip -q "$ipa" -d "$tmp"
  app="$tmp/Payload/SideloadDiag.app"
  {
    echo "=== $name ($(du -h "$ipa" | cut -f1))"
    test -d "$app" && echo "structure: Payload/SideloadDiag.app OK" || echo "structure: MISSING app bundle"
    echo "bundle id: $(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$app/Info.plist")"
    echo "MinimumOSVersion: $(/usr/libexec/PlistBuddy -c 'Print MinimumOSVersion' "$app/Info.plist")"
    echo "platform: $(/usr/libexec/PlistBuddy -c 'Print CFBundleSupportedPlatforms:0' "$app/Info.plist" 2>/dev/null)"
    echo "app binary: $(lipo -archs "$app/SideloadDiag")"
    for fw in "$app"/Frameworks/*.framework; do
      [ -e "$fw" ] || continue
      fname=$(basename "$fw" .framework)
      echo "framework: $fname [$(lipo -archs "$fw/$fname")]"
    done
    for ext in "$app"/PlugIns/*.appex; do
      [ -e "$ext" ] || continue
      ename=$(basename "$ext" .appex)
      echo "extension: $ename id=$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$ext/Info.plist") [$(lipo -archs "$ext/$ename")]"
      ent=$(codesign -d --entitlements - --xml "$ext" 2>/dev/null | tr -d '\n\t' || true)
      echo "  extension entitlements: ${ent:-none (unsigned)}"
    done
    ent=$(codesign -d --entitlements - --xml "$app" 2>/dev/null | tr -d '\n\t' || true)
    echo "app entitlements: ${ent:-none (unsigned)}"
    echo
  } >> "$REPORT"
done
cat "$REPORT"
