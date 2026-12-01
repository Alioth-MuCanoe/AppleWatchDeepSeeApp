#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""校验 ipa 结构：主 App、内嵌 Watch App、两份 Info.plist 的配对关系。

用法：python tools/verify_ipa.py <path/to/xxx.ipa>
退出码：0 全部通过；1 有 FAIL；2 参数或文件问题。
"""

import os
import plistlib
import sys
import zipfile

results = []


def check(ok, label, detail=""):
    results.append(bool(ok))
    mark = "PASS" if ok else "FAIL"
    line = "[%s] %s" % (mark, label)
    if detail:
        line += "  ->  " + detail
    print(line)


def warn(label, detail=""):
    line = "[WARN] " + label
    if detail:
        line += "  ->  " + detail
    print(line)


def read_plist(archive, name):
    try:
        return plistlib.loads(archive.read(name))
    except Exception as error:  # noqa: BLE001
        return {"__error__": str(error)}


def main():
    if len(sys.argv) < 2:
        print("用法: python tools/verify_ipa.py <xxx.ipa>")
        return 2

    path = sys.argv[1]
    if not os.path.isfile(path):
        print("文件不存在: " + path)
        return 2

    size_mb = os.path.getsize(path) / (1024 * 1024)
    print("ipa: %s（%.2f MB）" % (path, size_mb))
    print("-" * 60)

    with zipfile.ZipFile(path) as archive:
        names = archive.namelist()

        tops = set()
        for name in names:
            parts = name.split("/")
            if len(parts) >= 2 and parts[0] == "Payload" and parts[1]:
                tops.add(parts[1])
        apps = sorted(item for item in tops if item.endswith(".app"))

        check(len(apps) == 1, "Payload 下恰好一个 .app", ", ".join(apps) if apps else "一个都没有")
        if len(apps) != 1:
            return summarize()
        app = apps[0]
        root = "Payload/" + app + "/"

        info_name = root + "Info.plist"
        check(info_name in names, "主 App 有 Info.plist", info_name)
        if info_name not in names:
            return summarize()
        info = read_plist(archive, info_name)
        if "__error__" in info:
            check(False, "主 App Info.plist 可解析", info["__error__"])
            return summarize()
        check(True, "主 App Info.plist 可解析")

        bundle_id = info.get("CFBundleIdentifier", "")
        executable = info.get("CFBundleExecutable", "")
        print("     bundle id : " + str(bundle_id))
        print("     executable: " + str(executable))
        print("     short ver : %s (%s)" % (info.get("CFBundleShortVersionString"), info.get("CFBundleVersion")))

        check(bool(executable), "主 App 声明了可执行文件名", executable or "缺失")
        if executable:
            check(root + executable in names, "主 App 可执行文件在包内", root + executable)

        check(root + "Assets.car" in names, "主 App 有编译后的 Assets.car", root + "Assets.car")

        watch_root = root + "Watch/"
        watch_entries = [n for n in names if n.startswith(watch_root)]
        check(bool(watch_entries), "内嵌了 Watch 目录", watch_root)
        if not watch_entries:
            print("     手表未嵌入，装到手表上会是空的")
            return summarize()

        watch_dirs = set()
        for name in watch_entries:
            rest = name[len(watch_root):].split("/")[0]
            if rest.endswith(".app"):
                watch_dirs.add(rest)
        check(len(watch_dirs) == 1, "Watch 目录下恰好一个 .app", ", ".join(sorted(watch_dirs)) or "无")
        if len(watch_dirs) != 1:
            return summarize()
        watch_app = sorted(watch_dirs)[0]
        watch_info_name = watch_root + watch_app + "/Info.plist"
        check(watch_info_name in names, "Watch App 有 Info.plist", watch_info_name)
        if watch_info_name not in names:
            return summarize()

        watch_info = read_plist(archive, watch_info_name)
        if "__error__" in watch_info:
            check(False, "Watch App Info.plist 可解析", watch_info["__error__"])
            return summarize()
        check(True, "Watch App Info.plist 可解析")

        watch_bundle = watch_info.get("CFBundleIdentifier", "")
        companion = watch_info.get("WKCompanionAppBundleIdentifier", "")
        wk_app = watch_info.get("WKApplication")
        print("     watch id  : " + str(watch_bundle))
        print("     companion : " + str(companion))

        check(bool(wk_app), "Watch App 设置了 WKApplication", str(wk_app))
        check(watch_bundle == str(bundle_id) + ".watchkitapp",
              "Watch bundle id 形如 <主App>.watchkitapp",
              "%s vs %s.watchkitapp" % (watch_bundle, bundle_id))
        check(companion == bundle_id, "WKCompanionAppBundleIdentifier 与主 App 一致",
              "%s vs %s" % (companion, bundle_id))

        signed = any(n.startswith(root + "_CodeSignature/") for n in names)
        provisioned = (root + "embedded.mobileprovision") in names
        if signed or provisioned:
            warn("包内已有签名痕迹", "签名=%s 描述文件=%s" % (signed, provisioned))
        else:
            warn("未签名包（正常）", "重签工具会自行补 _CodeSignature 与描述文件")

        watch_exe = watch_info.get("CFBundleExecutable", "")
        if watch_exe:
            check(watch_root + watch_app + "/" + watch_exe in names,
                  "Watch App 可执行文件在包内", watch_root + watch_app + "/" + watch_exe)

        check(watch_root + watch_app + "/Assets.car" in names,
              "Watch App 有编译后的 Assets.car", watch_root + watch_app + "/Assets.car")

    return summarize()


def summarize():
    print("-" * 60)
    total = len(results)
    passed = sum(1 for item in results if item)
    if passed == total:
        print("结论: 结构完整（%d/%d）" % (passed, total))
        return 0
    print("结论: 有问题（%d/%d 通过）" % (passed, total))
    return 1


if __name__ == "__main__":
    sys.exit(main())
