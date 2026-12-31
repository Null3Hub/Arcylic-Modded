--[[
    Acrylic UI Library
    Services Module - Centralized service management

    @author Acrylic Team
    @version 2.0.0
    @license MIT
]]

local function safeGet(name: string): any?
    local sources = {}

    if type(_G) == "table" then
        local getgenv = rawget(_G, "getgenv")
        if type(getgenv) == "function" then
            local ok, env = pcall(getgenv)
            if ok and type(env) == "table" then
                table.insert(sources, env)
            end
        end
    end

    local ok, env = pcall(function()
        if type(getfenv) == "function" then
            return getfenv()
        end
        return nil
    end)
    if ok and type(env) == "table" then
        table.insert(sources, env)
    end

    table.insert(sources, _G)

    for _, source in ipairs(sources) do
        if type(source) == "table" then
            local value = rawget(source, name)
            if value ~= nil then
                return value
            end
        end
    end

    return nil
end

local cloneref = safeGet("cloneref")
if type(cloneref) ~= "function" then
    cloneref = function(s)
        return s
    end
end

-- Executor GUI protection fallback order: protect_gui or protectgui or syn.protect_gui.
local ProtectGui = safeGet("protect_gui") or safeGet("protectgui")
local synEnv = safeGet("syn")
if type(ProtectGui) ~= "function" and type(synEnv) == "table" then
    ProtectGui = synEnv.protect_gui
end
if type(ProtectGui) ~= "function" then
    ProtectGui = function(s)
        return s
    end
end

local SetHiddenProperty = safeGet("sethiddenproperty") or safeGet("set_hidden_property")

local Services = {
    TweenService = cloneref(game:GetService("TweenService")),
    UserInputService = cloneref(game:GetService("UserInputService")),
    Players = cloneref(game:GetService("Players")),
    Lighting = cloneref(game:GetService("Lighting")),
    RunService = cloneref(game:GetService("RunService")),
    GuiService = cloneref(game:GetService("GuiService")),
    HttpService = cloneref(game:GetService("HttpService")),
    TextService = cloneref(game:GetService("TextService")),
}

local function getSafeParent(): Instance?
    local okCore, coreGui = pcall(function()
        local service = cloneref(game:GetService("CoreGui"))
        local _ = service:FindFirstChild("")
        return service
    end)

    for _, fnName in ipairs({ "gethui", "get_hidden_gui" }) do
        local getter = safeGet(fnName)
        if type(getter) == "function" then
            local ok, res = pcall(getter)
            if ok and typeof(res) == "Instance" then
                local nestedInScreenGui = res:IsA("ScreenGui")
                    or res:FindFirstAncestorOfClass("ScreenGui") ~= nil
                if not nestedInScreenGui or not (okCore and typeof(coreGui) == "Instance") then
                    return res
                end
            end
        end
    end

    if okCore and typeof(coreGui) == "Instance" then
        return coreGui
    end

    local localPlayer = Services.Players.LocalPlayer
    if localPlayer then
        return localPlayer:WaitForChild("PlayerGui")
    end

    return nil
end

Services.Protection = {
    cloneref = cloneref,
    ProtectGui = ProtectGui,
    GetSafeParent = getSafeParent,
    SetHiddenProperty = SetHiddenProperty,
}

return Services
