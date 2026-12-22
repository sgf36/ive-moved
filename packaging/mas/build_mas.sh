#!/usr/bin/env bash
# Build, sign and wrap the Mac App Store edition of I've Moved.
# Runs on macOS only. Modelled on EasyPost's
# packaging/mas/build_mas.sh: Flutter produces the .app, this script
# embeds the profile, signs inside-out (no --deep), then productbuild.
#
# Required environment:
#   SIGN_APP_IDENTITY        e.g. "Apple Distribution: Spencer Fields (7WA4F8P743)"
#   SIGN_INSTALLER_IDENTITY  e.g. "3rd Party Mac Developer Installer: Spencer Fields (7WA4F8P743)"
#   PROVISION_PROFILE        path to the Mac App Store .provisionprofile
# Optional:
#   SKIP_VALIDATE=1          skip the validate hint
#   BUILD_NUMBER             CFBundleVersion (CI uses github.run_number)
#   FLUTTER                  path to the flutter binary
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(cd "$here/../.." && pwd)"
cd "$root"

app_name="IveMoved.app"
dist="$root/dist_mas"
app_path="$dist/$app_name"
entitlements="$root/macos/Runner/Mas.entitlements"
plist_additions="$here/Info.plist.additions"
pkg_out="$dist/IveMoved.pkg"
flutter_bin="${FLUTTER:-flutter}"

: "${SIGN_APP_IDENTITY:?set SIGN_APP_IDENTITY (Apple Distribution identity)}"
: "${SIGN_INSTALLER_IDENTITY:?set SIGN_INSTALLER_IDENTITY (Mac Installer Distribution identity)}"
: "${PROVISION_PROFILE:?set PROVISION_PROFILE (path to the Mac App Store .provisionprofile)}"
[ -f "$PROVISION_PROFILE" ] || { echo "::error::PROVISION_PROFILE not found: $PROVISION_PROFILE"; exit 1; }
[ -f "$entitlements" ] || { echo "::error::Missing $entitlements"; exit 1; }

echo "==> [1/6] Flutter macos release build"
rm -rf "$dist"
mkdir -p "$dist"
"$flutter_bin" config --enable-macos-desktop
# Ad-hoc / unsigned; this script resigns with Apple Distribution.
"$flutter_bin" build macos --release --build-number "${BUILD_NUMBER:-1}"
built="$root/build/macos/Build/Products/Release/$app_name"
[ -d "$built" ] || { echo "::error::$built was not produced"; exit 1; }
# Release builds are universal. Refuse an Intel-only binary before signing.
main_bin_built="$built/Contents/MacOS/IveMoved"
echo "==> architecture: $(lipo -info "$main_bin_built")"
lipo -info "$main_bin_built" | grep -q arm64 || {
  echo "::error::Mac App Store build is missing arm64"
  exit 1
}
cp -R "$built" "$app_path"

echo "==> [2/6] Merge MAS Info.plist keys + embed provisioning profile"
PB=/usr/libexec/PlistBuddy
plist="$app_path/Contents/Info.plist"
merge_key() {
  "$PB" -c "Delete :$1" "$plist" 2>/dev/null || true
  # Quote the value: I've Moved contains an apostrophe, which PlistBuddy
  # otherwise treats as an unclosed quote.
  "$PB" -c "Add :$1 $2 \"$3\"" "$plist"
}
merge_key CFBundleShortVersionString  string  "$("$PB" -c 'Print :CFBundleShortVersionString' "$plist_additions")"
if [ -n "${BUILD_NUMBER:-}" ]; then
  merge_key CFBundleVersion string "$BUILD_NUMBER"
else
  merge_key CFBundleVersion string "$("$PB" -c 'Print :CFBundleVersion' "$plist_additions")"
fi
merge_key LSMinimumSystemVersion      string  "$("$PB" -c 'Print :LSMinimumSystemVersion' "$plist_additions")"
merge_key LSApplicationCategoryType   string  "$("$PB" -c 'Print :LSApplicationCategoryType' "$plist_additions")"
merge_key NSHumanReadableCopyright     string  "$("$PB" -c 'Print :NSHumanReadableCopyright' "$plist_additions")"
merge_key ITSAppUsesNonExemptEncryption bool  "$("$PB" -c 'Print :ITSAppUsesNonExemptEncryption' "$plist_additions")"
merge_key CFBundleDisplayName         string  "I've Moved"
merge_key CFBundleName                string  "I've Moved"
short="$("$PB" -c 'Print :CFBundleShortVersionString' "$plist")"
echo "==> marketing version: $short"
[ "$short" = "2.1.0" ] || {
  echo "::error::Mac package marketing version is $short, expected 2.1.0"
  exit 1
}
cp "$PROVISION_PROFILE" "$app_path/Contents/embedded.provisionprofile"

echo "==> [3/6] Strip extended attributes"
xattr -cr "$app_path"
find "$app_path" -name '.DS_Store' -delete 2>/dev/null || true
chmod -R a+rX "$app_path"

echo "==> [4/6] Sign inside-out (nested Mach-O first, bundle last; no --deep)"
sign() { codesign --force --sign "$SIGN_APP_IDENTITY" --timestamp --options runtime \
                  --entitlements "$entitlements" "$@"; }

main_bin="$app_path/Contents/MacOS/IveMoved"
while IFS= read -r f; do
  case "$f" in
    "$main_bin") continue ;;
  esac
  if file "$f" | grep -q "Mach-O"; then sign "$f"; fi
done < <(find "$app_path/Contents/Frameworks" "$app_path/Contents/Resources" \
              -type f \( -name '*.dylib' -o -name '*.so' -o -perm -u+x \) 2>/dev/null \
          | awk '{print length, $0}' | sort -rn | cut -d' ' -f2-)

while IFS= read -r fw; do sign "$fw"; done < <(find "$app_path/Contents/Frameworks" \
  -type d -name '*.framework' 2>/dev/null | awk '{print length, $0}' | sort -rn | cut -d' ' -f2-)

sign "$app_path"
echo "    verifying signature..."
codesign --verify --strict --verbose=2 "$app_path"

echo "==> [5/6] Wrap in a signed installer .pkg"
productbuild --component "$app_path" /Applications \
             --sign "$SIGN_INSTALLER_IDENTITY" "$pkg_out"
echo "    built $pkg_out"

if [ "${SKIP_VALIDATE:-0}" != "1" ]; then
  echo "==> Validate against App Store Connect (needs Apple credentials in env)"
  echo "    CI uploads with altool; locally:"
  echo "      xcrun altool --validate-app -f \"$pkg_out\" -t macos --apiKey <id> --apiIssuer <iss>"
fi

echo "Done. Bundle: $app_path   Installer: $pkg_out"
