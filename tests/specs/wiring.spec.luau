--!nocheck
-- Static checks over all game code: every remote name used is registered in NetworkConfig, and every
-- require(...) of a project module points at a file that exists. Both fail only at runtime in Roblox.
local fs = require("@lune/fs")

local function walk(dir: string, out: { string })
	for _, name in fs.readDir(dir) do
		local path = `{dir}/{name}`
		if fs.isDir(path) then
			walk(path, out)
		elseif string.match(name, "%.luau?$") then
			table.insert(out, path)
		end
	end
	return out
end

local ROOTS = {
	["ReplicatedStorage.Shared"] = "src/shared",
	["ServerScriptService.Server"] = "src/server",
}

local function exists(path: string): boolean
	for _, candidate in { `{path}.luau`, `{path}.lua`, `{path}/init.luau`, `{path}/init.lua` } do
		if fs.isFile(candidate) then
			return true
		end
	end
	return fs.isDir(path)
end

-- The folder `script` stands for in `file` (an init file is its folder).
local function scriptPath(file: string): string
	local base = string.gsub(file, "%.luau?$", "")
	base = string.gsub(base, "%.server$", "")
	base = string.gsub(base, "%.client$", "")
	if string.match(base, "/init$") then
		base = string.sub(base, 1, -6)
	end
	return base
end

local function parent(path: string): string
	return string.match(path, "^(.*)/[^/]+$") or ""
end

return function(T)
	local files = walk("src", {})
	local NetworkConfig = T.require("src/shared/Config/NetworkConfig")

	T.describe("remote names", function()
		local patterns = {
			'Remotes%.onEvent%(%s*"([%w_]+)"',
			'Remotes%.onInvoke%(%s*"([%w_]+)"',
			'Remotes%.fireClient%(%s*"([%w_]+)"',
			'Remotes%.fireAll%(%s*"([%w_]+)"',
			'Net%.getEvent%(%s*"([%w_]+)"',
			'Net%.getFunction%(%s*"([%w_]+)"',
		}
		T.it("every remote used in code is in NetworkConfig.Remotes", function()
			local missing = {}
			for _, file in files do
				local source = fs.readFile(file)
				for _, pattern in patterns do
					for name in string.gmatch(source, pattern) do
						if NetworkConfig.Remotes[name] == nil then
							table.insert(missing, `{file}: "{name}"`)
						end
					end
				end
			end
			if #missing > 0 then
				T.fail(table.concat(missing, "\n    "))
			end
		end)
	end)

	-- The project file a require target points at (nil = not a project module, or a folder).
	local function targetFile(file: string, target: string): string?
		local path: string? = nil
		local rest = target
		if string.match(target, "^script") then
			path = scriptPath(file)
			rest = string.sub(target, 7)
		else
			for prefix, dir in ROOTS do
				if string.sub(target, 1, #prefix) == prefix then
					path = dir
					rest = string.sub(target, #prefix + 1)
				end
			end
		end
		if not path then
			return nil
		end
		for part in string.gmatch(rest, "[^%.]+") do
			path = if part == "Parent" then parent(path) else `{path}/{part}`
		end
		for _, candidate in { `{path}.luau`, `{path}.lua`, `{path}/init.luau`, `{path}/init.lua` } do
			if fs.isFile(candidate) then
				return candidate
			end
		end
		return nil
	end

	T.describe("module functions", function()
		-- Asta 3 on #175: an edit removed TouchCameraDrag.add while CombatInput still called it, and
		-- every drag frame threw "attempt to call a nil value" (no type check runs across modules).
		T.it("every Module.fn(...) called on a required project module is defined in it", function()
			local missing = {}
			local defined: { [string]: string } = {}
			for _, file in files do
				local source = fs.readFile(file)
				for name, target in string.gmatch(source, "local%s+([%w_]+)%s*=%s*require%(([%w_%.]+)%)") do
					local module = targetFile(file, target)
					if module then
						defined[module] = defined[module] or fs.readFile(module)
						local body = defined[module]
						for fn in string.gmatch(source, "%f[%w_]" .. name .. "%.([%w_]+)%s*%(") do
							local found = string.find(body, "function%s+[%w_]+[%.:]" .. fn .. "%s*%(")
								or string.find(body, "%f[%w_]" .. fn .. "%s*=")
							if not found then
								table.insert(missing, `{file}: {name}.{fn}() is not in {module}`)
							end
						end
					end
				end
			end
			if #missing > 0 then
				T.fail(table.concat(missing, "\n    "))
			end
		end)
	end)

	T.describe("module paths", function()
		T.it("every require of a project module points at a real file", function()
			local broken = {}
			for _, file in files do
				local source = fs.readFile(file)
				local base = scriptPath(file)
				for target in string.gmatch(source, "require%(([%w_%.]+)%)") do
					local path: string? = nil
					local rest = target
					if string.match(target, "^script") then
						path = base
						rest = string.sub(target, 7)
					else
						for prefix, dir in ROOTS do
							if string.sub(target, 1, #prefix) == prefix then
								path = dir
								rest = string.sub(target, #prefix + 1)
							end
						end
					end
					if path then
						for part in string.gmatch(rest, "[^%.]+") do
							path = if part == "Parent" then parent(path) else `{path}/{part}`
						end
						if not exists(path) then
							table.insert(broken, `{file}: require({target})`)
						end
					end
				end
			end
			if #broken > 0 then
				T.fail(table.concat(broken, "\n    "))
			end
		end)
	end)
end
