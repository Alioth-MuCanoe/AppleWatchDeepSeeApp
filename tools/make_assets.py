#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""生成资源目录 Contents.json 与 AppIcon（1024x1024，无 alpha）。"""

import json
import os

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

CATALOG = {"info": {"author": "xcode", "version": 1}}

ACCENT = {
    "colors": [
        {
            "color": {
                "color-space": "srgb",
                "components": {"alpha": "1.000", "blue": "0.980",
                               "green": "0.478", "red": "0.235"},
            },
            "idiom": "universal",
        }
    ],
    "info": {"author": "xcode", "version": 1},
}


def appicon(platform):
    return {
        "images": [
            {
                "filename": "AppIcon.png",
                "idiom": "universal",
                "platform": platform,
                "size": "1024x1024",
            }
        ],
        "info": {"author": "xcode", "version": 1},
    }


def write_json(path, payload):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as handle:
        json.dump(payload, handle, ensure_ascii=False, indent=2, sort_keys=True)
        handle.write("\n")


def make_icon(path):
    size = 1024
    image = Image.new("RGB", (size, size), "#0B1220")
    draw = ImageDraw.Draw(image)

    # 背景渐变：上深下浅的深蓝
    for y in range(size):
        t = y / (size - 1)
        r = int(11 + (24 - 11) * t)
        g = int(18 + (44 - 18) * t)
        b = int(32 + (94 - 32) * t)
        draw.line([(0, y), (size, y)], fill=(r, g, b))

    # 对话气泡
    bubble = [232, 258, 792, 640]
    draw.rounded_rectangle(bubble, radius=118, fill=(255, 255, 255))

    # 气泡尾巴
    draw.polygon([(404, 628), (490, 628), (404, 760)], fill=(255, 255, 255))

    # 气泡内三点
    for cx in (376, 512, 648):
        draw.ellipse([cx - 40, 408, cx + 40, 488], fill=(28, 122, 234))

    # 右下角蓝点：一只"在线"的全息光点
    draw.ellipse([712, 700, 872, 860], fill=(60, 122, 250))
    draw.ellipse([742, 730, 842, 830], fill=(11, 18, 32))

    os.makedirs(os.path.dirname(path), exist_ok=True)
    image.save(path, format="PNG", optimize=True)


def main():
    targets = [
        ("DeepSeekWatch", "ios"),
        ("DeepSeekWatch Watch App", "watchos"),
    ]
    for folder, platform in targets:
        base = os.path.join(ROOT, folder, "Assets.xcassets")
        write_json(os.path.join(base, "Contents.json"), CATALOG)
        write_json(os.path.join(base, "AccentColor.colorset", "Contents.json"), ACCENT)
        write_json(os.path.join(base, "AppIcon.appiconset", "Contents.json"), appicon(platform))
        make_icon(os.path.join(base, "AppIcon.appiconset", "AppIcon.png"))
        print("assets ok:", folder)


if __name__ == "__main__":
    main()
