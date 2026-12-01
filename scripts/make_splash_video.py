#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
生成启动画面"幸运中奖"动画视频（纯程序化，无需 AI 积分）
输出：web/assets/lucky_win.mp4（竖屏 720x960，约 4 秒，静音）
"""
import math
import random
import subprocess
import os
from PIL import Image, ImageDraw, ImageFont

BASE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(BASE, "web", "assets")
FRAME_DIR = "/tmp/ssq_splash_frames"
os.makedirs(OUT_DIR, exist_ok=True)
os.makedirs(FRAME_DIR, exist_ok=True)

W, H = 720, 960
FPS = 24
DURATION = 4
TOTAL = FPS * DURATION

FONT_PATH = "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc"
FONT_BOLD = "/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc"
try:
    font_title = ImageFont.truetype(FONT_BOLD, 88)
    font_sub = ImageFont.truetype(FONT_PATH, 40)
    font_ball = ImageFont.truetype(FONT_BOLD, 46)
except Exception:
    font_title = font_sub = font_ball = ImageFont.load_default()

random.seed(2026)

# 彩带粒子
confetti = []
for _ in range(80):
    confetti.append({
        "x": random.uniform(0, W),
        "y": random.uniform(-H, 0),
        "vy": random.uniform(2.5, 6.5),
        "vx": random.uniform(-1.5, 1.5),
        "w": random.randint(6, 14),
        "h": random.randint(10, 22),
        "color": random.choice([
            (233, 30, 99), (255, 152, 0), (76, 175, 80),
            (33, 150, 243), (156, 39, 176), (255, 193, 7),
        ]),
        "angle": random.uniform(0, 6.28),
        "spin": random.uniform(-0.15, 0.15),
    })

# 中奖号码球
WIN_RED = ["02", "14", "19", "21", "24", "27"]
WIN_BLUE = "10"


def ease_out(t):
    return 1 - (1 - t) ** 3


def draw_ball(d, cx, cy, r, num, is_blue):
    # 球体阴影
    d.ellipse([cx - r + 3, cy - r + 5, cx + r + 3, cy + r + 5], fill=(0, 0, 0, 60))
    # 球体渐变（用同心圆模拟）
    base = (21, 101, 192) if is_blue else (198, 40, 40)
    light = (66, 165, 245) if is_blue else (255, 112, 67)
    for i in range(r, 0, -3):
        ratio = i / r
        c = tuple(int(base[j] + (light[j] - base[j]) * ratio) for j in range(3))
        d.ellipse([cx - i, cy - i, cx + i, cy + i], fill=c)
    # 高光
    d.ellipse([cx - r * 0.55, cy - r * 0.6, cx - r * 0.15, cy - r * 0.25], fill=(255, 255, 255, 90))
    # 数字
    bbox = d.textbbox((0, 0), num, font=font_ball)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    d.text((cx - tw / 2, cy - th / 2 - 5), num, fill=(255, 255, 255), font=font_ball)


def render_frame(f):
    t = f / FPS
    img = Image.new("RGB", (W, H), (12, 12, 20))
    d = ImageDraw.Draw(img, "RGBA")

    # 背景：放射状渐变
    for i in range(0, 60):
        a = int(18 * (1 - i / 60))
        d.ellipse([W // 2 - i * 14, H // 2 - i * 14, W // 2 + i * 14, H // 2 + i * 14],
                  fill=(200, 30, 40, a))
    # 顶部金色光带
    glow = int(40 + 30 * math.sin(t * 2))
    d.rectangle([0, 0, W, 6], fill=(255, 193, 7, glow))

    # 彩带飘落
    for c in confetti:
        c["y"] += c["vy"]
        c["x"] += c["vx"] + math.sin(t * 2 + c["angle"]) * 0.5
        c["angle"] += c["spin"]
        if c["y"] > H + 30:
            c["y"] = -30
            c["x"] = random.uniform(0, W)
        if 0 < c["y"] < H:
            d.rectangle([c["x"], c["y"], c["x"] + c["w"], c["y"] + c["h"]], fill=c["color"])

    # 标题淡入放大
    title_progress = ease_out(min(1.0, t / 0.9))
    title_scale = 0.5 + 0.5 * title_progress
    alpha = int(255 * min(1.0, t / 0.6))
    title = "幸 运 中 奖"
    bbox = d.textbbox((0, 0), title, font=font_title)
    tw = int((bbox[2] - bbox[0]) * title_scale)
    th = int((bbox[3] - bbox[1]) * title_scale)
    big_font = font_title
    if title_scale != 1.0:
        try:
            big_font = ImageFont.truetype(FONT_BOLD, int(88 * title_scale))
        except Exception:
            pass
    d.text((W // 2, 230), title, fill=(255, 215, 0, alpha), font=big_font, anchor="mm")

    # 副标题
    if t > 0.8:
        d.text((W // 2, 330), "— 好运正在降临 —", fill=(255, 255, 255, int(min(1, (t - 0.8) * 2) * 220)),
               font=font_sub, anchor="mm")

    # 中奖号码球依次弹入
    ball_start = 1.1
    for i, num in enumerate(WIN_RED + [WIN_BLUE]):
        appear_t = ball_start + i * 0.16
        if t < appear_t:
            continue
        p = ease_out(min(1.0, (t - appear_t) / 0.35))
        is_blue = (num == WIN_BLUE)
        idx = i
        spacing = 92
        if idx < 6:
            # 6 个红球一排
            start_x = W // 2 - ((6 - 1) * spacing) / 2
            cx = start_x + idx * spacing
            cy = 490 + (1 - p) * 120
        else:
            # 蓝球单独放下一排
            cx = W // 2
            cy = 600 + (1 - p) * 120
        r = int(38 * p)
        if r > 2:
            draw_ball(d, int(cx), int(cy), r, num, is_blue)

    # 底部文案闪烁
    if t > 2.4:
        blink = 0.65 + 0.35 * math.sin(t * 6)
        d.text((W // 2, 730), "奖 金 已 到 账", fill=(255, 193, 7, int(blink * 255)),
               font=font_sub, anchor="mm")
        d.text((W // 2, 810), "祝 你 中 大 奖", fill=(255, 255, 255, int(blink * 200)),
               font=font_sub, anchor="mm")

    img.save(os.path.join(FRAME_DIR, f"frame_{f:04d}.png"))


def main():
    print(f"生成 {TOTAL} 帧动画...")
    for f in range(TOTAL):
        render_frame(f)
        if f % 24 == 0:
            print(f"  {f}/{TOTAL}")
    print("合成 MP4...")
    out = os.path.join(OUT_DIR, "lucky_win.mp4")
    cmd = [
        "ffmpeg", "-y", "-loglevel", "error",
        "-framerate", str(FPS),
        "-i", os.path.join(FRAME_DIR, "frame_%04d.png"),
        "-c:v", "libopenh264", "-pix_fmt", "yuv420p",
        "-b:v", "1800k", "-movflags", "+faststart",
        "-an", out,
    ]
    subprocess.run(cmd, check=True)
    print(f"视频已生成: {out} ({os.path.getsize(out)} 字节)")


if __name__ == "__main__":
    main()
