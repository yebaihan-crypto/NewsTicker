#!/bin/bash
set -e

# Define directories
WORKSPACE_DIR="/Users/arcade/Documents/浏览播报插件"
SRC_DIR="$WORKSPACE_DIR/NewsTicker"
BUILD_DIR="$WORKSPACE_DIR/build"
APP_DIR="$BUILD_DIR/NewsTicker.app"
CONTENTS_DIR="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

echo "=== 1. 开始在 Release 模式下编译 Swift 项目 ==="
cd "$SRC_DIR"
swift build -c release

echo "=== 2. 创建 macOS App Bundle 文件夹结构 ==="
rm -rf "$BUILD_DIR"
mkdir -p "$MACOS_DIR"
mkdir -p "$RESOURCES_DIR"

echo "=== 3. 生成 AppIcon.icns 图标文件 ==="
ICON_PNG="$WORKSPACE_DIR/AppIcon.png"
if [ -f "$ICON_PNG" ]; then
    echo "发现图标源图片，正在转换为 macOS 图标格式 (.icns)..."
    ICONSET_DIR="$BUILD_DIR/AppIcon.iconset"
    mkdir -p "$ICONSET_DIR"
    
    # 使用 sips 调整各种尺寸的图片
    sips -z 16 16     "$ICON_PNG" --out "$ICONSET_DIR/icon_16x16.png" > /dev/null 2>&1
    sips -z 32 32     "$ICON_PNG" --out "$ICONSET_DIR/icon_16x16@2x.png" > /dev/null 2>&1
    sips -z 32 32     "$ICON_PNG" --out "$ICONSET_DIR/icon_32x32.png" > /dev/null 2>&1
    sips -z 64 64     "$ICON_PNG" --out "$ICONSET_DIR/icon_32x32@2x.png" > /dev/null 2>&1
    sips -z 128 128   "$ICON_PNG" --out "$ICONSET_DIR/icon_128x128.png" > /dev/null 2>&1
    sips -z 256 256   "$ICON_PNG" --out "$ICONSET_DIR/icon_128x128@2x.png" > /dev/null 2>&1
    sips -z 256 256   "$ICON_PNG" --out "$ICONSET_DIR/icon_256x256.png" > /dev/null 2>&1
    sips -z 512 512   "$ICON_PNG" --out "$ICONSET_DIR/icon_256x256@2x.png" > /dev/null 2>&1
    sips -z 512 512   "$ICON_PNG" --out "$ICONSET_DIR/icon_512x512.png" > /dev/null 2>&1
    sips -z 1024 1024 "$ICON_PNG" --out "$ICONSET_DIR/icon_512x512@2x.png" > /dev/null 2>&1
    
    # 使用 iconutil 合成 icns 文件
    iconutil -c icns "$ICONSET_DIR" -o "$RESOURCES_DIR/AppIcon.icns"
    
    # 清理临时文件
    rm -rf "$ICONSET_DIR"
    echo "图标生成成功！"
else
    echo "⚠️ 未发现 AppIcon.png 源图片，打包将不包含图标。"
fi

echo "=== 4. 复制可执行二进制文件 ==="
cp "$SRC_DIR/.build/release/NewsTicker" "$MACOS_DIR/NewsTicker"

echo "=== 5. 写入 App 的 Info.plist 配置文件 ==="
cat <<EOF > "$CONTENTS_DIR/Info.plist"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>NewsTicker</string>
    <key>CFBundleIdentifier</key>
    <string>com.arcade.NewsTicker</string>
    <key>CFBundleName</key>
    <string>NewsTicker</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>LSMinimumSystemVersion</key>
    <string>12.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
EOF

echo "=== 6. 打包为 ZIP 压缩文件 ==="
cd "$BUILD_DIR"
zip -r "$WORKSPACE_DIR/NewsTicker.zip" NewsTicker.app

# 清理临时 build 目录
rm -rf "$BUILD_DIR"

echo "=== ✅ 打包完成！ ==="
echo "已经在工作区重新生成了带图标的压缩包: $WORKSPACE_DIR/NewsTicker.zip"
echo "您可以直接把这个 zip 文件发给别人使用。"
