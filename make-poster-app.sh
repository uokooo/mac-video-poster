#!/bin/bash
# 在 Mac 上运行这个脚本，生成一个原生 GUI 应用
# 用法: bash make-poster-app.sh

APP_NAME="封面设置工具"
APP_DIR="$HOME/Desktop/$APP_NAME.app"

# 检查 ffmpeg
if ! command -v ffmpeg &>/dev/null; then
  echo "✗ 需要 ffmpeg，先装: brew install ffmpeg"
  exit 1
fi

# 创建 .app 目录结构
mkdir -p "$APP_DIR/Contents/MacOS"
mkdir -p "$APP_DIR/Contents/Resources"

# Info.plist
cat > "$APP_DIR/Contents/Info.plist" << PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>PosterApp</string>
    <key>CFBundleIdentifier</key>
    <string>com.uoko.video-poster</string>
    <key>CFBundleName</key>
    <string>封面设置工具</string>
    <key>CFBundleVersion</key>
    <string>1.0</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0</string>
</dict>
</plist>
PLIST

# 主程序（AppleScript 原生对话框）
cat > "$APP_DIR/Contents/MacOS/PosterApp" << 'APP'
#!/bin/bash
# 视频封面设置工具 - macOS 原生 GUI

# 选择视频文件
VIDEO=$(osascript -e 'tell application "System Events" to set videoFile to choose file with prompt "选择要设置封面的视频" of type {"public.mpeg-4","public.movie"}')
if [ -z "$VIDEO" ]; then exit 0; fi
# 去掉 osascript 返回的引号
VIDEO=$(echo "$VIDEO" | sed 's/^alias //; s/:/\\//g; s/^\\//\/Volumes\//; s/^\\///')
# 实际 macOS 路径处理用 AppleScript 原生方式更好
VIDEO=$(osascript -e "tell application \"System Events\" to set filePath to (POSIX path of $VIDEO)")

# 输入时间
TIME=$(osascript -e 'display dialog "输入封面帧时间" default answer "00:00" buttons {"取消","确定"} default button 2 with title "封面设置" with icon note' -e 'text returned of result' 2>/dev/null)
if [ -z "$TIME" ]; then exit 0; fi

# 时间转秒
if [[ "$TIME" == *:* ]]; then
  IFS=':' read -r m s <<< "$TIME"
  SEEK=$((10#$m * 60 + 10#$s))
else
  SEEK=$TIME
fi

# 处理
osascript -e "display notification \"正在处理 ${VIDEO##*/} @ ${TIME}...\" with title \"封面设置\""

TMP="${VIDEO}.poster_tmp.mp4"
POSTER="${VIDEO}.poster_frame.jpg"

ffmpeg -y -i "$VIDEO" -ss "$SEEK" -vframes 1 "$POSTER" 2>/dev/null && \
ffmpeg -y -i "$VIDEO" -i "$POSTER" -map 0 -map 1 -c copy -disposition:1 attached_pic -movflags +faststart "$TMP" 2>/dev/null && \
mv "$TMP" "$VIDEO" && \
rm -f "$POSTER"

if [ $? -eq 0 ]; then
  osascript -e "display dialog \"✅ 封面已设为第 ${TIME} 的帧\" buttons {\"知道了\"} default button 1 with title \"完成\" with icon note"
else
  osascript -e "display dialog \"❌ 设置失败，检查 ffmpeg 是否安装\" buttons {\"知道了\"} default button 1 with title \"错误\" with icon stop"
fi
APP

chmod +x "$APP_DIR/Contents/MacOS/PosterApp"

# 设置图标（用系统默认视频图标）
# 实际上 macOS 会自动继承

echo "✅ $APP_NAME 已生成到桌面"
echo ""
echo "使用方法:"
echo "  1. 双击 $APP_NAME.app 运行"
echo "  2. 弹出文件选择对话框 → 选视频"
echo "  3. 输入时间（如 01:21）"
echo "  4. 搞定！"
echo ""
echo "⚠️ 首次运行可能提示“无法打开”，去 系统设置→隐私与安全性→仍要打开"
