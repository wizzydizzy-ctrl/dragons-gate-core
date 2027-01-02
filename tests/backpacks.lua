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
if packs.keyword then
    local mixed = {
        {name="small woven wicker backpack",state="open"},
        {name="small leather knapsack",state="open"},
        {name="large leather backpack",state="open"},
        {name="large woven wicker backpack",state="open"},
        {name="large leather knapsack",state="open"},
    }
    local jobs, scan = packs.list(mixed), {}
    local expected = {"wicker","knapsack","2 backpack","2 wicker","2 knapsack"}
    for i,job in ipairs(jobs) do
        assert(job.selector==expected[i],job.selector)
        job.items = {}
        scan[job.selector] = job
    end
    assert(#jobs==5 and read():beginRun(mixed,scan,"grindturning"))
    assert(read():personal()["small woven wicker backpack"])
    assert(not packs.allowed("small leather knapsack"))
    local ledger = read()
    local job = {name="large leather knapsack",item="mining pick",copies=1}
    assert(ledger:transfer(job,"You place the mining pick within your open large leather knapsack.",false))
    assert(read():manualRemoval("You remove the mining pick from your open large leather knapsack."))
    assert(not read():pending() and read():personal()["mining pick"])
    print("PASS: mixed pack keywords, numbering and revocation on manual withdrawal")
end
print("PASS: complete five-copy record, interrupted check, recovery and duplicate protection")
