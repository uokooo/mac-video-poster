#!/bin/bash
# set-poster.sh — 用视频中指定帧做访达缩略图
# 用法: ./set-poster.sh 视频.mp4 3 或 ./set-poster.sh (交互模式)

set -e
GREEN='\033[0;32m'; YELLOW='\033[1;33m'; RED='\033[0;31m'; NC='\033[0m'

if ! command -v ffmpeg &>/dev/null; then
  echo -e "${RED}✗ 安装 ffmpeg: brew install ffmpeg${NC}"; exit 1
fi

if [ $# -eq 0 ]; then
  echo -e "将视频拖到终端窗口: \c" && read VIDEO
  VIDEO=$(echo "$VIDEO" | sed "s/^'//;s/'$//;s/^\"//;s/\"$//")
  echo -e "输入时间 (秒或 00:00:00): \c" && read SEEK
else
  VIDEO="$1"; SEEK="$2"
fi

if [ -z "$VIDEO" ] || [ ! -f "$VIDEO" ]; then
  echo -e "${RED}✗ 视频文件不存在: $VIDEO${NC}"; exit 1
fi
if [ -z "$SEEK" ]; then
  echo -e "${YELLOW}用法:${NC} $0 视频.mp4 秒数"; exit 1
fi

# 时间转秒
if [[ "$SEEK" == *:* ]]; then
  IFS=':' read -r h m s <<< "$SEEK"
  SEEK=$(( 10#$h * 3600 + 10#$m * 60 + 10#$s ))
fi
[ "$SEEK" -lt 0 ] && SEEK=0

echo -e "${GREEN}→${NC} $(basename "$VIDEO")  @ ${SEEK}s"

# 提取帧
echo "  提取帧..."
ffmpeg -y -i "$VIDEO" -ss "$SEEK" -vframes 1 "${VIDEO}.poster_frame.jpg" 2>&1
if [ $? -ne 0 ]; then
  echo -e "${RED}✗ 提取帧失败，检查 ffmpeg 是否安装${NC}"
  exit 1
fi

# 嵌入封面
echo "  嵌入封面..."
tmp="${VIDEO}.poster_tmp.mp4"
ffmpeg -y -i "$VIDEO" -i "${VIDEO}.poster_frame.jpg" \
  -map 0 -map 1 -c copy -disposition:v:1 attached_pic -movflags +faststart \
  "$tmp" 2>&1
if [ $? -ne 0 ]; then
  echo -e "${RED}✗ 嵌入失败${NC}"
  rm -f "$tmp" "${VIDEO}.poster_frame.jpg"
  exit 1
fi

mv "$tmp" "$VIDEO"
rm -f "${VIDEO}.poster_frame.jpg"
echo -e "${GREEN}✅ 封面已设为第 ${SEEK} 秒${NC}"
qlmanage -r cache &>/dev/null 2>&1 || true
