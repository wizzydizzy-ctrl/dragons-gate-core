local config, modules, makeUpdater, makeDigest = ...
local name = "DragonGateCore"
local root = getMudletHomeDir() .. "/DragonGateCoreData"
local package = { name = name, version = config.version, commandName = "dgcore",
    repository = "dragons-gate-core", directory = root }

DGCombatPackages = DGCombatPackages or { entries = {} }
local entries = DGCombatPackages.entries
local supported = { "DragonGateItemTools", "TheHunt", "GrindShield", "GrindTurning",
    "GrindTarget", "GrindDisarm", "GrindQD", "GrindSC", "NightTrainAll", "AutoLight" }

function package.say(message)
    echo("\n[DG Core] " .. message .. "\n")
end

function package.ensureDirectory()
    lfs.mkdir(root)
    return lfs.attributes(root, "mode") == "directory"
end

function package.isRunning() return false end

local digest
local function hash(bytes)
    digest = digest or makeDigest()
    return digest.hex(bytes)
end

function package.savePrevious(path, version)
    local file = io.open(path, "rb")
    if not file then return end
    local contents = file:read(10485761)
    file:close()
    if not contents or #contents > 10485760 then return end
    local target = root .. "/previous.json"
    local output = io.open(target .. ".tmp", "wb")
    if not output then return end
    local wrote = output:write(yajl.to_string({version = version, sha256 = hash(contents)}))
    local closed = output:close()
    if wrote and closed then os.rename(target .. ".tmp", target) end
end

function package.previous()
    local file = io.open(root .. "/previous.json", "rb")
    if not file then return end
    local raw = file:read(65537)
    file:close()
    if not raw or #raw > 65536 then return end
    local ok, previous = pcall(yajl.to_value, raw)
    if ok and type(previous) == "table" then return previous end
end

local updater = makeUpdater(package, { hex = hash })

if not config.version then
    if DGCore then return DGCore.run("update core") end
    function package.installFirst(path, version)
        local ok, reason = installPackage(path)
        if ok and not reason and DGCore and DGCore.version == version then
            return package.say("Installed version " .. version .. ". Use dgcore status.")
        end
        return package.say(tostring(reason or "The Core runtime did not load."))
    end
    return updater.fetch("update")
end

local core = {api = 1, version = config.version, modules = modules}
local monsterNames, objectNames, prices = 0, 0, 0
for _ in pairs(modules.monsterCatalog) do monsterNames = monsterNames + 1 end
for _, row in pairs(modules.lootCatalog) do
    objectNames = objectNames + 1
    if row.cost ~= nil then prices = prices + 1 end
end
-- A known name with multiple possible prices must not inherit a stale
-- single price from a profile or a package bundled before Core.
function modules.lootLookup(field, item)
    local row = modules.lootCatalog[item]
    if not row then return nil, false end
    if field == "values" then return row.cost ~= nil and row or nil, true end
    if field == "keywords" then return row.word, true end
    return row, true
end
local releases = setmetatable({}, {__mode = "k"})

function core.releaseFor(entry)
    if not releases[entry] then releases[entry] = makeUpdater(entry, { hex = hash }) end
    return releases[entry]
end

function core.cancelRelease(entry)
    if releases[entry] then releases[entry].cancel() end
end

local function installedEntry(packageName)
    if packageName == "DragonGateItemTools" then
        return DGItemTools and DGItemTools.package
    end
    return entries[packageName]
end

local function showStatus()
    local batch = DGCoreUpdateBatch
    local rows = { {"Suite update", batch and ("Checking " .. batch.current) or "Idle"} }
    rows[#rows + 1] = {"Monster catalog", monsterNames .. " names and aliases"}
    rows[#rows + 1] = {"Object catalog", objectNames .. " names, " .. prices .. " priced"}
    for _, packageName in ipairs(supported) do
        local entry = installedEntry(packageName)
        if not entry then
            rows[#rows + 1] = {packageName, "Available to install"}
        elseif packageName == "DragonGateItemTools" then
            local itemTools = DGItemTools
            local mode = itemTools.activeMode and itemTools.activeMode()
            for _, command in ipairs({"getall", "sellall", "sellhunt"}) do
                rows[#rows + 1] = {command, (mode == command and "Running" or "Stopped") .. "  v" .. entry.version}
            end
        else
            local info = entry.suiteStatus and entry.suiteStatus()
            rows[#rows + 1] = {packageName, (info or (entry.isRunning() and "Running" or "Stopped")) .. "  v" .. entry.version}
        end
    end
    modules.statusBox("Dragon's Gate Core", core.version, rows)
end

local function updateSuite(action)
    if DGCoreUpdateBatch then return package.say("A suite update is already running.") end
    local queue = {name}
    for _, packageName in ipairs(supported) do
        if installedEntry(packageName) then queue[#queue + 1] = packageName end
    end
    local counts = {updated = 0, current = 0, available = 0, skipped = 0, failed = 0}
    local batch = {current = name, index = 0}
    DGCoreUpdateBatch = batch

    local function nextPackage()
        if DGCoreUpdateBatch ~= batch then return end
        batch.index = batch.index + 1
        batch.current = queue[batch.index]
        if not batch.current then
            DGCoreUpdateBatch = nil
            local rows = {}
            for _, result in ipairs({"updated", "current", "available", "skipped", "failed"}) do
                if counts[result] > 0 then rows[#rows + 1] = counts[result] .. " " .. result end
            end
            return package.say("Suite " .. action .. " complete. " .. table.concat(rows, ", ") .. ".")
        end
        local function finished(result)
            counts[result] = counts[result] + 1
            tempTimer(0, nextPackage)
        end
        local activeCore = DGCore
        local entry = installedEntry(batch.current)
        if batch.current == name then
            return updater.fetch(action, finished)
        end
        if not entry or not activeCore then return finished("skipped") end
        if entry.localData or (entry.directory and entry.directory:find("/DragonGateCombatLocal/", 1, true)) then
            package.say(batch.current .. " uses a local development build and was skipped.")
            return finished("skipped")
        end
        if action == "update" and ((entry.updateBlocked and entry.updateBlocked())
            or (batch.current == "AutoLight" and DGAutoLight and DGAutoLight.isRunning())) then
            package.say(batch.current .. " is busy. Run dgcore update after it finishes.")
            return finished("skipped")
        end
        return activeCore.releaseFor(entry).fetch(action, finished)
    end
    return nextPackage()
end

function core.run(action)
    action = (action or ""):lower():match("^%s*(.-)%s*$")
    if action == "" or action == "status" or action == "stat" then return showStatus() end
    if action == "help" then return package.say("dgcore status | check | update | update core | rollback") end
    if DGCoreUpdateBatch then return package.say("Wait for the suite update to finish.") end
    if action == "check" or action == "update" then return updateSuite(action) end
    if action == "update core" then return updater.fetch("update") end
    if action == "rollback" then return updater.rollback() end
    return package.say("Use dgcore help.")
end

local uninstallHandler
function package.dispose()
    updater.cancel()
    if uninstallHandler then killAnonymousEventHandler(uninstallHandler) end
    if DGCore == core then DGCore = nil end
    if entries[name] == package then entries[name] = nil end
end

if entries[name] then entries[name].dispose() end
entries[name], DGCore = package, core
uninstallHandler = registerAnonymousEventHandler("sysUninstallPackage", function(_, removed)
    if removed == name then package.dispose() end
end)
