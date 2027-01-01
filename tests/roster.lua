-- Exercise Core's replacement path without connecting to Mudlet or changing any profile.
local makeUpdater=assert(loadfile("updater.lua"))
local function run(name, running, failInstall)
    local pauses,resumes=0,0
    local previous={version="1.0.1",sha256="test"}
    local active={name=name,version="1.0.2",directory="memory",repository="test",
        isRunning=function() return running end,previous=function() return previous end,
        say=function() end,savePrevious=function() end}
    local roster={followers={ally=true}}
    function active.pauseForUpdate()
        pauses=pauses+1
        return {wasIdle=not running, party=roster}
    end
    local function restore(session)
        assert(session.party==roster and session.wasIdle==not running)
        resumes=resumes+1
    end
    active.resumeAfterUpdate=restore
    local installed
    function active.current() return installed end
    function getPackages() return installed and {name} or {} end
    function uninstallPackage(which) assert(which==name);installed=nil;return true end
    function installPackage(path)
        if failInstall and path:find(previous.version,1,true) then return false,"test failure" end
        installed={version=path:match("memory/(.-)/"),say=active.say,resumeAfterUpdate=restore}
        return true
    end
    local release=makeUpdater(active,{hex=function() return "test" end})
    local replace
    for i=1,24 do
        local key,fn=debug.getupvalue(release.fetch,i)
        if key=="replace" then replace=fn;break end
    end
    assert(replace)
    replace("memory/1.0.1/test","memory/1.0.2/test",previous.version)
    assert(installed.version==(failInstall and active.version or previous.version))
    assert(pauses==((running or name=="TheHunt") and 1 or 0))
    assert(resumes==pauses)
end
run("TheHunt",false,false)
run("TheHunt",false,true)
run("TheHunt",true,false)
run("Other",false,false)
run("Other",true,false)
print("PASS: preserve stopped hunt group on update and restore, active resume and unrelated idle packages")
