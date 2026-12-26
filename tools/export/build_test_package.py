"""从固定 Git 提交构建 Windows 测试包；不读取工作区未提交资源、不覆盖已有输出。"""
from __future__ import annotations

import argparse
import hashlib
import json
import re
import shutil
import subprocess
from datetime import datetime
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED


def run(args: list[str], cwd: Path, log: Path | None = None, timeout: int = 1200) -> str:
    """保留每一步完整日志，并同时检查返回值与 Godot 错误文本。"""
    result = subprocess.run(args, cwd=cwd, capture_output=True, text=True,
                            encoding="utf-8", errors="replace", timeout=timeout)
    output = result.stdout + result.stderr
    if log:
        log.write_text(output, encoding="utf-8")
    if result.returncode or re.search(r"(?m)^(?:SCRIPT ERROR|ERROR):", output):
        raise RuntimeError(f"执行失败：{args[0]}；日志：{log}\n{output[-4000:]}")
    return output.strip()


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path, help="仓库外、尚不存在的输出目录")
    parser.add_argument("--commit", default="HEAD")
    args = parser.parse_args()
    repo = Path(__file__).resolve().parents[2]
    output = args.output.resolve()
    if output == repo or repo in output.parents:
        raise ValueError("输出目录必须在源码仓库之外")
    engine = args.godot.resolve(strict=True)
    commit = run(["git", "rev-parse", "--verify", args.commit + "^{commit}"], repo)
    version = "seven-v4-" + commit[:7]
    output.mkdir(parents=True, exist_ok=False)
    stage, package, logs = (output / part for part in ("source", "game", "logs"))
    stage.mkdir()
    package.mkdir()
    logs.mkdir()
    archive = output / "source.zip"
    run(["git", "archive", "--format=zip", "--output=" + str(archive), commit], repo)
    with ZipFile(archive) as source:
        source.extractall(stage)
    # 仅改隔离构建副本；用户本地 project.godot / .import 原样保留。
    project = stage / "project.godot"
    content = project.read_text(encoding="utf-8-sig")
    if content.count('[application]\n') != 1 or content.count('run/main_scene="res://scenes/ui/LoadingEntry.tscn"') != 1:
        raise ValueError("源码主场景配置已变化，请先更新构建入口规则")
    # 显示新标题，沿用旧版七关试玩目录。三个平台的存档都与正式版隔离。
    content, dirs = re.subn(r'^(config/custom_user_dir_name(?:\.\w+)?="[^"]*/app_userdata/)未知之境"$',
                            r'\g<1>拾火者-七关精修试玩"', content, flags=re.M)
    if dirs != 3 or 'config/use_custom_user_dir=true' not in content:
        raise ValueError("请检查正式版和试玩版的独立存档目录")
    content = re.sub(r'^config/version=.*\n?', '', content, flags=re.M)
    content = content.replace("[application]\n", f'[application]\nconfig/version="{version}"\n', 1)
    content = content.replace('run/main_scene="res://scenes/ui/LoadingEntry.tscn"', 'run/main_scene="res://tools/export/PackageEntry.tscn"')
    content, hits = re.subn(r'^config/name=.*$', 'config/name="未至之境-七关精修试玩"\\nplaytest/direct_levels=true', content, flags=re.M)
    if hits != 1:
        raise ValueError("未能隔离试玩存档")
    # 编辑器自带 ICU 断行数据，release 默认不携带；中文按词换行必须显式导出。
    if "[internationalization]" not in content:
        content += "\n[internationalization]\nlocale/include_text_server_data=true\n"
    elif re.search(r"^locale/include_text_server_data=", content, re.M):
        content = re.sub(r"^locale/include_text_server_data=.*$", "locale/include_text_server_data=true", content, flags=re.M)
    else:
        content = content.replace("[internationalization]\n", "[internationalization]\nlocale/include_text_server_data=true\n", 1)
    project.write_text(content, encoding="utf-8")
    shutil.copyfile(stage / "tools/export/windows-test.cfg", stage / "export_presets.cfg")
    engine_version = run([str(engine), "--version"], stage)
    run([str(engine), "--headless", "--path", str(stage), "--editor", "--import"], stage, logs / "import.log")
    exe = package / "Firekeeper.exe"
    export = [str(engine), "--headless", "--verbose", "--path", str(stage), "--export-release", "Windows Test", str(exe)]
    try:
        run(export, stage, logs / "export.log")
    except RuntimeError:
        # Godot 4.7.2 首次构建有时在打包完成后的编辑器清理阶段报 RID 残留。
        # 仅重试此情形，保留首份日志，复跑仍须满足原来的零错误要求。
        log = logs / "export.log"
        if not log.exists():
            raise
        raw = re.sub(r"\x1b\[[0-9;]*m", "", log.read_text(encoding="utf-8"))
        before, done, cleanup = raw.partition("[ DONE ] savepack")
        if not done or "were leaked at exit" not in cleanup or re.search(r"(?m)^(?:SCRIPT ERROR|ERROR):", before):
            raise
        if re.search(r"(?m)^(?:SCRIPT ERROR:|ERROR: (?!\d+ RID allocations|\d+ resources still in use at exit|Pages in use exist at exit))", cleanup):
            raise
        log.rename(logs / "export-first.log")
        print("Godot 在退出时报告资源残留。保留首次日志并重新导出，复查全部错误。", flush=True)
        run(export, stage, log)
    if not exe.is_file() or not exe.with_suffix(".pck").is_file():
        raise RuntimeError("导出缺少 EXE 或 PCK")
    # 运行导出程序自身，用空工作目录排除错误读取源码目录的可能。
    smoke_log = logs / "package-smoke.log"
    run([str(exe), "--headless", "--fixed-fps", "60", "--log-file", str(smoke_log), "--", "--seven-v4-test", "smoke"], package, logs / "package-console.log", timeout=600)
    smoke = smoke_log.read_text(encoding="utf-8")
    if "PACKAGE_SMOKE: 0 failures" not in smoke:
        raise RuntimeError("导出程序未完成冒烟测试，拒绝生成交付压缩包")
    metadata = {"version": version, "source_commit": commit, "engine": engine_version,
                "built_at": datetime.now().astimezone().isoformat(), "target": "Windows x64",
                "validation": "导出程序内加载七关并开始游戏。难度和游玩感受留待人工体验。"}
    (package / "version.json").write_text(json.dumps(metadata, ensure_ascii=False, indent=2), encoding="utf-8")
    (package / "试玩说明.txt").write_text(
        f"未至之境 · 七关精修试玩版   {version}\nWindows x64    {commit}\n\n"
        "完整解压后打开 Firekeeper.exe，保留同目录的 Firekeeper.pck。\n"
        "启动进入原行旅图。任选一关，或返回主菜单后开始游戏更换旅人。试玩存档独立。\n"
        "倒地可从最近的存档点重试，也可用复活卡原地继续。重新开始会回到本关入口，重置机关和敌人。\n"
        "WASD 或方向键移动，Shift 奔跑，空格闪避，J 攻击，E 交互，I 换武器，K 充能或换弹，L 技能，R 使用生命药剂。\n"
        "按 M 打开地图，N 翻看手记，P 打开商店。战斗结束后按 E 翻至末页确认，房门才会解锁。\n"
        "机关选项可用鼠标或方向键和 Enter，机关中可按 N 对照手记。炉壁回敲用 E，停顿换位，长按为零，Q 重听。\n",
        encoding="utf-8-sig")
    hashes = {p.name: hashlib.sha256(p.read_bytes()).hexdigest() for p in sorted(package.iterdir()) if p.is_file()}
    (package / "SHA256.json").write_text(json.dumps(hashes, ensure_ascii=False, indent=2), encoding="utf-8")
    bundle = output / f"Firekeeper-{version}-Windows-x64.zip"
    with ZipFile(bundle, "w", ZIP_DEFLATED) as target:
        for file in sorted(package.iterdir()):
            target.write(file, "Firekeeper/" + file.name)
    (output / "bundle.sha256").write_text(hashlib.sha256(bundle.read_bytes()).hexdigest() + "  " + bundle.name + "\n", encoding="ascii")
    print(json.dumps({**metadata, "package": str(bundle), "unpacked": str(package), "logs": str(logs)}, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
