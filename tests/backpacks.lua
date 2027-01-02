-- Run with a temporary profile directory. Never connect to a player.
local packs = assert(loadfile("src/HuntPacks.lua"))()
function getMudletHomeDir() return assert(arg[1]) end
local function read() return assert(packs.load("Tester")) end
local bag = "large leather backpack"
local rows = {{name="light leather buckler",equipped=true},
    {name="open ribbon tied satin clerical bag",equipped=true}}
for i=1,5 do rows[#rows+1]={name=bag,state="open"} end
local inspections = {}
for _,job in ipairs(packs.list(rows)) do
    local first = job.selector=="backpack"
    job.items = assert(packs.contents(job, first and
        "Inside the open large leather backpack you see a leather mail, a light forest green steelwood brigandine, an usilus sprig, and a simple wooden boomerang."
        or "There is nothing inside that."))
    inspections[job.selector]=job
end
assert(read():beginCheck())
assert(read():beginRun(rows,inspections))
local book = read()
assert(book.data[bag].copies==5 and not book:checking())
assert(book:personal()["ribbon tied satin clerical bag"])
assert(book:personal()["light forest green steelwood brigandine"])
assert(not book:canStore(bag,"leather mail"))
local job = {name=bag,item="mining pick",copies=5}
assert(book:transfer(job,"You place the mining pick within your open large leather backpack.",false))
assert(read():beginCheck())
assert(not read():beginRun({rows[3]},inspections))
assert(read():checking() and read():pending())
local last=inspections["5 backpack"]
inspections["5 backpack"]=nil
assert(not read():beginRun(rows,inspections))
assert(read():pending() and read():checking())
inspections["5 backpack"]=last
last.items[job.item]=1
assert(read():beginRun(rows,inspections))
assert(read():pending() and not read():checking())
inspections["3 backpack"].items[job.item]=1
assert(read():beginRun(rows,inspections))
assert(not read():pending() and read():personal()[job.item])
assert(not packs.load("Other"):personal())
print("PASS: complete five-copy record, interrupted check, recovery and duplicate protection")
