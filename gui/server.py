"""视频封面设置工具 — 本地 Web 服务
用法: python3 server.py
然后在浏览器打开 http://127.0.0.1:58080
依赖: ffmpeg (brew install ffmpeg)

文件处理后自动下载回本地，不丢不删
"""

import os, sys, json, subprocess, tempfile, shutil, mimetypes
from http.server import HTTPServer, SimpleHTTPRequestHandler
import cgi
import time

PORT = 58080
HOST = "127.0.0.1"
OUTPUT_DIR = os.path.expanduser("~/Desktop")  # 输出到桌面


class PosterHandler(SimpleHTTPRequestHandler):
    def do_POST(self):
        if self.path == "/process":
            self._handle_process()
        elif self.path.startswith("/download/"):
            self._handle_download()
        else:
            self.send_error(404)

    def _handle_process(self):
        form = cgi.FieldStorage(
            fp=self.rfile,
            headers=self.headers,
            environ={"REQUEST_METHOD": "POST", "CONTENT_TYPE": self.headers.get("Content-Type", "")}
        )
        file_item = form["file"]
        time_str = form.getvalue("time", "").strip()
        if not file_item or not time_str:
            self._json({"ok": False, "error": "缺少文件或时间参数"}); return

        # 时间转秒
        try:
            if ":" in time_str:
                parts = [int(x) for x in time_str.split(":")]
                seek = parts[0] * 3600 + parts[1] * 60 + parts[2] if len(parts) == 3 else parts[0] * 60 + parts[1]
            else:
                seek = int(time_str)
        except (ValueError, TypeError):
            self._json({"ok": False, "error": f"时间格式错误: {time_str}"}); return

        if seek < 0:
            seek = 0

        tmpdir = tempfile.mkdtemp(prefix="poster_")
        _, ext = os.path.splitext(file_item.filename)
        src_path = os.path.join(tmpdir, "input" + ext)
        with open(src_path, "wb") as f:
            f.write(file_item.file.read())

        output = os.path.join(tmpdir, "output.mp4")
        poster = os.path.join(tmpdir, "poster.jpg")
        download_name = file_item.filename.rsplit(".", 1)[0] + "_封面.mp4"

        try:
            # 提取帧
            r1 = subprocess.run(
                ["ffmpeg", "-y", "-i", src_path, "-ss", str(seek), "-vframes", "1", poster],
                capture_output=True, text=True, timeout=30
            )
            if r1.returncode != 0:
                self._json({"ok": False, "error": "提取帧失败: " + r1.stderr[-200:]}); return

            # 嵌入封面
            r2 = subprocess.run(
                ["ffmpeg", "-y", "-i", src_path, "-i", poster,
                 "-map", "0", "-map", "1",
                 "-c", "copy", "-disposition:1", "attached_pic",
                 "-movflags", "+faststart", output],
                capture_output=True, text=True, timeout=300
            )
            if r2.returncode != 0:
                self._json({"ok": False, "error": "嵌入封面失败: " + r2.stderr[-200:]}); return

            # 移到桌面
            desktop_path = os.path.join(OUTPUT_DIR, download_name)
            shutil.move(output, desktop_path)

            self._json({
                "ok": True,
                "message": f"✅ 已保存到桌面: {download_name}",
                "file": download_name,
                "path": desktop_path
            })

        except subprocess.TimeoutExpired:
            self._json({"ok": False, "error": "处理超时"})
        except Exception as e:
            self._json({"ok": False, "error": str(e)})
        finally:
            shutil.rmtree(tmpdir, ignore_errors=True)

    def _handle_download(self):
        filename = self.path.split("/download/")[-1]
        filepath = os.path.join(OUTPUT_DIR, filename)
        if not os.path.isfile(filepath):
            self.send_error(404); return
        self.send_response(200)
        self.send_header("Content-Type", "video/mp4")
        self.send_header("Content-Disposition", f'attachment; filename="{filename}"')
        self.send_header("Content-Length", str(os.path.getsize(filepath)))
        self.end_headers()
        with open(filepath, "rb") as f:
            shutil.copyfileobj(f, self.wfile)

    def _json(self, data):
        self.send_response(200)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Access-Control-Allow-Origin", "*")
        self.end_headers()
        self.wfile.write(json.dumps(data, ensure_ascii=False).encode())

    def log_message(self, fmt, *args):
        pass


if __name__ == "__main__":
    os.chdir(os.path.dirname(os.path.abspath(__file__)))
    server = HTTPServer((HOST, PORT), PosterHandler)
    print(f"🎬 视频封面设置工具")
    print(f"   浏览器打开: http://{HOST}:{PORT}")
    print(f"   处理后自动保存到: {OUTPUT_DIR}")
    print(f"   按 Ctrl+C 停止")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\n已停止")
