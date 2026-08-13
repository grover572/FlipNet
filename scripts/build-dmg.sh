#!/bin/zsh
set -euo pipefail

project_dir="${0:A:h:h}"
build_dir="$project_dir/.build-app"
app_path="$build_dir/FlipNet.app"
dmg_path="$build_dir/FlipNet.dmg"
rw_dmg_path="$build_dir/FlipNet-rw.dmg"
staging_dir="$(mktemp -d /tmp/flipnet-dmg.XXXXXX)"
mount_dir=""

cleanup() {
    if [[ -n "$mount_dir" ]]; then
        /usr/bin/hdiutil detach "$mount_dir" -quiet 2>/dev/null || true
    fi
    rm -rf "$staging_dir" "$rw_dmg_path"
}
trap cleanup EXIT

"$project_dir/scripts/build-app.sh" release

cp -R "$app_path" "$staging_dir/FlipNet.app"
ln -s /Applications "$staging_dir/Applications"

/usr/bin/hdiutil create \
    -volname "FlipNet" \
    -srcfolder "$staging_dir" \
    -ov \
    -format UDRW \
    "$rw_dmg_path"

attach_output="$(/usr/bin/hdiutil attach "$rw_dmg_path" -readwrite -noverify -noautoopen)"
mount_dir="${attach_output##*$'\t'}"

if [[ ! -d "$mount_dir" ]]; then
    echo "无法确定 FlipNet 镜像挂载点" >&2
    exit 1
fi

/usr/bin/osascript <<APPLESCRIPT || echo "Finder 布局写入失败，将使用默认 DMG 布局。" >&2
with timeout of 15 seconds
tell application "Finder"
    tell disk "FlipNet"
        open
        set current view of container window to icon view
        set toolbar visible of container window to false
        set statusbar visible of container window to false
        set bounds of container window to {200, 200, 760, 560}
        set arrangement of icon view options of container window to not arranged
        set icon size of icon view options of container window to 112
        set text size of icon view options of container window to 13
        set position of item "FlipNet.app" of container window to {150, 165}
        set position of item "Applications" of container window to {410, 165}
        close
        open
        update without registering applications
        delay 1
    end tell
end tell
end timeout
APPLESCRIPT

/usr/bin/hdiutil detach "$mount_dir" -quiet
/usr/bin/hdiutil convert "$rw_dmg_path" -format UDZO -imagekey zlib-level=9 -o "$dmg_path" -ov -quiet

echo "$dmg_path"
