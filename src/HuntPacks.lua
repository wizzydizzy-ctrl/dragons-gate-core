-- TheHunt, GrindTurning and SellHunt share confirmed transfers. A saved
-- record is scoped to this profile and character.
local packs = {}
packs.storesStartingInventory = true
local record = {}
record.__index = record

local function clean(s)
    local name = s:lower():gsub("%s+", " "):match("^%s*(.-)%s*$")
    name = name:gsub("^your ", ""):gsub("^the ", ""):gsub("^an? ", ""):gsub("^some ", "")
        :gsub("^%d+ ", ""):gsub("^pair of ", ""):gsub("^set of ", "")
    return (name:gsub("^locked ", ""):gsub("^closed ", ""):gsub("^open ", ""))
end
packs.clean = clean

local function valid(name)
    return name and #name <= 160 and name:match("^[%a%d][%a%d '%-]*$")
end

local function itemQuantity(label)
    return tonumber(label:match("^%s*(%d+)%s")) or 1
end

function packs.keyword(label)
    local name = clean(label)
    if name:match("%f[%a]knapsacks?$") then return "knapsack" end
    if name:match("%f[%a]wicker%f[%A]")
        and (name:match("%f[%a]packs?$") or name:match("%f[%a]backpacks?$")) then
        return "wicker"
    end
    if name:match("%f[%a]backpacks?$") then return "backpack" end
end

local function ordinaryLoot(name)
    return valid(name) and not (name:match("%f[%a]backpacks?%f[%A]") or name:match("%f[%a]packs?$")
        or name:match("deposit[%s%-]box") or name:match("%f[%a]broken%f[%A]")
        or name:match("%f[%a]ruined%f[%A]") or name:match("%f[%a]coins?$"))
end

function packs.allowed(name)
    return ordinaryLoot(name) and not packs.keyword(name)
end

-- Number each visible copy, but persist one combined baseline per name.
-- If a matching copy cannot be inspected, skip the whole set.
function packs.list(rows)
    local out, seen, ordinals = {}, {}, {}
    for _,row in ipairs(rows) do
        local name, count = clean(row.name), row.quantity or 1
        local keyword = packs.keyword(name)
        if keyword then
            if count ~= 1 or name:match("s$") then return {} end
            -- A wicker backpack also matches the ordinary backpack noun.
            local words = {keyword}
            if keyword == "wicker" and name:match("%f[%a]backpack$") then words[2] = "backpack" end
            for _,word in ipairs(words) do ordinals[word] = (ordinals[word] or 0) + 1 end
            local index = ordinals[keyword]
            seen[name] = (seen[name] or 0) + 1
            if valid(name) and not row.equipped and row.carried ~= false and not row.broken and not row.locked
                and (row.packOpen or row.state == "open") then
                out[#out+1] = {name=name, selector=index==1 and keyword or index.." "..keyword}
            end
        end
    end
    for _,row in ipairs(out) do seen[row.name] = seen[row.name]-1 end
    for i=#out,1,-1 do if seen[out[i].name] ~= 0 then table.remove(out,i) end end
    local counts = {}
    for _,job in ipairs(out) do counts[job.name] = (counts[job.name] or 0)+1 end
    for _,job in ipairs(out) do job.copies = counts[job.name] end
    return out
end

-- Accept only complete container replies. In particular, an unrelated
-- look or a prompt cannot finish a wrapped list.
function packs.contents(job, line)
    local s = line:lower():match("^%s*(.-)%s*$")
    if not job.text then
        if s == "there is nothing inside that." then return {}, {} end
        local label, first = s:match("^inside (.-) you see%s*(.*)$")
        if not label then return end
        if clean(label) ~= job.name then return false end
        job.text = first
    else
        if s:match("^you ") or s:match("^inside .+ you see") then return false end
        job.text = job.text .. " " .. s
    end
    if #job.text > 8192 or job.text:find("[^%a%d ,.'%-]") then return false end
    if not job.text:match("%.$") then return end
    local text = job.text:sub(1,-2):gsub("%s+"," "):gsub(",? and (an? )",", %1")
        :gsub(",? and (some )",", %1"):gsub(",? and (%d+ )",", %1")
    local items, ordered = {}, {}
    for part in text:gmatch("[^,]+") do
        local name = clean(part)
        local count = itemQuantity(part)
        if not valid(name) or count < 1 or count > 99999 then return false end
        items[name] = (items[name] or 0) + count
        ordered[#ordered+1] = {name=name, quantity=count}
    end
    if not next(items) then return false end
    return items, ordered
end

function packs.load(player)
    if type(player) ~= "string" or not player:match("^[a-zA-Z][a-zA-Z'%-]*$") then return end
    local key = player:lower()
    local path = getMudletHomeDir().."/DragonGateCoreData/hunt-backpacks-"..key..".tsv"
    local self = setmetatable({path=path, key=key, data={}}, record)
    local file = io.open(path,"rb")
    if not file then
        if lfs and lfs.attributes(path,"mode")=="file" then return end
        return self
    end
    local text = file:read(512000)
    file:close()
    if not text or #text >= 512000 or text:sub(-1) ~= "\n" then return end
    local current, total, finished
    for line in text:gmatch("([^\n]*)\n") do
        if finished then return end
        if not total then
            if line ~= "HUNT1\t"..key then return end
            total = 0
        elseif line == "END\t"..total then
            finished = true
        else
            local bag, copies = line:match("^P\t([^\t]+)\t(%d+)$")
            if bag then
                if not valid(bag) or self.data[bag] or tonumber(copies)<1 or tonumber(copies)>25 then return end
                current = {base={}, loot={}, copies=tonumber(copies)}
                self.data[bag] = current
            else
                local field,name,n = line:match("^(%a+)\t([^\t]+)\t(%d+)$")
                if not current or not valid(name) or (field~="base" and field~="loot")
                    or current.base[name] or current.loot[name] or tonumber(n)<1
                    or tonumber(n)>99999 or (field=="loot" and not ordinaryLoot(name)) then return end
                if field=="loot" and packs.keyword(name) then field = "base" end
                current[field][name] = tonumber(n)
            end
            total = total+1
        end
    end
    if finished then return self end
end

function record:save()
    local lines = {"HUNT1\t"..self.key}
    for bag,info in pairs(self.data) do
        lines[#lines+1] = "P\t"..bag.."\t"..info.copies
        for _,field in ipairs({"base","loot"}) do
            local items = info[field]
            for name,n in pairs(items) do lines[#lines+1] = field.."\t"..name.."\t"..n end
        end
    end
    lines[#lines+1] = "END\t"..(#lines-1)
    if lfs then lfs.mkdir(getMudletHomeDir().."/DragonGateCoreData") end
    local f = io.open(self.path..".tmp","wb")
    if not f then return false end
    local wrote = f:write(table.concat(lines,"\n"),"\n")
    if not f:close() or not wrote then return false end
    return os.rename(self.path..".tmp",self.path)
end

function record:pending()
    for _,p in pairs(self.data) do if next(p.loot) then return true end end
    return false
end

function packs.merge(group,job,contents)
    group[job.name] = group[job.name] or {}
    local counts = group[job.name]
    for name,n in pairs(contents) do counts[name] = (counts[name] or 0)+n end
end

function packs.count(contents, name)
    local count = contents[name] or 0
    if not name:match("s$") then count = count + (contents[name.."s"] or 0) end
    return count
end

local function snapshot(self, bag, contents, copies)
    local old = self.data[bag]
    copies = copies or 1
    if old and next(old.loot) and old.copies ~= copies then return false end
    local nextBag = {base={}, loot={}, copies=copies}
    local restored = {}
    for name,count in pairs(old and old.loot or {}) do
        if packs.count(contents,name)==count and not old.base[name] and not old.base[name.."s"] then
            nextBag.loot[name] = count
            restored[name] = true
            if not name:match("s$") and contents[name.."s"] then restored[name.."s"] = true end
        end
    end
    for name,n in pairs(contents) do
        if not restored[name] then nextBag.base[name] = n end
    end
    -- When resuming a hunt retain protection for original gear currently
    -- readied or temporarily moved outside the backpack.
    if old and next(nextBag.loot) then
        for name,count in pairs(old.base) do nextBag.base[name] = nextBag.base[name] or count end
    end
    return nextBag
end

function record:snapshot(bag, contents, copies)
    local nextBag = snapshot(self, bag, contents, copies)
    if not nextBag then return false end
    self.data[bag] = nextBag
    return self:save()
end

-- Keep HUNT1 readable by earlier clients. This reserved name cannot be
-- selected by list(), which only returns names ending in "backpack".
local carried = "starting inventory"
local incomplete = "inventory check pending"
local turning = "grindturning inventory"

function record:fromTurning()
    return self.data[turning] ~= nil
end

-- A canceled scan must never silently authorize an ordinary loose sale.
function record:beginCheck()
    self.data[incomplete] = {base={},loot={},copies=1}
    return self:save()
end

function record:checking()
    return self.data[incomplete] ~= nil
end

function record:personal()
    if not self.data[carried] then return end
    local names = {}
    for _,info in pairs(self.data) do
        for name in pairs(info.base) do names[name] = true end
    end
    return names
end

-- Rebuild the complete set in memory first. Physical ordinals are useful
-- within a scan but can change after a transfer. Never use them as IDs.
function record:beginRun(rows, inspections, source, packLoose)
    local jobs, expected = packs.list(rows), 0
    local initial, combined, copies = {}, {}, {}
    for _,row in ipairs(rows) do
        local name = clean(row.name)
        if not valid(name) then return false end
        if not packLoose or row.equipped or not packs.allowed(name) then
            initial[name] = (initial[name] or 0) + (row.quantity or 1)
        end
        if packs.keyword(name) then expected = expected + (row.quantity or 1) end
    end
    if #jobs == 0 or expected ~= #jobs then return false end
    for _,job in ipairs(jobs) do
        local check = inspections[job.selector]
        if not check or check.name ~= job.name or not check.items then return false end
        packs.merge(combined,job,check.items)
        copies[job.name] = job.copies
    end
    local data = {[carried]={base=initial, loot={}, copies=1}}
    if source == "grindturning" then
        data[turning] = {base={}, loot={}, copies=1}
    end
    for name,old in pairs(self.data) do
        if next(old.loot) and copies[name] ~= old.copies then return false end
    end
    for name,contents in pairs(combined) do
        local info = snapshot(self,name,contents,copies[name])
        if not info then return false end
        data[name] = info
    end
    -- Identical names in another pack or loose inventory revoke eligibility.
    local personal = record.personal({data=data})
    for _,info in pairs(data) do
        for name in pairs(info.loot) do
            if personal[name] or personal[name.."s"] then
                info.base[name] = info.loot[name]
                info.loot[name] = nil
            end
        end
    end
    local previous = self.data
    self.data = data
    if self:save() then return true end
    self.data = previous
    return false
end

function record:canStore(bag, name, repeated)
    if not self.data[bag] or not packs.allowed(name) then return false end
    for _,p in pairs(self.data) do
        if p.base[name] or p.base[name.."s"] or (p.loot[name] and not repeated) then return false end
    end
    return true
end

-- A manual withdrawal revokes the sale permission, even if an identical
-- item is subsequently returned to the same pack.
function record:manualRemoval(line)
    local item, outer = line:lower():match("^you remove (.-) from your (.+)%.$")
    if not item then return end
    local pack, name = self.data[clean(outer)],clean(item)
    if pack and pack.loot[name] then
        pack.loot[name],pack.base[name] = nil,pack.loot[name]
        return self:save()
    end
end

function record:transfer(job, line, take)
    local item, outer
    if take then item,outer = line:lower():match("^you remove (.-) from your (.+)%.$")
    else item,outer = line:lower():match("^you place (.-) within your (.+)%.$") end
    if not item then return end
    local pack = self.data[job.name]
    if not pack or (job.copies and job.copies~=pack.copies) or clean(outer) ~= job.name or clean(item) ~= job.item
        or itemQuantity(item) ~= 1 or item:match("%f[%a]broken%f[%A]") then return false end
    if take then
        if not pack.loot[job.item] or pack.base[job.item] then return false end
        local remaining = pack.loot[job.item] - 1
        pack.loot[job.item] = remaining > 0 and remaining or nil
    else
        if not self:canStore(job.name,job.item,job.starting or job.repeated) then return false end
        pack.loot[job.item] = (pack.loot[job.item] or 0) + 1
    end
    return self:save() or false
end
return packs
