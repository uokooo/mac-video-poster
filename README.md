# mac-video-poster 🎬

![icon](icon.jpg)

> 用视频中任意一帧作为访达缩略图（封面），无需重新编码。

## 快速使用

### 命令行

```bash
# 基本用法：指定帧时间
./set-poster.sh 视频.mp4 3          # 第 3 秒
./set-poster.sh 视频.mp4 00:01:21   # 第 1 分 21 秒

# 拖拽交互模式
./set-poster.sh
```

### 批量处理

```bash
# 批量处理目录下所有 mp4，统一取 5 秒
./set-video-poster.sh ./输出目录/ -t 5

# 按百分比取帧（比如片头区域）
./set-video-poster.sh 剧集.mp4 -p 8%

# 跳过已有封面的文件
```

### GUI 版

**方案 A：一键生成原生 .app**

```bash
bash gen-poster-app.sh      # 桌面生成"封面设置.app"
bash make-poster-app.sh     # 带 Info.plist 的完整 .app
```

**方案 B：Web GUI**

```bash
cd gui && python3 server.py
# 浏览器打开 http://localhost:8080
```

## 原理

利用 MP4 容器的 `attached_pic`（cover art）特性，将提取的帧嵌入视频文件作为封面。**不重新编码**，秒级完成。

```
ffmpeg -i 视频.mp4 -i 帧.jpg -map 0 -map 1 -c copy \
  -disposition:v:1 attached_pic -movflags +faststart 输出.mp4
```

## 依赖

- [ffmpeg](https://ffmpeg.org/) — `brew install ffmpeg`

## 文件说明

| 文件 | 说明 |
|------|------|
| `set-poster.sh` | 快速命令行版 |
| `set-video-poster.sh` | 进阶版（批量、百分比、自动跳已有封面） |
| `gen-poster-app.sh` | 生成 macOS .app（AppleScript 原生 UI） |
| `make-poster-app.sh` | 生成完整 .app（带 Info.plist） |
| `gui/` | Web GUI 版（Python + HTML） |

## License

MIT
