--!strict
--[[
	luxyX - Core/ConfigManager.luau
	Multi-profile JSON configuration manager with Auto-Load support.
	Uses executor filesystem APIs (makefolder/writefile/readfile/listfiles/delfile)
	with seamless in-memory fallback when running inside Roblox Studio.
]]

local ConfigManager = {}

local activeFolder = "luxyX"
local memoryProfiles: { [string]: string } = {}
local memoryAutoLoad: string? = nil

local function getEnvFunc(name: string): ((...any) -> ...any)?
	local env = (getfenv :: any)()
	if type(env) == "table" and type(env[name]) == "function" then
		return env[name]
	end
	if type(_G) == "table" and type((_G :: any)[name]) == "function" then
		return (_G :: any)[name]
	end
	return nil
end

local function hasFileSystem(): boolean
	return getEnvFunc("writefile") ~= nil and getEnvFunc("readfile") ~= nil
end

local function sanitizeName(raw: string?): string
	local trimmed = tostring(raw or ""):match("^%s*(.-)%s*$") or ""
	local cleaned = trimmed:gsub("[^%w%-%_ ]", ""):gsub("%s+", " ")
	return cleaned:match("^%s*(.-)%s*$") or ""
end

local function getConfigsDir(folderOverride: string?): (string, string)
	local base = if folderOverride and folderOverride ~= "" then folderOverride else activeFolder
	return base, base .. "/configs"
end

local function ensureDir(folderPath: string)
	local isfolderFn = getEnvFunc("isfolder")
	local makefolderFn = getEnvFunc("makefolder")
	if not makefolderFn then
		return
	end
	local exists = false
	if isfolderFn then
		local ok, res = pcall(isfolderFn, folderPath)
		exists = ok and res == true
	end
	if not exists then
		pcall(makefolderFn, folderPath)
	end
end

local function ensureConfigDirs(folderOverride: string?): string
	local base, cfgDir = getConfigsDir(folderOverride)
	if hasFileSystem() then
		ensureDir(base)
		ensureDir(cfgDir)
	end
	return cfgDir
end

local function getProfilePath(name: string, folderOverride: string?): string
	local _, cfgDir = getConfigsDir(folderOverride)
	return string.format("%s/%s.json", cfgDir, name)
end

local function getAutoLoadPath(folderOverride: string?): string
	local _, cfgDir = getConfigsDir(folderOverride)
	return cfgDir .. "/_autoload.txt"
end

function ConfigManager.SetFolder(folder: string)
	if type(folder) == "string" and folder ~= "" then
		activeFolder = folder
	end
end

function ConfigManager.GetFolder(): string
	return activeFolder
end

function ConfigManager.SanitizeName(name: string?): string
	return sanitizeName(name)
end

function ConfigManager.Save(library: any, name: string, folderOverride: string?): (boolean, string?)
	local clean = sanitizeName(name)
	if clean == "" then
		return false, "Please enter a valid profile name."
	end

	local okExport, json = pcall(function()
		return library:ExportConfig()
	end)
	if not okExport or type(json) ~= "string" then
		return false, "Failed to serialize configuration."
	end

	memoryProfiles[clean] = json

	if hasFileSystem() then
		ensureConfigDirs(folderOverride)
		local writefileFn = getEnvFunc("writefile")
		if writefileFn then
			local okWrite, err = pcall(writefileFn, getProfilePath(clean, folderOverride), json)
			if not okWrite then
				return false, "File write error: " .. tostring(err)
			end
		end
	end

	return true, clean
end

function ConfigManager.Load(library: any, name: string, silent: boolean?, folderOverride: string?): (boolean, string?)
	local clean = sanitizeName(name)
	if clean == "" then
		return false, "Please select a profile to load."
	end

	local content: string? = nil

	if hasFileSystem() then
		local isfileFn = getEnvFunc("isfile")
		local readfileFn = getEnvFunc("readfile")
		local path = getProfilePath(clean, folderOverride)
		local exists = true
		if isfileFn then
			local okCheck, res = pcall(isfileFn, path)
			exists = okCheck and res == true
		end
		if exists and readfileFn then
			local okRead, data = pcall(readfileFn, path)
			if okRead and type(data) == "string" and data ~= "" then
				content = data
				memoryProfiles[clean] = data
			end
		end
	end

	if not content then
		content = memoryProfiles[clean]
	end

	if not content then
		return false, string.format('Profile "%s" not found.', clean)
	end

	local ok, err = library:ImportConfig(content, silent)
	if not ok then
		return false, err or "Invalid configuration data."
	end

	return true, clean
end

function ConfigManager.Delete(name: string, folderOverride: string?): (boolean, string?)
	local clean = sanitizeName(name)
	if clean == "" then
		return false, "Please select a profile to delete."
	end

	memoryProfiles[clean] = nil

	if hasFileSystem() then
		local delfileFn = getEnvFunc("delfile")
		local isfileFn = getEnvFunc("isfile")
		local path = getProfilePath(clean, folderOverride)
		if delfileFn then
			local exists = true
			if isfileFn then
				local okCheck, res = pcall(isfileFn, path)
				exists = okCheck and res == true
			end
			if exists then
				pcall(delfileFn, path)
			end
		end
	end

	if ConfigManager.GetAutoLoad(folderOverride) == clean then
		ConfigManager.SetAutoLoad(nil, folderOverride)
	end

	return true, clean
end

function ConfigManager.List(folderOverride: string?): { string }
	local seen: { [string]: boolean } = {}
	local list: { string } = {}

	if hasFileSystem() then
		local listfilesFn = getEnvFunc("listfiles")
		if listfilesFn then
			local cfgDir = ensureConfigDirs(folderOverride)
			local okList, files = pcall(listfilesFn, cfgDir)
			if okList and type(files) == "table" then
				for _, fullPath in ipairs(files) do
					local fileName = tostring(fullPath):match("([^/\\]+)$")
					if fileName then
						local base = fileName:match("^(.+)%.json$")
						if base and base ~= "" and not seen[base] then
							seen[base] = true
							table.insert(list, base)
						end
					end
				end
			end
		end
	end

	for name in pairs(memoryProfiles) do
		if not seen[name] then
			seen[name] = true
			table.insert(list, name)
		end
	end

	table.sort(list)
	return list
end

function ConfigManager.SetAutoLoad(name: string?, folderOverride: string?): (boolean, string?)
	local clean = sanitizeName(name)
	if clean == "" then
		memoryAutoLoad = nil
		if hasFileSystem() then
			local delfileFn = getEnvFunc("delfile")
			local isfileFn = getEnvFunc("isfile")
			local path = getAutoLoadPath(folderOverride)
			if delfileFn then
				local exists = true
				if isfileFn then
					local okCheck, res = pcall(isfileFn, path)
					exists = okCheck and res == true
				end
				if exists then
					pcall(delfileFn, path)
				end
			end
		end
		return true, nil
	end

	memoryAutoLoad = clean
	if hasFileSystem() then
		ensureConfigDirs(folderOverride)
		local writefileFn = getEnvFunc("writefile")
		if writefileFn then
			pcall(writefileFn, getAutoLoadPath(folderOverride), clean)
		end
	end

	return true, clean
end

function ConfigManager.GetAutoLoad(folderOverride: string?): string?
	if hasFileSystem() then
		local isfileFn = getEnvFunc("isfile")
		local readfileFn = getEnvFunc("readfile")
		local path = getAutoLoadPath(folderOverride)
		local exists = true
		if isfileFn then
			local okCheck, res = pcall(isfileFn, path)
			exists = okCheck and res == true
		end
		if exists and readfileFn then
			local okRead, content = pcall(readfileFn, path)
			if okRead and type(content) == "string" then
				local clean = sanitizeName(content)
				if clean ~= "" then
					memoryAutoLoad = clean
					return clean
				end
			end
		end
	end

	return memoryAutoLoad
end

function ConfigManager.LoadAuto(library: any, silent: boolean?, folderOverride: string?): (boolean, string?)
	local autoName = ConfigManager.GetAutoLoad(folderOverride)
	if not autoName or autoName == "" then
		return false, nil
	end
	return ConfigManager.Load(library, autoName, silent, folderOverride)
end

return ConfigManager
