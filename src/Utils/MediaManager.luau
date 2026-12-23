--[[
    AcrylicUI - Media Manager

    Resolves asset sources (rbxassetid, numeric IDs, HTTP URLs) into
    usable rbxassetid:// strings with disk-based caching.
]]

local Services = require(script.Parent.Services)

local MediaManager = {}

local function safeGet(name: string): (...any) -> ...any?
    local sources = {}

    local ok, env = pcall(function()
        local genv = (_G :: any).getgenv
        if type(genv) == "function" then
            return genv()
        end
        return nil
    end)
    if ok and type(env) == "table" then
        table.insert(sources, env)
    end

    ok, env = pcall(function()
        if type(getfenv) == "function" then
            return getfenv(0)
        end
        return nil
    end)
    if ok and type(env) == "table" then
        table.insert(sources, env)
    end

    table.insert(sources, _G)

    for _, src in ipairs(sources) do
        local getOk, fn = pcall(function()
            return src[name]
        end)
        if getOk and type(fn) == "function" then
            return fn
        end
    end

    return nil
end

local writeFile = safeGet("writefile")
local readFile = safeGet("readfile")
local isFile = safeGet("isfile")
local makeFolder = safeGet("makefolder")
local isFolder = safeGet("isfolder")
local getCustomAsset = safeGet("getcustomasset") or safeGet("getsynasset")

local HttpService = Services.HttpService

local ASSET_PREFIX = "rbxasset://"
local RBXASSET_PREFIX = "rbxassetid://"
local DEFAULT_CACHE_FOLDER = "AcrylicMediaCache"
local VALID_IMAGE_EXTENSIONS = {
    png = true,
    jpg = true,
    jpeg = true,
    webp = true,
    gif = true,
}

MediaManager._cacheFolder = DEFAULT_CACHE_FOLDER
MediaManager._mapCache = nil

local function getExecutorEnv(): { [string]: any }?
    local genv = if type(_G) == "table" then rawget(_G, "getgenv") else nil
    if type(genv) == "function" then
        local ok, env = pcall(genv)
        if ok and type(env) == "table" then
            return env
        end
    end

    if type(_G) == "table" then
        return _G
    end

    return nil
end

local function isHtmlResponse(body: string): boolean
    if #body < 16 then
        return false
    end
    local peek = body:sub(1, 15):lower()
    return peek:find("<!doctype") ~= nil or peek:find("<html") ~= nil
end

local function isValidImageBody(body: any): boolean
    return type(body) == "string" and #body >= 128 and not isHtmlResponse(body)
end

local function fetchUrl(url: string): string?
    local okGet, httpGet = pcall(function()
        return game["HttpGet"]
    end)
    if okGet and type(httpGet) == "function" then
        local ok, body = pcall(httpGet, game, url, true)
        if ok and isValidImageBody(body) then
            return body
        end
    end

    local env = getExecutorEnv()
    if env then
        local request = env.request or env.http_request
        if type(request) ~= "function" and type(env.syn) == "table" then
            request = env.syn.request
        end
        if type(request) ~= "function" and type(env.http) == "table" then
            request = env.http.request
        end

        if type(request) == "function" then
            local ok, response = pcall(request, {
                Url = url,
                Method = "GET",
                Headers = { ["User-Agent"] = "Roblox/WinInet" },
            })
            if ok then
                local body = if type(response) == "table" then response.Body else response
                if isValidImageBody(body) then
                    return body
                end
            end
        end
    end

    local ok, body = pcall(function()
        return HttpService:GetAsync(url, true)
    end)
    if ok and isValidImageBody(body) then
        return body
    end

    return nil
end

local function randomFileName(ext: string): string
    local chars = "abcdefghijklmnopqrstuvwxyz0123456789"
    local parts = {}
    for i = 1, 12 do
        local idx = math.random(1, #chars)
        parts[i] = chars:sub(idx, idx)
    end
    return table.concat(parts) .. "." .. ext
end

local function extractExtension(url: string): string
    local cleanPath = url:match("^[^?#]+") or url
    local ext = cleanPath:match("%.([^%.%/]+)$")
    if ext then
        ext = ext:lower()
    end
    return ext or "png"
end

local function ensureCacheDir()
    if not makeFolder or not isFolder then
        return
    end
    if not isFolder(MediaManager._cacheFolder) then
        makeFolder(MediaManager._cacheFolder)
    end
end

local function getMapPath(): string
    return MediaManager._cacheFolder .. "/_image_map.json"
end

local function loadMap(): { [string]: string }
    if MediaManager._mapCache then
        return MediaManager._mapCache
    end

    MediaManager._mapCache = {}
    if isFile and readFile then
        local mapPath = getMapPath()
        if isFile(mapPath) then
            local ok, data = pcall(function()
                return readFile(mapPath)
            end)
            if ok and type(data) == "string" then
                local decodeOk, decoded = pcall(HttpService.JSONDecode, HttpService, data)
                if decodeOk and type(decoded) == "table" then
                    MediaManager._mapCache = decoded
                end
            end
        end
    end

    return MediaManager._mapCache
end

local function saveMap(map: { [string]: string })
    MediaManager._mapCache = map
    if not (writeFile and HttpService) then
        return
    end
    local ok, encoded = pcall(HttpService.JSONEncode, HttpService, map)
    if ok and type(encoded) == "string" then
        pcall(writeFile, getMapPath(), encoded)
    end
end

local function hashString(input: string): string
    local h1 = 2166136261
    local h2 = 33554467
    for i = 1, #input do
        local b = string.byte(input, i)
        h1 = bit32.bxor(h1, b)
        h1 = (h1 * 16777619) % 4294967296
        h2 = bit32.bxor(h2, b)
        h2 = (h2 * 2654435761) % 4294967296
    end
    return string.format("%08x%08x", h1, h2)
end

local function makeCacheKey(url: string): string
    return tostring(#url) .. "_" .. hashString(url)
end

local function normalizeAssetId(value: any): string?
    if type(value) == "number" then
        return RBXASSET_PREFIX .. tostring(value)
    end

    if type(value) ~= "string" then
        return nil
    end

    if value:sub(1, #RBXASSET_PREFIX) == RBXASSET_PREFIX then
        return value
    end

    if value:sub(1, #ASSET_PREFIX) == ASSET_PREFIX then
        return value
    end

    if value:match("^%d+$") then
        return RBXASSET_PREFIX .. value
    end

    return nil
end

function MediaManager:SetCacheFolder(name: string)
    self._cacheFolder = name or DEFAULT_CACHE_FOLDER
    self._mapCache = nil
end

function MediaManager:Image(source: string): string
    if type(source) ~= "string" or source == "" then
        return ""
    end

    local normalized = normalizeAssetId(source)
    if normalized then
        return normalized
    end

    if not source:match("^https?://") then
        return ""
    end

    if not (writeFile and isFile and getCustomAsset) then
        warn(
            string.format(
                "[AcrylicUI MediaManager] Missing executor APIs (writefile=%s, isfile=%s, getcustomasset=%s)",
                tostring(writeFile ~= nil),
                tostring(isFile ~= nil),
                tostring(getCustomAsset ~= nil)
            )
        )
        return ""
    end

    ensureCacheDir()

    local map = loadMap()
    local key = makeCacheKey(source)

    if map[key] then
        local cachedPath = self._cacheFolder .. "/" .. map[key]
        if isFile(cachedPath) then
            local ok, assetId = pcall(getCustomAsset, cachedPath)
            if ok and type(assetId) == "string" and assetId ~= "" then
                return assetId
            end
        end
        map[key] = nil
    end

    local ext = extractExtension(source)
    if not VALID_IMAGE_EXTENSIONS[ext] then
        ext = "png"
    end

    local body = fetchUrl(source)
    if not body then
        warn("[AcrylicUI MediaManager] Failed to download image: " .. source)
        return ""
    end

    local fileName = randomFileName(ext)
    local filePath = self._cacheFolder .. "/" .. fileName

    local writeOk, writeErr = pcall(writeFile, filePath, body)
    if not writeOk or not isFile(filePath) then
        warn("[AcrylicUI MediaManager] Failed to write cached image: " .. tostring(writeErr))
        return ""
    end

    local assetOk, assetId = pcall(getCustomAsset, filePath)
    if not assetOk or type(assetId) ~= "string" or assetId == "" then
        warn("[AcrylicUI MediaManager] getcustomasset failed: " .. tostring(assetId))
        return ""
    end

    map[key] = fileName
    saveMap(map)

    return assetId
end

function MediaManager:ClearCache()
    local delfile = safeGet("delfile")
    if not (isFile and delfile) then
        self._mapCache = nil
        return
    end

    local map = loadMap()
    for _, fileName in pairs(map) do
        if type(fileName) == "string" and fileName ~= "" then
            local filePath = self._cacheFolder .. "/" .. fileName
            if isFile(filePath) then
                pcall(delfile, filePath)
            end
        end
    end

    self._mapCache = nil
    local mapPath = getMapPath()
    if isFile(mapPath) then
        pcall(delfile, mapPath)
    end
end

return MediaManager
