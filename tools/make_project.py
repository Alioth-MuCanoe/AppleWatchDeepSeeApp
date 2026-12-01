#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""生成 DeepSeekWatch.xcodeproj/project.pbxproj。

用脚本而不是手写 pbxproj，是为了让所有对象 ID 都由同一个计数器产出，
不会出现"引用了不存在的 ID"这类低级错误。生成后会做一次语法自检。

用法：python tools/make_project.py
"""

import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PROJECT_DIR = os.path.join(ROOT, "DeepSeekWatch.xcodeproj")
OUT_PATH = os.path.join(PROJECT_DIR, "project.pbxproj")

IOS_TARGET_NAME = "DeepSeekWatch"
WATCH_TARGET_NAME = "DeepSeekWatch Watch App"
IOS_BUNDLE_ID = "com.example.DeepSeekWatch"

SHARED_FILES = [
    "DeepSeekConfig.swift",
    "ConfigStore.swift",
    "ChatMessage.swift",
    "APIClient.swift",
    "MathUnicode.swift",
    "RichText.swift",
]

IOS_FILES = [
    "DeepSeekWatchApp.swift",
    "PhoneContentView.swift",
    "PhoneWatchLink.swift",
]

WATCH_FILES = [
    "WatchApp.swift",
    "ChatView.swift",
    "ChatViewModel.swift",
    "WatchLink.swift",
    "RichTextView.swift",
]

counter = [0]
objects = {}


def new_id():
    counter[0] += 1
    return "%024X" % counter[0]


def add(body):
    identifier = new_id()
    objects[identifier] = body
    return identifier


# ---------------------------------------------------------------- 序列化

BARE = re.compile(r"^[A-Za-z0-9_$./]+$")


def quote(value):
    value = str(value)
    if value == "":
        return '""'
    if BARE.match(value):
        return value
    escaped = value.replace("\\", "\\\\").replace('"', '\\"')
    return '"%s"' % escaped


def emit(value, level=0):
    pad = "\t" * level
    if isinstance(value, dict):
        if not value:
            return "{}"
        lines = ["{"]
        for key, item in value.items():
            lines.append(pad + "\t" + quote(key) + " = " + emit(item, level + 1) + ";")
        lines.append(pad + "}")
        return "\n".join(lines)
    if isinstance(value, list):
        if not value:
            return "()"
        lines = ["("]
        for item in value:
            lines.append(pad + "\t" + emit(item, level + 1) + ",")
        lines.append(pad + ")")
        return "\n".join(lines)
    return quote(value)


# ---------------------------------------------------------------- 对象工厂


def file_ref(path, name=None, filetype=None):
    body = {
        "isa": "PBXFileReference",
        "sourceTree": "<group>",
        "path": name if name else path,
    }
    if filetype:
        body["lastKnownFileType"] = filetype
    return add(body)


def product_ref(path, filetype):
    body = {
        "isa": "PBXFileReference",
        "explicitFileType": filetype,
        "includeInIndex": "0",
        "path": path,
        "sourceTree": "BUILT_PRODUCTS_DIR",
    }
    return add(body)


def group(children, name=None, path=None):
    body = {"isa": "PBXGroup", "sourceTree": "<group>", "children": children}
    if name:
        body["name"] = name
    if path:
        body["path"] = path
    return add(body)


def build_file(ref, settings=None):
    body = {"isa": "PBXBuildFile", "fileRef": ref}
    if settings:
        body["settings"] = settings
    return add(body)


def sources_phase(files):
    return add({
        "isa": "PBXSourcesBuildPhase",
        "buildActionMask": "2147483647",
        "files": files,
        "runOnlyForDeploymentPostprocessing": "0",
    })


def frameworks_phase(files):
    return add({
        "isa": "PBXFrameworksBuildPhase",
        "buildActionMask": "2147483647",
        "files": files,
        "runOnlyForDeploymentPostprocessing": "0",
    })


def resources_phase(files):
    return add({
        "isa": "PBXResourcesBuildPhase",
        "buildActionMask": "2147483647",
        "files": files,
        "runOnlyForDeploymentPostprocessing": "0",
    })


def embed_watch_phase(files):
    return add({
        "isa": "PBXCopyFilesBuildPhase",
        "buildActionMask": "2147483647",
        "dstPath": "$(CONTENTS_FOLDER_PATH)/Watch",
        "dstSubfolderSpec": "16",
        "files": files,
        "name": "Embed Watch Content",
        "runOnlyForDeploymentPostprocessing": "0",
    })


def config_list(configs):
    return add({
        "isa": "XCConfigurationList",
        "buildConfigurations": configs,
        "defaultConfigurationIsVisible": "0",
        "defaultConfigurationName": "Release",
    })


def build_config(settings, name):
    return add({"isa": "XCBuildConfiguration", "buildSettings": settings, "name": name})


# ---------------------------------------------------------------- 模板

PROJECT_COMMON = {
    "ALWAYS_SEARCH_USER_PATHS": "NO",
    "CLANG_ENABLE_MODULES": "YES",
    "CLANG_ENABLE_OBJC_ARC": "YES",
    "CLANG_WARN_BLOCK_CAPTURE_AUTORELEASING": "YES",
    "CLANG_WARN_BOOL_CONVERSION": "YES",
    "CLANG_WARN_COMMA": "YES",
    "CLANG_WARN_CONSTANT_CONVERSION": "YES",
    "CLANG_WARN_EMPTY_BODY": "YES",
    "CLANG_WARN_ENUM_CONVERSION": "YES",
    "CLANG_WARN_INFINITE_RECURSION": "YES",
    "CLANG_WARN_INT_CONVERSION": "YES",
    "CLANG_WARN_UNREACHABLE_CODE": "YES",
    "CLANG_WARN__DUPLICATE_METHOD_MATCH": "YES",
    "ENABLE_STRICT_OBJC_MSGSEND": "YES",
    "ENABLE_USER_SCRIPT_SANDBOXING": "NO",
    "GCC_C_LANGUAGE_STANDARD": "gnu17",
    "GCC_NO_COMMON_BLOCKS": "YES",
    "GCC_WARN_UNDECLARED_SELECTOR": "YES",
    "GCC_WARN_UNINITIALIZED_AUTOS": "YES_AGGRESSIVE",
    "GCC_WARN_UNUSED_FUNCTION": "YES",
    "GCC_WARN_UNUSED_VARIABLE": "YES",
    "IPHONEOS_DEPLOYMENT_TARGET": "17.0",
    "LOCALIZATION_PREFERS_STRING_CATALOGS": "YES",
    "SDKROOT": "iphoneos",
    "SWIFT_VERSION": "5.0",
    "WATCHOS_DEPLOYMENT_TARGET": "10.0",
    "APP_BUNDLE_ID": IOS_BUNDLE_ID,
    "CODE_SIGN_STYLE": "Automatic",
}

PROJECT_DEBUG = dict(PROJECT_COMMON)
PROJECT_DEBUG.update({
    "COPY_PHASE_STRIP": "NO",
    "DEBUG_INFORMATION_FORMAT": "dwarf",
    "ENABLE_TESTABILITY": "YES",
    "GCC_DYNAMIC_NO_PIC": "NO",
    "GCC_OPTIMIZATION_LEVEL": "0",
    "GCC_PREPROCESSOR_DEFINITIONS": ["DEBUG=1", "$(inherited)"],
    "MTL_ENABLE_DEBUG_INFO": "INCLUDE_SOURCE",
    "MTL_FAST_MATH": "YES",
    "ONLY_ACTIVE_ARCH": "YES",
    "SWIFT_ACTIVE_COMPILATION_CONDITIONS": "DEBUG $(inherited)",
    "SWIFT_OPTIMIZATION_LEVEL": "-Onone",
})

PROJECT_RELEASE = dict(PROJECT_COMMON)
PROJECT_RELEASE.update({
    "COPY_PHASE_STRIP": "NO",
    "DEBUG_INFORMATION_FORMAT": "dwarf-with-dsym",
    "ENABLE_NS_ASSERTIONS": "NO",
    "MTL_ENABLE_DEBUG_INFO": "NO",
    "MTL_FAST_MATH": "YES",
    "SWIFT_COMPILATION_MODE": "wholemodule",
    "SWIFT_OPTIMIZATION_LEVEL": "-O",
    "VALIDATE_PRODUCT": "YES",
})

IOS_SETTINGS = {
    "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
    "ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME": "AccentColor",
    "CODE_SIGN_STYLE": "Automatic",
    "CURRENT_PROJECT_VERSION": "1",
    "ENABLE_PREVIEWS": "YES",
    "GENERATE_INFOPLIST_FILE": "NO",
    "INFOPLIST_FILE": "DeepSeekWatch/Info.plist",
    "LD_RUNPATH_SEARCH_PATHS": ["$(inherited)", "@executable_path/Frameworks"],
    "MARKETING_VERSION": "1.0",
    "PRODUCT_BUNDLE_IDENTIFIER": "$(APP_BUNDLE_ID)",
    "PRODUCT_NAME": "$(TARGET_NAME)",
    "SWIFT_EMIT_LOC_STRINGS": "YES",
    "TARGETED_DEVICE_FAMILY": "1,2",
}

WATCH_SETTINGS = {
    "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
    "ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME": "AccentColor",
    "CODE_SIGN_STYLE": "Automatic",
    "CURRENT_PROJECT_VERSION": "1",
    "ENABLE_PREVIEWS": "YES",
    "GENERATE_INFOPLIST_FILE": "NO",
    "INFOPLIST_FILE": "DeepSeekWatch Watch App/Info.plist",
    "LD_RUNPATH_SEARCH_PATHS": ["$(inherited)", "@executable_path/Frameworks"],
    "MARKETING_VERSION": "1.0",
    "PRODUCT_BUNDLE_IDENTIFIER": "$(APP_BUNDLE_ID).watchkitapp",
    "PRODUCT_NAME": "$(TARGET_NAME)",
    "SDKROOT": "watchos",
    "SKIP_INSTALL": "YES",
    "SWIFT_EMIT_LOC_STRINGS": "YES",
    "TARGETED_DEVICE_FAMILY": "4",
    "WATCHOS_DEPLOYMENT_TARGET": "10.0",
}


def main():
    # ---- 文件引用
    shared_refs = [
        file_ref("Shared/" + name, name=name, filetype="sourcecode.swift")
        for name in SHARED_FILES
    ]
    ios_refs = [
        file_ref("DeepSeekWatch/" + name, name=name, filetype="sourcecode.swift")
        for name in IOS_FILES
    ]
    watch_refs = [
        file_ref("DeepSeekWatch Watch App/" + name, name=name, filetype="sourcecode.swift")
        for name in WATCH_FILES
    ]

    ios_plist = file_ref("DeepSeekWatch/Info.plist", name="Info.plist", filetype="text.plist.xml")
    watch_plist = file_ref("DeepSeekWatch Watch App/Info.plist", name="Info.plist", filetype="text.plist.xml")
    ios_assets = file_ref("DeepSeekWatch/Assets.xcassets", name="Assets.xcassets",
                          filetype="folder.assetcatalog")
    watch_assets = file_ref("DeepSeekWatch Watch App/Assets.xcassets", name="Assets.xcassets",
                            filetype="folder.assetcatalog")

    readme_ref = file_ref("README.md", name="README.md", filetype="net.daringfireball.markdown")
    yml_ref = file_ref("project.yml", name="project.yml", filetype="text.yaml")

    ios_product = product_ref(IOS_TARGET_NAME + ".app", "wrapper.application")
    watch_product = product_ref(WATCH_TARGET_NAME + ".app", "wrapper.application")

    # ---- 构建文件
    ios_shared_build = [build_file(ref) for ref in shared_refs]
    watch_shared_build = [build_file(ref) for ref in shared_refs]
    ios_source_build = [build_file(ref) for ref in ios_refs]
    watch_source_build = [build_file(ref) for ref in watch_refs]
    ios_asset_build = build_file(ios_assets)
    watch_asset_build = build_file(watch_assets)
    embed_build = build_file(watch_product, settings={"ATTRIBUTES": ["RemoveHeadersOnCopy"]})

    # ---- 分组
    shared_group = group(shared_refs, name="Shared", path="Shared")
    ios_group = group(ios_refs + [ios_plist, ios_assets], name=IOS_TARGET_NAME, path=IOS_TARGET_NAME)
    watch_group = group(watch_refs + [watch_plist, watch_assets],
                        name=WATCH_TARGET_NAME, path=WATCH_TARGET_NAME)
    products_group = group([ios_product, watch_product], name="Products")

    project_id = new_id()

    # ---- 构建阶段
    ios_sources = sources_phase(ios_shared_build + ios_source_build)
    ios_frameworks = frameworks_phase([])
    ios_resources = resources_phase([ios_asset_build])
    ios_embed = embed_watch_phase([embed_build])

    watch_sources = sources_phase(watch_shared_build + watch_source_build)
    watch_frameworks = frameworks_phase([])
    watch_resources = resources_phase([watch_asset_build])

    # ---- 配置
    project_configs = config_list([
        build_config(PROJECT_DEBUG, "Debug"),
        build_config(PROJECT_RELEASE, "Release"),
    ])

    ios_debug = dict(IOS_SETTINGS)
    ios_release = dict(IOS_SETTINGS)
    ios_configs = config_list([
        build_config(ios_debug, "Debug"),
        build_config(ios_release, "Release"),
    ])

    watch_configs = config_list([
        build_config(dict(WATCH_SETTINGS), "Debug"),
        build_config(dict(WATCH_SETTINGS), "Release"),
    ])

    # ---- Target 依赖
    watch_target_id = new_id()
    proxy_id = add({
        "isa": "PBXContainerItemProxy",
        "containerPortal": project_id,
        "proxyType": "1",
        "remoteGlobalIDString": watch_target_id,
        "remoteInfo": WATCH_TARGET_NAME,
    })
    dependency_id = add({
        "isa": "PBXTargetDependency",
        "target": watch_target_id,
        "targetProxy": proxy_id,
    })

    # ---- Target
    ios_target_id = add({
        "isa": "PBXNativeTarget",
        "buildConfigurationList": ios_configs,
        "buildPhases": [ios_sources, ios_frameworks, ios_resources, ios_embed],
        "buildRules": [],
        "dependencies": [dependency_id],
        "name": IOS_TARGET_NAME,
        "productName": IOS_TARGET_NAME,
        "productReference": ios_product,
        "productType": "com.apple.product-type.application",
    })

    objects[watch_target_id] = {
        "isa": "PBXNativeTarget",
        "buildConfigurationList": watch_configs,
        "buildPhases": [watch_sources, watch_frameworks, watch_resources],
        "buildRules": [],
        "dependencies": [],
        "name": WATCH_TARGET_NAME,
        "productName": WATCH_TARGET_NAME,
        "productReference": watch_product,
        "productType": "com.apple.product-type.application.watchapp2",
    }

    # ---- 工程
    main_group = group(
        [shared_group, ios_group, watch_group, products_group, readme_ref, yml_ref],
        name=None,
        path=None,
    )

    objects[project_id] = {
        "isa": "PBXProject",
        "attributes": {
            "BuildIndependentTargetsInParallel": "1",
            "LastSwiftUpdateCheck": "1500",
            "LastUpgradeCheck": "1500",
            "TargetAttributes": {
                ios_target_id: {"CreatedOnToolsVersion": "15.0"},
                watch_target_id: {"CreatedOnToolsVersion": "15.0"},
            },
        },
        "buildConfigurationList": project_configs,
        "compatibilityVersion": "Xcode 14.0",
        "developmentRegion": "en",
        "hasScannedForEncodings": "0",
        "knownRegions": ["en", "Base", "zh-Hans"],
        "mainGroup": main_group,
        "productRefGroup": products_group,
        "projectDirPath": "",
        "projectRoot": "",
        "targets": [ios_target_id, watch_target_id],
    }

    document = {
        "archiveVersion": "1",
        "classes": {},
        "objectVersion": "56",
        "objects": dict(sorted(objects.items())),
        "rootObject": project_id,
    }

    text = "// !$*UTF8*$!\n" + emit(document) + "\n"
    os.makedirs(PROJECT_DIR, exist_ok=True)
    with open(OUT_PATH, "w", encoding="utf-8", newline="\n") as handle:
        handle.write(text)

    print("wrote:", OUT_PATH)
    print("objects:", len(objects))
    write_workspace()
    write_scheme(ios_target_id, watch_target_id)
    validate(text)


WORKSPACE_XML = """<?xml version="1.0" encoding="UTF-8"?>
<Workspace
   version = "1.0">
   <FileRef
      location = "self:">
   </FileRef>
</Workspace>
"""

SCHEME_XML = """<?xml version="1.0" encoding="UTF-8"?>
<Scheme
   LastUpgradeVersion = "1500"
   version = "1.7">
   <BuildAction
      parallelizeBuildables = "YES"
      buildImplicitDependencies = "YES">
      <BuildActionEntries>
         <BuildActionEntry
            buildForTesting = "YES"
            buildForRunning = "YES"
            buildForProfiling = "YES"
            buildForArchiving = "YES"
            buildForAnalyzing = "YES">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "{ios_id}"
               BuildableName = "DeepSeekWatch.app"
               BlueprintName = "DeepSeekWatch"
               ReferencedContainer = "container:DeepSeekWatch.xcodeproj">
            </BuildableReference>
         </BuildActionEntry>
         <BuildActionEntry
            buildForTesting = "YES"
            buildForRunning = "YES"
            buildForProfiling = "YES"
            buildForArchiving = "YES"
            buildForAnalyzing = "YES">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "{watch_id}"
               BuildableName = "DeepSeekWatch Watch App.app"
               BlueprintName = "DeepSeekWatch Watch App"
               ReferencedContainer = "container:DeepSeekWatch.xcodeproj">
            </BuildableReference>
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      shouldUseLaunchSchemeArgsEnv = "YES">
      <Testables>
      </Testables>
   </TestAction>
   <LaunchAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      launchStyle = "0"
      useCustomWorkingDirectory = "NO"
      ignoresPersistentStateOnLaunch = "NO"
      debugDocumentVersioning = "YES"
      debugServiceExtension = "internal"
      allowLocationSimulation = "YES">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "{ios_id}"
            BuildableName = "DeepSeekWatch.app"
            BlueprintName = "DeepSeekWatch"
            ReferencedContainer = "container:DeepSeekWatch.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </LaunchAction>
   <ProfileAction
      buildConfiguration = "Release"
      shouldUseLaunchSchemeArgsEnv = "YES"
      savedToolIdentifier = ""
      useCustomWorkingDirectory = "NO"
      debugDocumentVersioning = "YES">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "{ios_id}"
            BuildableName = "DeepSeekWatch.app"
            BlueprintName = "DeepSeekWatch"
            ReferencedContainer = "container:DeepSeekWatch.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </ProfileAction>
   <AnalyzeAction
      buildConfiguration = "Debug">
   </AnalyzeAction>
   <ArchiveAction
      buildConfiguration = "Release"
      revealArchiveInOrganizer = "YES">
   </ArchiveAction>
</Scheme>
"""


def write_workspace():
    path = os.path.join(PROJECT_DIR, "project.xcworkspace", "contents.xcworkspacedata")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as handle:
        handle.write(WORKSPACE_XML)
    print("wrote:", path)


def write_scheme(ios_target_id, watch_target_id):
    path = os.path.join(PROJECT_DIR, "xcshareddata", "xcschemes", "DeepSeekWatch.xcscheme")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    text = SCHEME_XML.replace("{ios_id}", ios_target_id).replace("{watch_id}", watch_target_id)
    with open(path, "w", encoding="utf-8", newline="\n") as handle:
        handle.write(text)
    print("wrote:", path)


# ---------------------------------------------------------------- 自检

def validate(text):
    """一个极简的 OpenStep plist 解析器，确认括号/分号配平，引用完整。"""
    position = [0]

    def skip():
        while position[0] < len(text):
            char = text[position[0]]
            if char in " \t\r\n":
                position[0] += 1
            elif text.startswith("/*", position[0]):
                end = text.find("*/", position[0])
                position[0] = len(text) if end < 0 else end + 2
            elif text.startswith("//", position[0]):
                end = text.find("\n", position[0])
                position[0] = len(text) if end < 0 else end + 1
            else:
                return

    def parse_value():
        skip()
        if position[0] >= len(text):
            raise SyntaxError("unexpected end of file")
        char = text[position[0]]
        if char == "{":
            position[0] += 1
            result = {}
            while True:
                skip()
                if position[0] >= len(text):
                    raise SyntaxError("unterminated dict")
                if text[position[0]] == "}":
                    position[0] += 1
                    return result
                key = parse_value()
                skip()
                if text[position[0]] != "=":
                    raise SyntaxError("expected '=' at %d" % position[0])
                position[0] += 1
                value = parse_value()
                skip()
                if text[position[0]] != ";":
                    raise SyntaxError("expected ';' at %d" % position[0])
                position[0] += 1
                result[key] = value
        if char == "(":
            position[0] += 1
            result_list = []
            while True:
                skip()
                if text[position[0]] == ")":
                    position[0] += 1
                    return result_list
                result_list.append(parse_value())
                skip()
                if text[position[0]] == ",":
                    position[0] += 1
        if char == '"':
            position[0] += 1
            buffer = []
            while position[0] < len(text):
                current = text[position[0]]
                if current == "\\":
                    nxt = text[position[0] + 1]
                    buffer.append({"n": "\n", "t": "\t"}.get(nxt, nxt))
                    position[0] += 2
                    continue
                if current == '"':
                    position[0] += 1
                    return "".join(buffer)
                buffer.append(current)
                position[0] += 1
            raise SyntaxError("unterminated string")
        start = position[0]
        while position[0] < len(text) and text[position[0]] not in " \t\r\n=;,){}":
            position[0] += 1
        token = text[start:position[0]]
        if token == "":
            raise SyntaxError("empty token at %d" % start)
        return token

    parsed = parse_value()
    assert parsed["archiveVersion"] == "1", "archiveVersion"
    root = parsed["rootObject"]
    objs = parsed["objects"]
    assert root in objs, "rootObject missing"

    missing = set()
    for identifier, body in objs.items():
        if not isinstance(body, dict) or "isa" not in body:
            raise AssertionError("object %s has no isa" % identifier)
        for value in flatten(body):
            if re.fullmatch(r"[0-9A-F]{24}", value) and value not in objs:
                missing.add(value)
    if missing:
        raise AssertionError("dangling references: %s" % sorted(missing))

    targets = [t for t in objs.values() if t.get("isa") == "PBXNativeTarget"]
    assert len(targets) == 2, "expected 2 targets"
    print("validate: ok (%d targets, %d objects)" % (len(targets), len(objs)))


def flatten(value):
    if isinstance(value, dict):
        for item in value.values():
            yield from flatten(item)
    elif isinstance(value, list):
        for item in value:
            yield from flatten(item)
    elif isinstance(value, str):
        yield value


if __name__ == "__main__":
    try:
        main()
    except Exception as error:  # noqa: BLE001
        print("FAILED:", error, file=sys.stderr)
        raise
