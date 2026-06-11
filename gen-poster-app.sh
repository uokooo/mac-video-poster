#!/bin/bash
# 在 Mac 上运行：bash gen-poster-app.sh
# 会在桌面生成 "封面设置.app"

APP="$HOME/Desktop/封面设置.app"

# 编译 AppleScript → .app
osacompile -o "$APP" -e '
on run
    -- 选文件
    set videoFile to choose file with prompt "选择要设置封面的视频" of type {"public.mpeg-4", "public.movie"}
    set videoPath to POSIX path of videoFile
    
    -- 输入时间
    set timeStr to text returned of (display dialog "选择封面帧时间" default answer "00:00" buttons {"取消", "确定"} default button "确定" with title "封面设置" with icon note)
    if timeStr is "" then return
    
    -- 解析 M:SS
    set AppleScript'"'"'s text item delimiters to ":"
    set parts to text items of timeStr
    if (count of parts) is 2 then
        set seek to ((text 1 of parts) as integer) * 60 + ((text 2 of parts) as integer)
    else
        set seek to timeStr as integer
    end if
    
    -- 开始处理
    display notification "正在处理..." with title "封面设置" subtitle (videoPath & " @" & timeStr)
    
    set tmpPath to videoPath & ".tmp.mp4"
    set posterPath to videoPath & ".poster.jpg"
    
    -- step 1: 提取帧
    with timeout of 120 seconds
        do shell script "export PATH=/opt/local/bin:/Users/uoko/.local/bin:$PATH && ffmpeg -y -i " & quoted form of videoPath & " -ss " & seek & " -vframes 1 " & quoted form of posterPath & " 2>&1"
    end timeout
    
    -- step 2: 嵌入封面
    with timeout of 300 seconds
        do shell script "export PATH=/opt/local/bin:/Users/uoko/.local/bin:$PATH && ffmpeg -y -i " & quoted form of videoPath & " -i " & quoted form of posterPath & " -map 0 -map 1 -c copy -disposition:v:1 attached_pic -movflags +faststart " & quoted form of tmpPath & " 2>&1"
    end timeout
    
    -- 替换原文件
    do shell script "mv " & quoted form of tmpPath & " " & quoted form of videoPath
    do shell script "rm -f " & quoted form of posterPath
    
    -- 完成 - 通知就行，不用点"知道了"
    display notification "封面已设为 " & timeStr & " 的帧" with title "封面设置" subtitle (videoPath & " ✅")
end run
'

echo "✅ 封面设置.app 已生成到桌面"
echo ""
echo "使用方法:"
echo "  1. 双击运行"
echo "  2. 选视频 → 输时间 → 完成"
echo ""
echo "⚠️ 首次运行: 右键→打开，或 系统设置→隐私与安全性→仍要打开"
