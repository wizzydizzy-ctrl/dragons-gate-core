"""Replay the suite installer against local copies of eleven GitHub releases.

Use Python with lupa, passing directories containing manifest.json and each
release archive. Pass the Core build directory first. No live profile or network.
"""
import hashlib
import json
from pathlib import Path
import sys
from tempfile import TemporaryDirectory
from xml.etree import ElementTree
from zipfile import ZipFile

from lupa.lua51 import LuaRuntime


def runtime(archive):
    with ZipFile(archive) as z:
        assert z.testzip() is None
        tree = ElementTree.fromstring(z.read(archive.stem + ".xml"))
        return tree.findtext(".//Script/script")


def test(dirs):
    files = {}
    names = set()
    for folder in dirs:
        manifest = (folder / "manifest.json").read_bytes()
        spec = json.loads(manifest)
        url = spec["archive_url"]
        archive = folder / (spec["package"] + ".mpackage")
        payload = archive.read_bytes()
        assert spec["package"] == archive.stem and spec["archive_size"] == len(payload)
        assert spec["sha256"] == hashlib.sha256(payload).hexdigest()
        base = url.split("/download/v")[0]
        files[base + "/latest/download/manifest.json"] = manifest
        files[url.rsplit("/", 1)[0] + "/manifest.json"] = manifest
        files[url] = payload
        names.add(spec["package"])
    assert len(names) == 11
    source = runtime(dirs[0] / "DragonGateSuiteInstaller.mpackage")
    vm = LuaRuntime(unpack_returned_tuples=True)
    g = vm.globals()
    installs, requests, missing, errors = [], [], set(), []

    def fetch(path, url):
        url = url.split("?")[0]
        requests.append(url)
        if url not in files:
            errors.append(url)
            return False, "Unexpected request"
        body = files[url]
        if any(url.endswith("/" + n + ".mpackage") for n in missing):
            body = b"?" + body[1:]
        Path(path).write_bytes(body)
        return True

    def install(path):
        archive = Path(path)
        try:
            assert archive.stem not in installs
            vm.execute(runtime(archive), name=archive.stem)
            installs.append(archive.stem)
            return True
        except Exception as error:
            errors.append(str(error))
            return False, str(error)

    g.installPackage = install
    g.fetch = fetch
    g.getPackages = lambda: vm.table_from(installs)
    g.yajl = vm.table(to_value=lambda data: vm.table_from(json.loads(data), recursive=True),
                      to_string=lambda *_: "{}")
    with TemporaryDirectory() as profile:
        g.getMudletHomeDir = lambda: profile
        g.lfs = vm.table(mkdir=lambda p: Path(p).mkdir(exist_ok=True) or True,
                         rmdir=lambda p: Path(p).rmdir(),
                         attributes=lambda p, *_: ("directory" if Path(p).is_dir() else
                                                    "file" if Path(p).is_file() else None))
        vm.execute("""
            local timers, handlers, clock, nextId = {}, {}, 0, 0
            messages = {}
            function echo(m) messages[#messages+1] = m end
            function cecho(m) echo(m) end
            function getMudletVersion() return "5.1.2" end
            function getEpoch() clock=clock+1;return clock end
            function isActive() return 0 end
            function exists() return 0 end
            function tempRegexTrigger() return getEpoch() end
            function tempAlias() return getEpoch() end
            function killAlias() end
            function killTrigger() end
            function uninstallPackage(n) assert(n=="DragonGateSuiteInstaller");return true end
            function send(c) error("Unexpected game command "..c) end
            function registerAnonymousEventHandler(event,f)
                nextId=nextId+1; handlers[nextId]={event,f};return nextId
            end
            function killAnonymousEventHandler(n) handlers[n]=nil end
            function tempTimer(t,f)
                nextId=nextId+1
                if t<=0.25 then timers[#timers+1]=f end
                return nextId
            end
            function killTimer() end
            function downloadFile(path,url)
                local ok,err=fetch(path,url)
                if not ok then return false,err end
                tempTimer(0,function()
                    local list={}
                    for _,h in pairs(handlers) do
                        if h[1]=="sysDownloadDone" then list[#list+1]=h[2] end
                    end
                    for _,f in ipairs(list) do f("sysDownloadDone",path) end
                end)
                return true
            end
            function drain()
                for i=1,300 do
                    if #timers==0 then return end
                    table.remove(timers,1)()
                end
                error("Install did not finish")
            end
        """)
        def run():
            vm.execute(source)
            g.drain()
            assert g.DGCoreUpdateBatch is None
            assert not errors, errors
            return ''.join(g.messages.values())

        missing.add("GrindShield")
        assert "10 installed, 0 already present, 1 failed" in run()
        assert "GrindShield" not in installs and len(installs) == 10
        missing.clear()
        assert "1 installed, 10 already present, 0 failed" in run()
        assert set(installs) == names and len(installs) == len(names)
        before = len(requests)
        assert "0 installed, 11 already present, 0 failed" in run()
        assert before == len(requests)
        vm.execute('DGCore.run("status")')
        vm.execute("""
            local modules = DGCore.modules
            local mobs = modules.monsterCatalog
            assert(mobs["sea tark"] == "tark" and mobs["tark shaman"] == "shaman")
            assert(mobs["yellow-skinned ogre shaman"] == "ogre")
            local profiles = modules.combatProfiles
            assert(profiles.dragonPath("1st stage Dragon") == "dragon/1st")
            assert(profiles.dragonPath("2nd stage, winged white Dragon.") == "dragon/2nd")
            assert(not profiles.dragonPath("2nd stage, winged white dragonfly."))
            local items = DGItemTools.lootCatalog
            assert(items.values["long bronze dagger"].cost == 70)
            assert(items.values["chest"] == nil)
            assert(items.selectors["heavy worn leather city guardsman armor"].ground[1] == "city")
            assert(items.selectors["quiver of painted yew arrows"].containerExact[1] == "arrow")
            assert(items.selectors["sinister black silk torturer robes"].word == "torturer")
            for name,word in pairs({
                ["canvas sack"]="sack", ["gauze bandages"]="bandages",
                ["dirty oak-handled spade"]="spade", ["crumpled paper agc flier"]="agc",
                ["bone studded bearskin hood"]="hood", ["sturdy reinforced leather hood"]="hood",
                ["short mahogany-handled platinum knife"]="knife",
                ["short rusting bronze gutting knife"]="gutting",
                ["two-handed banded bronze cudgel"]="cudgel", ["brass hilted silver khopesh"]="khopesh",
                ["ebony handled silver war hammer"]="war",
            }) do
                local row = items.selectors[name]
                assert(row.ground[1] == word and not (row.groundMisses or {})[word], name)
            end
            assert(items.selectors["crumpled paper agc flier"].groundMisses.paper)
            assert(items.selectors["bone studded bearskin hood"].groundMisses.studded)
            assert(items.selectors["rough hewn maple shield"].shop[1]=="shield")
            assert(items.selectors["two-handed longspear"].drop[1]=="longspear")
            for name,word in pairs({
                ["white wax candle"]="candle", ["copper studded leather gauntlets"]="gauntlets",
                ["emerald owl figurine"]="owl", ["large hammered copper shield"]="shield",
                ["ebony handled silver war hammer"]="war",
            }) do
                assert(items.selectors[name].drop[1]==word)
            end
            local shield=items.selectors["large hammered copper shield"]
            assert(shield.dropMisses.hammered and shield.dropMisses.copper)
            assert(shield.dropPrefixExceptions.shield["light battle scarred ebony parrying shield"])
            assert(items.values["bone studded bearskin hood"].cost > items.values["sturdy reinforced leather hood"].cost)
            local previous = modules.lootCatalog
            modules.lootCatalog = {["long bronze dagger"]={cost=71}}
            assert(items.values["long bronze dagger"].cost == 71)
            modules.lootCatalog = previous
            assert(items.values["long bronze dagger"].cost == 70)
        """)
        output = ''.join(g.messages.values())
        assert "Available to install" not in output
        for script in ("getall", "sellall", "sellhunt", "TheHunt", "GrindShield", "GrindTurning"):
            assert script in output, script
        print("PASS 11 packages, integrity failure, retry, repeat and status")


if __name__ == "__main__":
    test(list(map(Path, sys.argv[1:])))
