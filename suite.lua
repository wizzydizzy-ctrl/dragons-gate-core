-- The temporary installer uses the same two release manifests and checksum
-- verification as Core. It never removes or upgrades an existing package.
local makeUpdater, makeDigest = ...
local function say(message) echo("\n[DG Suite] " .. message .. "\n") end
if DGCoreUpdateBatch then return say("A download is already in progress. Try again after it finishes.") end

local queue = {"DragonGateCore", "DragonGateItemTools", "TheHunt", "GrindShield", "GrindTurning",
    "GrindTarget", "GrindDisarm", "GrindQD", "GrindSC", "NightTrainAll", "AutoLight"}
local special = {DragonGateCore = "core", DragonGateItemTools = "item-tools"}
local batch = {index = 0, current = queue[1]}
DGCoreUpdateBatch = batch
local home, digest = getMudletHomeDir(), makeDigest()
local installed, kept, failures = 0, 0, {}

local function entry(name)
    if name == "DragonGateItemTools" then return DGItemTools and DGItemTools.package end
    if name == "DragonGateCore" then return DGCore end
    return DGCombatPackages and DGCombatPackages.entries[name]
end

local function present(name)
    if entry(name) then return true end
    for _, existing in ipairs(getPackages()) do
        if existing:lower() == name:lower() then return true end
    end
    return false
end

local function nextPackage()
    if DGCoreUpdateBatch ~= batch then return end
    batch.index = batch.index + 1
    local name = queue[batch.index]
    batch.current = name
    if not name then
        DGCoreUpdateBatch = nil
        say(("Finished. %d installed, %d already present, %d failed."):format(installed, kept, #failures))
        if #failures > 0 then say("Check " .. table.concat(failures, ", ") .. ". Run the same installer again to retry missing packages.") end
        if DGCore then say("Use dgcore status to see your scripts and dgcore update to update them.") end
        return
    end

    local finished = false
    local function done(result)
        if finished then return end
        finished = true
        if result == "installed" then installed = installed + 1
        elseif result == "kept" then kept = kept + 1
        else failures[#failures + 1] = name end
        tempTimer(0, nextPackage)
    end
    if present(name) then return done("kept") end

    local root = home .. "/DragonGateCombat"
    local directory = special[name] and (home .. "/" .. name .. "Data") or (root .. "/" .. name)
    local item = {
        name = name, directory = directory,
        repository = "dragons-gate-" .. (special[name] or name:lower()),
        say = function(text) say(name .. "  " .. text) end,
        isRunning = function() return false end,
    }
    function item.ensureDirectory()
        if not special[name] then lfs.mkdir(root) end
        lfs.mkdir(directory)
        return lfs.attributes(directory, "mode") == "directory"
    end
    function item.installFirst(path, version)
        if finished or DGCoreUpdateBatch ~= batch then return end
        if present(name) then return done("kept") end
        local success, ok, reason = pcall(installPackage, path)
        local loaded = entry(name)
        if success and ok and not reason and loaded and loaded.version == version then
            item.say("Installed v" .. version)
            return done("installed")
        end
        item.say(tostring((not success and ok) or reason or "Could not confirm the runtime. Check the Mudlet package manager."))
        done("failed")
    end
    say(("[%d/%d] Downloading %s"):format(batch.index, #queue, name))
    makeUpdater(item, digest).fetch("update", done)
end
nextPackage()
