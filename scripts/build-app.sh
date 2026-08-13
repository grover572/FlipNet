#!/bin/zsh
set -euo pipefail

project_dir="${0:A:h:h}"
configuration="${1:-release}"
build_dir="$project_dir/.build-app"
app_dir="$build_dir/FlipNet.app"

cd "$project_dir"
if swift build -c "$configuration" --product FlipNet; then
    binary_path="$(swift build -c "$configuration" --show-bin-path)/FlipNet"
else
    echo "SwiftPM 不可用，改用本机 macOS SDK 直接编译。" >&2
    sdk_path="/Library/Developer/CommandLineTools/SDKs/MacOSX13.3.sdk"
    module_cache="${TMPDIR:-/tmp}/proxytab-module-cache"
    compile_flags=()
    if [[ "$configuration" == "release" ]]; then
        compile_flags=(-O)
    fi
    mkdir -p "$module_cache" "$build_dir/bin"
    swiftc "$project_dir"/Sources/ProxyTab/*.swift \
        -o "$build_dir/bin/FlipNet" \
        -target arm64-apple-macosx13.0 \
        -sdk "$sdk_path" \
        -module-cache-path "$module_cache" \
        $compile_flags
    binary_path="$build_dir/bin/FlipNet"
fi
mkdir -p "$app_dir/Contents/MacOS" "$app_dir/Contents/Resources"
cp "$binary_path" "$app_dir/Contents/MacOS/FlipNet"
cp "$project_dir/Resources/Info.plist" "$app_dir/Contents/Info.plist"
cp "$project_dir/Resources/AppIcon.icns" "$app_dir/Contents/Resources/AppIcon.icns"

codesign --force --sign - "$app_dir"
echo "$app_dir"
