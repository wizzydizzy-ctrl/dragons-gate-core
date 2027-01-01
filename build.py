#!/usr/bin/env python3
"""Build the Core package, verified installer, and release manifest."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import xml.etree.ElementTree as ET
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

HERE = Path(__file__).resolve().parent
NAME = "DragonGateCore"
URL = "https://github.com/wizzydizzy-ctrl/dragons-gate-core/releases"
MODULES = {
    "huntPacks": "src/HuntPacks.lua",
    "combatProfiles": "src/DragonGateCombatProfiles.lua",
    "monsterCatalog": "data/DragonGateMonsterCatalog.lua",
    "lootCatalog": "data/DragonGateLootCatalog.lua",
    "spellCatalog": "data/DragonGateSpellCatalog.lua",
    "statusBox": "StatusBox.lua",
    "abbreviate": "CommandAbbreviations.lua",
}


def function(filename):
    return "function(...)\n" + (HERE / filename).read_text() + "\nend"


def write_package(path, code, version=None):
    name = path.stem
    root = ET.Element("MudletPackage", version="1.001")
    script = ET.SubElement(ET.SubElement(root, "ScriptPackage"), "Script", isActive="yes", isFolder="no")
    ET.SubElement(script, "name").text = name + " Runtime"
    ET.SubElement(script, "script").text = code
    config = f'mpackage = "{name}"\n'
    if version:
        config += f'title = "Dragon’s Gate Core"\nversion = "{version}"\n'
        alias = ET.SubElement(ET.SubElement(root, "AliasPackage"), "Alias", isActive="yes", isFolder="no")
        ET.SubElement(alias, "name").text = "Dragon’s Gate Core Commands"
        ET.SubElement(alias, "regex").text = r"(?i)^dgcore(?:[ \t]+(.*))?$"
        ET.SubElement(alias, "script").text = 'if DGCore then DGCore.run(matches[2]) end'
    with ZipFile(path, "w") as archive:
        for filename, contents in {
            name + ".xml": ET.tostring(root, encoding="utf-8", xml_declaration=True),
            "config.lua": config,
            "NOTICE.txt": (HERE / "NOTICE.txt").read_bytes(),
        }.items():
            member = ZipInfo(filename, date_time=(2020, 1, 1, 0, 0, 0))
            member.compress_type = ZIP_DEFLATED
            member.external_attr = 0o644 << 16
            archive.writestr(member, contents)


def build(version, output):
    if not re.fullmatch(r"[0-9]{1,6}\.[0-9]{1,6}\.[0-9]{1,6}", version):
        raise ValueError("Version must have three numeric components.")
    output.mkdir(parents=True, exist_ok=True)
    init = "local initialize = " + function("package.lua") + "\n"
    helpers = function("updater.lua") + ",\n" + function("sha256.lua")
    modules = "local game = (" + function("src/GameData.lua") + ")()\nlocal modules = { game = game,\n"
    modules += "gearReplacement = (" + function("src/DragonGateGearReplacement.lua") + ")(game),\n"
    for key, filename in MODULES.items():
        modules += f"{key} = ({function(filename)})(),\n"
    modules += "makeStance = " + function("CombatStance.lua") + ",\n}\n"
    runtime = init + modules + f'initialize({{version = "{version}"}}, modules, {helpers})\n'
    installer = init + (
        'tempTimer(0.25, function()\n'
        '    if not uninstallPackage("DragonGateCoreInstaller") then return end\n'
        f'    initialize({{}}, nil, {helpers})\n'
        'end)\n'
    )
    suite = "local install = " + function("suite.lua") + "\n" + (
        'tempTimer(0.25, function()\n'
        '    if not uninstallPackage("DragonGateSuiteInstaller") then return end\n'
        f'    install({helpers})\n'
        'end)\n'
    )
    write_package(output / "DragonGateSuiteInstaller.mpackage", suite)
    asset = output / f"{NAME}.mpackage"
    write_package(asset, runtime, version)
    write_package(output / f"{NAME}Installer.mpackage", installer)
    payload = asset.read_bytes()
    manifest = {"package": NAME, "version": version, "minimum_mudlet": "5.0.0",
                "archive_url": f"{URL}/download/v{version}/{asset.name}",
                "archive_size": len(payload), "sha256": hashlib.sha256(payload).hexdigest()}
    (output / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("version")
    parser.add_argument("--output", type=Path, default=HERE / "dist")
    args = parser.parse_args()
    build(args.version, args.output)
