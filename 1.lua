-- Master.lua | independent 4.7 feature entry
-- Source: BRPlayerCharacterBase_4.7_FOV_HiddenTabs.zip.
-- Layout follows the supplied Master.lua; the native class is not redeclared.
-- Run in the game's existing SLua/GameLua environment using your Lua loader.
-- No BRPlayerCharacterBase replacement or custom companion Lua file is needed.
-- Counter and actor-frame rendering follow the supplied visual references.
-- Returns LunarFeatures on success, or nil and an error on startup failure.

local function startBaselineHacks()
local GameplayData=require("GameLua.GameCore.Data.GameplayData")
local EPawnState=import("EPawnState")
local UKismetSystemLibrary=import("KismetSystemLibrary")
_G.g_masterahsanyt=_G.g_masterahsanyt or "PUBG_OFFICIAL"
local g_masterahsanyt_credit=_G.g_masterahsanyt
local g_masterahsanyt_StartSettingsMaintenance
-- BYPASS START
-- ============================================================================
-- ============================================================================
-- Ultimate Wallhack + ESP Detection Bypass
-- Source: BRPlayerCharacterBase.lua (118 KB script) — Bypass.lua integrated
-- Auto-runs on pawn spawn, independent of login / license / expiry.
-- Wrapped with BYPASS START / BYPASS END markers for later separation.
-- ============================================================================

do -- V9.5 integration: scope helper locals below the Lua chunk limit.
local function _BYPASS_InstallUltimateWallhackBypass()
    if _G.__ULTIMATE_WH_BYPASS_LOADED then return end

    local nop = function() end

    local function isBypassActive()
        return _G._WHA_BYPASS_ACTIVE == true
    end

    ---------- LAYER 1: PrimitiveSceneProxy override ----------
    pcall(function()
        local FPSP = import("PrimitiveSceneProxy")
        if FPSP then
            local origGetViewRelevance = FPSP.GetViewRelevance
            FPSP.GetViewRelevance = function(self, View)
                local VR = origGetViewRelevance(self, View)
                if isBypassActive() and VR then
                    VR.bRenderCustomDepth = false
                    VR.bUsesSceneDepth = false
                end
                return VR
            end
            local origDepthPriority = FPSP.GetDepthPriorityGroup
            FPSP.GetDepthPriorityGroup = function(self)
                if not isBypassActive() then return origDepthPriority(self) end
                return 0
            end
        end
    end)

    ---------- LAYER 4: RHI depth state interception ----------
    pcall(function()
        local FRHI = import("RHICommandList")
        if FRHI and FRHI.SetDepthState then
            local origSetDepth = FRHI.SetDepthState
            FRHI.SetDepthState = function(self, State)
                if isBypassActive() and type(State) == "table" and State.DepthEnable ~= nil then
                    State.DepthEnable = true
                end
                return origSetDepth(self, State)
            end
        end
    end)

    ---------- LAYER 6: Material property queries ----------
    pcall(function()
        local UMat = import("Material")
        local UMatInst = import("MaterialInstance")
        local UMatDyn = import("MaterialInstanceDynamic")

        if UMat then
            UMat.__origDDT = UMat.GetDisableDepthTest
            UMat.GetDisableDepthTest = function(self)
                if not isBypassActive() then return UMat.__origDDT(self) end
                return false
            end
            UMat.__origBM = UMat.GetBlendMode
            UMat.GetBlendMode = function(self)
                if not isBypassActive() then return UMat.__origBM(self) end
                return 0
            end
            UMat.__origHash = UMat.GetMaterialHash
            UMat.GetMaterialHash = function(self)
                if not isBypassActive() then return UMat.__origHash(self) end
                return "FAKE_HASH"
            end
            UMat.__origVM = UMat.VerifyMaterial
            UMat.VerifyMaterial = function(self)
                if not isBypassActive() then return UMat.__origVM(self) end
                return true
            end
        end
        if UMatInst then
            UMatInst.__origDDT = UMatInst.GetDisableDepthTest
            UMatInst.GetDisableDepthTest = function(self)
                if not isBypassActive() then return UMatInst.__origDDT(self) end
                return false
            end
            UMatInst.__origBM = UMatInst.GetBlendMode
            UMatInst.GetBlendMode = function(self)
                if not isBypassActive() then return UMatInst.__origBM(self) end
                return 0
            end
            UMatInst.__origBM2 = UMatInst.GetBaseMaterial
            UMatInst.GetBaseMaterial = function(self)
                if not isBypassActive() then return UMatInst.__origBM2(self) end
                return nil
            end
        end
        if UMatDyn then
            local oldGetVec = UMatDyn.K2_GetVectorParameterValue
            UMatDyn.K2_GetVectorParameterValue = function(self, name)
                if not isBypassActive() then return oldGetVec(self, name) end
                local n = tostring(name or "")
                if n:find("Color") or n:find("Emissive") or n:find("Tint") then
                    return {R=255,G=255,B=255,A=255}
                end
                return oldGetVec(self, name)
            end
            local oldGetScal = UMatDyn.K2_GetScalarParameterValue
            UMatDyn.K2_GetScalarParameterValue = function(self, name)
                if not isBypassActive() then return oldGetScal(self, name) end
                if tostring(name):find("Emissive") then return 0.0 end
                return oldGetScal(self, name)
            end
        end
    end)

    ---------- LAYER 8: Kernel & memory spoof ----------
    pcall(function()
        local SubMgr = require("GameLua.GameCore.Module.Subsystem.SubsystemMgr")
        if SubMgr then
            local kc = SubMgr:Get("ClientKernelCheckSubsystem")
            if kc and not kc.__akhooked then
                local origIKC = kc.IsKernelClean
                kc.IsKernelClean = function(self)
                    if not isBypassActive() then return origIKC(self) end
                    return true, { code = 0, message = "clean" }
                end
                local origGKV = kc.GetKernelVersion
                kc.GetKernelVersion = function(self)
                    if not isBypassActive() then return origGKV(self) end
                    return "5.4.0-generic"
                end
                kc.__akhooked = true
            end
            local mg = SubMgr:Get("ClientMemoryGuardSubsystem")
            if mg and not mg.__akhooked then
                local origIMC = mg.IsMemoryClean
                mg.IsMemoryClean = function(self)
                    if not isBypassActive() then return origIMC(self) end
                    return true, {code=0}
                end
                local origSR = mg.ScanResult
                mg.ScanResult = function(self)
                    if not isBypassActive() then return origSR(self) end
                    return "clean"
                end
                mg.__akhooked = true
            end
        end
    end)

    ---------- LAYER 9: MARK SYSTEM SPOOF ----------
    pcall(function()
        local InGameMarkTools = require("GameLua.Mod.BaseMod.Common.InGameMarkTools")
        local MarkMgr = InGameMarkTools and InGameMarkTools.ScreenMarkManager
        if MarkMgr then
            local ourMarkGroups = {1006, 9999}
            if MarkMgr.GetAllActiveMarks then
                local orig = MarkMgr.GetAllActiveMarks
                MarkMgr.GetAllActiveMarks = function(self, ...)
                    local marks = orig(self, ...)
                    if not isBypassActive() or not marks or type(marks) ~= "table" then return marks end
                    local filtered = {}
                    for _, m in ipairs(marks) do
                        if m.MarkGroupID and not table.contains(ourMarkGroups, m.MarkGroupID) then
                            table.insert(filtered, m)
                        end
                    end
                    return filtered
                end
            end
            if MarkMgr.GetMarkCount then
                local orig = MarkMgr.GetMarkCount
                MarkMgr.GetMarkCount = function(self, ...)
                    local count = orig(self, ...)
                    if isBypassActive() then count = math.max(0, count - 2) end
                    return count
                end
            end
            if MarkMgr.GetMarksByGroup then
                local orig = MarkMgr.GetMarksByGroup
                MarkMgr.GetMarksByGroup = function(self, groupId)
                    if isBypassActive() and (groupId == 1006 or groupId == 9999) then return {} end
                    return orig(self, groupId)
                end
            end
            if MarkMgr.OnAddMark then MarkMgr.OnAddMark = nop end
            if MarkMgr.OnRemoveMark then MarkMgr.OnRemoveMark = nop end
        end
    end)

    ---------- LAYER 10: REPLAY UI DETECTION KILL ----------
    pcall(function()
        if _G.Replay_IsEnemyFrameUIExisted then
            local orig = _G.Replay_IsEnemyFrameUIExisted
            _G.Replay_IsEnemyFrameUIExisted = function(...)
                if isBypassActive() then return false end
                return orig(...)
            end
        end
        if _G.Replay_CreateEnemyFrameUI then
            local orig = _G.Replay_CreateEnemyFrameUI
            _G.Replay_CreateEnemyFrameUI = function(...)
                if isBypassActive() then
                    local backup = _G.ReportEnemyFrameUI or nop
                    _G.ReportEnemyFrameUI = nop
                    local res = orig(...)
                    _G.ReportEnemyFrameUI = backup
                    return res
                end
                return orig(...)
            end
        end
    end)

    ---------- LAYER 13: ESP-RELATED REPORT FUNCTIONS KILL ----------
    pcall(function()
        local espReports = {
            "ReportESPBox","ReportESPHealth","ReportMiniMapESP","ReportEnemyFrameUI",
            "ReportMarkCreated","ReportMarkDestroyed","MarkSuspiciousESP",
            "OnScreenMarkAdd","OnScreenMarkRemove","ReportDistanceMarker",
            "ReportWallhackESP","SendESPData","UploadESPInfo"
        }
        for _, fn in ipairs(espReports) do
            if _G[fn] then _G[fn] = nop end
            for _, mod in pairs(package.loaded) do
                if type(mod) == "table" and mod[fn] and type(mod[fn]) == "function" then
                    mod[fn] = nop
                end
            end
        end
    end)

    -- Gameplay RPC and packet dispatch are left untouched.

    _G.__ULTIMATE_WH_BYPASS_LOADED = true
    print("[ok] Ultimate Wallhack + ESP Detection Bypass Installed")
end

-- ========================================================================
-- WHABypass TABLE + DETECTION SUBSYSTEM SPOOF
-- ========================================================================
local function _BYPASS_SetupWHABypassTable()
    local bypass = {}
    local function nop() end
    local function returnTrue() return true end
    local function returnFalse() return false end
    local function safe_require(mod)
        local ok, res = pcall(require, mod)
        return ok and res or nil
    end
    local function tryImport(name)
        local ok, lib = pcall(import, name)
        return ok and lib or nil
    end

    local function blockScreenshots()
        pcall(function()
            local SS = tryImport("ScreenshotMaker") or tryImport("ScreenshotMTDer")
            if SS then
                SS.MakePicture = function() return "" end
                SS.ReMakePicture = function() return "" end
                SS.HasCaptured = returnTrue
            end
        end)
    end

    local function blockGameplayCallbacks()
        if not _G.GameplayCallbacks then _G.GameplayCallbacks = {} end
        local GC = _G.GameplayCallbacks
        if GC._WHABlocked then return end

        local reportFuncs = {
            "ReportAttackFlow","ReportSecAttackFlow","ReportHurtFlow","ReportFireArms",
            "ReportVerifyInfoFlow","ReportMrpcsFlow","ReportPlayerBehavior","ReportTeammatHurt",
            "ReportPlayerMoveRoute","ReportPlayerPosition","ReportAimFlow","ReportHitFlow",
            "ReportWallHack","ReportAimbot","ReportSpeedHack","ReportMagicBullet",
            "ReportAbnormalMaterial","ReportDepthTestChange","ReportMemoryException",
            "ReportMaterialScan","ReportShaderOverride","ReportCircleFlow",
            "OnPlayerRPCValidateFailed","OnPlayerActorChannelError",
            "OnPlayerSpectateException","OnShutdownAfterError"
        }
        for _, fn in ipairs(reportFuncs) do GC[fn] = nop end

        local oldStateChanged = GC.OnDSPlayerStateChanged
        GC.OnDSPlayerStateChanged = function(UID, state, ...)
            if state and type(state) == "string" then
                local s = state:lower()
                if s:find("cheat") or s:find("ban") or s:find("integrity") then return end
            end
            if oldStateChanged then return oldStateChanged(UID, state, ...) end
        end

        GC._WHABlocked = true
    end

    local function spoofTssSdk()
        pcall(function()
            local t = _G.TssSdk
            if t then
                t.GetFileMD5 = function() return "" end
                t.VerifyFileSignature = returnTrue
                t.CheckIntegrity = returnTrue
                t.ScanMemory = function() return true, {} end
                t.IsEmulator = returnFalse
                t.OnRecvData = nop
            end
        end)
    end

    local function disableDetectionSubsystems()
        local sm = safe_require("GameLua.GameCore.Module.Subsystem.SubsystemMgr")
        if not sm then return end

        local targetSubs = {
            "ClientWallhackDetectionSubsystem", "ClientESPDetectionSubsystem",
            "ClientAimTrackingSubsystem", "ShootVerifySubSystemClient",
            "ClientRenderCheckSubsystem", "ClientMemoryGuardSubsystem",
            "ClientKernelCheckSubsystem", "ClientHawkEyePatrolSubsystem",
            "ClientAntiCheatSubsystem", "IntegrityCheckSubsystem",
            "FileCheckSubsystem", "AvatarExceptionSubsystem"
        }
        for _, sn in ipairs(targetSubs) do
            local sub = sm:Get(sn)
            if sub and type(sub) == "table" then
                for k, v in pairs(sub) do
                    if type(v) == "function" then
                        if k:find("Report") or k:find("Send") or k:find("Verify") or
                           k:find("Check") or k:find("Detect") or k:find("Scan") then
                            sub[k] = nop
                        end
                    end
                end

                if sn == "ClientWallhackDetectionSubsystem" then
                    sub.IsVisionNormal = returnTrue
                    sub.GetVisibilityRate = function() return math.random(60, 85) end
                elseif sn == "ClientESPDetectionSubsystem" then
                    sub.HasESP = returnFalse
                    sub.CheckOverlay = function() return "clean" end
                elseif sn == "ClientAimTrackingSubsystem" then
                    sub.GetAimData = function()
                        return { accuracy = math.random(45,65), headshotRate = math.random(15,35) }
                    end
                    sub.IsAimNormal = returnTrue
                elseif sn == "ClientMemoryGuardSubsystem" then
                    sub.IsMemoryClean = function() return true, {code=0} end
                    sub.ScanResult = function() return "clean" end
                elseif sn == "ShootVerifySubSystemClient" then
                    sub.OnShootVerifyFailed = nop
                    sub.VerifyShot = returnTrue
                end
            end
        end
    end

    local function disableHiggsBoson()
        pcall(function()
            local hbc = safe_require("GameLua.Mod.BaseMod.Common.Security.HiggsBosonComponent")
            if hbc then
                hbc.bMHActive = false
                hbc.bCallPreReplication = false
                if hbc.ControlMHActive then hbc.ControlMHActive = nop end
                if hbc.StartAvatarCheck then hbc.StartAvatarCheck = nop end
                if hbc.BlackList then
                    for k in pairs(hbc.BlackList) do hbc.BlackList[k] = nil end
                end
            end
            if _G.AvatarCheckCallback then
                _G.AvatarCheckCallback.StartAvatarCheck = nop
                _G.AvatarCheckCallback.OnReportItemID = nop
            end
            _G.BlackList = {}
        end)
    end

    function bypass.Init()
        blockScreenshots()
        blockGameplayCallbacks()
        spoofTssSdk()
        disableDetectionSubsystems()
        disableHiggsBoson()
    end

    _G.WHABypass = bypass
end

-- ========================================================================
-- BYPASS EXECUTION
-- ========================================================================
local function _BYPASS_Execute()
    if _G._BYPASS_DONE then return end
    local ok, err = pcall(function()
        _G._WHA_BYPASS_ACTIVE = true
        _BYPASS_InstallUltimateWallhackBypass()
        _BYPASS_SetupWHABypassTable()
        if _G.WHABypass and _G.WHABypass.Init then
            _G.WHABypass.Init()
        end
        _G._BYPASS_DONE = true
        print("[ORDER] All bypasses executed")
    end)
    if not ok then
        print("[ORDER] Bypass failed, will retry:", tostring(err))
        _G._BYPASS_DONE = false
    end
end

-- Expose globally so callback bridge / any other scope can trigger it.
_G._BYPASS_Execute = _BYPASS_Execute
end -- V9.5 integration: exported callback retains the scoped helpers.

-- ============================================================================
-- ============================================================================
-- BYPASS END
-- ============================================================================
-- ============================================================================

-- ============================================================================
-- MAIN SCRIPT CALLBACK BRIDGE | tracking and settings maintenance
-- Each adapter runs the original game callback once, then its existing addition.
-- ============================================================================
-- MAIN SCRIPT CALLBACK BRIDGE END

-- Immediate bypass attempt on script load (in case a pawn is already present).
if Client and _G._BYPASS_Execute then pcall(_G._BYPASS_Execute) end

_G.LexusConfig = _G.LexusConfig or {}
_G.LexusConfig.IpadView = _G.LexusConfig.IpadView or false
_G.LexusState = _G.LexusState or {}
_G.LexusState.CustomTextData = _G.LexusState.CustomTextData or {}
_G.LexusState.CustomTextData.IpadViewFOV = _G.LexusState.CustomTextData.IpadViewFOV or 120

-- g_masterahsanyt_GetLocalPlayer made by @Masterpiece2025
local function g_masterahsanyt_GetLocalPlayer()
    local ok, GDP = pcall(require, "GameLua.GameCore.Data.GameplayData")
    if not ok or not GDP then return nil end
    local player = GDP.GetPlayerCharacter()
    if player and slua.isValid(player) then return player end
    return nil
end

-- g_masterahsanyt_ApplyiPadView made by @Masterpiece2025
local function g_masterahsanyt_ApplyiPadView()
    local player = g_masterahsanyt_GetLocalPlayer()
    if not player then return end
    local cam = player.ThirdPersonCameraComponent
    if not cam or not slua.isValid(cam) then return end
    if player.bIsWeaponAiming then return end

    if _G.LexusConfig.IpadView then
        local targetFOV = _G.LexusState.CustomTextData.IpadViewFOV or 120
        if cam.FieldOfView ~= targetFOV then
            cam.FieldOfView = targetFOV
        end
    else
        if cam.FieldOfView ~= 90 then
            cam.FieldOfView = 90
        end
    end
end

-- Persistent ESP feature settings.
local g_masterahsanyt_ESPSettingsFile = "MASTERPIECE_UMG_ESP_settings.lua"
local function g_masterahsanyt_ESPSettingsPaths()
    local paths = {
        "//storage/emulated/0/Android/data/com.tencent.ig/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/"..g_masterahsanyt_ESPSettingsFile,
        "//storage/emulated/0/Android/data/com.vng.pubgmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/"..g_masterahsanyt_ESPSettingsFile,
        "//storage/emulated/0/Android/data/com.pubg.krmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/"..g_masterahsanyt_ESPSettingsFile,
        "//storage/emulated/0/Android/data/com.rekoo.pubgm/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/"..g_masterahsanyt_ESPSettingsFile,
        "//storage/emulated/0/Android/data/com.pubg.imobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/"..g_masterahsanyt_ESPSettingsFile,
        "Documents/ShadowTrackerExtra/Saved/SaveGames/"..g_masterahsanyt_ESPSettingsFile,
        "ShadowTrackerExtra/Saved/SaveGames/"..g_masterahsanyt_ESPSettingsFile,
        g_masterahsanyt_ESPSettingsFile
    }
    local home=nil
    pcall(function() if os and os.getenv then home=os.getenv("HOME") end end)
    if type(home)=="string" and home~="" then
        table.insert(paths,1,home.."/Documents/ShadowTrackerExtra/Saved/SaveGames/"..g_masterahsanyt_ESPSettingsFile)
    end
    return paths
end
-- Replace the SaveGames file only after write/flush/close succeed where Lua
-- exposes rename. A failed temporary write keeps the last saved file intact.
local function g_masterahsanyt_ESPWriteSettings(path,payload)
    local atomic=os and type(os.rename)=="function"
    local target=atomic and path..".tmp" or path
    local opened,file=pcall(io.open,target,"w")
    if not opened or not file then return false,"Open failed: "..target end
    local closed=false
    local ok,err=pcall(function()
        local result,reason=file:write(payload)
        assert(result,reason or "Settings write failed")
        if file.flush then local flushed,why=file:flush();assert(flushed,why or "Settings flush failed") end
        local result,reason=file:close();closed=true
        assert(result,reason or "Settings close failed")
    end)
    if not closed then pcall(function() file:close() end) end
    if ok and atomic then
        local called,result,reason=pcall(os.rename,target,path)
        ok=called and result~=nil and result~=false
        err=ok and nil or (reason or result or "Settings rename failed")
    end
    if not ok and atomic and os.remove then pcall(os.remove,target) end
    return ok,err,atomic
end

local g_masterahsanyt_ESPLoadedSettingsPath=nil

-- Welcome notice removed; close an instance left by a previous loaded version.
do
    local previous = _G.LunarWelcomeRuntime
    if type(previous) == "table" then
        previous.Shown = true
        if type(previous.Stop) == "function" then pcall(previous.Stop) end
    end
    _G.LunarWelcomeRuntime = nil
end

-- 4.7 native tabs: Privacy | Social | ESP MENU | Other Hack Features.
-- Feature rows and option values stay owned by this script.
local g_masterahsanyt_EnsureHackMenu
do
    local VERSION = "LunarSettings.4.7.NativeSocial.Split.R13.AutoHeadshotMap"
    -- Remove only our retired controls, preserving native settings and arrays.
    local function retireMagicCircleRows(category)
        local stack=type(category)=="table" and category.Stack
        if type(stack)~="table" then return 0 end
        local removed=0
        for i=#stack,1,-1 do
            local row=stack[i]
            if type(row)=="table" and (row.Key=="LunarMagicFOVVisible" or row.Key=="LunarAimCircle") then
                table.remove(stack,i);removed=removed+1
            end
        end
        return removed
    end
    local function retireMagicCircleCategories(parent)
        local categories=type(parent)=="table" and parent.Category
        if type(categories)~="table" then return 0 end
        local removed=0
        for _,category in ipairs(categories) do
            if type(category)=="table" and (category.Key=="LunarOtherHackFeatures" or category.Key=="Lunar_Other") then
                removed=removed+retireMagicCircleRows(category)
            end
        end
        return removed
    end
    local function runtime()
        local state = _G.LunarNativeSettingsRuntime
        if type(state) ~= "table" then state = {}; _G.LunarNativeSettingsRuntime = state end
        if state.Version~=VERSION then
            local removed=0
            for _,key in ipairs({"Page","OtherPage","ESPPage","OtherHackCategory"}) do
                removed=removed+retireMagicCircleRows(state[key])
            end
            state.RemovedMagicCircleRows=(state.RemovedMagicCircleRows or 0)+removed
        end
        state.Page, state.OtherPage = nil, nil -- Retire previous placements.
        return state
    end
    local function member(object, key)
        if object == nil then return nil end
        local ok, value = pcall(function() return object[key] end)
        if ok then return value end
    end
    local function loadTable(name)
        local ok, value = pcall(require, name)
        if not ok then
            if package and package.loaded and type(package.loaded[name]) ~= "table" then
                package.loaded[name] = nil
            end
            error(name .. ": " .. tostring(value), 0)
        end
        assert(type(value) == "table", name .. ": SETTINGS_MODULE_NOT_READY")
        return value
    end
    -- Verified against the supplied 4.7 OBB's SettingPageDefine and Setting_Main.
    local PARENT_KEY = "PrivacyAndSocial"
    local ESP_KEY = "LunarESPMenu"
    local OTHER_HACK_KEY = "LunarOtherHackFeatures"
    local function attachESP(parent, category)
        local state=runtime()
        state.RemovedMagicCircleRows=(state.RemovedMagicCircleRows or 0)+retireMagicCircleCategories(parent)
        local otherHack = state.OtherHackCategory
        if type(parent) ~= "table" or parent.Key ~= PARENT_KEY
            or type(parent.Category) ~= "table" or type(category) ~= "table"
            or type(category.Stack) ~= "table" or type(otherHack) ~= "table"
            or type(otherHack.Stack) ~= "table" then return false end
        local original = parent.Category
        local privacy, social, privacyCount, socialCount = nil, nil, 0, 0
        for i, item in ipairs(original) do
            if type(item) == "table" then
                if item.Key == "Privacy" then privacy, privacyCount = i, privacyCount + 1 end
                if item.Key == "Social" then social, socialCount = i, socialCount + 1 end
            end
        end
        if privacyCount ~= 1 or socialCount ~= 1 or privacy >= social then return false end
        local result, insertedAt = {}, nil
        for _, item in ipairs(original) do
            if type(item) ~= "table" or (item.Key ~= ESP_KEY and item.Key ~= OTHER_HACK_KEY) then
                result[#result + 1] = item
                if type(item) == "table" and item.Key == "Social" then
                    result[#result + 1] = category
                    insertedAt = #result
                    result[#result + 1] = otherHack
                end
            end
        end
        local same = #original == #result
        if same then
            for i, item in ipairs(result) do
                if original[i] ~= item then same = false; break end
            end
        end
        -- Preserve native entries/callbacks and isolate the category array.
        if not same then parent.Category = result end
        local state = runtime()
        state.ParentPageKey, state.ParentUIKey = parent.Key, parent.UIKey
        state.ESPCategoryIndex, state.CategoryCount = insertedAt, #result
        state.OtherHackCategoryIndex = insertedAt + 1
        return true
    end
    local function registerDefinitions(pages, category)
        if type(pages) ~= "table" then return false end
        pages.HackMenu = nil
        pages.LunarOtherOptions = nil
        -- The ESP descriptor is a category, never a sidebar page definition.
        pages.LunarESPMenu = nil
        pages.LunarOtherHackFeatures = nil
        local other = pages.Other
        if type(other) == "table" and type(other.Category) == "table" then
            local clean, changed = {}, false
            for _, item in ipairs(other.Category) do
                if type(item) == "table" and (item.Key == "Lunar_ESP_V1" or item.Key == "Lunar_Other") then
                    changed = true
                else clean[#clean + 1] = item end
            end
            if changed then other.Category = clean end
        end
        return attachESP(pages[PARENT_KEY], category)
    end
    local function register(catalog, category, pages)
        if type(catalog) ~= "table" then return false end
        for i = #catalog, 1, -1 do
            local item = catalog[i]
            local key = type(item) == "table" and item.Key or item
            if key == "HackMenu" or key == "LunarOtherOptions" or key == ESP_KEY or key == OTHER_HACK_KEY then
                table.remove(catalog, i)
            end
        end
        local found = false
        for _, item in ipairs(catalog) do
            if type(item) == "table" and item.Key == PARENT_KEY then
                found = attachESP(item, category) or found
            elseif item == PARENT_KEY and type(pages) == "table" then
                found = attachESP(pages[PARENT_KEY], category) or found
            end
        end
        return found
    end
    local function looksLikeCatalog(value, allowEmpty)
        if type(value) ~= "table" then return false end
        local first = value[1]
        if type(first) == "table" and first.Key ~= nil then return true end
        local pages = runtime().PageDefine
        if type(first) == "string" and type(pages) == "table" and pages[first] ~= nil then return true end
        return allowEmpty and next(value) == nil
    end
    local function isMainSettings(config)
        local key
        if type(config) == "string" then key = config
        else
            key = member(config, "keyName") or member(config, "KeyName")
                or member(config, "key") or member(config, "Key")
        end
        if key == nil then return false end
        local lower = string.lower(tostring(key))
        return lower:find("setting_main", 1, true) ~= nil
            and lower:find("custom", 1, true) == nil
    end
    local function injectShowCatalog(manager, config, args, count)
        local actual, first = config, 1
        if config == manager then actual, first = args[1], 2 end
        if not isMainSettings(actual) then return end
        local state = runtime()
        if not state.ESPPage then return end
        state.LastShowUIInjected = false
        for i = first, count do
            if looksLikeCatalog(args[i], false) then
                state.LastShowUIInjected = register(args[i], state.ESPPage, state.PageDefine)
                if state.LastShowUIInjected then
                    state.LastShowUICatalogIndex = i
                    break
                end
            end
        end
        if not state.LastShowUIInjected and looksLikeCatalog(args[first], true) then
            state.LastShowUIInjected = register(args[first], state.ESPPage, state.PageDefine)
            state.LastShowUICatalogIndex = first
        end
    end
    local function installManagers(state)
        local managers = {}
        local function add(manager)
            if manager == nil then return end
            for _, current in ipairs(managers) do if current == manager then return end end
            managers[#managers + 1] = manager
        end
        add(_G.UIManager)
        local ok, loaded = pcall(loadTable, "client.slua_ui_framework.manager")
        if ok then add(loaded); state.ManagerModuleError = nil
        else state.ManagerModuleError = tostring(loaded) end
        local count = 0
        for _, manager in ipairs(managers) do
            local show = member(manager, "ShowUI")
            if type(show) == "function" then
                local record = member(manager, "__LunarSettingsUIHook")
                if type(record) ~= "table" or record.Version ~= VERSION or record.Wrapper ~= show then
                    if type(record) == "table" and record.Wrapper == show
                        and type(record.Original) == "function" then show = record.Original end
                    record = {Version = VERSION, Original = show}
                    record.Wrapper = function(config, ...)
                        local current = runtime()
                        -- Register again before opening, including rebuilt mode catalogs.
                        if not current.Initializing and type(current.Ensure) == "function" then
                            pcall(current.Ensure)
                        end
                        local args, n = {...}, select('#', ...)
                        injectShowCatalog(manager, config, args, n)
                        return record.Original(config, (table.unpack or unpack)(args, 1, n))
                    end
                    manager.ShowUI = record.Wrapper
                    manager.__LunarSettingsUIHook = record
                end
                count = count + 1
            end
        end
        state.Managers = managers
        state.HookCount = count
        state.HookInstalled = count > 0
        return state.HookInstalled
    end
    local function restoreAliases(state, aliases)
        for _, manager in ipairs(state.Managers or {}) do
            local config = member(manager, "UI_Config")
            if config then
                for _, key in ipairs({"Switcher", "Slider", "Title"}) do
                    if type(aliases[key]) ~= "table" then
                        local value = member(config, key == "Title" and "Setting_Title" or ("Setting_Option_" .. key))
                        if type(value) == "table" then aliases[key] = value end
                    end
                end
            end
        end
    end
    local function syncModeCatalogs(state)
        local names = {"GameLua.Mod.BaseMod.Client.Config.SettingCatalog",
            "GameLua.Mod.D350.Client.Config.SettingCatalog",
            "GameLua.Mod.PlanPH.Client.Config.SettingCatalog"}
        for i, name in ipairs(names) do
            local catalog = package and package.loaded and package.loaded[name]
            if type(catalog) ~= "table" and i == 1 then
                local ok, value = pcall(loadTable, name)
                if ok then catalog = value; state.ModeCatalogError = nil
                else state.ModeCatalogError = tostring(value) end
            end
            if type(catalog) == "table" then
                state.Registered = register(catalog, state.ESPPage, state.PageDefine) or state.Registered
            end
        end
    end
    local function buildPage(F, AliasMap, sliderReady)
    local function featureState() return _G.LunarFeatures end
    local function value(c,v) if v==nil then return c end return v end
    local function espAll(version)
        return {Key="LunarV"..version.."_All",UI=AliasMap.Switcher,Text="All ESP",
            LunarBulk=true,
            SwitcherText={"All On","All Off"},
            EventType=F.ESPSettingsEventType,EventID=F.ESPSettingsEventID,
            GetFunc=function() return featureState().GetESPAll(version) end,
            SetFunc=function(c,v) return featureState().SetESPAll(version,value(c,v)) end}
    end
    local function espSwitch(version,key,label)
        return {Key=version==1 and ("LunarV1_"..key) or ("MasterpieceESP_"..key),
            UI=AliasMap.Switcher,Text=label,
            EventType=F.ESPSettingsEventType,EventID=F.ESPSettingsEventID,
            GetFunc=function()
                local options=_G.g_Botmater_ESPOptions
                return options[key]==true
            end,
            SetFunc=function(c,v) return featureState().SetESP(version,key,value(c,v)) end}
    end
    local V1={espAll(1)}
    for _,entry in ipairs({{"Name","ESP NAME"},{"Line","ESP LINE"},{"Box","ESP BOX"},{"Health","ESP HEALTH"},{"Distance","ESP DISTANCE"},{"Skeleton","ESP SKELETON"},{"EnemyCounter","ESP COUNTER"}}) do
        V1[#V1+1]=espSwitch(1,entry[1],entry[2])
    end
    local Other={
        {Key="LunarWall",UI=AliasMap.Switcher,Text="Wall Hack",ExpandIndex=0,EventType=F.ESPSettingsEventType,EventID=3,GetFunc=function() return featureState().Settings.WallEnabled end,
            SetFunc=function(c,v) featureState().SetWall(value(c,v));return true end},
        {Key="LunarIpad",UI=AliasMap.Switcher,Text="iPad View",ExpandIndex=0,GetFunc=function() return _G.LexusConfig.IpadView end,
            SetFunc=function(c,v) featureState().SetIpad(value(c,v));return true end},
        {Key="LunarAim",UI=AliasMap.Switcher,Text="Aimbot V1",ExpandIndex=0,
            EventType=F.AimSettingsEventType,EventID=F.AimSettingsEventID,
            GetFunc=function() return featureState().Settings.AimEnabled end,
            SetFunc=function(c,v) featureState().SetAim(value(c,v));return true end}
    }
    -- Verified native settings item contract: absolute Min/Max values, native
    -- key/value callbacks, and expansion events owned by the game's page.
    local function rangeItem(key,label,lo,hi,parent,get,set)
        return {Key=key,UI=AliasMap.Slider,Text=label,Min=lo,Max=hi,ExpandHandle=parent,
            GetFunc=function() return get() end,
            SetFunc=function(c,v)
                featureState()[set](value(c,v))
                featureState().Save(true)
                return true
            end}
    end
    if sliderReady then
        table.insert(Other,3,rangeItem("LunarIpadFOV","iPad FOV",90,120,"LunarIpad",
            function() return featureState().Settings.IpadFOV end,"SetIpadFOV"))
    end
    if sliderReady then
        Other[#Other+1]=rangeItem("LunarAimSpeed","Aim speed",100,120,"LunarAim",
            function() return featureState().Settings.AimSpeed end,"SetAimSpeed")
    end
    Other[#Other+1]={Key="LunarAimTarget",UI=AliasMap.Switcher,Text="Aim target",ExpandHandle="LunarAim",
        SwitcherText={"Head","Body","Leg"},SwitcherValue={1,2,3},
        GetFunc=function() return featureState().Settings.AimTarget end,
        SetFunc=function(c,v) featureState().SetAimTarget(value(c,v));return true end}
    Other[#Other+1]={Key="LunarAim2",UI=AliasMap.Switcher,Text="Aimbot V2",
        EventType=F.AimSettingsEventType,EventID=F.AimSettingsEventID,
        GetFunc=function() return featureState().Settings.Aim2Enabled end,
        SetFunc=function(c,v) featureState().SetAim2(value(c,v));return true end}
    Other[#Other+1]={Key="LunarAimFOVVisible",UI=AliasMap.Switcher,Text="Aimbot V1 FOV circle",ExpandHandle="LunarAim",
        SwitcherText={"ON","OFF"},SwitcherValue={true,false},
        GetFunc=function() return featureState().Settings.AimFOVVisible end,
        SetFunc=function(c,v) featureState().SetAimFOVVisible(value(c,v));return true end}
    Other[#Other+1]={Key="LunarMagic",UI=AliasMap.Switcher,Text="Magic bullet",ExpandIndex=0,
        EventType=F.AimSettingsEventType,EventID=F.AimSettingsEventID,
        GetFunc=function() return featureState().Settings.MagicEnabled end,
        SetFunc=function(c,v) featureState().SetMagic(value(c,v));return true end}
    Other[#Other+1]={Key="LunarBulletTrack",UI=AliasMap.Switcher,Text="Bullet Track",ExpandIndex=0,
        SwitcherText={"ON","OFF"},SwitcherValue={true,false},
        EventType=F.AimSettingsEventType,EventID=F.AimSettingsEventID,
        GetFunc=function() return featureState().Settings.BulletTrackEnabled end,
        SetFunc=function(c,v) featureState().SetBulletTrack(value(c,v));return true end}
    Other[#Other+1]={Key="LunarAutoHeadshot",UI=AliasMap.Switcher,Text="Auto Headshot",ExpandIndex=0,
        SwitcherText={"ON","OFF"},SwitcherValue={true,false},
        GetFunc=function() return featureState().Settings.AutoHeadshotEnabled end,
        SetFunc=function(c,v) featureState().SetAutoHeadshot(value(c,v));return true end}
    -- Bullet Track is independent of Magic and exposes no circle controls.
    -- Magic Bullet has no circle button or adjacent shared circle slider.
    -- Its numeric targeting radius still comes from existing settings/defaults.
    Other[#Other+1]={Key="LunarMortarAim",UI=AliasMap.Switcher,Text="Mortar aim",
        GetFunc=function() return featureState().Settings.MortarEnabled end,
        SetFunc=function(c,v) featureState().SetMortar(value(c,v));return true end}
    local names={"Pink","White","Cyan","Green","Yellow","Saffron","Red"}
    for i,entry in ipairs({{"WallVisible","Visible color"},{"WallOccluded","Behind-wall color"}}) do
        local key,label=entry[1],entry[2]
        table.insert(Other,1+i,{Key="Lunar"..key,UI=AliasMap.CompactSwitcher or AliasMap.Switcher,Text=label,
            EventType=F.ESPSettingsEventType,EventID=3,
            ExpandHandle="LunarWall",SwitcherText=names,SwitcherValue={1,2,3,4,5,6,7},
            GetFunc=function() return featureState().Settings[key] end,
            SetFunc=function(c,v) return featureState().SetWallColor(key,value(c,v)) end})
    end
    -- Each native category owns its own flat option Stack.
    local function buildStack(key, text, rows)
        local stack = {}
        if type(AliasMap.Title) == "table" then
            stack[#stack + 1] = {Key=key, UI=AliasMap.Title, Text=text}
        end
        for _, row in ipairs(rows) do stack[#stack + 1] = row end
        return stack
    end
    local page={Key="LunarESPMenu",Text="",
        Stack=buildStack("Lunar_ESP_V1_Title", "ESP V1", V1)}
    local otherHack={Key="LunarOtherHackFeatures",Text="",
        Stack=buildStack("Lunar_Other_Title", "Other Hack Features", Other)}

        return page, otherHack
    end
    local function initialize(state)
        local F = _G.LunarFeatures
        assert(type(F) == "table", "FEATURE_RUNTIME_NOT_READY")
        local pages = loadTable("client.logic.NewSetting.SettingPageDefine")
        local catalog = loadTable("client.logic.NewSetting.SettingCatalog")
        local aliases = loadTable("client.slua.umg.NewSetting.Item.AliasMap")
        restoreAliases(state, aliases)
        assert(type(aliases.Switcher) == "table", "AliasMap.Switcher_not_ready")

        -- Missing optional sliders must not hide the entire settings tab.
        -- Rebuild with both original slider rows as soon as their UI is available.
        local sliderReady = type(aliases.Slider) == "table"
        local compact = aliases.CompactSwitcher or aliases.Switcher
        local rebuild = state.Version ~= VERSION or not state.ESPPage or not state.OtherHackCategory
            or state.Features ~= F or state.Alias ~= aliases
            or state.Switcher ~= aliases.Switcher or state.Slider ~= aliases.Slider
            or state.CompactSwitcher ~= compact or state.Title ~= aliases.Title
        if rebuild then
            state.ESPPage, state.OtherHackCategory = buildPage(F, aliases, sliderReady)
            state.PageBuilds = (state.PageBuilds or 0) + 1
        end
        state.Version, state.Features, state.PageDefine, state.Catalog = VERSION, F, pages, catalog
        state.Alias, state.Switcher, state.Slider = aliases, aliases.Switcher, aliases.Slider
        state.CompactSwitcher, state.Title = compact, aliases.Title
        state.SliderReady = sliderReady
        state.DeferredSliderRows = sliderReady and 0 or 2
        state.Registered = registerDefinitions(pages, state.ESPPage)
        state.Registered = register(catalog, state.ESPPage, pages) or state.Registered
        syncModeCatalogs(state)

        -- Bulk selector enhancement is optional; its failure cannot block the page.
        local okClass, switchClass = pcall(loadTable, "client.slua.umg.NewSetting.Item.Setting_Option_Switcher")
        if okClass and type(F.InstallNativeBulkSwitch) == "function" then
            local okBulk, result = pcall(F.InstallNativeBulkSwitch, switchClass)
            state.BulkSwitchReady = okBulk and result == true
            state.BulkSwitchError = not okBulk and tostring(result) or nil
        else
            state.BulkSwitchReady = false
            state.BulkSwitchError = not okClass and tostring(switchClass) or "BULK_SWITCH_HELPER_UNAVAILABLE"
        end
        state.Ready = state.Registered and state.HookInstalled == true
        if state.Ready then
            state.LastError = nil
            _G.HackMenuInitialized = "MASTERAHSAN_PRIVACY_SOCIAL_SPLIT_4_7_R8"
        elseif not state.Registered then state.LastError = "NATIVE_PRIVACY_SOCIAL_CATEGORIES_NOT_READY"
        else state.LastError = "SETTINGS_UI_MANAGER_NOT_READY" end
        return state.Ready
    end
    g_masterahsanyt_EnsureHackMenu = function()
        local state = runtime()
        state.Ensure = g_masterahsanyt_EnsureHackMenu
        if state.Initializing then return false end
        state.Initializing = true
        state.Attempts = (state.Attempts or 0) + 1
        -- Install early even when page/alias modules are still loading.
        local okHook, hookError = pcall(installManagers, state)
        if not okHook then state.HookInstalled = false; state.HookError = tostring(hookError)
        else state.HookError = nil end
        local ok, result = pcall(initialize, state)
        state.Initializing = false
        if not ok then state.Ready = false; state.LastError = tostring(result) end
        return ok and result == true
    end
    _G.LunarSettingsDiagnostics = function()
        local state = runtime()
        local timer = _G.__MasterShotFastRunner
        return {version = state.Version, ready = state.Ready == true,
            registered = state.Registered == true, attempts = state.Attempts or 0,
            lastError = state.LastError, hookInstalled = state.HookInstalled == true,
            hookCount = state.HookCount or 0, hookError = state.HookError,
            managerModuleError = state.ManagerModuleError,
            pageBuilt = state.ESPPage ~= nil, pageBuilds = state.PageBuilds or 0,
            pageUIKey = state.ParentUIKey, placement = "PrivacyAndSocial.AfterSocial.SplitTabs",
            parentPageKey = state.ParentPageKey, espCategoryIndex = state.ESPCategoryIndex,
            otherHackCategoryIndex = state.OtherHackCategoryIndex,
            categoryCount = state.CategoryCount, stackRows = state.ESPPage and #state.ESPPage.Stack or 0,
            otherHackStackRows = state.OtherHackCategory and #state.OtherHackCategory.Stack or 0,
            removedMagicCircleRows = state.RemovedMagicCircleRows or 0,
            sliderReady = state.SliderReady == true, deferredSliderRows = state.DeferredSliderRows,
            lastShowUIInjected = state.LastShowUIInjected,
            lastShowUICatalogIndex = state.LastShowUICatalogIndex,
            maintenanceProvider = type(timer) == "table" and timer.Provider or nil,
            maintenanceError = type(timer) == "table" and timer.LastError or nil}
    end
end

-- ESP configuration made by @Masterpiece2025
_G.g_masterahsanyt_MasterShotESP = _G.g_masterahsanyt_MasterShotESP or {

    Enabled = true,
    MaxRangeMeters = 450.0,

    -- Target 60 updates/sec when the engine timer permits. No skeleton decimation.
    -- Discovery is separate from rendering; every rendered pose uses fresh projections.
    ScanInterval = 0.35,
    UpdateInterval = 1.0 / 60.0,
    WidgetBuildBudget = 96, -- New line widgets per update; existing widgets stay live.
    Profile = false,       -- Optional CPU timing in _G.g_masterahsanyt_ESPDiagnostics.
    TransformInterval = 0.60,
    MaxRendered = 8,

    CounterY = 36.0,
    CounterWidth = 218.4,
    CounterHeight = 33.6,
    CounterDiamondSize = 0.0,

    TracerThickness = 1.80,
    NameGap = 2.0,
    NameFontSize = 14,
    DistanceFontSize = 20,
    DistanceBelowFeet = 8.0,
}
if (tonumber(_G.g_masterahsanyt_MasterShotESP.MaxRendered) or 0) < 1 then
    _G.g_masterahsanyt_MasterShotESP.MaxRendered = 8
end
if (tonumber(_G.g_masterahsanyt_MasterShotESP.MaxRangeMeters) or 0) < 400.0 then
    _G.g_masterahsanyt_MasterShotESP.MaxRangeMeters = 450.0
end
-- Upgrade a table retained by an earlier hot-reload to the new readable marker size.
if (tonumber(_G.g_masterahsanyt_MasterShotESP.DistanceFontSize) or 0) < 20 then
    _G.g_masterahsanyt_MasterShotESP.DistanceFontSize = 20
end
-- Counters are 20% larger than the previous 182x28 revision.
_G.g_masterahsanyt_MasterShotESP.CounterWidth=218.4
_G.g_masterahsanyt_MasterShotESP.CounterHeight=33.6
_G.g_masterahsanyt_MasterShotESP.CounterDiamondSize=0.0

-- Upgrade only the shipped 30 Hz default on the first performance revision.
if not _G.g_masterahsanyt_MasterShotESP.PerformanceRevision then
    if _G.g_masterahsanyt_MasterShotESP.UpdateInterval == 0.033 then
        _G.g_masterahsanyt_MasterShotESP.UpdateInterval = 1.0 / 60.0
    end
    _G.g_masterahsanyt_MasterShotESP.PerformanceRevision = 1
end
_G.MasterShotESP = _G.g_masterahsanyt_MasterShotESP

-- ESP runtime state made by @Masterpiece2025
local g_masterahsanyt_ShotESP = {
    Canvas = nil,
    RootUI = nil,
    Counter = nil,
    Enemies = {},
    Lines = {},
    Names = {},
    Boxes = {},
    HealthBars = {},
    Skeletons = {},
    Headers = {},
    Footers = {},
    BuildStage = {},
    BoneNameCache = {},
    Decorations = {},
    TemplateFont = nil,
    TemplateFontObject = nil,
    TemplateTypeface = nil,
    TemplateColorAndOpacity = nil,
    LastScanClock = -999.0,
    LastTransformClock = -999.0,
    LastWorld = nil,
    TracerOrigin = nil,

    CanvasScaleX = 1.0,
    CanvasScaleY = 1.0,
    CanvasOffsetX = 0.0,
    CanvasOffsetY = 0.0,
    ViewportW = nil,
    ViewportH = nil,
    RawViewportW = nil,
    RawViewportH = nil,
    HeaderRoots = {},
    Active = {},
    Alive = {},
    BoneMeshes = {},
    BonePoints = {},
    TimerClock = 0.0,
    Now = 0.0,
    Disabled = false,
    -- Bot detection result cache (avoids repeated IsAI calls every frame)
    _BotCache = {},
    RealCount = 0,
    BotCount = 0,
}

local V2 = _G.FVector2D
if not V2 then pcall(function() V2 = import("Vector2D") end) end
local V3 = _G.FVector
if not V3 then pcall(function() V3 = import("Vector") end) end
local LinearColor = _G.FLinearColor
if not LinearColor then pcall(function() LinearColor = import("LinearColor") end) end
local Anchors = _G.FAnchors
if not Anchors then pcall(function() Anchors = import("Anchors") or import("/Script/Slate.Anchors") end) end
local SlateBlueprintLibrary = nil
pcall(function() SlateBlueprintLibrary = import("SlateBlueprintLibrary") end)
local WidgetLayoutLibrary = nil
pcall(function() WidgetLayoutLibrary = import("WidgetLayoutLibrary") end)
local SlateColor = nil
pcall(function() SlateColor = import("SlateColor") or import("/Script/SlateCore.SlateColor") end)
local KismetTextLibrary = nil
pcall(function() KismetTextLibrary = import("KismetTextLibrary") or import("/Script/Engine.KismetTextLibrary") end)
local GameplayStaticsESP = nil
pcall(function() GameplayStaticsESP = import("GameplayStatics") end)
local ESPGameplayData=nil
pcall(function() ESPGameplayData=require("GameLua.GameCore.Data.GameplayData") end)

-- g_masterahsanyt_ESPV2 made by @Masterpiece2025
local function g_masterahsanyt_ESPV2(x, y)
    if V2 then return V2(x, y) end
    return {X = x, Y = y}
end

local function g_masterahsanyt_ESPV3(x, y, z)
    if V3 then
        local ok, v = pcall(V3, x, y, z)
        if ok and v then return v end
    end
    return {X = x, Y = y, Z = z}
end

-- ESP color made by @Masterpiece2025
local function g_masterahsanyt_ESPColor(r, g, b, a)
    if LinearColor then return LinearColor(r, g, b, a or 1.0) end
    return {R=r, G=g, B=b, A=a or 1.0}
end

-- ESP color theme made by @Masterpiece2025
local ESP_REAL = g_masterahsanyt_ESPColor(0.90, 0.14, 0.14, 0.98)
local ESP_BOT  = g_masterahsanyt_ESPColor(0.18, 0.86, 0.36, 0.98)
local ESP_WHITE = g_masterahsanyt_ESPColor(1.0, 1.0, 1.0, 1.0)
local ESP_BLACK = g_masterahsanyt_ESPColor(0.0, 0.0, 0.0, 1.0)
local ESP_TEXT_CLEAR = g_masterahsanyt_ESPColor(0.0,0.0,0.0,0.0)
local ESP_HEADER_BG = g_masterahsanyt_ESPColor(0.0, 0.0, 0.0, 0.78)
local ESP_COUNTER_RED = g_masterahsanyt_ESPColor(1.0, 0.055, 0.105, 1.0)
local ESP_COUNTER_RED_DARK = g_masterahsanyt_ESPColor(0.12, 0.008, 0.012, 1.0)
local ESP_COUNTER_BLUE = g_masterahsanyt_ESPColor(0.18, 0.86, 0.36, 1.0)
local ESP_COUNTER_BLUE_DARK = g_masterahsanyt_ESPColor(0.012, 0.06, 0.025, 1.0)
local ESP_COUNTER_CENTER = g_masterahsanyt_ESPColor(0.075, 0.080, 0.095, 1.0)

-- ESP gradient color made by @Masterpiece2025
local function g_masterahsanyt_ESPScaleColor(color, factor, alphaMul)
    if not color then return g_masterahsanyt_ESPColor(1, 1, 1, 1) end
    local r = math.max(0.0, math.min(1.0, (tonumber(color.R) or 1.0) * (factor or 1.0)))
    local g = math.max(0.0, math.min(1.0, (tonumber(color.G) or 1.0) * (factor or 1.0)))
    local b = math.max(0.0, math.min(1.0, (tonumber(color.B) or 1.0) * (factor or 1.0)))
    local a = math.max(0.0, math.min(1.0, (tonumber(color.A) or 1.0) * (alphaMul or 1.0)))
    return g_masterahsanyt_ESPColor(r, g, b, a)
end

local ESP_REAL_DARK  = g_masterahsanyt_ESPScaleColor(ESP_REAL, 0.68, 1.0)
local ESP_REAL_LIGHT = g_masterahsanyt_ESPScaleColor(ESP_REAL, 1.12, 0.82)
local ESP_BOT_DARK   = g_masterahsanyt_ESPScaleColor(ESP_BOT, 0.68, 1.0)
local ESP_BOT_LIGHT  = g_masterahsanyt_ESPScaleColor(ESP_BOT, 1.10, 0.82)
local ESP_WHITE_SOFT = g_masterahsanyt_ESPColor(0.94, 0.94, 0.94, 0.98)
local ESP_WHITE_GLOSS = g_masterahsanyt_ESPColor(1.0, 1.0, 1.0, 0.34)

local g_masterahsanyt_ESPTheme
do
local ESP_REAL_THEME = {Key="REAL",Main=ESP_REAL,Light=ESP_REAL_LIGHT,
    Text=g_masterahsanyt_ESPColor(1.0,0.86,0.84,1.0),
    Background=g_masterahsanyt_ESPColor(0.05,0.005,0.005,0.97),
    Empty=g_masterahsanyt_ESPColor(0.055,0.008,0.008,1.0)}
local ESP_BOT_THEME = {Key="BOT",Main=ESP_BOT,Light=ESP_BOT_LIGHT,
    Text=g_masterahsanyt_ESPColor(0.82,1.0,0.87,1.0),
    Background=g_masterahsanyt_ESPColor(0.005,0.05,0.015,0.97),
    Empty=g_masterahsanyt_ESPColor(0.008,0.055,0.018,1.0)}
g_masterahsanyt_ESPTheme=function(isBot)
    return isBot and ESP_BOT_THEME or ESP_REAL_THEME
end
end
-- ESP object validation made by @Masterpiece2025
local function g_masterahsanyt_ESPValid(obj)
    if not obj then return false end
    if not slua or not slua.isValid then return false end
    local ok, valid = pcall(slua.isValid, obj)
    return ok and valid == true
end

local ESPShared={}
function ESPShared.Finite(n)
    return type(n)=="number" and n==n and n>-math.huge and n<math.huge
end
function ESPShared.SafeNumber(value,fallback,lo,hi)
    local n=tonumber(value)
    if not ESPShared.Finite(n) then n=fallback end
    return math.max(lo,math.min(hi,n))
end
function ESPShared.VectorComponents(v) return tonumber(v.X),tonumber(v.Y),tonumber(v.Z) end
function ESPShared.VectorValues(v)
    if v==nil then return nil end
    local ok,x,y,z=pcall(ESPShared.VectorComponents,v)
    if ok and ESPShared.Finite(x) and ESPShared.Finite(y) and ESPShared.Finite(z)
        and math.abs(x)<1e12 and math.abs(y)<1e12 and math.abs(z)<1e12 then return x,y,z end
end

-- ESP timing made by @Masterpiece2025
local function g_masterahsanyt_ESPNow()
    local t = nil
    pcall(function()
        local w = (slua and slua.getWorld and slua.getWorld()) or nil
        if GameplayStaticsESP and w and GameplayStaticsESP.GetRealTimeSeconds then
            t = GameplayStaticsESP.GetRealTimeSeconds(w)
        end
    end)
    t=tonumber(t)
    if ESPShared.Finite(t) and t>=0 then return t end
    -- os.clock measures CPU time on some platforms, not elapsed frame time.
    -- If the engine clock is unavailable, advance by executed timer delays.
    return ESPShared.SafeNumber(g_masterahsanyt_ShotESP.TimerClock,0.0,0.0,1e12)
end

-- ESP world access made by @Masterpiece2025
local function g_masterahsanyt_ESPWorld()
    local w = nil
    pcall(function() if slua and slua.getWorld then w = slua.getWorld() end end)
    return w
end

-- ESP player controller made by @Masterpiece2025
local function g_masterahsanyt_ESPGetController()
    local pc = nil
    pcall(function()
        local GDP = ESPGameplayData
        if GDP and GDP.GetPlayerController then pc = GDP.GetPlayerController() end
    end)
    if not g_masterahsanyt_ESPValid(pc) then
        pcall(function()
            if slua_GameFrontendHUD then pc = slua_GameFrontendHUD:GetPlayerController() end
        end)
    end
    return g_masterahsanyt_ESPValid(pc) and pc or nil
end

-- ESP local player made by @Masterpiece2025
local function g_masterahsanyt_ESPGetLocalCharacter()
    local c = nil
    pcall(function()
        local GDP = ESPGameplayData
        if GDP then
            if GDP.GetPlayerCharacter then c = GDP.GetPlayerCharacter() end
            if not g_masterahsanyt_ESPValid(c) and GDP.GetLocalCharacter then c = GDP.GetLocalCharacter() end
        end
    end)
    if not g_masterahsanyt_ESPValid(c) then
        local pc = g_masterahsanyt_ESPGetController()
        pcall(function() if pc and pc.GetPawn then c = pc:GetPawn() end end)
    end
    return g_masterahsanyt_ESPValid(c) and c or nil
end

-- g_masterahsanyt_ESPGetPlayerState made by @Masterpiece2025
local function g_masterahsanyt_ESPGetPlayerState(character)
    if not g_masterahsanyt_ESPValid(character) then return nil end
    local ps = nil
    pcall(function()
        if character.GetPlayerStateSafety then ps = character:GetPlayerStateSafety() end
    end)
    if not g_masterahsanyt_ESPValid(ps) then
        pcall(function() if character.GetPlayerState then ps = character:GetPlayerState() end end)
    end
    if not g_masterahsanyt_ESPValid(ps) then
        pcall(function() ps = character.PlayerState end)
    end
    return g_masterahsanyt_ESPValid(ps) and ps or nil
end

-- g_masterahsanyt_ESPNormalizeName made by @Masterpiece2025
local function g_masterahsanyt_ESPNormalizeName(value)
    if value == nil or value == false then return nil end
    local ok, text = pcall(tostring, value)
    if not ok or not text then return nil end
    text = text:gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" or text == "nil" or text == "None" or text == "NULL" or text == "UNKNOWN" then return nil end
    if text:find("^userdata:") or text:find("^table:") then return nil end
    return text
end

-- ESP player name made by @Masterpiece2025
local function g_masterahsanyt_ESPResolvePlayerName(character)
    if not g_masterahsanyt_ESPValid(character) then return nil end
    local name = nil

-- take made by @Masterpiece2025
    local function take(value)
        if not name then name = g_masterahsanyt_ESPNormalizeName(value) end
    end

    pcall(function() if character.GetPlayerNameSafety then take(character:GetPlayerNameSafety()) end end)
    pcall(function() if not name and character.GetPlayerName then take(character:GetPlayerName()) end end)
    pcall(function() if not name then take(character.PlayerName) end end)
    pcall(function() if not name then take(character.NickName) end end)
    pcall(function() if not name then take(character.AIPlayerName) end end)
    pcall(function() if not name then take(character.BotName) end end)

    if not name then
        local ps = g_masterahsanyt_ESPGetPlayerState(character)
        if ps then
            pcall(function() if ps.GetPlayerName then take(ps:GetPlayerName()) end end)
            pcall(function() if not name then take(ps.PlayerName) end end)
            pcall(function() if not name then take(ps.PlayerNamePrivate) end end)
            pcall(function() if not name then take(ps.NickName) end end)
            pcall(function() if not name then take(ps.AccountName) end end)
            pcall(function() if not name then take(ps.AIPlayerName) end end)
        end
    end
    return name
end

-- g_masterahsanyt_ESPGetPlayerKey made by @Masterpiece2025
local function g_masterahsanyt_ESPGetPlayerKey(character)
    local key = nil
    pcall(function() if character.GetPlayerKey then key = character:GetPlayerKey() end end)
    if key == nil then pcall(function() key = character.PlayerKey end) end
    if key == nil then
        local ps = g_masterahsanyt_ESPGetPlayerState(character)
        if ps then pcall(function() key = ps.PlayerKey end) end
    end
    if key == nil or tostring(key) == "" or tostring(key) == "0" or tostring(key) == "-1" then
        return tostring(character)
    end
    return tostring(key) .. "_" .. tostring(character)
end

-- ESP team detection made by @Masterpiece2025
local function g_masterahsanyt_ESPGetTeamID(character)
    if not g_masterahsanyt_ESPValid(character) then return nil end
    local id = nil
    pcall(function() if character.GetTeamID then id = character:GetTeamID() end end)
    if id == nil then pcall(function() id = character.TeamID end) end
    if id == nil then
        local ps = g_masterahsanyt_ESPGetPlayerState(character)
        if ps then
            pcall(function() if ps.GetTeamID then id = ps:GetTeamID() end end)
            if id == nil then pcall(function() id = ps.TeamID end) end
        end
    end
    return id
end

-- ESP alive detection made by @Masterpiece2025
local ESPFinishedLastBreath,ESPDeadPawnState
pcall(function() ESPFinishedLastBreath=import("ECharacterHealthStatus").FinishedLastBreath end)
pcall(function() ESPDeadPawnState=EPawnState and EPawnState.Dead end)
local function ESPActorField(actor,key) return actor[key] end
local function ESPReadActorField(actor,key)
    local ok,value=pcall(ESPActorField,actor,key)
    if ok then return value end
end
local function ESPReadActorMethod(actor,key,...)
    local method=ESPReadActorField(actor,key)
    if type(method)=="function" then
        local ok,value=pcall(method,actor,...)
        if ok then return value end
    end
end
local function ESPActorDeadFlag(actor,key)
    local value=ESPReadActorField(actor,key)
    return value==true or value==1
end
local function g_masterahsanyt_ESPIsAlive(character)
    if not g_masterahsanyt_ESPValid(character) then return false,"invalid" end
    if ESPActorDeadFlag(character,"bDead") or ESPActorDeadFlag(character,"bIsDead")
        or ESPActorDeadFlag(character,"bIsDeadFlag") then return false,"dead" end
    if ESPFinishedLastBreath~=nil
        and ESPReadActorField(character,"HealthStatus")==ESPFinishedLastBreath then return false,"dead" end
    if ESPDeadPawnState~=nil then
        local state=ESPReadActorMethod(character,"HasPawnState",ESPDeadPawnState)
        if state==true or state==1 then return false,"dead" end
        state=ESPReadActorMethod(character,"HasState",ESPDeadPawnState)
        if state==true or state==1 then return false,"dead" end
    end
    local dead=ESPReadActorMethod(character,"IsDead")
    if dead==true or dead==1 then return false,"dead" end
    -- Knocked characters remain eligible even when their normal HP is zero.
    -- Terminal flags above always take precedence over the rescue state.
    local alive=ESPReadActorMethod(character,"IsAlive")
    if alive==true or alive==1 then return true,"alive" end
    local knocked=ESPReadActorMethod(character,"IsNearDeath")
    if knocked==true or knocked==1 then return true,"knocked" end
    if alive==false or alive==0 then return false,"dead" end
    local hp=ESPReadActorField(character,"Health")
    if not ESPShared.Finite(hp) then hp=ESPReadActorField(character,"HP") end
    if not ESPShared.Finite(hp) then hp=ESPReadActorMethod(character,"GetHealth") end
    if ESPShared.Finite(hp) then return hp>0,hp>0 and "alive" or "unknown" end
    -- Missing/failed replication is not positive evidence of life.
    return false,"unknown"
end

-- Event-driven V1/V2 visibility. The original shared life evaluator and Wall
-- renderer are deliberately untouched. 1=knocked, 2=confirmed dead, 3=exit pending.
ESPShared.Events={Records=setmetatable({}, {__mode="k"}),Clearers={}}
_G.LunarESPEvents=ESPShared.Events
do
    local E=ESPShared.Events
    function E.WorldChanged(world)
        if world==nil then return end
        if E.World~=nil and E.World~=world then
            if E.UnbindAll then E.UnbindAll() end
            E.Records=setmetatable({}, {__mode="k"})
        end
        E.World=world
    end

    local function eventActor(self)
        if not Client then return nil end
        -- Only queried on a native event, never by a new poll or timer. This
        -- prevents a first HUD update from discarding a new-world death event.
        E.WorldChanged(g_masterahsanyt_ESPWorld())
        return self and self.Object
    end

    function E.Clear(actor)
        for _,clear in ipairs(E.Clearers) do pcall(clear,actor) end
    end

    function E.Spawn(self)
        local actor=eventActor(self)
        if actor~=nil then E.Records[actor]=nil end
    end

    function E.Death(self)
        local actor=eventActor(self)
        if actor==nil then return end
        if E.Records[actor]~=2 then
            E.Records[actor]=2
            E.Clear(actor)
        end
    end

    function E.NearDeath(self,isNearDeath)
        local actor=eventActor(self)
        if actor==nil or E.Records[actor]==2 then return end
        local status=ESPReadActorField(actor,"HealthStatus")
        if ESPFinishedLastBreath~=nil and status==ESPFinishedLastBreath then
            E.Records[actor]=2
            E.Clear(actor)
        elseif isNearDeath==true or isNearDeath==1 then
            if E.Records[actor]~=1 then
                E.Records[actor]=1
                E.Clear(actor)
            end
        elseif isNearDeath==false or isNearDeath==0 then
            -- False can also accompany death. Do not equate it with rescue;
            -- require the original life result in the existing ESP pass too.
            if E.Records[actor]==1 then
                E.Records[actor]=3
                E.Clear(actor)
            end
        end
    end

    function E.Counted(actor)
        -- Keep the original counter's knocked-player behavior; only confirmed
        -- death adds an exclusion. Never change Frame.Entries[actor].Alive.
        return E.Records[actor]~=2
    end

    function E.Visible(actor,snapshot)
        local state=E.Records[actor]
        if state==2 or state==1 then return false end
        if state==3 then
            if not snapshot or not snapshot.Alive or snapshot.LifeState=="knocked" then return false end
            -- Preserve the original map-specific IsAlive/GetHealth priority.
            -- A stale zero HP field must not permanently hide a rescued pawn.
            -- Only a confirmed death event/status can set state 2.
            E.Records[actor]=nil
        end
        return snapshot and snapshot.Alive and snapshot.LifeState~="knocked"
    end

    function E.Project(pc,actor,state)
        local snapshot=ESPShared.GetFrameRecord(actor)
        if not E.Visible(actor,snapshot) then return nil,nil,false,"life" end
        local head,feet,onScreen,reason=ESPShared.ProjectActor(pc,actor,state)
        -- A native call can dispatch a lifecycle event during projection.
        if not E.Visible(actor,snapshot) then return nil,nil,false,"life" end
        return head,feet,onScreen,reason
    end

    function E.ClearIn(state,prune,actor)
        -- Reuse the existing pooled-widget cleanup. All keys except this
        -- actor's are kept, including actors beyond the display budget.
        for _,item in ipairs(state.Enemies) do
            if item.Character==actor then
                local key=item.Key
                local keep=setmetatable({[key]=false},{__index=function() return true end})
                state.Active[key]=nil
                state.Alive[key]=nil
                if state.LastProjected then state.LastProjected[key]=nil end
                prune(keep,keep)
            end
        end
    end

    -- Independent SLua multicast listeners. No CharacterBase method is changed.
    -- Add(function) returns an integer handle; Remove(handle) removes that
    -- listener only. See Tencent/sluaunreal LuaDelegate.cpp, LuaMultiDelegate.
    -- Insert this chunk inside the existing ESPShared.Events do/end block,
    -- replacing only the three BRPlayerCharacterBase handler overrides.
    local oldObserver=_G.__LunarESPEventObserver
    if oldObserver and oldObserver~=E and type(oldObserver.UnbindAll)=="function" then
        pcall(oldObserver.UnbindAll)
    end
    _G.__LunarESPEventObserver=E
    E.Bindings={}
    E.BindingCount=0
    E.BindingLimit=512
    E.ObserverDiagnostics={Bound=0,Unsupported=0,AddErrors=0,RemoveErrors=0}
    local observerGeneration=1
    local dispatchDepth=0
    local pendingAll=false
    local pendingActors={}

    local function observerMember(object,key)
        if object==nil then return nil end
        local ok,value=pcall(function() return object[key] end)
        if ok then return value end
    end
    local function observerValid(actor)
        if actor==nil then return false end
        if not slua or type(slua.isValid)~="function" then return false end
        local ok,yes=pcall(slua.isValid,actor)
        return ok and yes==true
    end
    local function removeBinding(actor,row)
        if E.Bindings[actor]~=row then return end
        E.Bindings[actor]=nil
        E.BindingCount=math.max(0,E.BindingCount-1)
        row.Active=false
        local tracked=_G.g_masterahsanyt_TrackedCharacters
        local key=tostring(actor)
        if tracked and tracked[key]==actor then tracked[key]=nil end
        row.Actor[1]=nil
        for _,owned in ipairs(row.Handles) do
            local remove=observerMember(owned.Delegate,"Remove")
            if type(remove)=="function" then
                local ok=pcall(remove,owned.Delegate,owned.Handle)
                if not ok then E.ObserverDiagnostics.RemoveErrors=E.ObserverDiagnostics.RemoveErrors+1 end
            end
        end
        row.Handles={}
    end
    local function flushObserverCleanup()
        if dispatchDepth~=0 then return end
        if pendingAll then
            pendingAll=false
            for actor,row in pairs(E.Bindings) do removeBinding(actor,row) end
            pendingActors={}
        else
            for actor in pairs(pendingActors) do
                pendingActors[actor]=nil
                local row=E.Bindings[actor]
                if row then removeBinding(actor,row) end
            end
        end
    end
    function E.UnbindAll()
        -- Removing a Lua delegate during its native multicast dispatch is
        -- unsafe in SLua. Invalidate now; flush on the next existing ESP pass.
        observerGeneration=observerGeneration+1
        pendingAll=true
        for _,row in pairs(E.Bindings) do row.Active=false end
        flushObserverCleanup()
    end
    function E.Unobserve(actor)
        local row=E.Bindings[actor]
        if not row then return end
        row.Active=false
        if dispatchDepth~=0 then pendingActors[actor]=true
        else removeBinding(actor,row) end
    end
    local eventSpecs={
        {Name="IsEnterNearDeathDelegate",Handler="NearDeath"},
        {Name="OnDeathDelegate",Handler="Death"},
        {Name="OnPawnRespawnDelegate",Handler="Spawn"}
    }
    function E.Observe(actor)
        if not Client or actor==nil then return false end
        if pendingAll or next(pendingActors)~=nil then flushObserverCleanup() end
        local row=E.Bindings[actor]
        if row then return row.Bound end
        if not observerValid(actor) then return false end
        -- A hard bound limits listener retention even if enumeration fails.
        -- Unsupported actors still use the original live-state fallback.
        if E.BindingCount>=E.BindingLimit then return false end
        row={Active=true,Generation=observerGeneration,
            Actor=setmetatable({actor},{__mode="v"}),Handles={},Bound=false}
        E.Bindings[actor]=row
        E.BindingCount=E.BindingCount+1
        -- Native class lifecycle stays untouched. Existing pawn discovery
        -- supplies tracking/maintenance, and native respawn delegates clear ESP.
        _G.g_masterahsanyt_TrackedCharacters=_G.g_masterahsanyt_TrackedCharacters or {}
        _G.g_masterahsanyt_TrackedCharacters[tostring(actor)]=actor
        if g_masterahsanyt_StartSettingsMaintenance then
            pcall(g_masterahsanyt_StartSettingsMaintenance,actor)
        end
        if not _G._BYPASS_DONE and type(_G._BYPASS_Execute)=="function" then
            pcall(_G._BYPASS_Execute)
        end
        for _,spec in ipairs(eventSpecs) do
            local delegate=observerMember(actor,spec.Name)
            local add=observerMember(delegate,"Add")
            local remove=observerMember(delegate,"Remove")
            if type(add)=="function" and type(remove)=="function" then
                local handler=spec.Handler
                local function observed(...)
                    local current=row.Actor[1]
                    if not row.Active or row.Generation~=observerGeneration
                        or _G.LunarESPEvents~=E or not observerValid(current) then return end
                    dispatchDepth=dispatchDepth+1
                    -- The existing state machine accepts self.Object. This
                    -- transient wrapper is never installed on a native class.
                    pcall(E[handler],{Object=current},...)
                    dispatchDepth=dispatchDepth-1
                    -- Cleanup is intentionally deferred until Observe/Sync.
                end
                local ok,handle=pcall(add,delegate,observed)
                if ok and type(handle)=="number" and handle>0 then
                    row.Handles[#row.Handles+1]={Delegate=delegate,Handle=handle}
                    row.Bound=true
                    E.ObserverDiagnostics.Bound=E.ObserverDiagnostics.Bound+1
                else
                    E.ObserverDiagnostics.AddErrors=E.ObserverDiagnostics.AddErrors+1
                end
            else
                E.ObserverDiagnostics.Unsupported=E.ObserverDiagnostics.Unsupported+1
            end
        end
        return row.Bound
    end
    function E.SyncObservedPawns(pawns)
        -- Called with the already-enumerated GetAllPlayerPawns result, never
        -- obtains a second actor list and never schedules another timer.
        flushObserverCleanup()
        for actor,row in pairs(E.Bindings) do
            -- Enumeration can temporarily omit a still-valid pawn. Keep its
            -- existing lifecycle listeners and death record so stale HP on
            -- return cannot resurrect ESP, and a real respawn while omitted
            -- can still release the record. Native invalidation/world reset
            -- removes these bounded listeners; no new poll or timer is added.
            if not observerValid(actor) then
                E.Unobserve(actor)
                E.Records[actor]=nil
            end
        end
        -- Native arrays are also observed by the existing GetFrameRecord
        -- pass. Even an unavailable/non-table list must release invalid rows.
        if type(pawns)~="table" then return end
        for _,actor in pairs(pawns) do
            if actor~=nil then E.Observe(actor) end
        end
    end

end

-- Bot cache uses the same actor/player key as pruning, with replication retries.
local function g_masterahsanyt_ESPIsBot(character, key, providedCache, providedNow)
    if not g_masterahsanyt_ESPValid(character) then return false end
    key = key or g_masterahsanyt_ESPGetPlayerKey(character)
    local cache = providedCache or g_masterahsanyt_ShotESP._BotCache
    local now = providedNow or g_masterahsanyt_ShotESP.Now
    local entry = cache[key]
    if entry and now >= entry.Clock and now - entry.Clock < 2.0 then return entry.Value end
    local result = nil
    local function take(v)
        if result == nil and (v == true or v == false or v == 1 or v == 0) then
            result = (v == true or v == 1)
        end
    end
    pcall(function() if Game and Game.IsAI then take(Game:IsAI(character)) end end)
    if result == nil then pcall(function() take(character.bIsAI) end) end
    if result == nil then pcall(function() if character.IsBot then take(character:IsBot()) end end) end
    if result == nil then
        local ps = g_masterahsanyt_ESPGetPlayerState(character)
        if ps then
            pcall(function() take(ps.bIsABot) end)
            pcall(function() take(ps.bIsBot) end)
            pcall(function() take(ps.bIsAI) end)
            if result == nil then pcall(function() if ps.IsBot then take(ps:IsBot()) end end) end
        end
    end
    -- Unresolved replication data is never cached as a permanent false.
    cache[key] = result ~= nil and {Value=result, Clock=now} or nil
    return result == true
end

-- ESP actor position made by @Masterpiece2025
local function g_masterahsanyt_ESPActorLocation(character)
    local loc = nil
    if not g_masterahsanyt_ESPValid(character) then return nil end
    pcall(function()
        if character.K2_GetActorLocation then loc = character:K2_GetActorLocation()
        elseif Game and Game.GetActorLocation then loc = Game:GetActorLocation(character) end
    end)
    return loc
end

-- ESP distance calculation made by @Masterpiece2025
local function g_masterahsanyt_ESPDistanceMeters(a,b)
    local ax,ay,az=ESPShared.VectorValues(a)
    local bx,by,bz=ESPShared.VectorValues(b)
    if not ax or not bx then return math.huge end
    local dx,dy,dz=ax-bx,ay-by,az-bz
    return math.sqrt(dx*dx+dy*dy+dz*dz)/100.0
end


-- A memo lives for one scheduler callback only.
-- Callback-local values never retain actors, controllers or native locations
-- after Finish. The bounded pool keeps only reusable vector buffers.
ESPShared.Frame={Active=false,Entries={},Pool={},PoolLimit=256,Now=0,ViewAt=-999,Controllers={},Transforms={},TransformPool={}}
function ESPShared.Frame.Finish()
    local frame=ESPShared.Frame
    for actor,entry in pairs(frame.Entries) do
        frame.Entries[actor]=nil
        entry.Location=nil;entry.LocationX=nil;entry.LocationY=nil;entry.LocationZ=nil
        entry.DistanceOrigin=nil;entry.DistanceSquared=nil;entry.DistanceMeters=nil
        entry.Alive=false;entry.Projected=false;entry.OnScreen=false
        entry.HasHead=false;entry.HasFeet=false;entry.PC=nil
        if #frame.Pool<frame.PoolLimit then frame.Pool[#frame.Pool+1]=entry end
    end
    for pc in pairs(frame.Controllers) do frame.Controllers[pc]=nil end
    for state,value in pairs(frame.Transforms) do
        frame.Transforms[state]=nil
        if #frame.TransformPool<4 then frame.TransformPool[#frame.TransformPool+1]=value end
    end
    frame.DistanceOrigin=nil;frame.OriginX=nil;frame.OriginY=nil;frame.OriginZ=nil
    frame.Pawns=nil;frame.Active=false;frame.V1CanvasChecked=false
end
function ESPShared.Frame.Begin(now)
    ESPShared.Frame.Finish()
    ESPShared.Frame.Now=now;ESPShared.Frame.Active=true
end
function ESPShared.GetFrameRecord(actor)
    local frame=ESPShared.Frame
    local entry=frame.Active and frame.Entries[actor]
    if entry then return entry end
    if ESPShared.Events.Observe then ESPShared.Events.Observe(actor) end
    entry=frame.Active and table.remove(frame.Pool) or nil
    if not entry then entry={} end
    entry.Alive,entry.LifeState=g_masterahsanyt_ESPIsAlive(actor)
    entry.Projected=false;entry.OnScreen=false;entry.HasHead=false;entry.HasFeet=false
    entry.Location=entry.Alive and g_masterahsanyt_ESPActorLocation(actor) or nil
    entry.LocationX,entry.LocationY,entry.LocationZ=ESPShared.VectorValues(entry.Location)
    if not entry.LocationX then entry.Location=nil end
    if frame.Active and actor~=nil then frame.Entries[actor]=entry end
    return entry
end
function ESPShared.GetFramePawns()
    if ESPShared.Frame.Active and ESPShared.Frame.Pawns then return ESPShared.Frame.Pawns end
    local pawns
    pcall(function() if Game and Game.GetAllPlayerPawns then pawns=Game:GetAllPlayerPawns() end end)
    -- The native CharacterBase already maintains this public registry.
    -- Read it only when the engine pawn getter is unavailable; no native
    -- AddCharacter/RemoveCharacter or lifecycle method is replaced.
    if not pawns and GameplayData then
        if type(GameplayData.GetAllPlayerCharacters)=="function" then
            pcall(function()pawns=GameplayData.GetAllPlayerCharacters()end)
        end
        if not pawns and type(GameplayData.GetAllCharacters)=="function" then
            pcall(function()pawns=GameplayData.GetAllCharacters()end)
        end
    end
    if ESPShared.Frame.Active then ESPShared.Frame.Pawns=pawns end
    local E=ESPShared.Events
    local now=ESPShared.Frame.Active and ESPShared.Frame.Now or g_masterahsanyt_ESPNow()
    if E.SyncObservedPawns and (not E.SyncDue or now>=E.SyncDue or now<(E.SyncClock or now)) then
        E.SyncObservedPawns(pawns);E.SyncDue=now+1;E.SyncClock=now
    end
    return pawns
end
function ESPShared.DistanceSquaredFrom(entry,origin)
    if not entry or not entry.LocationX then return math.huge end
    local frame=ESPShared.Frame
    if frame.Active and entry.DistanceOrigin==origin and entry.DistanceSquared~=nil then return entry.DistanceSquared end
    local x,y,z
    if frame.Active and frame.DistanceOrigin==origin then
        x,y,z=frame.OriginX,frame.OriginY,frame.OriginZ
    else
        x,y,z=ESPShared.VectorValues(origin)
        if frame.Active then frame.DistanceOrigin=origin;frame.OriginX=x;frame.OriginY=y;frame.OriginZ=z end
    end
    if not x then
        if frame.Active then entry.DistanceOrigin=origin;entry.DistanceSquared=math.huge;entry.DistanceMeters=nil end
        return math.huge
    end
    local dx,dy,dz=x-entry.LocationX,y-entry.LocationY,z-entry.LocationZ
    local squared=dx*dx+dy*dy+dz*dz
    if frame.Active then entry.DistanceOrigin=origin;entry.DistanceSquared=squared;entry.DistanceMeters=nil end
    return squared
end
function ESPShared.DistanceMetersFrom(entry,origin)
    local squared=ESPShared.DistanceSquaredFrom(entry,origin)
    if ESPShared.Frame.Active and entry.DistanceMeters~=nil then return entry.DistanceMeters end
    local distance=math.sqrt(squared)/100.0
    if ESPShared.Frame.Active then entry.DistanceMeters=distance end
    return distance
end
function ESPShared.InRange(entry,origin,maxRange)
    if not ESPShared.Finite(maxRange) or maxRange<=0 then return ESPShared.DistanceMetersFrom(entry,origin)<=maxRange end
    local squared=ESPShared.DistanceSquaredFrom(entry,origin)
    if squared==math.huge then return false end
    local limit=maxRange*100.0;limit=limit*limit
    -- Preserve the original sqrt/division decision at floating-point boundaries.
    if math.abs(squared-limit)<=math.max(1,limit)*1e-12 then
        return ESPShared.DistanceMetersFrom(entry,origin)<=maxRange
    end
    return squared<limit
end
function ESPShared.ProjectionControllerValid(pc)
    if pc==nil then return false end
    local frame=ESPShared.Frame
    if frame.Active then
        local cached=frame.Controllers[pc]
        if cached~=nil then return cached end
        local valid=g_masterahsanyt_ESPValid(pc);frame.Controllers[pc]=valid;return valid
    end
    return g_masterahsanyt_ESPValid(pc)
end
function ESPShared.CanvasTransform(state)
    local frame=ESPShared.Frame
    local value=frame.Active and frame.Transforms[state]
    local rx,ry,rox,roy=state.CanvasScaleX,state.CanvasScaleY,state.CanvasOffsetX,state.CanvasOffsetY
    if not value or value.RX~=rx or value.RY~=ry or value.ROX~=rox or value.ROY~=roy then
        value=value or (frame.Active and table.remove(frame.TransformPool)) or {}
        value.RX=rx;value.RY=ry;value.ROX=rox;value.ROY=roy
        value.SX=ESPShared.SafeNumber(rx,1,0.00001,100)
        value.SY=ESPShared.SafeNumber(ry,1,0.00001,100)
        value.OX=ESPShared.SafeNumber(rox,0,-1e7,1e7)
        value.OY=ESPShared.SafeNumber(roy,0,-1e7,1e7)
        if frame.Active then frame.Transforms[state]=value end
    end
    return value.SX,value.SY,value.OX,value.OY
end
function ESPShared.AssignProbeVector(vector,x,y,z)
    vector.X=x;vector.Y=y;vector.Z=z
end
function ESPShared.UpdateProbeVector(vector,x,y,z)
    if vector and pcall(ESPShared.AssignProbeVector,vector,x,y,z) then return vector end
    return g_masterahsanyt_ESPV3(x,y,z)
end

-- Validate all cached candidates before display caps. Reuse the list and alive
-- map, so dead/out-of-range actors are pruned on the next scheduled HUD update.
local function g_masterahsanyt_ESPFilterEnemies(list, myLocation, maxRange, alive)
    for key in pairs(alive) do alive[key]=nil end
    local count,kept,realCount,botCount=#list,0,0,0
    maxRange=tonumber(maxRange) or 450.0
    if maxRange~=maxRange or maxRange<=0 or maxRange==math.huge then maxRange=450.0 end
    for i=1,count do
        local item=list[i]
        local character=item and item.Character
        local snapshot=item and item.Key and ESPShared.GetFrameRecord(character)
        if snapshot and snapshot.Alive and ESPShared.Events.Counted(character) then
            local location=snapshot.Location
            local distance=ESPShared.DistanceMetersFrom(snapshot,myLocation)
            if distance<=maxRange then
                item.Distance=distance
                kept=kept+1;list[kept]=item;alive[item.Key]=true
                if item.IsBot then botCount=botCount+1 else realCount=realCount+1 end
            end
        end
    end
    for i=kept+1,count do list[i]=nil end
    return realCount,botCount
end

-- ESP character vertical bounds made by @Masterpiece2025
local function g_masterahsanyt_ESPGetCharacterVerticalBounds(character,cachedLocation)
    if not g_masterahsanyt_ESPValid(character) then return nil, nil end

    local center, halfHeight = nil, nil
    local capsule = nil

    pcall(function()
        if character.GetCapsuleComponent then
            capsule = character:GetCapsuleComponent()
        elseif character.CapsuleComponent then
            capsule = character.CapsuleComponent
        end
    end)

    if capsule and g_masterahsanyt_ESPValid(capsule) then
        pcall(function()
            if capsule.K2_GetComponentLocation then
                center = capsule:K2_GetComponentLocation()
            elseif capsule.GetComponentLocation then
                center = capsule:GetComponentLocation()
            end

            if capsule.GetScaledCapsuleHalfHeight then
                halfHeight = capsule:GetScaledCapsuleHalfHeight()
            elseif capsule.GetUnscaledCapsuleHalfHeight then
                halfHeight = capsule:GetUnscaledCapsuleHalfHeight()
            elseif capsule.CapsuleHalfHeight then
                halfHeight = capsule.CapsuleHalfHeight
            end
        end)
    end

    local cx,cy,cz=ESPShared.VectorValues(center)
    if center and not cx then center=nil end
    if not center then center=cachedLocation end
    if not center then
        pcall(function()
            if character.K2_GetActorLocation then
                center = character:K2_GetActorLocation()
            end
        end)
    end

    if not center then
        pcall(function()
            if Game and Game.GetActorLocation then
                center = Game:GetActorLocation(character)
            end
        end)
    end

    if not cx then cx,cy,cz=ESPShared.VectorValues(center) end
    if not cx then return nil,nil end

    halfHeight=tonumber(halfHeight)
    if not ESPShared.Finite(halfHeight) or halfHeight<10 or halfHeight>200 then
        halfHeight = 85
        pcall(function()
            if character.bIsCrouched then halfHeight = 60 end
            if character.IsProne and character:IsProne() then halfHeight = 25 end
        end)
    end

    return center, halfHeight, cx, cy, cz
end

-- ESP head and feet position made by @Masterpiece2025
local function g_masterahsanyt_ESPGetCharacterBoxLocs(character,cachedLocation)
    local center, halfHeight, x, y, z = g_masterahsanyt_ESPGetCharacterVerticalBounds(character,cachedLocation)
    if not x or not halfHeight then return nil,nil end

    local headLoc = g_masterahsanyt_ESPV3(
        x,
        y,
        z + halfHeight
    )

    local feetLoc = g_masterahsanyt_ESPV3(
        x,
        y,
        z - halfHeight
    )

    return headLoc, feetLoc, center
end

-- ESP head position made by @Masterpiece2025

-- ESP feet position made by @Masterpiece2025

-- Bounded inactive HUD widgets. Records retain native widget/slot structure,
-- never an enemy key, actor, name, delegate, bone mesh or controller. Collapsed
-- widgets stay under the same canvas so reuse does not allocate CanvasSlots.
local ESPWidgetPool={}
do
local shapes={
    Line={Fields={"Widget","Slot","PosVec","SizeVec","VectorReuseDisabled"},Check={"Widget","Slot"},Limit=256},
    NameV2={Fields={"Widget","Text","DistanceText","TextSlot","DistanceSlot","Slot"},
        Check={"Widget","Text","DistanceText","TextSlot","DistanceSlot","Slot"},Limit=16},
    NameV1={Fields={"Widget","BottomLine","HealthBg","HealthFill","Text","DistanceText",
        "LineSlot","HealthBgSlot","HealthFillSlot","TextSlot","DistanceSlot","Slot","Groups"},
        Check={"Widget","BottomLine","HealthBg","HealthFill","Text","DistanceText",
        "LineSlot","HealthBgSlot","HealthFillSlot","TextSlot","DistanceSlot","Slot"},Limit=16},
    Decor={Fields={"Widget","Slot","Groups"},Check={"Widget","Slot"},Limit=8},
    Header={Fields={"Widget","Slot","Groups"},Check={"Widget","Slot"},Limit=8},
}
local function remove(widget,pool)
    if pool and pool.Remove then pool.Remove(widget)
    elseif widget then pcall(function() widget:RemoveFromParent() end) end
end
local function weight(data)
    local count=data.Text and (data.BottomLine and 6 or 3) or 1
    if data.Groups then
        for _,group in pairs(data.Groups) do count=count+#group end
    end
    return count
end
local function resetGroups(groups)
    if not groups then return end
    for _,group in pairs(groups) do
        for field in pairs(group) do if type(field)~="number" then group[field]=nil end end
        for _,piece in ipairs(group) do
            local w,s,pv,sv,disabled=piece.Widget,piece.Slot,piece.PosVec,piece.SizeVec,piece.VectorReuseDisabled
            for field in pairs(piece) do piece[field]=nil end
            piece.Widget,piece.Slot,piece.PosVec,piece.SizeVec,piece.VectorReuseDisabled=w,s,pv,sv,disabled
            piece.Visible=false
        end
    end
end
function ESPWidgetPool.New(capacity)
    return {Bins={},Canvas=nil,Enabled=true,Weight=0,Capacity=capacity,
        Reused=0,Released=0,Created=0,Discarded=0}
end
ESPWidgetPool.V2=ESPWidgetPool.New(1024)
ESPWidgetPool.V1=ESPWidgetPool.New(256)
function ESPWidgetPool.Flush(pool)
    for kind,bin in pairs(pool.Bins) do
        for i=#bin,1,-1 do
            local item=bin[i];bin[i]=nil;remove(item.Widget,pool)
            for key in pairs(item) do item[key]=nil end
        end
        pool.Bins[kind]=nil
    end
    pool.Canvas=nil;pool.Weight=0
end
function ESPWidgetPool.Tag(pool,kind,canvas,data)
    if pool.Canvas~=canvas then ESPWidgetPool.Flush(pool);pool.Canvas=canvas end
    data.PoolOwner=pool;data.PoolKind=kind;data.PoolCanvas=canvas
    pool.Created=pool.Created+1
    return data
end
function ESPWidgetPool.Release(data)
    if data.PoolReleased then return true end
    local pool,kind,canvas=data.PoolOwner,data.PoolKind,data.PoolCanvas
    if not pool or not pool.Enabled or pool.Canvas~=canvas or data.Broken
        or not g_masterahsanyt_ESPValid(data.Widget) then return false end
    local shape=shapes[kind]
    if not shape then return false end
    local bin=pool.Bins[kind]
    if not bin then bin={};pool.Bins[kind]=bin end
    local cost=weight(data)
    if #bin>=shape.Limit or pool.Weight+cost>pool.Capacity then return false end
    local ok=pcall(function()
        data.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
        if data.Text then data.Text:SetText("") end
        if data.DistanceText then data.DistanceText:SetText("") end
        if data.Groups then
            for _,group in pairs(data.Groups) do
                for _,piece in ipairs(group) do
                    if piece.Broken then error("POOL_BROKEN_PIECE") end
                    if piece.Visible~=false then
                        piece.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
                    end
                end
            end
        end
    end)
    if not ok then return false end
    resetGroups(data.Groups)
    local item={Weight=cost}
    for _,field in ipairs(shape.Fields) do item[field]=data[field] end
    -- Clear even caller-added fields so a reference never follows another enemy.
    for field in pairs(data) do data[field]=nil end
    data.PoolReleased=true
    bin[#bin+1]=item;pool.Weight=pool.Weight+cost;pool.Released=pool.Released+1
    return true
end
function ESPWidgetPool.Take(pool,kind,canvas)
    if pool.Canvas~=canvas then ESPWidgetPool.Flush(pool);pool.Canvas=canvas end
    if not pool.Enabled then return nil end
    local shape,bin=shapes[kind],pool.Bins[kind]
    if not shape or not bin then return nil end
    while #bin>0 do
        local item=bin[#bin];bin[#bin]=nil;pool.Weight=pool.Weight-item.Weight
        local valid=true
        for _,field in ipairs(shape.Check) do
            if not g_masterahsanyt_ESPValid(item[field]) then valid=false;break end
        end
        if valid and item.Groups then
            for _,group in pairs(item.Groups) do
                for _,piece in ipairs(group) do
                    if not g_masterahsanyt_ESPValid(piece.Widget) or not g_masterahsanyt_ESPValid(piece.Slot) then
                        valid=false;break
                    end
                end
                if not valid then break end
            end
        end
        -- Missing bindings or externally detached/reparented widgets fall back
        -- to normal construction, rather than assuming their CanvasSlot works.
        if valid then
            local ok,parent=pcall(function() return item.Widget:GetParent() end)
            valid=ok and parent==canvas
        end
        if valid then
            local data={PoolOwner=pool,PoolKind=kind,PoolCanvas=canvas}
            for _,field in ipairs(shape.Fields) do data[field]=item[field] end
            resetGroups(data.Groups)
            pool.Reused=pool.Reused+1
            return data
        end
        remove(item.Widget,pool);pool.Discarded=pool.Discarded+1
        for key in pairs(item) do item[key]=nil end
    end
    return nil
end
end

-- ESP widget destroy made by @Masterpiece2025
local function g_masterahsanyt_ESPDestroyWidgetData(data)
    if not data then return end
    if ESPWidgetPool.Release(data) then return end
    for _, field in ipairs({"Widget", "Container", "Text", "DistanceText"}) do
        local widget=data[field]
        if g_masterahsanyt_ESPValid(widget) then
            pcall(function() widget:RemoveFromParent() end)
        end
    end
end

-- ESP widget cleanup made by @Masterpiece2025
local function g_masterahsanyt_ESPResetWidgets()
    -- Shared text-style/canvas cache; the ESP V2 renderer has been removed.
    local state=g_masterahsanyt_ShotESP
    state.Canvas=nil;state.RootUI=nil;state.TemplateFont=nil
    state.TemplateFontObject=nil;state.TemplateTypeface=nil;state.TemplateColorAndOpacity=nil
    ESPWidgetPool.Flush(ESPWidgetPool.V2)
end

-- ESP HUD canvas made by @Masterpiece2025
local function g_masterahsanyt_ESPGetCanvas()
    if g_masterahsanyt_ESPValid(g_masterahsanyt_ShotESP.Canvas) then return g_masterahsanyt_ShotESP.Canvas end
    local root = nil
    pcall(function()
        local InGameUITools = require("GameLua.Mod.BaseMod.Common.UI.InGameUITools")
        if InGameUITools and InGameUITools.GetMainControlBaseUI then root = InGameUITools.GetMainControlBaseUI() end
    end)
    if not g_masterahsanyt_ESPValid(root) then return nil end
    g_masterahsanyt_ShotESP.RootUI = root
    local canvas = nil
    pcall(function()
        if g_masterahsanyt_ESPValid(root.CanvasPanel_0) then canvas = root.CanvasPanel_0
        elseif g_masterahsanyt_ESPValid(root.CanvasPanel_42) then canvas = root.CanvasPanel_42 end
    end)
    if g_masterahsanyt_ESPValid(canvas) then g_masterahsanyt_ShotESP.Canvas = canvas return canvas end
    return nil
end

-- Discover a valid FontObject from existing HUD TextBlocks so dynamic TextBlocks always render glyphs
local function g_masterahsanyt_ESPGetTemplateTextStyle()
    if g_masterahsanyt_ESPValid(g_masterahsanyt_ShotESP.TemplateFontObject) then
        return g_masterahsanyt_ShotESP.TemplateFont
    end

    local visited = 0
    local function scanWidget(w, depth)
        if not w or depth > 6 or visited > 250 then return false end
        if not g_masterahsanyt_ESPValid(w) then return false end
        visited = visited + 1

        local found = false
        pcall(function()
            if w.SetText and w.SetFont and w.Font then
                local f = w.Font
                if f and g_masterahsanyt_ESPValid(f.FontObject) then
                    g_masterahsanyt_ShotESP.TemplateFont = f
                    g_masterahsanyt_ShotESP.TemplateFontObject = f.FontObject
                    pcall(function() g_masterahsanyt_ShotESP.TemplateTypeface = f.TypefaceFontName end)
                    pcall(function() g_masterahsanyt_ShotESP.TemplateColorAndOpacity = w.ColorAndOpacity end)
                    found = true
                end
            end
        end)
        if found then return true end

        local childCount = 0
        pcall(function() if w.GetChildrenCount then childCount = tonumber(w:GetChildrenCount()) or 0 end end)
        for i = 0, childCount - 1 do
            local child = nil
            pcall(function() child = w:GetChildAt(i) end)
            if child and scanWidget(child, depth + 1) then return true end
        end

        local treeRoot = nil
        pcall(function() if w.WidgetTree and w.WidgetTree.RootWidget then treeRoot = w.WidgetTree.RootWidget end end)
        if treeRoot and treeRoot ~= w and scanWidget(treeRoot, depth + 1) then return true end

        return false
    end

    local canvas = g_masterahsanyt_ESPGetCanvas()
    if canvas then scanWidget(canvas, 0) end
    if not g_masterahsanyt_ESPValid(g_masterahsanyt_ShotESP.TemplateFontObject) and g_masterahsanyt_ESPValid(g_masterahsanyt_ShotESP.RootUI) then
        scanWidget(g_masterahsanyt_ShotESP.RootUI, 0)
    end

    if not g_masterahsanyt_ESPValid(g_masterahsanyt_ShotESP.TemplateFontObject) and slua and slua.loadObject then
        for _, path in ipairs({
            "/Engine/EngineFonts/Roboto.Roboto",
            "/Engine/EngineFonts/Roboto",
            "/Engine/EngineFonts/DroidSansFallback.DroidSansFallback"
        }) do
            local ok, obj = pcall(slua.loadObject, path)
            if ok and g_masterahsanyt_ESPValid(obj) then
                g_masterahsanyt_ShotESP.TemplateFontObject = obj
                break
            end
        end
    end

    return g_masterahsanyt_ShotESP.TemplateFont
end

-- ESP viewport size made by @Masterpiece2025
local function g_masterahsanyt_ESPViewport(pc)
    local w,h
    local function take(x,y)
        x,y=tonumber(x),tonumber(y)
        if ESPShared.Finite(x) and ESPShared.Finite(y) and x>200 and y>200 and x<1e6 and y<1e6 then w,h=x,y;return true end
    end
    pcall(function()
        if WidgetLayoutLibrary and WidgetLayoutLibrary.GetViewportSize then
            local v=WidgetLayoutLibrary.GetViewportSize(pc);if v then take(v.X,v.Y) end
        end
    end)
    if not w then pcall(function() local x,y=pc:GetViewportSize();take(x,y) end) end
    if not w then pcall(function() local v=g_masterahsanyt_ESPV2(0,0);pc:GetViewportSize(v);take(v.X,v.Y) end) end
    if not w then pcall(function() local x,y=pc:GetViewportSize(0,0);take(x,y) end) end
    return w or 2400.0,h or 1080.0
end

-- ESP HUD canvas made by @Masterpiece2025
local function g_masterahsanyt_ESPGetCanvasLocalSize()
    local canvas = g_masterahsanyt_ESPGetCanvas()
    if not g_masterahsanyt_ESPValid(canvas) then return nil, nil end

    local cw, ch = nil, nil
    pcall(function()
        local geo = canvas:GetCachedGeometry()
        if not geo then return end

        local size = nil
        if geo.GetLocalSize then
            size = geo:GetLocalSize()
        elseif SlateBlueprintLibrary and SlateBlueprintLibrary.GetLocalSize then
            size = SlateBlueprintLibrary.GetLocalSize(geo)
        end

        if size and ESPShared.Finite(size.X) and ESPShared.Finite(size.Y) and size.X > 100 and size.Y > 100 then
            cw, ch = tonumber(size.X), tonumber(size.Y)
        end
    end)

    return cw, ch
end

-- ESP canvas transform made by @Masterpiece2025
local function g_masterahsanyt_ESPUpdateCanvasTransform(pc)
    local canvas = g_masterahsanyt_ESPGetCanvas()
    if not g_masterahsanyt_ESPValid(canvas) then return false end

    local calibrated = false

    pcall(function()
        if SlateBlueprintLibrary and SlateBlueprintLibrary.AbsoluteToLocal then
            local geo = canvas:GetCachedGeometry()
            if geo then
                local p0 = SlateBlueprintLibrary.AbsoluteToLocal(
                    geo,
                    g_masterahsanyt_ESPV2(0, 0)
                )
                local p1 = SlateBlueprintLibrary.AbsoluteToLocal(
                    geo,
                    g_masterahsanyt_ESPV2(100, 100)
                )

                if p0 and p1
                    and ESPShared.Finite(p0.X) and ESPShared.Finite(p0.Y)
                    and ESPShared.Finite(p1.X) and ESPShared.Finite(p1.Y)
                    and math.abs(p0.X)<1e7 and math.abs(p0.Y)<1e7
                    and p1.X>p0.X and p1.Y>p0.Y
                    and p1.X-p0.X<10000 and p1.Y-p0.Y<10000 then

                    g_masterahsanyt_ShotESP.CanvasScaleX = (p1.X - p0.X) / 100.0
                    g_masterahsanyt_ShotESP.CanvasScaleY = (p1.Y - p0.Y) / 100.0
                    g_masterahsanyt_ShotESP.CanvasOffsetX = p0.X
                    g_masterahsanyt_ShotESP.CanvasOffsetY = p0.Y
                    calibrated = true
                end
            end
        end
    end)

    if not calibrated then
        local scale = 1.0
        pcall(function()
            if WidgetLayoutLibrary and WidgetLayoutLibrary.GetViewportScale then
                local s = WidgetLayoutLibrary.GetViewportScale(pc)
                if ESPShared.Finite(s) and s>=0.01 and s<=100 then
                    scale = s
                end
            end
        end)

        g_masterahsanyt_ShotESP.CanvasScaleX = 1.0 / scale
        g_masterahsanyt_ShotESP.CanvasScaleY = 1.0 / scale
        g_masterahsanyt_ShotESP.CanvasOffsetX = 0.0
        g_masterahsanyt_ShotESP.CanvasOffsetY = 0.0
    end

    return true
end

-- ESP world to HUD projection made by @Masterpiece2025
local function g_masterahsanyt_ESPProject(pc,worldLoc,state)
    local frame=ESPShared.Frame
    -- Skeleton results own their output; only the immediate raw scratch is shared.
    if not frame.RawPixel then frame.RawPixel=g_masterahsanyt_ESPV2(0,0) end
    local pix=ESPShared.ProjectRaw(pc,worldLoc,frame.Active and frame.RawPixel or nil)
    if not pix then return nil end
    local sx,sy,ox,oy=ESPShared.CanvasTransform(state or g_masterahsanyt_ShotESP)
    return g_masterahsanyt_ESPV2(pix.X*sx+ox,pix.Y*sy+oy)
end

-- Fresh projections deliberately avoid screen-space lerp: it adds camera lag
-- and desynchronizes the capsule outline from the independently projected bones.

local function g_masterahsanyt_ESPActorOnScreen(head,feet,minX,minY,maxX,maxY)
    local function usable(p)
        return p and ESPShared.Finite(p.X) and ESPShared.Finite(p.Y)
    end
    head=usable(head) and head or nil;feet=usable(feet) and feet or nil
    if not head and not feet then return false end
    head=head or feet;feet=feet or head
    return math.max(head.X,feet.X)>=minX and math.min(head.X,feet.X)<=maxX
        and math.max(head.Y,feet.Y)>=minY and math.min(head.Y,feet.Y)<=maxY
end

function ESPShared.ViewSize(pc)
    local now=ESPShared.Frame.Active and ESPShared.Frame.Now or g_masterahsanyt_ESPNow()
    if not ESPShared.Frame.Active or ESPShared.Frame.ViewPC~=pc or now<ESPShared.Frame.ViewAt or now-ESPShared.Frame.ViewAt>=0.25 then
        ESPShared.Frame.ViewW,ESPShared.Frame.ViewH=g_masterahsanyt_ESPViewport(pc)
        ESPShared.Frame.ViewPC=pc;ESPShared.Frame.ViewAt=now
    end
    return ESPShared.Frame.ViewW,ESPShared.Frame.ViewH
end
function ESPShared.NativeProject(pc,location,pix)
    return pc:ProjectWorldLocationToScreen(location,pix,true)
end
function ESPShared.ActorProbeLocations(actor,entry)
    local center,height,x,y,z=g_masterahsanyt_ESPGetCharacterVerticalBounds(actor,entry.Location)
    if not x or not height then return nil,nil end
    entry.WorldHead=ESPShared.UpdateProbeVector(entry.WorldHead,x,y,z+height)
    entry.WorldFeet=ESPShared.UpdateProbeVector(entry.WorldFeet,x,y,z-height)
    return entry.WorldHead,entry.WorldFeet
end
function ESPShared.ProjectRaw(pc,location,pix)
    if not ESPShared.VectorValues(location) or not ESPShared.ProjectionControllerValid(pc) then return nil end
    pix=pix or g_masterahsanyt_ESPV2(0,0);pix.X=0;pix.Y=0
    local ok,result,out=pcall(ESPShared.NativeProject,pc,location,pix)
    if out then pix=out end
    local good,x,y=pcall(function() return tonumber(pix.X),tonumber(pix.Y) end)
    if not ok or not good or not ESPShared.Finite(x) or not ESPShared.Finite(y) or math.abs(x)>=1e7 or math.abs(y)>=1e7 then return nil,"unavailable" end
    if result==false or result==0 then return nil,"offscreen" end
    if result~=true and result~=1 and not (result==nil and (x~=0 or y~=0)) then return nil,"unavailable" end
    return pix,"visible"
end
function ESPShared.ProbeActor(pc,actor)
    local entry=ESPShared.GetFrameRecord(actor)
    if entry.Projected and entry.PC==pc then return entry end
    entry.Projected=true;entry.PC=pc;entry.OnScreen=false;entry.ProjectionReason="unavailable"
    if not entry.Alive or not entry.Location then return entry end
    local ok,head,feet=pcall(ESPShared.ActorProbeLocations,actor,entry)
    if not ok then return entry end
    entry.RawHead=entry.RawHead or g_masterahsanyt_ESPV2(0,0)
    entry.RawFeet=entry.RawFeet or g_masterahsanyt_ESPV2(0,0)
    local hp,hr=ESPShared.ProjectRaw(pc,head,entry.RawHead)
    local fp,fr=ESPShared.ProjectRaw(pc,feet,entry.RawFeet)
    if hp then entry.RawHead=hp end;if fp then entry.RawFeet=fp end
    entry.HasHead=hp~=nil;entry.HasFeet=fp~=nil
    local width,height=ESPShared.ViewSize(pc)
    entry.OnScreen=g_masterahsanyt_ESPActorOnScreen(hp,fp,0,0,width,height)
    if entry.OnScreen then entry.ProjectionReason="visible"
    elseif hp or fp or hr=="offscreen" or fr=="offscreen" then entry.ProjectionReason="offscreen" end
    return entry
end
function ESPShared.CanvasBounds(pc,state)
    local width,height=ESPShared.ViewSize(pc)
    local sx,sy,ox,oy=ESPShared.CanvasTransform(state)
    local maxX,maxY=ox+width*sx,oy+height*sy
    if ESPShared.Finite(state.ViewportW) and state.ViewportW>1 then maxX=math.min(maxX,ox+state.ViewportW) end
    if ESPShared.Finite(state.ViewportH) and state.ViewportH>1 then maxY=math.min(maxY,oy+state.ViewportH) end
    return ox,oy,maxX,maxY
end
function ESPShared.ProjectActor(pc,actor,state)
    local entry=ESPShared.ProbeActor(pc,actor)
    if not entry.OnScreen then return nil,nil,false,entry.ProjectionReason end
    local sx,sy,ox,oy=ESPShared.CanvasTransform(state)
    local prefix=state==g_masterahsanyt_ShotESP and "V2" or "V1"
    local function convert(raw,field)
        local p=entry[field] or g_masterahsanyt_ESPV2(0,0);entry[field]=p
        p.X=raw.X*sx+ox;p.Y=raw.Y*sy+oy;return p
    end
    local head=entry.HasHead and convert(entry.RawHead,prefix.."Head") or nil
    local feet=entry.HasFeet and convert(entry.RawFeet,prefix.."Feet") or nil
    local minX,minY,maxX,maxY=ESPShared.CanvasBounds(pc,state)
    local visible=g_masterahsanyt_ESPActorOnScreen(head,feet,minX,minY,maxX,maxY)
    return head,feet,visible,visible and "visible" or "offscreen"
end


-- ESP text setter with FText conversion fallback

-- ESP font style made by @Masterpiece2025
local function g_masterahsanyt_ESPSetFont(textWidget, size)
    if not g_masterahsanyt_ESPValid(textWidget) then return end
    g_masterahsanyt_ESPGetTemplateTextStyle()
    pcall(function()
        local f = textWidget.Font or g_masterahsanyt_ShotESP.TemplateFont
        if f then
            if g_masterahsanyt_ESPValid(g_masterahsanyt_ShotESP.TemplateFontObject) then
                pcall(function() f.FontObject = g_masterahsanyt_ShotESP.TemplateFontObject end)
            end
            if g_masterahsanyt_ShotESP.TemplateTypeface then
                pcall(function() f.TypefaceFontName = g_masterahsanyt_ShotESP.TemplateTypeface end)
            end
            pcall(function() f.Size = size end)
            if f.OutlineSettings then
                pcall(function()
                    local os = f.OutlineSettings
                    os.OutlineSize = 0
                    os.OutlineColor = ESP_TEXT_CLEAR
                    f.OutlineSettings = os
                end)
            end
            pcall(function() textWidget:SetFont(f) end)
            pcall(function() textWidget.Font = f end)
        end
        if textWidget.SetShadowOffset then
            pcall(function() textWidget:SetShadowOffset(g_masterahsanyt_ESPV2(0.0,0.0)) end)
        end
        if textWidget.SetShadowColorAndOpacity then
            pcall(function() textWidget:SetShadowColorAndOpacity(ESP_TEXT_CLEAR) end)
        end
    end)
end

-- ESP text color made by @Masterpiece2025
local function g_masterahsanyt_ESPSetTextColor(textWidget, color)
    if not g_masterahsanyt_ESPValid(textWidget) or not color then return end
    local applied = false
    pcall(function()
        local sc = textWidget.ColorAndOpacity or g_masterahsanyt_ShotESP.TemplateColorAndOpacity or (SlateColor and SlateColor())
        if sc then
            sc.SpecifiedColor = color
            pcall(function() sc.ColorUseRule = 0 end)
            local check = sc.SpecifiedColor
            if check and tonumber(check.A) and tonumber(check.A) > 0 then
                textWidget:SetColorAndOpacity(sc)
                pcall(function() textWidget.ColorAndOpacity = sc end)
                applied = true
            end
        end
    end)
    if not applied then
        pcall(function() textWidget:SetColorAndOpacity(color) end)
    end
    pcall(function() if textWidget.SetOpacity then textWidget:SetOpacity(1.0) end end)
    pcall(function() if textWidget.SetRenderOpacity then textWidget:SetRenderOpacity(1.0) end end)
end

-- ESP line widget made by @Masterpiece2025
local function g_masterahsanyt_ESPCreateLine(color,parent)
    local canvas = parent or g_masterahsanyt_ESPGetCanvas()
    if not g_masterahsanyt_ESPValid(canvas) then return nil end
    local budget = g_masterahsanyt_ShotESP.BuildRemaining
    if budget ~= nil then
        if budget <= 0 then return nil end
        g_masterahsanyt_ShotESP.BuildRemaining = budget - 1
    end
    local pooled=canvas==g_masterahsanyt_ShotESP.Canvas and ESPWidgetPool.Take(ESPWidgetPool.V2,"Line",canvas)
    if pooled then
        local ok=pcall(function() pooled.Widget:SetBrushColor(color) end)
        if ok then pooled.Visible=false;return pooled end
        pcall(function() pooled.Widget:RemoveFromParent() end)
    end
    local border = nil
    pcall(function() border = CGame:NewObjectFromPath("/Script/UMG.Border", canvas) end)
    if not g_masterahsanyt_ESPValid(border) then return nil end
    pcall(function()
        border:SetBrushColor(color)
        border:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
        border:SetRenderTransformPivot(g_masterahsanyt_ESPV2(0.0, 0.5))
    end)
    local slot = nil
    pcall(function() slot = canvas:AddChildToCanvas(border) end)
    if not slot then g_masterahsanyt_ESPDestroyWidgetData({Widget=border}) return nil end
    pcall(function() slot:SetAutoSize(false) slot:SetZOrder(30) end)
    local data={Widget=border, Slot=slot}
    if canvas==g_masterahsanyt_ShotESP.Canvas then ESPWidgetPool.Tag(ESPWidgetPool.V2,"Line",canvas,data) end
    return data
end

-- ESP line made by @Masterpiece2025
local function g_masterahsanyt_ESPDrawLine(data, x1, y1, x2, y2, thickness)
    if not data or not data.Widget or not data.Slot then return false end
    local dx, dy = x2-x1, y2-y1
    local len = math.sqrt(dx*dx + dy*dy)
    if len < 1 then
        if data.Visible ~= false then
            pcall(function() data.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed) end)
            data.Visible = false
        end
        return false
    end
    local angle = ((math.atan2 and math.atan2(dy, dx)) or math.atan(dy, dx)) * 180.0 / math.pi
    local unchanged=data.Visible==true and data.X1 and
        math.abs(data.X1-x1)<0.25 and math.abs(data.Y1-y1)<0.25 and
        math.abs(data.X2-x2)<0.25 and math.abs(data.Y2-y2)<0.25 and
        math.abs((data.Thickness or 0)-thickness)<0.05
    if unchanged then return true end
    -- Reuse native transform values after the first draw. Older bindings
    -- that reject mutable structs fall back once to the original setter path.
    local setterOK=pcall(function()
        if data.VectorReuseDisabled then
            data.Slot:SetPosition(g_masterahsanyt_ESPV2(x1, y1 - thickness*0.5))
            data.Slot:SetSize(g_masterahsanyt_ESPV2(len, thickness))
        else
            data.PosVec=data.PosVec or g_masterahsanyt_ESPV2(x1, y1 - thickness*0.5)
            data.SizeVec=data.SizeVec or g_masterahsanyt_ESPV2(len, thickness)
            data.PosVec.X=x1;data.PosVec.Y=y1-thickness*0.5
            data.SizeVec.X=len;data.SizeVec.Y=thickness
            data.Slot:SetPosition(data.PosVec)
            data.Slot:SetSize(data.SizeVec)
        end
        data.Widget:SetRenderAngle(angle)
        if not data.Visible then data.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible) end
    end)
    if not setterOK and not data.VectorReuseDisabled then
        data.VectorReuseDisabled=true;data.PosVec=nil;data.SizeVec=nil
        setterOK=pcall(function()
            data.Slot:SetPosition(g_masterahsanyt_ESPV2(x1, y1 - thickness*0.5))
            data.Slot:SetSize(g_masterahsanyt_ESPV2(len, thickness))
            data.Widget:SetRenderAngle(angle)
            if not data.Visible then data.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible) end
        end)
    end
    if not setterOK then data.Broken=true return false end
    data.Broken=false
    data.X1,data.Y1,data.X2,data.Y2,data.Thickness=x1,y1,x2,y2,thickness
    data.Visible=true
    return true
end

-- ESP widget hide made by @Masterpiece2025
local function g_masterahsanyt_ESPHide(data)
    if data and data.Visible~=false and data.Widget then
        local ok=pcall(function() data.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed) end)
        if not ok then data.Broken=true end
        data.Visible=false
    end
end



-- Check native widget validity at discovery cadence; failed setters mark a
-- piece broken immediately. This avoids an IsValid bridge call per piece/frame.


-- Keep partial groups across ticks; budgeted creation prevents first-visibility spikes.


-- Existing geometry and widgets are reused. Stable identity performs no native
-- color setters; failed brush assignments remain eligible for retry.






local g_masterahsanyt_ESPHealthRatio




















g_masterahsanyt_ESPHealthRatio = function(character)
    local hp, maxHp = nil, nil
    pcall(function()
        hp = character.Health or character.HP or character.CurrentHealth
        maxHp = character.HealthMax or character.MaxHealth or character.MaxHP
        if not tonumber(hp) and character.GetHealth then hp=character:GetHealth() end
        if not tonumber(maxHp) and character.GetMaxHealth then maxHp=character:GetMaxHealth() end
    end)
    hp, maxHp = tonumber(hp), tonumber(maxHp)
    if not hp or not maxHp or maxHp <= 0 then return 1.0 end
    return math.max(0.0,math.min(1.0,hp/maxHp))
end




local g_masterahsanyt_ESPBones = {
    head={"Head","head","head_01"}, neck={"neck_01","Neck","neck"}, pelvis={"pelvis","Pelvis"},
    ls={"upperarm_l","UpperArm_L","clavicle_l"}, le={"lowerarm_l","LowerArm_L"}, lw={"hand_l","Hand_L"},
    rs={"upperarm_r","UpperArm_R","clavicle_r"}, re={"lowerarm_r","LowerArm_R"}, rw={"hand_r","Hand_R"},
    lh={"thigh_l","Thigh_L","hip_l"}, lk={"calf_l","Calf_L","knee_l"}, la={"foot_l","Foot_L"},
    rh={"thigh_r","Thigh_R","hip_r"}, rk={"calf_r","Calf_R","knee_r"}, ra={"foot_r","Foot_R"}
}
local g_masterahsanyt_ESPBoneLinks={{"head","neck"},{"neck","ls"},{"ls","le"},{"le","lw"},{"neck","rs"},{"rs","re"},{"re","rw"},{"neck","pelvis"},{"pelvis","lh"},{"lh","lk"},{"lk","la"},{"pelvis","rh"},{"rh","rk"},{"rk","ra"}}

-- Cache only the bone-name lookup; world positions and camera projections remain fresh.
local function g_masterahsanyt_ESPBoneScreen(pc, mesh, id, names, cache, state)
    local cached = cache[id]
    if cached then
        local ok, loc = pcall(function()
            if mesh.GetSocketLocation then return mesh:GetSocketLocation(cached)
            elseif mesh.GetBoneLocation then return mesh:GetBoneLocation(cached) end
        end)
        if ok and loc and tonumber(loc.X) then return g_masterahsanyt_ESPProject(pc,loc,state) end
        cache[id] = nil
    end
    for _, name in ipairs(names) do
        local ok, loc = pcall(function()
            local exists = nil
            if mesh.DoesSocketExist then exists = mesh:DoesSocketExist(name)
            elseif mesh.GetBoneIndex then exists = (tonumber(mesh:GetBoneIndex(name)) or -1) >= 0 end
            if exists ~= false then
                if mesh.GetSocketLocation then return mesh:GetSocketLocation(name)
                elseif mesh.GetBoneLocation then return mesh:GetBoneLocation(name) end
            end
        end)
        if ok and loc and tonumber(loc.X) then
            cache[id] = name
            return g_masterahsanyt_ESPProject(pc,loc,state)
        end
    end
    return nil
end



-- ESP enemy name widget made by @Masterpiece2025


-- ESP enemy name and distance made by @Masterpiece2025


-- ESP enemy and bot counter HUD made by @Masterpiece2025


-- ESP counter position and tracer origin made by @Masterpiece2025


-- ESP enemy scan made by @Masterpiece2025


-- ESP stale widget cleanup made by @Masterpiece2025




-- ESP main HUD update made by @Masterpiece2025


-- One pending render chain. Menu refreshes invalidate/wake it rather than
-- drawing synchronously multiple times in the same frame.
local g_masterahsanyt_ESPRunnerToken={}
if type(_G.__MasterShotESPCleanup) == "function" then pcall(_G.__MasterShotESPCleanup) end
_G.__MasterShotESPRunner=g_masterahsanyt_ESPRunnerToken
_G.__MasterShotESPCleanup=g_masterahsanyt_ESPResetWidgets
local g_masterahsanyt_ESPDiagnostics={Updates=0,Errors=0,LastError=nil}
_G.g_masterahsanyt_ESPDiagnostics=g_masterahsanyt_ESPDiagnostics
local g_masterahsanyt_ESPTicker=nil
pcall(function() g_masterahsanyt_ESPTicker=require("common.time_ticker") end)
local g_masterahsanyt_ESPTick
local function g_masterahsanyt_ESPSchedule(delay)
    delay=ESPShared.SafeNumber(delay,0.50,0.001,0.50)
    if _G.__MasterShotESPRunner~=g_masterahsanyt_ESPRunnerToken then return end
    if not g_masterahsanyt_ESPTicker or not g_masterahsanyt_ESPTicker.AddTimerOnce then
        g_masterahsanyt_ESPDiagnostics.LastError="common.time_ticker.AddTimerOnce unavailable"
        return
    end
    local serial=(g_masterahsanyt_ESPRunnerToken.Serial or 0)+1
    g_masterahsanyt_ESPRunnerToken.Serial=serial
    g_masterahsanyt_ESPRunnerToken.Due=g_masterahsanyt_ESPNow()+delay
    local ok, err=pcall(g_masterahsanyt_ESPTicker.AddTimerOnce,delay,function()
        if _G.__MasterShotESPRunner~=g_masterahsanyt_ESPRunnerToken
            or g_masterahsanyt_ESPRunnerToken.Serial~=serial then return end
        g_masterahsanyt_ESPRunnerToken.Due=nil
        g_masterahsanyt_ShotESP.TimerClock=g_masterahsanyt_ShotESP.TimerClock+delay
        g_masterahsanyt_ESPTick()
    end)
    if not ok or err==false then
        g_masterahsanyt_ESPRunnerToken.Due=nil
        g_masterahsanyt_ESPDiagnostics.Errors=g_masterahsanyt_ESPDiagnostics.Errors+1
        g_masterahsanyt_ESPDiagnostics.LastError=tostring(err)
    end
end
g_masterahsanyt_ESPTick=function()
    local token=g_masterahsanyt_ESPRunnerToken
    if _G.__MasterShotESPRunner~=token then return end
    local now=g_masterahsanyt_ESPNow()
    local profiling=_G.g_masterahsanyt_MasterShotESP.Profile and os and type(os.clock)=="function"
    local callbackStarted=profiling and os.clock() or nil
    ESPShared.Frame.Begin(now)
    local F=_G.LunarFeatures
    if F then F.TimerClock=g_masterahsanyt_ShotESP.TimerClock end
    if profiling then g_masterahsanyt_ESPDiagnostics.LastPumpCPUSeconds=0 end
    if F and F.Pump and not F.Token.Stopped then
        local pumpStarted=profiling and os.clock() or nil
        local ok,err=pcall(F.Pump,now)
        if not ok then F.Error("Scheduler",err) end
        if pumpStarted then
            local elapsed=os.clock()-pumpStarted
            g_masterahsanyt_ESPDiagnostics.LastPumpCPUSeconds=elapsed
            g_masterahsanyt_ESPDiagnostics.MaxPumpCPUSeconds=math.max(elapsed,g_masterahsanyt_ESPDiagnostics.MaxPumpCPUSeconds or 0)
        end
    end
    ESPShared.Frame.Finish()
    local after=g_masterahsanyt_ESPNow()
    local interval=0.50
    if F and F.NextInterval and not F.Token.Stopped then interval=math.min(interval,F.NextInterval(after)) end
    g_masterahsanyt_ESPSchedule(interval)
    if callbackStarted then
        local elapsed=os.clock()-callbackStarted
        g_masterahsanyt_ESPDiagnostics.LastCallbackCPUSeconds=elapsed
        g_masterahsanyt_ESPDiagnostics.MaxCallbackCPUSeconds=math.max(elapsed,g_masterahsanyt_ESPDiagnostics.MaxCallbackCPUSeconds or 0)
        g_masterahsanyt_ESPDiagnostics.TotalCallbackCPUSeconds=(g_masterahsanyt_ESPDiagnostics.TotalCallbackCPUSeconds or 0)+elapsed
        g_masterahsanyt_ESPDiagnostics.CallbackSamples=(g_masterahsanyt_ESPDiagnostics.CallbackSamples or 0)+1
    end
end


_G.g_masterahsanyt_MasterShotESPForceRefresh = function()
    if _G.__MasterShotESPRunner~=g_masterahsanyt_ESPRunnerToken then return end
    g_masterahsanyt_ESPRunnerToken.RenderDue=nil
    g_masterahsanyt_ShotESP.LastScanClock = -999.0
    g_masterahsanyt_ShotESP.LastTransformClock = -999.0
    local due=g_masterahsanyt_ESPRunnerToken.Due
    if not due or due-g_masterahsanyt_ESPNow()>0.002 then g_masterahsanyt_ESPSchedule(0.001) end
end

-- Managed feature state. Source settings are data, never loaded as executable Lua.
do
    if type(_G.__LunarFeaturesCleanup) == "function" then pcall(_G.__LunarFeaturesCleanup) end
    local F = {Token={}, Diagnostics={Errors=0}, TimerClock=0, LastWorld=nil}
    _G.LunarFeatures=F
    local settings = _G.LunarFeatureSettings or {}
    _G.LunarFeatureSettings=settings
    F.Settings=settings
    local function number(value,lo,hi,fallback)
        local v=tonumber(value)
        if not v or v~=v or v==math.huge or v==-math.huge then v=fallback end
        return math.floor(math.max(lo,math.min(hi,v))+0.5)
    end
    F.Clamp=number
    settings.IpadFOV=number(settings.IpadFOV or _G.LexusState.CustomTextData.IpadViewFOV,90,120,120)
    settings.AimSpeed=number(settings.AimSpeed,100,120,100)
    settings.AimTarget=number(settings.AimTarget,1,3,1)
    settings.AimEnabled=settings.AimEnabled==true
    settings.WallEnabled=settings.WallEnabled==true
    settings.WallVisible=number(settings.WallVisible,1,7,1)
    settings.WallOccluded=number(settings.WallOccluded,1,7,2)
    settings.Aim2Enabled=settings.Aim2Enabled==true
    settings.MortarEnabled=settings.MortarEnabled==true
    settings.MagicEnabled=settings.MagicEnabled==true
    settings.BulletTrackEnabled=settings.BulletTrackEnabled==true
    settings.AutoHeadshotEnabled=settings.AutoHeadshotEnabled==true
    settings.AimCircle=number(settings.AimCircle,120,240,120)
    settings.AimFOVVisible=settings.AimFOVVisible~=false
    settings.MagicFOVVisible=false
    _G.g_Botmater_ESPOptions=_G.g_Botmater_ESPOptions or {}
    for _,key in ipairs({"Name","Line","Box","Health","Distance","Skeleton","EnemyCounter"}) do
        if _G.g_Botmater_ESPOptions[key]==nil then _G.g_Botmater_ESPOptions[key]=false end
    end
    local paths=g_masterahsanyt_ESPSettingsPaths()
    for i,path in ipairs(paths) do paths[i]=path:gsub("MASTERPIECE_UMG_ESP_settings.lua$","MASTERAHSAN_FEATURES_V3_settings.lua") end
    if io and io.open then
        for _,path in ipairs(paths) do
            local ok,file=pcall(io.open,path,"r")
            if ok and file then
                local readOK,payload=pcall(function() return file:read("*a") end)
                pcall(function() file:close() end)
                if readOK and type(payload)=="string" then
                    F.SettingsReadPath=path
                    for _,key in ipairs({"AimEnabled","WallEnabled","IpadEnabled","Aim2Enabled","MortarEnabled","MagicEnabled","BulletTrackEnabled","AutoHeadshotEnabled","AimFOVVisible","MagicFOVVisible"}) do
                        local val=payload:match("%f[%w_]"..key.."%s*=%s*(%a+)")
                        if val=="true" or val=="false" then
                            if key=="IpadEnabled" then _G.LexusConfig.IpadView=val=="true" else settings[key]=val=="true" end
                        end
                    end
                    for _,key in ipairs({"IpadFOV","AimSpeed","AimTarget"}) do
                        local val=payload:match("%f[%w_]"..key.."%s*=%s*([%d%.%-]+)")
                        if val then settings[key]=number(val,key=="IpadFOV" and 90 or (key=="AimSpeed" and 100 or 1),key=="AimTarget" and 3 or 120,settings[key]) end
                    end
                    for _,key in ipairs({"AimCircle"}) do
                        local val=payload:match("%f[%w_]"..key.."%s*=%s*([%d%.%-]+)")
                        if val then settings[key]=number(val,120,240,120) end
                    end
                    for _,key in ipairs({"WallVisible","WallOccluded"}) do
                        local val=payload:match("%f[%w_]"..key.."%s*=%s*([%d%.%-]+)")
                        if val then settings[key]=number(val,1,7,settings[key]) end
                    end
                    for _,key in ipairs({"Name","Line","Box","Health","Distance","Skeleton","EnemyCounter"}) do
                        local val=payload:match("%f[%w_]V1_"..key.."%s*=%s*(%a+)")
                        if val=="true" or val=="false" then _G.g_Botmater_ESPOptions[key]=val=="true" end
                    end
                    break
                end
            end
        end
    end
    -- Ignore true from settings retained by older releases.
    settings.MagicFOVVisible=false
    if not F.SettingsReadPath and g_masterahsanyt_ESPLoadedSettingsPath then
        F.SettingsReadPath=g_masterahsanyt_ESPLoadedSettingsPath:gsub("MASTERPIECE_UMG_ESP_settings%.lua$","MASTERAHSAN_FEATURES_V3_settings.lua")
    end
    if settings.Aim2Enabled then settings.AimEnabled=false end
    _G.LexusState.CustomTextData.IpadViewFOV=settings.IpadFOV
    F.Now=function()
        local now=nil
        pcall(function()
            local world=g_masterahsanyt_ESPWorld()
            if world and GameplayStaticsESP and GameplayStaticsESP.GetRealTimeSeconds then now=GameplayStaticsESP.GetRealTimeSeconds(world) end
        end)
        return tonumber(now) or F.TimerClock
    end
    F.Save=function(force)
        if not F.Dirty or not io or not io.open then return end
        local lines={"return {", "  IpadEnabled = "..tostring(_G.LexusConfig.IpadView==true)..","}
        for _,key in ipairs({"AimEnabled","WallEnabled","Aim2Enabled","MortarEnabled","IpadFOV","AimSpeed","AimTarget","WallVisible","WallOccluded","MagicEnabled","BulletTrackEnabled","AutoHeadshotEnabled","AimCircle","AimFOVVisible","MagicFOVVisible"}) do lines[#lines+1]="  "..key.." = "..tostring(settings[key]).."," end
        for _,key in ipairs({"Name","Line","Box","Health","Distance","Skeleton","EnemyCounter"}) do lines[#lines+1]="  V1_"..key.." = "..tostring(_G.g_Botmater_ESPOptions[key]==true).."," end
        lines[#lines+1]="}"
        local payload=table.concat(lines,"\n")
        local savePaths=F.SettingsReadPath and {F.SettingsReadPath} or paths
        for _,path in ipairs(savePaths) do
            local wrote,reason,atomic=g_masterahsanyt_ESPWriteSettings(path,payload)
            if wrote then
                F.SettingsReadPath=path;F.Dirty=false;F.Diagnostics.LastSaveOK=true;F.Diagnostics.LastSavePath=path;F.Diagnostics.AtomicSave=atomic
                return true
            end
            F.Diagnostics.LastSaveError=reason
        end
        F.Diagnostics.LastSaveOK=false
        return false
    end
    F.MarkDirty=function(immediate) F.Dirty=true;if immediate then F.Save(true) end end
    F.SetIpad=function(enabled)
        _G.LexusConfig.IpadView=enabled==true or enabled==1
        _G.LexusState.CustomTextData.IpadViewFOV=settings.IpadFOV
        pcall(g_masterahsanyt_ApplyiPadView)
        F.MarkDirty(true)
    end
    F.SetIpadFOV=function(value)
        settings.IpadFOV=number(value,90,120,120)
        _G.LexusState.CustomTextData.IpadViewFOV=settings.IpadFOV
        pcall(g_masterahsanyt_ApplyiPadView)
        F.MarkDirty()
    end
    F.SetAimSpeed=function(value)
        local previousSpeed=settings.AimSpeed
        settings.AimSpeed=number(value,100,120,100)
        if settings.AimSpeed~=previousSpeed then
            F.AimLastClock=nil;F.AimDue=0
            if _G.XthrlenState then _G.XthrlenState.offPitch=0;_G.XthrlenState.offYaw=0 end
        end
        if _G.XthrlenState and _G.XthrlenState.CustomTextData then
            local data=_G.XthrlenState.CustomTextData
            data.AimTouchHipSpeed=settings.AimSpeed
            data.AimTouchScopeSpeed=settings.AimSpeed
        end
        F.MarkDirty()
    end
    F.SetAimCircle=function(value)
        local nextValue=number(value,120,240,120)
        if settings.AimCircle==nextValue then return end
        settings.AimCircle=nextValue
        if F.CircleHUD then F.CircleHUD.Request() end
        F.MarkDirty();if F.Wake then F.Wake() end
    end
    F.SetAimFOVVisible=function(value)
        local visible=value==true or value==1
        if settings.AimFOVVisible==visible then return end
        settings.AimFOVVisible=visible
        if F.CircleHUD then F.CircleHUD.Request() end
        F.MarkDirty(true);if F.Wake then F.Wake() end
    end
    -- Compatibility entry: older callers cannot enable a Magic Bullet circle.
    F.SetMagicFOVVisible=function()
        local changed=settings.MagicFOVVisible~=false
        settings.MagicFOVVisible=false
        if F.CircleHUD then F.CircleHUD.Request() end
        if changed then F.MarkDirty(true) end
        if F.Wake then F.Wake() end
        return false
    end
    F.SetAutoHeadshot=function(value)
        settings.AutoHeadshotEnabled=value==true or value==1
        if F.AutoHeadshot then
            if not settings.AutoHeadshotEnabled then F.AutoHeadshot.Stop() end
            F.AutoHeadshot.Due=0
        end
        F.MarkDirty(true)
        if F.Wake then F.Wake() end
        return settings.AutoHeadshotEnabled
    end
    F.SetBulletTrack=function(value)
        settings.BulletTrackEnabled=value==true or value==1
        if F.BulletTrack then
            if not settings.BulletTrackEnabled then F.BulletTrack.Stop() end
            F.BulletTrack.Due=0
        end
        F.MarkDirty(true)
        if F.Wake then F.Wake() end
        return settings.BulletTrackEnabled
    end
    F.SetMagic=function(value)
        settings.MagicEnabled=value==true or value==1
        if F.Magic then
            if not settings.MagicEnabled then F.Magic.Stop() end
            F.Magic.Due=0
        end
        if F.CircleHUD then F.CircleHUD.Request() end
        F.MarkDirty(true);if F.Wake then F.Wake() end
    end
    F.SetAimTarget=function(value) settings.AimTarget=number(value,1,3,1);F.MarkDirty(true) end
    -- ItemBase supports caller-owned event keys. Both native switches subscribe
    -- through its normal lifecycle; there are no saved widget references.
    F.AimSettingsEventType=-14050701
    F.AimSettingsEventID=1
    F.SetAimMode=function(value)
        local mode=F.Clamp(value,0,2,0)
        local changed=settings.AimEnabled~=(mode==1) or settings.Aim2Enabled~=(mode==2)
        settings.AimEnabled=mode==1
        settings.Aim2Enabled=mode==2
        _G.XthrlenConfig.AimTouchEnable=settings.AimEnabled
        if not settings.AimEnabled then
            _G.XthrlenState.offPitch=0;_G.XthrlenState.offYaw=0;F.AimLastClock=nil
        end
        if not settings.Aim2Enabled and F.Aim2 then F.Aim2.Stop() end
        if F.Aim2 then F.Aim2.Due=0 end
        F.MarkDirty(true)
        if F.Wake then F.Wake() end
        if changed and EventSystem and type(EventSystem.postEvent)=="function" then
            local ok,err=pcall(EventSystem.postEvent,EventSystem,F.AimSettingsEventType,F.AimSettingsEventID)
            if not ok then F.Error("Aim.SettingsRefresh",err) end
        end
    end
    F.SetAim=function(enabled)
        local on=enabled==true or enabled==1
        F.SetAimMode(on and 1 or (settings.Aim2Enabled and 2 or 0))
    end
    F.SetAim2=function(enabled)
        local on=enabled==true or enabled==1
        F.SetAimMode(on and 2 or (settings.AimEnabled and 1 or 0))
    end
    F.SetMortar=function(enabled)
        settings.MortarEnabled=enabled==true or enabled==1
        if not settings.MortarEnabled and F.Mortar then F.Mortar.Stop() end
        if F.Mortar then F.Mortar.Due=0 end
        F.MarkDirty(true)
        if F.Wake then F.Wake() end
    end

    F.RefreshWallSettings=function()
        if EventSystem and type(EventSystem.postEvent)=="function" then
            local ok,err=pcall(EventSystem.postEvent,EventSystem,-14050701,3)
            if not ok then F.Error("Wall.SettingsRefresh",err) end
        end
    end
    F.SetWall=function(enabled)
        local changed=settings.WallEnabled~=(enabled==true or enabled==1)
        settings.WallEnabled=enabled==true or enabled==1
        if not settings.WallEnabled and F.Wall then F.Wall.Stop() end
        F.MarkDirty(true)
        if changed then F.RefreshWallSettings() end
        if F.Wake then F.Wake() end
    end
    F.SetWallColor=function(key,value)
        if key~="WallVisible" and key~="WallOccluded" then return false end
        local v=number(value,1,7,settings[key])
        if settings[key]==v then return true end
        settings[key]=v
        if F.Wall then F.Wall.UpdateColors() end
        F.MarkDirty(true)
        F.RefreshWallSettings()
        if settings.WallEnabled and F.Wake then F.Wake() end
        return true
    end
    local v1Keys={"Name","Line","Box","Health","Distance","Skeleton","EnemyCounter"}
    local v1Valid={Name=true,Line=true,Box=true,Health=true,Distance=true,Skeleton=true,EnemyCounter=true}
    F.ESPSettingsEventType=-14050701
    F.ESPSettingsEventID=2
    local function commitESP(changed)
        if not changed then if F.Dirty then return F.Save(true) end;return true end
        if F.V1 then F.V1.Refresh();F.V1Due=0 end
        F.MarkDirty(true)
        if F.Wake then F.Wake() end
        if EventSystem and type(EventSystem.postEvent)=="function" then
            local ok,err=pcall(EventSystem.postEvent,EventSystem,F.ESPSettingsEventType,F.ESPSettingsEventID)
            if not ok then F.Error("ESP.SettingsRefresh",err) end
        end
        return true
    end
    F.SetESP=function(version,key,value)
        if version~=1 or not v1Valid[key] then return false end
        local on=value==true or value==1
        local changed=(_G.g_Botmater_ESPOptions[key]==true)~=on
        _G.g_Botmater_ESPOptions[key]=on
        if key=="Box" and not on and F.V1 and F.V1.HideBoxes then F.V1.HideBoxes() end
        return commitESP(changed)
    end
    F.GetESPAll=function(version)
        if version~=1 then return false end
        for _,key in ipairs(v1Keys) do if _G.g_Botmater_ESPOptions[key]~=true then return false end end
        return true
    end
    F.SetESPAll=function(version,value)
        if version~=1 then return false end
        local changed=false;local on=value==true or value==1
        for _,key in ipairs(v1Keys) do
            changed=changed or (_G.g_Botmater_ESPOptions[key]==true)~=on
            _G.g_Botmater_ESPOptions[key]=on
        end
        if not on and F.V1 and F.V1.HideBoxes then F.V1.HideBoxes() end
        return commitESP(changed)
    end
    -- Native OnSelected skips SetFunc when the same index is selected again.
    -- Bulk command rows must still apply to partial ESP state. Only these marked
    -- rows receive the additional click callback; every other native row is untouched.
    F.InstallNativeBulkSwitch=function(class)
        if type(class)~="table" or type(class.OnSelected)~="function" then return false end
        if class.__LunarBulkSwitchV7 then return true end
        local original=class.OnSelected
        class.OnSelected=function(self,index)
            local data=self.Data
            local repeatBulk=data and data.LunarBulk and self.UIRoot.Selector:GetSelectedIndex()==index
            local result=original(self,index)
            if repeatBulk then return data.SetFunc(data.Key,self:_IndexToValue(index)) end
            return result
        end
        class.__LunarBulkSwitchV7=true
        return true
    end
    F.SetV1=function(key,value) return F.SetESP(1,key,value) end
    F.Error=function(area,err)
        F.Diagnostics.Errors=F.Diagnostics.Errors+1
        F.Diagnostics.LastError=area..": "..tostring(err)
    end
    _G.__LunarFeaturesCleanup=function()
        F.Token.Stopped=true
        if ESPShared.Events.UnbindAll then ESPShared.Events.UnbindAll() end
        if F.V1 then F.V1.Reset() end
        if F.Wall then F.Wall.Stop() end
        if F.Aim2 then F.Aim2.Stop() end
        if F.Mortar then F.Mortar.Stop() end
        if F.Magic then F.Magic.Stop() end
        if F.BulletTrack then F.BulletTrack.Stop() end
        if F.AutoHeadshot then F.AutoHeadshot.Cleanup(true) end
        if F.CircleHUD then F.CircleHUD.Stop() end
    end
end

do
local AimV2,AimGameplayStatics,AimMath,AimUI
pcall(function() AimV2=import("Vector2D") end)
pcall(function() AimGameplayStatics=import("GameplayStatics") end)
pcall(function() AimMath=import("KismetMathLibrary") end)
pcall(function() AimUI=require("client.common.ui_util") end)
_G.XthrlenConfig = _G.XthrlenConfig or {}
_G.XthrlenState = _G.XthrlenState or {}
_G.XthrlenState.CustomTextData = _G.XthrlenState.CustomTextData or {}

_G.XthrlenConfig.AimTouchEnable        = _G.LunarFeatures.Settings.AimEnabled
_G.XthrlenConfig.AimTouchHipfire       = true
_G.XthrlenConfig.AimTouchScopeAll      = true
_G.XthrlenConfig.AimTouchHipVisCheck   = true
_G.XthrlenConfig.AimTouchScopeVisCheck = true
_G.XthrlenConfig.AimTouchHipIgKnock    = true
_G.XthrlenConfig.AimTouchScopeIgKnock  = true

_G.XthrlenConfig.AimTouchHipIgBot      = false
_G.XthrlenConfig.AimTouchScopeIgBot    = false
_G.XthrlenConfig.AimTouchSG            = false
_G.XthrlenConfig.AimTouchSGAutoFire    = false
_G.XthrlenConfig.AimTouchScopeSniper   = false
_G.XthrlenConfig.AimTouchMortar        = false
_G.XthrlenConfig.EspFovCircle          = false

_G.XthrlenState.CustomTextData.AimTouchHipPrio    = 1
_G.XthrlenState.CustomTextData.AimTouchHipBone    = 1
_G.XthrlenState.CustomTextData.AimTouchHipCond    = 1
_G.XthrlenState.CustomTextData.AimTouchHipSpeed   = _G.LunarFeatures.Settings.AimSpeed
_G.XthrlenState.CustomTextData.AimTouchHipDist    = 120
_G.XthrlenState.CustomTextData.AimTouchHipFOV     = 30

_G.XthrlenState.CustomTextData.AimTouchScopePrio   = 1
_G.XthrlenState.CustomTextData.AimTouchScopeBone   = 1
_G.XthrlenState.CustomTextData.AimTouchScopeCond   = 1
_G.XthrlenState.CustomTextData.AimTouchScopeSpeed  = _G.LunarFeatures.Settings.AimSpeed
_G.XthrlenState.CustomTextData.AimTouchScopeDist   = 120
_G.XthrlenState.CustomTextData.AimTouchScopeFOV    = 30
_G.XthrlenState.CustomTextData.AimTouchScopePred   = 0

_G.XthrlenState.offPitch = _G.XthrlenState.offPitch or 0
_G.XthrlenState.offYaw   = _G.XthrlenState.offYaw   or 0

local function clampAngles(angles)
    if angles.Pitch > 180 then angles.Pitch = angles.Pitch - 360 end
    if angles.Pitch < -180 then angles.Pitch = angles.Pitch + 360 end

    if angles.Pitch < -75 then
        angles.Pitch = -75
    elseif angles.Pitch > 75 then
        angles.Pitch = 75
    end

    while angles.Yaw < -180 do angles.Yaw = angles.Yaw + 360 end
    while angles.Yaw > 180  do angles.Yaw = angles.Yaw - 360 end

    return angles
end

_G.GetEnemyTargetsFromActors = function(radius)
    local result = {}
    local player = GameplayData.GetPlayerCharacter()
    if not (slua and slua.isValid and slua.isValid(player)) then return result end

    local allCharacters = {}
    if GameplayData.GetAllPlayerCharacters then
        allCharacters = GameplayData.GetAllPlayerCharacters()
    elseif GameplayData.GameCharacters then
        for _, char in pairs(GameplayData.GameCharacters) do table.insert(allCharacters, char) end
    end

    local myTeam = player:GetTeamID()
    for _, actor in pairs(allCharacters) do
        if slua.isValid(actor) and actor ~= player and actor.GetTeamID and actor:IsAlive() then
            if actor:GetTeamID() ~= myTeam then
                local dist = player:GetDistanceTo(actor)
                if dist <= radius then
                    table.insert(result, actor)
                end
            end
        end
    end
    return result
end

_G.AimTouch = function()
    local ok,err=pcall(function()
        if not _G.XthrlenConfig.AimTouchEnable then return end
        
        local player = GameplayData.GetPlayerCharacter()
        if not (slua and slua.isValid and slua.isValid(player)) then return end
        
        local pc = player:GetPlayerControllerSafety()
        if not (slua and slua.isValid and slua.isValid(pc)) then return end
        
        local isFiring = player.bIsWeaponFiring
        local isADS = player.bIsGunADS
        -- Both supplied hip/scope modes require firing. Return before scanning,
        -- weapon classification, visibility checks or imports during idle play.
        if not isFiring then return end
        
        local weapon = player.WeaponManagerComponent and player.WeaponManagerComponent.CurrentWeaponReplicated
        if not weapon and type(player.GetCurrentShootWeapon) == "function" then
            weapon = player:GetCurrentShootWeapon()
        end
        
        if _G.LunarFeatures.Settings.MortarEnabled and weapon and weapon.MortarState==2 then return end
        local isShotgun = false
        local isSniper = false
        local isMortar = false
        local currentAmmo = 1
        
        if slua.isValid(weapon) then
            local wID = type(weapon.GetWeaponID) == "function" and weapon:GetWeaponID() or 0
            local wName = type(weapon.GetWeaponName) == "function" and weapon:GetWeaponName() or ""
            
            if (wID >= 1030000 and wID < 1040000) or wName:find("S686") or wName:find("S1897") or wName:find("S12") or wName:find("DBS") or wName:find("M1014") then 
                isShotgun = true 
            end
            if wName:find("Kar98") or wName:find("M24") or wName:find("AWM") or wName:find("Mosin") or wName:find("Win94") or wName:find("AMR") or wName:find("SKS") or wName:find("SLR") or wName:find("Mini") or wName:find("Mk14") or wName:find("QBU") or wName:find("Mk12") or wName:find("VSS") then
                isSniper = true
            end
            if wName:lower():find("mortar") or wName:lower():find("cối") then
                isMortar = true
            end
            
            if type(weapon.GetCurrentAmmo) == "function" then
                currentAmmo = weapon:GetCurrentAmmo()
            elseif weapon.ShootWeaponComponent and type(weapon.ShootWeaponComponent.GetCurrentAmmo) == "function" then
                currentAmmo = weapon.ShootWeaponComponent:GetCurrentAmmo()
            elseif weapon.CurrentAmmo ~= nil then
                currentAmmo = weapon.CurrentAmmo
            end
        end

        if _G.XthrlenState.IsAutoFiring then
            pcall(function()
                player.bIsWeaponFiring = false
                if type(player.SetIsWeaponFiring) == "function" then player:SetIsWeaponFiring(false) end
                if slua.isValid(pc) and type(pc.SetIsWeaponFiring) == "function" then pc:SetIsWeaponFiring(false) end
                local wepMgr = player.WeaponManagerComponent
                if slua.isValid(wepMgr) then wepMgr.bIsWeaponFiring = false end
            end)
            _G.XthrlenState.IsAutoFiring = false
        end

        if isShotgun and currentAmmo <= 0 then return end

        local cond = 2
        local prioMode = 1
        local boneIdx = 1
        local speedVal = 100
        local fovVal = 30
        local maxDistMeters = 100
        local useVisCheck = false
        local igKnock = false
        local igBot = false
        local predVal = 0 

        if isMortar and _G.XthrlenConfig.AimTouchMortar then
            local isPlaced = false
            pcall(function()
                if weapon and weapon.MortarState == 2 then isPlaced = true end
            end)
            if not isPlaced then return end

            cond = 2 
            prioMode = 1  
            boneIdx = 4 
            speedVal = 100 
            fovVal = _G.XthrlenState.CustomTextData.AimTouchMortarFOV or 360 
            maxDistMeters = 2000 
            useVisCheck = false 
            igKnock = false
            igBot = false
            predVal = _G.XthrlenState.CustomTextData.AimTouchMortarPred or 0 
            
        elseif isShotgun and _G.XthrlenConfig.AimTouchSG then
            cond = _G.XthrlenState.CustomTextData.AimTouchSGCond or 1
            if _G.XthrlenConfig.AimTouchSGAutoFire then cond = 2 end
            if cond == 1 and not isFiring then return end
            prioMode = _G.XthrlenState.CustomTextData.AimTouchSGPrio or 1
            boneIdx = _G.XthrlenState.CustomTextData.AimTouchSGBone or 2
            speedVal = _G.XthrlenState.CustomTextData.AimTouchSGSpeed or 80
            fovVal = _G.XthrlenState.CustomTextData.AimTouchSGFOV or 40
            maxDistMeters = _G.XthrlenState.CustomTextData.AimTouchSGDist or 30
            useVisCheck = _G.XthrlenConfig.AimTouchSGVisCheck
            igKnock = _G.XthrlenConfig.AimTouchSGIgKnock
            igBot = _G.XthrlenConfig.AimTouchSGIgBot
            
        elseif isADS then
            if isSniper and _G.XthrlenConfig.AimTouchScopeSniper then
                cond = _G.XthrlenState.CustomTextData.AimTouchSniperCond or 2
                if cond == 1 and not isFiring then return end
                prioMode = _G.XthrlenState.CustomTextData.AimTouchSniperPrio or 1
                boneIdx = _G.XthrlenState.CustomTextData.AimTouchSniperBone or 1
                speedVal = _G.XthrlenState.CustomTextData.AimTouchSniperSpeed or 30
                fovVal = _G.XthrlenState.CustomTextData.AimTouchSniperFOV or 20
                maxDistMeters = _G.XthrlenState.CustomTextData.AimTouchSniperDist or 400
                useVisCheck = _G.XthrlenConfig.AimTouchSniperVisCheck
                igKnock = _G.XthrlenConfig.AimTouchSniperIgKnock
                igBot = _G.XthrlenConfig.AimTouchSniperIgBot
                predVal = _G.XthrlenState.CustomTextData.AimTouchSniperPred or 0
            elseif _G.XthrlenConfig.AimTouchScopeAll then
                cond = _G.XthrlenState.CustomTextData.AimTouchScopeCond or 1
                if cond == 1 and not isFiring then return end
                prioMode = _G.XthrlenState.CustomTextData.AimTouchScopePrio or 1
                boneIdx = 1
                speedVal = _G.XthrlenState.CustomTextData.AimTouchScopeSpeed or 100
                fovVal = _G.XthrlenState.CustomTextData.AimTouchScopeFOV or 30
                maxDistMeters = _G.XthrlenState.CustomTextData.AimTouchScopeDist or 100
                useVisCheck = _G.XthrlenConfig.AimTouchScopeVisCheck
                igKnock = _G.XthrlenConfig.AimTouchScopeIgKnock
                igBot = _G.XthrlenConfig.AimTouchScopeIgBot
                predVal = _G.XthrlenState.CustomTextData.AimTouchScopePred or 0
            else
                return
            end
        else
            if not _G.XthrlenConfig.AimTouchHipfire then return end
            cond = _G.XthrlenState.CustomTextData.AimTouchHipCond or 1
            if cond == 1 and not isFiring then return end 
            prioMode = _G.XthrlenState.CustomTextData.AimTouchHipPrio or 1
            boneIdx = 1
            speedVal = _G.XthrlenState.CustomTextData.AimTouchHipSpeed or 100
            fovVal = _G.XthrlenState.CustomTextData.AimTouchHipFOV or 30
            maxDistMeters = _G.XthrlenState.CustomTextData.AimTouchHipDist or 100
            useVisCheck = _G.XthrlenConfig.AimTouchHipVisCheck
            igKnock = _G.XthrlenConfig.AimTouchHipIgKnock
            igBot = _G.XthrlenConfig.AimTouchHipIgBot
        end

        local currentMaxDist = maxDistMeters * 100 
        local enemies = _G.GetEnemyTargetsFromActors(currentMaxDist)
        if not enemies or #enemies == 0 then return end
        
        local FVector2D = AimV2
        local UGameplayStatics = AimGameplayStatics
        local KismetMathLibrary = AimMath
        if not FVector2D or not UGameplayStatics or not KismetMathLibrary then return end
        
        local camManager = UGameplayStatics.GetPlayerCameraManager(pc, 0)
        if not slua.isValid(camManager) then return end
        
        local camLoc = camManager:GetCameraLocation()
        if not camLoc then return end
        
        local ui_util = AimUI
        if not ui_util then return end
        
        local viewportSize = ui_util.GetViewportSize()
        if not viewportSize then return end
        
        local centerX = viewportSize.X * 0.5
        local centerY = viewportSize.Y * 0.5
        local FOV_RADIUS = _G.LunarFeatures.CircleRadiusPixels(pc,"aim")
        
        local bestTarget = nil
        local bestScore = 99999999 
        
        local selected=_G.LunarFeatures.Settings.AimTarget
        boneIdx=selected==2 and 2 or (selected==3 and 5 or 1)
        local selBoneName=selected==2 and "spine_03" or (selected==3 and "calf_l" or "head")

        for i, target in ipairs(enemies) do
            repeat
            if not slua.isValid(target) then break end
            
            pcall(function()
                if slua.isValid(target.Mesh) then
                    target.Mesh.MeshComponentUpdateFlag = 0
                end
            end)
            
            if igKnock and target.HealthStatus == 1 then break end
            
            if igBot then
                local tIsBot = false
                if target.bIsAI == true or target.IsAI == true then tIsBot = true end
                local pState = target.PlayerState
                if slua.isValid(pState) and (pState.bIsABot or pState.bIsBot) then tIsBot = true end
                if tIsBot then break end
            end
            
            if useVisCheck then
                local curTime = _G.LunarFeatures.Now()
                local tId = type(target.GetUniqueID) == "function" and target:GetUniqueID() or tostring(target)
                _G.AimTouchVisCache = _G.AimTouchVisCache or {}
                if not _G.AimTouchVisCache[tId] or curTime < _G.AimTouchVisCache[tId].time or (curTime - _G.AimTouchVisCache[tId].time) > 0.2 then
                    local isHidden = true
                    pcall(function() if pc:LineOfSightTo(target) then isHidden = false end end)
                    _G.AimTouchVisCache[tId] = { hidden = isHidden, time = curTime }
                end
                if _G.AimTouchVisCache[tId].hidden then break end
            end
            
            local tPos = target.GetBonePos and target:GetBonePos(selBoneName, {X=0, Y=0, Z=0})
            if not tPos or (tPos.X == 0 and tPos.Y == 0 and tPos.Z == 0) then
                if type(target.GetSocketLocation) == "function" then
                    tPos = target:GetSocketLocation(selBoneName)
                end
            end
            if not tPos or (tPos.X == 0 and tPos.Y == 0 and tPos.Z == 0) then
                if type(target.K2_GetActorLocation) == "function" then
                    tPos = target:K2_GetActorLocation()
                    if tPos then
                        if boneIdx == 1 then tPos.Z = tPos.Z + 70
                        elseif boneIdx == 2 then tPos.Z = tPos.Z + 40
                        elseif boneIdx == 3 then tPos.Z = tPos.Z + 20
                        elseif boneIdx == 5 then tPos.Z = tPos.Z - 60 end
                    end
                end
            end
            if not tPos or (tPos.X == 0 and tPos.Y == 0 and tPos.Z == 0) then break end
            
            local screen = FVector2D()
            local success,outScreen = pc:ProjectWorldLocationToScreen(tPos, screen, false)
            if outScreen then screen=outScreen end
            if not success or screen.X <= 0 or screen.Y <= 0 then break end
            
            local dx = screen.X - centerX
            local dy = screen.Y - centerY
            local distScreen = math.sqrt(dx*dx + dy*dy)
            
            if distScreen > FOV_RADIUS then break end
            
            local currentScore = distScreen
            if prioMode == 2 then currentScore = player:GetDistanceTo(target)
            elseif prioMode == 3 then currentScore = target.Health or 100
            elseif prioMode == 4 then 
                local hp = target.Health or 100
                local maxhp = target.HealthMax or 100
                if maxhp <= 0 then maxhp = 100 end
                currentScore = hp / maxhp
            end
            
            if currentScore < bestScore then
                bestScore = currentScore
                bestTarget = target
            end
            
            until true
        end
        
        local cache=_G.AimTouchVisCache
        local clock=_G.LunarFeatures.Now()
        if cache and (not _G.LunarFeatures.AimPruneDue or clock>=_G.LunarFeatures.AimPruneDue) then
            for key,entry in pairs(cache) do if clock<entry.time or clock-entry.time>1 then cache[key]=nil end end
            _G.LunarFeatures.AimPruneDue=clock+0.5
        end
        if not slua.isValid(bestTarget) then return end
        
        local finalBonePos = bestTarget.GetBonePos and bestTarget:GetBonePos(selBoneName, {X=0, Y=0, Z=0})
        if not finalBonePos or (finalBonePos.X == 0 and finalBonePos.Y == 0 and finalBonePos.Z == 0) then
            if type(bestTarget.GetSocketLocation) == "function" then
                finalBonePos = bestTarget:GetSocketLocation(selBoneName)
            end
        end
        if not finalBonePos or (finalBonePos.X == 0 and finalBonePos.Y == 0 and finalBonePos.Z == 0) then
            if type(bestTarget.K2_GetActorLocation) == "function" then
                finalBonePos = bestTarget:K2_GetActorLocation()
                if finalBonePos then
                    if boneIdx == 1 then finalBonePos.Z = finalBonePos.Z + 70
                    elseif boneIdx == 2 then finalBonePos.Z = finalBonePos.Z + 40
                    elseif boneIdx == 3 then finalBonePos.Z = finalBonePos.Z + 20
                    elseif boneIdx == 5 then finalBonePos.Z = finalBonePos.Z - 60 end
                end
            end
        end
        if not finalBonePos or (finalBonePos.X == 0 and finalBonePos.Y == 0 and finalBonePos.Z == 0) then return end
        
        local tVelocity = nil
        pcall(function()
            if type(bestTarget.GetVelocity) == "function" then
                tVelocity = bestTarget:GetVelocity()
            end
        end)

        if not isMortar and predVal > 0 then
            pcall(function()
                if tVelocity and (tVelocity.X ~= 0 or tVelocity.Y ~= 0) then
                    local distToEnemy = player:GetDistanceTo(bestTarget) / 100.0
                    local ToF = (distToEnemy / 800.0) * (predVal / 50.0) 
                    finalBonePos.X = finalBonePos.X + (tVelocity.X * ToF)
                    finalBonePos.Y = finalBonePos.Y + (tVelocity.Y * ToF)
                end
            end)
        end

        if isADS and isFiring then
            local dist = player:GetDistanceTo(bestTarget) / 100.0
            finalBonePos.Z = finalBonePos.Z - (dist * 1.1)
        end

        local rot = KismetMathLibrary.FindLookAtRotation(camLoc, finalBonePos)
        if not rot then return end
        
        local currentRot = pc:GetControlRotation()
        if not currentRot then return end

        if not isADS then
            _G.XthrlenState.offPitch = 0
            _G.XthrlenState.offYaw   = 0
        end

        local dPitch = rot.Pitch - currentRot.Pitch
        local dYaw   = rot.Yaw   - currentRot.Yaw

        if isADS then
            local camRot = nil
            if type(camManager.GetCameraRotation) == "function" then
                camRot = camManager:GetCameraRotation()
            end
            if camRot then
                dYaw   = dYaw   - (camRot.Yaw   - currentRot.Yaw)
                dPitch = dPitch - (camRot.Pitch - currentRot.Pitch)
            end
        end

        if dPitch~=dPitch or dYaw~=dYaw or math.abs(dPitch)==math.huge or math.abs(dYaw)==math.huge then return end
        dPitch=(dPitch+180)%360-180
        dYaw=(dYaw+180)%360-180

        -- Displayed settings remain 100..120. The requested maximum applies
        -- at most half the previous full correction; low settings are gentler.
        local now=_G.LunarFeatures.Now()
        local previous=_G.LunarFeatures.AimLastClock
        local dt=previous and math.max(0.001,math.min(0.05,now-previous)) or 0.011
        _G.LunarFeatures.AimLastClock=now
        local normalized=(_G.LunarFeatures.Clamp(speedVal,100,120,100)-100)/20.0
        local strength=0.02+0.48*normalized*normalized
        local alpha=math.min(0.5,1.0-(1.0-strength)^(dt/0.011))
        local maxTurnRate=10.0+35.0*normalized

        -- Camera-relative ADS error already accounts for view/controller offset.
        -- Repeatedly accumulating target error causes windup and unwanted swipes.
        _G.XthrlenState.offPitch=0;_G.XthrlenState.offYaw=0
        local apply={Pitch=currentRot.Pitch+dPitch,Yaw=currentRot.Yaw+dYaw,Roll=0}

        local pitchDelta=(apply.Pitch-currentRot.Pitch+180)%360-180
        local yawDelta=(apply.Yaw-currentRot.Yaw+180)%360-180
        local pitchStep,yawStep=pitchDelta*alpha,yawDelta*alpha
        local stepLength=math.sqrt(pitchStep*pitchStep+yawStep*yawStep)
        local stepLimit=maxTurnRate*dt
        if stepLength>stepLimit then
            local scale=stepLimit/stepLength
            pitchStep=pitchStep*scale;yawStep=yawStep*scale
        end
        local out={Pitch=currentRot.Pitch+pitchStep,Yaw=currentRot.Yaw+yawStep,Roll=0}

        out = clampAngles(out)
        pc:SetControlRotation(out, "AimTouch")
    end)
    if not ok then _G.LunarFeatures.Error("Aim",err) end
end



_G.LunarFeatures.Aim={Tick=_G.AimTouch}
end

-- Preserve the reference's DrawDyeing/Highlight/IdeaOutline settings and cadence.
-- Deduplicate mesh identities; do not assume the game leaves material flags alone.
do
    local F=_G.LunarFeatures
    local valid=g_masterahsanyt_ESPValid
    local classes={}
    for _,name in ipairs({"SkeletalMeshComponent","StaticMeshComponent"}) do
        local ok,value=pcall(import,name)
        if ok and value then classes[#classes+1]=value end
    end
    local W={Meshes={},Pawns={},LastTick=-999,LastCleanup=-999,CleanupInterval=1/60,ConsoleWorld=nil,Applied=0}
    F.Wall=W
    local properties={
        {"SetDrawDyeing","bDrawDyeing"},{"SetDrawHighlight","bDrawHighlight"},
        {"SetDrawIdeaOutline","bDrawIdeaOutline"},{"SetRenderCustomDepth","bRenderCustomDepth"}
    }
    local function calls(vis,occ)
        return {
            {"SetDrawDyeing",true},{"SetDrawDyeingMode",1},{"SetVisibleDyeingColor",vis},{"SetOccludedDyeingColor",occ},
            {"SetDyeingColorFadeDistance",99999.0},{"SetDyeingColorMinMaxDistance",0.0,99999.0},
            {"SetDrawHighlight",true},{"OverrideHighlightColor",vis},{"SetHighlightCanBeOccluded",false},
            {"SetDrawIdeaOutline",true},{"SetIdeaOutlineNew",true},{"SetIdeaOutlineOcclusionHighlight",true},
            {"OverrideIdeaOutlineColor",vis},{"SetIdeaOutlineOcclusionColor",occ},{"OverrideIdeaOutlineThickness",20.0},
            {"SetIdeaOverrideOutlineAndOcclusion",true},{"SetRenderCustomDepth",true},{"SetCustomDepthStencilValue",255}
        }
    end
    -- Wall shader colors retain the working intensity 100 and alpha 100.
    -- Slot 6 uses the supplied saffron RGB (100,1,0); slot 7 is red.
    local palette={{100,0,35},{100,100,100},{0,100,100},{0,100,0},
        {100,100,0},{100,1,0},{100,0,0}}
    W.Palette=palette
    local colorCalls
    W.UpdateColors=function()
        local a=palette[F.Settings.WallVisible] or palette[1]
        local b=palette[F.Settings.WallOccluded] or palette[2]
        local vis=g_masterahsanyt_ESPColor(a[1],a[2],a[3],100)
        local occ=g_masterahsanyt_ESPColor(b[1],b[2],b[3],100)
        colorCalls=calls(vis,occ)
        W.LastTick=-999
    end
    W.UpdateColors()
    local function invoke(mesh,call)
        local method=mesh[call[1]]
        if not method then return end
        if call[3]~=nil then method(mesh,call[2],call[3]) else method(mesh,call[2]) end
    end
    local function restore(mesh,state)
        if not valid(mesh) then return end
        for _,pair in ipairs(properties) do
            pcall(function() if mesh[pair[1]] then mesh[pair[1]](mesh,state[pair[2]]==true) end end)
        end
    end
    W.Stop=function()
        for mesh,state in pairs(W.Meshes) do restore(mesh,state) end
        W.Meshes={};W.Pawns={}
        W.LastTick=-999;W.LastCleanup=-999
    end
    local function relevant(pawn,myLocation,maxRange,pc)
        local entry=ESPShared.GetFrameRecord(pawn)
        return entry.Alive and ESPShared.InRange(entry,myLocation,maxRange)
            and pc and ESPShared.ProbeActor(pc,pawn).OnScreen
    end
    W.Cleanup=function(myLocation,maxRange,pc)
        for pawn,meshes in pairs(W.Pawns) do
            if not relevant(pawn,myLocation,maxRange,pc) then
                for mesh in pairs(meshes) do
                    local state=W.Meshes[mesh]
                    if state then restore(mesh,state);W.Meshes[mesh]=nil end
                end
                W.Pawns[pawn]=nil
            end
        end
    end
    local function apply(mesh,pawn,seen)
        if not valid(mesh) or seen[mesh] then return end
        seen[mesh]=true
        local original=W.Meshes[mesh]
        if not original then
            original={}
            for _,pair in ipairs(properties) do pcall(function() original[pair[2]]=mesh[pair[2]]==true end) end
            W.Meshes[mesh]=original
        end
        if original.Pawn and original.Pawn~=pawn then
            local old=W.Pawns[original.Pawn]
            if old then old[mesh]=nil;if next(old)==nil then W.Pawns[original.Pawn]=nil end end
        end
        original.Pawn=pawn
        local owned=W.Pawns[pawn]
        if not owned then owned={};W.Pawns[pawn]=owned end
        owned[mesh]=true
        -- Each protected setter is attempted independently. An unavailable optional
        -- extension does not prevent other reference rendering modes from applying.
        for _,call in ipairs(colorCalls) do
            local ok,err=pcall(invoke,mesh,call)
            if not ok then F.Error("Wall."..call[1],err) end
        end
        W.Applied=W.Applied+1
    end
    W.Tick=function(now,me,pc)
        if not F.Settings.WallEnabled then return end
        now=now or F.Now()
        me=me or g_masterahsanyt_ESPGetLocalCharacter()
        pc=pc or g_masterahsanyt_ESPGetController()
        if not valid(me) or not valid(pc) then W.Stop() return end
        local maxRange=tonumber(_G.g_masterahsanyt_MasterShotESP.MaxRangeMeters) or 450.0
        if maxRange~=maxRange or maxRange<=0 or maxRange==math.huge then maxRange=450.0 end
        local myLocation=ESPShared.GetFrameRecord(me).Location
        if now<W.LastCleanup or now-W.LastCleanup>=W.CleanupInterval-0.000001 then
            W.Cleanup(myLocation,maxRange,pc);W.LastCleanup=now
        end
        if now>=W.LastTick and now-W.LastTick<0.30-0.000001 then return end
        W.LastTick=now
        local world=g_masterahsanyt_ESPWorld()
        if world~=W.ConsoleWorld then
            local ok=pcall(function()
                if not world or not UKismetSystemLibrary.ExecuteConsoleCommand then return end
                for _,command in ipairs({"r.EnableDrawDyeingColor 1","r.CustomDepth 3","r.IdeaOutline.Enable 1","r.Highlight.Enable 1"}) do
                    UKismetSystemLibrary.ExecuteConsoleCommand(world,command)
                end
            end)
            if ok and world then W.ConsoleWorld=world end
        end
        local pawns=ESPShared.GetFramePawns()
        if not pawns then return end
        local seen={}
        local myTeam=me.TeamID or 0
        for _,pawn in pairs(pawns) do
            if valid(pawn) and pawn~=me and pawn.TeamID~=myTeam and relevant(pawn,myLocation,maxRange,pc) then
                pcall(function() apply(pawn.Mesh,pawn,seen) end)
                local avatar=nil
                pcall(function()
                    avatar=pawn.CharacterAvatarComp2_BP
                    if not avatar and pawn.getAvatarComponent2 then avatar=pawn:getAvatarComponent2() end
                end)
                if avatar and avatar.GetMeshCompBySlot then
                    for slot=0,7 do pcall(function() apply(avatar:GetMeshCompBySlot(slot),pawn,seen) end) end
                end
                for _,class in ipairs(classes) do
                    pcall(function()
                        if not pawn.GetComponentsByClass then return end
                        local components=pawn:GetComponentsByClass(class)
                        if components then for i=0,components:Num()-1 do apply(components:Get(i),pawn,seen) end end
                    end)
                end
                pcall(function()
                    local weapon=pawn.GetCurrentWeapon and pawn:GetCurrentWeapon()
                    if valid(weapon) then apply(weapon.Mesh,pawn,seen) end
                end)
            end
        end
        for mesh,state in pairs(W.Meshes) do
            if not seen[mesh] then
                restore(mesh,state);W.Meshes[mesh]=nil
                local owned=W.Pawns[state.Pawn]
                if owned then owned[mesh]=nil;if next(owned)==nil then W.Pawns[state.Pawn]=nil end end
            end
        end
    end
    _G.StartWallhack=function() F.SetWall(true) end
    _G.StopWallhack=function() F.SetWall(false) end
end

do
_G.g_Botmater_ESPOptions = _G.g_Botmater_ESPOptions or {
    Name = false,
    Line = false,
    Health = false,
    Distance = false,
    EnemyCounter = false,
    Box = false,
    Skeleton = false,
}
if _G.g_Botmater_ESPOptions.Skeleton==nil then _G.g_Botmater_ESPOptions.Skeleton=false end

_G.g_Botmater_MasterShotESP = _G.g_Botmater_MasterShotESP or {
    Enabled = true,
    MaxRangeMeters = 300.0,
    ScanInterval = 0.05,
    UpdateInterval = 1/60,
    TransformInterval = 0.033,
    MaxRendered = 10,
    TracerThickness = 1.0,
    NameGap = 2.0,
    NameFontSize = 9,
    DistanceFontSize = 10,
    DistanceBelowFeet = 14,
}
-- ESP V1 owns its visuals, including the transferred skeleton.

local g_Botmater_ShotESP = {
    Skeletons={},BoneMeshes={},BoneActors={},BoneNameCache={},BonePoints={},Boxes={},
    Canvas = nil,
    Enemies = {},
    Lines = {},
    Names = {},
    LastScanClock = -999.0,
    LastTransformClock = -999.0,
    LastWorld = nil,
    CanvasScaleX = 1.0,
    CanvasScaleY = 1.0,
    CanvasOffsetX = 0.0,
    CanvasOffsetY = 0.0,
    LastPawn=nil,
    LastController=nil,
    Active={},
    Alive={},
    LastProjected={},
    RealCount = 0,
    BotCount = 0,
}

local V2 = _G.FVector2D
if not V2 then pcall(function() V2 = import("Vector2D") end) end
local LinearColor = _G.FLinearColor
if not LinearColor then pcall(function() LinearColor = import("LinearColor") end) end
local SlateBlueprintLibrary = nil
pcall(function() SlateBlueprintLibrary = import("SlateBlueprintLibrary") end)
local WidgetLayoutLibrary = nil
pcall(function() WidgetLayoutLibrary = import("WidgetLayoutLibrary") end)

local function g_Botmater_ESPV2(x, y)
    if V2 then return V2(x, y) end
    return {X = x, Y = y}
end

local function g_Botmater_ESPColor(r, g, b, a)
    if LinearColor then return LinearColor(r, g, b, a or 1.0) end
    return {R=r, G=g, B=b, A=a or 1.0}
end

local COLOR_REAL_VIS_RED          = g_Botmater_ESPColor(1.00, 0.00, 0.00, 1.00)
local COLOR_BOT_VIS_CYAN          = g_Botmater_ESPColor(0.10, 1.00, 1.00, 1.00)

local COLOR_TEXT_WHITE            = g_Botmater_ESPColor(1.00, 1.00, 1.00, 1.00)
local COLOR_TEXT_BLACK            = g_Botmater_ESPColor(0.00, 0.00, 0.00, 1.00)


local CACHE_COUNTER_PLAYER_BG   = g_Botmater_ESPColor(0.07, 0.008, 0.008, 1.0)
local CACHE_COUNTER_BOT_BG      = g_Botmater_ESPColor(0.008, 0.07, 0.07, 1.0)
local CACHE_COUNTER_PLAYER_TEXT = g_Botmater_ESPColor(1.0,0.86,0.84,1.0)
local CACHE_COUNTER_BOT_TEXT    = g_Botmater_ESPColor(0.82,1.0,1.0,1.0)


local COLOR_HP = {
    RealText=g_Botmater_ESPColor(1.0,0.86,0.84,1.0),
    BotText=g_Botmater_ESPColor(0.82,1.0,1.0,1.0),
    RealMid=g_Botmater_ESPColor(0.78,0.0,0.0,1.0),
    RealLow=g_Botmater_ESPColor(0.55,0.0,0.0,1.0),
    BotMid=g_Botmater_ESPColor(0.075,0.75,0.75,1.0),
    BotLow=g_Botmater_ESPColor(0.055,0.55,0.55,1.0),
    RealBG=g_Botmater_ESPColor(0.06,0.005,0.005,0.75),
    BotBG=g_Botmater_ESPColor(0.005,0.06,0.06,0.75)}

-- Ensure old in-memory options do not retain the tiny shipped label fonts.
_G.g_Botmater_MasterShotESP.NameFontSize=math.max(12,tonumber(_G.g_Botmater_MasterShotESP.NameFontSize) or 12)
_G.g_Botmater_MasterShotESP.DistanceFontSize=math.max(12,tonumber(_G.g_Botmater_MasterShotESP.DistanceFontSize) or 12)

local function g_Botmater_ESPGetColors(isBot)
    if isBot then
        return COLOR_BOT_VIS_CYAN, COLOR_HP.BotText
    else
        return COLOR_REAL_VIS_RED, COLOR_HP.RealText
    end
end

local function g_Botmater_ESPValid(obj)
    if not obj then return false end
    local ok, valid = pcall(function() return slua.isValid(obj) end)
    return ok and valid == true
end

local function g_Botmater_ESPNow() return _G.LunarFeatures.Now() end

local function g_Botmater_ESPWorld()
    local w = nil
    pcall(function() if slua and slua.getWorld then w = slua.getWorld() end end)
    return w
end

local function g_Botmater_ESPGetController() return g_masterahsanyt_ESPGetController() end
local function g_Botmater_ESPGetLocalCharacter() return g_masterahsanyt_ESPGetLocalCharacter() end

local function g_Botmater_ESPGetPlayerState(character)
    if not g_Botmater_ESPValid(character) then return nil end
    local ps = nil
    pcall(function()
        if character.GetPlayerStateSafety then ps = character:GetPlayerStateSafety() end
    end)
    if not g_Botmater_ESPValid(ps) then
        pcall(function() if character.GetPlayerState then ps = character:GetPlayerState() end end)
    end
    if not g_Botmater_ESPValid(ps) then
        pcall(function() ps = character.PlayerState end)
    end
    return g_Botmater_ESPValid(ps) and ps or nil
end

local function g_Botmater_ESPNormalizeName(value)
    if value == nil or value == false then return nil end
    local ok, text = pcall(tostring, value)
    if not ok or not text then return nil end
    text = text:gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" or text == "nil" or text == "None" or text == "NULL" then return nil end
    return text
end

local function g_Botmater_ESPResolvePlayerName(character)
    if not g_Botmater_ESPValid(character) then return nil end
    local name = nil
    local function take(value)
        if not name then name = g_Botmater_ESPNormalizeName(value) end
    end
    pcall(function() if character.GetPlayerNameSafety then take(character:GetPlayerNameSafety()) end end)
    pcall(function() if not name and character.GetPlayerName then take(character:GetPlayerName()) end end)
    pcall(function() if not name then take(character.PlayerName) end end)
    pcall(function() if not name then take(character.NickName) end end)
    if not name then
        local ps = g_Botmater_ESPGetPlayerState(character)
        if ps then
            pcall(function() if ps.GetPlayerName then take(ps:GetPlayerName()) end end)
            pcall(function() if not name then take(ps.PlayerName) end end)
            pcall(function() if not name then take(ps.PlayerNamePrivate) end end)
            pcall(function() if not name then take(ps.NickName) end end)
        end
    end
    return name
end

local function g_Botmater_ESPGetPlayerKey(c) return g_masterahsanyt_ESPGetPlayerKey(c) end

local function g_Botmater_ESPGetTeamID(character)
    if not g_Botmater_ESPValid(character) then return nil end
    local id = nil
    pcall(function() if character.GetTeamID then id = character:GetTeamID() end end)
    if id == nil then pcall(function() id = character.TeamID end) end
    if id == nil then
        local ps = g_Botmater_ESPGetPlayerState(character)
        if ps then
            pcall(function() if ps.GetTeamID then id = ps:GetTeamID() end end)
            if id == nil then pcall(function() id = ps.TeamID end) end
        end
    end
    return id
end

local function g_Botmater_ESPGetHealthPct(character)
    if not g_Botmater_ESPValid(character) then return 1.0 end
    local hp, maxHp = nil, nil
    pcall(function() hp = character.Health end)
    if type(hp) ~= "number" then pcall(function() hp = character.HP end) end
    pcall(function() maxHp = character.MaxHealth end)
    if type(maxHp) ~= "number" then pcall(function() maxHp = character.MaxHP end) end
    if not ESPShared.Finite(hp) then return 1.0 end
    if not ESPShared.Finite(maxHp) or maxHp <= 0 then maxHp = 100 end
    local pct = hp / maxHp
    if pct < 0 then pct = 0 end
    if pct > 1 then pct = 1 end
    return pct
end

local function g_Botmater_ESPGetHealthColor(pct,isBot)
    pct = tonumber(pct) or 1.0
    if pct >= 0.75 then return isBot and COLOR_BOT_VIS_CYAN or COLOR_REAL_VIS_RED
    elseif pct >= 0.50 then return isBot and COLOR_HP.BotMid or COLOR_HP.RealMid
    else return isBot and COLOR_HP.BotLow or COLOR_HP.RealLow end
end

local function g_Botmater_ESPIsBot(c)
    g_Botmater_ShotESP._BotCache=g_Botmater_ShotESP._BotCache or {}
    return g_masterahsanyt_ESPIsBot(c,g_masterahsanyt_ESPGetPlayerKey(c),g_Botmater_ShotESP._BotCache,_G.LunarFeatures.Now())
end

-- Deferred cleanup owns widgets only, never an actor, key or player name.
-- Admission is stopped well below the hard limit while native cleanup fails.
local V1Cleanup={Items={},Members={},Count=0,Cursor=1,Due=0,Limit=512,AdmissionLimit=128}
function V1Cleanup.Try(widget)
    if not g_Botmater_ESPValid(widget) then return true end
    local hidden,accepted=pcall(function() return widget:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed) end)
    if not hidden or accepted==false then pcall(function() widget:SetRenderOpacity(0) end) end
    local ok,result=pcall(function() return widget:RemoveFromParent() end)
    if not ok or result==false then return false end
    local checked,parent=pcall(function() return widget:GetParent() end)
    return not checked or parent==nil
end
function V1Cleanup.Retire(widget)
    if not widget then return true end
    if V1Cleanup.Members[widget] then return true end
    if V1Cleanup.Try(widget) then return true end
    if V1Cleanup.Count>=V1Cleanup.Limit then return false end
    V1Cleanup.Count=V1Cleanup.Count+1
    V1Cleanup.Items[V1Cleanup.Count]=widget
    V1Cleanup.Members[widget]=true
    return true
end
function V1Cleanup.Pump(now)
    if V1Cleanup.Count==0 then return end
    if now>=V1Cleanup.Due-0.05 and now<V1Cleanup.Due then return end
    V1Cleanup.Due=now+0.05
    local budget=math.min(8,V1Cleanup.Count)
    while budget>0 and V1Cleanup.Count>0 do
        budget=budget-1
        local i=V1Cleanup.Cursor
        if i>V1Cleanup.Count then i=1 end
        local widget=V1Cleanup.Items[i]
        if V1Cleanup.Try(widget) then
            V1Cleanup.Members[widget]=nil
            V1Cleanup.Items[i]=V1Cleanup.Items[V1Cleanup.Count]
            V1Cleanup.Items[V1Cleanup.Count]=nil
            V1Cleanup.Count=V1Cleanup.Count-1
            V1Cleanup.Cursor=i
        else
            V1Cleanup.Cursor=i+1
        end
    end
end
ESPWidgetPool.V1.Remove=V1Cleanup.Retire

local function g_Botmater_ESPDestroyWidgetData(data)
    if not data then return true end
    if ESPWidgetPool.Release(data) then return true end
    return V1Cleanup.Retire(data.Widget or data.Container)
end

local g_Botmater_SkeletonClear, g_Botmater_SkeletonHide
local function g_Botmater_ESPResetWidgets()
    ESPShared.Frame.V1CanvasChecked=false
    ESPWidgetPool.V1.Enabled=false
    if g_Botmater_SkeletonClear then
        for key in pairs(g_Botmater_ShotESP.Skeletons) do g_Botmater_SkeletonClear(key) end
    end
    for _,registry in ipairs({g_Botmater_ShotESP.Lines,g_Botmater_ShotESP.Names,g_Botmater_ShotESP.Boxes}) do
        for key,data in pairs(registry) do
            if g_Botmater_ESPDestroyWidgetData(data) then registry[key]=nil end
        end
    end
    g_Botmater_ShotESP.Canvas=nil
    g_Botmater_ShotESP.RootUI=nil
    g_Botmater_ShotESP.Enemies={}
    g_Botmater_ShotESP._BotCache={}
    g_Botmater_ShotESP.Active={}
    g_Botmater_ShotESP.Alive={}
    g_Botmater_ShotESP.LastProjected={}
    g_Botmater_ShotESP.RealCount=0;g_Botmater_ShotESP.BotCount=0
    g_Botmater_ShotESP.LastScanClock=-999
    g_Botmater_ShotESP.LastTransformClock=-999
    g_Botmater_ShotESP.LastPawn=nil;g_Botmater_ShotESP.LastController=nil
    g_Botmater_ShotESP.CanvasScaleX=1;g_Botmater_ShotESP.CanvasScaleY=1
    g_Botmater_ShotESP.CanvasOffsetX=0;g_Botmater_ShotESP.CanvasOffsetY=0
    g_Botmater_ShotESP.TransformReady=false
    g_Botmater_ShotESP.TransformW=nil;g_Botmater_ShotESP.TransformH=nil
    ESPWidgetPool.Flush(ESPWidgetPool.V1)
    ESPWidgetPool.V1.Enabled=true
end

local function g_Botmater_ESPGetCanvas()
    -- Compare the current HUD identity; native validity alone does not mean
    -- that a retained canvas still belongs to the visible HUD.
    local frame=ESPShared.Frame
    if frame.Active and frame.V1CanvasChecked then
        return g_Botmater_ESPValid(g_Botmater_ShotESP.Canvas) and g_Botmater_ShotESP.Canvas or nil
    end
    local root
    pcall(function()
        local ui=require("GameLua.Mod.BaseMod.Common.UI.InGameUITools")
        if ui and ui.GetMainControlBaseUI then root=ui.GetMainControlBaseUI() end
    end)
    if not g_Botmater_ESPValid(root) then
        if g_Botmater_ShotESP.Canvas then g_Botmater_ESPResetWidgets() end
        return nil
    end
    local canvas
    pcall(function()
        if g_Botmater_ESPValid(root.CanvasPanel_0) then canvas=root.CanvasPanel_0
        elseif g_Botmater_ESPValid(root.CanvasPanel_42) then canvas=root.CanvasPanel_42 end
    end)
    if not g_Botmater_ESPValid(canvas) then
        if g_Botmater_ShotESP.Canvas then g_Botmater_ESPResetWidgets() end
        return nil
    end
    if g_Botmater_ShotESP.Canvas~=canvas or g_Botmater_ShotESP.RootUI~=root then
        g_Botmater_ESPResetWidgets()
        g_Botmater_ShotESP.Canvas=canvas;g_Botmater_ShotESP.RootUI=root
    end
    if frame.Active then frame.V1CanvasChecked=true end
    return canvas
end

local function g_Botmater_ESPViewport(pc) return g_masterahsanyt_ESPViewport(pc) end

local function g_Botmater_ESPGetCanvasLocalSize()
    local canvas = g_Botmater_ESPGetCanvas()
    if not g_Botmater_ESPValid(canvas) then return nil, nil end
    local cw, ch = nil, nil
    pcall(function()
        local geo = canvas:GetCachedGeometry()
        if not geo then return end
        local size = nil
        if geo.GetLocalSize then size = geo:GetLocalSize()
        elseif SlateBlueprintLibrary and SlateBlueprintLibrary.GetLocalSize then size = SlateBlueprintLibrary.GetLocalSize(geo) end
        if size and ESPShared.Finite(size.X) and ESPShared.Finite(size.Y) and size.X > 1 and size.Y > 1 then
            cw, ch = tonumber(size.X), tonumber(size.Y)
        end
    end)
    return cw, ch
end

local function g_Botmater_ESPUpdateCanvasTransform(pc)
    local state=g_Botmater_ShotESP
    local canvas=g_Botmater_ESPGetCanvas()
    if not g_Botmater_ESPValid(canvas) then return false end
    local width,height=ESPShared.ViewSize(pc)
    local sameViewport=state.TransformW==width and state.TransformH==height
    local calibrated=false
    pcall(function()
        local geo=canvas:GetCachedGeometry()
        if SlateBlueprintLibrary and SlateBlueprintLibrary.AbsoluteToLocal and geo then
            local p0=SlateBlueprintLibrary.AbsoluteToLocal(geo,g_Botmater_ESPV2(0,0))
            local p1=SlateBlueprintLibrary.AbsoluteToLocal(geo,g_Botmater_ESPV2(100,100))
            if p0 and p1 and ESPShared.Finite(p0.X) and ESPShared.Finite(p0.Y)
                and ESPShared.Finite(p1.X) and ESPShared.Finite(p1.Y)
                and math.abs(p0.X)<1e7 and math.abs(p0.Y)<1e7
                and p1.X>p0.X and p1.Y>p0.Y
                and p1.X-p0.X<10000 and p1.Y-p0.Y<10000 then
                state.CanvasScaleX=(p1.X-p0.X)/100
                state.CanvasScaleY=(p1.Y-p0.Y)/100
                state.CanvasOffsetX=p0.X;state.CanvasOffsetY=p0.Y
                calibrated=true
            end
        end
    end)
    -- A transient missing geometry sample must not toggle coordinate systems.
    if not calibrated and state.TransformReady and sameViewport then return true end
    if not calibrated then
        local scale=1
        pcall(function()
            if WidgetLayoutLibrary and WidgetLayoutLibrary.GetViewportScale then
                local s=WidgetLayoutLibrary.GetViewportScale(pc)
                if ESPShared.Finite(s) and s>=0.01 and s<=100 then scale=s end
            end
        end)
        state.CanvasScaleX=1/scale;state.CanvasScaleY=1/scale
        state.CanvasOffsetX=0;state.CanvasOffsetY=0
    end
    state.TransformReady=true;state.TransformW=width;state.TransformH=height
    return true
end

local function g_Botmater_ESPSetFont(widget,size) g_masterahsanyt_ESPSetFont(widget,size,0) end
local function g_Botmater_ESPSetTextColor(widget,color) g_masterahsanyt_ESPSetTextColor(widget,color) end

local function g_Botmater_ESPCreateLine(color)
    if V1Cleanup.Count>=V1Cleanup.AdmissionLimit then return nil end
    local canvas = g_Botmater_ESPGetCanvas()
    if not g_Botmater_ESPValid(canvas) then return nil end
    local pooled=true and ESPWidgetPool.Take(ESPWidgetPool.V1,"Line",canvas)
    if pooled then
        local ok=pcall(function() pooled.Widget:SetBrushColor(color) end)
        if ok then pooled.Visible=false;return pooled end
        V1Cleanup.Retire(pooled.Widget)
    end
    local border = nil
    pcall(function() border = CGame:NewObjectFromPath("/Script/UMG.Border", canvas) end)
    if not g_Botmater_ESPValid(border) then return nil end
    pcall(function()
        border:SetBrushColor(color)
        border:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
        border:SetRenderTransformPivot(g_Botmater_ESPV2(0.0, 0.5))
    end)
    local slot = nil
    pcall(function() slot = canvas:AddChildToCanvas(border) end)
    if not slot then g_Botmater_ESPDestroyWidgetData({Widget=border}) return nil end
    pcall(function() slot:SetAutoSize(false) slot:SetZOrder(30) end)
    local data={Widget=border, Slot=slot, Visible=true}
    if true then ESPWidgetPool.Tag(ESPWidgetPool.V1,"Line",canvas,data) end
    return data
end

local function g_Botmater_ESPDrawLine(...) return g_masterahsanyt_ESPDrawLine(...) end

local function g_Botmater_ESPHide(data)
    if data and g_Botmater_ESPValid(data.Widget) then
        if data.Visible ~= false then
            pcall(function() data.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed) end)
            data.Visible = false
        end
    end
end


-- Skeleton uses V1's existing candidates, frame transforms and widget pool.
-- There is no additional actor scan, visibility query or timer.
g_Botmater_SkeletonHide=function(key)
    local group=g_Botmater_ShotESP.Skeletons[key]
    if group then for _,line in pairs(group) do g_Botmater_ESPHide(line) end end
end

g_Botmater_SkeletonClear=function(key)
    local state=g_Botmater_ShotESP
    local group=state.Skeletons[key]
    local pending=false
    if group then
        for i,line in pairs(group) do
            if g_Botmater_ESPDestroyWidgetData(line) then group[i]=nil
            else g_Botmater_ESPHide(line);pending=true end
        end
    end
    if not pending then state.Skeletons[key]=nil end
    state.BoneMeshes[key]=nil;state.BoneActors[key]=nil
    state.BoneNameCache[key]=nil;state.BonePoints[key]=nil
end

local function g_Botmater_ESPUpdateSkeleton(key,character,pc,enabled,isBot)
    local state=g_Botmater_ShotESP
    if not enabled then g_Botmater_SkeletonClear(key);return end
    local mesh
    pcall(function()mesh=character.Mesh or (character.GetMesh and character:GetMesh())end)
    if not g_Botmater_ESPValid(mesh) then g_Botmater_SkeletonHide(key);return end
    if state.BoneMeshes[key]~=mesh or state.BoneActors[key]~=character then
        state.BoneMeshes[key]=mesh;state.BoneActors[key]=character
        state.BoneNameCache[key]={};state.BonePoints[key]={}
    end
    local group=state.Skeletons[key]
    if not group then group={};state.Skeletons[key]=group end
    local color=g_Botmater_ESPGetColors(isBot)
    local colorKey=isBot and 'B' or 'P'
    for i=1,#g_masterahsanyt_ESPBoneLinks do
        local line=group[i]
        if line and (line.Broken or not g_Botmater_ESPValid(line.Widget) or not g_Botmater_ESPValid(line.Slot)) then
            if g_Botmater_ESPDestroyWidgetData(line) then group[i]=nil;line=nil end
        end
        if not line and (state.VisualBuildRemaining or 0)>0 then
            state.VisualBuildRemaining=state.VisualBuildRemaining-1
            line=g_Botmater_ESPCreateLine(color);group[i]=line
        end
        if line and line.ColorKey~=colorKey then
            local ok=pcall(function()line.Widget:SetBrushColor(color)end)
            if ok then line.ColorKey=colorKey end
        end
    end
    -- A frame that has exhausted the shared construction budget does not
    -- query bones for actors whose skeleton has no drawable lines yet.
    if next(group)==nil then return end
    local points,cache=state.BonePoints[key],state.BoneNameCache[key]
    for id,names in pairs(g_masterahsanyt_ESPBones) do
        points[id]=g_masterahsanyt_ESPBoneScreen(pc,mesh,id,names,cache,state)
    end
    local ankle=points.la or points.ra
    local height=(points.head and ankle) and math.abs(ankle.Y-points.head.Y) or 360
    local thickness=math.max(1,math.min(2.8,height*.0028))
    for i,link in ipairs(g_masterahsanyt_ESPBoneLinks) do
        local line=group[i]
        if line then
            local a,b=points[link[1]],points[link[2]]
            if a and b then g_Botmater_ESPDrawLine(line,a.X,a.Y,b.X,b.Y,thickness)
            else g_Botmater_ESPHide(line) end
        end
    end
end

local function g_Botmater_ESPCreateNameTag(isBot)
    if V1Cleanup.Count>=V1Cleanup.AdmissionLimit then return nil end
    local canvas = g_Botmater_ESPGetCanvas()
    if not g_Botmater_ESPValid(canvas) then return nil end
    local pooled=ESPWidgetPool.Take(ESPWidgetPool.V1,"NameV1",canvas)
    if pooled then
        local mainColor,textColor=g_Botmater_ESPGetColors(isBot)
        local ok=pcall(function()
            pooled.BottomLine:SetBrushColor(mainColor)
            pooled.BottomLine:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
            pooled.HealthBg:SetBrushColor(isBot and COLOR_HP.BotBG or COLOR_HP.RealBG)
            pooled.HealthFill:SetBrushColor(mainColor)
        end)
        if not ok then V1Cleanup.Retire(pooled.Widget);pooled=nil end
        if pooled then
            g_Botmater_ESPSetTextColor(pooled.Text,textColor)
            g_Botmater_ESPSetTextColor(pooled.DistanceText,textColor)
            g_Botmater_ESPSetFont(pooled.Text,tonumber(_G.g_Botmater_MasterShotESP.NameFontSize) or 9)
            g_Botmater_ESPSetFont(pooled.DistanceText,tonumber(_G.g_Botmater_MasterShotESP.DistanceFontSize) or 10)
            pooled.IsBot=isBot;pooled.Visible=false;pooled.LastHealthPct=-1
        end
        if pooled then return pooled end
    end

    local container = nil
    pcall(function() container = CGame:NewObjectFromPath("/Script/UMG.CanvasPanel", canvas) end)
    if not g_Botmater_ESPValid(container) then return nil end

    local bottomLine = nil
    pcall(function() bottomLine = CGame:NewObjectFromPath("/Script/UMG.Border", container) end)
    local nameText = nil
    pcall(function() nameText = CGame:NewObjectFromPath("/Script/UMG.TextBlock", container) end)
    local distanceText = nil
    pcall(function() distanceText = CGame:NewObjectFromPath("/Script/UMG.TextBlock", container) end)

    local healthBarBg = nil
    pcall(function() healthBarBg = CGame:NewObjectFromPath("/Script/UMG.Border", container) end)
    local healthBarFill = nil
    pcall(function() healthBarFill = CGame:NewObjectFromPath("/Script/UMG.Border", container) end)

    if not g_Botmater_ESPValid(bottomLine)
        or not g_Botmater_ESPValid(nameText)
        or not g_Botmater_ESPValid(distanceText)
        or not g_Botmater_ESPValid(healthBarBg)
        or not g_Botmater_ESPValid(healthBarFill) then
        g_Botmater_ESPDestroyWidgetData({Widget=container})
        return nil
    end

    local mainColor,textColor=g_Botmater_ESPGetColors(isBot)
    local background=isBot and COLOR_HP.BotBG or COLOR_HP.RealBG

    pcall(function()
        container:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
        bottomLine:SetBrushColor(mainColor)
        bottomLine:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
        nameText:SetText("")
        distanceText:SetText("")
        nameText:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
        distanceText:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
        if nameText.SetJustification then nameText:SetJustification(1) end
        if distanceText.SetJustification then distanceText:SetJustification(1) end
        healthBarBg:SetBrushColor(background)
        healthBarBg:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
        healthBarFill:SetBrushColor(mainColor)
        healthBarFill:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
    end)

    g_Botmater_ESPSetTextColor(nameText, textColor)
    g_Botmater_ESPSetTextColor(distanceText, textColor)
    g_Botmater_ESPSetFont(nameText, tonumber(_G.g_Botmater_MasterShotESP.NameFontSize) or 9)
    g_Botmater_ESPSetFont(distanceText, tonumber(_G.g_Botmater_MasterShotESP.DistanceFontSize) or 10)

    local lineSlot, nameSlot, distanceSlot, mainSlot = nil, nil, nil, nil
    local healthBgSlot, healthFillSlot = nil, nil
    pcall(function() lineSlot = container:AddChildToCanvas(bottomLine) end)
    pcall(function() healthBgSlot = container:AddChildToCanvas(healthBarBg) end)
    pcall(function() healthFillSlot = container:AddChildToCanvas(healthBarFill) end)
    pcall(function() nameSlot = container:AddChildToCanvas(nameText) end)
    pcall(function() distanceSlot = container:AddChildToCanvas(distanceText) end)
    pcall(function() mainSlot = canvas:AddChildToCanvas(container) end)

    if not lineSlot or not nameSlot or not distanceSlot or not mainSlot or not healthBgSlot or not healthFillSlot then
        g_Botmater_ESPDestroyWidgetData({Widget=container})
        return nil
    end

    pcall(function()
        lineSlot:SetAutoSize(false) lineSlot:SetAlignment(g_Botmater_ESPV2(0.0, 0.0)) lineSlot:SetZOrder(1)
        healthBgSlot:SetAutoSize(false) healthBgSlot:SetAlignment(g_Botmater_ESPV2(0.0, 0.0)) healthBgSlot:SetZOrder(1)
        healthFillSlot:SetAutoSize(false) healthFillSlot:SetAlignment(g_Botmater_ESPV2(0.0, 0.0)) healthFillSlot:SetZOrder(2)
        nameSlot:SetAutoSize(true) nameSlot:SetAlignment(g_Botmater_ESPV2(0.5, 0.5)) nameSlot:SetZOrder(3)
        distanceSlot:SetAutoSize(true) distanceSlot:SetAlignment(g_Botmater_ESPV2(0.5, 0.5)) distanceSlot:SetZOrder(3)
        mainSlot:SetAutoSize(false) mainSlot:SetZOrder(35)
    end)

    local data={
        Widget       = container,
        BottomLine   = bottomLine,
        HealthBg     = healthBarBg,
        HealthFill   = healthBarFill,
        Text         = nameText,
        DistanceText = distanceText,
        LineSlot     = lineSlot,
        HealthBgSlot = healthBgSlot,
        HealthFillSlot = healthFillSlot,
        TextSlot     = nameSlot,
        DistanceSlot = distanceSlot,
        Slot         = mainSlot,
        IsBot        = isBot,
        Visible      = true,
        LastDistValue = nil,
        LastDistLabel = nil,
        LastHealthPct = -1,
    }
    return ESPWidgetPool.Tag(ESPWidgetPool.V1,"NameV1",canvas,data)
end

local function g_Botmater_ESPUpdateNameTag(key, character, headScreen, footScreen, isBot, distance, healthPct, pc)
    local showName     = _G.g_Botmater_ESPOptions.Name == true
    local showDistance = _G.g_Botmater_ESPOptions.Distance == true
    local showHealth = _G.g_Botmater_ESPOptions.Health == true

    local data = g_Botmater_ShotESP.Names[key]
    if not showName and not showDistance and not showHealth then
        if data and g_Botmater_ESPValid(data.Widget) then
            if data.Visible ~= false then
                pcall(function() data.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed) end)
                data.Visible = false
            end
        end
        return
    end

    if data and data.IsBot~=isBot then data.CachedName=nil end
    local name = nil
    if not showName then
        name=""
    elseif isBot then
        name = "BOT"
    else
        name = data and data.CachedName or nil
        if not name then
            name = g_Botmater_ESPResolvePlayerName(character)
            if data and name then data.CachedName = name end
        end
        if not name then name = showName and "UNKNOWN" or "" end
    end

    headScreen=headScreen or footScreen
    if not headScreen then
        if data and g_Botmater_ESPValid(data.Widget) then
            if data.Visible ~= false then
                pcall(function() data.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed) end)
                data.Visible = false
            end
        end
        return
    end

    if not data or not g_Botmater_ESPValid(data.Widget) then
        g_Botmater_ESPDestroyWidgetData(data)
        data = g_Botmater_ESPCreateNameTag(isBot)
        g_Botmater_ShotESP.Names[key] = data
        if data then data.CachedName = name end
    end
    if not data then return end

    if data.IsBot ~= isBot then
        local mainColor,textColor=g_Botmater_ESPGetColors(isBot)
        g_Botmater_ESPSetTextColor(data.Text,textColor)
        g_Botmater_ESPSetTextColor(data.DistanceText,textColor)
        local ok=pcall(function()
            data.BottomLine:SetBrushColor(mainColor)
            data.HealthBg:SetBrushColor(isBot and COLOR_HP.BotBG or COLOR_HP.RealBG)
        end)
        if ok then data.IsBot=isBot;data.LastHealthPct=nil end
    end

    local dist=math.floor(ESPShared.SafeNumber(distance,0,0,1e8)+0.5)
    local distanceLabel
    if data.LastDistValue ~= dist then
        distanceLabel = string.format("%d m", dist)
        data.LastDistValue = dist
        data.LastDistLabel = distanceLabel
    else
        distanceLabel = data.LastDistLabel or string.format("%d m", dist)
    end

    local hp=ESPShared.SafeNumber(healthPct,1.0,0.0,1.0)
    if hp < 0 then hp = 0 end
    if hp > 1 then hp = 1 end
    local healthChanged=data.LastHealthPct~=hp
    if healthChanged then
        local hpColor = g_Botmater_ESPGetHealthColor(hp,isBot)
        pcall(function()
            if data.HealthFill and g_Botmater_ESPValid(data.HealthFill) then
                data.HealthFill:SetBrushColor(hpColor)
            end
        end)
    end

    local bottomLineH = 4.32
    local baseFontSize=ESPShared.SafeNumber(_G.g_Botmater_MasterShotESP.NameFontSize,12,1,96)
    local baseBottomLineH = 3.6
    local fontSize = baseFontSize * (bottomLineH / baseBottomLineH)
    local paddingX    = 5.0
    local paddingY    = 2.0
    local nameHeight  = fontSize + paddingY * 2 + bottomLineH
    local gap=ESPShared.SafeNumber(_G.g_Botmater_MasterShotESP.NameGap,2,0,128)

    local nameChars = #name
    local textWidth = math.max(30.0, nameChars * (fontSize * 0.52))
    local boxWidth  = math.max(50.0, textWidth + paddingX * 2)
    local boxHeight = nameHeight

    local LINE_UP_SHIFT = boxHeight * 0.25

    local baseY = headScreen.Y - boxHeight - gap - math.abs((footScreen or headScreen).Y-headScreen.Y)*.06 - 4
    local containerY = baseY - LINE_UP_SHIFT

    local minX,minY,maxX,maxY=ESPShared.CanvasBounds(pc,g_Botmater_ShotESP)
    boxWidth=math.min(boxWidth,math.max(1,maxX-minX-4))
    local x=ESPShared.SafeNumber(headScreen.X-boxWidth*0.5,minX,minX,maxX-boxWidth)
    containerY=ESPShared.SafeNumber(containerY,minY,minY,math.max(minY,maxY-boxHeight))

    -- The meter label remains inside the HUD, including when feet are clipped.
    local anchor=footScreen or headScreen
    local df=ESPShared.SafeNumber(_G.g_Botmater_MasterShotESP.DistanceFontSize,12,1,96)
    local halfW=math.min(math.max(18,#distanceLabel*df*0.30),(maxX-minX)*0.49)
    local halfH=math.min(df*0.7+2,(maxY-minY)*0.49)
    local distAbsX=ESPShared.SafeNumber(anchor.X,headScreen.X,minX+halfW,maxX-halfW)
    local distAbsY=ESPShared.SafeNumber(anchor.Y+math.max(ESPShared.SafeNumber(_G.g_Botmater_MasterShotESP.DistanceBelowFeet,14,0,128),math.abs(anchor.Y-headScreen.Y)*.08+20),
        minY+halfH,minY+halfH,maxY-halfH)
    containerY=math.min(containerY,distAbsY-halfH)
    local distanceY=distAbsY-containerY
    local totalHeight=math.max(boxHeight,distanceY+halfH)

    local needsPosUpdate = true
    if data.LastBoxX and math.abs(x - data.LastBoxX) < 0.001
       and math.abs(containerY - data.LastBoxY) < 0.001
       and data.LastBoxW == boxWidth and data.LastDistanceY==distanceY then
        needsPosUpdate = false
    end

    local shownName     = showName and name or ""
    local shownDistance = showDistance and distanceLabel or ""

    pcall(function()
        if data.LastName ~= shownName then
            data.Text:SetText(shownName)
            data.LastName = shownName
        end
        if data.LastDistance ~= shownDistance then
            data.DistanceText:SetText(shownDistance)
            data.LastDistance = shownDistance
        end
    end)

    local lineWidth=boxWidth*0.68
    local lineOffsetX=(boxWidth-lineWidth)*0.5
    local healthWidth=lineWidth*hp
    if healthWidth<1 then healthWidth=0 end
    local geometryChanged=data.GeometryWidth~=boxWidth or data.GeometryHeight~=boxHeight
    if geometryChanged or healthChanged then
        local ok=pcall(function()
            if geometryChanged then
                data.HealthBgSlot:SetPosition(g_Botmater_ESPV2(lineOffsetX,boxHeight-bottomLineH))
                data.HealthBgSlot:SetSize(g_Botmater_ESPV2(lineWidth,bottomLineH))
                data.HealthFillSlot:SetPosition(g_Botmater_ESPV2(lineOffsetX,boxHeight-bottomLineH))
                data.TextSlot:SetPosition(g_Botmater_ESPV2(boxWidth*0.5,(boxHeight-bottomLineH)*0.5))
            end
            data.HealthFillSlot:SetSize(g_Botmater_ESPV2(healthWidth,bottomLineH))
        end)
        if ok then data.GeometryWidth=boxWidth;data.GeometryHeight=boxHeight;data.LastHealthPct=hp end
    end
    if needsPosUpdate then
        local ok=pcall(function() data.Slot:SetPosition(g_Botmater_ESPV2(x,containerY)) end)
        if ok then data.LastBoxX=x;data.LastBoxY=containerY;data.LastBoxW=boxWidth end
    end
    if data.LayoutW~=boxWidth or data.LayoutH~=totalHeight then
        local ok=pcall(function() data.Slot:SetSize(g_Botmater_ESPV2(boxWidth,totalHeight)) end)
        if ok then data.LayoutW=boxWidth;data.LayoutH=totalHeight end
    end
    local distX=distAbsX-x
    if data.LastDistanceX~=distX or data.LastDistanceY~=distanceY then
        local ok=pcall(function() data.DistanceSlot:SetPosition(g_Botmater_ESPV2(distX,distanceY)) end)
        if ok then data.LastDistanceX=distX;data.LastDistanceY=distanceY end
    end


    if data.LastHealthVis~=showHealth then
        local ok=pcall(function()
            local visibility=showHealth and UEnums.ESlateVisibility.SelfHitTestInvisible or UEnums.ESlateVisibility.Collapsed
            data.HealthBg:SetWidgetVisibility(visibility)
            data.HealthFill:SetWidgetVisibility(visibility)
        end)
        if ok then data.LastHealthVis=showHealth end
    end
    if data.LastNameVis ~= showName then
        local ok=pcall(function() data.Text:SetWidgetVisibility(showName and UEnums.ESlateVisibility.SelfHitTestInvisible or UEnums.ESlateVisibility.Collapsed) end)
        if ok then data.LastNameVis=showName end
    end
    if data.LastDistVis ~= showDistance then
        local ok=pcall(function() data.DistanceText:SetWidgetVisibility(showDistance and UEnums.ESlateVisibility.SelfHitTestInvisible or UEnums.ESlateVisibility.Collapsed) end)
        if ok then data.LastDistVis=showDistance end
    end

    if data.Visible ~= true then
        local ok=pcall(function() data.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible) end)
        if ok then data.Visible=true end
    end

    data.FinalX = x
    data.FinalY = containerY
    data.FinalW = boxWidth
    data.FinalH = boxHeight
    data.LineEndX = x + boxWidth * 0.5
    data.LineEndY = containerY + (boxHeight - bottomLineH)
end

local function g_Botmater_ESPScanEnemies()
    local pc = g_Botmater_ESPGetController()
    local me = g_Botmater_ESPGetLocalCharacter()
    if not pc or not me then
        g_Botmater_ShotESP.Enemies = {}
        g_Botmater_ShotESP.RealCount = 0
        g_Botmater_ShotESP.BotCount = 0
        return nil
    end
    local myLoc = ESPShared.GetFrameRecord(me).Location
    if not myLoc then
        g_Botmater_ShotESP.Enemies = {}
        g_Botmater_ShotESP.RealCount = 0
        g_Botmater_ShotESP.BotCount = 0
        return pc
    end
    local myTeam = g_Botmater_ESPGetTeamID(me)

    local list = {}
    local realCount = 0
    local botCount = 0
    local pawns=ESPShared.GetFramePawns()
    if not pawns then return pc end
    if pawns then
        for _, character in pairs(pawns) do
            if character~=me and ESPShared.GetFrameRecord(character).Alive and ESPShared.Events.Counted(character) then
                local team = g_Botmater_ESPGetTeamID(character)
                if myTeam == nil or team == nil or tostring(team) ~= tostring(myTeam) then
                    local loc = ESPShared.GetFrameRecord(character).Location
                    local dist = ESPShared.DistanceMetersFrom(ESPShared.GetFrameRecord(character),myLoc)
                    if dist <= (tonumber(_G.g_Botmater_MasterShotESP.MaxRangeMeters) or 300.0) then
                        local isBot = g_Botmater_ESPIsBot(character)
                        local k = g_Botmater_ESPGetPlayerKey(character)
                        if k then
                            list[#list+1] = {Character=character, Key=k, IsBot=isBot, Distance=dist}
                            if isBot then botCount = botCount + 1 else realCount = realCount + 1 end
                        end
                    end
                end
            end
        end
    end
    local maxRendered = math.floor(ESPShared.SafeNumber(_G.g_Botmater_MasterShotESP.MaxRendered,10,1,64))
    if #list > maxRendered then
        table.sort(list,function(a,b)
            if a.Distance==b.Distance then return a.Key<b.Key end
            return a.Distance<b.Distance
        end)
    end
    g_Botmater_ShotESP.Enemies = list
    g_Botmater_ShotESP.RealCount = realCount
    g_Botmater_ShotESP.BotCount = botCount
    return pc
end

local function g_Botmater_ESPPrune(active,alive)
    alive=alive or active
    for key in pairs(g_Botmater_ShotESP.Skeletons) do
        if not active[key] then g_Botmater_SkeletonClear(key) end
    end
    for _,registry in ipairs({g_Botmater_ShotESP.Lines,g_Botmater_ShotESP.Names,g_Botmater_ShotESP.Boxes}) do
        for key,data in pairs(registry) do
            if not active[key] and g_Botmater_ESPDestroyWidgetData(data) then registry[key]=nil end
        end
    end
    for key in pairs(g_Botmater_ShotESP._BotCache or {}) do if not alive[key] then g_Botmater_ShotESP._BotCache[key]=nil end end
    for key in pairs(g_Botmater_ShotESP.LastProjected) do if not alive[key] then g_Botmater_ShotESP.LastProjected[key]=nil end end
end

ESPShared.Events.Clearers[#ESPShared.Events.Clearers+1]=function(actor)
    ESPShared.Events.ClearIn(g_Botmater_ShotESP,g_Botmater_ESPPrune,actor)
end

local g_Botmater_EnemyCounter = {
    Container = nil,
    Slot = nil,
    PlayerBG = nil,
    BotBG = nil,
    PlayerText = nil,
    BotText = nil,
    Width = 320.32,
    Height = 40.32, -- 33.6 * 1.20; width and top position stay fixed.
    OffsetY = 22.5, -- Preserve the supplied Master.lua counter position.
    FontSize = 13,
    FontScale = 1.2, -- Exact 20% glyph growth; native font Size is an integer.
    _LastPlayers = -1,
    _LastBots = -1,
    _PosVec = nil,
    _LastPosX = nil,
    _LastPosY = nil,
    CanvasCenterX = 0.0,
    CanvasCenterY = 0.0,
}

local function g_Botmater_CounterTextColor(widget,color)
    g_masterahsanyt_ESPSetTextColor(widget,color)
end

-- Compact retained counter; no pixel-tile artwork table.
local function g_Botmater_CounterCreate()
    if V1Cleanup.Count>=V1Cleanup.AdmissionLimit then return false end
    local state=g_Botmater_EnemyCounter
    if g_Botmater_ESPValid(state.Container) then return true end
    local canvas=g_Botmater_ESPGetCanvas()
    if not g_Botmater_ESPValid(canvas) then return false end
    if state.BuildCanvas and state.BuildCanvas~=canvas then
        if state.BuildRoot then V1Cleanup.Retire(state.BuildRoot) end
        state.BuildCoroutine=nil;state.BuildRoot=nil
    end
    if not state.BuildCoroutine then
        state.BuildCanvas=canvas;state.LastBuildError=nil
        state.BuildCoroutine=coroutine.create(function()
            local root=CGame:NewObjectFromPath("/Script/UMG.CanvasPanel",canvas)
            assert(g_Botmater_ESPValid(root),"COUNTER_ROOT_UNAVAILABLE")
            state.BuildRoot=root;root:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
            local made,total=1,1
            local function make(kind)
                if made>=32 then made=0;coroutine.yield() end
                made=made+1;total=total+1
                local w=CGame:NewObjectFromPath("/Script/UMG."..kind,root)
                assert(g_Botmater_ESPValid(w),"COUNTER_PIECE_UNAVAILABLE");return w
            end
            local function put(w,x,y,width,height,z)
                local s=root:AddChildToCanvas(w);assert(s,"COUNTER_SLOT_UNAVAILABLE")
                s:SetAutoSize(false);s:SetAlignment(g_Botmater_ESPV2(0,0))
                s:SetPosition(g_Botmater_ESPV2(x,y));s:SetSize(g_Botmater_ESPV2(width,height));s:SetZOrder(z)
                w:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible);return s
            end
            local function color(r,g,b) return g_masterahsanyt_ESPColor(r,g,b,1) end
            local gold,dark,red,teal=color(.72,.43,.13),color(.035,.020,.012),color(.16,.002,.009),color(.002,.052,.058)
            local bright,cream=color(1,.78,.32),color(.94,.92,.83)
            local function rect(x,y,w,h,c,z)
                local b=make("Border");b:SetBrushColor(c);local s=put(b,x,y,w,h,z or 1);return b,s
            end
            local function bevel(x,y,w,h,c,z)
                local cut=math.min(7,w*.2,h*.2)
                rect(x+cut,y,w-2*cut,h,c,z)
                rect(x+cut*.43,y+cut*.43,w-cut*.86,h-cut*.86,c,z)
                rect(x,y+cut,w,h-2*cut,c,z)
            end
            for _,p in ipairs({{0,210,red},{230,210,teal}}) do
                bevel(p[1],4,p[2],38,gold,1)
                bevel(p[1]+1.5,5.5,p[2]-3,35,dark,2)
                bevel(p[1]+3,7,p[2]-6,32,p[3],3)
            end
            local function line(x1,y1,x2,y2,t,c,z)
                local dx,dy=x2-x1,y2-y1
                local b,s=rect(x1,y1-t*.5,math.sqrt(dx*dx+dy*dy),t,c,z)
                b:SetRenderTransformPivot(g_Botmater_ESPV2(0,.5))
                b:SetRenderAngle(((math.atan2 and math.atan2(dy,dx)) or math.atan(dy,dx))*180/math.pi)
            end
            for _,p in ipairs({{28,gold},{24,dark},{21,teal}}) do
                local b=rect(220-p[1]*.5,23-p[1]*.5,p[1],p[1],p[2],5)
                b:SetRenderTransformPivot(g_Botmater_ESPV2(.5,.5));b:SetRenderAngle(45)
            end
            for i=0,9 do
                local a,b=-math.pi*.5+i*math.pi/5,-math.pi*.5+(i+1)*math.pi/5
                local ra,rb=i%2==0 and 9 or 4.1,(i+1)%2==0 and 9 or 4.1
                line(220+ra*math.cos(a),23+ra*math.sin(a),220+rb*math.cos(b),23+rb*math.sin(b),1.25,bright,6)
            end
            -- Small fixed silhouettes replace thousands of sampled artwork tiles.
            bevel(13,13,19,12,bright,4);rect(18,23,11,10,bright,4);rect(23,20,6,4,red,5)
            line(13,14,21,8,2,bright,4);line(13,17,9,22,2,bright,4)
            bevel(406,18,21,14,bright,4);rect(414.5,13,3,6,bright,4)
            rect(414,10,4,3,bright,4);rect(410,22,4,4,teal,5);rect(419,22,4,4,teal,5)
            for _,p in ipairs({{7,10,1},{9,7,1},{6,32,-1},{8,36,-1},{433,10,-1},{431,7,-1},{434,32,1},{432,36,1}}) do
                line(p[1],p[2],p[1]+p[3]*4,p[2]+3,1.5,gold,4)
            end
            local function text(value,x,width,c,size)
                local w=make("TextBlock");w:SetText(value)
                g_masterahsanyt_ESPSetFont(w,size,0);g_masterahsanyt_ESPSetTextColor(w,c)
                if w.SetJustification then w:SetJustification(1) end
                if w.SetAutoWrapText then w:SetAutoWrapText(false) end
                local slot=put(w,x,7,width,32,7)
                -- Let Slate measure the actual font line box, then center it.
                slot:SetAutoSize(true);slot:SetAlignment(g_Botmater_ESPV2(.5,.5))
                slot:SetPosition(g_Botmater_ESPV2(x+width*.5,23))
                w:SetRenderTransformPivot(g_Botmater_ESPV2(.5,.5))
                -- Keep glyph height unchanged while the badge grows 20% taller.
                w:SetRenderScale(g_Botmater_ESPV2(1,33.6/state.Height))
                return w
            end
            text("PLAYER:",44,104,cream,22)
            local players=text("0",148,52,bright,22)
            text("BOT:",270,78,cream,22)
            local bots=text("0",348,52,color(.28,1,1),22)
            root:SetRenderTransformPivot(g_Botmater_ESPV2(0,0))
            root:SetRenderScale(g_Botmater_ESPV2(state.Width/440,state.Height/46))
            local slot=canvas:AddChildToCanvas(root);assert(slot,"COUNTER_CANVAS_SLOT_UNAVAILABLE")
            slot:SetAutoSize(false);slot:SetAlignment(g_Botmater_ESPV2(0,0))
            slot:SetSize(g_Botmater_ESPV2(440,46));slot:SetZOrder(50)
            root:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
            state.Container,state.Slot=root,slot;state.PlayerText,state.BotText=players,bots
            state._LastPlayers,state._LastBots=0,0;state.Visible=true
            state.WidgetCount=total;state.DesignWidth,state.DesignHeight=440,46
            state.LastBuildError=nil
        end)
    end
    local ok,err=coroutine.resume(state.BuildCoroutine)
    if not ok then
        state.LastBuildError=tostring(err)
        if state.BuildRoot then V1Cleanup.Retire(state.BuildRoot) end
        state.BuildCoroutine=nil;state.BuildRoot=nil;state.BuildCanvas=nil;return false
    end
    if coroutine.status(state.BuildCoroutine)=="dead" then
        state.BuildCoroutine=nil;state.BuildRoot=nil;state.BuildCanvas=nil;return true
    end
    return false
end

local function g_Botmater_CounterSetCounts(realCount,botCount)
    local state=g_Botmater_EnemyCounter
    local function bounded(value)
        value=tonumber(value)
        if not value or value~=value or value==math.huge or value==-math.huge then return 0 end
        return math.max(0,math.min(999,math.floor(value)))
    end
    local function update(w,value,key)
        value=bounded(value)
        if state[key]==value or not g_Botmater_ESPValid(w) then return end
        local ok,accepted=pcall(function() return w:SetText(string.format("%d",value))~=false end)
        if ok and accepted then state[key]=value end
    end
    update(state.PlayerText,realCount,"_LastPlayers");update(state.BotText,botCount,"_LastBots")
end


local function g_Botmater_CounterUpdatePosition(pc)
    local state=g_Botmater_EnemyCounter
    if not state.Slot or not g_Botmater_ESPValid(state.Slot) or not g_Botmater_ESPValid(pc) then return end
    local w,h=g_Botmater_ESPGetCanvasLocalSize()
    if not w or not h then
        local vw,vh=g_Botmater_ESPViewport(pc)
        if not vw or not vh then return end
        w=vw*(g_Botmater_ShotESP.CanvasScaleX or 1)-(g_Botmater_ShotESP.CanvasOffsetX or 0)
        h=vh*(g_Botmater_ShotESP.CanvasScaleY or 1)-(g_Botmater_ShotESP.CanvasOffsetY or 0)
    end
    if not ESPShared.Finite(w) or not ESPShared.Finite(h) or w<=0 or h<=0 then return end
    -- Preserve the previous Master.lua counter's exact outer dimensions.
    -- Counts, health, viewport changes and actor distance never resize it.
    local width,height=state.Width,state.Height
    local x=w*.5-width*.5
    local y=state.OffsetY
    state.RenderWidth,state.RenderHeight=width,height
    state.CanvasCenterX,state.CanvasCenterY=w*.5,y+height*.5
    if state._LastPosX and math.abs(state._LastPosX-x)<.1 and math.abs(state._LastPosY-y)<.1 then return end
    local ok=pcall(function() state.Slot:SetPosition(g_Botmater_ESPV2(x,y)) end)
    if ok then state._LastPosX,state._LastPosY=x,y end
end


local function g_Botmater_GetLineOrigin(pc)
    if _G.g_Botmater_ESPOptions.EnemyCounter then
        g_Botmater_CounterUpdatePosition(pc)
        return g_Botmater_ESPV2(g_Botmater_EnemyCounter.CanvasCenterX,g_Botmater_EnemyCounter.CanvasCenterY+(g_Botmater_EnemyCounter.RenderHeight or g_Botmater_EnemyCounter.Height)*0.5)
    end
    local width=g_Botmater_ESPGetCanvasLocalSize()
    if not width then
        local vw=g_Botmater_ESPViewport(pc)
        width=(vw or 2400)*g_Botmater_ShotESP.CanvasScaleX+g_Botmater_ShotESP.CanvasOffsetX
    end
    local top=g_Botmater_EnemyCounter.OffsetY
    return g_Botmater_ESPV2(width*0.5,top+g_Botmater_EnemyCounter.Height)
end

local function g_Botmater_CounterStart(pc)
    if not g_Botmater_CounterCreate() then return end
    local state=g_Botmater_EnemyCounter
    if not state.Visible then
        local ok=pcall(function()state.Container:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)end)
        if ok then state.Visible=true end
    end
    g_Botmater_CounterUpdatePosition(pc)
end

local function g_Botmater_CounterStop()
    local building=g_Botmater_EnemyCounter.BuildRoot
    g_Botmater_EnemyCounter.BuildCoroutine=nil
    g_Botmater_EnemyCounter.BuildRoot=nil;g_Botmater_EnemyCounter.BuildCanvas=nil
    if building and building~=g_Botmater_EnemyCounter.Container then V1Cleanup.Retire(building) end
    local container = g_Botmater_EnemyCounter.Container
    g_Botmater_EnemyCounter.Container = nil
    g_Botmater_EnemyCounter.Visible = false
    g_Botmater_EnemyCounter.Slot = nil
    g_Botmater_EnemyCounter.PlayerBG = nil
    g_Botmater_EnemyCounter.BotBG = nil
    g_Botmater_EnemyCounter.PlayerText = nil
    g_Botmater_EnemyCounter.BotText = nil
    g_Botmater_EnemyCounter.Numerals = nil
    g_Botmater_EnemyCounter.PaintCount = nil
    g_Botmater_EnemyCounter._LastPlayers = -1
    g_Botmater_EnemyCounter._LastBots = -1
    g_Botmater_EnemyCounter._PosVec = nil
    g_Botmater_EnemyCounter.RenderWidth = nil
    g_Botmater_EnemyCounter.RenderHeight = nil
    g_Botmater_EnemyCounter._FitScale = nil
    g_Botmater_EnemyCounter._LastPosX = nil
    g_Botmater_EnemyCounter._LastPosY = nil
    g_Botmater_EnemyCounter.CanvasCenterX = 0.0
    g_Botmater_EnemyCounter.CanvasCenterY = 0.0
    if g_Botmater_ESPValid(container) then
        V1Cleanup.Retire(container)
    end
end

-- Each actor update is isolated. Death cleanup runs before projection/drawing.
-- All new pieces are children of the existing pooled actor tag.
local V1Visual = {}
function V1Visual.Line(data,kind,index,color)
    data.Groups=data.Groups or {}
    local group=data.Groups[kind]
    if not group then group={};data.Groups[kind]=group end
    if group[index] and not group[index].Broken then
        local piece=group[index]
        if data.BoxColorKey and piece.BoxColorKey~=data.BoxColorKey then
            local ok=pcall(function()piece.Widget:SetBrushColor(color)end)
            if not ok then piece.Broken=true;return nil end
            piece.BoxColorKey=data.BoxColorKey
        end
        return piece
    end
    if group[index] and not group[index].Removed then
        pcall(function()group[index].Widget:RemoveFromParent()end)
        group[index].Removed=true
    end
    if V1Cleanup.Count>=V1Cleanup.AdmissionLimit then return nil end
    if (g_Botmater_ShotESP.VisualBuildRemaining or 0)<=0 then return nil end
    g_Botmater_ShotESP.VisualBuildRemaining=g_Botmater_ShotESP.VisualBuildRemaining-1
    local piece,widget
    pcall(function()
        widget=CGame:NewObjectFromPath("/Script/UMG.Border",data.Widget)
        widget:SetBrushColor(color)
        widget:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
        widget:SetRenderTransformPivot(g_Botmater_ESPV2(0,.5))
        local slot=data.Widget:AddChildToCanvas(widget)
        slot:SetAutoSize(false);slot:SetZOrder(0)
        piece={Widget=widget,Slot=slot,Visible=true}
    end)
    if not piece and widget then pcall(function()widget:RemoveFromParent()end) end
    if piece then piece.BoxColorKey=data.BoxColorKey;group[index]=piece end
    return piece
end
function V1Visual.Hide(data,kind)
    local group=data and data.Groups and data.Groups[kind]
    if group then for _,piece in ipairs(group) do g_masterahsanyt_ESPHide(piece) end end
end
function V1Visual.Rect(data,kind,index,x,y,w,h,color)
    local piece=V1Visual.Line(data,kind,index,color)
    if not piece then return end
    if w<=0 or h<=0 then g_masterahsanyt_ESPHide(piece);return end
    if piece.RX~=x or piece.RY~=y or piece.RW~=w or piece.RH~=h or not piece.Visible then
        local ok=pcall(function()
            piece.Slot:SetPosition(g_Botmater_ESPV2(x,y));piece.Slot:SetSize(g_Botmater_ESPV2(w,h))
            piece.Widget:SetRenderAngle(0)
            if not piece.Visible then piece.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible) end
        end)
        if ok then piece.RX,piece.RY,piece.RW,piece.RH=x,y,w,h;piece.Visible=true else piece.Broken=true end
    end
end
function V1Visual.Diamond(data,head,feet)
    V1Visual.Hide(data,"Alert")
    if not head or not feet or data.Visible==false then
        V1Visual.Hide(data,"Diamond");V1Visual.Hide(data,"BoxAccent");return
    end
    local h=math.abs(feet.Y-head.Y)
    if h<8 or not ESPShared.Finite(h) then
        V1Visual.Hide(data,"Diamond");V1Visual.Hide(data,"BoxAccent");return
    end
    local cx=(head.X+feet.X)*.5-data.FinalX
    local top=math.min(head.Y,feet.Y)-h*.04-data.FinalY
    local bottom=math.max(head.Y,feet.Y)+h*.01-data.FinalY
    local cy=(top+bottom)*.5
    local half=h*.34
    local vertices={{cx+h*.075,top},{cx+half,cy},{cx,bottom},{cx-half,cy},{cx-h*.075,top}}
    local frameColor=data.BoxColor or g_Botmater_ESPGetColors(false)
    local thickness=math.max(.70,math.min(2.4,h*.009))*1.5 -- Exactly 1.5x the previous outline.
    local index=0
    local function segment(a,b,lo,hi,dot)
        index=index+1
        local piece=V1Visual.Line(data,"Diamond",index,frameColor)
        if piece then
            g_Botmater_ESPDrawLine(piece,a[1]+(b[1]-a[1])*lo,a[2]+(b[2]-a[2])*lo,
                a[1]+(b[1]-a[1])*hi,a[2]+(b[2]-a[2])*hi,dot and thickness*1.15 or thickness)
        end
    end
    local patterns={
        {{0,.43},{.48,.62,5},{.72,.94}},
        {{.13,.45},{.50,.95,8}},
        {{.05,.34,6},{.43,.73}},
        {{.06,.35},{.41,.66,6},{.72,1}},
    }
    for edge=1,4 do
        local a,b=vertices[edge],vertices[edge+1]
        for _,part in ipairs(patterns[edge]) do
            if part[3] then
                local step=(part[2]-part[1])/part[3]
                for j=0,part[3]-1 do segment(a,b,part[1]+j*step,part[1]+(j+.38)*step,true) end
            else segment(a,b,part[1],part[2],false) end
        end
    end
    local marker={{cx-h*.024,bottom+h*.012},{cx+h*.024,bottom+h*.012},{cx,bottom+h*.034}}
    for i=1,3 do segment(marker[i],marker[i%3+1],0,1,false) end
    local frame=data.Groups and data.Groups.Diamond
    if frame then for i=index+1,#frame do g_masterahsanyt_ESPHide(frame[i]) end end
    -- Side marks use the same bot/player color and stay purely decorative.
    -- The separate, original health bar above the head stays unchanged.
    local barW,barH,gap=h*.09,math.max(.7,h*.026),h*.018
    local barX=cx+half-barW-h*.023
    local barY=cy-(4*barH+3*gap)*.5
    local n=0
    local function rectangle(x,y,w,hh,color)
        n=n+1;V1Visual.Rect(data,"BoxAccent",n,x,y,w,hh,color)
    end
    for i=1,3 do
        local y=barY+(i-1)*(barH+gap)
        rectangle(barX,y,barW,barH,frameColor)
    end
    rectangle(barX+barW*.36,barY+3*(barH+gap),barW*.52,math.max(.65,barH*.32),frameColor)
end


-- Independent box roots are built once. Movement changes only the parent slot;
-- height changes scale the retained reference geometry instead of 38 children.
function V1Visual.Box(key,head,feet,enabled,isBot)
    local state=g_Botmater_ShotESP
    local data=state.Boxes[key]
    if not enabled or not head or not feet then
        if data and data.Visible then
            local ok=pcall(function()data.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)end)
            if ok then data.Visible=false end
        end
        return
    end
    local h=math.abs(feet.Y-head.Y)
    if not ESPShared.Finite(h) or h<8 then return V1Visual.Box(key,nil,nil,false) end
    local x,y=(head.X+feet.X)*.5,math.min(head.Y,feet.Y)
    if not ESPShared.Finite(x) or not ESPShared.Finite(y) then return V1Visual.Box(key,nil,nil,false) end
    if data and (data.Broken or not g_Botmater_ESPValid(data.Widget)) then
        if not g_Botmater_ESPDestroyWidgetData(data) then return end
        state.Boxes[key]=nil;data=nil
    end
    if not data then
        if V1Cleanup.Count>=V1Cleanup.AdmissionLimit or (state.VisualBuildRemaining or 0)<1 then return end
        local canvas=g_Botmater_ESPGetCanvas()
        if not g_Botmater_ESPValid(canvas) then return end
        state.VisualBuildRemaining=state.VisualBuildRemaining-1
        data=ESPWidgetPool.Take(ESPWidgetPool.V1,"Decor",canvas)
        if not data then
            local root
            local ok,err=pcall(function()
                root=CGame:NewObjectFromPath("/Script/UMG.CanvasPanel",canvas)
                assert(g_Botmater_ESPValid(root),"BOX_ROOT_UNAVAILABLE")
                root:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
                root:SetRenderTransformPivot(g_Botmater_ESPV2(0,0))
                local slot=canvas:AddChildToCanvas(root);assert(slot,"BOX_SLOT_UNAVAILABLE")
                slot:SetAutoSize(false);slot:SetAlignment(g_Botmater_ESPV2(0,0));slot:SetZOrder(30)
                slot:SetSize(g_Botmater_ESPV2(1,1))
                data=ESPWidgetPool.Tag(ESPWidgetPool.V1,"Decor",canvas,{Widget=root,Slot=slot,Groups={}})
            end)
            if not ok then
                if root then V1Cleanup.Retire(root) end
                local f=_G.LunarFeatures;if f and f.Error then f.Error("Box.Create",err) end
                return
            end
        end
        data.FinalX,data.FinalY=0,0;data.Visible=false
        pcall(function()data.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)end)
        state.Boxes[key]=data
    end
    local colorKey=isBot==true and "B" or "P"
    if data.BoxColorKey~=colorKey then
        data.BoxColorKey=colorKey
        data.BoxColor=g_Botmater_ESPGetColors(isBot==true)
        data.Built=false
    end
    if not data.Built then
        data.Visible=true -- Build children while their parent remains collapsed.
        V1Visual.Diamond(data,g_Botmater_ESPV2(0,0),g_Botmater_ESPV2(0,233))
        data.Visible=false
        local complete=true
        for _,spec in ipairs({{"Diamond",34},{"BoxAccent",4}}) do
            local group=data.Groups and data.Groups[spec[1]]
            for i=1,spec[2] do
                if not group or not group[i] or group[i].Broken then complete=false;break end
            end
        end
        data.Built=complete
        if not complete then return end
    end
    local function apply(reuse)
        if data.X~=x or data.Y~=y then
            if reuse then
                data.PosVec=data.PosVec or g_Botmater_ESPV2(x,y)
                data.PosVec.X,data.PosVec.Y=x,y;data.Slot:SetPosition(data.PosVec)
            else data.Slot:SetPosition(g_Botmater_ESPV2(x,y)) end
        end
        if data.Height~=h then
            if reuse then
                data.ScaleVec=data.ScaleVec or g_Botmater_ESPV2(h/233,h/233)
                data.ScaleVec.X,data.ScaleVec.Y=h/233,h/233;data.Widget:SetRenderScale(data.ScaleVec)
            else data.Widget:SetRenderScale(g_Botmater_ESPV2(h/233,h/233)) end
        end
        if not data.Visible then data.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible) end
    end
    local ok=pcall(apply,not data.VectorReuseDisabled)
    if not ok and not data.VectorReuseDisabled then
        data.VectorReuseDisabled=true;data.PosVec=nil;data.ScaleVec=nil
        ok=pcall(apply,false)
    end
    if ok then data.X,data.Y,data.Height=x,y,h;data.Visible=true else data.Broken=true end
end


function V1Visual.Frame(pc)
    local x1,y1,x2,y2=ESPShared.CanvasBounds(pc,g_Botmater_ShotESP)
    local yaw
    pcall(function() yaw=pc.PlayerCameraManager:GetCameraRotation().Yaw end)
    if not ESPShared.Finite(yaw) then pcall(function()yaw=pc:GetControlRotation().Yaw end) end
    if not ESPShared.Finite(yaw) then return nil end
    local me=ESPShared.GetFrameRecord(g_Botmater_ESPGetLocalCharacter()).Location
    if not me then return nil end
    yaw=yaw*math.pi/180
    return {X1=x1,Y1=y1,X2=x2,Y2=y2,Me=me,Cos=math.cos(yaw),Sin=math.sin(yaw),Used={}}
end
function V1Visual.Place(frame,location)
    if not frame or not location then return nil end
    local dx,dy=location.X-frame.Me.X,location.Y-frame.Me.Y
    local side=-frame.Sin*dx+frame.Cos*dy
    local forward=frame.Cos*dx+frame.Sin*dy
    if not ESPShared.Finite(side) or not ESPShared.Finite(forward) then return nil end
    if math.abs(side)+math.abs(forward)<.001 then forward=-1 end
    local rx,ry=math.max(1,(frame.X2-frame.X1)*.5-48),math.max(1,(frame.Y2-frame.Y1)*.5-36)
    local t=math.min(rx/math.max(.001,math.abs(side)),ry/math.max(.001,math.abs(forward)))
    local x,y=(frame.X1+frame.X2)*.5+side*t,(frame.Y1+frame.Y2)*.5-forward*t
    local horizontal=math.abs(forward*t)>=ry-.1
    for attempt=0,24 do
        local offset=math.ceil(attempt/2)*(attempt%2==1 and 1 or -1)
        local px=horizontal and math.max(frame.X1+84,math.min(frame.X2-84,x+offset*76)) or x
        local py=not horizontal and math.max(frame.Y1+72,math.min(frame.Y2-72,y+offset*34)) or y
        local free=true
        for _,used in ipairs(frame.Used) do
            if math.abs(px-used[1])<72 and math.abs(py-used[2])<30 then free=false;break end
        end
        if free then frame.Used[#frame.Used+1]={px,py};return px,py,side,-forward end
    end
end
function V1Visual.Alert(item,frame)
    local record=ESPShared.GetFrameRecord(item.Character)
    local x,y,dx,dy=V1Visual.Place(frame,record.Location)
    if not x then return false end
    local state=g_Botmater_ShotESP
    local data=state.Names[item.Key]
    if not data or not g_Botmater_ESPValid(data.Widget) then
        data=g_Botmater_ESPCreateNameTag(item.IsBot);state.Names[item.Key]=data
    end
    if not data then return false end
    if data.IsBot~=item.IsBot then
        local _,textColor=g_Botmater_ESPGetColors(item.IsBot)
        g_Botmater_ESPSetTextColor(data.DistanceText,textColor)
        data.IsBot=item.IsBot;data.CachedName=nil;data.LastHealthPct=nil
    end
    V1Visual.Hide(data,"Diamond")
    local label=string.format("%dm",math.max(0,math.floor((item.Distance or 0)+.5)))
    if data.LastDistance~=label then data.DistanceText:SetText(label);data.LastDistance=label end
    data.Text:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
    data.HealthBg:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
    data.HealthFill:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
    data.BottomLine:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
    data.DistanceText:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
    data.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
    data.Slot:SetPosition(g_Botmater_ESPV2(x-36,y-12));data.Slot:SetSize(g_Botmater_ESPV2(72,30))
    data.DistanceSlot:SetPosition(g_Botmater_ESPV2(36,17))
    data.LastNameVis=false;data.LastHealthVis=false;data.LastDistVis=true;data.Visible=true
    data.LastBoxX=nil;data.LastDistanceX=nil;data.LastDistanceY=nil
    local length=math.max(.001,math.sqrt(dx*dx+dy*dy));dx,dy=dx/length,dy/length
    local color=g_masterahsanyt_ESPColor(.3,1,.84,1)
    for i,sign in ipairs({-1,1}) do
        local piece=V1Visual.Line(data,"Alert",i,color)
        if piece then g_Botmater_ESPDrawLine(piece,36,1,36-dx*8-dy*sign*5,1-dy*8+dx*sign*5,1.6) end
    end
    return true
end

local function g_Botmater_ESPRenderActor(item,pc,opt,origin,now)
    local state=g_Botmater_ShotESP
    local c,key,isBot=item.Character,item.Key,item.IsBot
    local head,feet,onScreen,reason=ESPShared.Events.Project(pc,c,state)
    if not onScreen then
        V1Visual.Box(key,nil,nil,false)
        g_Botmater_SkeletonHide(key)
        if opt.Distance and reason=="offscreen" then
            if state.AlertFrame==nil then state.AlertFrame=V1Visual.Frame(pc) or false end
            if V1Visual.Alert(item,state.AlertFrame or nil) then state.Active[key]=true end
            g_Botmater_ESPHide(state.Lines[key])
            state.LastProjected[key]=nil
            return
        end
        local last=state.LastProjected[key]
        if reason=="unavailable" and last and now>=last and now-last<=0.08 then
            state.Active[key]=true
        else
            state.LastProjected[key]=nil
        end
        return
    end
    local anchor=head or feet
    if not anchor then return end
    state.Active[key]=true;state.LastProjected[key]=now
    local color=g_Botmater_ESPGetColors(isBot)
    local hp=opt.Health and g_Botmater_ESPGetHealthPct(c) or 1
    g_Botmater_ESPUpdateSkeleton(key,c,pc,opt.Skeleton==true,isBot)
    g_Botmater_ESPUpdateNameTag(key,c,anchor,feet,isBot,item.Distance,hp,pc)
    V1Visual.Box(key,head,feet,opt.Box==true,isBot)
    local line=state.Lines[key]
    if opt.Line and (not line or line.Broken or not g_Botmater_ESPValid(line.Widget)
        or not g_Botmater_ESPValid(line.Slot)) then
        if not g_Botmater_ESPDestroyWidgetData(line) then return end
        line=g_Botmater_ESPCreateLine(color);state.Lines[key]=line
    end
    if opt.Line and line then
        local colorKey=isBot and "B" or "P"
        if line.ColorKey~=colorKey then
            local ok=pcall(function() line.Widget:SetBrushColor(color) end)
            if ok then line.ColorKey=colorKey end
        end
        local tag=state.Names[key]
        local x,y=tag and tag.LineEndX or anchor.X,tag and tag.LineEndY or anchor.Y
        g_Botmater_ESPDrawLine(line,origin.X,origin.Y,x,y,
            ESPShared.SafeNumber(_G.g_Botmater_MasterShotESP.TracerThickness,1,0.1,12))
    elseif line then g_Botmater_ESPHide(line) end
end

local function g_Botmater_ESPDrawCandidates(pc,opt,now)
    local state=g_Botmater_ShotESP
    state.AlertFrame=nil;state.VisualBuildRemaining=24
    local origin=g_Botmater_GetLineOrigin(pc)
    local limit=math.floor(ESPShared.SafeNumber(_G.g_Botmater_MasterShotESP.MaxRendered,10,1,64))
    for i,item in ipairs(state.Enemies) do
        if i>limit then break end
        local ok,err=pcall(g_Botmater_ESPRenderActor,item,pc,opt,origin,now)
        if not ok then
            state.Active[item.Key]=nil;state.LastProjected[item.Key]=nil
            local f=_G.LunarFeatures
            if f and f.Error then f.Error("V1.Actor",err) end
        end
    end
end

local function g_Botmater_ESPUpdate()
    local state=g_Botmater_ShotESP
    local opt=_G.g_Botmater_ESPOptions
    local details=opt and (opt.Name or opt.Line or opt.Box or opt.Health or opt.Distance or opt.Skeleton)
    local counter=opt and opt.EnemyCounter
    local now=g_Botmater_ESPNow()
    V1Cleanup.Pump(now)
    if not _G.g_Botmater_MasterShotESP.Enabled or (not details and not counter) then
        g_Botmater_ESPResetWidgets();g_Botmater_CounterStop();return
    end
    local world=g_Botmater_ESPWorld()
    ESPShared.Events.WorldChanged(world)
    if world~=state.LastWorld then
        g_Botmater_ESPResetWidgets();g_Botmater_CounterStop();state.LastWorld=world
    end
    local oldCanvas=state.Canvas
    local canvas=g_Botmater_ESPGetCanvas()
    if canvas~=oldCanvas then g_Botmater_CounterStop() end
    if not canvas then return end
    local pc=g_Botmater_ESPGetController()
    if now<state.LastScanClock or now-state.LastScanClock>=(tonumber(_G.g_Botmater_MasterShotESP.ScanInterval) or 0.05) then
        pc=g_Botmater_ESPScanEnemies() or pc;state.LastScanClock=now
    end
    pc=pc or g_Botmater_ESPGetController()
    if not pc then g_Botmater_ESPResetWidgets();g_Botmater_CounterStop();return end
    local location=ESPShared.GetFrameRecord(g_Botmater_ESPGetLocalCharacter()).Location
    local active,alive=state.Active,state.Alive
    state.RealCount,state.BotCount=g_masterahsanyt_ESPFilterEnemies(state.Enemies,location,
        _G.g_Botmater_MasterShotESP.MaxRangeMeters,alive)
    -- Prune confirmed excluded actors BEFORE any fallible drawing operation.
    g_Botmater_ESPPrune(alive,alive)
    for k in pairs(active) do active[k]=nil end
    if now<state.LastTransformClock or now-state.LastTransformClock>=(tonumber(_G.g_Botmater_MasterShotESP.TransformInterval) or 0.033) then
        g_Botmater_ESPUpdateCanvasTransform(pc);state.LastTransformClock=now
    end
    if counter then
        pcall(g_Botmater_CounterStart,pc)
        pcall(g_Botmater_CounterSetCounts,state.RealCount,state.BotCount)
    else g_Botmater_CounterStop() end
    local ok,err=true,nil
    if details then ok,err=pcall(g_Botmater_ESPDrawCandidates,pc,opt,now) end
    -- This path also executes after an origin/projection/vector error.
    g_Botmater_ESPPrune(active,alive)
    if not ok then
        local f=_G.LunarFeatures
        if f and f.Error then f.Error("V1.Draw",err) end
    end
end

local F=_G.LunarFeatures
F.V1={State=g_Botmater_ShotESP,Counter=g_Botmater_EnemyCounter,Tick=g_Botmater_ESPUpdate,
    Cleanup=V1Cleanup,
    HideBoxes=function()
        for key in pairs(g_Botmater_ShotESP.Boxes) do V1Visual.Box(key,nil,nil,false) end
    end,
    Reset=function() g_Botmater_ESPResetWidgets();g_Botmater_CounterStop() end,
    Refresh=function() g_Botmater_ShotESP.LastScanClock=-999;g_Botmater_ShotESP.LastTransformClock=-999 end}
end

-- Controls live entirely in the native game settings page.

-- Additional aim modes share the managed scheduler. No timer is created here.
do
    local F=_G.LunarFeatures
    local MathLib,Layout,HealthStates,PawnStates
    pcall(function() MathLib=import("KismetMathLibrary") end)
    pcall(function() Layout=import("WidgetLayoutLibrary") end)
    pcall(function() HealthStates=import("ECharacterHealthStatus") end)
    pcall(function() PawnStates=import("EPawnState") end)
    local function finite(v) return type(v)=="number" and v==v and v>-math.huge and v<math.huge end
    local function get(obj,key)
        if not obj then return nil end
        local ok,v=pcall(function() return obj[key] end)
        if ok then return v end
    end
    local function call(obj,key,...)
        local method=get(obj,key)
        if type(method)~="function" then return nil end
        local ok,v=pcall(method,obj,...)
        if ok then return v end
    end
    local function valid(obj) return obj and g_masterahsanyt_ESPValid(obj) end
    local function pos(v)
        if v and finite(v.X) and finite(v.Y) and finite(v.Z) then return {X=v.X,Y=v.Y,Z=v.Z} end
    end
    local function nativeVector(v) return g_masterahsanyt_ESPV3(v.X,v.Y,v.Z) end
    local function team(actor)
        local id=call(actor,"GetTeamID") or get(actor,"TeamID")
        if id==nil then
            local state=call(actor,"GetPlayerStateSafety")
            id=call(state,"GetTeamID") or get(state,"TeamID")
        end
        return id
    end
    local function dead(actor)
        if not valid(actor) then return true end
        local hp=call(actor,"GetHealth") or get(actor,"Health") or get(actor,"HP")
        if finite(hp) and hp<=0 then return true end
        if get(actor,"bIsDead")==true or get(actor,"bDead")==true or get(actor,"bIsDeadFlag")==true then return true end
        if HealthStates and HealthStates.FinishedLastBreath~=nil and get(actor,"HealthStatus")==HealthStates.FinishedLastBreath then return true end
        if PawnStates and PawnStates.Dead~=nil and call(actor,"HasPawnState",PawnStates.Dead)==true then return true end
        return false
    end
    local function weapon(player)
        local w=call(player,"GetCurrentWeapon") or get(player,"CurrentWeapon")
        if not valid(w) then
            local wm=get(player,"WeaponManagerComponent")
            w=get(wm,"CurrentWeaponReplicated") or get(wm,"CurrentWeapon")
        end
        return valid(w) and w or nil
    end
    local function kind(w)
        local name=call(w,"GetWeaponName")
        if type(name)~="string" or not name:find("%S") then return "unknown" end
        name=name:lower()
        if name:find("mortar",1,true) or name:find("cối",1,true) or name:find("cỐi",1,true) then return "mortar" end
        return "other"
    end
    local function context()
        local pc=g_masterahsanyt_ESPGetController()
        local player=g_masterahsanyt_ESPGetLocalCharacter()
        if valid(pc) and not dead(player) then return g_masterahsanyt_ESPWorld(),pc,player,weapon(player) end
    end
    local function pelvis(actor)
        local p=pos(call(actor,"GetBonePos","pelvis",{X=0,Y=0,Z=0}))
        if not p or (p.X==0 and p.Y==0 and p.Z==0) then p=pos(call(actor,"GetSocketLocation","pelvis")) end
        if not p or (p.X==0 and p.Y==0 and p.Z==0) then p=pos(call(actor,"K2_GetActorLocation")) end
        return p
    end
    local function allPlayers()
        local list
        pcall(function() if GameplayData.GetAllPlayerCharacters then list=GameplayData.GetAllPlayerCharacters() end end)
        return type(list)=="table" and list or {}
    end
    local function viewport(pc)
        local w,h=g_masterahsanyt_ESPViewport(pc)
        if not finite(w) or w<=0 or not finite(h) or h<=0 then return 1920,1080 end
        return w,h
    end
    local function project(pc,p)
        local screen=FVector2D(0,0)
        local ok,yes=pcall(function() return pc:ProjectWorldLocationToScreen(nativeVector(p),screen,false) end)
        if ok and (yes==true or yes==1) and finite(screen.X) and finite(screen.Y) then return screen.X,screen.Y end
    end
    local function camera(pc,player,fallback)
        local cm=call(pc,"GetPlayerCameraManager")
        if not valid(cm) then pcall(function() cm=GameplayStaticsESP.GetPlayerCameraManager(pc,0) end) end
        return pos(call(cm,"GetCameraLocation")) or fallback or pos(call(player,"K2_GetActorLocation"))
    end
    local function rotation(pc,target,source)
        if not target or not finite(target.Pitch) or not finite(target.Yaw) or not finite(target.Roll) then return false end
        local current=call(pc,"GetControlRotation")
        if current and finite(current.Pitch) and finite(current.Yaw) and finite(current.Roll or 0)
            and math.abs((target.Pitch-current.Pitch+180)%360-180)<0.00001
            and math.abs((target.Yaw-current.Yaw+180)%360-180)<0.00001
            and math.abs(target.Roll-(current.Roll or 0))<0.00001 then return true end
        local ok,accepted=pcall(function() return pc:SetControlRotation(target,source) end)
        if not ok then F.Error(source,accepted) end
        return ok and accepted~=false
    end
    -- A failed restore survives a script reload and remains eligible for retry.
    local pending=_G.__LunarAim2RestorePending or {}
    _G.__LunarAim2RestorePending=pending
    local A={Target=nil,Enabled=false,Due=0,LastTime=nil,Records=pending,RestoreErrors={}}
    F.Aim2=A
    local fields={"RecoilKickADS","GameDeviationFactor","GameDeviationAccuracy"}
    local function restore()
        for obj,record in pairs(A.Records) do
            if not valid(obj) then A.Records[obj]=nil;A.RestoreErrors[obj]=nil
            else
                for key,value in pairs(record) do
                    local ok,err=true,nil
                    if get(obj,key)~=value then ok,err=pcall(function() obj[key]=value end) end
                    if ok and get(obj,key)==value then record[key]=nil
                    elseif not A.RestoreErrors[obj] or not A.RestoreErrors[obj][key] then
                        A.RestoreErrors[obj]=A.RestoreErrors[obj] or {};A.RestoreErrors[obj][key]=true
                        F.Error("Aim2.Restore."..key,err or "native field did not accept restoration")
                    end
                end
                if next(record)==nil then A.Records[obj]=nil;A.RestoreErrors[obj]=nil end
            end
        end
    end
    function A.Stop()
        restore();A.Target=nil;A.Enabled=false;A.LastTime=nil;A.World=nil;A.PC=nil;A.Player=nil;A.Weapon=nil;A.Entity=nil;A.Due=0;A.Unsupported=nil;A.ApplyFailed=nil
    end
    function A.NextInterval(now)
        if not F.Settings.Aim2Enabled then return 0.5 end
        return math.max(0.001,A.Due-(finite(now) and now or F.Now()))
    end
    local function hard(entity)
        if not valid(entity) then return end
        local record=A.Records[entity]
        if not record then record={};A.Records[entity]=record end
        for _,key in ipairs(fields) do
            local current=get(entity,key)
            if finite(current) then
                if record[key]==nil then record[key]=current end
                if current~=0.01 then
                    local ok,err=pcall(function() entity[key]=0.01 end)
                    if not ok and (not A.ApplyFailed or not A.ApplyFailed[key]) then
                        A.ApplyFailed=A.ApplyFailed or {};A.ApplyFailed[key]=true;F.Error("Aim2.Apply."..key,err)
                    end
                end
            elseif not A.Unsupported or not A.Unsupported[key] then
                A.Unsupported=A.Unsupported or {};A.Unsupported[key]=true
                F.Error("Aim2.Unsupported",key.." is unreadable; left unchanged")
            end
        end
    end
    function A.Tick(now)
        now=finite(now) and now or F.Now()
        if not F.Settings.Aim2Enabled then if A.Player or next(A.Records) then A.Stop() end;return false end
        local world,pc,player,w=context()
        if not world or not w or kind(w)=="mortar" then A.Stop();A.Due=now+0.5;return false end
        local entity=get(w,"ShootWeaponEntityComp")
        if A.World~=world or A.PC~=pc or A.Player~=player or A.Weapon~=w or A.Entity~=entity then
            A.Stop();A.World=world;A.PC=pc;A.Player=player;A.Weapon=w;A.Entity=entity
        end
        if now<A.Due-0.000001 and (not A.LastTime or now>=A.LastTime) then return false end
        local dt=A.LastTime and now-A.LastTime or 0.5
        if not finite(dt) or dt<=0 then dt=0.5 end
        A.LastTime=now;A.Due=now+0.5;hard(entity)
        if get(player,"bIsWeaponAiming")~=true then A.Target=nil;A.Enabled=false;A.Due=now+0.2;return false end
        if not MathLib or not MathLib.FindLookAtRotation then return false end
        local myTeam=team(player)
        if myTeam==nil then return false end
        local width,height=viewport(pc)
        local scale=1
        pcall(function() if Layout and Layout.GetViewportScale then local s=Layout.GetViewportScale(pc);if finite(s) and s>0 then scale=s end end end)
        -- Drawn circle and target selection use the same DPI-scaled radius.
        local radius=F.CircleRadiusPixels(pc,"aim")
        local rx,ry=radius,radius
        local best,bestScore=nil,math.huge
        for _,enemy in pairs(allPlayers()) do
            if enemy~=player and not dead(enemy) then
                local enemyTeam=team(enemy)
                if enemyTeam~=nil and tostring(enemyTeam)~=tostring(myTeam) then
                    local p=pelvis(enemy)
                    if p then
                        local x,y=project(pc,p)
                        if x and x>=0 and y>=0 and x<=width and y<=height then
                            local dx,dy=(x-width/2)/rx,(y-height/2)/ry
                            local score=dx*dx+dy*dy
                            if finite(score) and score<=1 and score<bestScore then best,bestScore=enemy,score end
                        end
                    end
                end
            end
        end
        A.Target=best;A.Enabled=best~=nil
        if not best then return false end
        local loc,p=camera(pc,player),pelvis(best)
        if not loc or not p then return false end
        local desired=MathLib.FindLookAtRotation(nativeVector(loc),nativeVector(p))
        local current=call(pc,"GetControlRotation")
        if not desired or not current or not finite(desired.Pitch) or not finite(desired.Yaw) or not finite(current.Pitch) or not finite(current.Yaw) then return false end
        local dp,dy=(desired.Pitch-current.Pitch+180)%360-180,(desired.Yaw-current.Yaw+180)%360-180
        local dist=math.sqrt(dp*dp+dy*dy)
        local step=90*math.min(dt,0.5)
        local fraction=dist>step and step/dist or 1
        local final={Pitch=current.Pitch+dp*fraction,Yaw=current.Yaw+dy*fraction,Roll=current.Roll or 0}
        local w2,pc2,p2,wCurrent=context()
        if not F.Settings.Aim2Enabled or world~=w2 or pc~=pc2 or player~=p2 or w~=wCurrent or get(player,"bIsWeaponAiming")~=true or dead(best) then A.Stop();return false end
        return rotation(pc,final,"CircleAim")
    end
    local M={Target=nil,Candidates={},ScanDue=0,Due=0,LastTime=nil,Status="inactive",ActivePlaced=false}
    F.Mortar=M
    function M.Stop()
        M.Target=nil;M.Candidates={};M.ScanDue=0;M.Due=0;M.LastTime=nil;M.World=nil;M.PC=nil;M.Player=nil;M.Weapon=nil;M.ActivePlaced=false;M.Status="inactive"
    end
    local function distance(player,target)
        local d=call(player,"GetDistanceTo",target)
        if finite(d) and d>=0 then return d end
        local a,b=pos(call(player,"K2_GetActorLocation")),pos(call(target,"K2_GetActorLocation"))
        if a and b then local dx,dy,dz=a.X-b.X,a.Y-b.Y,a.Z-b.Z;d=math.sqrt(dx*dx+dy*dy+dz*dz);if finite(d) then return d end end
    end
    local function enemy(player,target)
        if target==player or dead(target) then return false end
        local mine,theirs=team(player),team(target)
        if mine~=nil and theirs~=nil and tostring(mine)==tostring(theirs) then return false end
        local d=distance(player,target)
        return finite(d) and d<=200000
    end
    local function trajectory(launch,V,G,target)
        if not pos(launch) or not pos(target) or not finite(V) or V<=0 or not finite(G) or G<=0 then return false,45,0,0 end
        local dx=math.max(500,math.sqrt((target.X-launch.X)^2+(target.Y-launch.Y)^2)-80)
        local dy=target.Z-launch.Z
        local minVSq=G*(dy+math.sqrt(dx*dx+dy*dy))
        if not finite(dx) or not finite(minVSq) then return false,45,0,0 end
        if V*V<minVSq then V=math.sqrt(math.max(0,minVSq))+100 end
        local v2=V*V
        local root=v2*v2-G*(G*dx*dx+2*dy*v2)
        if not finite(root) or root<0 then return false,45,0,dx end
        local rad=math.atan((v2+math.sqrt(root))/(G*dx))
        local deg,tof=math.deg(rad),dx/(V*math.cos(rad))
        if finite(deg) and finite(tof) and tof>0 and deg>=35 and deg<=89.5 then return true,deg,tof,dx end
        return false,45,0,dx
    end
    local function solve(launch,target)
        local okN,aN,tN,dN=trajectory(launch,9070,2744,target)
        local okF,aF,tF,dF=trajectory(launch,12520,3920,target)
        local okU,aU,tU,dU=trajectory(launch,16800,4410,target)
        if okN and dN<=25000 then return true,aN,tN,dN end
        if okF and dF<=40000 then return true,aF,tF,dF end
        if okU then return true,aU,tU,dU end
        if okN then return true,aN,tN,dN end
        return false,45,0,dN
    end
    M.SolveTrajectory=solve
    local function predict(target,base,launch)
        local velocity=call(target,"GetVelocity")
        if not velocity or not finite(velocity.X) or not finite(velocity.Y) or math.abs(velocity.X)+math.abs(velocity.Y)<0.01 then return base end
        local predicted={X=base.X,Y=base.Y,Z=base.Z}
        local fallback
        for _=1,2 do
            local ok,a,tof,d=solve(launch,predicted)
            if not ok then break end
            fallback={ok,a,tof,d}
            if tof<=0 or tof>15 then break end
            predicted.X=base.X+velocity.X*tof;predicted.Y=base.Y+velocity.Y*tof
            if not pos(predicted) then return base end
        end
        return predicted,fallback
    end
    function M.NextInterval(now)
        if not F.Settings.MortarEnabled then return 0.5 end
        return math.max(0.001,M.Due-(finite(now) and now or F.Now()))
    end
    function M.Tick(now)
        now=finite(now) and now or F.Now()
        if not F.Settings.MortarEnabled then if M.Player then M.Stop() end;return false end
        local world,pc,player,w=context()
        if not world or not w or kind(w)~="mortar" or get(w,"MortarState")~=2 then
            M.Stop();M.Status="not_placed_mortar";M.Due=now+0.5;return false
        end
        if M.World~=world or M.PC~=pc or M.Player~=player or M.Weapon~=w then
            M.Stop();M.World=world;M.PC=pc;M.Player=player;M.Weapon=w
        end
        if now<M.Due-0.000001 and (not M.LastTime or now>=M.LastTime) then return false end
        M.LastTime=now;M.Due=now+0.5;M.ActivePlaced=true;M.Status="targeting"
        if not enemy(player,M.Target) then
            M.Target=nil
            if now>=M.ScanDue then M.Candidates=allPlayers();M.ScanDue=now+0.25 end
            local width,height=viewport(pc)
            local best,score=nil,math.huge
            for _,target in pairs(M.Candidates) do
                if enemy(player,target) then
                    local p=pelvis(target)
                    if p then local x,y=project(pc,p)
                        if x and x>0 and y>0 then
                            local dx,dy=x-width/2,y-height/2
                            local d=dx*dx+dy*dy
                            if finite(d) and d<score and d<=(3.6*width/2)^2 then best,score=target,d end
                        end
                    end
                end
            end
            M.Target=best
        end
        local target=M.Target
        if not target then M.Status="no_target";return false end
        local base,launch=pelvis(target),pos(call(player,"K2_GetActorLocation"))
        if not base or not launch then M.Status="position_unavailable";return false end
        launch.Z=launch.Z+50
        local predicted,fallback=predict(target,base,launch)
        local ok,angle,tof=solve(launch,predicted)
        if not ok and fallback then ok,angle,tof=fallback[1],fallback[2],fallback[3] end
        if not ok or not finite(tof) or not finite(angle) then M.Status="unreachable";return false end
        if not MathLib or not MathLib.FindLookAtRotation then M.Status="math_unavailable";return false end
        local desired=MathLib.FindLookAtRotation(nativeVector(camera(pc,player,launch)),nativeVector(predicted))
        local current=call(pc,"GetControlRotation")
        if not desired or not current or not finite(desired.Yaw) or not finite(current.Pitch) or not finite(current.Yaw) then return false end
        local pitch=((angle-45)/43)*90-60
        local dp,dy=(pitch-current.Pitch+180)%360-180,(desired.Yaw-current.Yaw+180)%360-180
        local final={Pitch=current.Pitch+dp,Yaw=current.Yaw+dy,Roll=0}
        local world2,pc2,player2,w2=context()
        if not F.Settings.MortarEnabled or world2~=world or pc2~=pc or player2~=player or w2~=w or get(w,"MortarState")~=2 or not enemy(player,target) then M.Stop();return false end
        local accepted=rotation(pc,final,"MortarAim")
        M.Status=accepted and "rotation_call_accepted" or "rotation_failed"
        return accepted
    end
end

-- Optional Aimbot V1 circle only. Magic Bullet and Aim2 have no circle.
-- The existing feature runner performs bounded construction; no new timer.
do
    local F=_G.LunarFeatures
    local Layout,anchorClass,tools
    pcall(function() Layout=import("WidgetLayoutLibrary") end)
    pcall(function() anchorClass=import("Anchors") end)
    pcall(function() tools=require("GameLua.Mod.BaseMod.Common.UI.InGameUITools") end)
    local function valid(v) return v and g_masterahsanyt_ESPValid(v) end
    local function finite(v) return type(v)=="number" and v==v and math.abs(v)<math.huge end
    function F.CircleDiameter()
        local n=tonumber(F.Settings.AimCircle)
        if not finite(n) then n=120 end
        return math.max(120,math.min(240,n))
    end
    function F.CircleRadiusPixels(pc)
        local scale=1
        pcall(function()
            local n=Layout and Layout.GetViewportScale and Layout.GetViewportScale(pc)
            if finite(n) and n>0 then scale=n end
        end)
        return F.CircleDiameter()*.5*scale
    end
    local C={Due=0,Rings={},Status="idle"}
    F.CircleHUD=C
    local specs={{Key="aim",Color={1,1,1,.93}}}
    local function remove(r)
        if r and r.Widget then pcall(function()r.Widget:RemoveFromParent()end) end
    end
    function C.Stop()
        for _,r in pairs(C.Rings) do remove(r) end
        C.Rings={};C.Parent=nil;C.Due=0;C.Status="idle";C.Failures=0;C.Blocked=false
    end
    local function parent()
        if not tools then pcall(function()tools=require("GameLua.Mod.BaseMod.Common.UI.InGameUITools")end) end
        if not tools then return end
        local ok,root=pcall(tools.GetMainControlBaseUI)
        if not ok or not valid(root) then return end
        local p=root.CanvasPanel_0 or root.CanvasPanel_42
        if valid(p) then return p end
    end
    local function create(spec,p)
        local r={Count=0,Key=spec.Key,Visible=false}
        C.Rings[spec.Key]=r -- own the partial widget before any native call can fail
        r.Widget=CGame:NewObjectFromPath("/Script/UMG.CanvasPanel",p)
        assert(valid(r.Widget),"circle container unavailable")
        r.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
        r.Slot=p:AddChildToCanvas(r.Widget)
        local ok,a=pcall(function()return Anchors()end)
        if not ok or not a then ok,a=pcall(function()return anchorClass()end)end
        if not ok or not a then ok,a=pcall(function()return r.Slot:GetAnchors()end)end
        assert(ok and a,"circle anchors unavailable")
        a.Minimum=g_masterahsanyt_ESPV2(.5,.5);a.Maximum=g_masterahsanyt_ESPV2(.5,.5)
        r.Slot:SetAnchors(a);r.Slot:SetAlignment(g_masterahsanyt_ESPV2(.5,.5))
        r.Slot:SetPosition(g_masterahsanyt_ESPV2(0,0));r.Slot:SetAutoSize(false)
        r.Slot:SetSize(g_masterahsanyt_ESPV2(120,120));r.Slot:SetZOrder(65)
        r.Widget:SetRenderTransformPivot(g_masterahsanyt_ESPV2(.5,.5))
        return r
    end
    local function piece(r,spec)
        local i=r.Count
        local sweep=1
        local a=i*math.pi*2/40;local b=(i+sweep)*math.pi*2/40
        local x,y=math.cos(a),math.sin(a)
        local dx,dy=math.cos(b)-x,math.sin(b)-y
        local line=CGame:NewObjectFromPath("/Script/UMG.Border",r.Widget)
        assert(valid(line),"circle segment unavailable")
        local slot=r.Widget:AddChildToCanvas(line)
        line:SetBrushColor(LinearColor(spec.Color[1],spec.Color[2],spec.Color[3],spec.Color[4]))
        line:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
        line:SetRenderTransformPivot(g_masterahsanyt_ESPV2(0,.5))
        line:SetRenderAngle((a+(b-a)*.5+math.pi*.5)*180/math.pi)
        slot:SetAutoSize(false);slot:SetPosition(g_masterahsanyt_ESPV2(60+60*x,60+60*y-.75))
        slot:SetSize(g_masterahsanyt_ESPV2(60*math.sqrt(dx*dx+dy*dy)+.25,1.5))
        r.Count=i+1
    end
    function C.Request() C.Due=0;C.Blocked=false;C.Failures=0 end
    function C.NextInterval(now)
        if C.Blocked then return .5 end
        return math.max(.001,(C.Due or now+.5)-now)
    end
    function C.Tick(now)
        now=now or F.Now()
        if C.Last and now<C.Last then C.Due=0 end
        C.Last=now
        if C.Blocked or (C.Due and now<C.Due) then return end
        C.Due=now+.5
        -- Visibility never changes the shared radius or either targeting feature.
        local wanted={aim=F.Settings.AimEnabled and F.Settings.AimFOVVisible}
        if not wanted.aim then
            for _,r in pairs(C.Rings)do
                if r.Visible then pcall(function()r.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)end);r.Visible=false end
            end
            C.Status="idle";return
        end
        local p=parent()
        if not p then C.Status="waiting_ui";return end
        if C.Parent~=p then C.Stop();C.Parent=p;C.Due=now+.5 end
        local budget=8
        local ok,err=pcall(function()
            for _,spec in ipairs(specs)do
                local r=C.Rings[spec.Key]
                if r and not valid(r.Widget) then remove(r);C.Rings[spec.Key]=nil;r=nil end
                if wanted[spec.Key] then
                    if not r then r=create(spec,p) end
                    while r.Count<40 and budget>0 do piece(r,spec);budget=budget-1 end
                    if r.Count<40 then C.Due=now+1/60;C.Status="building"
                    else
                        local diameter=F.CircleDiameter(spec.Key)
                        if r.Diameter~=diameter then
                            r.Widget:SetRenderScale(g_masterahsanyt_ESPV2(diameter/120,diameter/120));r.Diameter=diameter
                        end
                        if not r.Visible then r.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible);r.Visible=true end
                        C.Status="ready"
                    end
                elseif r and r.Visible then r.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed);r.Visible=false end
            end
        end)
        if not ok then
            local failures=(C.Failures or 0)+1
            C.Stop();C.Parent=p;C.Failures=failures;C.Blocked=failures>=3;C.Due=now+failures
            C.Status="ui_error";F.Error("CircleHUD",err)
        end
    end
end

-- Per-mesh physics refresh candidate. Shared aggregate data is restored before
-- each transaction returns. No yield, coroutine or timer occurs in a transaction.
-- Actual native per-instance collision behavior must be verified in the game.
do
    local F=_G.LunarFeatures
    local pendingGeometry=_G.__LunarMagicRestorePending or {}
    local pendingInstances=_G.__LunarMagicInstancePending or {}
    _G.__LunarMagicRestorePending=pendingGeometry
    _G.__LunarMagicInstancePending=pendingInstances
    for _,r in pairs(pendingGeometry)do
        r.RetryAt=nil
        if r.Meshes and not r.Transaction then r.Legacy=true end
    end
    for _,r in pairs(pendingInstances)do r.Restoring=true;r.RetryAt=nil end
    local B={Version="Lunar.Magic.WorldRange.AllShapes.Double.R2",Due=0,Records=pendingInstances,Geometry=pendingGeometry,
        Rejected=setmetatable({},{__mode="k"}),Diagnostics={Applied=0,RefreshRequests=0,
            Restored=0,GeometryFailures=0,RestoreFailures=0,SkippedUnsupported=0,
            SetPhysicsAssetCalls=0,LastSkipReason=nil}}
    F.Magic=B
    local function snapshot()
        return {Pawns=0,Valid=0,TeamKnown=0,Enemy=0,Alive=0,Asset=0,Projected=0,
            Inside=0,Shared=0,Shapes=0,WriteAccepted=0,RefreshCalled=0,RefreshMissing=0,
            Applied=0,Pending=0,Rejected=0,NoAsset=0}
    end
    B.Diagnostics.Snapshot=snapshot()
    function B.GetDiagnosticText()
        if not F.Settings.MagicEnabled and not next(B.Records) and not next(B.Geometry) then return "" end
        return "MAGIC "..tostring(B.Status or "inactive").."\n"..tostring(B.Diagnostics.LastSkipReason or "instance behavior unverified")
    end

    local function valid(v)return v and g_masterahsanyt_ESPValid(v)end
    local function finite(v)return type(v)=="number" and v==v and math.abs(v)<math.huge end
    local function get(o,k)
        if not o then return end
        local ok,v=pcall(function()return o[k]end);if ok then return v end
    end
    local function call(o,k,...)
        local fn=get(o,k)
        if type(fn)~="function" then return end
        local ok,value=pcall(fn,o,...)
        if ok then return value end
    end
    -- SLua may return a native array userdata, not a Lua table. Collect a
    -- complete snapshot before changing any asset; discard partial traversals.
    local function collectPawns(pawns)
        if pawns==nil then return end
        local ok,list,count=pcall(function()
            local values,n={},0
            for _,actor in pairs(pawns) do
                n=n+1;assert(n<=4096,"pawn snapshot exceeds bound")
                values[n]=actor
            end
            return values,n
        end)
        local num,getAt=get(pawns,"Num"),get(pawns,"Get")
        if type(num)=="function" and type(getAt)=="function" then
            local sizeOK,size=pcall(num,pawns)
            if not sizeOK or not finite(size) or size<0 or size%1~=0 or size>4096 then return end
            if ok and count==size then return list end
            local nativeOK,native=pcall(function()
                local values={}
                for i=0,size-1 do
                    local actor=getAt(pawns,i)
                    assert(actor~=nil,"incomplete native pawn snapshot")
                    values[i+1]=actor
                end
                return values
            end)
            if nativeOK then return native end
            return
        end
        if ok then return list end
    end
    local function element(a,i)
        if not a then return end
        local ok,value=pcall(function()
            if type(get(a,"Get"))=="function" then return a:Get(i) end
            return a[i+1]
        end)
        if ok then return value end
    end
    local function asset(mesh)
        if not valid(mesh) then return end
        local a=get(mesh,"PhysicsAssetOverride")
        if not valid(a) then a=get(get(mesh,"SkeletalMesh"),"PhysicsAsset") end
        if valid(a) and get(a,"SkeletalBodySetups") then return a end
    end
    local function write(record,values)
        local bs=record.Body;local ag=get(bs,"AggGeom")
        local array=(ag and get(ag,record.Kind)) or get(bs,record.Kind)
        assert(array,"physics shape array disappeared")
        local index=record.Index or 0
        local shape=element(array,index);assert(shape,"physics shape disappeared")
        for key,value in pairs(values)do shape[key]=value end
        if type(get(array,"Set"))=="function" then assert(array:Set(index,shape)~=false,"shape write rejected") else array[index+1]=shape end
        if ag then
            -- Struct fields can be copy-bound in SLua: commit the array into
            -- its aggregate before committing the aggregate into BodySetup.
            ag[record.Kind]=array
            bs.AggGeom=ag
        else bs[record.Kind]=array end
        local latestAg=get(bs,"AggGeom")
        local latestArray=(latestAg and get(latestAg,record.Kind))or get(bs,record.Kind)
        local latest=element(latestArray,index)
        for key,value in pairs(values)do
            local actual=get(latest,key)
            assert(finite(actual) and math.abs(actual-value)<=math.max(1,math.abs(value))*1e-5,"physics extent write not accepted")
        end
    end
    local scales={head=3,neck_01=2.5,pelvis=2.5,spine_01=2.5,spine_02=2.5,spine_03=2.5,
        upperarm_l=2.5,upperarm_r=2.5,lowerarm_l=2.3,lowerarm_r=2.3,hand_l=2,hand_r=2,
        thigh_l=2.5,thigh_r=2.5,calf_l=2.3,calf_r=2.3,foot_l=2,foot_r=2}
    local shapes={{"BoxElems",{"X","Y","Z"}},{"SphylElems",{"Radius","Length"}},{"SphereElems",{"Radius"}}}
    local function readOverride(mesh)
        return pcall(function()return mesh.PhysicsAssetOverride end)
    end
    local function hasRefresh(mesh)
        return type(get(mesh,"RecreatePhysicsState"))=="function"
            or type(get(mesh,"SetPhysicsAsset"))=="function"
    end
    local function matches(mesh,r)
        local ok,override=readOverride(mesh)
        return ok and override==r.Override and asset(mesh)==r.Asset
    end
    local function repairChoice(mesh,r)
        if matches(mesh,r) then r.RepairSelection=nil;return true end
        if not r.RepairSelection then return false end
        local ok=pcall(function()mesh.PhysicsAssetOverride=r.Override end)
        if ok and matches(mesh,r) then r.RepairSelection=nil;return true end
        return false
    end
    local function refresh(mesh,r)
        if not valid(mesh) then return false,"invalid_mesh" end
        if not matches(mesh,r) and not repairChoice(mesh,r) then return false,"asset_selection_changed" end
        local function attempt(method,setAsset)
            B.Diagnostics.RefreshRequests=B.Diagnostics.RefreshRequests+1
            B.Refreshing=true
            local ok,result
            if setAsset then
                B.Diagnostics.SetPhysicsAssetCalls=B.Diagnostics.SetPhysicsAssetCalls+1
                ok,result=pcall(method,mesh,r.Override,true)
            else ok,result=pcall(method,mesh) end
            B.Refreshing=false
            if not matches(mesh,r) then
                r.RepairSelection=true
                repairChoice(mesh,r)
                return false,"refresh_changed_asset_selection",true
            end
            if not ok or result==false then return false,"native_refresh_failed: "..tostring(result),false end
            if F.AutoHeadshot and type(F.AutoHeadshot.RefreshMapping)=="function" and valid(r.Actor) then
                local mappingOK,mappingWhy=F.AutoHeadshot.RefreshMapping(r.Actor)
                if not mappingOK then B.Diagnostics.LastMappingReason=tostring(mappingWhy) end
            end
            return true
        end
        local method=get(mesh,"RecreatePhysicsState")
        local firstError
        if type(method)=="function" then
            local ok,why,selectionChanged=attempt(method,false)
            if ok or selectionChanged then return ok,why end
            firstError=why
        end
        method=get(mesh,"SetPhysicsAsset")
        if type(method)=="function" then return attempt(method,true) end
        return false,firstError or "refresh_api_unavailable"
    end
    local function arrayCount(a)
        if a==nil then return 0 end
        local n
        if type(get(a,"Num"))=="function" then n=a:Num() else n=#a end
        assert(finite(n) and n>=0 and n%1==0 and n<=4096,"unsupported_native_array_count")
        if type(a)=="table" and type(get(a,"Num"))~="function" then
            local keys=0
            for key in pairs(a) do
                if type(key)=="number" then
                    assert(key>=1 and key<=n and key%1==0,"sparse_physics_array")
                    keys=keys+1
                end
            end
            assert(keys==n,"sparse_physics_array")
        end
        return n
    end
    local function makePlan(a)
        local changes={}
        local setups=a.SkeletalBodySetups
        local coverage={Bodies=0,Shapes=0,UnsupportedKinds={}}
        local shapeKinds={{"BoxElems",{"X","Y","Z"}},{"SphylElems",{"Radius","Length"}},
            {"SphereElems",{"Radius"}},{"TaperedCapsuleElems",{"Radius0","Radius1","Length"}}}
        for i=0,arrayCount(setups)-1 do
            local body=element(setups,i)
            assert(valid(body),"invalid_body_setup")
            local name=tostring(get(body,"BoneName") or ""):lower()
            local scale=scales[name]
            if not scale then
                for pattern,mul in pairs(scales)do if name:find(pattern,1,true)then scale=mul;break end end
            end
            scale=(scale or 2)*2.0 -- Double the previous Magic hitbox dimensions.
            coverage.Bodies=coverage.Bodies+1
            local ag=get(body,"AggGeom")
            for _,kind in ipairs({"ConvexElems","LevelSetElems","MLLevelSetElems"}) do
                local array=(ag and get(ag,kind)) or get(body,kind)
                if array~=nil then
                    local ok,n=pcall(arrayCount,array)
                    if not ok or n>0 then coverage.UnsupportedKinds[kind]=true end
                end
            end
            for _,spec in ipairs(shapeKinds)do
                local array=(ag and get(ag,spec[1])) or get(body,spec[1])
                for index=0,arrayCount(array)-1 do
                    local shape=element(array,index);assert(shape,"incomplete_shape_array")
                    local c={Body=body,Kind=spec[1],Index=index,Original={},Scaled={}}
                    for _,key in ipairs(spec[2])do
                        local value=get(shape,key)
                        assert(finite(value) and (key=="Length" and value>=0 or value>0),"invalid_shape_dimension")
                        assert(finite(value*scale),"shape_dimension_overflow")
                        c.Original[key]=value;c.Scaled[key]=value*scale
                    end
                    changes[#changes+1]=c;assert(#changes<=4096,"excessive_physics_shapes")
                    coverage.Shapes=coverage.Shapes+1
                end
            end
        end
        assert(#changes>0,"no_supported_physics_shapes")
        B.Coverage=coverage
        return changes
    end
    local function restoreGeometry(a,g,now,force)
        if g.InFlight and not force then return false end
        if not valid(a) then B.Geometry[a]=nil;return true end
        if not force and g.RetryAt and now<g.RetryAt then return false end
        g.RetryAt=now+.5
        local all=true
        for _,change in ipairs(g.Changes or {})do
            if not change.Restored then
                if not valid(change.Body) then change.Restored=true
                else
                    local ok,why=pcall(write,change,change.Original)
                    if ok then change.Restored=true
                    else all=false;B.Diagnostics.LastSkipReason="geometry_restore_failed: "..tostring(why) end
                end
            end
        end
        -- Old R3 journals could have left several native meshes instantiated
        -- from scaled shared data. Restore those only after all data is original.
        if all and g.Legacy then
            for mesh in pairs(g.Meshes or {})do
                if valid(mesh) and asset(mesh)==a then
                    local ok,override=readOverride(mesh)
                    local done=ok and refresh(mesh,{Asset=a,Override=override})
                    if not done then all=false else g.Meshes[mesh]=nil end
                else g.Meshes[mesh]=nil end
            end
        end
        if all then B.Geometry[a]=nil
        else B.Diagnostics.GeometryFailures=B.Diagnostics.GeometryFailures+1 end
        return all
    end
    local function pumpGeometry(now,force)
        for a,g in pairs(B.Geometry)do restoreGeometry(a,g,now,force) end
    end
    local function restoreInstance(mesh,r,now,force)
        r.Restoring=true
        if not valid(mesh) then B.Records[mesh]=nil;return true end
        if B.Geometry[r.Asset] then return false end
        if not force and r.RetryAt and now<r.RetryAt then return false end
        r.RetryAt=now+.5
        if not matches(mesh,r) then
            if r.RepairSelection then
                if not repairChoice(mesh,r) then B.Diagnostics.LastSkipReason="override_restore_pending";return false end
            else
                -- The game replaced the asset or mesh's override. Do not write
                -- the retired asset into the new selection or refresh it as old.
                B.Records[mesh]=nil
                return true
            end
        end
        local ok,why=refresh(mesh,r)
        if ok then
            B.Records[mesh]=nil;B.Diagnostics.Restored=B.Diagnostics.Restored+1
            return true
        end
        B.Diagnostics.RestoreFailures=B.Diagnostics.RestoreFailures+1
        B.Diagnostics.LastSkipReason=why
        return false
    end
    local function reject(mesh,why,now)
        local previous=B.Rejected[mesh]
        B.Rejected[mesh]={Reason=tostring(why),Attempts=(previous and previous.Attempts or 0)+1,RetryAt=now+2}
        B.Diagnostics.LastSkipReason=tostring(why)
        B.Diagnostics.SkippedUnsupported=B.Diagnostics.SkippedUnsupported+1
    end
    local function applyInstance(actor,mesh,a,now,stats)
        if _G._MOD_EXPIRED or B.InTransaction or not F.Settings.MagicEnabled or (F.Token and F.Token.Stopped) then return false end
        if B.Geometry[a] then return false end
        if not hasRefresh(mesh) then reject(mesh,"refresh_api_unavailable",now);return false end
        local overrideOK,override=readOverride(mesh)
        if not overrideOK then reject(mesh,"override_unreadable",now);return false end
        local planned,changes=pcall(makePlan,a)
        if not planned then reject(mesh,changes,now);return false end
        local g={Changes=changes,Transaction=true}
        B.Geometry[a]=g -- original values journaled before the first mutation
        B.InTransaction=true;g.InFlight=true
        local r={Actor=actor,Mesh=mesh,Asset=a,Override=override,Restoring=false,Applied=false}
        local didRefresh,refreshOK,refreshWhy=false,false,nil
        local written,writeWhy=pcall(function()
            for _,change in ipairs(changes)do
                stats.Shapes=stats.Shapes+1
                write(change,change.Scaled);stats.WriteAccepted=stats.WriteAccepted+1
            end
            assert(not _G._MOD_EXPIRED,"expired")
            B.Records[mesh]=r -- own any partially changed native state before calling it
            didRefresh=true
            refreshOK,refreshWhy=refresh(mesh,r)
        end)
        -- Always restore aggregate data, even if any write or refresh threw.
        -- Deliberately do not refresh a successfully instantiated target here.
        g.InFlight=nil
        local restoreCallOK,geometryOK=pcall(restoreGeometry,a,g,now,true)
        if not restoreCallOK then
            geometryOK=false;B.Diagnostics.LastSkipReason="geometry_restore_exception"
        end
        B.InTransaction=false
        if B.StopRequested or not F.Settings.MagicEnabled then
            B.StopRequested=nil
            B.Stop()
            return false
        end
        if written and refreshOK and geometryOK then
            r.Applied=true;B.Rejected[mesh]=nil
            B.Diagnostics.Applied=B.Diagnostics.Applied+1;stats.RefreshCalled=stats.RefreshCalled+1
            return true
        end
        if didRefresh then
            r.Restoring=true
            if geometryOK then restoreInstance(mesh,r,now,true) end
        end
        reject(mesh,not written and writeWhy or (not geometryOK and "geometry_restore_pending" or refreshWhy),now)
        return false
    end
    function B.Stop()
        B.StopSerial=(B.StopSerial or 0)+1
        if B.InTransaction or B.Refreshing or B.Stopping then B.StopRequested=true;return end
        B.Stopping=true
        local now=F.Now()
        pumpGeometry(now,false)
        for mesh,r in pairs(B.Records)do restoreInstance(mesh,r,now,false) end
        B.Stopping=false;B.StopRequested=nil
        B.World=nil;B.Player=nil;B.Due=0;B.Rejected=setmetatable({},{__mode="k"})
        B.Status=(next(B.Records) or next(B.Geometry)) and "restore_pending" or "inactive"
    end
    function B.NextInterval(now)
        if not F.Settings.MagicEnabled and not next(B.Records) and not next(B.Geometry) then return .5 end
        return math.max(.001,(B.Due or now)-now)
    end

    local function currentLife(c)
        if not valid(c) then return end
        local frame=ESPShared.GetFrameRecord(c)
        if not frame.Alive or frame.LifeState=="knocked" or not ESPShared.Events.Counted(c) then return end
        if ESPShared.Events.Visible and not ESPShared.Events.Visible(c,frame) then return end
        return frame
    end
    -- Return the furthest confirmed selection stage. One callback samples each
    -- actor's life/range once; discovery reuses that same observation.
    local function selectionStage(c,player)
        if c==player or not valid(c) then return 0 end
        local mine,theirs=g_masterahsanyt_ESPGetTeamID(player),g_masterahsanyt_ESPGetTeamID(c)
        if mine==nil or theirs==nil then return 0 end
        if tostring(mine)==tostring(theirs) then return 1 end
        local frame=currentLife(c)
        if not frame then return 2 end
        local origin=g_masterahsanyt_ESPActorLocation(player)
        local distance=origin and ESPShared.DistanceMetersFrom(frame,origin)
        local range=tonumber(_G.g_Botmater_MasterShotESP and _G.g_Botmater_MasterShotESP.MaxRangeMeters) or 300
        if not finite(range) or range<=0 then range=300 end
        if not finite(distance) or distance<0 or distance>range then return 3 end
        return 5
    end
    function B.Tick(now)
        if B.InTransaction or B.Refreshing or B.Stopping then return end
        if _G._MOD_EXPIRED or (F.Token and F.Token.Stopped) then B.Stop();B.Due=(now or F.Now())+.5;return end
        local passSerial=B.StopSerial or 0
        now=now or F.Now()
        if B.Last and now<B.Last then
            B.Due=0
            for _,g in pairs(B.Geometry)do g.RetryAt=nil end
            for _,r in pairs(B.Records)do r.RetryAt=nil end
            for _,r in pairs(B.Rejected)do r.RetryAt=now end
        end
        B.Last=now
        pumpGeometry(now,false)
        if B.StopRequested then B.Stop();return end
        local pc=g_masterahsanyt_ESPGetController();local player=g_masterahsanyt_ESPGetLocalCharacter()
        local world=g_masterahsanyt_ESPWorld()
        local contextOK=F.Settings.MagicEnabled and valid(pc) and valid(player) and world~=nil
        local samples,retained={},{}
        local localMesh=get(player,"Mesh")
        local function selectedOnce(c,stats)
            local stage=samples[c]
            if stage==nil then stage=selectionStage(c,player);samples[c]=stage end
            if stats then
                if stage>=1 then stats.TeamKnown=stats.TeamKnown+1 end
                if stage>=2 then stats.Enemy=stats.Enemy+1 end
                if stage>=3 then stats.Alive=stats.Alive+1 end
                if stage>=4 then stats.Projected=stats.Projected+1 end
                if stage==5 then stats.Inside=stats.Inside+1 end
            end
            -- Lifecycle delegates can run during native calls. Cached screen
            -- coordinates never override a current knock/death notification.
            return stage==5 and currentLife(c)~=nil
        end
        for mesh,r in pairs(B.Records)do
            local keep=contextOK and B.World==world and B.Player==player and not r.Restoring
                and mesh~=localMesh and get(r.Actor,"Mesh")==mesh and matches(mesh,r)
                and selectedOnce(r.Actor)
            if keep then retained[mesh]=true else restoreInstance(mesh,r,now,false) end
        end
        if B.StopRequested then B.Stop();return end
        if now<(B.Due or 0) then return end
        B.Due=now+.10
        if not F.Settings.MagicEnabled then
            B.Status=(next(B.Records) or next(B.Geometry)) and "restore_pending" or "inactive"
            B.Due=now+.5;return
        end
        if not contextOK then B.Status="waiting_context";B.Due=now+.5;return end
        if B.World~=world or B.Player~=player then B.World=world;B.Player=player end
        local stats=snapshot();B.Diagnostics.Snapshot=stats;B.Diagnostics.LastSkipReason=nil
        local pawns=collectPawns(ESPShared.GetFramePawns())
        if not pawns then
            B.Status="pawn_snapshot_unavailable";B.Diagnostics.LastSkipReason=B.Status;B.Due=now+.5
            return
        end
        local budget=2
        local seen,groups={},{}
        for _,actor in ipairs(pawns)do
            stats.Pawns=stats.Pawns+1
            if valid(actor) then
                stats.Valid=stats.Valid+1
                local qualifies=selectedOnce(actor,stats)
                local mesh=get(actor,"Mesh")
                if valid(mesh) then
                    local group=groups[mesh]
                    if not group then group={};groups[mesh]=group end
                    if qualifies then group.Actor=group.Actor or actor else group.Blocked=true end
                end
                if qualifies then
                    if asset(mesh) then
                        stats.Asset=stats.Asset+1
                    else stats.NoAsset=stats.NoAsset+1 end
                end
            end
        end
        if groups[localMesh] then groups[localMesh].Blocked=true end
        for mesh,group in pairs(groups)do
            if (B.StopSerial or 0)~=passSerial or (F.Token and F.Token.Stopped) then break end
            local actor=group.Actor
            if group.Blocked then
                retained[mesh]=nil
                local active=B.Records[mesh]
                if active then restoreInstance(mesh,active,now,false) end
            end
            if actor and not group.Blocked then
                local a=asset(mesh)
                if a then
                    seen[mesh]=true
                    local current=B.Records[mesh]
                    if current and current.Actor~=actor then restoreInstance(mesh,current,now,true) end
                    local rejection=B.Rejected[mesh]
                    if rejection then
                        stats.Rejected=stats.Rejected+1;B.Diagnostics.LastSkipReason=rejection.Reason
                    end
                    if budget>0 and not B.Records[mesh] and not B.Geometry[a]
                        and (not rejection or now>=rejection.RetryAt) then
                        if currentLife(actor) then budget=budget-1;applyInstance(actor,mesh,a,now,stats) end
                    end
                end
            elseif actor and group.Blocked then
                B.Diagnostics.LastSkipReason="shared_mesh_component"
            end
            if not F.Settings.MagicEnabled or (B.StopSerial or 0)~=passSerial then break end
        end
        -- A registry omission alone cannot undo this callback's direct live,
        -- world-range observation. Invalid/dead/out-of-range actors and shared component
        -- aliases still restore; lifecycle changes during apply are rechecked.
        for mesh,r in pairs(B.Records)do
            if (not seen[mesh] and not retained[mesh]) or not currentLife(r.Actor) then
                restoreInstance(mesh,r,now,false)
            end
        end
        local applied,pendingCount=0,0
        for _,r in pairs(B.Records)do
            if r.Restoring then pendingCount=pendingCount+1 else applied=applied+1 end
        end
        for _ in pairs(B.Geometry)do pendingCount=pendingCount+1 end
        stats.Applied=applied;stats.Pending=pendingCount
        if pendingCount>0 then B.Status="restore_pending"
        elseif applied>0 then B.Status="instance_refresh_called"
        elseif B.Diagnostics.LastSkipReason then B.Status="skipped"
        else B.Status="waiting_target" end
    end

end

-- Bullet Track: adapted from the supplied dump's local shoot/launch delegates
-- and projectile steering. Independent of Magic; no circle and no extra shots.
do
    local F=_G.LunarFeatures
    local hub=_G.__LunarBulletTrackBindings
    if type(hub)~="table" then
        hub={Characters=setmetatable({},{__mode="k"}),Bullets=setmetatable({},{__mode="k"})}
        _G.__LunarBulletTrackBindings=hub
    end
    if hub.Current and type(hub.Current.Stop)=="function" then pcall(hub.Current.Stop) end
    hub.Current=nil
    local journal=_G.__LunarBulletTrackPending
    if type(journal)~="table" then journal={Records={},Collisions={}};_G.__LunarBulletTrackPending=journal end
    for _,r in pairs(journal.Records) do r.Restoring=true end
    for _,r in pairs(journal.Collisions) do r.Restoring=true end
    local T={Version="DumpDelegateTrack.R1",Speed=1120000,Radius=300,MaxDistance=400,
        SteerSeconds=.15,Records=journal.Records,Collisions=journal.Collisions,Due=0,ScanDue=0,Status="inactive",
        Diagnostics={Shots=0,Steered=0,HookInstalls=0,Failures=0}}
    F.BulletTrack=T
    local function get(o,k)
        if o==nil then return nil end
        local ok,v=pcall(function()return o[k]end);if ok then return v end
    end
    local function valid(o)return o~=nil and g_masterahsanyt_ESPValid(o)end
    local function finite(n)return type(n)=="number" and n==n and math.abs(n)<math.huge end
    local function clock()return F.Now()end
    local function vector(v)
        local x,y,z=get(v,"X"),get(v,"Y"),get(v,"Z")
        if finite(x) and finite(y) and finite(z) then return g_masterahsanyt_ESPV3(x,y,z) end
    end
    local function equal(a,b)
        if a==b then return true end
        local x,y,z=get(a,"X"),get(a,"Y"),get(a,"Z")
        return finite(x) and finite(y) and finite(z)
            and x==get(b,"X") and y==get(b,"Y") and z==get(b,"Z")
    end
    local function copy(v)return vector(v) or v end
    local function call(o,key,...)
        local fn=get(o,key);if type(fn)~="function" then return nil end
        local ok,v=pcall(fn,o,...);if ok then return v end
    end
    local function fail(reason)
        T.Diagnostics.Failures=T.Diagnostics.Failures+1
        T.Diagnostics.LastError=tostring(reason)
    end
    local function callbackError(current,reason)
        if current then
            current.Diagnostics.Failures=current.Diagnostics.Failures+1
            current.Diagnostics.LastError=tostring(reason)
        end
    end
    local function enabled()
        return F.Settings.BulletTrackEnabled==true and not _G._MOD_EXPIRED and not F.Token.Stopped
    end
    local function liveEnemy(enemy)
        if not valid(enemy) or enemy==T.Player then return false end
        local mine,theirs=g_masterahsanyt_ESPGetTeamID(T.Player),g_masterahsanyt_ESPGetTeamID(enemy)
        if mine==nil or theirs==nil or tostring(mine)==tostring(theirs) then return false end
        local frame=ESPShared.GetFrameRecord(enemy)
        if not frame or not frame.Alive or frame.LifeState=="knocked" then return false end
        if ESPShared.Events and ESPShared.Events.Visible and not ESPShared.Events.Visible(enemy,frame) then return false end
        local origin=g_masterahsanyt_ESPActorLocation(T.Player)
        local d=origin and ESPShared.DistanceMetersFrom(frame,origin)
        return finite(d) and d>=0 and d<=T.MaxDistance
    end
    local function position(enemy)
        local function usable(value)
            local v=vector(value)
            if v and (v.X~=0 or v.Y~=0 or v.Z~=0) then return v end
        end
        local v=usable(call(enemy,"GetBonePos","head",g_masterahsanyt_ESPV3(0,0,0)))
            or usable(call(enemy,"GetSocketLocation","head"))
            or usable(call(get(enemy,"Mesh"),"GetSocketLocation","head"))
        if v then return v end
        v=vector(call(enemy,"K2_GetActorLocation")) or vector(g_masterahsanyt_ESPActorLocation(enemy))
        if v then return g_masterahsanyt_ESPV3(v.X,v.Y,v.Z+70) end
    end
    local function eachPawn(list,visit)
        if not list then return end
        local num,at=get(list,"Num"),get(list,"Get")
        if type(num)=="function" and type(at)=="function" then
            local n=num(list)
            assert(finite(n) and n>=0 and n%1==0 and n<=4096,"invalid_pawn_array")
            for i=0,n-1 do visit(at(list,i)) end
        else
            local n=0
            for _,actor in pairs(list) do n=n+1;assert(n<=4096,"excessive_pawn_array");visit(actor) end
        end
    end
    function T.Scan(now)
        T.ScanDue=now+.12
        local w,h=g_masterahsanyt_ESPViewport(T.Controller)
        if not finite(w) or not finite(h) or w<=0 or h<=0 then T.Target=nil;return end
        local target,best=nil,T.Radius*T.Radius
        eachPawn(ESPShared.GetFramePawns(),function(enemy)
            if liveEnemy(enemy) then
                local p=position(enemy)
                if p then
                    local screen=g_masterahsanyt_ESPV2(0,0)
                    local ok,yes,returned=pcall(function()return T.Controller:ProjectWorldLocationToScreen(p,screen,false)end)
                    if returned and finite(get(returned,"X")) and finite(get(returned,"Y")) then screen=returned end
                    if ok and (yes==true or yes==1) and finite(screen.X) and finite(screen.Y)
                        and screen.X>=0 and screen.Y>=0 and screen.X<=w and screen.Y<=h then
                        local d=(screen.X-w*.5)^2+(screen.Y-h*.5)^2
                        if d<best then target,best=enemy,d end
                    end
                end
            end
        end)
        T.Target=target
    end
    -- Journal only fields changed by this feature. Restore a field only while
    -- it still holds our value; native reset/other systems keep their updates.
    local function write(record,obj,key,value)
        if not enabled() or not valid(obj) then return false end
        local previous=get(obj,key)
        if equal(previous,value) then return true end
        local fields=record.Fields[obj]
        if not fields then fields={};record.Fields[obj]=fields end
        local entry=fields[key]
        if not entry then entry={Original=copy(previous)};fields[key]=entry end
        entry.Applied=copy(value)
        local ok=pcall(function()obj[key]=value end)
        return ok and equal(get(obj,key),value)
    end
    local function restoreFields(record)
        local complete=true
        for obj,fields in pairs(record.Fields) do
            if not valid(obj) then record.Fields[obj]=nil else
                for key,entry in pairs(fields) do
                    if not equal(get(obj,key),entry.Applied) then fields[key]=nil else
                        local ok=pcall(function()obj[key]=entry.Original end)
                        if ok and equal(get(obj,key),entry.Original) then fields[key]=nil else complete=false end
                    end
                end
                if not next(fields) then record.Fields[obj]=nil end
            end
        end
        return complete
    end
    local collisionEnums
    local function enums()
        if collisionEnums then return collisionEnums end
        local ok,a,b,c=pcall(function()
            return import("ECollisionEnabled"),import("ECollisionChannel"),import("ECollisionResponse")
        end)
        if ok and a and b and c then collisionEnums={a,b,c};return collisionEnums end
    end
    local function ensureCollision(enemy)
        local mesh=get(enemy,"Mesh");local e=enums()
        if not valid(mesh) or not e then return end
        local channel=get(e[2],"ECC_GameTraceChannel6")
        local block=get(e[3],"ECR_Block")
        local disabled,query=get(e[1],"NoCollision"),get(e[1],"QueryOnly")
        local r=T.Collisions[mesh]
        if not r then r={};T.Collisions[mesh]=r end
        if r.Restoring then return end
        local state=call(mesh,"GetCollisionEnabled")
        if disabled~=nil and query~=nil and state==disabled and type(get(mesh,"SetCollisionEnabled"))=="function" then
            if not r.Enabled then r.Enabled={Original=state,Applied=query} end
            call(mesh,"SetCollisionEnabled",query)
        end
        local response=channel~=nil and call(mesh,"GetCollisionResponseToChannel",channel)
        if response~=nil and block~=nil and response~=block and type(get(mesh,"SetCollisionResponseToChannel"))=="function" then
            if not r.Response then r.Response={Original=response,Applied=block,Channel=channel} end
            call(mesh,"SetCollisionResponseToChannel",channel,block)
        end
    end
    local function restoreCollision(mesh,r)
        if not valid(mesh) then T.Collisions[mesh]=nil;return end
        if r.Enabled then
            if call(mesh,"GetCollisionEnabled")~=r.Enabled.Applied then r.Enabled=nil else
                call(mesh,"SetCollisionEnabled",r.Enabled.Original)
                if call(mesh,"GetCollisionEnabled")==r.Enabled.Original then r.Enabled=nil end
            end
        end
        if r.Response then
            if call(mesh,"GetCollisionResponseToChannel",r.Response.Channel)~=r.Response.Applied then r.Response=nil else
                call(mesh,"SetCollisionResponseToChannel",r.Response.Channel,r.Response.Original)
                if call(mesh,"GetCollisionResponseToChannel",r.Response.Channel)==r.Response.Original then r.Response=nil end
            end
        end
        if not r.Enabled and not r.Response then T.Collisions[mesh]=nil end
    end
    local function contextMatches()
        return valid(T.Player) and valid(T.Controller) and T.World~=nil
            and T.Player==g_masterahsanyt_ESPGetLocalCharacter()
            and T.Controller==g_masterahsanyt_ESPGetController() and T.World==g_masterahsanyt_ESPWorld()
    end
    local function owned(bullet,owner)
        if owner~=T.Player or not valid(bullet) then return false end
        local actual=get(bullet,"WeaponOwnerPawn")
        return actual==nil or actual==T.Player
    end
    function T.Steer(bullet,weapon,owner,newShot)
        if not enabled() or not contextMatches() or not owned(bullet,owner) then return false end
        local now=clock()
        if now>=T.ScanDue or not liveEnemy(T.Target) then T.Scan(now) end
        local r=T.Records[bullet]
        local enemy=r and r.Target or T.Target
        if not liveEnemy(enemy) then return false end
        local aim,from=position(enemy),vector(call(bullet,"K2_GetActorLocation"))
        if not aim or not from then return false end
        local dx,dy,dz=aim.X-from.X,aim.Y-from.Y,aim.Z-from.Z
        local distance=math.sqrt(dx*dx+dy*dy+dz*dz)
        local flight=distance/T.Speed
        local velocity=vector(call(enemy,"GetVelocity"))
        if velocity and finite(flight) and flight>0 and flight<=.5 then
            aim=g_masterahsanyt_ESPV3(aim.X+velocity.X*flight,aim.Y+velocity.Y*flight,aim.Z+velocity.Z*flight)
            dx,dy,dz=aim.X-from.X,aim.Y-from.Y,aim.Z-from.Z
            distance=math.sqrt(dx*dx+dy*dy+dz*dz)
        end
        if not finite(distance) or distance<=.0001 then return false end
        if not r then
            local count=0;for _ in pairs(T.Records) do count=count+1 end
            if count>=256 then fail("bullet_record_limit");return false end
            r={Target=enemy,Born=now,Fields={},Owner=owner};T.Records[bullet]=r
        elseif r.Restoring then return false end
        if newShot then r.Born=now end
        local dir=g_masterahsanyt_ESPV3(dx/distance,dy/distance,dz/distance)
        local accepted=write(r,bullet,"ShootDir",dir)
        write(r,bullet,"bLaunchWithGravity",false)
        write(r,bullet,"LaunchGravityScale",0)
        write(r,bullet,"MaxNoGravityRange",T.Speed)
        local pm=get(bullet,"PMComp")
        if valid(pm) then
            write(r,pm,"ProjectileGravityScale",0)
            write(r,pm,"MaxSpeed",T.Speed*2)
            write(r,pm,"InitialSpeed",T.Speed)
            local moved=write(r,pm,"Velocity",g_masterahsanyt_ESPV3(dir.X*T.Speed,dir.Y*T.Speed,dir.Z*T.Speed))
            accepted=moved or accepted
            write(r,pm,"HomingAccelerationMagnitude",0)
            write(r,pm,"bIsHomingProjectile",false)
        end
        if not enabled() then r.Restoring=true;restoreFields(r);return false end
        if not accepted then fail("projectile_direction_write_rejected");return false end
        if not T.Math then pcall(function()T.Math=import("KismetMathLibrary")end) end
        local makeRot=get(T.Math,"MakeRotFromX")
        if type(makeRot)=="function" then
            local ok,rotation=pcall(makeRot,dir)
            if ok and rotation then call(bullet,"K2_SetActorRotation",rotation,false) end
        end
        ensureCollision(enemy)
        T.Diagnostics.Steered=T.Diagnostics.Steered+1
        T.Status="steering_server_unverified"
        return true
    end
    local function bind(delegate,callback)
        local add=get(delegate,"Add")
        if type(add)~="function" then return false end
        local ok,result=pcall(add,delegate,callback)
        return ok and result~=false
    end
    local function onBulletEvent(binding,reset)
        local current=hub.Current
        if not current or binding.Retired or not binding.Owner then return end
        local r=current.Records[binding.Bullet]
        if reset then
            if r then
                r.Restoring=true
                if restoreFields(r) then current.Records[binding.Bullet]=nil else return end
            end
            -- The supplied dump reapplies on both native pool reset and launch.
            -- Rebase our journal after reset before applying the new direction.
            current.Steer(binding.Bullet,binding.Weapon,binding.Owner,true)
        else current.Steer(binding.Bullet,binding.Weapon,binding.Owner,true) end
    end
    local function bindBullet(bullet,weapon,owner)
        local r=hub.Bullets[bullet]
        if not r then r={Bullet=bullet};hub.Bullets[bullet]=r end
        r.Owner,r.Weapon=owner,weapon
        local function event(reset)
            local current=hub.Current
            if not current then return end
            local ok,why=pcall(onBulletEvent,r,reset)
            if not ok then callbackError(current,why) end
        end
        if not r.Launch then r.Launch=bind(get(bullet,"OnLaunchBullet"),function()event(false)end) end
        if not r.Reset then r.Reset=bind(get(bullet,"OnResetBullet"),function()event(true)end) end
    end
    function T.OnShoot(owner,weapon,bullet)
        if not enabled() or not contextMatches() or not owned(bullet,owner) then return false end
        T.Diagnostics.Shots=T.Diagnostics.Shots+1
        bindBullet(bullet,weapon,owner)
        return T.Steer(bullet,weapon,owner,true)
    end
    local function install()
        local character=T.Player
        local delegate=get(character,"OnCharacterShootBulletDelegate")
        local record=hub.Characters[character]
        if record and record.Delegate==delegate then return true end
        if not delegate then T.Status="shoot_delegate_unavailable";return false end
        local r={Delegate=delegate,Player=character,Live=true}
        local ok=bind(delegate,function(weapon,bullet)
            local current=hub.Current
            if not current or not r.Live then return end
            local worked,why=pcall(current.OnShoot,r.Player,weapon,bullet)
            if not worked then callbackError(current,why) end
        end)
        if not ok then T.Status="shoot_delegate_bind_failed";return false end
        if record then record.Live=false end
        hub.Characters[character]=r
        T.Diagnostics.HookInstalls=T.Diagnostics.HookInstalls+1
        return true
    end
    function T.Stop()
        if hub.Current==T then hub.Current=nil end
        T.Target=nil;T.Enabled=false
        for bullet,r in pairs(T.Records) do
            r.Restoring=true
            if not valid(bullet) or restoreFields(r) then T.Records[bullet]=nil end
        end
        for mesh,r in pairs(T.Collisions) do r.Restoring=true;restoreCollision(mesh,r) end
        T.World,T.Player,T.Controller=nil,nil,nil
        T.ScanDue=0;T.Due=clock()+.5
        T.Status=(next(T.Records) or next(T.Collisions)) and "restore_pending" or "inactive"
    end
    function T.Tick(now)
        now=finite(now) and now or clock()
        if T.Last and now<T.Last then T.ScanDue=0;T.Due=0;for _,r in pairs(T.Records) do r.Born=now end end
        T.Last=now
        if now<(T.Due or 0) then return end
        for bullet,r in pairs(T.Records) do
            if r.Restoring and (not valid(bullet) or restoreFields(r)) then T.Records[bullet]=nil end
        end
        for mesh,r in pairs(T.Collisions) do if r.Restoring then restoreCollision(mesh,r) end end
        if now>=(T.SweepDue or 0) then
            T.SweepDue=now+1
            for character,r in pairs(hub.Characters) do
                if not valid(character) then r.Live=false;hub.Characters[character]=nil end
            end
            for bullet,r in pairs(hub.Bullets) do
                if not valid(bullet) then r.Retired=true;hub.Bullets[bullet]=nil end
            end
        end
        if not enabled() then T.Stop();return end
        local world,player,pc=g_masterahsanyt_ESPWorld(),g_masterahsanyt_ESPGetLocalCharacter(),g_masterahsanyt_ESPGetController()
        if world==nil or not valid(player) or not valid(pc) then T.Stop();T.Status="waiting_context";return end
        if T.World~=world or T.Player~=player or T.Controller~=pc then T.Stop() end
        T.World,T.Player,T.Controller=world,player,pc
        T.Enabled=true;hub.Current=T
        T.Due=now+.05
        if not install() then return end
        if now>=T.ScanDue or not liveEnemy(T.Target) then T.Scan(now) end
        local inFlight,usedMeshes=false,{}
        for bullet,r in pairs(T.Records) do
            if not valid(bullet) then T.Records[bullet]=nil
            elseif r.Restoring or not owned(bullet,r.Owner) or now-r.Born>2 then
                r.Restoring=true;if restoreFields(r) then T.Records[bullet]=nil end
            elseif now-r.Born<=T.SteerSeconds and liveEnemy(r.Target) then
                T.Steer(bullet,nil,r.Owner,false);inFlight=true
                local mesh=get(r.Target,"Mesh");if mesh then usedMeshes[mesh]=true end
            end
        end
        for mesh,r in pairs(T.Collisions) do if not usedMeshes[mesh] then restoreCollision(mesh,r) end end
        if inFlight then T.Due=now+1/60 end
        if not T.Target then T.Status="waiting_target" elseif not inFlight then T.Status="ready" end
    end
    function T.NextInterval(now)
        return math.max(.001,(T.Due or now+.5)-now)
    end
    function T.GetDiagnosticText()
        return "BULLET TRACK "..T.Status.."\n"..tostring(T.Diagnostics.LastError or "server hit/damage unverified")
    end
end


-- Auto Headshot: native bone-category mapping from the supplied patch.
-- A local classification/rebuild call is not a server hit acknowledgement.
do
  local F=_G.LunarFeatures
  local R = {Version="Lunar.AutoHeadshot.Map.R1", Enabled=false,
    Stopped=false, Pending=false, Interval=1.0, Budget=4, MaxBones=256, Due=0, MaxWrites=64,
    Records={}, Retired={}, Queue={}, Cursor=1, RetireCursor=1,
    BoneCache=setmetatable({}, {__mode="k"}), Unsupported={},
    Stats={Pumps=0, Scans=0, Discovered=0, Changed=0, Rebuilds=0,
      Restored=0, Conflicts=0, Errors=0, Complete=0, BoneReads=0, DestroyedRecords=0}}
  F.AutoHeadshot=R
  local function read(o,k)
    if o==nil then return nil end
    local ok,v=pcall(function() return o[k] end)
    if ok then return v end
  end
  local function invoke(o,k,...)
    local f=read(o,k)
    if type(f)~="function" then return false,nil end
    local ok,value,extra=pcall(f,o,...)
    if ok and value==false then return false,"native method returned false" end
    return ok,value,extra
  end
  local function valid(o)
    if o==nil then return false end
    local ok,v=pcall(g_masterahsanyt_ESPValid,o);return ok and v==true
  end
  local function isWanted()
    return F.Settings.AutoHeadshotEnabled==true and not F.Token.Stopped and not _G._MOD_EXPIRED
  end
  local function unsupported(reason)
    R.Unsupported[reason]=(R.Unsupported[reason] or 0)+1
    R.LastUnsupported=reason
  end
  local function fault(where,why)
    R.Stats.Errors=R.Stats.Errors+1
    R.LastError=where..": "..tostring(why)
  end
  R.Priors={}
  for _,key in ipairs({"LunarAllBoneRuntime","LunarHeadshotRuntime"}) do
    local prior=rawget(_G,key)
    if prior and prior~=R then
      local cleanup=read(prior,"Cleanup")
      if type(cleanup)=="function" then
        local ok,result=pcall(cleanup,true)
        if not ok or result==false then R.Priors[#R.Priors+1]={Runtime=prior,Cleanup=cleanup} end
      else R.Priors[#R.Priors+1]={Runtime=prior};unsupported("prior cleanup API unavailable") end
    end
  end
  local function priorCleanup()
    for i=#R.Priors,1,-1 do
      local p=R.Priors[i]
      if type(p.Cleanup)=="function" then
        local ok,result=pcall(p.Cleanup,true)
        if ok and result~=false then table.remove(R.Priors,i) end
      end
    end
    return #R.Priors==0
  end
  local head,parts
  local function readyEnum()
    if head~=nil then return true end
    if parts==nil then
      local ok,value=pcall(import,"EAvatarDamagePosition")
      if ok then parts=value end
    end
    local value=read(parts,"BigHead")
    if type(value)=="number" and value==value then head=value;R.Head=head;return true end
    unsupported("BigHead enum unavailable");return false
  end
  readyEnum()
  local function world()return g_masterahsanyt_ESPWorld()end
  local function localPlayer()return g_masterahsanyt_ESPGetLocalCharacter()end
  local function enemy(actor,player)
    if not valid(actor) or not valid(player) or actor==player then return false end
    local a,b=g_masterahsanyt_ESPGetTeamID(actor),g_masterahsanyt_ESPGetTeamID(player)
    if a==nil or b==nil or tostring(a)==tostring(b) then return false end
    local frame=ESPShared.GetFrameRecord(actor)
    if not frame or not frame.Alive or frame.LifeState=="knocked" then return false end
    return not ESPShared.Events or not ESPShared.Events.Visible or ESPShared.Events.Visible(actor,frame)
  end
  -- Enumerate keys first: Get may return a default enum for an absent key.
  local function snapshot(map)
    local ok,keys=invoke(map,"GetKeys")
    if not ok or keys==nil then
      -- Older SLua maps expose native __pairs without GetKeys. Never guess
      -- absent entries from Get's default enum value.
      local result,count={},0
      local iterated,why=pcall(function()
        for key,value in pairs(map) do
          count=count+1
          if count>4096 or type(key)~="string" or key==""
            or type(value)~="number" or value~=value then
            error("native map iteration unavailable")
          end
          result[key]={Value=value}
        end
      end)
      if not iterated then return nil,why end
      return result
    end
    local got,n=invoke(keys,"Num")
    if not got or type(n)~="number" or n<0 or n>4096 or n%1~=0 then
      return nil,"map key count unavailable"
    end
    local result={}
    for i=0,n-1 do
      local found,key=invoke(keys,"Get",i)
      if not found or type(key)~="string" or key=="" then
        return nil,"map key unreadable"
      end
      local fetched,value=invoke(map,"Get",key)
      if not fetched then return nil,"map value unreadable" end
      result[key]={Value=value}
    end
    return result
  end
  local function bones(mesh,asset)
    local cached=R.BoneCache[mesh]
    if cached and cached.Asset==asset then return cached.Names end
    local ok,n=invoke(mesh,"GetNumBones")
    if not ok or type(n)~="number" or n%1~=0 or n<1 then
      return nil,"skeleton bone count unavailable"
    end
    if n>R.MaxBones then return nil,"skeleton exceeds bone cap" end
    local names,seen={},{}
    for i=0,n-1 do
      local got,name=invoke(mesh,"GetBoneName",i)
      R.Stats.BoneReads=R.Stats.BoneReads+1
      if not got or type(name)~="string" or name=="" or name=="None" or seen[name] then
        return nil,"complete skeleton names unavailable"
      end
      names[#names+1]=name;seen[name]=true
    end
    -- Cache only an entire successfully read skeleton.
    R.BoneCache[mesh]={Asset=asset,Names=names}
    R.Stats.Discovered=R.Stats.Discovered+#names
    return names
  end
  local function pose(actor)
    local ok,v=invoke(actor,"GetCharacterPoseType")
    if ok and v~=nil then return v end
  end
  local function rebuild(record)
    -- A replaced map/component no longer uses the retired map.
    if not valid(record.Actor) or not valid(record.Component)
      or read(record.Actor,"NewHitBodyPosMap")~=record.Map
      or read(record.Actor,"PartHitComponent")~=record.Component then return true end
    local p=pose(record.Actor)
    if p==nil then return false,"pose unavailable" end
    local ok,why=invoke(record.Component,"InitBodyBoneMap",p)
    if not ok then return false,why or "InitBodyBoneMap unavailable" end
    record.Pose=p;R.Stats.Rebuilds=R.Stats.Rebuilds+1
    return true
  end
  local function restore(record)
    if not valid(record.Actor) or read(record.Actor,"NewHitBodyPosMap")~=record.Map then
      for _,entry in pairs(record.Entries) do entry.Owned=false end
      R.Stats.DestroyedRecords=R.Stats.DestroyedRecords+1
      return true
    end
    local current,why=snapshot(record.Map)
    if not current then return false,why end
    local changed={}
    local complete=true
    for key,entry in pairs(record.Entries) do
      if entry.Owned then
        local value=current[key]
        if value and value.Value==head then
          if R.WritesLeft<=0 then complete=false;why=why or "write_budget_pending"
          else
            R.WritesLeft=R.WritesLeft-1
            local ok,reason
            if entry.Present then ok,reason=invoke(record.Map,"Add",key,entry.Value)
            else ok,reason=invoke(record.Map,"Remove",key) end
            -- Verify once for this batch, including a call that wrote then threw.
            changed[key]=entry
            if not ok then complete=false;why=reason end
          end
        else entry.Owned=false;R.Stats.Conflicts=R.Stats.Conflicts+1 end
      end
    end
    if next(changed) then
      local after,reason=snapshot(record.Map)
      if not after then return false,reason end
      for key,entry in pairs(changed) do
        local item=after[key]
        local restored=(entry.Present and item and item.Value==entry.Value) or (not entry.Present and not item)
        if restored then entry.Owned=false;R.Stats.Restored=R.Stats.Restored+1
        else complete=false;why=why or "restore read-back rejected" end
      end
    end
    for _,entry in pairs(record.Entries) do if entry.Owned then return false,why or "write_budget_pending" end end
    -- An exception may have occurred after a successful native write. All keys
    -- now match their originals, so rebuild rather than repeatedly rewriting.
    return rebuild(record)
  end
  local function retire(actor)
    local record=R.Records[actor]
    if record then
      R.Records[actor]=nil;record.Retired=true
      R.Retired[#R.Retired+1]=record
    end
  end
  local function retireAll()
    for actor in pairs(R.Records) do retire(actor) end
    R.Queue={};R.Cursor=1;R.BoneCache=setmetatable({}, {__mode="k"})
  end
  local function blocked(actor)
    for _,record in ipairs(R.Retired) do if record.Actor==actor then return true end end
    return false
  end
  local function eligibleRecord(actor,player)
    if not enemy(actor,player) then return false end
    local mesh=read(actor,"Mesh")
    local component=read(actor,"PartHitComponent")
    local map=read(actor,"NewHitBodyPosMap")
    if not valid(mesh) or not valid(component) or map==nil then
      return false,"mesh, skeleton or hit component unavailable"
    end
    local asset=read(mesh,"SkeletalMesh")
    if not valid(asset) then return false,"mesh, skeleton or hit component unavailable" end
    if type(read(map,"Add"))~="function" or type(read(map,"Remove"))~="function"
      or type(read(component,"InitBodyBoneMap"))~="function" then
      return false,"native mapping API unavailable"
    end
    return true,mesh,asset,component,map
  end
  local function apply(actor,player)
    local ready,mesh,asset,component,map=eligibleRecord(actor,player)
    if not ready then if mesh then unsupported(mesh) end;return end
    local record=R.Records[actor]
    local p=pose(actor)
    if p==nil then unsupported("pose unavailable");return end
    if record and record.Complete then
      local current,reason=snapshot(record.Map)
      if not current then fault("complete mapping audit",reason);return end
      for key,entry in pairs(record.Entries) do
        if not entry.External and (not current[key] or current[key].Value~=head) then
          entry.Owned=false;entry.External=true;record.Partial=true
          R.Stats.Conflicts=R.Stats.Conflicts+1
        end
      end
      if record.Pose~=p then
        local ok,why=rebuild(record)
        if not ok then fault("pose rebuild",why) end
      end
      return
    end
    if not record then
      local names,why=bones(mesh,asset)
      if not names then unsupported(why);return end
      local current,reason=snapshot(map)
      if not current then unsupported(reason);return end
      record={Actor=actor,Mesh=mesh,Asset=asset,Component=component,Map=map,
        Pose=p,Entries={},Names=names,Complete=false}
      for _,key in ipairs(names) do
        local item=current[key]
        record.Entries[key]={Present=item~=nil,Value=item and item.Value,
          Attempted=false,Owned=false,External=false}
      end
      -- Publish the complete original snapshot BEFORE the first mutation.
      R.Records[actor]=record
    end
    local current,why=snapshot(map)
    if not current then fault("mapping snapshot",why);return end
    for _,key in ipairs(record.Names) do
      local entry=record.Entries[key]
      if not entry.External and not (entry.Present and entry.Value==head) then
        local item=current[key]
        if entry.Attempted then
          local unchanged=(item~=nil)==entry.Present and (not item or item.Value==entry.Value)
          if entry.Failed and unchanged then
            -- Failed calls that never committed may retry from the SAME snapshot.
            entry.Attempted=false;entry.Owned=false
          elseif not item or item.Value~=head then
            entry.External=true;entry.Owned=false;R.Stats.Conflicts=R.Stats.Conflicts+1
          end
        end
        if not entry.Attempted and not entry.External and
          ((item~=nil)~=entry.Present or (item and item.Value~=entry.Value)) then
          entry.External=true;R.Stats.Conflicts=R.Stats.Conflicts+1
        elseif not entry.Attempted and not entry.External then
          -- A binding can mutate and then throw; ownership is recorded first.
          if not isWanted() then return end
          if R.WritesLeft<=0 then R.MoreWork=true;return end
          R.WritesLeft=R.WritesLeft-1
          entry.Attempted=true;entry.Owned=true
          local ok,err=invoke(map,"Add",key,head)
          if not isWanted() then
            entry.Owned=true
            if R.Records[actor]==record then retire(actor) else
              local queued=false
              for _,pending in ipairs(R.Retired) do if pending==record then queued=true;break end end
              if not queued then R.Retired[#R.Retired+1]=record end
            end
            return
          end
          if not ok then entry.Failed=true;fault("map Add",err);return end
          entry.Failed=false
          R.Stats.Changed=R.Stats.Changed+1
        end
      end
    end
    local checked,reason=snapshot(map)
    if not checked then fault("mapping read-back",reason);return end
    for key,entry in pairs(record.Entries) do
      if not entry.External and (not checked[key] or checked[key].Value~=head) then
        if entry.Present and entry.Value==head and not entry.Owned then
          entry.External=true;record.Partial=true;R.Stats.Conflicts=R.Stats.Conflicts+1
        else entry.Failed=true;fault("mapping read-back","map Add did not commit");return end
      end
      if entry.External then record.Partial=true end
    end
    local ok,err=rebuild(record)
    if not ok then fault("mapping rebuild",err);return end
    record.Complete=true;R.Stats.Complete=R.Stats.Complete+1
  end
  local function roster()
    R.Stats.Scans=R.Stats.Scans+1
    return ESPShared.GetFramePawns()
  end
  local function buildQueue(player)
    local source=roster()
    if source==nil then unsupported("pawn registry unavailable");return end
    local found,append={},{}
    local ok,why=pcall(function()
      local function visit(actor)
        if enemy(actor,player) and not found[actor] then found[actor]=true;append[#append+1]=actor end
      end
      local num,get=read(source,"Num"),read(source,"Get")
      if type(num)=="function" and type(get)=="function" then
        local n=num(source)
        assert(type(n)=="number" and n>=0 and n%1==0 and n<=4096,"invalid pawn array")
        for i=0,n-1 do visit(get(source,i)) end
      else for _,actor in pairs(source) do visit(actor) end end
    end)
    if not ok then fault("pawn registry iteration",why);return end
    -- Preserve round-robin position even if registry pairs order changes.
    local nextQueue={}
    local n=#R.Queue
    for offset=0,n-1 do
      local actor=R.Queue[(R.Cursor+offset-1)%n+1]
      if found[actor] then nextQueue[#nextQueue+1]=actor;found[actor]=nil end
    end
    for _,actor in ipairs(append) do
      if found[actor] then nextQueue[#nextQueue+1]=actor;found[actor]=nil end
    end
    R.Queue=nextQueue;R.Cursor=1
  end
  local function restoreJobs(limit)
    local used=0
    local attempts=math.min(limit,#R.Retired)
    while used<attempts and #R.Retired>0 do
      if R.RetireCursor>#R.Retired then R.RetireCursor=1 end
      local record=R.Retired[R.RetireCursor]
      local ok,why=restore(record);used=used+1
      if ok then table.remove(R.Retired,R.RetireCursor)
      else if why~="write_budget_pending" then fault("restore",why) end;R.RetireCursor=R.RetireCursor+1 end
    end
    return used
  end
  function R.Pump()
    if R.Stopped or not R.Enabled then return end
    R.Stats.Pumps=R.Stats.Pumps+1
    if not readyEnum() then R.Active=false;return end
    local player,w=localPlayer(),world()
    if player~=R.Player or w~=R.World then
      retireAll();R.Player=player;R.World=w
    end
    if not valid(player) or w==nil then
      retireAll();restoreJobs(R.Budget);R.Active=false;return
    end
    R.Active=true
    for actor,record in pairs(R.Records) do
      if not enemy(actor,player) or not valid(record.Mesh)
        or not valid(record.Asset) or not valid(record.Component)
        or read(actor,"Mesh")~=record.Mesh
        or read(record.Mesh,"SkeletalMesh")~=record.Asset
        or read(actor,"PartHitComponent")~=record.Component
        or read(actor,"NewHitBodyPosMap")~=record.Map then retire(actor) end
    end
    buildQueue(player)
    -- Restoration cannot monopolize every pass if a native map is unavailable.
    local used=restoreJobs(math.min(2,R.Budget))
    local n,visited=#R.Queue,0
    while n>0 and visited<n and used<R.Budget do
      if R.Cursor>n then R.Cursor=1 end
      local actor=R.Queue[R.Cursor];R.Cursor=R.Cursor+1;visited=visited+1
      local record=R.Records[actor]
      local currentPose=record and pose(actor)
      if not blocked(actor) then
        used=used+1;apply(actor,player)
      end
    end
    if used<R.Budget then restoreJobs(R.Budget-used) end
  end
  function R.RefreshMapping(actor)
    if not valid(actor) then return false,"invalid_actor" end
    local component=read(actor,"PartHitComponent")
    local p=pose(actor)
    if not valid(component) or p==nil then return false,"hit_mapping_api_unavailable" end
    return invoke(component,"InitBodyBoneMap",p)
  end
  function R.Cleanup(force)
    R.Stopped=true;R.Active=false;R.Enabled=false;if force then R.WritesLeft=math.huge elseif not R.InTick then R.WritesLeft=R.MaxWrites end
    retireAll()
    -- Shutdown has no next gameplay tick; attempt every owned record once.
    restoreJobs(force and #R.Retired or R.Budget)
    R.Status=#R.Retired>0 and "restore_pending" or "inactive"
    return #R.Retired==0 and priorCleanup()
  end
  R.Stop=function()return R.Cleanup(false)end
  local function update(now)
    now=tonumber(now) or F.Now()
    if R.Last and now<R.Last then R.Due=0 end
    R.Last=now
    if now<(R.Due or 0) then return end
    R.Due=now+R.Interval
    local wanted=F.Settings.AutoHeadshotEnabled==true and not F.Token.Stopped and not _G._MOD_EXPIRED
    if not wanted then
      R.Cleanup()
      if #R.Retired>0 or #R.Priors>0 then R.Due=now+.05 end
      return
    end
    if not priorCleanup() then R.Status="prior_cleanup_pending";R.Due=now+.5;return end
    R.Enabled=true;R.Stopped=false;R.MoreWork=false
    local ok,why=pcall(R.Pump)
    if not ok then fault("pump",why) end
    if not isWanted() then R.Cleanup();R.Due=now+(#R.Retired>0 and .05 or R.Interval);return end
    local count,partial,pending=0,0,0
    for _,r in pairs(R.Records) do
      count=count+1
      if r.Partial then partial=partial+1 end
      if not r.Complete then pending=pending+1 end
    end
    if R.Head==nil then R.Status="head_enum_unavailable"
    elseif not R.Active then R.Status="waiting_context"
    elseif #R.Retired>0 then R.Status="restore_pending"
    elseif pending>0 then R.Status="mapping_in_progress"
    elseif partial>0 then R.Status="partial_external_mapping"
    elseif count>0 then R.Status="native_mapping_rebuilt_server_unverified"
    else R.Status=R.LastUnsupported or "waiting_enemy" end
    if R.MoreWork or pending>0 or #R.Retired>0 then R.Due=now+.05 end
  end
  function R.Tick(now)
    if R.InTick then return end
    R.InTick=true;R.WritesLeft=R.MaxWrites
    local ok,why=pcall(update,now)
    R.InTick=false
    if not ok then fault("tick",why);R.Status="native_error";R.Due=F.Now()+R.Interval end
  end
  function R.NextInterval(now)return math.max(.001,(R.Due or now+R.Interval)-now)end
  function R.GetDiagnosticText()
    return "AUTO HEADSHOT "..tostring(R.Status or "inactive").."\n"..tostring(R.LastError or R.LastUnsupported or "server damage unverified")
  end
  _G.LunarAllBoneRuntime=R
  _G.MasterAllBoneHeadshotStatus=function()
    local s={version=R.Version,experimental=true,enabled=R.Enabled,
      active=R.Active==true,stopped=R.Stopped,pending=R.Pending,
      enum_ready=R.Head~=nil,server_damage_verified=false,
      pending_restore=#R.Retired,last_error=R.LastError,
      last_unsupported=R.LastUnsupported,actors=0,unsupported={}}
    for _ in pairs(R.Records) do s.actors=s.actors+1 end
    for k,v in pairs(R.Stats) do s[k]=v end
    for k,v in pairs(R.Unsupported) do s.unsupported[k]=v end
    return s
  end
  R.Due=0
end

-- All features share the existing ESP render runner. No new repeating timer.
do
    local F=_G.LunarFeatures
    local function checked(fn,area,...)
        local ok,err=pcall(fn,...)
        if not ok then F.Error(area,err) end
    end
    F.V1Due=0;F.AimDue=0;F.IpadDue=0;F.SaveDue=0
    F.Pump=function(now)
        F.TimerClock=g_masterahsanyt_ShotESP.TimerClock
        now=now or F.Now()
        if F.V1 and F.V1.Cleanup then F.V1.Cleanup.Pump(now) end
        if F.Dirty and now>=F.SaveDue then checked(F.Save,"Settings.Save");F.SaveDue=now+0.5 end
        local world=g_masterahsanyt_ESPWorld()
        local pc=g_masterahsanyt_ESPGetController()
        local pawn=g_masterahsanyt_ESPGetLocalCharacter()
        if world~=F.LastWorld or pc~=F.LastPC or pawn~=F.LastPawn then
            checked(F.V1.Reset,"V1.Reset")
            checked(F.Wall.Stop,"Wall.Reset")
            checked(F.Aim2.Stop,"Aim2.Reset")
            checked(F.Mortar.Stop,"Mortar.Reset")
            checked(F.Magic.Stop,"Magic.Reset")
            checked(F.BulletTrack.Stop,"BulletTrack.Reset")
            checked(F.AutoHeadshot.Stop,"AutoHeadshot.Reset")
            checked(F.CircleHUD.Stop,"Circle.Reset")
            F.Wall.ConsoleWorld=nil
            _G.AimTouchVisCache={}
            _G.XthrlenState.offPitch=0;_G.XthrlenState.offYaw=0
            F.AimLastClock=nil
            F.V1Due=0;F.AimDue=0;F.IpadDue=0
            F.LastWorld,F.LastPC,F.LastPawn=world,pc,pawn
        end
        if F.V1.State.Canvas and not g_masterahsanyt_ESPValid(F.V1.State.Canvas) then checked(F.V1.Reset,"V1.CanvasReset");F.V1Due=0 end
        if not g_masterahsanyt_ESPValid(pc) or not g_masterahsanyt_ESPValid(pawn) then
            checked(F.Magic.Stop,"Magic.NoPlayer")
            checked(F.BulletTrack.Stop,"BulletTrack.NoPlayer")
            checked(F.AutoHeadshot.Stop,"AutoHeadshot.NoPlayer")
            checked(F.CircleHUD.Stop,"Circle.NoPlayer")
            if F.Aim2.Player or next(F.Aim2.Records) then checked(F.Aim2.Stop,"Aim2.NoPlayer") end
            if F.Mortar.Player then checked(F.Mortar.Stop,"Mortar.NoPlayer") end
            if not F.V1Disabled then checked(F.V1.Reset,"V1.NoPlayer") end
            F.V1Disabled=true
            return
        end
        checked(F.CircleHUD.Tick,"Circle.Update",now)
        local o=_G.g_Botmater_ESPOptions
        local detail=o.Name or o.Line or o.Box or o.Health or o.Distance or o.Skeleton
        local active=detail or o.EnemyCounter
        if not active then
            if not F.V1Disabled then checked(F.V1.Reset,"V1.Disable") end
            F.V1Disabled=true
        elseif now>=F.V1Due-0.000001 or (F.V1LastClock and now<F.V1LastClock) then
            F.V1Disabled=false
            checked(F.V1.Tick,"V1.Render")
            F.V1LastClock=now
            local interval=detail and (tonumber(_G.g_Botmater_MasterShotESP.UpdateInterval) or 1/60) or 0.05
            if interval~=interval or interval<=0 or math.abs(interval)==math.huge then interval=1/60 end
            F.V1Due=now+math.max(.001,interval)
        end
        if F.Settings.Aim2Enabled and (now>=F.Aim2.Due-0.000001 or (F.Aim2.LastTime and now<F.Aim2.LastTime)) then
            checked(F.Aim2.Tick,"Aim2.Tick")
        elseif not F.Settings.Aim2Enabled and next(F.Aim2.Records) and now>=(F.Aim2RestoreDue or 0) then
            checked(F.Aim2.Stop,"Aim2.Restore")
            F.Aim2RestoreDue=now+0.5
        end
        if F.Settings.MortarEnabled and (now>=F.Mortar.Due-0.000001 or (F.Mortar.LastTime and now<F.Mortar.LastTime)) then checked(F.Mortar.Tick,"Mortar.Tick") end

        if F.Settings.AimEnabled then
            if now>=F.AimDue-0.000001 or (F.AimLastTick and now<F.AimLastTick) then
                checked(F.Aim.Tick,"Aim.Render")
                F.AimLastTick=now
                F.AimDue=now+((pawn and pawn.bIsWeaponFiring) and 0.011 or 0.05)
                if not (pawn and pawn.bIsWeaponFiring) then F.AimLastClock=nil end
            end
        end
        -- Evaluate the shared circle after this callback's aim rotation updates.
        checked(F.Magic.Tick,"Magic.Update",now)
        checked(F.BulletTrack.Tick,"BulletTrack.Update",now)
        checked(F.AutoHeadshot.Tick,"AutoHeadshot.Update",now)
        if F.Settings.WallEnabled then checked(F.Wall.Tick,"Wall.Tick",now,pawn,pc) end
        if _G.LexusConfig.IpadView and now>=F.IpadDue then
            checked(g_masterahsanyt_ApplyiPadView,"Ipad")
            F.IpadDue=now+0.5
        end
        if F.Dirty and now>=F.SaveDue then checked(F.Save,"Settings.Save");F.SaveDue=now+0.5 end
    end
    F.NextInterval=function(now)
        if not F.LastPC or not F.LastPawn then return 0.50 end
        local nextDelay=0.50
        local function due(deadline) nextDelay=math.min(nextDelay,math.max(0.001,(deadline or now)-now)) end
        local o=_G.g_Botmater_ESPOptions
        if o.Name or o.Line or o.Box or o.Health or o.Distance or o.Skeleton or o.EnemyCounter then due(F.V1Due) end
        if F.Settings.AimEnabled then due(F.AimDue) end
        if F.Settings.Aim2Enabled then nextDelay=math.min(nextDelay,F.Aim2.NextInterval(now))
        elseif next(F.Aim2.Records) then due(F.Aim2RestoreDue) end
        nextDelay=math.min(nextDelay,F.CircleHUD.NextInterval(now),F.Magic.NextInterval(now),F.BulletTrack.NextInterval(now),F.AutoHeadshot.NextInterval(now))
        if F.Settings.MortarEnabled then nextDelay=math.min(nextDelay,F.Mortar.NextInterval(now)) end
        if F.Settings.WallEnabled then due(F.Wall.LastTick+0.30);due(F.Wall.LastCleanup+F.Wall.CleanupInterval) end
        if _G.LexusConfig.IpadView then due(F.IpadDue) end
        if F.Dirty then due(F.SaveDue) end
        return nextDelay
    end
    F.Wake=function()
        if F.Token.Stopped then return end
        F.V1Due=0;F.AimDue=0
        if F.Aim2 then F.Aim2.Due=0 end
        if F.Mortar then F.Mortar.Due=0 end
        if F.Magic then F.Magic.Due=0 end
        if F.BulletTrack then F.BulletTrack.Due=0 end
        if F.AutoHeadshot then F.AutoHeadshot.Due=0 end
        if F.CircleHUD then F.CircleHUD.Request() end
        F.Wall.LastTick=-999
        local due=g_masterahsanyt_ESPRunnerToken.Due
        if not due or due-g_masterahsanyt_ESPNow()>0.002 then g_masterahsanyt_ESPSchedule(0.001) end
    end
end


-- Settings maintenance uses the working reference's native timer fallbacks.
local g_masterahsanyt_FastRunnerToken = {}
local previousSettingsRunner = _G.__MasterShotFastRunner
if type(previousSettingsRunner) == "table" and previousSettingsRunner.Timer and previousSettingsRunner.Owner then
    pcall(function() previousSettingsRunner.Owner:RemoveGameTimer(previousSettingsRunner.Timer) end)
end
_G.__MasterShotFastRunner = g_masterahsanyt_FastRunnerToken
local function g_masterahsanyt_FastTick()
    if _G.__MasterShotFastRunner ~= g_masterahsanyt_FastRunnerToken then return end
    g_masterahsanyt_EnsureHackMenu()
    local render=_G.__MasterShotESPRunner
    if not render or not render.Due then pcall(g_masterahsanyt_ApplyiPadView) end
end
do
    local token = g_masterahsanyt_FastRunnerToken
    local function member(object, key)
        if object == nil then return nil end
        local ok, value = pcall(function() return object[key] end)
        if ok then return value end
    end
    local function valid(object)
        if object == nil then return false end
        if slua and type(slua.isValid) == "function" then
            local ok, value = pcall(slua.isValid, object)
            return ok and value == true
        end
        return false
    end
    local function timerOwnerReady(owner)
        return owner ~= nil and (owner == Game or valid(owner) or valid(member(owner, "Object")))
    end
    local function callback()
        if _G.__MasterShotFastRunner ~= token then
            if token.Timer and token.Owner then pcall(function() token.Owner:RemoveGameTimer(token.Timer) end) end
            token.Timer = nil
            return
        end
        g_masterahsanyt_FastTick()
        g_masterahsanyt_StartSettingsMaintenance()
    end
    g_masterahsanyt_StartSettingsMaintenance = function(owner)
        if _G.__MasterShotFastRunner ~= token then return false end
        if token.Pending then return true end
        if token.Timer and (token.Provider == "ticker" or timerOwnerReady(token.Owner)) then return true end
        if token.Timer and token.Owner then pcall(function() token.Owner:RemoveGameTimer(token.Timer) end) end
        token.Timer, token.Owner, token.Provider = nil, nil, nil

        local candidates = {}
        local function add(candidate, kind)
            if not timerOwnerReady(candidate) or type(member(candidate, "AddGameTimer")) ~= "function" then return end
            for _, entry in ipairs(candidates) do if entry.Object == candidate then return end end
            candidates[#candidates + 1] = {Object = candidate, Kind = kind}
        end
        local pc
        pcall(function() if GameplayData.GetPlayerController then pc = GameplayData.GetPlayerController() end end)
        if not valid(pc) then pcall(function() if slua_GameFrontendHUD then pc = slua_GameFrontendHUD:GetPlayerController() end end) end
        add(pc, "controller")
        add(owner, "character")
        add(Game, "game")
        for _, entry in ipairs(candidates) do
            local ok, timer = pcall(function() return entry.Object:AddGameTimer(1.0, true, callback) end)
            if ok and timer then
                token.Timer, token.Owner, token.Provider = timer, entry.Object, entry.Kind
                token.LastError = nil
                g_masterahsanyt_FastTick()
                return true
            end
        end
        local okTicker, ticker = pcall(require, "common.time_ticker")
        if okTicker and ticker then
            if type(ticker.AddTimer) == "function" then
                local ok, timer = pcall(ticker.AddTimer, 1.0, true, callback)
                if ok and timer then
                    token.Timer, token.Owner, token.Provider = timer, ticker, "ticker"
                    token.LastError = nil
                    return true
                end
            end
            if type(ticker.AddTimerOnce) == "function" then
                token.Pending, token.Provider = true, "ticker_once"
                local ok, accepted = pcall(ticker.AddTimerOnce, 1.0, function()
                    token.Pending = false
                    callback()
                end)
                if ok and accepted ~= false then token.LastError = nil; return true end
                token.Pending, token.Provider = false, nil
                token.LastError = tostring(accepted)
            else token.LastError = "SETTINGS_TIMER_API_UNAVAILABLE" end
        else
            if package and package.loaded and type(package.loaded["common.time_ticker"]) ~= "table" then
                package.loaded["common.time_ticker"] = nil
            end
            token.LastError = tostring(ticker)
        end
        return false
    end
end


g_masterahsanyt_EnsureHackMenu()
g_masterahsanyt_FastTick()
g_masterahsanyt_StartSettingsMaintenance()
g_masterahsanyt_ShotESP.Running=true
g_masterahsanyt_ESPTick()
end

-- A standalone entry has no native class export. Return its feature runtime.
_G.LunarOptionalStartupError = nil
local ok, startError = pcall(startBaselineHacks)
if not ok then
    local message = tostring(startError)
    _G.LunarOptionalStartupError = message
    local features = _G.LunarFeatures
    if type(features) == "table" and type(features.Error) == "function" then
        pcall(features.Error, "Startup", message)
    end
    return nil, message
end
return _G.LunarFeatures
