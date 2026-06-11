#!/bin/bash
# ==============================================================
#  set-video-poster.sh — 用视频中的某一帧作为访达缩略图
#
#  依赖: ffmpeg (brew install ffmpeg)
#  用法:
#    按时间点取帧： ./set-video-poster.sh 视频.mp4 -t 00:00:05
#    取第一帧：      ./set-video-poster.sh 视频.mp4 -t 0
#    批量目目录：    ./set-video-poster.sh ./视频目录/ -t 5
#    交互模式：      ./set-video-poster.sh 视频.mp4
#                    没给 -t 时会自动取视频主标题区域：
#                    - 优先取视频 5% 进度处（通常在片头标题区）
#                    - 也可用 -p N% 取百分比位置
#                    例: -p 10% = 视频 10% 位置
#
#  示例:
#    ./set-video-poster.sh render_v1.mp4 -t 00:00:03
#    ./set-video-poster.sh ./输出目录/ -t 5
#    ./set-video-poster.sh 视频.mp4 -p 8%     ← 视频 8% 位置
# ==============================================================

set -e

GREEN='\033[0;32m'; YELLOW='\033[1;33m'; RED='\033[0;31m'; NC='\033[0m'

if ! command -v ffmpeg &>/dev/null; then
  echo -e "${RED}✗ 请先安装 ffmpeg：brew install ffmpeg${NC}"; exit 1
fi

# ── 解析参数 ──
TIME=""
PERCENT=""
INPUT=""

while [ $# -gt 0 ]; do
  case "$1" in
    -t|--time) TIME="$2"; shift 2 ;;
    -p|--percent) PERCENT="$2"; shift 2 ;;
    *) INPUT="$1"; shift ;;
  esac
done

if [ -z "$INPUT" ]; then
  echo -e "${YELLOW}用法:${NC}"
  echo "  $0 <视频.mp4> -t 时间点      # 例: -t 00:00:05 或 -t 3"
  echo "  $0 <目录/> -t 时间点          # 批量处理目录下所有 mp4"
  echo "  $0 <视频.mp4> -p 百分比       # 例: -p 5% (在视频前5%找标题)"
  exit 1
fi

# ── 收集文件 ──
FILES=()
if [ -f "$INPUT" ]; then
  FILES+=("$INPUT")
elif [ -d "$INPUT" ]; then
  while IFS= read -r -d '' f; do FILES+=("$f"); done < <(find "$INPUT" -iname '*.mp4' -print0 2>/dev/null)
  [ ${#FILES[@]} -eq 0 ] && { echo -e "${YELLOW}⚠ 无 MP4 文件${NC}"; exit 0; }
else
  echo -e "${RED}✗ 文件不存在: $INPUT${NC}"; exit 1
fi

echo -e "共 ${#FILES[@]} 个 MP4 文件"

P=0; S=0
for video in "${FILES[@]}"; do
  n=$(basename "$video")
  dir=$(dirname "$video")
  
  # 检查是否已有封面嵌入
  attached=$(ffprobe -v error -select_streams v:1 -show_entries stream=disposition -of default=noprint_wrappers=1:nokey=1 "$video" 2>/dev/null | grep -c "attached_pic" || true)
  [ "$attached" -gt 0 ] && { echo -e "  ${GREEN}✓${NC} $n 已有封面"; S=$((S+1)); continue; }

  # ── 确定取帧时间 ──
  duration=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$video" 2>/dev/null)
  duration=${duration%.*}
  
  if [ -n "$PERCENT" ]; then
    pct=${PERCENT%\%}
    seek=$(( duration * pct / 100 ))
  elif [ -n "$TIME" ]; then
    # 支持 "5" 或 "00:00:05" 两种格式
    if [[ "$TIME" == *:* ]]; then
      IFS=':' read -r h m s <<< "$TIME"
      seek=$(( 10#$h * 3600 + 10#$m * 60 + 10#$s ))
    else
      seek=$TIME
    fi
  else
    # 默认取 5% 位置（片头标题区）
    seek=$(( duration * 5 / 100 ))
    [ $seek -lt 1 ] && seek=0
  fi

  # 取整秒
  seek=${seek%.*}
  [ "$seek" -ge "$duration" ] && seek=$((duration - 2))
  [ "$seek" -lt 0 ] && seek=0

  echo -e "  → $n  取帧 @ ${seek}s / ${duration}s ($(printf '%02d:%02d:%02d' $((seek/3600)) $(((seek%3600)/60)) $((seek%60))))"

  # ── 提取帧 + 嵌入封面 ──
  tmp="${video}.poster_tmp.mp4"
  if ffmpeg -y -i "$video" -ss "$seek" -vframes 1 "${dir}/.poster_$$.png" 2>/dev/null \
    && ffmpeg -y -i "$video" -i "${dir}/.poster_$$.png" \
      -map 0 -map 1 -c copy -disposition:1 attached_pic -movflags +faststart \
      "$tmp" 2>/dev/null; then
    mv "$tmp" "$video"
    rm -f "${dir}/.poster_$$.png"
    echo -e "  ${GREEN}✓${NC} 封面设置完成"
    P=$((P+1))
  else
    echo -e "  ${RED}✗${NC} $n 失败"
    rm -f "$tmp" "${dir}/.poster_$$.png"
    S=$((S+1))
  fi
done

echo ""
if [ $P -gt 0 ]; then
  echo -e "${GREEN}✅ $P 个文件设置封面, $S 跳过${NC}"
  [ -d "$INPUT" ] && touch "$INPUT" || touch "$(dirname "$INPUT")"
  qlmanage -r cache &>/dev/null 2>&1 || true
  echo -e "${YELLOW}提示：如果访达没刷新，运行: killall Finder && qlmanage -r${NC}"
fi
