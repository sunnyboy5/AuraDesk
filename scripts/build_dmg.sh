#!/bin/bash
# 构建 AuraDesk 的 macOS 安装镜像（DMG）
# 依赖：hdiutil / sips / Swift（macOS 自带），首次运行会请求 Finder 自动化权限以设置窗口布局
set -euo pipefail

cd "$(dirname "$0")/.."
ROOT="$(pwd)"
APP_NAME="AuraDesk"
VERSION="1.0.2"
ARCH="$(uname -m)"
APP_DIR="$ROOT/dist/$APP_NAME.app"
DMG_PATH="$ROOT/dist/$APP_NAME-$VERSION-macOS-$ARCH.dmg"
STAGE="$(mktemp -d /tmp/auradesk-dmg-stage.XXXXXX)"
RW_DMG="/tmp/auradesk-rw-$$.dmg"
MOUNT_DIR="/Volumes/$APP_NAME"

cleanup() {
    if [ -d "$MOUNT_DIR" ]; then
        hdiutil detach "$MOUNT_DIR" -force >/dev/null 2>&1 || true
    fi
    rm -rf "$STAGE" "$RW_DMG"
}
trap cleanup EXIT

if [ ! -d "$APP_DIR" ]; then
    echo "==> 未找到 $APP_DIR，先构建 .app"
    "$ROOT/scripts/build_app.sh"
fi

echo "==> 准备安装镜像内容"
mkdir -p "$STAGE/.background"
cp -R "$APP_DIR" "$STAGE/$APP_NAME.app"
ln -s /Applications "$STAGE/Applications"
cp "$ROOT/Resources/AppIcon.icns" "$STAGE/.VolumeIcon.icns"
swift "$ROOT/scripts/make_dmg_background.swift" "$STAGE/.background/background.png" >/dev/null

echo "==> 创建可读写 DMG"
hdiutil create -srcfolder "$STAGE" -volname "$APP_NAME" -fs HFS+ -format UDRW -ov "$RW_DMG" >/dev/null

hdiutil attach -readwrite -noverify -noautoopen "$RW_DMG" >/dev/null
for _ in 1 2 3 4 5 6 7 8 9 10; do
    [ -d "$MOUNT_DIR" ] && break
    sleep 0.3
done
if [ ! -d "$MOUNT_DIR" ]; then
    echo "无法挂载临时磁盘镜像" >&2
    exit 1
fi
SetFile -a C "$MOUNT_DIR" || true
SetFile -a V "$MOUNT_DIR/.VolumeIcon.icns" || true
SetFile -a V "$MOUNT_DIR/.background" || true

echo "==> 写入 Finder 窗口布局"
if osascript <<APPLESCRIPT
with timeout of 25 seconds
    tell application "Finder"
        tell disk "$APP_NAME"
        open
        set current view of container window to icon view
        set toolbar visible of container window to false
        set statusbar visible of container window to false
        set the bounds of container window to {400, 240, 1060, 660}
        set vo to icon view options of container window
        set arrangement of vo to not arranged
        set icon size of vo to 104
        set background picture of vo to file ".background:background.png"
        set position of item "$APP_NAME.app" of container window to {165, 196}
        set position of item "Applications" of container window to {495, 196}
        update without registering applications
        delay 1
            close
        end tell
    end tell
end timeout
APPLESCRIPT
then
    echo "    Finder 布局已写入"
else
    echo "    ⚠️ 无法通过 Finder 写入窗口布局（可能未授权自动化），继续生成 DMG"
fi
sync

echo "==> 压缩为只读压缩镜像"
hdiutil detach "$MOUNT_DIR" -force >/dev/null 2>&1 || hdiutil detach "$MOUNT_DIR" >/dev/null
rm -rf "$STAGE"
rm -f "$DMG_PATH"
hdiutil convert "$RW_DMG" -format UDZO -imagekey zlib-level=9 -o "$DMG_PATH" >/dev/null
hdiutil verify "$DMG_PATH" >/dev/null
echo "==> 完成：$DMG_PATH"
ls -lh "$DMG_PATH"