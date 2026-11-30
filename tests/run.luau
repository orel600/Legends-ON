--!nocheck
-- Runs every spec in tests/specs and exits 1 if any test fails. Usage (project folder): lune run tests/run
local fs = require("@lune/fs")
local process = require("@lune/process")
local T = require("./harness")

local files = {}
for _, entry in fs.readDir("tests/specs") do
	if string.match(entry, "%.spec%.luau$") then
		table.insert(files, entry)
	end
end
table.sort(files)

for _, file in files do
	local ok, err = pcall(function()
		local spec = require(`./specs/{string.gsub(file, "%.luau$", "")}`)
		spec(T)
	end)
	if not ok then
		T.results.failed += 1
		table.insert(T.results.failures, `{file} crashed\n    {err}`)
	end
end

for _, failure in T.results.failures do
	print(`FAIL {failure}`)
end
print(`{T.results.passed} passed, {T.results.failed} failed`)
process.exit(if T.results.failed > 0 then 1 else 0)
