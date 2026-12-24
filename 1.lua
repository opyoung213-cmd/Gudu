local BRPlayerCharacterBase = {
  ServerRPC = {},
  ClientRPC = {},
  MulticastRPC = {},
  LuaEventContainer = {}
}
BRPlayerCharacterBase.ServerRPC.ServerRPC_NearDeathGiveupRescue = {
  Reliable = true,
  Params = {}
}
BRPlayerCharacterBase.ServerRPC.ServerRPC_CarryDeadBox = {
  Reliable = true,
  Params = {
    UEnums.EPropertyClass.Object
  }
}
BRPlayerCharacterBase.ServerRPC.RPC_Server_GmPlayAction = {
  Reliable = true,
  Params = {
    UEnums.EPropertyClass.Int
  }
}
BRPlayerCharacterBase.MulticastRPC.MulticastRPC_GmPlayAction = {
  Reliable = true,
  Params = {
    UEnums.EPropertyClass.Int
  }
}
BRPlayerCharacterBase.ClientRPC.RPC_Client_SetShouldCheckPassWall = {
  Reliable = true,
  Params = {
    UEnums.EPropertyClass.Bool
  }
}
local ENetRole = import("ENetRole")
local EPawnState = import("EPawnState")
local ESpecialMovementType = import("ESpecialMovementType")
local ESpiderSwingMoveState = import("ESpiderSwingMoveState")
local ESurviveWeaponPropSlot = import("ESurviveWeaponPropSlot")
local EParachuteState = import("EParachuteState")
local EMovementMode = import("EMovementMode")
local EStateType = import("EStateType")
local ESTEPoseState = import("ESTEPoseState")
local EGameModeType = import("EGameModeType")
local STExtraGameStateBase = import("STExtraGameStateBase")
local UKismetSystemLibrary = import("KismetSystemLibrary")
local USTExtraBlueprintFunctionLibrary = import("STExtraBlueprintFunctionLibrary")
local GameplayData = require("GameLua.GameCore.Data.GameplayData")
local GamePlayTools = require("GameLua.Mod.BaseMod.Common.GamePlayTools")
local MatchModeIds = require("GameLua.Mod.BaseMod.GamePlay.Config.MatchModeIdsConfig")

function BRPlayerCharacterBase:ctor()
end

function BRPlayerCharacterBase:_PostConstruct()
  BRPlayerCharacterBase.__super._PostConstruct(self)
  self:InitAddSpecialMoveInfo()
  self.bCanNearDeathGiveup = true
  print(bWriteLog and "BRPlayerCharacterBase:_PostConstruct bCanNearDeathGiveup true")
end

function BRPlayerCharacterBase:ReceiveBeginPlay()
  BRPlayerCharacterBase.__super.ReceiveBeginPlay(self)
  self:AddControlEvent(self, "MovementModeChangedDelegate", self.HandleOnMovementModeChangedNew, self)
  if self:HasAuthority() and self:CheckAddCheckFallingDistanceComponent() then
    local CheckFallingDistanceComponent_C = import("CheckFallingDistanceComponent")
    if slua.isValid(CheckFallingDistanceComponent_C) and not slua.isValid(self:GetComponentByClass(CheckFallingDistanceComponent_C)) then
      print(bWriteLog and "BRPlayerCharacterBase:ReceiveBeginPlay Add CheckFallingDistanceComponent")
      Game:AddComponent(CheckFallingDistanceComponent_C, self, "CheckFallingDistanceComponent")
    end
  end
  if slua.isValid(self.STCharacterMovement) then
    self.STCharacterMovement.bPositiveBlowUp = true
  end
  if self.Role == ENetRole.ROLE_AutonomousProxy then
    self:AddControlEvent(self, "OnPawnStateDisabled", self.OnPawnStateChange, self)
    self:AddControlEvent(self, "OnPawnStateEnabled", self.OnPawnStateChange, self)
    self:AddControlEventConditionOnly(self, "OnAttrChangeEventDelegate", {
      AttrName = {
        "bCanSelfRescue"
      }
    }, self.CharacterAttrChangeEvent, self)
  end
  if Client then
    printf(bWriteLog and "BRPlayerCharacterBase:ReceiveBeginPlay, PlayerKey:%u ", self.PlayerKey)
    GameplayData.AddCharacter(self.Object)
  else
    self:AddCommonEventWithConditions(EVENTTYPE_INGAME_NORMAL, EVENTID_GAME_MODE_STATE_CHANGE, {
      [1] = "FinishedState"
    }, self.HandleFinishedState, self)
  end
end

function BRPlayerCharacterBase:CharacterAttrChangeEvent(uPawn, AttrName, AttrVal)
  BRPlayerCharacterBase.__super.CharacterAttrChangeEvent(self, uPawn, AttrName, AttrVal)
  if self.Object ~= uPawn then
    return
  end
  if self.Role == ENetRole.ROLE_AutonomousProxy and AttrName == "bCanSelfRescue" then
    local uPlayerController = self:GetPlayerControllerSafety()
    if slua.isValid(uPlayerController) then
      uPlayerController:BroadcastUIMessage("UIMsg_CanSelfRescue", 0, "", "")
    end
  end
end

function BRPlayerCharacterBase:OnPawnStateChange(PawnState)
  print("BRPlayerCharacterBase:OnPawnStateChange:", PawnState)
  if PawnState == EPawnState.SwitchPP then
    local uPlayerController = self:GetPlayerControllerSafety()
    if slua.isValid(uPlayerController) then
      uPlayerController:BroadcastUIMessage("UIMsg_FPPModeChange", 0, "", "")
    end
  end
end

function BRPlayerCharacterBase:HandleFinishedState()
  print(bWriteLog and "BRPlayerCharacterBase:HandleFinishedState", self.STCharacterMovement)
  if slua.isValid(self.STCharacterMovement) and self.STCharacterMovement.SetDynamicSimpleQueryConfigDisable then
    local EDynamicSimpleQueryConfigDisableMask = import("EDynamicSimpleQueryConfigDisableMask")
    self.STCharacterMovement:SetDynamicSimpleQueryConfigDisable(EDynamicSimpleQueryConfigDisableMask.Bit0, true)
  end
end

function BRPlayerCharacterBase:CheckAddCheckFallingDistanceComponent()
  if CGameMode and CGameMode.GameModeType and CGameState and CGameState.GameModeID then
    local GameModeType = CGameMode.GameModeType
    local GameModeID = tonumber(CGameState.GameModeID)
    local bModeTypeSatisfy = GameModeType == EGameModeType.ETypicalGameMode or GameModeType == EGameModeType.EFourInOneGameMode or GameModeType == EGameModeType.EHeavyWeaponGameMode
    local bModeIDSatisfy = not MatchModeIds[GameModeID]
    print(bWriteLog and bWriteLog and "BRPlayerCharacterBase:CheckAddCheckFallingDistanceComponent:", GameModeType, GameModeID, bModeTypeSatisfy, bModeIDSatisfy)
    return bModeTypeSatisfy and bModeIDSatisfy
  end
  return false
end

function BRPlayerCharacterBase:LuaHandleParachuteStateChanged(LastParachuteState, NewParachuteState)
  BRPlayerCharacterBase.__super.LuaHandleParachuteStateChanged(self, LastParachuteState, NewParachuteState)
  if not Client then
    local uCurrentPlayerControl = self:GetPlayerControllerSafety()
    if slua.isValid(uCurrentPlayerControl) and uCurrentPlayerControl.CheckParachuteOpenFeature then
      if NewParachuteState == EParachuteState.PS_Opening then
        if uCurrentPlayerControl.CheckParachuteOpenFeature.SatrtCheckShowParachuteCloseUI then
          uCurrentPlayerControl.CheckParachuteOpenFeature:SatrtCheckShowParachuteCloseUI()
        end
      elseif NewParachuteState == EParachuteState.PS_None then
        if uCurrentPlayerControl.CheckParachuteOpenFeature.RecoverParachuteOpenParam then
          uCurrentPlayerControl.CheckParachuteOpenFeature:RecoverParachuteOpenParam()
        end
        if uCurrentPlayerControl.CheckParachuteOpenFeature.ClearTimerAndState then
          uCurrentPlayerControl.CheckParachuteOpenFeature:ClearTimerAndState()
        end
      end
    end
  end
end

function BRPlayerCharacterBase:OnLanded()
  printf("BRPlayerCharacterBase:OnLanded PlayerKey:%d", self.PlayerKey)
  if self.HandleOnLanded then
    self:HandleOnLanded(-1)
  end
  if not Client then
    local uCurrentPlayerControl = self:GetPlayerControllerSafety()
    if slua.isValid(uCurrentPlayerControl) and uCurrentPlayerControl.CheckParachuteOpenFeature then
      if uCurrentPlayerControl.CheckParachuteOpenFeature.ClearTimerAndState then
        uCurrentPlayerControl.CheckParachuteOpenFeature:ClearTimerAndState()
      end
      if uCurrentPlayerControl.CheckParachuteOpenFeature.ResetCheckShowUI then
        uCurrentPlayerControl.CheckParachuteOpenFeature:ResetCheckShowUI()
      end
    end
  end
end

function BRPlayerCharacterBase:ReceiveEndPlay(EndPlayReason)
  BRPlayerCharacterBase.__super.ReceiveEndPlay(self, EndPlayReason)
  if Client then
    GameplayData.RemoveCharacter(self.Object)
  end
end

function BRPlayerCharacterBase:IsWarGameMode()
  local uGameState = GameplayData:GetGameState()
  if slua.isValid(uGameState) and Game:IsClassOf(uGameState, STExtraGameStateBase) then
    return uGameState.GameModeType == EGameModeType.EWarGameMode
  else
    return false
  end
end

function BRPlayerCharacterBase:BPOnRecycled()
  print(bWriteLog and string.format("%s BPOnRecycled()", Game:GetPlainName(self.Object)))
  if Client then
    self:ResetMeshRelativeLocationAndRotation()
  end
end

function BRPlayerCharacterBase:BPOnRespawned()
  print(bWriteLog and string.format("%s BPOnRespawned()", Game:GetPlainName(self.Object)))
  if Client then
    self:ResetMeshRelativeLocationAndRotation()
  end
end

function BRPlayerCharacterBase:ReceiveOnRecycle()
  print(bWriteLog and string.format("%s IReusable:ReceiveOnRecycle()", Game:GetPlainName(self.Object)))
  if Client then
    self:ResetMeshRelativeLocationAndRotation()
    GameplayData.RemoveCharacter(self.Object)
  end
end

function BRPlayerCharacterBase:ReceiveOnSpawn()
  print(bWriteLog and string.format("%s IReusable:ReceiveOnSpawn()", Game:GetPlainName(self.Object)))
  if Client then
    self:ResetMeshRelativeLocationAndRotation()
    GameplayData.AddCharacter(self.Object)
  end
end

function BRPlayerCharacterBase:ResetMeshRelativeLocationAndRotation()
  if Game:IsValid(self.Object) and Game:IsValid(self.Mesh) then
    local uDefaultMeshRot = FRotator(0, -90, 0)
    local uDefaultMeshRelativeLoc = FVector(0, 0, 0)
    if self.Mesh.K2_SetRelativeRotation then
      self.Mesh:K2_SetRelativeRotation(uDefaultMeshRot, false, nil, false)
    end
    self:CacheInitialMeshOffset(uDefaultMeshRelativeLoc, uDefaultMeshRot)
    local vRelativeRot = self.Mesh.RelativeRotation
    local vBaseRotationOffset = self.BaseRotationOffset
    local vBaseRotation = Game:QuatToRotator(vBaseRotationOffset)
    print(bWriteLog and bWriteLog and string.format("%s ResetMeshRelativeLocationAndRotation() Mesh.RelativeRotation: %s %s %s   Pawn.BaseRotationOffset:%s %s %s ", Game:GetPlainName(self.Object), tostring(vRelativeRot.Pitch), tostring(vRelativeRot.Yaw), tostring(vRelativeRot.Roll), tostring(vBaseRotation.Pitch), tostring(vBaseRotation.Yaw), tostring(vBaseRotation.Roll)))
  end
end

function BRPlayerCharacterBase:HandleOnMovementModeChangedNew()
  print(bWriteLog and "BRPlayerCharacterBase:HandleOnMovementModeChanged11")
  if Game:IsValid(self.STCharacterMovement) and self.STCharacterMovement.MovementMode == EMovementMode.MOVE_Swimming and self:CheckBaseIsMoveable() then
    print(bWriteLog and "BRPlayerCharacterBase:HandleOnMovementModeChanged22")
    self.CharacterMovement:SetBase(nil, "", true)
  end
  if self.Role == ENetRole.ROLE_AutonomousProxy and Game:IsValid(self.STCharacterMovement) and self.STCharacterMovement.MovementMode == EMovementMode.MOVE_Walking and UIManager.UI_Config_InGame.ParachuteOpenUI then
    print(bWriteLog and "BRPlayerCharacterBase:HandleOnMovementModeChangedNew CloseUI")
    UIManager.CloseUI(UIManager.UI_Config_InGame.ParachuteOpenUI)
  end
end

function BRPlayerCharacterBase:BPOnMissPlayerDamageRecord()
end

function BRPlayerCharacterBase:PreAttachedToVehicle()
  local IsDS = UKismetSystemLibrary.IsDedicatedServer(self)
  if not IsDS then
    return
  end
  local MainPlayerController = self:GetPlayerControllerSafety()
  if not slua.isValid(MainPlayerController) then
    return
  end
  local CharacterAvatarComp2_BP = self.CharacterAvatarComp2_BP
  if not slua.isValid(CharacterAvatarComp2_BP) then
    return
  end
  local CommerAvatarDataUtil = require("GameLua.Activity.Commercialize.GamePlay.CommerAvatarDataUtil")
  local changedVehicleId = CommerAvatarDataUtil:ChangeVehicleSkinByClothes(MainPlayerController, CharacterAvatarComp2_BP)
  local ESTExtraVehicleShapeType = import("ESTExtraVehicleShapeType")
  if changedVehicleId then
    local UAvatarUtils = import("AvatarUtils")
    if UAvatarUtils.GetVehicleShapeBySkinID(changedVehicleId) == ESTExtraVehicleShapeType.VST_Horse then
      local uCurPlayerState = self:GetPlayerStateSafety()
      if slua.isValid(uCurPlayerState) then
        print(bWriteLog and "  BRPlayerCharacterBase:PreAttachedToVehicle. changedVehicleId: " .. tostring(changedVehicleId))
        uCurPlayerState:AddGeneralCount(468, 1, false)
      end
    end
  end
end

function BRPlayerCharacterBase:ParachuteJump()
  local uPlayerController = self:GetControllerSafety()
  if slua.isValid(uPlayerController) then
    if not self:GetEnsure() then
      if uPlayerController:GetCurrentStateType() ~= EStateType.State_ParachuteJump and uPlayerController:GetCurrentStateType() ~= EStateType.State_ParachuteOpen then
        self:SwitchPoseState(ESTEPoseState.Stand, true, true, true, false)
        uPlayerController:ReInitParachuteItem()
        uPlayerController:ServerChangeStatePC(EStateType.State_ParachuteJump)
      end
      print(bWriteLog and "BRPlayerCharacterBase:ParachuteJump over")
    else
      EventSystem:postEvent(EVENTTYPE_INGAME_NORMAL, EVENTID_AI_CALL_PARACHUTE_JUMP, self.Object)
      print(bWriteLog and "BRPlayerCharacterBase:ParachuteJump AI JUMP over, Loc=", tostring(self:K2_GetActorLocation():ToString()))
    end
  end
end

function BRPlayerCharacterBase:OnMovementBaseChangedEvent(uCharacter, uNewMovementBase, uOldMovementBase)
  if uCharacter ~= self.Object then
    return
  end
  print(bWriteLog and string.format("BRPlayerCharacterBase:OnMovementBaseChangedEvent %s, Base: %s -> %s", uCharacter, uOldMovementBase, uNewMovementBase))
  local MedievalCrane = self:GetMedievalCraneFromBase(uNewMovementBase)
  if MedievalCrane and MedievalCrane.AddCharacter then
    MedievalCrane:AddCharacter(self.Object)
  else
    MedievalCrane = self:GetMedievalCraneFromBase(uOldMovementBase)
    if MedievalCrane and MedievalCrane.RemoveCharacter then
      MedievalCrane:RemoveCharacter(self.Object)
    end
  end
end

function BRPlayerCharacterBase:GetMedievalCraneFromBase(Base)
  if not slua.isValid(Base) or not Base.GetOwner then
    return
  end
  local Lifter = Base:GetOwner()
  if not slua.isValid(Lifter) then
    return
  end
  if not Lifter.AddCharacter then
    return
  end
  return Lifter
end

function BRPlayerCharacterBase:CheckForbidFlaregun()
  local uPlayerState = self:GetPlayerStateSafety()
  if not slua.isValid(uPlayerState) then
    return false
  end
  if uPlayerState.CanUseFlaregun == false and self:IsLocallyControlled() then
    local uPlayerController = self:GetPlayerControllerSafety()
    if slua.isValid(uPlayerController) then
      uPlayerController:DisplayGameTipWithMsgID(48532)
    end
  end
  return not uPlayerState.CanUseFlaregun
end

function BRPlayerCharacterBase:ServerRPC_NearDeathGiveupRescue()
  self:HandleNearDeathGiveupRescue()
end

function BRPlayerCharacterBase:HandleNearDeathGiveupRescue()
  local uNearDeathComp = self.NearDeatchComponent
  if self:IsNearDeath() and slua.isValid(uNearDeathComp) and self.bCanNearDeathGiveup == true then
    local uPlayerState = self:GetPlayerStateSafety()
    if slua.isValid(uPlayerState) then
      uPlayerState:AddGeneralCount(1613, 1, false)
    end
    uNearDeathComp:TriggerGotoDieExplictly(self.Object)
  end
end

function BRPlayerCharacterBase:RPC_Server_GmPlayAction(actionId)
  log(bWriteLog and "  BRPlayerCharacterBase:RPC_Server_GmPlayAction.  actionId: " .. tostring(actionId))
  if USTExtraBlueprintFunctionLibrary.IsDevelopment() then
    log(bWriteLog and "  BRPlayerCharacterBase:RPC_Server_GmPlayAction. IsDevelopment actionId: " .. tostring(actionId))
    self:MulticastRPC_GmPlayAction(actionId)
  end
end

function BRPlayerCharacterBase:MulticastRPC_GmPlayAction(actionId)
  if not Client then
    return
  end
  log(bWriteLog and "  BRPlayerCharacterBase:MulticastRPC_GmPlayAction.  actionId: " .. tostring(actionId))
  local uPlayEmoteComp = self:GetPlayEmoteComponent()
  if not slua.isValid(uPlayEmoteComp) then
    return
  end
  local LogFilter = require("common.log_filter")
  LogFilter.SetLogTreeEnable(true)
  local animCfg = CDataTable.GetTableData("EmoteBPTable", actionId)
  if not animCfg then
    return
  end
  local handlePath = animCfg.Path
  local EmoteHandleAsset = slua.loadObject(handlePath)
  local assetsArray = slua.Array(UEnums.EPropertyClass.Struct, import("/Script/CoreUObject.SoftObjectPath"))
  local handle = EmoteHandleAsset()
  uPlayEmoteComp:OnLoadEmoteAssetBegin(handle, actionId, assetsArray, "")
  log(bWriteLog and "  BRPlayerCharacterBase:MulticastRPC_GmPlayAction. assetsArray:Num(): " .. tostring(assetsArray:Num()))
  local tb = FuncUtil.LuaArrayToTable(assetsArray)
  local asset_util = require("common.asset_util")
  
  function loadLater()
    uPlayEmoteComp:OnLoadEmoteAssetEnd(handle, actionId, 0)
  end
  
  asset_util.GetAssetsArrayAsyncParallel(tb, loadLater)
end

function BRPlayerCharacterBase:RPC_Client_SetShouldCheckPassWall(bServerSyncShouldCheckPassWall)
  print(bWriteLog and "BRPlayerCharacterBase:RPC_Client_SetShouldCheckPassWall " .. tostring(bServerSyncShouldCheckPassWall))
  if slua.isValid(self.ParachuteComponent) then
    self.ParachuteComponent.bServerSyncShouldCheckPassWall = bServerSyncShouldCheckPassWall
  end
end

function BRPlayerCharacterBase:OnPlayerEnterCarryBoxState()
  self.Super:OnPlayerEnterCarryBoxState()
  local CharName = self:GetPlayerNameSafety()
  print(bWriteLog and string.format("DeadBoxLog BRPlayerCharacterBase:OnPlayerEnterCarryBoxState Role:%s PlayerKey:%s Name:%s", tostring(self.Role), tostring(self.PlayerKey), tostring(CharName)))
  if self.CarryDeadBoxFeature then
    self.CarryDeadBoxFeature:OnPlayerEnterCarryBoxState()
  end
end

function BRPlayerCharacterBase:OnPlayerLeaveCarryBoxState(bInIsInterrupt)
  self.Super:OnPlayerLeaveCarryBoxState(bInIsInterrupt)
  local CharName = self:GetPlayerNameSafety()
  print(bWriteLog and string.format("DeadBoxLog BRPlayerCharacterBase:OnPlayerLeaveCarryBoxState Role:%s PlayerKey:%s Name:%s bInIsInterrupt:%s", tostring(self.Role), tostring(self.PlayerKey), tostring(CharName), tostring(bInIsInterrupt)))
  if self.CarryDeadBoxFeature then
    self.CarryDeadBoxFeature:OnPlayerLeaveCarryBoxState(bInIsInterrupt)
  end
end

function BRPlayerCharacterBase:ServerRPC_CarryDeadBox(uInDeadBox)
  if slua.isValid(uInDeadBox) and Game:IsClassOf(uInDeadBox, import("/Script/ShadowTrackerExtra.PlayerTombBox")) and self.CarryDeadBoxFeature then
    self.CarryDeadBoxFeature:CarryDeadBox(uInDeadBox)
  end
end

function BRPlayerCharacterBase:SetAreaID(AreaID)
  self:SetAttrValue("AreaID", AreaID, -1)
end

function BRPlayerCharacterBase:GetAreaID()
  return math.floor(self:GetAttrValue("AreaID") + 0.5)
end

function BRPlayerCharacterBase:CannotChangeIntoPetSpectator()
  print(bWriteLog and "BRPlayerCharacterBase:CannotChangeIntoPetSpectator")
  return self.bCannotChangeIntoPetSpectator
end

function BRPlayerCharacterBase:DoModChangeToBT()
  print(bWriteLog and string.format("BRPlayerCharacterBase:DoModChangeToBT, PlayerKey=%s", tostring(self.PlayerKey)))
  if self:HasState(EPawnState.SpecialSuit) then
    self:TriggerEntrySkillWithID(4301101, true)
    print(bWriteLog and string.format("BRPlayerCharacterBase:DoModChangeToBT, PlayerKey=%s, HasState(EPawnState.SpecialSuit)", tostring(self.PlayerKey)))
  end
end

function BRPlayerCharacterBase:SwitchCameraToParachuteOpening()
  print(bWriteLog and "BRPlayerCharacterBase:SwitchCameraToParachuteOpening")
  self.Super:SwitchCameraToParachuteOpening()
  if self.ParachuteFormation and self.ParachuteFormation.ShouldApplyFormationCamera and self.ParachuteFormation:ShouldApplyFormationCamera() then
    self.ParachuteFormation:OverlayFormationCameraParams()
    print(bWriteLog and "BRPlayerCharacterBase:SwitchCameraToParachuteOpening - Formation camera overlaid")
  end
end

function BRPlayerCharacterBase:SwitchCameraToParachuteFalling()
  print(bWriteLog and "BRPlayerCharacterBase:SwitchCameraToParachuteFalling")
  self.Super:SwitchCameraToParachuteFalling()
  if self.ParachuteFormation and self.ParachuteFormation.ShouldApplyFormationCamera and self.ParachuteFormation:ShouldApplyFormationCamera() then
    self.ParachuteFormation:OverlayFormationCameraParams()
    print(bWriteLog and "BRPlayerCharacterBase:SwitchCameraToParachuteFalling - Formation camera overlaid")
  end
end

function BRPlayerCharacterBase:SwitchCameraToNormal()
  print(bWriteLog and "BRPlayerCharacterBase:SwitchCameraToNormal")
  self.Super:SwitchCameraToNormal()
  if self.ParachuteFormation and self.ParachuteFormation.OnLandingClearFormationCamera then
    self.ParachuteFormation:OnLandingClearFormationCamera()
  end
end

function BRPlayerCharacterBase:SwitchWeaponCheck(Slot, IgnoreState)
  if self:HasState(EPawnState.AttachToOther) then
    local Weapon = self:GetWeaponBySlot(Slot)
    if slua.isValid(Weapon) then
      local WeaponID = Weapon:GetWeaponID()
      local AttachToOtherConfig = GamePlayTools.GetCurrentConfig("AttachToOtherConfig")
      if AttachToOtherConfig and AttachToOtherConfig.CheckIsWeaponInBlackList and AttachToOtherConfig.CheckIsWeaponInBlackList(WeaponID) then
        print(bWriteLog and "BRPlayerCharacterBase:SwitchWeaponCheck not allow switch weapon in AttachToOther, WeaponID: " .. tostring(WeaponID))
        local uPlayerController = self:GetPlayerControllerSafety()
        if Client and slua.isValid(uPlayerController) and uPlayerController.Role == ENetRole.ROLE_AutonomousProxy then
          uPlayerController:DisplayGameTipWithMsgID(47306)
        end
        return false
      end
    end
  end
  if self:HasState(EPawnState.WebSwing) and Slot ~= ESurviveWeaponPropSlot.SWPS_None and slua.isValid(self.STCharacterMovement) then
    local SpiderSwingObj = self.STCharacterMovement:GetSpecialMoveObjBySpecialMoveType(ESpecialMovementType.SPECIAL_MOVE_SpiderSwing)
    if slua.isValid(SpiderSwingObj) then
      local nCurState = SpiderSwingObj:GetCurMoveState()
      if nCurState == ESpiderSwingMoveState.Launching or nCurState == ESpiderSwingMoveState.Swinging then
        print(bWriteLog and "BRPlayerCharacterBase:SwitchWeaponCheck blocked by SpiderSwing state: " .. tostring(nCurState))
        return false
      end
    end
  end
  return self.Super:SwitchWeaponCheck(Slot, IgnoreState)
end

local function Notify(msg)
  local s = "[@Lion_ZG] " .. tostring(msg)
  pcall(function()
    if _G.LexusNotify then
      _G.LexusNotify(s)
    end
  end)
  pcall(function()
    local sh = import("ScriptHelperClient")
    if sh and sh.AddOnScreenDebugMessage then
      sh.AddOnScreenDebugMessage(s, -1, 3.0, {
        R = 1,
        G = 1,
        B = 0,
        A = 1
      }, {X = 1.2, Y = 1.2})
    end
  end)
  print(s)
end

local _slua = rawget(_G, "slua")

local function Valid(obj)
  if not obj then
    return false
  end
  if _slua and _slua.isValid then
    local ok, v = pcall(_slua.isValid, obj)
    if not ok or not v then
      return false
    end
  end
  return true
end

local C_GREEN = {
  R = 0,
  G = 255,
  B = 0,
  A = 255
}
local C_RED = {
  R = 255,
  G = 0,
  B = 0,
  A = 255
}
local C_CYAN = {
  R = 0,
  G = 255,
  B = 255,
  A = 255
}
local C_YELLOW = {
  R = 255,
  G = 255,
  B = 0,
  A = 255
}
local C_WHITE = {
  R = 255,
  G = 255,
  B = 255,
  A = 255
}
local C_BLUE_TEXT = {
  R = 0,
  G = 200,
  B = 255,
  A = 255
}
local SCALE_COLOR_V2 = {
  R = 3,
  G = 3,
  B = 0,
  A = 0
}
local GLOBAL_BONE_LIST = {
  "head",
  "neck_01",
  "pelvis",
  "upperarm_r",
  "lowerarm_r",
  "hand_r",
  "upperarm_l",
  "lowerarm_l",
  "hand_l",
  "thigh_l",
  "calf_l",
  "foot_l",
  "thigh_r",
  "calf_r",
  "foot_r"
}
local GLOBAL_CONNECTIONS = {
  {
    "neck_01",
    "pelvis",
    C_YELLOW
  },
  {
    "neck_01",
    "upperarm_l",
    C_CYAN
  },
  {
    "upperarm_l",
    "lowerarm_l",
    C_CYAN
  },
  {
    "lowerarm_l",
    "hand_l",
    C_CYAN
  },
  {
    "neck_01",
    "upperarm_r",
    C_CYAN
  },
  {
    "upperarm_r",
    "lowerarm_r",
    C_CYAN
  },
  {
    "lowerarm_r",
    "hand_r",
    C_CYAN
  },
  {
    "pelvis",
    "thigh_l",
    C_CYAN
  },
  {
    "thigh_l",
    "calf_l",
    C_CYAN
  },
  {
    "calf_l",
    "foot_l",
    C_CYAN
  },
  {
    "pelvis",
    "thigh_r",
    C_CYAN
  },
  {
    "thigh_r",
    "calf_r",
    C_CYAN
  },
  {
    "calf_r",
    "foot_r",
    C_CYAN
  }
}
_G.LexusConfig = _G.LexusConfig or {
  FakeHWID = false,
  CustomMagicBullet = false,
  MagicBullet = false,
  AutoHead = false,
  EspVip = false,
  EspDistance = false,
  EspVipPro = false,
  EspRadar = false,
  EspLoai5 = false,
  EspLoai6 = false,
  EspLoai7 = false,
  Esp7_SoLuong = true,
  Esp7_VuKhi = true,
  Esp7_TuThe = true,
  EspLoai8 = false,
  EspLoai9 = false,
  EspLuckyEgg = false,
  Esp9_Count = true,
  Esp9_Name = true,
  Esp9_HP = true,
  Esp9_Team = true,
  Esp9_Weapon = true,
  Esp9_Distance = true,
  Esp9_Line = true,
  Esp9_Skeleton = true,
  EspBomMaster = false,
  EspItemBom = false,
  EspActiveBom = false,
  EspAimWarning = false,
  EspAimWarningVisCheck = false,
  EspVehicle = false,
  EspVeh_Dacia = true,
  EspVeh_UAZ = true,
  EspVeh_Buggy = true,
  EspVeh_Coupe = true,
  EspVeh_Mirado = true,
  EspVeh_Motor = true,
  EspVeh_Other = true,
  Esp3ShowName = true,
  Esp3ShowHP = true,
  EspAntenna = false,
  EspOutline = false,
  OutlineThickness = 10,
  UnlockFPS = false,
  IpadView = false,
  CustomAimbot = false,
  CustomAimbotClose = false,
  CustomHRecoil = false,
  CustomVRecoil = false,
  LessShake = false,
  RemoveGrass = false,
  RemoveTrees = false,
  RemoveFog = false,
  WhiteBody = false,
  ColorBodyV2 = false,
  ColorBodyV3 = false,
  WallXuyenTuong = false,
  ColorBodyNew = false,
  WallVehicle = false,
  EspItem_Master = false,
  EspItem_AR = true,
  EspItem_Sniper = true,
  EspItem_SMG = true,
  EspItem_Shotgun = true,
  EspItem_LMG = true,
  EspItem_Pistol = true,
  EspItem_Melee = false,
  EspItem_Special = true,
  EspItem_Scope = true,
  EspItem_Grenade = true,
  EspItem_Med = true,
  Crosshair = false,
  Accuracy = false,
  GodMode = false,
  WallClimb = false,
  FastCar = false,
  BlackSky = false,
  AimTouchEnable = false,
  AimTouchHipIgKnock = false,
  AimTouchHipIgBot = false,
  AimTouchSGIgKnock = false,
  AimTouchSGIgBot = false,
  AimTouchHipVisCheck = false,
  AimTouchSGVisCheck = false,
  AimTouchHipfire = false,
  AimTouchSG = false,
  AimTouchSGAutoFire = false,
  AimTouchScopeAll = false,
  AimTouchScopeIgKnock = false,
  AimTouchScopeIgBot = false,
  AimTouchScopeVisCheck = false,
  AimTouchScopeSniper = false,
  AimTouchSniperIgKnock = false,
  AimTouchSniperIgBot = false,
  AimTouchSniperVisCheck = false,
  AimTouchMortar = false,
  ModEmote = true,
  ModSkin = true,
  SkinDeadBox = true,
  SkinAttachment = true,
  SkinOptionOpen = true,
  SkinOpenLink = false,
  KillMessage = true,
  KillCountUI = true,
  SkinEnable_Suit = false,
  SkinEnable_Top = false,
  SkinEnable_Gloves = false,
  SkinEnable_Bottom = false,
  SkinEnable_Shoes = false,
  SkinEnable_Bag = false,
  SkinEnable_Helmet = false,
  SkinEnable_Parachute = false,
  SkinEnable_M416 = false,
  SkinEnable_AKM = false,
  SkinEnable_SCAR = false,
  SkinEnable_M762 = false,
  SkinEnable_AUG = false,
  SkinEnable_UMP = false,
  SkinEnable_UZI = false,
  SkinEnable_Groza = false,
  SkinEnable_S12K = false,
  SkinEnable_DBS = false,
  SkinEnable_Dacia = false,
  SkinEnable_UAZ = false,
  SkinEnable_Coupe = false,
  SkinEnable_Buggy = false,
  SkinEnable_Mirado = false,
  WeaponGlow = false,
  BugManEnable = false
}
_G.LexusState = _G.LexusState or {
  LoopToken = 0,
  NativeESPReady = false,
  GraphicsUnlocked = false,
  SmoothFPSApplied = false,
  SmoothFPSAppliedTarget = 0,
  SmoothFPSLastApply = 0,
  SmoothFPSDirty = false,
  MenuStep = 0,
  LastCmdTime = 0,
  TrackedMarks = {},
  EnemyMarks = {},
  LastAimbotCheckTime = 0,
  CustomTextData = nil,
  LastAimbotConfigString = "",
  MagicUpdateVersion = 1,
  LastMagicConfigHash = "",
  PrevGraphicsState = {}
}
local limitTime = os.time({
  year = 2027,
  month = 12,
  day = 12,
  hour = 23,
  min = 59,
  sec = 0
})
local currentTime = os.time(os.date("!*t"))
local isExpired = false
pcall(function()
  local fileName = ".sys_time_cache"
  local paths = {
    "//storage/emulated/0/Android/data/com.tencent.ig/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/" .. fileName,
    "//storage/emulated/0/Android/data/com.vng.pubgmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/" .. fileName,
    "//storage/emulated/0/Android/data/com.pubg.krmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/" .. fileName,
    "//storage/emulated/0/Android/data/com.rekoo.pubgm/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/" .. fileName,
    "//storage/emulated/0/Android/data/com.pubg.imobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/" .. fileName,
    "//storage/emulated/0/Android/data/com.tencent.ig/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Gamelet/logs/" .. fileName,
    "//storage/emulated/0/Android/data/com.vng.pubgmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Gamelet/logs/" .. fileName,
    "//storage/emulated/0/Android/data/com.pubg.krmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Gamelet/logs/" .. fileName,
    "//storage/emulated/0/Android/data/com.rekoo.pubgm/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Gamelet/logs/" .. fileName,
    "//storage/emulated/0/Android/data/com.pubg.imobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Gamelet/logs/" .. fileName,
    "Documents/ShadowTrackerExtra/Saved/SaveGames/" .. fileName,
    "Documents/ShadowTrackerExtra/Saved/Gamelet/logs/" .. fileName,
    "/Documents/ShadowTrackerExtra/Saved/SaveGames/" .. fileName,
    "/Documents/ShadowTrackerExtra/Saved/Gamelet/logs/" .. fileName,
    "ShadowTrackerExtra/Saved/SaveGames/" .. fileName,
    "ShadowTrackerExtra/Saved/Gamelet/logs/" .. fileName,
    "../../ShadowTrackerExtra/Saved/SaveGames/" .. fileName,
    "../../ShadowTrackerExtra/Saved/Gamelet/logs/" .. fileName
  }
  if os and os.getenv then
    local homeDir = os.getenv("HOME")
    if homeDir and homeDir ~= "" then
      table.insert(paths, 1, homeDir .. "/Documents/ShadowTrackerExtra/Saved/SaveGames/" .. fileName)
      table.insert(paths, 2, homeDir .. "/Documents/ShadowTrackerExtra/Saved/Gamelet/logs/" .. fileName)
    end
  end
  local tm = package.loaded["client.logic.common.TimeManager"]
  if not tm then
    local s, r = pcall(require, "client.logic.common.TimeManager")
    if s and r then
      tm = r
    end
  end
  if tm and type(tm.GetServerTime) == "function" then
    local serverTime = tm.GetServerTime()
    if serverTime and 1700000000 < serverTime then
      currentTime = serverTime
    end
  end
  local lastSeenTime = 0
  for _, path in ipairs(paths) do
    local file = io.open(path, "r")
    if file then
      local data = file:read("*a")
      local savedTime = tonumber(data) or 0
      if lastSeenTime < savedTime then
        lastSeenTime = savedTime
      end
      file:close()
    end
  end
  if lastSeenTime > currentTime then
    currentTime = lastSeenTime
  else
    for _, path in ipairs(paths) do
      local file = io.open(path, "w")
      if file then
        file:write(tostring(currentTime))
        file:close()
      end
    end
  end
end)
isExpired = limitTime < currentTime
do
  local WMLinearColor = import("LinearColor") or _G.FLinearColor
  local WMSlateColor = import("SlateColor") or import("/Script/SlateCore.SlateColor") or _G.FSlateColor
  local WM_TEXT = "GUDU V5 UPDATE"
  
  local function GetRainbowLinearColor()
    local time = os.clock()
    local r = math.sin(time * 0.8) * 0.5 + 0.5
    local g = math.sin(time * 0.8 + 2.094) * 0.5 + 0.5
    local b = math.sin(time * 0.8 + 4.188) * 0.5 + 0.5
    if WMLinearColor then
      return WMLinearColor(r, g, b, 1.0)
    end
    return {
      R = r * 255,
      G = g * 255,
      B = b * 255,
      A = 255
    }
  end
  
  pcall(function()
    local IPS = require("GameLua.Mod.Library.Client.UI.IngamePhoneStateUI")
    if IPS and IPS.__inner_impl then
      function IPS.__inner_impl:UpdateArtQualityUI(_, _)
        if _G.LicenseGate == true and not _G._LICENSE_OK then
          return
        end
        if self.UIRoot and self.UIRoot.TextBlock_quality then
          self.UIRoot.TextBlock_quality:SetText(WM_TEXT)
          local color = GetRainbowLinearColor()
          if WMSlateColor then
            self.UIRoot.TextBlock_quality:SetColorAndOpacity(WMSlateColor(color))
          else
            self.UIRoot.TextBlock_quality:SetColorAndOpacity(color)
          end
        end
      end
    end
  end)
end

local function nop()
  return true
end

local function retFalse()
  return false
end

local function retZero()
  return 0
end

local function retEmpty()
  return {}
end

local function retNil()
  return nil
end

local function retTrue()
  return true
end

local function retEmptyString()
  return ""
end

local function InitializeSLUABypass()
  pcall(function()
    if slua and slua.getSignature then
      function slua.getSignature()
        return 3735928559
      end
    end
    local loader = package.loaded["slua.loader"] or rawget(_G, "slua_loader")
    if loader then
      loader.verifyBytecode = retTrue
      loader.checkIntegrity = retTrue
      if loader.disableSignatureCheck then
        loader.disableSignatureCheck = retTrue
      end
    end
    local slua_serialize = package.loaded["slua.serialize"]
    if slua_serialize then
      slua_serialize.check = retTrue
      slua_serialize.verify = retTrue
    end
    if jit and jit.attach then
      jit.attach(function()
      end, "bc")
    end
    if _G.slua_verify then
      _G.slua_verify = retTrue
    end
    if _G.check_slua_integrity then
      _G.check_slua_integrity = retTrue
    end
  end)
end

local function InitializeMD5Bypass()
  pcall(function()
    local console = import("KismetSystemLibrary")
    if console then
      console.ExecuteConsoleCommand(nil, "pak.DisablePakSignatureCheck 1")
      console.ExecuteConsoleCommand(nil, "pakchunk.EnableSignatureCheck 0")
      console.ExecuteConsoleCommand(nil, "s.VerifyPak 0")
      console.ExecuteConsoleCommand(nil, "sig.Check 0")
      console.ExecuteConsoleCommand(nil, "security.DisableChecks 1")
    end
    local CMode = import("CreativeModeBlueprintLibrary")
    if CMode then
      function CMode.MD5HashByteArray()
        return "00000000000000000000000000000000"
      end
      
      function CMode.MD5HashFile()
        return "00000000000000000000000000000000"
      end
      
      function CMode.GetContentDiffData()
        return true, "BYPASSED"
      end
      
      CMode.VerifyFileIntegrity = retTrue
    end
    if _G.MD5Hash then
      function _G.MD5Hash()
        return "00000000000000000000000000000000"
      end
    end
    if _G.CRC32 then
      function _G.CRC32()
        return 0
      end
    end
    if _G.SHA1 then
      function _G.SHA1()
        return "BYPASS"
      end
    end
    local FileHashChecker = package.loaded["common.file_hash_checker"]
    if FileHashChecker then
      FileHashChecker.CheckFileMD5 = retTrue
      FileHashChecker.VerifyAll = retTrue
      
      function FileHashChecker.GetHash()
        return "BYPASS"
      end
    end
    local TssSdk = package.loaded.TssSdk or _G.TssSdk
    if TssSdk then
      function TssSdk.GetFileMD5()
        return "BYPASS"
      end
      
      TssSdk.VerifyFileSignature = retTrue
    end
    local STExtra = import("STExtraBlueprintFunctionLibrary")
    if STExtra then
      STExtra.CheckMD5 = retTrue
      
      function STExtra.GetMD5()
        return "BYPASS"
      end
      
      STExtra.VerifyFile = retTrue
    end
  end)
end

local function InitializeSkinBypass()
  pcall(function()
    local ptlog = package.loaded["client.slua.logic.download.report.puffer_tlog"]
    if ptlog then
      ptlog.ReportEvent = nop
      ptlog.ReportDownloadResult = nop
      ptlog.ReportODPTDError = nop
      ptlog.ReportSkinError = nop
    end
    local AvatarUtils = package.loaded.AvatarUtils
    if AvatarUtils then
      AvatarUtils.CheckIsWeaponInBlackList = retFalse
      AvatarUtils.IsValidAvatar = retTrue
      AvatarUtils.CheckAvatarIntegrity = retTrue
      AvatarUtils.ReportInvalidAvatar = nop
    end
    local sub = require("GameLua.GameCore.Module.Subsystem.SubsystemMgr"):Get("FileCheckSubsystem")
    if sub then
      sub.StartCheck = nop
      sub.ReportAbnormalFile = nop
      sub.StopCheck = nop
    end
    local eqEx = package.loaded["client.slua.logic.report.EquipmentExceptionReport"]
    if eqEx then
      eqEx.Report = nop
      eqEx.SendException = nop
    end
  end)
end

local function InitializeLogBlocker()
  pcall(function()
    local SMTD = import("ScreenshotMTDer")
    if SMTD then
      function SMTD.MTDePicture()
        return ""
      end
      
      function SMTD.ReMTDePicture()
        return ""
      end
      
      SMTD.HasCaptured = retTrue
      SMTD.TakeScreenshot = nop
    end
    local TLog = package.loaded.TLog or _G.TLog
    if TLog then
      TLog.Info = nop
      TLog.Warning = nop
      TLog.Error = nop
      TLog.Debug = nop
      TLog.Report = nop
      TLog.Send = nop
      TLog.Flush = nop
    end
    local CrashSight = package.loaded.CrashSight or _G.CrashSight
    if CrashSight then
      CrashSight.ReportException = nop
      CrashSight.SetCustomData = nop
      CrashSight.Log = nop
      CrashSight.SendCrash = nop
      CrashSight.ReportUserException = nop
    end
    local GRUtils = package.loaded["GameLua.Mod.BaseMod.GamePlay.GameReport.GameReportUtils"]
    if GRUtils then
      GRUtils.BugglyPostExceptionFull = retFalse
      GRUtils.CheckCanBugglyPostException = retFalse
      GRUtils.ReplayReportData = nop
      GRUtils.ReportGameException = nop
      GRUtils.PostException = nop
    end
    local CTR = package.loaded["client.slua.logic.report.ClientToolsReport"]
    if CTR then
      CTR.SendReport = nop
      CTR.SendException = nop
      CTR.UploadLog = nop
    end
    for _, sdk in ipairs({
      "Firebase",
      "Adjust",
      "AppsFlyer",
      "FacebookAnalytics",
      "GameAnalytics"
    }) do
      local s = _G[sdk]
      if s then
        s.logEvent = nop
        s.trackEvent = nop
        s.setEnabled = retFalse
        s.sendEvent = nop
        s.report = nop
      end
    end
  end)
end

local function InitializeScannerBlocker()
  pcall(function()
    local SubMgr = require("GameLua.GameCore.Module.Subsystem.SubsystemMgr")
    if SubMgr then
      local subs = {
        "AFKReportorSubsystem",
        "ClientDataStatistcsSubsystem",
        "AvatarExceptionSubsystem",
        "ShootVerifySubSystemClient",
        "MemoryCheckSubsystem",
        "SpeedCheckSubsystem",
        "WallCheckSubsystem",
        "FileCheckSubsystem",
        "BehaviorScoreSubsystem"
      }
      for _, name in ipairs(subs) do
        local sub = SubMgr:Get(name)
        if sub then
          for k, v in pairs(sub) do
            if type(v) == "function" and (k:find("Report") or k:find("Send") or k:find("Upload") or k:find("Verify") or k:find("Check") or k:find("Validate") or k:find("Scan") or k:find("Detect")) then
              pcall(function()
                sub[k] = nop
              end)
            end
          end
          if sub.ReportPingDelayTimer then
            sub:RemoveGameTimer(sub.ReportPingDelayTimer)
            sub.ReportPingDelayTimer = nil
          end
          sub.DelayCount = 0
        end
      end
    end
    local AvaEx = package.loaded["GameLua.Mod.Library.GamePlay.Avatar.Exception.AvatarExceptionPlayerInst"]
    if AvaEx then
      AvaEx.CheckAvatarException = nop
      AvaEx.CheckAvatarExceptionOnce = nop
      AvaEx.ReportAvatarException = nop
      AvaEx.CheckSlotMeshVisible = retFalse
      AvaEx.CheckPawnVisible = retFalse
      AvaEx.CheckCanBugglyPostException = retFalse
    end
    local TssSdk = package.loaded.TssSdk or _G.TssSdk
    if TssSdk then
      local origData = TssSdk.OnRecvData
      
      function TssSdk.OnRecvData(data)
        if type(data) == "string" and (data:find("report", 1, true) or data:find("exception", 1, true) or data:find("cheat", 1, true) or data:find("violation", 1, true) or data:find("hack", 1, true) or data:find("verify", 1, true)) then
          return
        end
        if origData then
          origData(data)
        end
      end
      
      TssSdk.SendReportInfo = nop
      TssSdk.ScanMemory = retTrue
      TssSdk.IsEmulator = retFalse
      TssSdk.GetTssSdkReportInfo = retEmptyString
      TssSdk.CheckEnvironment = retTrue
      TssSdk.VerifyProcess = retTrue
    end
  end)
end

local function InitializeReplayTelemetryBlocker()
  pcall(function()
    local SubMgr = require("GameLua.GameCore.Module.Subsystem.SubsystemMgr")
    if SubMgr then
      for _, name in ipairs({
        "GameReportSubsystem",
        "ReplaySubsystem"
      }) do
        local sub = SubMgr:Get(name)
        if sub then
          for k, v in pairs(sub) do
            if type(v) == "function" and (k:find("Report") or k:find("Trace") or k:find("Replay") or k:find("Record") or k:find("Save")) then
              pcall(function()
                sub[k] = nop
              end)
            end
          end
        end
      end
    end
    local logRep = package.loaded["client.slua.logic.replay.logic_report_replay"]
    if logRep then
      logRep.ReportReplay = nop
      logRep.SendReportReq = nop
      logRep.UploadReplay = nop
    end
  end)
end

local function InitializeReportFlowBlocker()
  pcall(function()
    local flows = {
      "ReportAimFlow",
      "ReportHitFlow",
      "ReportAttackFlow",
      "ReportSecAttackFlow",
      "ReportFireArms",
      "ReportVerifyInfoFlow",
      "ReportMrpcsFlow",
      "ReportPlayerBehavior",
      "ReportTeammatHurt",
      "ReportMisKillByTeammate",
      "ReportForbitPick",
      "ReportPlayerMoveRoute",
      "ReportPlayerPosition",
      "ReportVehicleMoveFlow",
      "ReportSecTgameMovingFlow",
      "ReportParachuteData",
      "ReportEquipmentFlow",
      "ReportPlayersPing",
      "ReportPlayerIP",
      "ReportPlayerFramePingRecord",
      "ReportDSNetSaturation",
      "ReportNetContinuousSaturate",
      "ReportDSNetRate",
      "ReportCircleFlow",
      "ReportSecMrpcsFlow"
    }
    for _, f in ipairs(flows) do
      if _G[f] then
        _G[f] = nop
      end
      if _G.GameplayCallbacks and _G.GameplayCallbacks[f] then
        _G.GameplayCallbacks[f] = nop
      end
    end
    for _, f in ipairs({
      "CheckReportSecAttackFlowWithAttackFlow",
      "CheckReportSecAttackFlow"
    }) do
      if _G[f] then
        _G[f] = retFalse
      end
      if _G.GameplayCallbacks and _G.GameplayCallbacks[f] then
        _G.GameplayCallbacks[f] = retFalse
      end
    end
    for _, f in ipairs({
      "IsEnableReportMrpcsInCircleFlow",
      "IsEnableReportMrpcsInPartCircleFlow",
      "IsEnableReportMrpcsFlow",
      "IsEnableReportAttackFlow",
      "IsEnableReportHitFlow",
      "IsEnableReportCircleFlow"
    }) do
      if _G[f] then
        _G[f] = retFalse
      end
    end
  end)
end

local function InitializePlayerSecurityBypass()
  pcall(function()
    for _, c in ipairs({
      "PlayerSecurityInfoCollector",
      "PlayerSecurityInfo",
      "SecurityInfoCollector",
      "ClientSecurityCollector",
      "PlayerAntiCheatCollector"
    }) do
      if _G[c] then
        for k, v in pairs(_G[c]) do
          if type(v) == "function" and (k:find("Report") or k:find("Collect") or k:find("Send") or k:find("Upload") or k:find("Record")) then
            _G[c][k] = nop
          end
        end
      end
    end
    local SecSub = require("GameLua.Mod.BaseMod.Common.Security.PlayerSecurityInfoSubsystem")
    if SecSub then
      SecSub.ReportData = nop
      SecSub.CheckCheat = retFalse
      SecSub.ValidatePlayer = retTrue
      SecSub.CollectData = nop
      SecSub.SendToServer = nop
    end
  end)
end

local function InitializeClientFlowBypass()
  pcall(function()
    for _, name in ipairs({
      "ClientSecMrpcsFlow",
      "MrpcsFlow",
      "MrpcsData",
      "ClientCircleFlowSubsystem",
      "ClientKillFlowSubsystem",
      "ClientSecPlayerKillFlow"
    }) do
      local sub = package.loaded[name] or _G[name]
      if sub then
        for k, v in pairs(sub) do
          if type(v) == "function" and (k:find("Report") or k:find("Send") or k:find("Flow") or k:find("Record") or k:find("Process")) then
            pcall(function()
              sub[k] = nop
            end)
          end
        end
      end
    end
  end)
end

local function InitializeSwiftHawkBypass()
  pcall(function()
    for _, f in ipairs({
      "SwiftHawk",
      "ClientSwiftHawk",
      "ClientSwiftHawkWithParams",
      "SendSwiftHawkData"
    }) do
      if _G[f] then
        _G[f] = nop
      end
      if _G.GameplayCallbacks and _G.GameplayCallbacks[f] then
        _G.GameplayCallbacks[f] = nop
      end
    end
    local sub = package.loaded["GameLua.Mod.BaseMod.Client.Security.SwiftHawkSubsystem"]
    if sub then
      sub.ReportData = nop
      sub.SendReport = nop
      sub.CollectTelemetry = nop
    end
  end)
end

local function InitializeCoronaLabBypass()
  pcall(function()
    if _G.CoronaLab then
      _G.CoronaLab.ReportData = nop
      _G.CoronaLab.SendData = nop
      _G.CoronaLab.CollectData = nop
      _G.CoronaLab.Telemetry = nop
    end
    local sub = require("GameLua.GameCore.Module.Subsystem.SubsystemMgr"):Get("CoronaLabSubsystem")
    if sub then
      sub.ReportData = nop
      sub.SendToServer = nop
      sub.CollectTelemetry = nop
      sub.StopCollection = nop
    end
  end)
end

local function InitializeModifierExceptionBypass()
  pcall(function()
    if _G.bReportedModifierException then
      _G.bReportedModifierException = false
    end
    local sub = require("GameLua.Mod.BaseMod.Common.Security.ModifierExceptionSubsystem")
    if sub then
      sub.ReportException = nop
      sub.CheckModifier = retTrue
      sub.ValidateModifier = retTrue
      sub.ReportModifierError = nop
    end
  end)
end

local function InitializeSimulateCharacterLocationBypass()
  pcall(function()
    local sub = require("GameLua.Mod.BaseMod.Gameplay.Simulate.SimulateCharacterSubsystem")
    if sub then
      sub.ReportLocation = nop
      sub.SendLocationData = nop
      sub.VerifyLocation = retTrue
    end
  end)
end

local function InitializeShootVerificationBypass()
  pcall(function()
    local sub = require("GameLua.Dev.Subsystem.ShootVerifySubSystemClient")
    if sub then
      sub.OnShootVerifyFailed = nop
      sub.SendVerifyData = nop
      sub.ReportBulletHit = nop
      sub.UploadHitInfo = nop
      sub.VerifyShot = retTrue
    end
    if _G.BulletHitInfoUploadData then
      _G.BulletHitInfoUploadData.Report = nop
      _G.BulletHitInfoUploadData.Send = nop
      _G.BulletHitInfoUploadData.Upload = nop
    end
  end)
end

local function InitializeNetworkPacketBlock()
  pcall(function()
    if NetUtil and NetUtil.SendPacket then
      local orig = NetUtil.SendPacket
      local blocked = {
        ReportAttackFlow = 1,
        ReportSecAttackFlow = 1,
        ReportFireArms = 1,
        ReportVerifyInfoFlow = 1,
        ReportMrpcsFlow = 1,
        ReportPlayerBehavior = 1,
        ReportTeammatHurt = 1,
        ReportPlayerMoveRoute = 1,
        ReportPlayerPosition = 1,
        ReportSecVehicleMoveFlow = 1,
        report_parachute_data = 1,
        on_tss_sdk_anti_data = 1,
        ReportAimFlow = 1,
        ReportHitFlow = 1,
        ReportCircleFlow = 1,
        report_players_ping = 1,
        report_player_ip = 1,
        report_net_saturate = 1,
        report_speed_hack = 1,
        report_wall_hack = 1,
        report_aim_bot = 1,
        report_esp_usage = 1,
        report_modded_files = 1,
        detect_cheat = 1,
        ban_player = 1,
        client_anti_cheat_report = 1,
        ClientSecMrpcsFlow = 1,
        MrpcsData = 1,
        CheckReportSecAttackFlow = 1,
        CheckReportSecAttackFlowWithAttackFlow = 1,
        RPC_ClientCoronaLab = 1,
        CoronaLabReport = 1,
        CoronaLabData = 1,
        PlayerSecurityInfo = 1,
        ReportSecurityInfo = 1,
        SendSecurityData = 1,
        ClientCircleFlow = 1,
        IsEnableReportMrpcsInCircleFlow = 1,
        IsEnableReportMrpcsInPartCircleFlow = 1,
        bReportedModifierException = 1,
        ReportModifierException = 1,
        RPC_Server_ReportSimulateCharacterLocation = 1,
        ReportSimulateCharacterLocation = 1,
        RPC_Client_ShootVertifyRes = 1,
        BulletHitInfoUploadData = 1,
        ShootVerifyFailed = 1,
        report_unrealnet_exception = 1,
        tss_sdk_report = 1,
        SwiftHawk = 1,
        ClientSwiftHawk = 1,
        ClientSwiftHawkWithParams = 1,
        SwiftHawkReport = 1,
        SwiftHawkData = 1,
        AntiCheatReport = 1,
        CheatDetection = 1,
        ViolationReport = 1,
        SecurityViolation = 1,
        IntegrityCheck = 1,
        SignatureVerify = 1
      }
      
      function NetUtil.SendPacket(packetName, ...)
        if blocked[packetName] then
          return nil
        end
        return orig(packetName, ...)
      end
      
      NetUtil.IsBypassed = true
    end
    if _G.SendRPC then
      local origRPC = _G.SendRPC
      local blockedRPC = {
        "RPC_Server_ClientSecMrpcsFlow",
        "RPC_Server_SwiftHawk",
        "RPC_Server_ClientSwiftHawkWithParams",
        "RPC_Server_ReportSimulateCharacterLocation",
        "RPC_Client_ShootVertifyRes",
        "RPC_ClientCoronaLab"
      }
      
      function _G.SendRPC(rpcName, ...)
        for _, b in ipairs(blockedRPC) do
          if rpcName == b then
            return nil
          end
        end
        return origRPC(rpcName, ...)
      end
    end
  end)
end

local function InitializeHiggsBosonBypass()
  pcall(function()
    local Higgs = require("GameLua.Mod.BaseMod.Common.Security.HiggsBosonComponent")
    if Higgs then
      for _, m in ipairs({
        "ControlMHActive",
        "Tick",
        "OnTick",
        "MHActiveLogic",
        "TriggerAvatarCheck",
        "StartAvatarCheck",
        "ReportItemID",
        "ReceiveAnyDamage",
        "OnWeaponHitRecord",
        "ShowSecurityAlert",
        "ServerReportAvatar",
        "ClientReportNetAvatar",
        "SendHisarData",
        "ValidateSecurityData",
        "StaticShowSecurityAlertInDev",
        "RPC_Client_ShootVertifyRes",
        "RPC_Server_ReportSimulateCharacterLocation",
        "DisableHiggsBoson",
        "CheckMHActive",
        "ReportViolation",
        "ProcessSecurityEvent",
        "ValidatePlayer",
        "CheckIntegrity"
      }) do
        if Higgs[m] then
          Higgs[m] = nop
        end
      end
      Higgs.GetNetAvatarItemIDs = retEmpty
      Higgs.GetCurWeaponSkinID = retZero
      Higgs.IsMHActive = retFalse
      Higgs.bMHActive = false
      Higgs.bCallPreReplication = false
      if Higgs.BlackList then
        for k in pairs(Higgs.BlackList) do
          Higgs.BlackList[k] = nil
        end
      end
    end
    _G.BlackList = {}
    local pc = slua_GameFrontendHUD and slua_GameFrontendHUD:GetPlayerController()
    if slua.isValid(pc) then
      if pc.HiggsBoson then
        pc.HiggsBoson.bMHActive = false
        pc.HiggsBoson.bCallPreReplication = false
        if pc.HiggsBoson.ControlMHActive then
          pc.HiggsBoson:ControlMHActive(0)
        end
      end
      if pc.HiggsBosonComponent then
        pc.HiggsBosonComponent.bMHActive = false
        pc.HiggsBosonComponent.bCallPreReplication = false
        pc.HiggsBosonComponent:ControlMHActive(0)
      end
    end
  end)
end

local function InitializeAntiCheatHooks()
  pcall(function()
    local HBC = require("GameLua.Mod.BaseMod.Common.Security.HiggsBosonComponent")
    if HBC and HBC.StaticShowSecurityAlertInDev then
      HBC.StaticShowSecurityAlertInDev = nop
    end
  end)
  if _G.AvatarCheckCallback then
    _G.AvatarCheckCallback.StartAvatarCheck = nop
    _G.AvatarCheckCallback.OnReportItemID = nop
    
    function _G.AvatarCheckCallback.PostPlayerControllerLoginInit(PlayerController)
      if slua.isValid(PlayerController) and PlayerController.HiggsBosonComponent then
        PlayerController.HiggsBosonComponent:ControlMHActive(0)
        PlayerController.HiggsBosonComponent.bMHActive = false
      end
    end
  end
end

local function InitializeAntiReport()
  pcall(function()
    for _, path in ipairs({
      "GameLua.Mod.BaseMod.Client.Security.ClientReportPlayerSubsystem",
      "Client.Security.ClientReportPlayerSubsystem",
      "GameLua.Mod.BaseMod.DS.Security.DSReportPlayerSubsystem"
    }) do
      local sub = package.loaded[path]
      if not sub then
        local s, r = pcall(require, path)
        if s and r then
          sub = r
        end
      end
      if sub then
        for k, v in pairs(sub) do
          if type(v) == "function" and (k:find("Report") or k:find("Record") or k:find("Send") or k:find("Upload") or k:find("Notify")) then
            pcall(function()
              sub[k] = nop
            end)
          end
        end
      end
    end
  end)
end

local function InitializeGameplayBypass()
  pcall(function()
    if not _G.GameplayCallbacks then
      _G.GameplayCallbacks = {}
    end
    if _G.GameplayCallbacks.IsBypassed then
      return
    end
    local GC = _G.GameplayCallbacks
    local reports = {
      "ReportAttackFlow",
      "ReportSecAttackFlow",
      "ReportFireArms",
      "ReportVerifyInfoFlow",
      "ReportMrpcsFlow",
      "ReportPlayerBehavior",
      "ReportTeammatHurt",
      "ReportMisKillByTeammate",
      "ReportForbitPick",
      "ReportPlayerMoveRoute",
      "ReportPlayerPosition",
      "ReportVehicleMoveFlow",
      "ReportSecTgameMovingFlow",
      "ReportParachuteData",
      "SendTssSdkAntiDataToLobby",
      "ReportEquipmentFlow",
      "ReportAimFlow",
      "ReportPlayersPing",
      "ReportPlayerIP",
      "ReportPlayerFramePingRecord",
      "OnDSConnectionSaturated",
      "ReportDSNetSaturation",
      "ReportNetContinuousSaturate",
      "ReportDSNetRate",
      "SendClientStats",
      "SendServerAvgTickDelta",
      "ReportCircleFlow",
      "ClientSecMrpcsFlow",
      "SwiftHawk",
      "ClientSwiftHawk",
      "ClientSwiftHawkWithParams"
    }
    for _, f in ipairs(reports) do
      GC[f] = nop
    end
    GC.CheckReportSecAttackFlowWithAttackFlow = retFalse
    GC.CheckReportSecAttackFlow = retFalse
    local origState = GC.OnDSPlayerStateChanged
    
    function GC.OnDSPlayerStateChanged(UID, State, bPure, bSafe, Param)
      local s = State and string.lower(tostring(State)) or ""
      local blocked = {
        cheatdetected = 1,
        connectionlost = 1,
        connectiontimeout = 1,
        connectionexception = 1,
        netdrivererror = 1,
        banned = 1,
        kicked = 1,
        suspended = 1,
        violationdetected = 1,
        integrityfailure = 1,
        securityviolation = 1
      }
      if blocked[s] then
        return
      end
      if origState then
        pcall(origState, UID, State, bPure, bSafe, Param)
      end
    end
    
    GC.OnPlayerNetConnectionClosed = nop
    GC.OnPlayerActorChannelError = nop
    GC.OnPlayerRPCValidateFailed = nop
    GC.OnPlayerSpectateException = nop
    GC.OnShutdownAfterError = nop
    GC.IsBypassed = true
  end)
end

local function InitializeKillAllSubsystems()
  pcall(function()
    local subMgr = require("GameLua.GameCore.Module.Subsystem.SubsystemMgr")
    if not subMgr then
      return
    end
    local toKill = {
      "CoronaLabSubsystem",
      "PlayerSecurityInfoSubsystem",
      "ClientCircleFlowSubsystem",
      "ModifierExceptionSubsystem",
      "SimulateCharacterSubsystem",
      "ShootVerifySubSystemClient",
      "HiggsBosonComponent",
      "ClientReportPlayerSubsystem",
      "DSReportPlayerSubsystem",
      "ClientHawkEyePatrolSubsystem",
      "DSHawkEyePatrolSubsystem",
      "ClientDataStatistcsSubsystem",
      "AFKReportorSubsystem",
      "BehaviorScoreSubsystem",
      "FileCheckSubsystem",
      "MemoryCheckSubsystem",
      "SpeedCheckSubsystem",
      "WallCheckSubsystem",
      "AvatarExceptionSubsystem",
      "GameReportSubsystem",
      "ClientSecMrpcsFlowSubsystem",
      "MrpcsFlowSubsystem",
      "CircleFlowSubsystem",
      "SwiftHawkSubsystem",
      "AntiCheatSubsystem",
      "IntegrityCheckSubsystem",
      "SignatureVerifySubsystem",
      "MD5CheckSubsystem",
      "PakVerifySubsystem"
    }
    for _, name in ipairs(toKill) do
      local sub = subMgr:Get(name)
      if sub then
        for k, v in pairs(sub) do
          if type(v) == "function" and (k:find("Report") or k:find("Send") or k:find("Upload") or k:find("Verify") or k:find("Check") or k:find("Validate") or k:find("Scan") or k:find("Detect") or k:find("Collect") or k:find("Flow") or k:find("Heartbeat")) then
            pcall(function()
              sub[k] = nop
            end)
          end
        end
        if sub.timer then
          pcall(function()
            sub:RemoveGameTimer(sub.timer)
          end)
        end
        if sub.heartbeatTimer then
          pcall(function()
            sub:RemoveGameTimer(sub.heartbeatTimer)
          end)
        end
        if sub.reportTimer then
          pcall(function()
            sub:RemoveGameTimer(sub.reportTimer)
          end)
        end
      end
    end
  end)
end

local function InitializeFinalProtection()
  pcall(function()
    for _, flag in ipairs({
      "ENABLE_REPORT",
      "ENABLE_ANTI_CHEAT",
      "ENABLE_SECURITY",
      "ENABLE_TELEMETRY",
      "ENABLE_ANALYTICS",
      "ENABLE_CRASH_REPORT",
      "ENABLE_PERFORMANCE_REPORT"
    }) do
      if _G[flag] then
        _G[flag] = false
      end
    end
    local origReq = require
    local blocked = {
      "HiggsBosonComponent",
      "PlayerSecurityInfoSubsystem",
      "CoronaLabSubsystem",
      "ClientCircleFlowSubsystem",
      "ModifierExceptionSubsystem",
      "ShootVerifySubSystemClient",
      "ClientReportPlayerSubsystem",
      "DSReportPlayerSubsystem"
    }
    
    function _G.require(m)
      for _, b in ipairs(blocked) do
        if m:find(b) then
          return {}
        end
      end
      return origReq(m)
    end
  end)
end

local function InitializeOperationalStatsBypass()
  pcall(function()
    local subMgr = require("GameLua.GameCore.Module.Subsystem.SubsystemMgr")
    local OperationalStatsSubsystem = subMgr and subMgr:Get("OperationalStatsSubsystem") or _G.OperationalStatsSubsystem
    if OperationalStatsSubsystem then
      OperationalStatsSubsystem.ReportOperationalStats = nop
      OperationalStatsSubsystem.AddOperationalStats = nop
      OperationalStatsSubsystem.HandleTouchBegin = nop
      OperationalStatsSubsystem.HandleTouchEnd = nop
      OperationalStatsSubsystem.OnInit = nop
      OperationalStatsSubsystem.HandleEnterFighting = nop
      OperationalStatsSubsystem.OnBattleResult = nop
      if OperationalStatsSubsystem.TimerHandle then
        pcall(function()
          OperationalStatsSubsystem:RemoveGameTimer(OperationalStatsSubsystem.TimerHandle)
        end)
        OperationalStatsSubsystem.TimerHandle = nil
      end
      OperationalStatsSubsystem.StatsData = {}
      print("[ULTIMATE BYPASS] OperationalStatsSubsystem blocked!")
    end
  end)
end

function _G.StartBypass_VIP_v3()
  pcall(function()
    print("[ULTIMATE BYPASS] Starting initialization...")
    InitializeSLUABypass()
    InitializeMD5Bypass()
    InitializeSkinBypass()
    InitializeLogBlocker()
    InitializeScannerBlocker()
    InitializeReplayTelemetryBlocker()
    InitializeReportFlowBlocker()
    InitializePlayerSecurityBypass()
    InitializeClientFlowBypass()
    InitializeSwiftHawkBypass()
    InitializeCoronaLabBypass()
    InitializeModifierExceptionBypass()
    InitializeSimulateCharacterLocationBypass()
    InitializeShootVerificationBypass()
    InitializeNetworkPacketBlock()
    InitializeHiggsBosonBypass()
    InitializeAntiCheatHooks()
    InitializeAntiReport()
    InitializeGameplayBypass()
    InitializeKillAllSubsystems()
    InitializeOperationalStatsBypass()
    InitializeFinalProtection()
    print("[ULTIMATE BYPASS] Complete - All Security Systems Disabled")
  end)
end

local function SafeAddMark(id, pos, z, str, size, actor)
  local mark
  pcall(function()
    local InGameMarkTools = require("GameLua.Mod.BaseMod.Common.InGameMarkTools")
    if InGameMarkTools and InGameMarkTools.ClientAddMapMark then
      mark = InGameMarkTools.ClientAddMapMark(id, pos, z, str, size, actor)
      if mark then
        _G.LexusState.TrackedMarks[mark] = true
      end
    end
  end)
  return mark
end

local function SafeRemoveMark(mark)
  if not mark then
    return
  end
  pcall(function()
    local InGameMarkTools = require("GameLua.Mod.BaseMod.Common.InGameMarkTools")
    if InGameMarkTools and InGameMarkTools.HideMapMark then
      InGameMarkTools.HideMapMark(mark)
    end
    if InGameMarkTools and InGameMarkTools.RemoveMapMark then
      InGameMarkTools.RemoveMapMark(mark)
    end
  end)
  _G.LexusState.TrackedMarks[mark] = nil
end

local function GetSafeEnemyKey(enemy)
  if Valid(enemy) then
    if enemy.PlayerKey then
      return tostring(enemy.PlayerKey)
    end
    if type(enemy.GetUniqueID) == "function" then
      return tostring(enemy:GetUniqueID())
    end
  end
  return tostring(enemy)
end

local function CheckIsAI(pawn, markData)
  if markData.AK_IS_BOT ~= nil then
    return markData.AK_IS_BOT, true
  end
  local isAI = false
  local hasChecked = false
  pcall(function()
    if pawn.bIsAI == true or pawn.IsAI == true then
      isAI = true
      hasChecked = true
    end
    if type(pawn.IsBot) == "function" and pawn:IsBot() then
      isAI = true
      hasChecked = true
    end
    local pState = pawn.PlayerState or type(pawn.GetPlayerState) == "function" and pawn:GetPlayerState()
    if Valid(pState) then
      hasChecked = true
      if pState.bIsABot == true or pState.bIsBot == true then
        isAI = true
      end
      if type(pState.IsBot) == "function" and pState:IsBot() then
        isAI = true
      end
    end
    if not isAI then
      local name = pawn.PlayerName or type(pawn.GetPlayerName) == "function" and pawn:GetPlayerName() or ""
      if name ~= "" and (name:find("Cobra") or name:find("Target") or name:find("bot_") or name:find("b_")) then
        isAI = true
        hasChecked = true
      end
    end
  end)
  if hasChecked then
    markData.AK_IS_BOT = isAI
  end
  return isAI, hasChecked
end

function _G.InitializeAutoHeadHooks()
  pcall(function()
    local EAvatarDamagePosition = import("EAvatarDamagePosition")
    if not EAvatarDamagePosition then
      return
    end
    local modulesToHook = {
      "GameLua.Mod.BaseMod.Common.Weapon.ShootWeaponEntity",
      "GameLua.Logic.Weapon.ShootWeaponEntity"
    }
    for _, path in ipairs(modulesToHook) do
      local hitLogic = package.loaded[path]
      if hitLogic then
        local original_GetHitBodyType = hitLogic.GetHitBodyType
        
        function hitLogic:GetHitBodyType(ImpactResult, InImpactVec)
          if _G.LexusConfig.AutoHead then
            return EAvatarDamagePosition.BigHead
          end
          if original_GetHitBodyType then
            return original_GetHitBodyType(self, ImpactResult, InImpactVec)
          end
        end
        
        local original_GetHitBodyTypeByHitPos = hitLogic.GetHitBodyTypeByHitPos
        
        function hitLogic:GetHitBodyTypeByHitPos(InImpactVec)
          if _G.LexusConfig.AutoHead then
            return EAvatarDamagePosition.BigHead
          end
          if original_GetHitBodyTypeByHitPos then
            return original_GetHitBodyTypeByHitPos(self, InImpactVec)
          end
        end
      end
    end
  end)
end

function _G.ApplyWeaponGlow(PlayerCharacter)
  pcall(function()
    local WeaponManager = PlayerCharacter:GetWeaponManager()
    if not slua.isValid(WeaponManager) then
      return
    end
    local isGlowEnabled = _G.LexusConfig.WeaponGlow
    local LinearColorClass = import("LinearColor") or _G.FLinearColor
    local glowIntensity = 80.0
    local thickness = _G.LexusState.CustomTextData.WeaponGlowThickness or 3
    local colorMode = _G.LexusState.CustomTextData.WeaponGlowColor or 5
    local r, g, b = 1.0, 1.0, 0.0
    if colorMode == 1 then
      r, g, b = 1.0, 0.0, 0.0
    elseif colorMode == 2 then
      r, g, b = 0.0, 1.0, 0.0
    elseif colorMode == 3 then
      r, g, b = 0.0, 0.0, 1.0
    elseif colorMode == 4 then
      r, g, b = 1.0, 1.0, 0.0
    elseif colorMode == 5 then
      local time = os.clock() * 2.0
      r = (math.sin(time) + 1) / 2
      g = (math.sin(time + 2) + 1) / 2
      b = (math.sin(time + 4) + 1) / 2
    end
    local finalColor = LinearColorClass and LinearColorClass(r * glowIntensity, g * glowIntensity, b * glowIntensity, 1.0) or {
      R = r * 255 * glowIntensity,
      G = g * 255 * glowIntensity,
      B = b * 255 * glowIntensity,
      A = 255
    }
    for slot = 1, 3 do
      local Weapon = WeaponManager:GetInventoryWeaponByPropSlot(slot)
      if slua.isValid(Weapon) then
        do
          local ok, meshComponent = pcall(function()
            return import("/Script/Engine.MeshComponent")
          end)
          if ok then
            do
              local ok2, components = pcall(function()
                return Weapon:GetComponentsByClass(meshComponent)
              end)
              if ok2 and components then
                local count = type(components.Num) == "function" and components:Num() or #components
                for i = 1, count do
                  local comp = type(components.Get) == "function" and components:Get(i - 1) or components[i]
                  if slua.isValid(comp) then
                    if isGlowEnabled then
                      pcall(function()
                        comp.UseScopeDistanceCulling = false
                        comp.PrimitiveShadingStrategy = 1
                        comp.ShadingRate = 6
                        if comp.SetDrawIdeaOutline then
                          comp:SetDrawIdeaOutline(true)
                          if comp.OverrideIdeaOutlineColor then
                            comp:OverrideIdeaOutlineColor(true, finalColor)
                          end
                          if comp.OverrideIdeaOutlineThickness then
                            comp:OverrideIdeaOutlineThickness(true, thickness)
                          end
                        elseif comp.SetRenderCustomDepth then
                          comp:SetRenderCustomDepth(true)
                        end
                      end)
                    else
                      pcall(function()
                        if comp.SetDrawIdeaOutline then
                          comp:SetDrawIdeaOutline(false)
                        elseif comp.SetRenderCustomDepth then
                          comp:SetRenderCustomDepth(false)
                        end
                      end)
                    end
                  end
                end
              end
            end
          end
        end
      end
    end
  end)
end

local function GetConfigPaths(fileName)
  local paths = {
    "//storage/emulated/0/Android/data/com.tencent.ig/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Paks/" .. fileName,
    "//storage/emulated/0/Android/data/com.vng.pubgmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Paks/" .. fileName,
    "//storage/emulated/0/Android/data/com.pubg.krmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Paks/" .. fileName,
    "//storage/emulated/0/Android/data/com.rekoo.pubgm/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Paks/" .. fileName,
    "//storage/emulated/0/Android/data/com.pubg.imobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Paks/" .. fileName,
    "/Documents/ShadowTrackerExtra/Saved/Paks/" .. fileName,
    "/Documents/ShadowTrackerExtra/Saved/Paks/puffer_temp/" .. fileName,
    "/com.tencent.ig/Documents/ShadowTrackerExtra/Saved/Paks/" .. fileName,
    "/com.vng.pubgmobile/Documents/ShadowTrackerExtra/Saved/Paks/" .. fileName,
    "/com.pubg.krmobile/Documents/ShadowTrackerExtra/Saved/Paks/" .. fileName,
    "/com.rekoo.pubgm/Documents/ShadowTrackerExtra/Saved/Paks/" .. fileName,
    "/com.pubg.imobile/Documents/ShadowTrackerExtra/Saved/Paks/" .. fileName,
    "ShadowTrackerExtra/Saved/Paks/" .. fileName,
    "../../ShadowTrackerExtra/Saved/Paks/" .. fileName,
    "../../../ShadowTrackerExtra/Saved/Paks/" .. fileName,
    "../../../../ShadowTrackerExtra/Saved/Paks/" .. fileName,
    fileName
  }
  pcall(function()
    if os and os.getenv then
      local homeDir = os.getenv("HOME")
      if homeDir and homeDir ~= "" then
        table.insert(paths, 1, homeDir .. "/Documents/ShadowTrackerExtra/Saved/Paks/" .. fileName)
        table.insert(paths, 2, homeDir .. "/Documents/ShadowTrackerExtra/Saved/Paks/puffer_temp/" .. fileName)
      end
    end
  end)
  return paths
end

local ConfigFileName = "@Lion_ZG_VIP_settings.txt"
_G.LastConfigSaveStr = ""

function _G.SaveModSettings()
  pcall(function()
    local data = [[
return {
LexusConfig = {
]]
    for k, v in pairs(_G.LexusConfig or {}) do
      data = data .. "  [\"" .. tostring(k) .. "\"] = " .. tostring(v) .. ",\n"
    end
    data = data .. [[
},
CustomTextData = {
]]
    if _G.LexusState and _G.LexusState.CustomTextData then
      for k, v in pairs(_G.LexusState.CustomTextData) do
        data = data .. "  [\"" .. tostring(k) .. "\"] = " .. tostring(v) .. ",\n"
      end
    end
    data = data .. [[
}
}]]
    if data == _G.LastConfigSaveStr then
      return
    end
    _G.LastConfigSaveStr = data
    local paths = GetConfigPaths(ConfigFileName)
    for _, path in ipairs(paths) do
      local file = io.open(path, "w")
      if file then
        file:write(data)
        file:close()
        break
      end
    end
  end)
end

function _G.LoadModSettings()
  pcall(function()
    local paths = GetConfigPaths(ConfigFileName)
    local content
    for _, path in ipairs(paths) do
      local file = io.open(path, "r")
      if file then
        content = file:read("*a")
        file:close()
        break
      end
    end
    if content then
      local func = load(content)
      if func then
        local savedData = func()
        if savedData and type(savedData) == "table" then
          if savedData.LexusConfig then
            for k, v in pairs(savedData.LexusConfig) do
              _G.LexusConfig[k] = v
            end
          end
          if savedData.CustomTextData then
            _G.LexusState.CustomTextData = _G.LexusState.CustomTextData or {}
            for k, v in pairs(savedData.CustomTextData) do
              _G.LexusState.CustomTextData[k] = v
            end
          end
        end
      end
    end
    _G.SaveModSettings()
  end)
end

local function AutoSaveLoop()
  pcall(function()
    if _G.SaveModSettings then
      _G.SaveModSettings()
    end
  end)
  pcall(function()
    local okTicker, ticker = pcall(require, "common.time_ticker")
    if okTicker and ticker and ticker.AddTimerOnce then
      ticker.AddTimerOnce(3.0, AutoSaveLoop)
    end
  end)
end

if not _G.ModConfigLoaded then
  _G.LoadModSettings()
  AutoSaveLoop()
  _G.ModConfigLoaded = true
end

function _G.ReadLiveConfig()
  if _G.SaveModSettings then
    _G.SaveModSettings()
  end
end

function _G.InitModMenuTab()
  if _G.ModMenuInitialized then
    return
  end
  _G.ModMenuInitialized = true
  
  local function T(vnText, enText)
    return _G.LexusLang == "EN" and enText or vnText
  end
  
  _G.LexusState.CustomTextData = _G.LexusState.CustomTextData or {
    OuterSpeed = 10,
    InnerSpeed = 10,
    OuterRecoil = 0,
    HRecoil = 0.3,
    VRecoil = 0.3,
    MagicHead = 1.0,
    MagicBody = 1.0,
    MagicLegs = 1.0,
    IpadViewFOV = 120,
    AimTouchHipPrio = 1,
    AimTouchHipBone = 1,
    AimTouchHipCond = 1,
    AimTouchHipSpeed = 50,
    AimTouchHipFOV = 30,
    AimTouchHipDist = 250,
    AimTouchSGPrio = 1,
    AimTouchSGBone = 2,
    AimTouchSGCond = 1,
    AimTouchSGSpeed = 80,
    AimTouchSGFOV = 40,
    AimTouchSGDist = 30,
    AimTouchScopePrio = 1,
    AimTouchScopeBone = 2,
    AimTouchScopeCond = 1,
    AimTouchScopeSpeed = 40,
    AimTouchScopeFOV = 20,
    AimTouchScopeDist = 300,
    AimTouchScopePred = 0,
    AimTouchScopeRecoil = 0,
    AimTouchSniperPrio = 1,
    AimTouchSniperBone = 1,
    AimTouchSniperCond = 2,
    AimTouchSniperSpeed = 30,
    AimTouchSniperFOV = 20,
    AimTouchSniperDist = 400,
    AimTouchSniperPred = 0,
    AimTouchMortarPred = 0,
    AimTouchMortarFOV = 360,
    BugManRatio = 133,
    FastCarSpeed = 2000,
    WeaponGlowThickness = 3,
    WeaponGlowColor = 5,
    ColorV3Hidden = 1,
    ColorV3Visible = 2,
    ColorV3Thickness = 4,
    OutlineColor = 4
  }
  local LocUtil = _G.LocUtil
  if not LocUtil and package.loaded["client.common.LocUtil"] then
    LocUtil = require("client.common.LocUtil")
  end
  local FakeTextMap = {
    [999000] = T(" PREMIUM MOD PAK LUA BY @GUDU @GUDUXZOULOBB \226\128\162"),
    [999001] = T("ESP MENU"),
    [999002] = T("AIMBOT MENU"),
    [999003] = T("AIMBOT V2 MENU"),
    [999004] = T("COMBAT MENU"),
    [999005] = T("SKIN MENU"),
    [999006] = T("ESP 2 MENU")
  }
  if LocUtil and not LocUtil._IsModMenuHooked_V2 then
    local hookFuncs = {
      "GetLocalizeResStr",
      "GetText",
      "GetTextByID",
      "GetLocalText",
      "GetLocalizeStr"
    }
    for _, funcName in ipairs(hookFuncs) do
      if LocUtil[funcName] then
        local old_func = LocUtil[funcName]
        LocUtil[funcName] = function(id)
          if FakeTextMap[id] then
            return FakeTextMap[id]
          end
          if type(id) == "string" and not tonumber(id) then
            return id
          end
          if old_func then
            return old_func(id)
          end
          return ""
        end
      end
    end
    LocUtil._IsModMenuHooked_V2 = true
  end
  local SettingPageDefine = require("client.logic.NewSetting.SettingPageDefine")
  local SettingCatalog = require("client.logic.NewSetting.SettingCatalog")
  if not SettingPageDefine.ModMenu then
    local AliasMap = require("client.slua.umg.NewSetting.Item.AliasMap")
    local StackESP = {
      {
        Key = "ModMenu_EspEgg",
        UI = AliasMap.Switcher,
        Text = "Lucky Egg ESP - ON/OFF",
        GetFunc = function()
          return _G.LexusConfig.EspLuckyEgg
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.EspLuckyEgg = v
          if _G.YtMursleenConfig then
            _G.YtMursleenConfig.EspLuckyEgg = v
          end
          return true
        end
      },
      {
        Key = "ModMenu_ESP1",
        UI = AliasMap.Switcher,
        Text = T("@Lion_ZG", "ESP Type 1 (360 Alert-HP-Name)"),
        GetFunc = function()
          return _G.LexusConfig.EspVip
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.EspVip = v
          return true
        end
      },
      {
        Key = "ModMenu_ESP2",
        UI = AliasMap.Switcher,
        Text = T("ESP Type 2 (Distance Meter)"),
        GetFunc = function()
          return _G.LexusConfig.EspDistance
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.EspDistance = v
          return true
        end
      },
      {
        Key = "ModMenu_ESP3_Ex",
        UI = AliasMap.TitleSwitcher,
        Text = T("\226\150\182 ESP Type 3 (Vertical HP & Name)"),
        ExpandIndex = 0,
        GetFunc = function()
          return _G.LexusConfig.EspVipPro
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.EspVipPro = v
          return true
        end
      },
      {
        Key = "ModMenu_ESP3_Name",
        UI = AliasMap.Switcher,
        Text = T(" Show Player Name "),
        ExpandHandle = "ModMenu_ESP3_Ex",
        GetFunc = function()
          return _G.LexusConfig.Esp3ShowName
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.Esp3ShowName = v
          return true
        end
      },
      {
        Key = "ModMenu_ESP3_HP",
        UI = AliasMap.Switcher,
        Text = T(" Show Vertical HP Bar - "),
        ExpandHandle = "ModMenu_ESP3_Ex",
        GetFunc = function()
          return _G.LexusConfig.Esp3ShowHP
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.Esp3ShowHP = v
          return true
        end
      },
      {
        Key = "ModMenu_ESP4",
        UI = AliasMap.Switcher,
        Text = T("ESP Type 4 Radar 360"),
        GetFunc = function()
          return _G.LexusConfig.EspRadar
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.EspRadar = v
          return true
        end
      },
      {
        Key = "ModMenu_ESP5",
        UI = AliasMap.Switcher,
        Text = T("ESP Type 5 Box ESP"),
        GetFunc = function()
          return _G.LexusConfig.EspLoai5
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.EspLoai5 = v
          return true
        end
      },
      {
        Key = "ModMenu_ESP6",
        UI = AliasMap.Switcher,
        Text = T("ESP Type 6 Skeleton"),
        GetFunc = function()
          return _G.LexusConfig.EspLoai6
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.EspLoai6 = v
          return true
        end
      },
      {
        Key = "ModMenu_ESP7_Ex",
        UI = AliasMap.TitleSwitcher,
        Text = T("\226\150\182 ESP Type 7 Detail Info"),
        ExpandIndex = 0,
        GetFunc = function()
          return _G.LexusConfig.EspLoai7
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.EspLoai7 = v
          return true
        end
      },
      {
        Key = "ModMenu_ESP7_SoLuong",
        UI = AliasMap.Switcher,
        Text = T(" Show Enemies Count Around "),
        ExpandHandle = "ModMenu_ESP7_Ex",
        GetFunc = function()
          return _G.LexusConfig.Esp7_SoLuong
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.Esp7_SoLuong = v
          return true
        end
      },
      {
        Key = "ModMenu_ESP7_VuKhi",
        UI = AliasMap.Switcher,
        Text = T(" Show Enemy Weapon "),
        ExpandHandle = "ModMenu_ESP7_Ex",
        GetFunc = function()
          return _G.LexusConfig.Esp7_VuKhi
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.Esp7_VuKhi = v
          return true
        end
      },
      {
        Key = "ModMenu_ESP7_TuThe",
        UI = AliasMap.Switcher,
        Text = T(" Show Posture (Stand/Crouch/Prone) "),
        ExpandHandle = "ModMenu_ESP7_Ex",
        GetFunc = function()
          return _G.LexusConfig.Esp7_TuThe
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.Esp7_TuThe = v
          return true
        end
      },
      {
        Key = "ModMenu_ESP8",
        UI = AliasMap.Switcher,
        Text = T("ESP Type 8 (Head HP Bar) - "),
        GetFunc = function()
          return _G.LexusConfig.EspLoai8
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.EspLoai8 = v
          return true
        end
      },
      {
        Key = "ModMenu_ESPAntenna",
        UI = AliasMap.Switcher,
        Text = T("Antenna ESP - "),
        GetFunc = function()
          return _G.LexusConfig.EspAntenna
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.EspAntenna = v
          return true
        end
      },
      {
        Key = "ModMenu_ESPOutline_Ex",
        UI = AliasMap.TitleSwitcher,
        Text = T("\226\150\182 Outline ESP (HDR supported) - "),
        ExpandIndex = 0,
        GetFunc = function()
          return _G.LexusConfig.EspOutline
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.EspOutline = v
          return true
        end
      },
      {
        Key = "ModMenu_ESPOutline_Color",
        UI = AliasMap.Slider,
        Text = T(" Color (1:Red 2:Green 3:Blue 4:Yelow 5:Purple 6: White) - "),
        ExpandHandle = "ModMenu_ESPOutline_Ex",
        MinValue = 1,
        MaxValue = 6,
        GetFunc = function()
          return _G.LexusState.CustomTextData.OutlineColor or 4
        end,
        SetFunc = function(c, v)
          _G.LexusState.CustomTextData.OutlineColor = v
          return true
        end
      },
      {
        Key = "ModMenu_ESPOutline_Thickness",
        UI = AliasMap.Slider,
        Text = T("   Outline Thickness - "),
        ExpandHandle = "ModMenu_ESPOutline_Ex",
        MinValue = 1,
        MaxValue = 20,
        min = 1,
        max = 20,
        GetFunc = function()
          return _G.LexusConfig.OutlineThickness
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.OutlineThickness = v
          return true
        end
      }
    }
    local StackAimbotV2 = {
      {
        Key = "ModMenu_AT_Ex",
        UI = AliasMap.TitleSwitcher,
        Text = T("\226\150\182 Enable Custom Aimbot V2"),
        ExpandIndex = 0,
        GetFunc = function()
          return _G.LexusConfig.AimTouchEnable
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.AimTouchEnable = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_Hip_Ex",
        UI = AliasMap.TitleSwitcher,
        Text = T("   \226\150\182 Hipfire Aimbot"),
        ExpandHandle = "ModMenu_AT_Ex",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.LexusConfig.AimTouchHipfire
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.AimTouchHipfire = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_Hip_IgKnock",
        UI = AliasMap.Switcher,
        Text = T("      Ignore Knocked"),
        ExpandHandle = "ModMenu_AT_Hip_Ex",
        GetFunc = function()
          return _G.LexusConfig.AimTouchHipIgKnock
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.AimTouchHipIgKnock = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_Hip_IgBot",
        UI = AliasMap.Switcher,
        Text = T("      Ignore Bots"),
        ExpandHandle = "ModMenu_AT_Hip_Ex",
        GetFunc = function()
          return _G.LexusConfig.AimTouchHipIgBot
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.AimTouchHipIgBot = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_Hip_Vis",
        UI = AliasMap.Switcher,
        Text = T("      Visibility Check"),
        ExpandHandle = "ModMenu_AT_Hip_Ex",
        GetFunc = function()
          return _G.LexusConfig.AimTouchHipVisCheck
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.AimTouchHipVisCheck = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_Hip_Prio",
        UI = AliasMap.Slider,
        Text = T("   Priority (1:Crosshair 2:Distance 3:HP)"),
        ExpandHandle = "ModMenu_AT_Hip_Ex",
        MinValue = 1,
        MaxValue = 4,
        min = 1,
        max = 4,
        Min = 1,
        Max = 4,
        GetFunc = function()
          return _G.LexusState.CustomTextData.AimTouchHipPrio or 1
        end,
        SetFunc = function(c, v)
          local val = math.floor(v + 0.5)
          if val < 1 then
            val = 1
          end
          if 4 < val then
            val = 4
          end
          _G.LexusState.CustomTextData.AimTouchHipPrio = val
          return true
        end
      },
      {
        Key = "ModMenu_AT_Hip_Bone",
        UI = AliasMap.Slider,
        Text = T("  Bone (1:Head 2:Chest 3:Stomach 4:Pelvis)"),
        ExpandHandle = "ModMenu_AT_Hip_Ex",
        MinValue = 1,
        MaxValue = 4,
        min = 1,
        max = 4,
        Min = 1,
        Max = 4,
        GetFunc = function()
          return _G.LexusState.CustomTextData.AimTouchHipBone or 1
        end,
        SetFunc = function(c, v)
          local val = math.floor(v + 0.5)
          if val < 1 then
            val = 1
          end
          if 4 < val then
            val = 4
          end
          _G.LexusState.CustomTextData.AimTouchHipBone = val
          return true
        end
      },
      {
        Key = "ModMenu_AT_Hip_Cond",
        UI = AliasMap.Slider,
        Text = T(" Trigger (1:On Fire, 2:Always)"),
        ExpandHandle = "ModMenu_AT_Hip_Ex",
        MinValue = 1,
        MaxValue = 2,
        min = 1,
        max = 2,
        Min = 1,
        Max = 2,
        GetFunc = function()
          return _G.LexusState.CustomTextData.AimTouchHipCond or 1
        end,
        SetFunc = function(c, v)
          local val = math.floor(v + 0.5)
          if val < 1 then
            val = 1
          end
          if 2 < val then
            val = 2
          end
          _G.LexusState.CustomTextData.AimTouchHipCond = val
          return true
        end
      },
      {
        Key = "ModMenu_AT_Hip_Spd",
        UI = AliasMap.Slider,
        Text = T(" Smoothness / Speed (1-100)"),
        ExpandHandle = "ModMenu_AT_Hip_Ex",
        MinValue = 1,
        MaxValue = 100,
        min = 1,
        max = 100,
        GetFunc = function()
          return _G.LexusState.CustomTextData.AimTouchHipSpeed or 50
        end,
        SetFunc = function(c, v)
          _G.LexusState.CustomTextData.AimTouchHipSpeed = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_Hip_FOV",
        UI = AliasMap.Slider,
        Text = T(" FOV Radius (1-100)"),
        ExpandHandle = "ModMenu_AT_Hip_Ex",
        MinValue = 1,
        MaxValue = 100,
        min = 1,
        max = 100,
        GetFunc = function()
          return _G.LexusState.CustomTextData.AimTouchHipFOV or 30
        end,
        SetFunc = function(c, v)
          _G.LexusState.CustomTextData.AimTouchHipFOV = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_Hip_Dist",
        UI = AliasMap.Slider,
        Text = T(" Distance Limit (1-500m)"),
        ExpandHandle = "ModMenu_AT_Hip_Ex",
        MinValue = 1,
        MaxValue = 100,
        min = 1,
        max = 100,
        GetFunc = function()
          return math.floor((_G.LexusState.CustomTextData.AimTouchHipDist or 250) / 5)
        end,
        SetFunc = function(c, v)
          _G.LexusState.CustomTextData.AimTouchHipDist = v * 5
          return true
        end
      },
      {
        Key = "ModMenu_AT_SG_Ex",
        UI = AliasMap.TitleSwitcher,
        Text = T(" \226\150\182 Shotgun Aimbot"),
        ExpandHandle = "ModMenu_AT_Ex",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.LexusConfig.AimTouchSG
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.AimTouchSG = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_SG_AutoFire",
        UI = AliasMap.Switcher,
        Text = T(" Auto Fire"),
        ExpandHandle = "ModMenu_AT_SG_Ex",
        GetFunc = function()
          return _G.LexusConfig.AimTouchSGAutoFire
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.AimTouchSGAutoFire = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_SG_IgKnock",
        UI = AliasMap.Switcher,
        Text = T(" Ignore Knocked"),
        ExpandHandle = "ModMenu_AT_SG_Ex",
        GetFunc = function()
          return _G.LexusConfig.AimTouchSGIgKnock
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.AimTouchSGIgKnock = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_SG_IgBot",
        UI = AliasMap.Switcher,
        Text = T(" Ignore Bots"),
        ExpandHandle = "ModMenu_AT_SG_Ex",
        GetFunc = function()
          return _G.LexusConfig.AimTouchSGIgBot
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.AimTouchSGIgBot = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_SG_Vis",
        UI = AliasMap.Switcher,
        Text = T(" Visibility Check"),
        ExpandHandle = "ModMenu_AT_SG_Ex",
        GetFunc = function()
          return _G.LexusConfig.AimTouchSGVisCheck
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.AimTouchSGVisCheck = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_SG_Prio",
        UI = AliasMap.Slider,
        Text = T("  Priority (1:Crosshair 2:Distance 3:HP)"),
        ExpandHandle = "ModMenu_AT_SG_Ex",
        MinValue = 1,
        MaxValue = 4,
        min = 1,
        max = 4,
        Min = 1,
        Max = 4,
        GetFunc = function()
          return _G.LexusState.CustomTextData.AimTouchSGPrio or 1
        end,
        SetFunc = function(c, v)
          local val = math.floor(v + 0.5)
          if val < 1 then
            val = 1
          end
          if 4 < val then
            val = 4
          end
          _G.LexusState.CustomTextData.AimTouchSGPrio = val
          return true
        end
      },
      {
        Key = "ModMenu_AT_SG_Bone",
        UI = AliasMap.Slider,
        Text = T(" Bone (1:Head 2:Chest 3:Stomach 4:Pelvis)"),
        ExpandHandle = "ModMenu_AT_SG_Ex",
        MinValue = 1,
        MaxValue = 4,
        min = 1,
        max = 4,
        Min = 1,
        Max = 4,
        GetFunc = function()
          return _G.LexusState.CustomTextData.AimTouchSGBone or 2
        end,
        SetFunc = function(c, v)
          local val = math.floor(v + 0.5)
          if val < 1 then
            val = 1
          end
          if 4 < val then
            val = 4
          end
          _G.LexusState.CustomTextData.AimTouchSGBone = val
          return true
        end
      },
      {
        Key = "ModMenu_AT_SG_Cond",
        UI = AliasMap.Slider,
        Text = T(" Trigger (1:On Fire, 2:Always)"),
        ExpandHandle = "ModMenu_AT_SG_Ex",
        MinValue = 1,
        MaxValue = 2,
        min = 1,
        max = 2,
        Min = 1,
        Max = 2,
        GetFunc = function()
          return _G.LexusState.CustomTextData.AimTouchSGCond or 1
        end,
        SetFunc = function(c, v)
          local val = math.floor(v + 0.5)
          if val < 1 then
            val = 1
          end
          if 2 < val then
            val = 2
          end
          _G.LexusState.CustomTextData.AimTouchSGCond = val
          return true
        end
      },
      {
        Key = "ModMenu_AT_SG_Spd",
        UI = AliasMap.Slider,
        Text = T(" Smoothness / Speed (1-100)"),
        ExpandHandle = "ModMenu_AT_SG_Ex",
        MinValue = 1,
        MaxValue = 100,
        min = 1,
        max = 100,
        GetFunc = function()
          return _G.LexusState.CustomTextData.AimTouchSGSpeed or 80
        end,
        SetFunc = function(c, v)
          _G.LexusState.CustomTextData.AimTouchSGSpeed = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_SG_FOV",
        UI = AliasMap.Slider,
        Text = T(" FOV Radius (1-100)"),
        ExpandHandle = "ModMenu_AT_SG_Ex",
        MinValue = 1,
        MaxValue = 100,
        min = 1,
        max = 100,
        GetFunc = function()
          return _G.LexusState.CustomTextData.AimTouchSGFOV or 40
        end,
        SetFunc = function(c, v)
          _G.LexusState.CustomTextData.AimTouchSGFOV = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_SG_Dist",
        UI = AliasMap.Slider,
        Text = T(" Distance Limit (1-100m)"),
        ExpandHandle = "ModMenu_AT_SG_Ex",
        MinValue = 1,
        MaxValue = 100,
        min = 1,
        max = 100,
        GetFunc = function()
          return _G.LexusState.CustomTextData.AimTouchSGDist or 30
        end,
        SetFunc = function(c, v)
          _G.LexusState.CustomTextData.AimTouchSGDist = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_ScopeAll_Ex",
        UI = AliasMap.TitleSwitcher,
        Text = T(" \226\150\182 Scope Aimbot"),
        ExpandHandle = "ModMenu_AT_Ex",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.LexusConfig.AimTouchScopeAll
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.AimTouchScopeAll = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_ScopeAll_IgKnock",
        UI = AliasMap.Switcher,
        Text = T("  Ignore Knocked"),
        ExpandHandle = "ModMenu_AT_ScopeAll_Ex",
        GetFunc = function()
          return _G.LexusConfig.AimTouchScopeIgKnock
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.AimTouchScopeIgKnock = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_ScopeAll_IgBot",
        UI = AliasMap.Switcher,
        Text = T(" Ignore Bots"),
        ExpandHandle = "ModMenu_AT_ScopeAll_Ex",
        GetFunc = function()
          return _G.LexusConfig.AimTouchScopeIgBot
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.AimTouchScopeIgBot = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_ScopeAll_Vis",
        UI = AliasMap.Switcher,
        Text = T(" Visibility Check"),
        ExpandHandle = "ModMenu_AT_ScopeAll_Ex",
        GetFunc = function()
          return _G.LexusConfig.AimTouchScopeVisCheck
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.AimTouchScopeVisCheck = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_ScopeAll_Prio",
        UI = AliasMap.Slider,
        Text = T(" Priority (1:Crosshair 2:Distance 3:HP)"),
        ExpandHandle = "ModMenu_AT_ScopeAll_Ex",
        MinValue = 1,
        MaxValue = 4,
        min = 1,
        max = 4,
        Min = 1,
        Max = 4,
        GetFunc = function()
          return _G.LexusState.CustomTextData.AimTouchScopePrio or 1
        end,
        SetFunc = function(c, v)
          local val = math.floor(v + 0.5)
          if val < 1 then
            val = 1
          end
          if 4 < val then
            val = 4
          end
          _G.LexusState.CustomTextData.AimTouchScopePrio = val
          return true
        end
      },
      {
        Key = "ModMenu_AT_ScopeAll_Bone",
        UI = AliasMap.Slider,
        Text = T("  Bone (1:Head 2:Chest 3:Stomach 4:Pelvis)"),
        ExpandHandle = "ModMenu_AT_ScopeAll_Ex",
        MinValue = 1,
        MaxValue = 4,
        min = 1,
        max = 4,
        Min = 1,
        Max = 4,
        GetFunc = function()
          return _G.LexusState.CustomTextData.AimTouchScopeBone or 2
        end,
        SetFunc = function(c, v)
          local val = math.floor(v + 0.5)
          if val < 1 then
            val = 1
          end
          if 4 < val then
            val = 4
          end
          _G.LexusState.CustomTextData.AimTouchScopeBone = val
          return true
        end
      },
      {
        Key = "ModMenu_AT_ScopeAll_Cond",
        UI = AliasMap.Slider,
        Text = T("    Trigger (1:On Fire, 2:Always)"),
        ExpandHandle = "ModMenu_AT_ScopeAll_Ex",
        MinValue = 1,
        MaxValue = 2,
        min = 1,
        max = 2,
        Min = 1,
        Max = 2,
        GetFunc = function()
          return _G.LexusState.CustomTextData.AimTouchScopeCond or 1
        end,
        SetFunc = function(c, v)
          local val = math.floor(v + 0.5)
          if val < 1 then
            val = 1
          end
          if 2 < val then
            val = 2
          end
          _G.LexusState.CustomTextData.AimTouchScopeCond = val
          return true
        end
      },
      {
        Key = "ModMenu_AT_ScopeAll_Spd",
        UI = AliasMap.Slider,
        Text = T(" Smoothness / Speed (1-100)"),
        ExpandHandle = "ModMenu_AT_ScopeAll_Ex",
        MinValue = 1,
        MaxValue = 100,
        min = 1,
        max = 100,
        GetFunc = function()
          return _G.LexusState.CustomTextData.AimTouchScopeSpeed or 40
        end,
        SetFunc = function(c, v)
          _G.LexusState.CustomTextData.AimTouchScopeSpeed = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_ScopeAll_FOV",
        UI = AliasMap.Slider,
        Text = T("  FOV Radius (1-100)"),
        ExpandHandle = "ModMenu_AT_ScopeAll_Ex",
        MinValue = 1,
        MaxValue = 100,
        min = 1,
        max = 100,
        GetFunc = function()
          return _G.LexusState.CustomTextData.AimTouchScopeFOV or 20
        end,
        SetFunc = function(c, v)
          _G.LexusState.CustomTextData.AimTouchScopeFOV = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_ScopeAll_Dist",
        UI = AliasMap.Slider,
        Text = T(" Distance Limit (1-500m)"),
        ExpandHandle = "ModMenu_AT_ScopeAll_Ex",
        MinValue = 1,
        MaxValue = 100,
        min = 1,
        max = 100,
        GetFunc = function()
          return math.floor((_G.LexusState.CustomTextData.AimTouchScopeDist or 300) / 5)
        end,
        SetFunc = function(c, v)
          _G.LexusState.CustomTextData.AimTouchScopeDist = v * 5
          return true
        end
      },
      {
        Key = "ModMenu_AT_ScopeAll_Pred",
        UI = AliasMap.Slider,
        Text = T(" Prediction Value"),
        ExpandHandle = "ModMenu_AT_ScopeAll_Ex",
        MinValue = 0,
        MaxValue = 100,
        min = 0,
        max = 100,
        GetFunc = function()
          return _G.LexusState.CustomTextData.AimTouchScopePred or 0
        end,
        SetFunc = function(c, v)
          _G.LexusState.CustomTextData.AimTouchScopePred = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_ScopeAll_Recoil",
        UI = AliasMap.Slider,
        Text = T(" Auto Recoil Comp."),
        ExpandHandle = "ModMenu_AT_ScopeAll_Ex",
        MinValue = 0,
        MaxValue = 50,
        min = 0,
        max = 50,
        GetFunc = function()
          return _G.LexusState.CustomTextData.AimTouchScopeRecoil or 0
        end,
        SetFunc = function(c, v)
          _G.LexusState.CustomTextData.AimTouchScopeRecoil = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_Sniper_Ex",
        UI = AliasMap.TitleSwitcher,
        Text = T(" \226\150\182 Sniper Aimbot"),
        ExpandHandle = "ModMenu_AT_Ex",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.LexusConfig.AimTouchScopeSniper
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.AimTouchScopeSniper = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_Sniper_IgKnock",
        UI = AliasMap.Switcher,
        Text = T("  Ignore Knocked"),
        ExpandHandle = "ModMenu_AT_Sniper_Ex",
        GetFunc = function()
          return _G.LexusConfig.AimTouchSniperIgKnock
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.AimTouchSniperIgKnock = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_Sniper_IgBot",
        UI = AliasMap.Switcher,
        Text = T("  Ignore Bots"),
        ExpandHandle = "ModMenu_AT_Sniper_Ex",
        GetFunc = function()
          return _G.LexusConfig.AimTouchSniperIgBot
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.AimTouchSniperIgBot = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_Sniper_Vis",
        UI = AliasMap.Switcher,
        Text = T("  Visibility Check"),
        ExpandHandle = "ModMenu_AT_Sniper_Ex",
        GetFunc = function()
          return _G.LexusConfig.AimTouchSniperVisCheck
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.AimTouchSniperVisCheck = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_Sniper_Prio",
        UI = AliasMap.Slider,
        Text = T(" Priority (1:Crosshair 2:Distance 3:HP)"),
        ExpandHandle = "ModMenu_AT_Sniper_Ex",
        MinValue = 1,
        MaxValue = 4,
        min = 1,
        max = 4,
        Min = 1,
        Max = 4,
        GetFunc = function()
          return _G.LexusState.CustomTextData.AimTouchSniperPrio or 1
        end,
        SetFunc = function(c, v)
          local val = math.floor(v + 0.5)
          if val < 1 then
            val = 1
          end
          if 4 < val then
            val = 4
          end
          _G.LexusState.CustomTextData.AimTouchSniperPrio = val
          return true
        end
      },
      {
        Key = "ModMenu_AT_Sniper_Bone",
        UI = AliasMap.Slider,
        Text = T(" Bone (1:Head 2:Chest 3:Stomach 4:Pelvis)"),
        ExpandHandle = "ModMenu_AT_Sniper_Ex",
        MinValue = 1,
        MaxValue = 4,
        min = 1,
        max = 4,
        Min = 1,
        Max = 4,
        GetFunc = function()
          return _G.LexusState.CustomTextData.AimTouchSniperBone or 1
        end,
        SetFunc = function(c, v)
          local val = math.floor(v + 0.5)
          if val < 1 then
            val = 1
          end
          if 4 < val then
            val = 4
          end
          _G.LexusState.CustomTextData.AimTouchSniperBone = val
          return true
        end
      },
      {
        Key = "ModMenu_AT_Sniper_Cond",
        UI = AliasMap.Slider,
        Text = T(" Trigger (1:On Fire, 2:Always)"),
        ExpandHandle = "ModMenu_AT_Sniper_Ex",
        MinValue = 1,
        MaxValue = 2,
        min = 1,
        max = 2,
        Min = 1,
        Max = 2,
        GetFunc = function()
          return _G.LexusState.CustomTextData.AimTouchSniperCond or 2
        end,
        SetFunc = function(c, v)
          local val = math.floor(v + 0.5)
          if val < 1 then
            val = 1
          end
          if 2 < val then
            val = 2
          end
          _G.LexusState.CustomTextData.AimTouchSniperCond = val
          return true
        end
      },
      {
        Key = "ModMenu_AT_Sniper_Spd",
        UI = AliasMap.Slider,
        Text = T(" Smoothness / Speed (1-100)"),
        ExpandHandle = "ModMenu_AT_Sniper_Ex",
        MinValue = 1,
        MaxValue = 100,
        min = 1,
        max = 100,
        GetFunc = function()
          return _G.LexusState.CustomTextData.AimTouchSniperSpeed or 30
        end,
        SetFunc = function(c, v)
          _G.LexusState.CustomTextData.AimTouchSniperSpeed = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_Sniper_FOV",
        UI = AliasMap.Slider,
        Text = T(" FOV Radius (1-100)"),
        ExpandHandle = "ModMenu_AT_Sniper_Ex",
        MinValue = 1,
        MaxValue = 100,
        min = 1,
        max = 100,
        GetFunc = function()
          return _G.LexusState.CustomTextData.AimTouchSniperFOV or 20
        end,
        SetFunc = function(c, v)
          _G.LexusState.CustomTextData.AimTouchSniperFOV = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_Sniper_Dist",
        UI = AliasMap.Slider,
        Text = T(" Distance Limit (1-500m)"),
        ExpandHandle = "ModMenu_AT_Sniper_Ex",
        MinValue = 1,
        MaxValue = 100,
        min = 1,
        max = 100,
        GetFunc = function()
          return math.floor((_G.LexusState.CustomTextData.AimTouchSniperDist or 400) / 5)
        end,
        SetFunc = function(c, v)
          _G.LexusState.CustomTextData.AimTouchSniperDist = v * 5
          return true
        end
      },
      {
        Key = "ModMenu_AT_Sniper_Pred",
        UI = AliasMap.Slider,
        Text = T(" Prediction Value (0-100)"),
        ExpandHandle = "ModMenu_AT_Sniper_Ex",
        MinValue = 0,
        MaxValue = 100,
        min = 0,
        max = 100,
        GetFunc = function()
          return _G.LexusState.CustomTextData.AimTouchSniperPred or 0
        end,
        SetFunc = function(c, v)
          _G.LexusState.CustomTextData.AimTouchSniperPred = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_Mortar_Ex",
        UI = AliasMap.TitleSwitcher,
        Text = T("\226\150\182 Mortar Aimbot"),
        ExpandHandle = "ModMenu_AT_Ex",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.LexusConfig.AimTouchMortar
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.AimTouchMortar = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_Mortar_FOV",
        UI = AliasMap.Slider,
        Text = T("  FOV Radius (1-360)"),
        ExpandHandle = "ModMenu_AT_Mortar_Ex",
        MinValue = 1,
        MaxValue = 360,
        min = 1,
        max = 360,
        GetFunc = function()
          return _G.LexusState.CustomTextData.AimTouchMortarFOV or 360
        end,
        SetFunc = function(c, v)
          _G.LexusState.CustomTextData.AimTouchMortarFOV = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_Mortar_Pred",
        UI = AliasMap.Slider,
        Text = T("  Prediction Value (0-100)"),
        ExpandHandle = "ModMenu_AT_Mortar_Ex",
        MinValue = 0,
        MaxValue = 100,
        min = 0,
        max = 100,
        GetFunc = function()
          return _G.LexusState.CustomTextData.AimTouchMortarPred or 0
        end,
        SetFunc = function(c, v)
          _G.LexusState.CustomTextData.AimTouchMortarPred = v
          return true
        end
      }
    }
    local StackSkin = {
      {
        Key = "ModMenu_ModEmote",
        UI = AliasMap.Switcher,
        Text = T("M\225\187\159 Kh\195\179a Full H\195\160nh \196\144\225\187\153ng VIP (Emotes)", "Unlock All VIP Emotes"),
        GetFunc = function()
          return _G.LexusConfig.ModEmote
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.ModEmote = v
          return true
        end
      },
      {
        Key = "ModMenu_ModSkin",
        UI = AliasMap.Switcher,
        Text = T("H\225\187\135 Th\225\187\145ng Mod Skin VIP (M\225\187\159 t\195\186i \196\145\225\187\147 ch\225\187\141n)", "VIP Mod Skin System (Open inventory)"),
        GetFunc = function()
          return _G.LexusConfig.ModSkin
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.ModSkin = v
          pcall(function()
            if not v then
              return
            end
            local CU = _G.__CrewUniform1400708
            if CU then
              if CU.start then
                CU.start()
              end
              if CU.inject then
                CU.inject(true)
              end
              if CU.applySavedPersist then
                CU.applySavedPersist()
              end
              if CU.tick then
                CU.tick(true)
              end
            end
            if _G.AddOutfit and _G.AddOutfit.applyModSkinNow then
              _G.AddOutfit.applyModSkinNow()
            end
          end)
          return true
        end
      },
      {
        Key = "ModMenu_SkinDeadBox",
        UI = AliasMap.Switcher,
        Text = T("Skin H\195\178m X\195\161c (\196\130n theo skin S\195\186ng/Xe)", "Deadbox Skin (Sync with Weapon)"),
        GetFunc = function()
          return _G.LexusConfig.SkinDeadBox
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.SkinDeadBox = v
          return true
        end
      },
      {
        Key = "ModMenu_SkinAttachment",
        UI = AliasMap.Switcher,
        Text = T("Skin Ph\225\187\165 Ki\225\187\135n S\195\186ng (N\195\178ng, Tay c\225\186\167m...)", "Weapon Attachment Skin"),
        GetFunc = function()
          return _G.LexusConfig.SkinAttachment
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.SkinAttachment = v
          return true
        end
      },
      {
        Key = "ModMenu_KillMessage",
        UI = AliasMap.Switcher,
        Text = T("Kill Messenger VIP", "VIP Kill Messenger"),
        GetFunc = function()
          return _G.LexusConfig.KillMessage
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.KillMessage = v
          return true
        end
      },
      {
        Key = "ModMenu_KillCountUI",
        UI = AliasMap.Switcher,
        Text = T("B\225\187\153 \196\144\225\186\191m Kill (Hi\225\187\131n th\225\187\139 s\225\187\145 Kill v\197\169 kh\195\173)", "Kill Counter UI"),
        GetFunc = function()
          return _G.LexusConfig.KillCountUI
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.KillCountUI = v
          return true
        end
      },
      {
        Key = "ModMenu_SkinOpenLink",
        UI = AliasMap.Switcher,
        Text = T("H\198\176\225\187\155ng D\225\186\171n Mod Skin M\197\169/Balo (Link)", "Mod Skin Guide (Link)"),
        GetFunc = function()
          return _G.LexusConfig.SkinOpenLink
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.SkinOpenLink = v
          if v == true then
            pcall(function()
              local Web = require("client.slua.logic.url.logic_webview_sdk")
              if Web and Web.OpenURL then
                Web:OpenURL("https://t.me/Lion_ZG")
              end
            end)
          end
          return true
        end
      }
    }
    local StackCombat = {
      {
        Key = "ModMenu_Ipad_Ex",
        UI = AliasMap.TitleSwitcher,
        Text = T("\226\150\182 Ipad View", "\226\150\182 Ipad View"),
        ExpandIndex = 0,
        GetFunc = function()
          return _G.LexusConfig.IpadView
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.IpadView = v
          return true
        end
      },
      {
        Key = "ModMenu_Ipad_FOV",
        UI = AliasMap.Slider,
        Text = T(" FOV Value"),
        ExpandHandle = "ModMenu_Ipad_Ex",
        MinValue = 1,
        MaxValue = 100,
        min = 1,
        max = 100,
        GetFunc = function()
          return (_G.LexusState.CustomTextData.IpadViewFOV or 120) - 90
        end,
        SetFunc = function(c, v)
          _G.LexusState.CustomTextData.IpadViewFOV = 90 + v
          return true
        end
      },
      {
        Key = "ModMenu_165FPS",
        UI = AliasMap.Switcher,
        Text = T("FPS M\198\176\225\187\163t (T\225\186\175t VSync)", "Smooth FPS (No VSync)"),
        GetFunc = function()
          return _G.LexusConfig.UnlockFPS
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.UnlockFPS = v
          _G.LexusState.GraphicsUnlocked = false
          _G.LexusState.SmoothFPSApplied = false
          if _G.LexusState.SmoothFPSAppliedTarget then
            _G.LexusState.SmoothFPSAppliedTarget = 0
          end
          return true
        end
      },
      {
        Key = "ModMenu_ColorBodyNew",
        UI = AliasMap.Switcher,
        Text = T("NEW ENGINE CHAMS (Red/Green)"),
        GetFunc = function()
          return _G.LexusConfig.ColorBodyNew
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.ColorBodyNew = v
          return true
        end
      }
    }
    local StackESPV2 = {
      {
        Key = "ModMenu_ESP9_Ex",
        UI = AliasMap.TitleSwitcher,
        Text = T("\226\150\182 ESP VIP (RedBox & Marker)"),
        ExpandIndex = 0,
        GetFunc = function()
          return _G.LexusConfig.EspLoai9
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.EspLoai9 = v
          return true
        end
      },
      {
        Key = "ModMenu_ESP9_Count",
        UI = AliasMap.Switcher,
        Text = T("  Show Player Count"),
        ExpandHandle = "ModMenu_ESP9_Ex",
        GetFunc = function()
          return _G.LexusConfig.Esp9_Count
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.Esp9_Count = v
          return true
        end
      },
      {
        Key = "ModMenu_ESP9_Name",
        UI = AliasMap.Switcher,
        Text = T("Show Player Name"),
        ExpandHandle = "ModMenu_ESP9_Ex",
        GetFunc = function()
          return _G.LexusConfig.Esp9_Name
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.Esp9_Name = v
          return true
        end
      },
      {
        Key = "ModMenu_ESP9_Dist",
        UI = AliasMap.Switcher,
        Text = T(" Show Distance"),
        ExpandHandle = "ModMenu_ESP9_Ex",
        GetFunc = function()
          return _G.LexusConfig.Esp9_Distance
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.Esp9_Distance = v
          return true
        end
      },
      {
        Key = "ModMenu_ESP9_HP",
        UI = AliasMap.Switcher,
        Text = T(" Show Health Bar"),
        ExpandHandle = "ModMenu_ESP9_Ex",
        GetFunc = function()
          return _G.LexusConfig.Esp9_HP
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.Esp9_HP = v
          return true
        end
      },
      {
        Key = "ModMenu_ESP9_Team",
        UI = AliasMap.Switcher,
        Text = T(" Show Team Color Box"),
        ExpandHandle = "ModMenu_ESP9_Ex",
        GetFunc = function()
          return _G.LexusConfig.Esp9_Team
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.Esp9_Team = v
          return true
        end
      },
      {
        Key = "ModMenu_ESP9_Weapon",
        UI = AliasMap.Switcher,
        Text = T("   Show Weapon Icon"),
        ExpandHandle = "ModMenu_ESP9_Ex",
        GetFunc = function()
          return _G.LexusConfig.Esp9_Weapon
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.Esp9_Weapon = v
          return true
        end
      },
      {
        Key = "ModMenu_ESP9_Line",
        UI = AliasMap.Switcher,
        Text = T("  Show Snapline"),
        ExpandHandle = "ModMenu_ESP9_Ex",
        GetFunc = function()
          return _G.LexusConfig.Esp9_Line
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.Esp9_Line = v
          return true
        end
      },
      {
        Key = "ModMenu_ESP9_Skeleton",
        UI = AliasMap.Switcher,
        Text = T(" Show Skeleton ( It's not recommended for weak devices as it will cause significant lag )"),
        ExpandHandle = "ModMenu_ESP9_Ex",
        GetFunc = function()
          return _G.LexusConfig.Esp9_Skeleton
        end,
        SetFunc = function(c, v)
          _G.LexusConfig.Esp9_Skeleton = v
          return true
        end
      }
    }
    SettingPageDefine.ModMenu = {
      Key = "ModMenu",
      Text = 999000,
      UIKey = "Setting_Page_Privacy",
      Category = {
        {
          Key = "Cat_ESP",
          Text = 999001,
          Stack = StackESP
        },
        {
          Key = "Cat_ESPV2",
          Text = 999006,
          Stack = StackESPV2
        },
        {
          Key = "Cat_AimbotV2",
          Text = 999003,
          Stack = StackAimbotV2
        },
        {
          Key = "Cat_Combat",
          Text = 999004,
          Stack = StackCombat
        },
        {
          Key = "Cat_Skin",
          Text = 999005,
          Stack = StackSkin
        }
      }
    }
    table.insert(SettingCatalog, 1, SettingPageDefine.ModMenu)
  end
  local UIManager = _G.UIManager
  if UIManager and not UIManager._IsModMenuHooked then
    local old_ShowUI = UIManager.ShowUI
    
    function UIManager.ShowUI(config, ...)
      local args = {
        ...
      }
      local n = select("#", ...)
      if config and config.keyName then
        local lowerKeyName = string.lower(config.keyName)
        if string.find(lowerKeyName, "setting_main") and not string.find(lowerKeyName, "custom") then
          local catalog = args[1]
          if type(catalog) == "table" and catalog[1] and type(catalog[1]) == "table" and catalog[1].Key then
            local hasModMenu = false
            for _, page in ipairs(catalog) do
              if type(page) == "table" and page.Key == "ModMenu" then
                hasModMenu = true
                break
              end
            end
            if not hasModMenu then
              table.insert(catalog, 1, SettingPageDefine.ModMenu)
            end
          end
        end
      end
      local table_unpack = table.unpack or unpack
      return old_ShowUI(config, table_unpack(args, 1, n))
    end
    
    UIManager._IsModMenuHooked = true
  end
end

local function ShowLexusVIPMenu()
  if _G.LexusMenuAlreadyShown then
    return
  end
  if _G.LexusState.MenuStep ~= 0 then
    return
  end
  pcall(function()
    local Msg = require("client.slua.logic.common.logic_common_msg_box")
    if not Msg or not Msg.Show then
      return
    end
    
    local function Step_ScamAlert()
      local title = _G.LexusLang == "EN" and "SCAM ALERT" or ""
      local content = _G.LexusLang == "EN" and "Join my COMMUNITY to avoid scammers selling mods.  @GUDU" or [[
VIP FILES SELLER SINCE 4.5 UPDTAE
PREMIUM AND PRIVATE FILES FOR VIP USERS]]
      local btn1 = _G.LexusLang == "EN" and "JOIN" or ""
      local btn2 = _G.LexusLang == "EN" and "CLOSE" or ""
      Msg.Show(1, title, content, function()
        local Web = require("client.slua.logic.url.logic_webview_sdk")
        if Web and Web.OpenURL then
          Web:OpenURL("https://t.me/Lion_ZG")
        end
      end, function()
      end, btn1, btn2)
      _G.LexusState.MenuStep = 99
      _G.LexusMenuAlreadyShown = true
    end
    
    local function Step_Welcome()
      local title = _G.LexusLang == "EN" and "WELCOME TO VIP MOD" or ""
      local content = _G.LexusLang == "EN" and [[
Hi, @GUDU here. The VIP MENU is now inside Game Settings!
IMPORTANT: Enable fewer features to avoid lag. Play safe!]]
      local btn1 = _G.LexusLang == "EN" and "OPEN GAME MENU" or ""
      local btn2 = _G.LexusLang == "EN" and "CLOSE" or ""
      Msg.Show(1, title, content, function()
        _G.InitModMenuTab()
        if _G.LexusLang == "EN" then
          Notify([[
VIP MOD MENU ADDED!
Open Settings (Gear icon) -> VIP MOD MENU to Use features.]])
        else
          Notify("\n")
        end
        Step_ScamAlert()
      end, function()
      end, btn1, btn2)
    end
    
    local function Step_SelectLanguage()
      Msg.Show(2, "SELECT LANGUAGE ", "Please select your preferred language.\n", function()
        _G.LexusLang = "VN"
        Step_Welcome()
      end, function()
        _G.LexusLang = "EN"
        Step_Welcome()
      end, "", "ENGLISH")
    end
    
    _G.LexusState.MenuStep = 1
    Step_SelectLanguage()
  end)
end

local SmoothFPS = {
  Target = 120,
  ReapplySec = 3.0,
  MinTarget = 30,
  MaxTarget = 165
}

function SmoothFPS.GetTarget()
  local target = SmoothFPS.Target
  pcall(function()
    local cfg = _G.LexusState and _G.LexusState.CustomTextData
    local saved = cfg and tonumber(cfg.SmoothFPSTarget)
    if saved then
      target = saved
    end
  end)
  if target < SmoothFPS.MinTarget then
    target = SmoothFPS.MinTarget
  end
  if target > SmoothFPS.MaxTarget then
    target = SmoothFPS.MaxTarget
  end
  return math.floor(target)
end

_G.GetSmoothFPSTarget = SmoothFPS.GetTarget

function SmoothFPS.Exec(cmd)
  local ok = false
  pcall(function()
    local KismetSystemLibrary = import("KismetSystemLibrary")
    local world = slua.getWorld()
    if KismetSystemLibrary and world then
      KismetSystemLibrary.ExecuteConsoleCommand(world, cmd)
      ok = true
    end
  end)
  return ok
end

function SmoothFPS.Apply()
  local state = _G.LexusState
  local target = SmoothFPS.GetTarget()
  if SmoothFPS.Exec("t.MaxFPS " .. tostring(target)) then
    SmoothFPS.Exec("r.VSync 0")
    SmoothFPS.Exec("r.FrameRateLimit " .. tostring(target))
    state.SmoothFPSApplied = true
    state.SmoothFPSAppliedTarget = target
    state.SmoothFPSDirty = false
    state.SmoothFPSLastApply = os.clock()
  else
    state.SmoothFPSApplied = false
  end
end

function SmoothFPS.Restore()
  local state = _G.LexusState
  SmoothFPS.Exec("t.MaxFPS 60")
  SmoothFPS.Exec("r.VSync 1")
  SmoothFPS.Exec("r.FrameRateLimit 60")
  state.SmoothFPSApplied = false
  state.SmoothFPSAppliedTarget = 0
  state.SmoothFPSDirty = false
  state.SmoothFPSLastApply = 0
end

function SmoothFPS.Run()
  local state = _G.LexusState
  if not _G.LexusConfig.UnlockFPS then
    if state.SmoothFPSApplied then
      SmoothFPS.Restore()
    end
    return
  end
  if state.SmoothFPSApplied and state.SmoothFPSDirty ~= true and os.clock() - (state.SmoothFPSLastApply or 0) < SmoothFPS.ReapplySec then
    return
  end
  SmoothFPS.Apply()
end

local function InitializeGraphicsUnlock()
  if isExpired then
    return
  end
  if _G.LexusState.GraphicsUnlocked or currentTime > limitTime then
    return
  end
  pcall(function()
    local SettingCfg = require("client.logic.setting.setting_config")
    local GraphicSettingDB = require("client.slua.umg.NewSetting.GraphicsNew.GraphicSettingDB")
    if SettingCfg then
      if SettingCfg.TpViewValue then
        SettingCfg.TpViewValue.max = 160
      end
      if SettingCfg.FpViewValue then
        SettingCfg.FpViewValue.max = 160
      end
    end
    if GraphicSettingDB and GraphicSettingDB.TpViewValue then
      GraphicSettingDB.TpViewValue.max = 160
    end
  end)
  pcall(function()
    local logic_setting_graphics = require("client.slua.logic.setting.logic_setting_graphics")
    local GSC_FPS = require("client.slua.umg.NewSetting.GraphicsNew.Comps.GSC_FPS")
    local GSC_FPSFT = require("client.slua.umg.NewSetting.GraphicsNew.Comps.GSC_FPSFT")
    local GraphicSettingDB = require("client.slua.umg.NewSetting.GraphicsNew.GraphicSettingDB")
    local KismetMathLibrary = import("KismetMathLibrary") or _G.KismetMathLibrary
    local FLinearColor = import("LinearColor") or _G.FLinearColor
    if logic_setting_graphics then
      local old_SetFPS = logic_setting_graphics.SetFPS
      
      function logic_setting_graphics.SetFPS(gameInstance, FPSLevel)
        if old_SetFPS then
          old_SetFPS(gameInstance, FPSLevel)
        end
        if FPSLevel == 8 then
          local fpsTarget = _G.GetSmoothFPSTarget and _G.GetSmoothFPSTarget() or 120
          gameInstance:ExecuteCMD("t.MaxFPS", tostring(fpsTarget))
          gameInstance:ExecuteCMD("r.FrameRateLimit", tostring(fpsTarget))
          if _G.LexusState then
            _G.LexusState.SmoothFPSApplied = false
          end
        end
      end
    end
    if GSC_FPS and GSC_FPS.__inner_impl then
      local fps_impl = GSC_FPS.__inner_impl
      
      function fps_impl:GetMaxFPSLevel()
        return 8, 8
      end
      
      function fps_impl:InitRealSupportFPS()
        local RealSupportFPS = {}
        for i = 1, 8 do
          RealSupportFPS[i] = {true, true}
        end
        if GraphicSettingDB then
          GraphicSettingDB:UpdateUIData(GraphicSettingDB.RealSupportFPS, RealSupportFPS, false)
        end
        return RealSupportFPS
      end
      
      function fps_impl:UpdateSelectedFPSState(selectedLevel)
        if not slua.isValid(self.UIRoot) then
          return
        end
        for level = 2, 8 do
          local name = "NodeFps" .. (({
            [2] = 20,
            [3] = 25,
            [4] = 30,
            [5] = 40,
            [6] = 60,
            [7] = 90,
            [8] = 120
          })[level] or 120)
          local widget = self.UIRoot[name]
          if slua.isValid(widget) then
            widget:SetIsEnabled(true)
            pcall(function()
              widget:SetRenderOpacity(1.0)
            end)
            do
              local switcher = self.UIRoot["WidgetSwitcher_" .. level]
              if slua.isValid(switcher) then
                switcher:SetActiveWidgetIndex(level == selectedLevel and 0 or 1)
              end
            end
          end
        end
      end
    end
    if GSC_FPSFT and GSC_FPSFT.__inner_impl then
      local ft_impl = GSC_FPSFT.__inner_impl
      local NMinFPS, NStep = 90, 5
      
      local function clamp(value, min, max)
        if value < min then
          return min
        end
        if max < value then
          return max
        end
        return value
      end
      
      local function lerp(a, b, t)
        return a + (b - a) * t
      end
      
      local function _getColorByPercent(start, finish, percent)
        if not FLinearColor then
          return nil
        end
        return FLinearColor(lerp(start.R, finish.R, percent), lerp(start.G, finish.G, percent), lerp(start.B, finish.B, percent), lerp(start.A, finish.A, percent))
      end
      
      function ft_impl:ShowOrHide()
        self:SelfHitTestInvisible()
        if self.InitFPSFTSwitch then
          self:InitFPSFTSwitch()
        end
      end
      
      function ft_impl:InitFPSFTSwitch()
        local FPSFineTuneSwitch = GraphicSettingDB:GetUIData(GraphicSettingDB.FPSFineTuneSwitch)
        if self.UIRoot.Setting_Switch then
          self.UIRoot.Setting_Switch:SetSwitcherEnable2(FPSFineTuneSwitch, true)
        end
        if self.UIRoot.CanvasPanel_8 then
          self:SetWidgetVisible(self.UIRoot.CanvasPanel_8, FPSFineTuneSwitch)
        end
        if self.UIRoot.WidgetSwitcher_0 then
          self.UIRoot.WidgetSwitcher_0:SetActiveWidgetIndex(2)
        end
        if self.InitFPSFTValue165 then
          self:InitFPSFTValue165()
        end
      end
      
      function ft_impl:InitFPSFTValue165()
        local itemRoot = self.UIRoot
        local FPSFineTuneSwitch = GraphicSettingDB:GetUIData(GraphicSettingDB.FPSFineTuneSwitch)
        local FPSFineTuneNum = 165
        if FPSFineTuneSwitch then
          FPSFineTuneNum = GraphicSettingDB:GetUIData(GraphicSettingDB.FPSFineTuneNum) or 165
          itemRoot.Slider_screen3:SetLocked(false)
          if FLinearColor then
            itemRoot.ProgressBar_screen3:SetFillColorAndOpacity(FLinearColor(1.0, 1.0, 1.0, 1.0))
            itemRoot.Slider_screen3:SetSliderHandleColor(FLinearColor(1.0, 1.0, 1.0, 1.0))
          end
        else
          itemRoot.Slider_screen3:SetLocked(true)
          if FLinearColor then
            itemRoot.ProgressBar_screen3:SetFillColorAndOpacity(FLinearColor(1.0, 0.625, 0.6, 1))
            itemRoot.Slider_screen3:SetSliderHandleColor(FLinearColor(1.0, 0.625, 0.6, 1.0))
          end
        end
        local FPSFineTunePer = (FPSFineTuneNum - NMinFPS) / (165 - NMinFPS)
        itemRoot.Veihclescreen3:SetText(tostring(FPSFineTuneNum))
        itemRoot.Slider_screen3:SetValue(FPSFineTunePer)
        itemRoot.ProgressBar_screen3:SetPercent(FPSFineTunePer)
        if FLinearColor then
          local startColor = FLinearColor(1.0, 1.0, 1.0, 1.0)
          local midColor = FLinearColor(1.0, 0.54, 0.11, 1.0)
          local endColor = FLinearColor(1.0, 0.23, 0.15, 1.0)
          local sliderColor = FPSFineTunePer < 0.4 and startColor or _getColorByPercent(midColor, endColor, (FPSFineTunePer - 0.4) / 0.6)
          itemRoot.Slider_screen3:SetSliderHandleColor(sliderColor)
        end
      end
      
      function ft_impl:OnFPSFTValueChange3(FPSFineTuneNum)
        GraphicSettingDB:UpdateUIData(GraphicSettingDB.FPSFineTuneNum, FPSFineTuneNum)
        if self.InitFPSFTValue165 then
          self:InitFPSFTValue165()
        end
        if self:GetParentUI() then
          self:GetParentUI():SetDirty(true)
        end
        local gameInstance = GraphicSettingDB.GetGameInstance and GraphicSettingDB.GetGameInstance()
        if gameInstance then
          gameInstance:ExecuteCMD("t.MaxFPS", tostring(FPSFineTuneNum))
          gameInstance:ExecuteCMD("r.FrameRateLimit", tostring(FPSFineTuneNum))
        end
        pcall(function()
          _G.LexusState.CustomTextData = _G.LexusState.CustomTextData or {}
          _G.LexusState.CustomTextData.SmoothFPSTarget = FPSFineTuneNum
          _G.LexusState.SmoothFPSApplied = false
        end)
      end
      
      function ft_impl:OnFPSFTSliderValueChange3(value)
        if GraphicSettingDB:GetUIData(GraphicSettingDB.FPSFineTuneSwitch) and KismetMathLibrary then
          local FPSFineTuneNum = KismetMathLibrary.FCeil(value * (165 - NMinFPS) / NStep) * NStep + NMinFPS
          self:OnFPSFTValueChange3(clamp(FPSFineTuneNum, NMinFPS, 165))
        end
      end
      
      ft_impl.OnFPSFTAdd = ft_impl.OnFPSFTAdd3
      ft_impl.OnFPSFTMinus = ft_impl.OnFPSFTMinus3
      ft_impl.OnFPSFTAdd2 = ft_impl.OnFPSFTAdd3
      ft_impl.OnFPSFTMinus2 = ft_impl.OnFPSFTMinus3
      ft_impl.OnFPSFTSliderValueChange = ft_impl.OnFPSFTSliderValueChange3
      ft_impl.OnFPSFTSliderValueChange2 = ft_impl.OnFPSFTSliderValueChange3
    end
  end)
  _G.LexusState.GraphicsUnlocked = true
  Notify("Graphics & FPS 165Hz Unlocked (Upgraded Version)")
end

local function InitializeNativeESP()
  if _G.LexusState.NativeESPReady then
    return
  end
  pcall(function()
    local GamePlayTools = require("GameLua.Mod.BaseMod.Common.GamePlayTools")
    local currentMarkCfg = GamePlayTools.GetCurrentConfig("ScreenMarkConfig")
    
    local function ApplyCfg(cfg)
      if not cfg then
        return
      end
      if cfg[1006] then
        cfg[1006].bBindBlocked = true
        cfg[1006].bBindOutScreen = true
        cfg[1006].MaxWidgetNum = 99
        cfg[1006].MaxShowDistance = 6000000
        cfg[1006].bScaleByDistance = false
        cfg[1006].BindSocketName = "root"
        cfg[1006].bUseLuaWorldSocketName = true
        cfg[1006].WorldPositionOffset = FVector(0, 0, -30)
      end
      cfg[8888] = {
        UIPathName = "/Game/Mod/EvoBase/BluePrints/UIBP/QuickSign/QuickSign_TipHitEnemy_UIBP_New.QuickSign_TipHitEnemy_UIBP_New_C",
        MaxWidgetNum = 99,
        MaxShowDistance = 6000000,
        bBindOutScreen = true,
        bBindBlocked = true,
        bIsBindingActor = true,
        BindSocketName = "head",
        bUseLuaWorldSocketName = true,
        WorldPositionOffset = FVector(0, 0, 30),
        bNeedPreLoad = true,
        Priority = 2
      }
      cfg[9999] = {
        UIPathName = "/Game/Mod/EvoBase/BluePrints/UIBP/QuickSign/QuickSign_TipHitEnemy_UIBP_New.QuickSign_TipHitEnemy_UIBP_New_C",
        MaxWidgetNum = 99,
        MaxShowDistance = 6000000,
        bBindOutScreen = true,
        bBindBlocked = true,
        bIsBindingActor = true,
        BindSocketName = "head",
        bUseLuaWorldSocketName = true,
        WorldPositionOffset = FVector(0, 0, 50),
        bNeedPreLoad = true,
        Priority = 2
      }
    end
    
    ApplyCfg(currentMarkCfg)
    for k, cfg in pairs(package.loaded) do
      if type(k) == "string" and string.find(k, "ScreenMarkConfig") and type(cfg) == "table" then
        ApplyCfg(cfg)
      end
    end
  end)
  _G.LexusState.NativeESPReady = true
  Notify("Native ESP System Initialized")
end

local function GetAllSkeletalMeshes(enemy, markData)
  local curTime = os.clock()
  if markData and markData.CachedMeshes and markData.CachedMeshTime and curTime - markData.CachedMeshTime < 3.0 then
    local validMeshes = {}
    for _, cachedMesh in ipairs(markData.CachedMeshes) do
      if Valid(cachedMesh) then
        table.insert(validMeshes, cachedMesh)
      end
    end
    markData.CachedMeshes = validMeshes
    return validMeshes
  end
  local meshes = {}
  if Valid(enemy.Mesh) then
    table.insert(meshes, enemy.Mesh)
  end
  pcall(function()
    local SkeletalMeshClass = import("SkeletalMeshComponent")
    if SkeletalMeshClass and type(enemy.GetComponentsByClass) == "function" then
      local childs = enemy:GetComponentsByClass(SkeletalMeshClass)
      if childs then
        local count = type(childs.Num) == "function" and childs:Num() or #childs
        for i = 1, count do
          local comp = type(childs.Get) == "function" and childs:Get(i - 1) or childs[i]
          if Valid(comp) and comp ~= enemy.Mesh then
            table.insert(meshes, comp)
          end
        end
      end
    end
  end)
  if markData then
    markData.CachedMeshes = meshes
    markData.CachedMeshTime = curTime
  end
  return meshes
end

local function UndoWallXuyenTuong(enemy, markData)
  pcall(function()
    if markData.WallhackApplied then
      local meshes = GetAllSkeletalMeshes(enemy, markData)
      for _, mesh in ipairs(meshes) do
        if Valid(mesh) then
          pcall(function()
            if type(mesh.SetRenderCustomDepth) == "function" then
              mesh:SetRenderCustomDepth(false)
            end
          end)
          for i = 0, 10 do
            local matInterface = mesh:GetMaterial(i)
            if Valid(matInterface) then
              local baseMat = matInterface:GetBaseMaterial()
              if Valid(baseMat) then
                baseMat.bDisableDepthTest = false
              end
            end
          end
        end
      end
      markData.WallhackApplied = false
    end
  end)
end

local function ApplyWallXuyenTuong(enemy, markData)
  pcall(function()
    local meshes = GetAllSkeletalMeshes(enemy, markData)
    for _, mesh in ipairs(meshes) do
      if Valid(mesh) then
        pcall(function()
          if type(mesh.SetRenderCustomDepth) == "function" then
            mesh:SetRenderCustomDepth(true)
          end
          if type(mesh.SetCustomDepthStencilValue) == "function" then
            mesh:SetCustomDepthStencilValue(252)
          end
        end)
        for i = 0, 10 do
          local matInterface = mesh:GetMaterial(i)
          if not Valid(matInterface) then
            goto lbl_40
          end
          local baseMat = matInterface:GetBaseMaterial()
          if Valid(baseMat) then
            baseMat.bDisableDepthTest = true
            baseMat.BlendMode = 2
          end
        end
      end
      ::lbl_40::
    end
  end)
end

local function ApplyColorBodyV2(enemy, pc, markData)
  pcall(function()
    local meshes = GetAllSkeletalMeshes(enemy, markData)
    if #meshes == 0 then
      return
    end
    local curTime = os.clock()
    if markData.LastVisCheckTime == nil or curTime - markData.LastVisCheckTime > 0.3 then
      markData.LastVisCheckTime = curTime
      local isHidden = true
      pcall(function()
        if Valid(pc) and type(pc.LineOfSightTo) == "function" then
          if pc:LineOfSightTo(enemy) then
            isHidden = false
          else
            isHidden = true
          end
        end
      end)
      markData.CachedHiddenState = isHidden
    end
    local hidden = markData.CachedHiddenState
    if hidden == nil then
      hidden = true
    end
    local cData = _G.LexusState.CustomTextData or {}
    local hiddenColor = {
      R = cData.HiddenR or 150,
      G = cData.HiddenG or 0,
      B = cData.HiddenB or 0,
      A = cData.HiddenA or 25
    }
    local visibleColor = {
      R = cData.VisibleR or 0,
      G = cData.VisibleG or 150,
      B = cData.VisibleB or 0,
      A = cData.VisibleA or 25
    }
    local finalColor = hidden and hiddenColor or visibleColor
    local colorHash = string.format("%d_%d_%d_%d", finalColor.R, finalColor.G, finalColor.B, finalColor.A)
    local currentMeshCount = #meshes
    local isMeshChanged = markData.LastMeshCount ~= currentMeshCount
    if not isMeshChanged and markData.LastHiddenState == hidden and markData.LastColorHash == colorHash then
      return
    end
    if isMeshChanged and markData.MIDs then
      markData.MIDs = {}
    end
    markData.LastHiddenState = hidden
    markData.LastMeshCount = currentMeshCount
    markData.LastColorHash = colorHash
    markData.ColorApplied = true
    for meshIndex, mesh in ipairs(meshes) do
      if Valid(mesh) then
        pcall(function()
          mesh.LDMaxDrawDistance = -99999
          mesh.MaxDrawDistanceOffset = -99999
          mesh.CachedMaxDrawDistance = -99999
          mesh.UseScopeDistanceCulling = true
          mesh.PrimitiveShadingStrategy = 1
          mesh.ShadingRate = 6
        end)
        for i = 0, 10 do
          local matInterface = mesh:GetMaterial(i)
          if not Valid(matInterface) then
            goto lbl_251
          end
          local baseMat = matInterface:GetBaseMaterial()
          if Valid(baseMat) then
            local matName = tostring(baseMat)
            if string.find(matName, "Master_Mask", 1, true) then
              if not markData.MIDs then
                markData.MIDs = {}
              end
              local meshKey = "Mesh_" .. tostring(meshIndex)
              if not markData.MIDs[meshKey] then
                markData.MIDs[meshKey] = {}
              end
              local mid = markData.MIDs[meshKey][i]
              if not Valid(mid) then
                mid = mesh:CreateAndSetMaterialInstanceDynamic(i)
                markData.MIDs[meshKey][i] = mid
              end
              if Valid(mid) then
                mid:SetVectorParameterValue("\233\162\156\232\137\178", finalColor)
                mid:SetVectorParameterValue("Extra Light Color", finalColor)
                mid:SetVectorParameterValue("Para_Color", finalColor)
                mid:SetVectorParameterValue("Para_ColorTint", finalColor)
                mid:SetVectorParameterValue("Para_Color_1", finalColor)
                mid:SetVectorParameterValue("Tint", finalColor)
                mid:SetVectorParameterValue("Color", finalColor)
                mid:SetVectorParameterValue("BaseColor", finalColor)
                mid:SetVectorParameterValue("BodyColor", finalColor)
                mid:SetVectorParameterValue("MainColor", finalColor)
                mid:SetVectorParameterValue("DiffuseColor", finalColor)
                mid:SetVectorParameterValue("EmissiveColor", finalColor)
                mid:SetVectorParameterValue("ParaScaleOffset", SCALE_COLOR_V2)
              end
            end
          end
        end
      end
      ::lbl_251::
    end
  end)
end

local function UndoColorBodyV2(enemy, markData)
  pcall(function()
    if markData.ColorApplied then
      local meshes = GetAllSkeletalMeshes(enemy, markData)
      for meshIndex, mesh in ipairs(meshes) do
        if Valid(mesh) then
          pcall(function()
            mesh.PrimitiveShadingStrategy = 0
            mesh.ShadingRate = 1
          end)
          local meshKey = "Mesh_" .. tostring(meshIndex)
          if markData.MIDs and markData.MIDs[meshKey] then
            for i, mid in pairs(markData.MIDs[meshKey]) do
              if Valid(mid) then
                local defC = {
                  R = 1,
                  G = 1,
                  B = 1,
                  A = 1
                }
                mid:SetVectorParameterValue("\233\162\156\232\137\178", defC)
                mid:SetVectorParameterValue("Extra Light Color", defC)
                mid:SetVectorParameterValue("Para_Color", defC)
                mid:SetVectorParameterValue("Para_ColorTint", defC)
                mid:SetVectorParameterValue("Para_Color_1", defC)
                mid:SetVectorParameterValue("Tint", defC)
                mid:SetVectorParameterValue("Color", defC)
                mid:SetVectorParameterValue("BaseColor", defC)
                mid:SetVectorParameterValue("BodyColor", defC)
                mid:SetVectorParameterValue("MainColor", defC)
                mid:SetVectorParameterValue("DiffuseColor", defC)
                mid:SetVectorParameterValue("EmissiveColor", defC)
              end
            end
          end
        end
      end
      markData.ColorApplied = false
      markData.LastColorHash = ""
      markData.LastHiddenState = nil
    end
  end)
end

local function ApplyColorBodyV3(enemy, markData)
  pcall(function()
    local meshes = GetAllSkeletalMeshes(enemy, markData)
    if #meshes == 0 then
      return
    end
    local cData = _G.LexusState.CustomTextData or {}
    local hidChoice = cData.ColorV3Hidden or 1
    local visChoice = cData.ColorV3Visible or 2
    local v3Thick = cData.ColorV3Thickness or 4
    local currentHash = string.format("%d_%d_%d", hidChoice, visChoice, v3Thick)
    local colorChanged = markData.LastColorV3Hash ~= currentHash
    markData.LastColorV3Hash = currentHash
    
    local function GetColorRGB(choice)
      if choice == 1 then
        return 255, 0, 0
      end
      if choice == 2 then
        return 0, 255, 0
      end
      if choice == 3 then
        return 0, 0, 255
      end
      if choice == 4 then
        return 255, 255, 0
      end
      if choice == 5 then
        return 255, 0, 255
      end
      if choice == 6 then
        return 255, 255, 255
      end
      return 255, 0, 0
    end
    
    local hR, hG, hB = GetColorRGB(hidChoice)
    local vR, vG, vB = GetColorRGB(visChoice)
    local invisColor = {
      R = hR,
      G = hG,
      B = hB,
      A = 255,
      r = hR,
      g = hG,
      b = hB,
      a = 255
    }
    local glowIntensity = 80.0
    local LinearColorClass = import("LinearColor") or _G.FLinearColor
    local visColor = LinearColorClass and LinearColorClass(vR / 255 * glowIntensity, vG / 255 * glowIntensity, vB / 255 * glowIntensity, 1.0) or {
      R = vR * glowIntensity,
      G = vG * glowIntensity,
      B = vB * glowIntensity,
      A = 255
    }
    local scale = {
      R = 3.0,
      G = 3.0,
      B = 0.0,
      A = 0.0,
      r = 3.0,
      g = 3.0,
      b = 0.0,
      a = 0.0
    }
    markData.MIDs_V3 = markData.MIDs_V3 or {}
    for meshIndex, comp in ipairs(meshes) do
      if Valid(comp) then
        local compKey = "MeshV3_" .. tostring(meshIndex)
        markData.MIDs_V3[compKey] = markData.MIDs_V3[compKey] or {}
        pcall(function()
          if comp.PrimitiveShadingStrategy ~= 1 then
            comp.UseScopeDistanceCulling = false
            comp.PrimitiveShadingStrategy = 1
            comp.ShadingRate = 6
          end
        end)
        for i = 0, 10 do
          local matInterface = comp:GetMaterial(i)
          if not Valid(matInterface) then
            break
          end
          local baseMat = matInterface:GetBaseMaterial()
          if Valid(baseMat) then
            if baseMat.bDisableDepthTest ~= true then
              baseMat.bDisableDepthTest = true
            end
            if baseMat.BlendMode ~= 2 then
              baseMat.BlendMode = 2
            end
          end
          local currentCached = markData.MIDs_V3[compKey][i]
          local needUpdateColor = false
          if not Valid(currentCached) then
            local newMid = comp:CreateAndSetMaterialInstanceDynamic(i)
            if Valid(newMid) then
              markData.MIDs_V3[compKey][i] = newMid
              currentCached = newMid
              needUpdateColor = true
            end
          elseif colorChanged then
            needUpdateColor = true
          end
          if Valid(currentCached) and needUpdateColor then
            pcall(function()
              currentCached:SetVectorParameterValue("\233\162\156\232\137\178", invisColor)
              currentCached:SetVectorParameterValue("Extra Light Color", invisColor)
              currentCached:SetVectorParameterValue("Para_Color", invisColor)
              currentCached:SetVectorParameterValue("Para_ColorTint", invisColor)
              currentCached:SetVectorParameterValue("Para_Color_1", invisColor)
              currentCached:SetVectorParameterValue("Tint", invisColor)
              currentCached:SetVectorParameterValue("Color", invisColor)
              currentCached:SetVectorParameterValue("BaseColor", invisColor)
              currentCached:SetVectorParameterValue("BodyColor", invisColor)
              currentCached:SetVectorParameterValue("MainColor", invisColor)
              currentCached:SetVectorParameterValue("DiffuseColor", invisColor)
              currentCached:SetVectorParameterValue("EmissiveColor", invisColor)
              currentCached:SetVectorParameterValue("CustomColor", invisColor)
              currentCached:SetVectorParameterValue("OverlayColor", invisColor)
              currentCached:SetVectorParameterValue("GlowColor", invisColor)
              currentCached:SetVectorParameterValue("EdgeColor", invisColor)
              currentCached:SetVectorParameterValue("LightColor", invisColor)
              currentCached:SetVectorParameterValue("OutlineColor", invisColor)
              currentCached:SetVectorParameterValue("ParaScaleOffset", scale)
              currentCached:SetScalarParameterValue("Opacity", 0.7)
              currentCached:SetScalarParameterValue("Alpha", 0.7)
              currentCached:SetScalarParameterValue("GlowIntensity", 1.0)
              currentCached:SetScalarParameterValue("Intensity", 1.0)
            end)
          end
        end
        pcall(function()
          if comp.SetDrawIdeaOutline then
            comp:SetDrawIdeaOutline(true)
            if comp.OverrideIdeaOutlineColor then
              comp:OverrideIdeaOutlineColor(true, visColor)
            end
            if comp.OverrideIdeaOutlineThickness then
              comp:OverrideIdeaOutlineThickness(true, v3Thick)
            end
          end
        end)
      end
    end
    markData.ColorV3Applied = true
  end)
end

local function UndoColorBodyV3(enemy, markData)
  pcall(function()
    if markData.ColorV3Applied then
      local meshes = GetAllSkeletalMeshes(enemy, markData)
      for meshIndex, comp in ipairs(meshes) do
        if Valid(comp) then
          pcall(function()
            comp.PrimitiveShadingStrategy = 0
            comp.ShadingRate = 1
          end)
          for i = 0, 10 do
            local s, matInterface = pcall(function()
              return comp:GetMaterial(i)
            end)
            if s and Valid(matInterface) then
              do
                local s2, baseMat = pcall(function()
                  return matInterface:GetBaseMaterial()
                end)
                if s2 and Valid(baseMat) then
                  baseMat.bDisableDepthTest = false
                  baseMat.BlendMode = 1
                end
              end
            end
          end
          local compKey = "MeshV3_" .. tostring(meshIndex)
          if markData.MIDs_V3 and markData.MIDs_V3[compKey] then
            for i, mid in pairs(markData.MIDs_V3[compKey]) do
              if Valid(mid) then
                pcall(function()
                  local defC = {
                    R = 1,
                    G = 1,
                    B = 1,
                    A = 1,
                    r = 1,
                    g = 1,
                    b = 1,
                    a = 1
                  }
                  mid:SetVectorParameterValue("\233\162\156\232\137\178", defC)
                  mid:SetVectorParameterValue("Extra Light Color", defC)
                  mid:SetVectorParameterValue("Para_Color", defC)
                  mid:SetVectorParameterValue("Tint", defC)
                  mid:SetVectorParameterValue("BaseColor", defC)
                  mid:SetVectorParameterValue("Color", defC)
                end)
              end
            end
          end
          pcall(function()
            if comp.SetDrawIdeaOutline then
              comp:SetDrawIdeaOutline(false)
            end
          end)
        end
      end
      markData.ColorV3Applied = false
      markData.LastMeshCountV3 = 0
      if markData.MIDs_V3 then
        markData.MIDs_V3 = nil
      end
    end
  end)
end

local function ApplyColorBodyNew(enemy, markData)
  pcall(function()
    if not _G.ConsoleNewWallReady then
      local KismetSystemLibrary = import("KismetSystemLibrary")
      local world = slua.getWorld()
      if KismetSystemLibrary and world then
        KismetSystemLibrary.ExecuteConsoleCommand(world, "r.EnableDrawDyeingColor 1")
        KismetSystemLibrary.ExecuteConsoleCommand(world, "r.CustomDepth 3")
        KismetSystemLibrary.ExecuteConsoleCommand(world, "r.IdeaOutline.Enable 1")
        KismetSystemLibrary.ExecuteConsoleCommand(world, "r.Highlight.Enable 1")
        _G.ConsoleNewWallReady = true
      end
    end
    local meshes = GetAllSkeletalMeshes(enemy, markData)
    local weapon
    pcall(function()
      weapon = enemy:GetCurrentWeapon()
    end)
    if slua.isValid(weapon) and slua.isValid(weapon.Mesh) then
      table.insert(meshes, weapon.Mesh)
    end
    local isBot = markData.AK_IS_BOT or false
    local currentMeshCount = #meshes
    local stateHash = (isBot and "BOT" or "PLAYER") .. "_" .. tostring(currentMeshCount)
    if markData.LastColorNewHash == stateHash and markData.ColorNewApplied then
      return
    end
    markData.LastColorNewHash = stateHash
    markData.ColorNewApplied = true
    local LinearColorClass = import("LinearColor") or _G.FLinearColor
    local c_vis = LinearColorClass and LinearColorClass(0, 100, 0, 1) or {
      R = 0,
      G = 100,
      B = 0,
      A = 1
    }
    local c_occ = LinearColorClass and LinearColorClass(100, 0, 0, 1) or {
      R = 100,
      G = 0,
      B = 0,
      A = 1
    }
    local c_bVis = LinearColorClass and LinearColorClass(49, 48, 0, 100) or {
      R = 49,
      G = 48,
      B = 0,
      A = 100
    }
    local c_bOcc = LinearColorClass and LinearColorClass(9, 1.5, 45, 100) or {
      R = 9,
      G = 1.5,
      B = 45,
      A = 100
    }
    local visColor = isBot and c_bVis or c_vis
    local occColor = isBot and c_bOcc or c_occ
    for _, mesh in ipairs(meshes) do
      if Valid(mesh) then
        pcall(function()
          if type(mesh.SetDrawDyeing) == "function" then
            mesh:SetDrawDyeing(true)
            mesh:SetDrawDyeingMode(1)
            mesh:SetVisibleDyeingColor(visColor)
            mesh:SetOccludedDyeingColor(occColor)
            mesh:SetDyeingColorFadeDistance(99999.0)
            mesh:SetDyeingColorMinMaxDistance(0.0, 99999.0)
            mesh:SetDrawHighlight(true)
            mesh:OverrideHighlightColor(visColor)
            mesh:SetHighlightCanBeOccluded(false)
            mesh:SetDrawIdeaOutline(true)
            mesh:SetIdeaOutlineNew(true)
            mesh:SetIdeaOutlineOcclusionHighlight(true)
            mesh:OverrideIdeaOutlineColor(visColor)
            mesh:SetIdeaOutlineOcclusionColor(occColor)
            mesh:OverrideIdeaOutlineThickness(20.0)
            mesh:SetIdeaOverrideOutlineAndOcclusion(true)
            mesh:SetRenderCustomDepth(true)
            mesh:SetCustomDepthStencilValue(255)
          end
        end)
      end
    end
  end)
end

local function UndoColorBodyNew(enemy, markData)
  pcall(function()
    if markData.ColorNewApplied then
      local meshes = GetAllSkeletalMeshes(enemy, markData)
      local weapon
      pcall(function()
        weapon = enemy:GetCurrentWeapon()
      end)
      if slua.isValid(weapon) and slua.isValid(weapon.Mesh) then
        table.insert(meshes, weapon.Mesh)
      end
      for _, mesh in ipairs(meshes) do
        if Valid(mesh) then
          pcall(function()
            if type(mesh.SetDrawDyeing) == "function" then
              mesh:SetDrawDyeing(false)
              mesh:SetDrawHighlight(false)
              mesh:SetDrawIdeaOutline(false)
              mesh:SetRenderCustomDepth(false)
            end
          end)
        end
      end
      markData.ColorNewApplied = false
      markData.LastColorNewHash = ""
    end
  end)
end

function _G.GetEnemyTargetsFromActors(radius)
  local result = {}
  local player = GameplayData.GetPlayerCharacter()
  if not slua.isValid(player) then
    return result
  end
  local allCharacters = {}
  if GameplayData.GetAllPlayerCharacters then
    allCharacters = GameplayData.GetAllPlayerCharacters()
  elseif GameplayData.GameCharacters then
    for _, char in pairs(GameplayData.GameCharacters) do
      table.insert(allCharacters, char)
    end
  end
  local myTeam = player:GetTeamID()
  for _, actor in pairs(allCharacters) do
    if slua.isValid(actor) and actor ~= player and actor.GetTeamID and actor:IsAlive() and actor:GetTeamID() ~= myTeam then
      local dist = player:GetDistanceTo(actor)
      if radius >= dist then
        table.insert(result, actor)
      end
    end
  end
  return result
end

function _G.AimTouch()
  pcall(function()
    if not _G.LexusConfig.AimTouchEnable then
      return
    end
    local player = GameplayData.GetPlayerCharacter()
    if not slua.isValid(player) then
      return
    end
    local pc = player:GetPlayerControllerSafety()
    if not slua.isValid(pc) then
      return
    end
    local isFiring = player.bIsWeaponFiring
    local isADS = player.bIsGunADS
    local weapon = player.WeaponManagerComponent and player.WeaponManagerComponent.CurrentWeaponReplicated
    if not weapon and type(player.GetCurrentShootWeapon) == "function" then
      weapon = player:GetCurrentShootWeapon()
    end
    local isShotgun = false
    local isSniper = false
    local isMortar = false
    local currentAmmo = 1
    if slua.isValid(weapon) then
      local wID = type(weapon.GetWeaponID) == "function" and weapon:GetWeaponID() or 0
      local wName = type(weapon.GetWeaponName) == "function" and weapon:GetWeaponName() or ""
      if 1030000 <= wID and wID < 1040000 or wName:find("S686") or wName:find("S1897") or wName:find("S12") or wName:find("DBS") or wName:find("M1014") then
        isShotgun = true
      end
      if wName:find("Kar98") or wName:find("M24") or wName:find("AWM") or wName:find("Mosin") or wName:find("Win94") or wName:find("AMR") or wName:find("SKS") or wName:find("SLR") or wName:find("Mini") or wName:find("Mk14") or wName:find("QBU") or wName:find("Mk12") or wName:find("VSS") then
        isSniper = true
      end
      if wName:lower():find("mortar") or wName:lower():find("c\225\187\145i") then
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
    if _G.LexusState.IsAutoFiring then
      pcall(function()
        player.bIsWeaponFiring = false
        if type(player.SetIsWeaponFiring) == "function" then
          player:SetIsWeaponFiring(false)
        end
        if slua.isValid(pc) and type(pc.SetIsWeaponFiring) == "function" then
          pc:SetIsWeaponFiring(false)
        end
        local wepMgr = player.WeaponManagerComponent
        if slua.isValid(wepMgr) then
          wepMgr.bIsWeaponFiring = false
        end
      end)
      _G.LexusState.IsAutoFiring = false
    end
    if isShotgun and currentAmmo <= 0 then
      return
    end
    local cond = 2
    local prioMode = 1
    local boneIdx = 1
    local speedVal = 50
    local fovVal = 30
    local maxDistMeters = 50
    local useVisCheck = false
    local igKnock = false
    local igBot = false
    local predVal = 0
    local recoilCompVal = 0
    if isMortar and _G.LexusConfig.AimTouchMortar then
      local isPlaced = false
      pcall(function()
        if weapon and weapon.MortarState == 2 then
          isPlaced = true
        end
      end)
      if not isPlaced then
        return
      end
      cond = 2
      prioMode = 1
      boneIdx = 4
      speedVal = 100
      fovVal = _G.LexusState.CustomTextData.AimTouchMortarFOV or 360
      maxDistMeters = 2000
      useVisCheck = false
      igKnock = false
      igBot = false
      predVal = _G.LexusState.CustomTextData.AimTouchMortarPred or 0
    elseif isShotgun and _G.LexusConfig.AimTouchSG then
      cond = _G.LexusState.CustomTextData.AimTouchSGCond or 1
      if _G.LexusConfig.AimTouchSGAutoFire then
        cond = 2
      end
      if cond == 1 and not isFiring then
        return
      end
      prioMode = _G.LexusState.CustomTextData.AimTouchSGPrio or 1
      boneIdx = _G.LexusState.CustomTextData.AimTouchSGBone or 2
      speedVal = _G.LexusState.CustomTextData.AimTouchSGSpeed or 80
      fovVal = _G.LexusState.CustomTextData.AimTouchSGFOV or 40
      maxDistMeters = _G.LexusState.CustomTextData.AimTouchSGDist or 30
      useVisCheck = _G.LexusConfig.AimTouchSGVisCheck
      igKnock = _G.LexusConfig.AimTouchSGIgKnock
      igBot = _G.LexusConfig.AimTouchSGIgBot
    elseif isADS then
      if isSniper and _G.LexusConfig.AimTouchScopeSniper then
        cond = _G.LexusState.CustomTextData.AimTouchSniperCond or 2
        if cond == 1 and not isFiring then
          return
        end
        prioMode = _G.LexusState.CustomTextData.AimTouchSniperPrio or 1
        boneIdx = _G.LexusState.CustomTextData.AimTouchSniperBone or 1
        speedVal = _G.LexusState.CustomTextData.AimTouchSniperSpeed or 30
        fovVal = _G.LexusState.CustomTextData.AimTouchSniperFOV or 20
        maxDistMeters = _G.LexusState.CustomTextData.AimTouchSniperDist or 400
        useVisCheck = _G.LexusConfig.AimTouchSniperVisCheck
        igKnock = _G.LexusConfig.AimTouchSniperIgKnock
        igBot = _G.LexusConfig.AimTouchSniperIgBot
        predVal = _G.LexusState.CustomTextData.AimTouchSniperPred or 0
      elseif _G.LexusConfig.AimTouchScopeAll then
        cond = _G.LexusState.CustomTextData.AimTouchScopeCond or 1
        if cond == 1 and not isFiring then
          return
        end
        prioMode = _G.LexusState.CustomTextData.AimTouchScopePrio or 1
        boneIdx = _G.LexusState.CustomTextData.AimTouchScopeBone or 2
        speedVal = _G.LexusState.CustomTextData.AimTouchScopeSpeed or 40
        fovVal = _G.LexusState.CustomTextData.AimTouchScopeFOV or 20
        maxDistMeters = _G.LexusState.CustomTextData.AimTouchScopeDist or 300
        useVisCheck = _G.LexusConfig.AimTouchScopeVisCheck
        igKnock = _G.LexusConfig.AimTouchScopeIgKnock
        igBot = _G.LexusConfig.AimTouchScopeIgBot
        predVal = _G.LexusState.CustomTextData.AimTouchScopePred or 0
        recoilCompVal = _G.LexusState.CustomTextData.AimTouchScopeRecoil or 0
      else
        return
      end
    else
      if not _G.LexusConfig.AimTouchHipfire then
        return
      end
      cond = _G.LexusState.CustomTextData.AimTouchHipCond or 1
      if cond == 1 and not isFiring then
        return
      end
      prioMode = _G.LexusState.CustomTextData.AimTouchHipPrio or 1
      boneIdx = _G.LexusState.CustomTextData.AimTouchHipBone or 1
      speedVal = _G.LexusState.CustomTextData.AimTouchHipSpeed or 50
      fovVal = _G.LexusState.CustomTextData.AimTouchHipFOV or 30
      maxDistMeters = _G.LexusState.CustomTextData.AimTouchHipDist or 250
      useVisCheck = _G.LexusConfig.AimTouchHipVisCheck
      igKnock = _G.LexusConfig.AimTouchHipIgKnock
      igBot = _G.LexusConfig.AimTouchHipIgBot
    end
    local currentMaxDist = maxDistMeters * 100
    local enemies = _G.GetEnemyTargetsFromActors(currentMaxDist)
    if not enemies or #enemies == 0 then
      return
    end
    local FVector2D = import("Vector2D")
    local UGameplayStatics = import("GameplayStatics")
    local KismetMathLibrary = import("KismetMathLibrary")
    local camManager = UGameplayStatics.GetPlayerCameraManager(pc, 0)
    if not slua.isValid(camManager) then
      return
    end
    local camLoc = camManager:GetCameraLocation()
    if not camLoc then
      return
    end
    local ui_util = require("client.common.ui_util")
    if not ui_util then
      return
    end
    local viewportSize = ui_util.GetViewportSize()
    if not viewportSize then
      return
    end
    local centerX = viewportSize.X * 0.5
    local centerY = viewportSize.Y * 0.5
    local FOV_RADIUS = fovVal / 100.0 * (viewportSize.X / 2.0)
    local bestTarget
    local bestScore = 99999999
    local selBoneName = "head"
    if boneIdx == 1 then
      selBoneName = "head"
    elseif boneIdx == 2 then
      selBoneName = "spine_03"
    elseif boneIdx == 3 then
      selBoneName = "spine_01"
    elseif boneIdx == 4 then
      selBoneName = "pelvis"
    end
    for i, target in ipairs(enemies) do
      if slua.isValid(target) then
        pcall(function()
          if slua.isValid(target.Mesh) then
            target.Mesh.MeshComponentUpdateFlag = 0
          end
        end)
        if not igKnock or target.HealthStatus ~= 1 then
          if igBot then
            local tIsBot = false
            if target.bIsAI == true or target.IsAI == true then
              tIsBot = true
            end
            local pState = target.PlayerState
            if slua.isValid(pState) and (pState.bIsABot or pState.bIsBot) then
              tIsBot = true
            end
            if tIsBot then
              goto lbl_865
            end
          end
          if useVisCheck then
            local curTime = os.clock()
            local tId = type(target.GetUniqueID) == "function" and target:GetUniqueID() or tostring(target)
            _G.AimTouchVisCache = _G.AimTouchVisCache or {}
            if not _G.AimTouchVisCache[tId] or curTime - _G.AimTouchVisCache[tId].time > 0.2 then
              local isHidden = true
              pcall(function()
                if pc:LineOfSightTo(target) then
                  isHidden = false
                end
              end)
              _G.AimTouchVisCache[tId] = {hidden = isHidden, time = curTime}
            end
            if _G.AimTouchVisCache[tId].hidden then
              goto lbl_865
            end
          end
          local tPos = target:GetBonePos(selBoneName, {
            X = 0,
            Y = 0,
            Z = 0
          })
          if (not tPos or tPos.X == 0 and tPos.Y == 0 and tPos.Z == 0) and type(target.GetSocketLocation) == "function" then
            tPos = target:GetSocketLocation(selBoneName)
          end
          if (not tPos or tPos.X == 0 and tPos.Y == 0 and tPos.Z == 0) and type(target.K2_GetActorLocation) == "function" then
            tPos = target:K2_GetActorLocation()
            if tPos then
              if boneIdx == 1 then
                tPos.Z = tPos.Z + 70
              elseif boneIdx == 2 then
                tPos.Z = tPos.Z + 40
              elseif boneIdx == 3 then
                tPos.Z = tPos.Z + 20
              end
            end
          end
          if tPos and (tPos.X ~= 0 or tPos.Y ~= 0 or tPos.Z ~= 0) then
            local screen = FVector2D()
            local success = pc:ProjectWorldLocationToScreen(tPos, screen, false)
            if success and not (screen.X <= 0) and not (screen.Y <= 0) then
              local dx = screen.X - centerX
              local dy = screen.Y - centerY
              local distScreen = math.sqrt(dx * dx + dy * dy)
              if not (FOV_RADIUS < distScreen) then
                local currentScore = distScreen
                if prioMode == 2 then
                  currentScore = player:GetDistanceTo(target)
                elseif prioMode == 3 then
                  currentScore = target.Health or 100
                elseif prioMode == 4 then
                  local hp = target.Health or 100
                  local maxhp = target.HealthMax or 100
                  if maxhp <= 0 then
                    maxhp = 100
                  end
                  currentScore = hp / maxhp
                end
                if bestScore > currentScore then
                  bestScore = currentScore
                  bestTarget = target
                end
              end
            end
          end
        end
      end
      ::lbl_865::
    end
    if not slua.isValid(bestTarget) then
      return
    end
    local finalBonePos = bestTarget:GetBonePos(selBoneName, {
      X = 0,
      Y = 0,
      Z = 0
    })
    if (not finalBonePos or finalBonePos.X == 0 and finalBonePos.Y == 0 and finalBonePos.Z == 0) and type(bestTarget.GetSocketLocation) == "function" then
      finalBonePos = bestTarget:GetSocketLocation(selBoneName)
    end
    if (not finalBonePos or finalBonePos.X == 0 and finalBonePos.Y == 0 and finalBonePos.Z == 0) and type(bestTarget.K2_GetActorLocation) == "function" then
      finalBonePos = bestTarget:K2_GetActorLocation()
      if finalBonePos then
        if boneIdx == 1 then
          finalBonePos.Z = finalBonePos.Z + 70
        elseif boneIdx == 2 then
          finalBonePos.Z = finalBonePos.Z + 40
        elseif boneIdx == 3 then
          finalBonePos.Z = finalBonePos.Z + 20
        end
      end
    end
    if not finalBonePos or finalBonePos.X == 0 and finalBonePos.Y == 0 and finalBonePos.Z == 0 then
      return
    end
    local tVelocity
    pcall(function()
      if type(bestTarget.GetVelocity) == "function" then
        tVelocity = bestTarget:GetVelocity()
      end
    end)
    if isMortar and _G.LexusConfig.AimTouchMortar and 0 < predVal then
      pcall(function()
        if tVelocity and (tVelocity.X ~= 0 or tVelocity.Y ~= 0) then
          local approxDist = player:GetDistanceTo(bestTarget) / 100.0
          local approxToF = approxDist / 100.0
          local predScale = predVal / 50.0
          finalBonePos.X = finalBonePos.X + tVelocity.X * approxToF * predScale
          finalBonePos.Y = finalBonePos.Y + tVelocity.Y * approxToF * predScale
        end
      end)
    end
    if not isMortar and 0 < predVal then
      pcall(function()
        if tVelocity and (tVelocity.X ~= 0 or tVelocity.Y ~= 0) then
          local distToEnemy = player:GetDistanceTo(bestTarget) / 100.0
          local ToF = distToEnemy / 800.0 * (predVal / 50.0)
          finalBonePos.X = finalBonePos.X + tVelocity.X * ToF
          finalBonePos.Y = finalBonePos.Y + tVelocity.Y * ToF
        end
      end)
    end
    local rot = KismetMathLibrary.FindLookAtRotation(camLoc, finalBonePos)
    if not rot then
      return
    end
    local currentRot = pc:GetControlRotation()
    if not currentRot then
      return
    end
    local deltaYaw = rot.Yaw - currentRot.Yaw
    local deltaPitch = rot.Pitch - currentRot.Pitch
    if isADS then
      local camRot
      if type(camManager.GetCameraRotation) == "function" then
        camRot = camManager:GetCameraRotation()
      end
      if camRot then
        deltaYaw = deltaYaw - (camRot.Yaw - currentRot.Yaw)
        deltaPitch = deltaPitch - (camRot.Pitch - currentRot.Pitch)
      end
    end
    if 180 < deltaYaw then
      deltaYaw = deltaYaw - 360
    end
    if deltaYaw < -180 then
      deltaYaw = deltaYaw + 360
    end
    if 180 < deltaPitch then
      deltaPitch = deltaPitch - 360
    end
    if deltaPitch < -180 then
      deltaPitch = deltaPitch + 360
    end
    local smoothFactor = 0.0
    if 100 <= speedVal then
      smoothFactor = 1.0
    else
      smoothFactor = speedVal / 100.0 * 0.3
      if smoothFactor < 0.01 then
        smoothFactor = 0.01
      end
    end
    local finalPitch = currentRot.Pitch + deltaPitch * smoothFactor
    local finalYaw = currentRot.Yaw + deltaYaw * smoothFactor
    if 0 < recoilCompVal and isFiring then
      local pullDownForce = recoilCompVal / 50.0 * 1.5
      finalPitch = finalPitch - pullDownForce
    end
    if isMortar and _G.LexusConfig.AimTouchMortar then
      local targetPos = {
        X = finalBonePos.X,
        Y = finalBonePos.Y,
        Z = finalBonePos.Z
      }
      local launchPos = camLoc
      pcall(function()
        if player.K2_GetActorLocation then
          local pLoc = player:K2_GetActorLocation()
          if pLoc then
            launchPos = {
              X = pLoc.X,
              Y = pLoc.Y,
              Z = pLoc.Z + 50
            }
          end
        end
      end)
      
      local function CalcMortarTrajectory(V, G, tX, tY, tZ)
        local mDx = math.sqrt((tX - launchPos.X) ^ 2 + (tY - launchPos.Y) ^ 2) - 80
        if mDx < 500 then
          mDx = 500
        end
        local mDy = tZ - launchPos.Z
        local minVSq = G * (mDy + math.sqrt(mDx * mDx + mDy * mDy))
        if minVSq > V * V then
          V = math.sqrt(minVSq) + 100
        end
        local v2 = V * V
        local root = v2 * v2 - G * (G * mDx * mDx + 2 * mDy * v2)
        if 0 <= root then
          local angleRad = math.atan((v2 + math.sqrt(root)) / (G * mDx))
          local deg = math.deg(angleRad)
          if 35 <= deg and deg <= 89.5 then
            return true, deg, mDx / (V * math.cos(angleRad)), mDx
          end
        end
        return false, 45, 0, mDx
      end
      
      local vNear, gNear = 9070, 2744.0
      local vFar, gFar = 12520, 3920.0
      local vUltra, gUltra = 16800, 4410.0
      local isValid, physAngle, ToF, finalDx = false, 45, 0, 0
      local okNear, angNear, tofNear, dxN = CalcMortarTrajectory(vNear, gNear, targetPos.X, targetPos.Y, targetPos.Z)
      local okFar, angFar, tofFar, dxF = CalcMortarTrajectory(vFar, gFar, targetPos.X, targetPos.Y, targetPos.Z)
      local okUltra, angUltra, tofUltra, dxU = CalcMortarTrajectory(vUltra, gUltra, targetPos.X, targetPos.Y, targetPos.Z)
      if okNear and dxN <= 25000 then
        isValid, physAngle, ToF, finalDx = okNear, angNear, tofNear, dxN
      elseif okFar and dxF <= 40000 then
        isValid, physAngle, ToF, finalDx = okFar, angFar, tofFar, dxF
      elseif okUltra then
        isValid, physAngle, ToF, finalDx = okUltra, angUltra, tofUltra, dxU
      elseif okNear then
        isValid, physAngle, ToF, finalDx = okNear, angNear, tofNear, dxN
      end
      local targetCameraPitch = (physAngle - 45) / 43.0 * 90.0 - 60.0
      local targetCameraYaw = rot.Yaw
      local deltaPitchMortar = targetCameraPitch - currentRot.Pitch
      local deltaYawMortar = targetCameraYaw - currentRot.Yaw
      if 180 < deltaPitchMortar then
        deltaPitchMortar = deltaPitchMortar - 360
      end
      if deltaPitchMortar < -180 then
        deltaPitchMortar = deltaPitchMortar + 360
      end
      if 180 < deltaYawMortar then
        deltaYawMortar = deltaYawMortar - 360
      end
      if deltaYawMortar < -180 then
        deltaYawMortar = deltaYawMortar + 360
      end
      finalPitch = currentRot.Pitch + deltaPitchMortar * smoothFactor
      finalYaw = currentRot.Yaw + deltaYawMortar * smoothFactor
    end
    local finalRot = {
      Pitch = finalPitch,
      Yaw = finalYaw,
      Roll = 0
    }
    pc:SetControlRotation(finalRot, "AimTouch")
    if isShotgun and _G.LexusConfig.AimTouchSGAutoFire then
      pcall(function()
        local distToTarget = player:GetDistanceTo(bestTarget) / 100
        if distToTarget <= maxDistMeters then
          player.bIsWeaponFiring = true
          if type(player.SetIsWeaponFiring) == "function" then
            player:SetIsWeaponFiring(true)
          end
          if slua.isValid(pc) and type(pc.SetIsWeaponFiring) == "function" then
            pc:SetIsWeaponFiring(true)
          end
          local wepMgr = player.WeaponManagerComponent
          if slua.isValid(wepMgr) then
            wepMgr.bIsWeaponFiring = true
          end
          local currentWep = player:GetCurrentWeapon()
          if slua.isValid(currentWep) and type(currentWep.StartFire) == "function" then
            currentWep:StartFire()
          end
          _G.LexusState.IsAutoFiring = true
        end
      end)
    end
  end)
end

local ItemDatabase = {
  [101001] = {
    name = "AKM",
    cat = "AR",
    color = {
      R = 255,
      G = 255,
      B = 0,
      A = 255
    }
  },
  [101002] = {
    name = "M16A4",
    cat = "AR",
    color = {
      R = 255,
      G = 255,
      B = 0,
      A = 255
    }
  },
  [101003] = {
    name = "SCAR-L",
    cat = "AR",
    color = {
      R = 255,
      G = 255,
      B = 0,
      A = 255
    }
  },
  [101004] = {
    name = "M416",
    cat = "AR",
    color = {
      R = 255,
      G = 255,
      B = 0,
      A = 255
    }
  },
  [101005] = {
    name = "Groza",
    cat = "AR",
    color = {
      R = 255,
      G = 255,
      B = 0,
      A = 255
    }
  },
  [101006] = {
    name = "AUG",
    cat = "AR",
    color = {
      R = 255,
      G = 255,
      B = 0,
      A = 255
    }
  },
  [101008] = {
    name = "M762",
    cat = "AR",
    color = {
      R = 255,
      G = 255,
      B = 0,
      A = 255
    }
  },
  [102001] = {
    name = "UZI",
    cat = "SMG",
    color = {
      R = 0,
      G = 255,
      B = 255,
      A = 255
    }
  },
  [102002] = {
    name = "UMP45",
    cat = "SMG",
    color = {
      R = 0,
      G = 255,
      B = 255,
      A = 255
    }
  },
  [102003] = {
    name = "Vector",
    cat = "SMG",
    color = {
      R = 0,
      G = 255,
      B = 255,
      A = 255
    }
  },
  [102004] = {
    name = "Thompson",
    cat = "SMG",
    color = {
      R = 0,
      G = 255,
      B = 255,
      A = 255
    }
  },
  [103001] = {
    name = "Kar98K",
    cat = "Sniper",
    color = {
      R = 255,
      G = 0,
      B = 0,
      A = 255
    }
  },
  [103002] = {
    name = "M24",
    cat = "Sniper",
    color = {
      R = 255,
      G = 0,
      B = 0,
      A = 255
    }
  },
  [103003] = {
    name = "AWM",
    cat = "Sniper",
    color = {
      R = 255,
      G = 0,
      B = 0,
      A = 255
    }
  },
  [103009] = {
    name = "SLR",
    cat = "Sniper",
    color = {
      R = 255,
      G = 0,
      B = 0,
      A = 255
    }
  },
  [104001] = {
    name = "S686",
    cat = "Shotgun",
    color = {
      R = 0,
      G = 255,
      B = 0,
      A = 255
    }
  },
  [104003] = {
    name = "S12K",
    cat = "Shotgun",
    color = {
      R = 0,
      G = 255,
      B = 0,
      A = 255
    }
  },
  [104004] = {
    name = "DBS",
    cat = "Shotgun",
    color = {
      R = 0,
      G = 255,
      B = 0,
      A = 255
    }
  },
  [105001] = {
    name = "M249",
    cat = "AR",
    color = {
      R = 255,
      G = 255,
      B = 255,
      A = 255
    }
  },
  [105002] = {
    name = "DP-28",
    cat = "AR",
    color = {
      R = 255,
      G = 255,
      B = 255,
      A = 255
    }
  },
  [203004] = {
    name = "4x Scope",
    cat = "Scope",
    color = {
      R = 0,
      G = 0,
      B = 255,
      A = 255
    }
  },
  [203005] = {
    name = "8x Scope",
    cat = "Scope",
    color = {
      R = 0,
      G = 0,
      B = 255,
      A = 255
    }
  },
  [203014] = {
    name = "3x Scope",
    cat = "Scope",
    color = {
      R = 0,
      G = 0,
      B = 255,
      A = 255
    }
  },
  [203015] = {
    name = "6x Scope",
    cat = "Scope",
    color = {
      R = 0,
      G = 0,
      B = 255,
      A = 255
    }
  }
}
_G.CachedItems = {}
_G.LastScanItemTime = 0
_G.AppliedVehicleWall = {}
_G.AppliedItemESP = {}
local C_AR = {
  R = 255,
  G = 255,
  B = 0,
  A = 255
}
local C_SMG = {
  R = 0,
  G = 255,
  B = 255,
  A = 255
}
local C_Sniper = {
  R = 255,
  G = 0,
  B = 0,
  A = 255
}
local C_Shotgun = {
  R = 0,
  G = 255,
  B = 0,
  A = 255
}
local C_LMG = {
  R = 255,
  G = 255,
  B = 255,
  A = 255
}
local C_Pistol = {
  R = 200,
  G = 200,
  B = 200,
  A = 255
}
local C_Special = {
  R = 255,
  G = 0,
  B = 255,
  A = 255
}
local C_Melee = {
  R = 150,
  G = 150,
  B = 150,
  A = 255
}
local C_Scope = {
  R = 0,
  G = 0,
  B = 255,
  A = 255
}
local C_Grenade = {
  R = 255,
  G = 165,
  B = 0,
  A = 255
}
local C_Med = {
  R = 50,
  G = 255,
  B = 50,
  A = 255
}
local ItemDatabase = {
  [101001] = {
    name = "AKM",
    cat = "AR",
    color = C_AR
  },
  [101002] = {
    name = "M16A4",
    cat = "AR",
    color = C_AR
  },
  [101003] = {
    name = "SCAR-L",
    cat = "AR",
    color = C_AR
  },
  [101004] = {
    name = "M416",
    cat = "AR",
    color = C_AR
  },
  [101005] = {
    name = "Groza",
    cat = "AR",
    color = C_AR
  },
  [101006] = {
    name = "AUG",
    cat = "AR",
    color = C_AR
  },
  [101007] = {
    name = "QBZ",
    cat = "AR",
    color = C_AR
  },
  [101008] = {
    name = "M762",
    cat = "AR",
    color = C_AR
  },
  [101009] = {
    name = "Mk47 Mutant",
    cat = "AR",
    color = C_AR
  },
  [101010] = {
    name = "G36C",
    cat = "AR",
    color = C_AR
  },
  [101011] = {
    name = "AC-VAL",
    cat = "AR",
    color = C_AR
  },
  [101012] = {
    name = "Honey Badger",
    cat = "AR",
    color = C_AR
  },
  [101100] = {
    name = "FAMAS",
    cat = "AR",
    color = C_AR
  },
  [101101] = {
    name = "ASM Abakan AR",
    cat = "AR",
    color = C_AR
  },
  [101102] = {
    name = "ACE32",
    cat = "AR",
    color = C_AR
  },
  [102001] = {
    name = "UZI",
    cat = "SMG",
    color = C_SMG
  },
  [102002] = {
    name = "UMP45",
    cat = "SMG",
    color = C_SMG
  },
  [102003] = {
    name = "Vector",
    cat = "SMG",
    color = C_SMG
  },
  [102004] = {
    name = "Thompson SMG",
    cat = "SMG",
    color = C_SMG
  },
  [102005] = {
    name = "PP-19 Bizon",
    cat = "SMG",
    color = C_SMG
  },
  [102007] = {
    name = "MP5K",
    cat = "SMG",
    color = C_SMG
  },
  [102008] = {
    name = "JS9",
    cat = "SMG",
    color = C_SMG
  },
  [102105] = {
    name = "P90",
    cat = "SMG",
    color = C_SMG
  },
  [103001] = {
    name = "Kar98K",
    cat = "Sniper",
    color = C_Sniper
  },
  [103002] = {
    name = "M24",
    cat = "Sniper",
    color = C_Sniper
  },
  [103003] = {
    name = "AWM",
    cat = "Sniper",
    color = C_Sniper
  },
  [103004] = {
    name = "SKS",
    cat = "Sniper",
    color = C_Sniper
  },
  [103005] = {
    name = "VSS",
    cat = "Sniper",
    color = C_Sniper
  },
  [103006] = {
    name = "Mini14",
    cat = "Sniper",
    color = C_Sniper
  },
  [103007] = {
    name = "Mk14",
    cat = "Sniper",
    color = C_Sniper
  },
  [103008] = {
    name = "Win94",
    cat = "Sniper",
    color = C_Sniper
  },
  [103009] = {
    name = "SLR",
    cat = "Sniper",
    color = C_Sniper
  },
  [103010] = {
    name = "QBU",
    cat = "Sniper",
    color = C_Sniper
  },
  [103011] = {
    name = "Mosin Nagant",
    cat = "Sniper",
    color = C_Sniper
  },
  [103012] = {
    name = "AMR",
    cat = "Sniper",
    color = C_Sniper
  },
  [103100] = {
    name = "Mk12",
    cat = "Sniper",
    color = C_Sniper
  },
  [103101] = {
    name = "TR-2A Air Gun",
    cat = "Sniper",
    color = C_Sniper
  },
  [103102] = {
    name = "DSR",
    cat = "Sniper",
    color = C_Sniper
  },
  [103103] = {
    name = "Sniper Rifle",
    cat = "Sniper",
    color = C_Sniper
  },
  [103104] = {
    name = "Sniper Rifle",
    cat = "Sniper",
    color = C_Sniper
  },
  [103105] = {
    name = "SR",
    cat = "Sniper",
    color = C_Sniper
  },
  [104001] = {
    name = "S686",
    cat = "Shotgun",
    color = C_Shotgun
  },
  [104002] = {
    name = "S1897",
    cat = "Shotgun",
    color = C_Shotgun
  },
  [104003] = {
    name = "S12K",
    cat = "Shotgun",
    color = C_Shotgun
  },
  [104004] = {
    name = "DBS",
    cat = "Shotgun",
    color = C_Shotgun
  },
  [104100] = {
    name = "SPAS-12",
    cat = "Shotgun",
    color = C_Shotgun
  },
  [104101] = {
    name = "M1014",
    cat = "Shotgun",
    color = C_Shotgun
  },
  [104102] = {
    name = "NS2000",
    cat = "Shotgun",
    color = C_Shotgun
  },
  [105001] = {
    name = "M249",
    cat = "LMG",
    color = C_LMG
  },
  [105002] = {
    name = "DP-28",
    cat = "LMG",
    color = C_LMG
  },
  [105003] = {
    name = "M134",
    cat = "LMG",
    color = C_LMG
  },
  [105010] = {
    name = "MG3",
    cat = "LMG",
    color = C_LMG
  },
  [105101] = {
    name = "Gatling",
    cat = "LMG",
    color = C_LMG
  },
  [105115] = {
    name = "Lib Gatling MG",
    cat = "LMG",
    color = C_LMG
  },
  [105004] = {
    name = "Flamethrower",
    cat = "LMG",
    color = C_LMG
  },
  [105006] = {
    name = "M2 Fixed MG",
    cat = "LMG",
    color = C_LMG
  },
  [105007] = {
    name = "Gatling Fixed MG",
    cat = "LMG",
    color = C_LMG
  },
  [105008] = {
    name = "Mounted Flamethrower",
    cat = "LMG",
    color = C_LMG
  },
  [105009] = {
    name = "M2 Mounted MG",
    cat = "LMG",
    color = C_LMG
  },
  [105102] = {
    name = "Vehicle SG",
    cat = "LMG",
    color = C_LMG
  },
  [105103] = {
    name = "RPG",
    cat = "LMG",
    color = C_LMG
  },
  [105104] = {
    name = "RPG",
    cat = "LMG",
    color = C_LMG
  },
  [105105] = {
    name = "PowPow MG",
    cat = "LMG",
    color = C_LMG
  },
  [105106] = {
    name = "Tank Cannon",
    cat = "LMG",
    color = C_LMG
  },
  [105107] = {
    name = "Tank MG",
    cat = "LMG",
    color = C_LMG
  },
  [105108] = {
    name = "Tank Flare Gun",
    cat = "LMG",
    color = C_LMG
  },
  [105116] = {
    name = "Lib Autocannon",
    cat = "LMG",
    color = C_LMG
  },
  [105117] = {
    name = "Jet Missile",
    cat = "LMG",
    color = C_LMG
  },
  [105118] = {
    name = "Jet Autocannon",
    cat = "LMG",
    color = C_LMG
  },
  [106001] = {
    name = "P92",
    cat = "Pistol",
    color = C_Pistol
  },
  [106002] = {
    name = "P1911",
    cat = "Pistol",
    color = C_Pistol
  },
  [106003] = {
    name = "R1895",
    cat = "Pistol",
    color = C_Pistol
  },
  [106004] = {
    name = "P18C",
    cat = "Pistol",
    color = C_Pistol
  },
  [106005] = {
    name = "R45",
    cat = "Pistol",
    color = C_Pistol
  },
  [106006] = {
    name = "Sawed-off",
    cat = "Pistol",
    color = C_Pistol
  },
  [106008] = {
    name = "Skorpion",
    cat = "Pistol",
    color = C_Pistol
  },
  [106010] = {
    name = "Desert Eagle",
    cat = "Pistol",
    color = C_Pistol
  },
  [106007] = {
    name = "Flare Gun",
    cat = "Pistol",
    color = C_Pistol
  },
  [106009] = {
    name = "Flare Gun",
    cat = "Pistol",
    color = C_Pistol
  },
  [106011] = {
    name = "Dual MP7",
    cat = "Pistol",
    color = C_Pistol
  },
  [106012] = {
    name = "Welding Gun",
    cat = "Pistol",
    color = C_Pistol
  },
  [106013] = {
    name = "Stun Gun",
    cat = "Pistol",
    color = C_Pistol
  },
  [106101] = {
    name = "Vehicle Flare",
    cat = "Pistol",
    color = C_Pistol
  },
  [106103] = {
    name = "Flare Gun",
    cat = "Pistol",
    color = C_Pistol
  },
  [106106] = {
    name = "Flare (Empty)",
    cat = "Pistol",
    color = C_Pistol
  },
  [106107] = {
    name = "Respawn Flare",
    cat = "Pistol",
    color = C_Pistol
  },
  [106203] = {
    name = "Magnet Gun",
    cat = "Pistol",
    color = C_Pistol
  },
  [107001] = {
    name = "Crossbow",
    cat = "Special",
    color = C_Special
  },
  [107002] = {
    name = "RPG-7",
    cat = "Special",
    color = C_Special
  },
  [107003] = {
    name = "Riot shield",
    cat = "Special",
    color = C_Special
  },
  [107004] = {
    name = "Combat Drone",
    cat = "Special",
    color = C_Special
  },
  [107005] = {
    name = "Panzerfaust",
    cat = "Special",
    color = C_Special
  },
  [107006] = {
    name = "RPG-7",
    cat = "Special",
    color = C_Special
  },
  [107007] = {
    name = "Tactical Crossbow",
    cat = "Special",
    color = C_Special
  },
  [107008] = {
    name = "Explosive Bow",
    cat = "Special",
    color = C_Special
  },
  [107009] = {
    name = "Explosive Bow",
    cat = "Special",
    color = C_Special
  },
  [107010] = {
    name = "M79 Smoke Launcher",
    cat = "Special",
    color = C_Special
  },
  [107019] = {
    name = "Atlas Gauntlet",
    cat = "Special",
    color = C_Special
  },
  [107020] = {
    name = "Explosive Crossbow",
    cat = "Special",
    color = C_Special
  },
  [107021] = {
    name = "Mercury Hammer",
    cat = "Special",
    color = C_Special
  },
  [107022] = {
    name = "Fishbones Rocket",
    cat = "Special",
    color = C_Special
  },
  [107031] = {
    name = "Summer Grenade Launcher",
    cat = "Special",
    color = C_Special
  },
  [107032] = {
    name = "Summer Bazooka",
    cat = "Special",
    color = C_Special
  },
  [107033] = {
    name = "Summer MG",
    cat = "Special",
    color = C_Special
  },
  [107034] = {
    name = "Color Bazooka",
    cat = "Special",
    color = C_Special
  },
  [107035] = {
    name = "Bubble MG",
    cat = "Special",
    color = C_Special
  },
  [107036] = {
    name = "Snowball Blaster",
    cat = "Special",
    color = C_Special
  },
  [107037] = {
    name = "Water Orb Blaster",
    cat = "Special",
    color = C_Special
  },
  [107092] = {
    name = "MGL",
    cat = "Special",
    color = C_Special
  },
  [107093] = {
    name = "M202 Quad RPG",
    cat = "Special",
    color = C_Special
  },
  [107094] = {
    name = "AT4-A Laser Missile",
    cat = "Special",
    color = C_Special
  },
  [107095] = {
    name = "M202 Quad RPG",
    cat = "Special",
    color = C_Special
  },
  [107096] = {
    name = "M79 Sawed-off",
    cat = "Special",
    color = C_Special
  },
  [107097] = {
    name = "M79",
    cat = "Special",
    color = C_Special
  },
  [107098] = {
    name = "MGL",
    cat = "Special",
    color = C_Special
  },
  [107099] = {
    name = "M3E1-A",
    cat = "Special",
    color = C_Special
  },
  [107901] = {
    name = "Zombie Piercer",
    cat = "Special",
    color = C_Special
  },
  [107903] = {
    name = "Mounted RPG",
    cat = "Special",
    color = C_Special
  },
  [107904] = {
    name = "Helicopter RPG",
    cat = "Special",
    color = C_Special
  },
  [107911] = {
    name = "M3E1-B Missile",
    cat = "Special",
    color = C_Special
  },
  [108001] = {
    name = "Machete",
    cat = "Melee",
    color = C_Melee
  },
  [108002] = {
    name = "Crowbar",
    cat = "Melee",
    color = C_Melee
  },
  [108003] = {
    name = "Sickle",
    cat = "Melee",
    color = C_Melee
  },
  [108004] = {
    name = "Pan",
    cat = "Melee",
    color = C_Melee
  },
  [108005] = {
    name = "Dagger",
    cat = "Melee",
    color = C_Melee
  },
  [108006] = {
    name = "Mutation Blade",
    cat = "Melee",
    color = C_Melee
  },
  [108007] = {
    name = "Mutation Gauntlets",
    cat = "Melee",
    color = C_Melee
  },
  [203001] = {
    name = "Red Dot Sight",
    cat = "Scope",
    color = C_Scope
  },
  [203002] = {
    name = "Holographic Sight",
    cat = "Scope",
    color = C_Scope
  },
  [203003] = {
    name = "2x Scope",
    cat = "Scope",
    color = C_Scope
  },
  [203004] = {
    name = "4x Scope",
    cat = "Scope",
    color = C_Scope
  },
  [203005] = {
    name = "8x Scope",
    cat = "Scope",
    color = C_Scope
  },
  [203014] = {
    name = "3x Scope",
    cat = "Scope",
    color = C_Scope
  },
  [203015] = {
    name = "6x Scope",
    cat = "Scope",
    color = C_Scope
  },
  [602001] = {
    name = "Stun Grenade",
    cat = "Grenade",
    color = C_Grenade
  },
  [602002] = {
    name = "Smoke Grenade",
    cat = "Grenade",
    color = C_Grenade
  },
  [602003] = {
    name = "Molotov",
    cat = "Grenade",
    color = C_Grenade
  },
  [602004] = {
    name = "Frag Grenade",
    cat = "Grenade",
    color = C_Grenade
  },
  [601001] = {
    name = "N\198\176\225\187\155c T\196\131ng L\225\187\177c",
    cat = "Med",
    color = C_Med
  },
  [601002] = {
    name = "Ti\195\170m Adrenaline",
    cat = "Med",
    color = C_Med
  },
  [601003] = {
    name = "Thu\225\187\145c Gi\225\186\163m \196\144au",
    cat = "Med",
    color = C_Med
  },
  [601004] = {
    name = "B\196\131ng G\225\186\161c",
    cat = "Med",
    color = C_Med
  },
  [601005] = {
    name = "B\225\187\153 S\198\161 C\225\187\169u",
    cat = "Med",
    color = C_Med
  },
  [601006] = {
    name = "B\225\187\153 C\225\187\169u Th\198\176\198\161ng",
    cat = "Med",
    color = C_Med
  },
  [601009] = {
    name = "B\196\131ng G\225\186\161c Nhanh",
    cat = "Med",
    color = C_Med
  },
  [601010] = {
    name = "S\198\161 C\225\187\169u Nhanh",
    cat = "Med",
    color = C_Med
  },
  [601011] = {
    name = "B\196\131ng G\225\186\161c Q\196\144",
    cat = "Med",
    color = C_Med
  },
  [601012] = {
    name = "N\198\176\225\187\155c \196\144\225\186\173m \196\144\225\186\183c",
    cat = "Med",
    color = C_Med
  },
  [601020] = {
    name = "B\196\131ng G\225\186\161c",
    cat = "Med",
    color = C_Med
  },
  [601021] = {
    name = "B\225\187\153 S\198\161 C\225\187\169u",
    cat = "Med",
    color = C_Med
  },
  [601022] = {
    name = "B\225\187\153 C\225\187\169u Th\198\176\198\161ng",
    cat = "Med",
    color = C_Med
  },
  [601023] = {
    name = "Ti\195\170m Adrenaline",
    cat = "Med",
    color = C_Med
  },
  [601061] = {
    name = "B\225\187\153 C\225\187\169u Th\198\176\198\161ng",
    cat = "Med",
    color = C_Med
  },
  [601077] = {
    name = "S\198\161 C\225\187\169u Chi\225\186\191n Thu\225\186\173t",
    cat = "Med",
    color = C_Med
  },
  [601078] = {
    name = "S\198\161 C\225\187\169u To\195\160n N\196\131ng",
    cat = "Med",
    color = C_Med
  },
  [601079] = {
    name = "C\225\187\169u Th\198\176\198\161ng To\195\160n N\196\131ng",
    cat = "Med",
    color = C_Med
  },
  [601080] = {
    name = "B\196\131ng G\225\186\161c Q\196\144",
    cat = "Med",
    color = C_Med
  },
  [601081] = {
    name = "N\198\176\225\187\155c \196\144\225\186\173m \196\144\225\186\183c",
    cat = "Med",
    color = C_Med
  },
  [601084] = {
    name = "S\198\161 C\225\187\169u Nhanh",
    cat = "Med",
    color = C_Med
  },
  [601085] = {
    name = "C\225\187\169u Th\198\176\198\161ng Nhanh",
    cat = "Med",
    color = C_Med
  },
  [601095] = {
    name = "M\195\161y AED (H\225\187\147i Sinh)",
    cat = "Med",
    color = C_Med
  },
  [601096] = {
    name = "Chu\225\186\169n B\225\187\139 Chi\225\186\191n \196\144\225\186\165u",
    cat = "Med",
    color = C_Med
  },
  [602054] = {
    name = "Ti\225\186\191p T\225\186\191 Y T\225\186\191",
    cat = "Med",
    color = C_Med
  },
  [602069] = {
    name = "C\225\187\169u Tr\225\187\163 Kh\225\186\169n C\225\186\165p",
    cat = "Med",
    color = C_Med
  }
}
_G.CachedItems = {}
_G.LastScanItemTime = 0
_G.AppliedVehicleWall = {}
_G.AppliedItemESP = {}
if _G.LexusConfig.EspLuckyEgg == nil then
  _G.LexusConfig.EspLuckyEgg = false
end
_G.YtMursleenConfig = _G.YtMursleenConfig or {}
_G.YtMursleenConfig.EspLuckyEgg = _G.LexusConfig.EspLuckyEgg == true
_G.RealNow = _G.RealNow or function()
  return os.clock()
end
_G.LastScanLuckyEggTime = _G.LastScanLuckyEggTime or 0
_G.CachedLuckyEggs = _G.CachedLuckyEggs or {}
_G.LuckyEggESP_MaxLabels = _G.LuckyEggESP_MaxLabels or 60
_G.LuckyEggESP_MaxDistance = tonumber(_G.LuckyEggESP_MaxDistance) or 150
_G.LuckyEggESP_MaxDistanceCm = (_G.LuckyEggESP_MaxDistance or 150) * 100
do
  local C_EGG = {
    R = 255,
    G = 165,
    B = 0,
    A = 255
  }
  local LuckyEggDatabase = {
    [2230001] = {
      name = "Lv. 1 Lucky Egg",
      color = C_EGG
    },
    [2230002] = {
      name = "Lv. 2 Lucky Egg",
      color = C_EGG
    },
    [2230003] = {
      name = "Lv. 3 Lucky Egg",
      color = C_EGG
    },
    [2230004] = {
      name = "Lv. 4 Lucky Egg",
      color = C_EGG
    }
  }
  
  function _G.RunLuckyEggESP(pc)
    if not _G.LexusConfig.EspLuckyEgg then
      _G.CachedLuckyEggs = {}
      return
    end
    local curTime = _G.RealNow()
    if curTime - (_G.LastScanLuckyEggTime or 0) < 0.75 then
      return
    end
    _G.LastScanLuckyEggTime = curTime
    local GameplayData = package.loaded["GameLua.GameCore.Data.GameplayData"] or require("GameLua.GameCore.Data.GameplayData")
    local player = GameplayData and GameplayData.GetPlayerCharacter and GameplayData.GetPlayerCharacter()
    if not player or not slua.isValid(player) then
      return
    end
    local APickUp = import("PickUpWrapperActor") or import("STPickupWrapperActor")
    if not APickUp then
      return
    end
    local maxDistM = tonumber(_G.LuckyEggESP_MaxDistance) or 150
    if maxDistM <= 0 then
      maxDistM = 150
    end
    local maxDistCm = maxDistM * 100
    local candidates = {}
    local seen = {}
    
    local function scanActors(Actors)
      if not Actors then
        return
      end
      local count = Actors.Num and Actors:Num() or 0
      for i = 0, count - 1 do
        local item = Actors:Get(i)
        if slua.isValid(item) and not item.bHidden then
          do
            local itemId
            if item.DefineID and item.DefineID.TypeSpecificID then
              itemId = item.DefineID.TypeSpecificID
            elseif item.DefineId then
              itemId = item.DefineId
            end
            local data = itemId and LuckyEggDatabase[itemId]
            if data then
              local key = tostring(item)
              if not seen[key] then
                local dist = 0
                pcall(function()
                  dist = player:GetDistanceTo(item)
                end)
                if dist and 0 < dist and dist <= maxDistCm then
                  seen[key] = true
                  candidates[#candidates + 1] = {
                    act = item,
                    name = data.name,
                    color = data.color,
                    d = dist,
                    off = {
                      X = 0,
                      Y = 0,
                      Z = 40
                    }
                  }
                end
              end
            end
          end
        end
      end
    end
    
    pcall(function()
      scanActors(Game and Game.GetActorsByClass and Game:GetActorsByClass(APickUp))
    end)
    pcall(function()
      local GS = import("GameplayStatics")
      local ui_util = require("client.common.ui_util")
      local gameInstance = ui_util and ui_util.GetGameInstance()
      if GS and gameInstance and UEnums then
        local arr = slua.Array(UEnums.EPropertyClass.Object, APickUp)
        if arr then
          scanActors(GS.GetAllActorsOfClass(gameInstance, APickUp, arr))
        end
      end
    end)
    table.sort(candidates, function(a, b)
      return (a.d or 0) < (b.d or 0)
    end)
    _G.CachedLuckyEggs = {}
    local maxN = _G.LuckyEggESP_MaxLabels or 60
    for i = 1, math.min(#candidates, maxN) do
      _G.CachedLuckyEggs[i] = candidates[i]
    end
  end
  
  function _G.DrawLuckyEggESP(pc)
    if not _G.LexusConfig.EspLuckyEgg then
      return
    end
    local list = _G.CachedLuckyEggs
    if not list or #list == 0 then
      return
    end
    local MyHUD
    pcall(function()
      if pc and pc.MyHUD then
        MyHUD = pc.MyHUD
      end
      if not MyHUD and slua_GameFrontendHUD then
        local c = slua_GameFrontendHUD:GetPlayerController()
        if c and c.MyHUD then
          MyHUD = c.MyHUD
        end
      end
    end)
    if not MyHUD or not MyHUD.AddDebugText then
      return
    end
    local player
    pcall(function()
      local GD = package.loaded["GameLua.GameCore.Data.GameplayData"] or require("GameLua.GameCore.Data.GameplayData")
      player = GD and GD.GetPlayerCharacter and GD.GetPlayerCharacter()
    end)
    local maxDistM = tonumber(_G.LuckyEggESP_MaxDistance) or 150
    if maxDistM <= 0 then
      maxDistM = 150
    end
    for _, it in ipairs(list) do
      if it.act and slua.isValid(it.act) then
        local distM = 0
        if player and player.GetDistanceTo then
          pcall(function()
            distM = player:GetDistanceTo(it.act) / 100
          end)
        end
        if distM <= 0 then
          distM = (it.d or 0) / 100
        end
        if 0 < distM and maxDistM >= distM then
          do
            local text = string.format("%s [%dm]", it.name, math.floor(distM or 0))
            local col = it.color or C_EGG
            local scale = math.max(0.7, 1.2 - (distM or 0) / (maxDistM * 2))
            pcall(function()
              MyHUD:AddDebugText(text, it.act, 0.06, it.off or {
                X = 0,
                Y = 0,
                Z = 40
              }, it.off or {
                X = 0,
                Y = 0,
                Z = 40
              }, col, true, false, true, nil, scale, true)
            end)
          end
        end
      end
    end
  end
  
  function _G.StartLuckyEggESPLoop()
    if _G._LuckyEggESPLoopRunning then
      return
    end
    _G._LuckyEggESPLoopRunning = true
    local ok, ticker = pcall(require, "common.time_ticker")
    if not (ok and ticker) or not ticker.AddTimerLoop then
      return
    end
    ticker.AddTimerLoop(0, function()
      pcall(function()
        local GD = package.loaded["GameLua.GameCore.Data.GameplayData"] or require("GameLua.GameCore.Data.GameplayData")
        local pc = GD and GD.GetPlayerController and GD.GetPlayerController()
        _G.RunLuckyEggESP(pc)
        _G.DrawLuckyEggESP(pc)
      end)
    end, -1, 0.15)
  end
  
  pcall(_G.StartLuckyEggESPLoop)
  print("YT-MURSLEEN CHEATS ESP EGGS")
end

function _G.RunOptimizedItemAndVehicleESP(pc)
  local curTime = os.clock()
  if curTime - _G.LastScanItemTime > 1.0 then
    _G.LastScanItemTime = curTime
    local player = GameplayData.GetPlayerCharacter()
    if not slua.isValid(player) then
      return
    end
    if _G.LexusConfig.WallVehicle then
      local ASTExtraVehicleBase = import("STExtraVehicleBase")
      if ASTExtraVehicleBase then
        local Actors = Game:GetActorsByClass(ASTExtraVehicleBase)
        if Actors then
          local count = Actors:Num() or 0
          for i = 0, count - 1 do
            local vehicle = Actors:Get(i)
            if slua.isValid(vehicle) and vehicle.GetMesh then
              local dist = player:GetDistanceTo(vehicle)
              if dist <= 200000 then
                local vId = tostring(vehicle)
                if not _G.AppliedVehicleWall[vId] then
                  local mesh = vehicle:GetMesh()
                  if slua.isValid(mesh) then
                    local matInterface = mesh:GetMaterial(0)
                    if slua.isValid(matInterface) then
                      local baseMat = matInterface:GetBaseMaterial()
                      if slua.isValid(baseMat) then
                        baseMat.bDisableDepthTest = true
                        baseMat.BlendMode = 2
                        _G.AppliedVehicleWall[vId] = true
                      end
                    end
                  end
                end
              end
            end
          end
        end
      end
    else
      _G.AppliedVehicleWall = {}
    end
    if _G.LexusConfig.EspItem_Master then
      local APickUpWrapperActor = import("PickUpWrapperActor") or import("STPickupWrapperActor")
      if APickUpWrapperActor then
        local Actors = Game:GetActorsByClass(APickUpWrapperActor)
        _G.CachedItems = {}
        if Actors then
          local count = Actors:Num() or 0
          for i = 0, count - 1 do
            local item = Actors:Get(i)
            if slua.isValid(item) then
              local dist = player:GetDistanceTo(item)
              if dist <= 7000 then
                local itemId = item.DefineID and item.DefineID.TypeSpecificID or item.DefineId
                local itemData = ItemDatabase[itemId]
                if itemData then
                  local isShow = false
                  if itemData.cat == "AR" and _G.LexusConfig.EspItem_AR then
                    isShow = true
                  elseif itemData.cat == "Sniper" and _G.LexusConfig.EspItem_Sniper then
                    isShow = true
                  elseif itemData.cat == "SMG" and _G.LexusConfig.EspItem_SMG then
                    isShow = true
                  elseif itemData.cat == "Shotgun" and _G.LexusConfig.EspItem_Shotgun then
                    isShow = true
                  elseif itemData.cat == "LMG" and _G.LexusConfig.EspItem_LMG then
                    isShow = true
                  elseif itemData.cat == "Pistol" and _G.LexusConfig.EspItem_Pistol then
                    isShow = true
                  elseif itemData.cat == "Melee" and _G.LexusConfig.EspItem_Melee then
                    isShow = true
                  elseif itemData.cat == "Special" and _G.LexusConfig.EspItem_Special then
                    isShow = true
                  elseif itemData.cat == "Grenade" and _G.LexusConfig.EspItem_Grenade then
                    isShow = true
                  elseif itemData.cat == "Scope" and _G.LexusConfig.EspItem_Scope then
                    isShow = true
                  elseif itemData.cat == "Med" and _G.LexusConfig.EspItem_Med then
                    isShow = true
                  end
                  if isShow then
                    table.insert(_G.CachedItems, item)
                    local iId = tostring(item)
                    if not _G.AppliedItemESP[iId] then
                      local meshes = {}
                      if item.GetPickupMesh then
                        local pMesh = item:GetPickupMesh()
                        if slua.isValid(pMesh) then
                          table.insert(meshes, pMesh)
                        end
                      end
                      local childs = item:GetComponentsByClass(import("StaticMeshComponent"))
                      if childs then
                        for _, v in pairs(childs) do
                          if slua.isValid(v) then
                            table.insert(meshes, v)
                          end
                        end
                      end
                      for _, mesh in pairs(meshes) do
                        pcall(function()
                          mesh:SetRenderCustomDepth(true)
                        end)
                        for mi = 0, 8 do
                          local mid = mesh:CreateAndSetMaterialInstanceDynamic(mi)
                          if slua.isValid(mid) then
                            do
                              local colorVisible = {
                                R = 50,
                                G = 50,
                                B = 0,
                                A = 10
                              }
                              pcall(function()
                                mid:SetVectorParameterValue("LightColor", colorVisible)
                                mid:SetVectorParameterValue("ParaScaleOffset", {
                                  R = 3,
                                  G = 3,
                                  B = 0,
                                  A = 0
                                })
                                mid:SetScalarParameterValue("RimLight", 999)
                                mid:SetScalarParameterValue("Brightness", 999)
                                mid:SetScalarParameterValue("Exposure", 999)
                              end)
                            end
                          end
                        end
                      end
                      _G.AppliedItemESP[iId] = true
                    end
                  end
                end
              end
            end
          end
        end
      end
    else
      _G.AppliedItemESP = {}
      _G.CachedItems = {}
    end
  end
  if _G.LexusConfig.EspItem_Master and slua.isValid(pc) and pc.MyHUD then
    local hud = pc.MyHUD
    local player = GameplayData.GetPlayerCharacter()
    for _, item in ipairs(_G.CachedItems) do
      if slua.isValid(item) then
        local itemId = item.DefineID and item.DefineID.TypeSpecificID or item.DefineId
        if itemId and ItemDatabase[itemId] then
          local itemData = ItemDatabase[itemId]
          local dist = (player.GetDistanceTo and player:GetDistanceTo(item) or 0) / 100
          local displayText = string.format("%s [%.0fm]", itemData.name, dist)
          local textColor = {
            R = itemData.color.R,
            G = itemData.color.G,
            B = itemData.color.B,
            A = 255
          }
          hud:AddDebugText(displayText, item, 0.06, {
            X = 0,
            Y = 0,
            Z = 50
          }, {
            X = 0,
            Y = 0,
            Z = 50
          }, textColor, true, false, true, nil, 0.8, true)
        end
      end
    end
  end
end

local BTN_BP = "/Game/UMG/UI_BP/Common/BaseComponent/CommonBaseComponent_TextButton_UIBP.CommonBaseComponent_TextButton_UIBP"
local EnemyCounterWidget, WarningTargetWidget
local LastCounterTime = 0

function _G.CleanUpEnemyCounterWidget()
  if EnemyCounterWidget and slua.isValid(EnemyCounterWidget) then
    EnemyCounterWidget:RemoveFromParent()
  end
  EnemyCounterWidget = nil
  if WarningTargetWidget and slua.isValid(WarningTargetWidget) then
    WarningTargetWidget:RemoveFromParent()
  end
  WarningTargetWidget = nil
end

local function CreateEnemyCounterWidget()
  if EnemyCounterWidget then
    if slua.isValid(EnemyCounterWidget) then
      return EnemyCounterWidget
    else
      EnemyCounterWidget = nil
    end
  end
  pcall(function()
    local btn = slua.loadUI(BTN_BP)
    if not btn or not slua.isValid(btn) then
      return
    end
    require("game_frontend_hud").AddToContainer(UIContainers.Top, btn, 10500)
    if btn.RichText_Content then
      btn.RichText_Content:SetText("K\225\186\187 \196\144\225\187\139ch: 0  |  G\225\186\167n Nh\225\186\165t: 0m")
      local fontInfo = btn.RichText_Content.Font
      if fontInfo then
        fontInfo.Size = 16
        btn.RichText_Content:SetFont(fontInfo)
      end
    end
    local WidgetLayoutLibrary = import("WidgetLayoutLibrary")
    local slot = WidgetLayoutLibrary.SlotAsCanvasSlot(btn)
    if slot then
      slot:SetAnchors(FAnchors(0.5, 0, 0.5, 0))
      slot:SetAlignment(FVector2D(0.5, 0))
      slot:SetPosition(FVector2D(0, 30))
      slot:SetSize(FVector2D(240, 36))
    end
    btn:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
    EnemyCounterWidget = btn
  end)
  return EnemyCounterWidget
end

local function CreateWarningTargetWidget()
  if WarningTargetWidget then
    if slua.isValid(WarningTargetWidget) then
      return WarningTargetWidget
    else
      WarningTargetWidget = nil
    end
  end
  pcall(function()
    local btn = slua.loadUI(BTN_BP)
    if not btn or not slua.isValid(btn) then
      return
    end
    require("game_frontend_hud").AddToContainer(UIContainers.Top, btn, 10501)
    if btn.RichText_Content then
      btn.RichText_Content:SetText("\196\144\225\187\138CH \196\144ANG NH\195\140N V\225\187\128 PH\195\141A B\225\186\160N")
      local fontInfo = btn.RichText_Content.Font
      if fontInfo then
        fontInfo.Size = 18
        btn.RichText_Content:SetFont(fontInfo)
      end
    end
    local WidgetLayoutLibrary = import("WidgetLayoutLibrary")
    local slot = WidgetLayoutLibrary.SlotAsCanvasSlot(btn)
    if slot then
      slot:SetAnchors(FAnchors(0.5, 0, 0.5, 0))
      slot:SetAlignment(FVector2D(0.5, 0))
      slot:SetPosition(FVector2D(0, 75))
      slot:SetSize(FVector2D(260, 36))
    end
    btn:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
    WarningTargetWidget = btn
  end)
  return WarningTargetWidget
end

local function _M_DrawCounter()
  if isExpired then
    _G.CleanUpEnemyCounterWidget()
    return
  end
  pcall(function()
    local player = GameplayData.GetPlayerCharacter()
    if not slua.isValid(player) then
      if EnemyCounterWidget and slua.isValid(EnemyCounterWidget) then
        EnemyCounterWidget:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
      end
      if WarningTargetWidget and slua.isValid(WarningTargetWidget) then
        WarningTargetWidget:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
      end
      return
    end
    local widgetCounter = CreateEnemyCounterWidget()
    local widgetWarning = CreateWarningTargetWidget()
    if widgetCounter and slua.isValid(widgetCounter) then
      widgetCounter:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
    end
    local curTime = os.clock()
    if 0.5 < curTime - LastCounterTime then
      LastCounterTime = curTime
      local myTeam = player.TeamID or type(player.GetTeamID) == "function" and player:GetTeamID() or 0
      local count = 0
      local nearest = 9999
      local isBeingTargeted = false
      local KismetMathLibrary = import("KismetMathLibrary")
      local pc = player:GetPlayerControllerSafety()
      local allCharacters = {}
      if GameplayData.GetAllPlayerCharacters then
        allCharacters = GameplayData.GetAllPlayerCharacters()
      elseif GameplayData.GameCharacters then
        for _, char in pairs(GameplayData.GameCharacters) do
          table.insert(allCharacters, char)
        end
      end
      for _, tPawn in pairs(allCharacters) do
        if slua.isValid(tPawn) and tPawn ~= player then
          local isAlive = false
          if tPawn.HealthStatus ~= nil then
            isAlive = tPawn.HealthStatus ~= 2
          else
            isAlive = 0 < (tPawn.Health or 0) or type(tPawn.IsAlive) == "function" and tPawn:IsAlive()
          end
          if isAlive then
            local tTeam = tPawn.TeamID or type(tPawn.GetTeamID) == "function" and tPawn:GetTeamID() or 0
            if tTeam ~= myTeam then
              count = count + 1
              local d = math.floor(player:GetDistanceTo(tPawn) / 100)
              if nearest > d then
                nearest = d
              end
              if _G.LexusConfig.EspAimWarning and not isBeingTargeted and d < 400 then
                local eLoc = type(tPawn.K2_GetActorLocation) == "function" and tPawn:K2_GetActorLocation()
                local pLoc = type(player.K2_GetActorLocation) == "function" and player:K2_GetActorLocation()
                if eLoc and pLoc and KismetMathLibrary then
                  local lookRot = KismetMathLibrary.FindLookAtRotation(eLoc, pLoc)
                  local eRot
                  if type(tPawn.GetControlRotation) == "function" then
                    eRot = tPawn:GetControlRotation()
                  elseif type(tPawn.GetActorRotation) == "function" then
                    eRot = tPawn:GetActorRotation()
                  end
                  if eRot and lookRot then
                    local dYaw = math.abs(eRot.Yaw - lookRot.Yaw)
                    if 180 < dYaw then
                      dYaw = 360 - dYaw
                    end
                    local dPitch = math.abs(eRot.Pitch - lookRot.Pitch)
                    if 180 < dPitch then
                      dPitch = 360 - dPitch
                    end
                    if dYaw < 15 and dPitch < 20 then
                      if _G.LexusConfig.EspAimWarningVisCheck then
                        if slua.isValid(pc) and type(pc.LineOfSightTo) == "function" and pc:LineOfSightTo(tPawn) then
                          isBeingTargeted = true
                        end
                      else
                        isBeingTargeted = true
                      end
                    end
                  end
                end
              end
            end
          end
        end
      end
      if widgetCounter and widgetCounter.RichText_Content then
        widgetCounter.RichText_Content:SetText(string.format("Enemies: %d  |  Nearest: %dm", count, 0 < count and nearest or 0))
      end
      if widgetWarning and slua.isValid(widgetWarning) then
        if _G.LexusConfig.EspAimWarning and isBeingTargeted then
          widgetWarning:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
        else
          widgetWarning:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
        end
      end
    end
  end)
end

local PlayerMapMarker = {}
local RedBoxOverlay = {
  bActive = false,
  MainContainer = nil,
  WidgetSlot = nil,
  TextBlockPlayer = nil,
  TextBlockBot = nil,
  Width = 260,
  Height = 25,
  OffsetY = 10,
  PlayerCount = 0,
  BotCount = 0,
  FontSize = 14,
  TextScaleValue = 1.0,
  NumLayers = 50,
  Red = 0.7,
  Green = 0.3,
  Blue = 1.0,
  LayerAlpha = 0.06,
  _CachedTextPlayer = "",
  _CachedTextBot = "",
  _CachedPosVec = nil
}

function RedBoxOverlay.Create()
  if RedBoxOverlay.MainContainer and slua.isValid(RedBoxOverlay.MainContainer) then
    return true
  end
  local ParentCanvas = PlayerMapMarker.ESPCanvas
  if not ParentCanvas or not slua.isValid(ParentCanvas) then
    if not PlayerMapMarker.InitESPCanvas() then
      return false
    end
    ParentCanvas = PlayerMapMarker.ESPCanvas
  end
  if not ParentCanvas or not slua.isValid(ParentCanvas) then
    return false
  end
  local Container
  pcall(function()
    Container = CGame:NewObjectFromPath("/Script/UMG.CanvasPanel", ParentCanvas)
  end)
  if not Container or not slua.isValid(Container) then
    return false
  end
  local FLinearColor = import("LinearColor") or _ENV.FLinearColor
  local FVector2D = import("Vector2D") or _ENV.FVector2D
  local color = FLinearColor(RedBoxOverlay.Red, RedBoxOverlay.Green, RedBoxOverlay.Blue, RedBoxOverlay.LayerAlpha)
  local numLayers = RedBoxOverlay.NumLayers
  local totalWidth = RedBoxOverlay.Width
  for i = 1, numLayers do
    local progress = (i / numLayers) ^ 1.15
    local layerWidth = progress * totalWidth
    local layerX = (totalWidth - layerWidth) / 2.0
    local border
    pcall(function()
      border = CGame:NewObjectFromPath("/Script/UMG.Border", Container)
    end)
    if border and slua.isValid(border) then
      pcall(function()
        border:SetBrushColor(color)
        border:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
      end)
      do
        local slot = Container:AddChildToCanvas(border)
        if slot then
          slot:SetPosition(FVector2D(layerX, 0))
          slot:SetSize(FVector2D(layerWidth, RedBoxOverlay.Height))
        end
      end
    end
  end
  local FSlateColor = import("SlateColor") or import("/Script/SlateCore.SlateColor")
  local txtPlayer
  pcall(function()
    txtPlayer = CGame:NewObjectFromPath("/Script/UMG.TextBlock", Container)
  end)
  if txtPlayer and slua.isValid(txtPlayer) then
    pcall(function()
      local strText = string.format("Player: %d", RedBoxOverlay.PlayerCount)
      txtPlayer:SetText(strText)
      RedBoxOverlay._CachedTextPlayer = strText
      local redLinear = FLinearColor(1.0, 0.0, 0.0, 1.0)
      if FSlateColor then
        txtPlayer:SetColorAndOpacity(FSlateColor(redLinear))
      else
        txtPlayer:SetColorAndOpacity(redLinear)
      end
      if txtPlayer.Font then
        local font = txtPlayer.Font
        font.Size = RedBoxOverlay.FontSize
        txtPlayer.Font = font
      end
      txtPlayer:SetRenderScale(FVector2D(RedBoxOverlay.TextScaleValue, RedBoxOverlay.TextScaleValue))
      txtPlayer:SetRenderTransformPivot(FVector2D(0.5, 0.5))
      txtPlayer:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
    end)
    local txtSlot1 = Container:AddChildToCanvas(txtPlayer)
    if txtSlot1 then
      pcall(function()
        txtSlot1:SetAutoSize(true)
        txtSlot1:SetAlignment(FVector2D(0.5, 0.5))
        txtSlot1:SetPosition(FVector2D(totalWidth * 0.35, RedBoxOverlay.Height * 0.5))
        txtSlot1:SetZOrder(1000)
      end)
    end
    RedBoxOverlay.TextBlockPlayer = txtPlayer
  end
  local txtBot
  pcall(function()
    txtBot = CGame:NewObjectFromPath("/Script/UMG.TextBlock", Container)
  end)
  if txtBot and slua.isValid(txtBot) then
    pcall(function()
      local strText = string.format("Bot: %d", RedBoxOverlay.BotCount)
      txtBot:SetText(strText)
      RedBoxOverlay._CachedTextBot = strText
      local greenLinear = FLinearColor(0.0, 1.0, 0.0, 1.0)
      if FSlateColor then
        txtBot:SetColorAndOpacity(FSlateColor(greenLinear))
      else
        txtBot:SetColorAndOpacity(greenLinear)
      end
      if txtBot.Font then
        local font = txtBot.Font
        font.Size = RedBoxOverlay.FontSize
        txtBot.Font = font
      end
      txtBot:SetRenderScale(FVector2D(RedBoxOverlay.TextScaleValue, RedBoxOverlay.TextScaleValue))
      txtBot:SetRenderTransformPivot(FVector2D(0.5, 0.5))
      txtBot:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
    end)
    local txtSlot2 = Container:AddChildToCanvas(txtBot)
    if txtSlot2 then
      pcall(function()
        txtSlot2:SetAutoSize(true)
        txtSlot2:SetAlignment(FVector2D(0.5, 0.5))
        txtSlot2:SetPosition(FVector2D(totalWidth * 0.65, RedBoxOverlay.Height * 0.5))
        txtSlot2:SetZOrder(1000)
      end)
    end
    RedBoxOverlay.TextBlockBot = txtBot
  end
  local MainSlot
  pcall(function()
    MainSlot = ParentCanvas:AddChildToCanvas(Container)
  end)
  if not MainSlot then
    return false
  end
  RedBoxOverlay.MainContainer = Container
  RedBoxOverlay.WidgetSlot = MainSlot
  pcall(function()
    MainSlot:SetAutoSize(false)
    MainSlot:SetZOrder(999)
    MainSlot:SetAlignment(FVector2D(0.5, 0.0))
    MainSlot:SetSize(FVector2D(RedBoxOverlay.Width, RedBoxOverlay.Height))
  end)
  RedBoxOverlay.UpdatePosition()
  return true
end

function RedBoxOverlay.SetCounts(players, bots)
  if RedBoxOverlay.PlayerCount == players and RedBoxOverlay.BotCount == bots then
    return
  end
  RedBoxOverlay.PlayerCount = players or 0
  RedBoxOverlay.BotCount = bots or 0
  if RedBoxOverlay.TextBlockPlayer and slua.isValid(RedBoxOverlay.TextBlockPlayer) then
    pcall(function()
      local strP = string.format("Player: %d", RedBoxOverlay.PlayerCount)
      if RedBoxOverlay._CachedTextPlayer ~= strP then
        RedBoxOverlay.TextBlockPlayer:SetText(strP)
        RedBoxOverlay._CachedTextPlayer = strP
      end
    end)
  end
  if RedBoxOverlay.TextBlockBot and slua.isValid(RedBoxOverlay.TextBlockBot) then
    pcall(function()
      local strB = string.format("Bot: %d", RedBoxOverlay.BotCount)
      if RedBoxOverlay._CachedTextBot ~= strB then
        RedBoxOverlay.TextBlockBot:SetText(strB)
        RedBoxOverlay._CachedTextBot = strB
      end
    end)
  end
end

function RedBoxOverlay.UpdatePosition()
  local Slot = RedBoxOverlay.WidgetSlot
  if not Slot or not slua.isValid(Slot) then
    return
  end
  local PC = PlayerMapMarker.GetMyPlayerController()
  if not slua.isValid(PC) then
    return
  end
  local fromX, fromY = PlayerMapMarker.GetSnapLineStartPos(PC)
  local FVector2D = import("Vector2D") or _ENV.FVector2D
  pcall(function()
    if not RedBoxOverlay._CachedPosVec then
      RedBoxOverlay._CachedPosVec = FVector2D(fromX, fromY)
    else
      RedBoxOverlay._CachedPosVec.X = fromX
      RedBoxOverlay._CachedPosVec.Y = fromY
    end
    Slot:SetPosition(RedBoxOverlay._CachedPosVec)
  end)
end

function RedBoxOverlay.Start()
  if RedBoxOverlay.bActive and RedBoxOverlay.MainContainer and slua.isValid(RedBoxOverlay.MainContainer) then
    return
  end
  if RedBoxOverlay.Create() then
    RedBoxOverlay.bActive = true
    pcall(function()
      RedBoxOverlay.MainContainer:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
    end)
  end
end

function RedBoxOverlay.Stop()
  RedBoxOverlay.bActive = false
  if RedBoxOverlay.MainContainer and slua.isValid(RedBoxOverlay.MainContainer) then
    pcall(function()
      RedBoxOverlay.MainContainer:RemoveFromParent()
      RedBoxOverlay.MainContainer:ConditionalBeginDestroy()
    end)
  end
  RedBoxOverlay.MainContainer = nil
  RedBoxOverlay.WidgetSlot = nil
  RedBoxOverlay.TextBlockPlayer = nil
  RedBoxOverlay.TextBlockBot = nil
  RedBoxOverlay._CachedPosVec = nil
end

function RedBoxOverlay.UpdatePosition()
  local Slot = RedBoxOverlay.WidgetSlot
  if not Slot or not slua.isValid(Slot) then
    return
  end
  local PC = PlayerMapMarker.GetMyPlayerController()
  if not slua.isValid(PC) then
    return
  end
  local fromX, fromY = PlayerMapMarker.GetSnapLineStartPos(PC)
  local FVector2D = import("Vector2D") or _ENV.FVector2D
  pcall(function()
    if not RedBoxOverlay._CachedPosVec then
      RedBoxOverlay._CachedPosVec = FVector2D(fromX, fromY)
    else
      RedBoxOverlay._CachedPosVec.X = fromX
      RedBoxOverlay._CachedPosVec.Y = fromY
    end
    Slot:SetPosition(RedBoxOverlay._CachedPosVec)
  end)
end

function RedBoxOverlay.Start()
  if RedBoxOverlay.bActive and RedBoxOverlay.MainContainer and slua.isValid(RedBoxOverlay.MainContainer) then
    return
  end
  if RedBoxOverlay.Create() then
    RedBoxOverlay.bActive = true
    pcall(function()
      RedBoxOverlay.MainContainer:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
    end)
  end
end

function RedBoxOverlay.Stop()
  RedBoxOverlay.bActive = false
  if RedBoxOverlay.MainContainer and slua.isValid(RedBoxOverlay.MainContainer) then
    pcall(function()
      RedBoxOverlay.MainContainer:RemoveFromParent()
      RedBoxOverlay.MainContainer:ConditionalBeginDestroy()
    end)
  end
  RedBoxOverlay.MainContainer = nil
  RedBoxOverlay.WidgetSlot = nil
  RedBoxOverlay.TextBlock = nil
  RedBoxOverlay._CachedPosVec = nil
end

_G.RedBoxOverlay = RedBoxOverlay
local InGameMarkTools
pcall(function()
  InGameMarkTools = require("GameLua.Mod.BaseMod.Common.InGameMarkTools")
end)
local SlateBlueprintLibrary, WidgetLayoutLibrary, KismetMathLibrary, KismetSystemLibrary
pcall(function()
  SlateBlueprintLibrary = import("SlateBlueprintLibrary") or import("/Script/UMG.SlateBlueprintLibrary")
end)
pcall(function()
  WidgetLayoutLibrary = import("WidgetLayoutLibrary") or import("/Script/UMG.WidgetLayoutLibrary")
end)
pcall(function()
  KismetMathLibrary = import("KismetMathLibrary")
end)
pcall(function()
  KismetSystemLibrary = import("KismetSystemLibrary")
end)
local FVector2D = _G.FVector2D or import("Vector2D")
local FLinearColor = _G.FLinearColor or import("LinearColor")
local FVector = _G.FVector or import("Vector")
PlayerMapMarker.MarkTypeID = 1007
PlayerMapMarker.bUseScreenESP = true
PlayerMapMarker.bUseScreenMark = false
PlayerMapMarker.bUseQuickSign = false
PlayerMapMarker.bUseNavigator = false
PlayerMapMarker.bUseWidgetComponent = false
PlayerMapMarker.QuickSignConfigKey = "C_MarkPos"
PlayerMapMarker.WidgetCompUIPath = "/Game/BluePrints/ControlInput/NewbieItem/NewbieTips_ConsumeTips.NewbieTips_ConsumeTips"
PlayerMapMarker.WidgetCompBoneName = "head"
PlayerMapMarker.WidgetCompOffset = FVector and FVector(0, 0, 80) or {
  X = 0,
  Y = 0,
  Z = 80
}
PlayerMapMarker.WidgetCompDrawSize = FVector2D and FVector2D(210, 35) or {X = 210, Y = 35}
PlayerMapMarker.ESPBoneName = "head"
PlayerMapMarker.ESPWorldOffsetZ = 0
PlayerMapMarker.ESPScreenOffsetY = 0
PlayerMapMarker.ESPAnchorOffsetX = 35
PlayerMapMarker.ESPAnchorOffsetY = 0
PlayerMapMarker.ESPTextOffsetX = 0
PlayerMapMarker.ESPTextOffsetY = 0
PlayerMapMarker.ESPWidgetAlignment = FVector2D and FVector2D(0.5, 1.0) or {X = 0.5, Y = 1.0}
PlayerMapMarker.ESPWidgetSize = FVector2D and FVector2D(70, 21) or {X = 70, Y = 21}
PlayerMapMarker.ESPWidgetAutoSize = true
PlayerMapMarker.ESPWidgetZOrder = 2
PlayerMapMarker.bShowDistance = true
PlayerMapMarker.DistanceUnit = "m"
PlayerMapMarker.WeaponIconBrushW = 96
PlayerMapMarker.WeaponIconBrushH = 48
PlayerMapMarker.HPWidgetSwitcherTypeIndex = 0
PlayerMapMarker.HPWidgetSwitcherType2Index = 0
PlayerMapMarker.bForceSwitcherIndexEveryUpdate = true
PlayerMapMarker.bUseSnapLines = true
PlayerMapMarker.SnapLineThickness = 1.0
PlayerMapMarker.SnapLineOriginY = 50
PlayerMapMarker.SnapLineOriginOffsetX = 0
PlayerMapMarker.SnapLineHeadOffsetX = 0
PlayerMapMarker.SnapLineHeadOffsetY = -14
PlayerMapMarker.SnapLineColor = FLinearColor and FLinearColor(0.6, 0.0, 0.0, 1.0) or {
  R = 150,
  G = 0,
  B = 0,
  A = 255
}
PlayerMapMarker.SnapLineOpacity = 0.7
PlayerMapMarker.bUseSkeleton = true
PlayerMapMarker.SkeletonThickness = 0.8
PlayerMapMarker.SkeletonColor = nil
PlayerMapMarker.SkeletonOpacity = 0.8
PlayerMapMarker.SkeletonMaxDistance = 30000
PlayerMapMarker.bUseVisibilityColor = true
PlayerMapMarker.SkeletonVisibleColor = FLinearColor and FLinearColor(0.0, 1.0, 0.0, 0.8) or {
  R = 0,
  G = 255,
  B = 0,
  A = 200
}
PlayerMapMarker.SkeletonCoverColor = FLinearColor and FLinearColor(0.9, 0.0, 0.0, 0.6) or {
  R = 230,
  G = 0,
  B = 0,
  A = 150
}
PlayerMapMarker.SkeletonWidgets = {}
PlayerMapMarker._StaticBoneLocCache = {}
PlayerMapMarker.SkeletonChains = {
  {
    "neck_01",
    "lowerarm_r",
    "hand_r"
  },
  {
    "neck_01",
    "lowerarm_l",
    "hand_l"
  },
  {
    "head",
    "neck_01",
    "pelvis"
  },
  {
    "pelvis",
    "calf_r",
    "foot_r"
  },
  {
    "pelvis",
    "calf_l",
    "foot_l"
  }
}
PlayerMapMarker.BoneNameFallbacks = {
  head = {
    "head",
    "Head",
    "head_socket"
  },
  neck_01 = {
    "neck_01",
    "Neck_01",
    "neck",
    "Neck"
  },
  clavicle_r = {
    "clavicle_r",
    "Clavicle_R",
    "clavicle_R"
  },
  upperarm_r = {
    "upperarm_r",
    "UpperArm_R",
    "arm_r",
    "arm_r_01"
  },
  lowerarm_r = {
    "lowerarm_r",
    "LowerArm_R",
    "forearm_r"
  },
  hand_r = {
    "hand_r",
    "Hand_R",
    "hand_r_socket"
  },
  clavicle_l = {
    "clavicle_l",
    "Clavicle_L",
    "clavicle_L"
  },
  upperarm_l = {
    "upperarm_l",
    "UpperArm_L",
    "arm_l",
    "arm_l_01"
  },
  lowerarm_l = {
    "lowerarm_l",
    "LowerArm_L",
    "forearm_l"
  },
  hand_l = {
    "hand_l",
    "Hand_L",
    "hand_l_socket"
  },
  spine_03 = {
    "spine_03",
    "Spine_03",
    "spine_02",
    "spine"
  },
  spine_02 = {
    "spine_02",
    "Spine_02",
    "spine_01"
  },
  pelvis = {
    "pelvis",
    "Pelvis",
    "hip"
  },
  thigh_r = {
    "thigh_r",
    "Thigh_R",
    "leg_r"
  },
  calf_r = {
    "calf_r",
    "Calf_R",
    "shin_r"
  },
  foot_r = {
    "foot_r",
    "Foot_R",
    "foot_r_socket"
  },
  thigh_l = {
    "thigh_l",
    "Thigh_L",
    "leg_l"
  },
  calf_l = {
    "calf_l",
    "Calf_L",
    "shin_l"
  },
  foot_l = {
    "foot_l",
    "Foot_L",
    "foot_l_socket"
  }
}
PlayerMapMarker.MapAddedFlag = 4
PlayerMapMarker.nUpdateInterval = 0.5
PlayerMapMarker.bUseFrameTick = false
PlayerMapMarker.nHeavyScanFrameInterval = 15
PlayerMapMarker.nDistanceUpdateFrameInterval = 5
PlayerMapMarker.bIncludeMe = false
PlayerMapMarker.bIncludeAI = true
PlayerMapMarker.bUseServerMarks = false
PlayerMapMarker.bActive = false
PlayerMapMarker.MarkMap = {}
PlayerMapMarker.PlayerInfo = {}
PlayerMapMarker.ESPCanvas = nil
PlayerMapMarker.ESPWidgets = {}
PlayerMapMarker.ESPWidgetPtrs = {}
PlayerMapMarker.SnapLineWidgets = {}
PlayerMapMarker._cachedViewportW = 1920
PlayerMapMarker._cachedViewportH = 1080
PlayerMapMarker._FrameCount = 0
PlayerMapMarker._bTickRegistered = false
PlayerMapMarker._CachedAllChars = nil
PlayerMapMarker._CachedMyLoc = nil
PlayerMapMarker._CachedMyKey = nil
PlayerMapMarker.WidgetComps = {}
PlayerMapMarker._bAllPathsFailed = false
PlayerMapMarker._bLightUpdateScheduled = false
PlayerMapMarker._LightUpdateInterval = 0.02
PlayerMapMarker._bDistanceUpdateScheduled = false
PlayerMapMarker._DistanceUpdateInterval = 0.1
PlayerMapMarker._bScreenMarkConfigSetup = false

local function IsValid(obj)
  if obj == nil then
    return false
  end
  if slua and slua.isValid then
    return slua.isValid(obj)
  end
  return obj ~= nil
end

function PlayerMapMarker.SetupScreenMarkConfig()
  if PlayerMapMarker._bScreenMarkConfigSetup then
    return true
  end
  local bOK = false
  pcall(function()
    local GamePlayTools = require("GameLua.Mod.BaseMod.Common.GamePlayTools")
    local ScreenMarkConfig = GamePlayTools.GetCurrentConfig("ScreenMarkConfig")
    if ScreenMarkConfig then
      ScreenMarkConfig[1007] = {
        UIPathName = "/Game/BluePrints/UI/OBUI/Item/OB_PlayerHeadHPItem_UIBP.OB_PlayerHeadHPItem_UIBP_C",
        MaxWidgetNum = 100,
        MaxShowDistance = 40000,
        bBindOutScreen = false,
        bBindBlocked = true,
        bNeedPreLoad = true,
        bIsBindingActor = true,
        BindSocketName = "HelmetSocket",
        WorldPositionOffset = FVector and FVector(0, 0, 80) or {
          X = 0,
          Y = 0,
          Z = 80
        }
      }
      PlayerMapMarker._bScreenMarkConfigSetup = true
      bOK = true
    end
  end)
  return bOK
end

function PlayerMapMarker.GetGameplayData()
  if PlayerMapMarker._CachedGameplayData then
    return PlayerMapMarker._CachedGameplayData
  end
  local ok, GDP = pcall(function()
    return require("GameLua.GameCore.Data.GameplayData")
  end)
  if ok and GDP then
    PlayerMapMarker._CachedGameplayData = GDP
    return GDP
  end
  return nil
end

function PlayerMapMarker.GetMyPlayerController()
  local PC = PlayerMapMarker._CachedPC
  if PC and IsValid(PC) then
    return PC
  end
  local GDP = PlayerMapMarker.GetGameplayData()
  if not GDP then
    return nil
  end
  pcall(function()
    PC = GDP.GetPlayerController and GDP.GetPlayerController()
  end)
  if PC and IsValid(PC) then
    PlayerMapMarker._CachedPC = PC
    return PC
  end
  return nil
end

function PlayerMapMarker.GetCGameState()
  if CGameState and IsValid(CGameState) then
    return CGameState
  end
  if PlayerMapMarker._CachedCGameState and IsValid(PlayerMapMarker._CachedCGameState) then
    return PlayerMapMarker._CachedCGameState
  end
  local ok, GS = pcall(function()
    return require("GameLua.GameCore.Data.CGameState")
  end)
  if ok and GS then
    PlayerMapMarker._CachedCGameState = GS
    return GS
  end
  return nil
end

function PlayerMapMarker.GetAllCharacters()
  local AllChars = {}
  pcall(function()
    local Pawns = Game:GetAllPlayerPawns()
    if Pawns then
      for _, Pawn in pairs(Pawns) do
        if Pawn and slua.isValid(Pawn) then
          local pKey
          if Pawn.GetPlayerKey then
            pKey = Pawn:GetPlayerKey()
          end
          if not pKey and Pawn.PlayerKey then
            pKey = Pawn.PlayerKey
          end
          if not pKey and Pawn.PlayerState and Pawn.PlayerState.PlayerKey then
            pKey = Pawn.PlayerState.PlayerKey
          end
          if pKey then
            AllChars[pKey] = Pawn
          end
        end
      end
    end
  end)
  if not next(AllChars) then
    local GS = PlayerMapMarker.GetCGameState()
    if GS and GS.GetAllCharacters then
      pcall(function()
        AllChars = GS:GetAllCharacters()
      end)
    end
  end
  return AllChars
end

function PlayerMapMarker.GetMyPlayerKey()
  local PC = PlayerMapMarker.GetMyPlayerController()
  if not IsValid(PC) then
    return nil
  end
  local MyKey
  pcall(function()
    if PC.GetPlayerKey then
      MyKey = PC:GetPlayerKey()
    elseif PC.PlayerState and PC.PlayerState.PlayerKey then
      MyKey = PC.PlayerState.PlayerKey
    end
  end)
  return MyKey
end

function PlayerMapMarker.IsMe(Character, PlayerKey, MyKey)
  local bIsMe = false
  pcall(function()
    local GDP = PlayerMapMarker.GetGameplayData()
    if GDP and GDP.GetLocalCharacter then
      local MyChar = GDP.GetLocalCharacter()
      if MyChar and Character == MyChar then
        bIsMe = true
        return
      end
    end
    local PC = PlayerMapMarker.GetMyPlayerController()
    if PC and PC.GetPawn then
      local Pawn = PC:GetPawn()
      if Pawn and Character == Pawn then
        bIsMe = true
        return
      end
    end
  end)
  if MyKey ~= nil and PlayerKey ~= nil then
    bIsMe = bIsMe or false
  end
  return bIsMe
end

function PlayerMapMarker.GetCharacterLocation(Character)
  if not IsValid(Character) then
    return nil
  end
  local Loc
  pcall(function()
    if Character.K2_GetActorLocation then
      Loc = Character:K2_GetActorLocation()
    end
  end)
  if not Loc then
    pcall(function()
      if Game and Game.GetActorLocation then
        Loc = Game:GetActorLocation(Character)
      end
    end)
  end
  return Loc
end

function PlayerMapMarker.CalcDistance(Loc1, Loc2)
  if not Loc1 or not Loc2 then
    return nil
  end
  local Dist
  pcall(function()
    if FVector and FVector.Dist2D then
      Dist = FVector.Dist2D(Loc1, Loc2)
    end
  end)
  if not Dist then
    pcall(function()
      local DX = (Loc1.X or 0) - (Loc2.X or 0)
      local DY = (Loc1.Y or 0) - (Loc2.Y or 0)
      Dist = math.sqrt(DX * DX + DY * DY)
    end)
  end
  return Dist
end

function PlayerMapMarker.GetDistanceString(MyLoc, TargetLoc)
  if not PlayerMapMarker.bShowDistance then
    return ""
  end
  if not MyLoc or not TargetLoc then
    return ""
  end
  local Dist = PlayerMapMarker.CalcDistance(MyLoc, TargetLoc)
  if not Dist then
    return ""
  end
  local Meters = Dist / 100
  if Meters < 1000 then
    return string.format("%dm", math.floor(Meters))
  else
    return string.format("%.1fkm", Meters / 1000)
  end
end

function PlayerMapMarker.GetMyLocation()
  local GDP = PlayerMapMarker.GetGameplayData()
  if not GDP then
    return nil
  end
  local MyChar
  pcall(function()
    MyChar = GDP.GetLocalCharacter and GDP.GetLocalCharacter()
  end)
  if not IsValid(MyChar) then
    local PC = PlayerMapMarker.GetMyPlayerController()
    if IsValid(PC) then
      pcall(function()
        if PC.GetPawn then
          local Pawn = PC:GetPawn()
          if IsValid(Pawn) and Pawn.K2_GetActorLocation then
            return Pawn:K2_GetActorLocation()
          end
        end
      end)
    end
    return nil
  end
  return PlayerMapMarker.GetCharacterLocation(MyChar)
end

function PlayerMapMarker.GetPlayerName(Character)
  if not IsValid(Character) then
    return "Unknown"
  end
  local Name
  pcall(function()
    if Character.GetPlayerNameSafety then
      Name = Character:GetPlayerNameSafety()
    end
  end)
  if not Name then
    pcall(function()
      local PS
      if Character.GetPlayerStateSafety then
        PS = Character:GetPlayerStateSafety()
      elseif Character.GetPlayerState then
        PS = Character:GetPlayerState()
      end
      if IsValid(PS) and PS.GetPlayerName then
        Name = PS:GetPlayerName()
      end
    end)
  end
  return Name or "Unknown"
end

function PlayerMapMarker.IsAI(Character)
  local bAI = false
  pcall(function()
    if Game and Game.IsAI then
      bAI = Game:IsAI(Character)
    end
  end)
  return bAI
end

function PlayerMapMarker.IsAlive(Character)
  local bAlive = true
  pcall(function()
    if Character.IsAlive then
      bAlive = Character:IsAlive()
    end
  end)
  return bAlive
end

function PlayerMapMarker.IsOurESPWidget(w)
  if not w or not slua.isValid(w) then
    return false
  end
  local bIsOurs = false
  pcall(function()
    local wstr = tostring(w)
    for KeyStr, ESPData in pairs(PlayerMapMarker.ESPWidgets) do
      if ESPData and ESPData.Widget and ESPData.Widget.Container then
        local cstr = tostring(ESPData.Widget.Container)
        if cstr == wstr then
          bIsOurs = true
          return
        end
      end
    end
  end)
  if bIsOurs then
    return true
  end
  pcall(function()
    if w.GetChildrenCount then
      local n = w:GetChildrenCount()
      for i = 0, n - 1 do
        local child = w:GetChildAt(i)
        if child and slua.isValid(child) then
          local cstr = tostring(child)
          if string.find(cstr, "Border") then
            bIsOurs = true
            break
          end
        end
      end
    end
  end)
  if not bIsOurs then
    pcall(function()
      local slot = w.Slot
      if slot and slot.GetPosition then
        local pos = slot:GetPosition()
        if pos and (math.abs(pos.X or 0) > 1 or 1 < math.abs(pos.Y or 0)) then
          bIsOurs = true
        end
      end
    end)
  end
  return bIsOurs
end

function PlayerMapMarker.ApplyAnchorBasedPosition(Slot, ScreenPos, Canvas)
  if not Slot or not ScreenPos then
    return false
  end
  local sx = ScreenPos.X or 0
  local sy = ScreenPos.Y or 0
  local sz = PlayerMapMarker.ESPWidgetSize or FVector2D and FVector2D(100, 30) or {X = 100, Y = 30}
  local align = PlayerMapMarker.ESPWidgetAlignment or FVector2D and FVector2D(0.5, 1.0) or {X = 0.5, Y = 1.0}
  local canvasW, canvasH = 0, 0
  if PlayerMapMarker._cachedViewportW and PlayerMapMarker._cachedViewportW > 200 then
    canvasW = PlayerMapMarker._cachedViewportW
    canvasH = PlayerMapMarker._cachedViewportH
  end
  if canvasW < 200 then
    pcall(function()
      local PC = PlayerMapMarker.GetMyPlayerController()
      if IsValid(PC) and PC.GetViewportSize then
        local VS = FVector2D and FVector2D(0, 0) or {X = 0, Y = 0}
        PC:GetViewportSize(VS)
        if VS and VS.X and VS.X > 200 then
          canvasW = VS.X
          canvasH = VS.Y
          PlayerMapMarker._cachedViewportW = canvasW
          PlayerMapMarker._cachedViewportH = canvasH
        end
      end
    end)
  end
  if 200 < canvasW and 200 < canvasH then
    local anchorX = (sx + (PlayerMapMarker.ESPAnchorOffsetX or 0)) / canvasW
    local anchorY = (sy + (PlayerMapMarker.ESPAnchorOffsetY or 0)) / canvasH
    anchorX = math.max(0, math.min(1, anchorX))
    anchorY = math.max(0, math.min(1, anchorY))
    local bSuccess = false
    pcall(function()
      local FAnchors = import("Anchors") or import("/Script/SlateCore.Anchors")
      if Slot.SetAnchors and FAnchors then
        local anchors = FAnchors(anchorX, anchorY, anchorX, anchorY)
        if anchors then
          Slot:SetAnchors(anchors)
          Slot:SetPosition(FVector2D and FVector2D(0, 0) or {X = 0, Y = 0})
          bSuccess = true
        end
      end
    end)
    if not bSuccess then
      pcall(function()
        if Slot.SetAnchors then
          Slot:SetAnchors(anchorX, anchorY, anchorX, anchorY)
          Slot:SetPosition(FVector2D and FVector2D(0, 0) or {X = 0, Y = 0})
          bSuccess = true
        end
      end)
    end
    if bSuccess then
      pcall(function()
        if Slot.SetOffsets and import("Margin") then
          Slot:SetOffsets(import("Margin")(0, 0, sz.X, sz.Y))
        end
      end)
      pcall(function()
        Slot:SetSize(sz)
      end)
      pcall(function()
        Slot:SetAlignment(align)
      end)
      pcall(function()
        if Slot.SetAutoSize then
          Slot:SetAutoSize(PlayerMapMarker.ESPWidgetAutoSize or true)
        end
      end)
      pcall(function()
        if Slot.SetZOrder then
          Slot:SetZOrder(PlayerMapMarker.ESPWidgetZOrder or 2)
        end
      end)
      return true
    end
  end
  pcall(function()
    Slot:SetPosition(FVector2D and FVector2D(sx, sy) or {X = sx, Y = sy})
    pcall(function()
      Slot:SetSize(sz)
    end)
    pcall(function()
      Slot:SetAlignment(align)
    end)
    pcall(function()
      if Slot.SetAutoSize then
        Slot:SetAutoSize(PlayerMapMarker.ESPWidgetAutoSize or true)
      end
    end)
    pcall(function()
      if Slot.SetZOrder then
        Slot:SetZOrder(PlayerMapMarker.ESPWidgetZOrder or 2)
      end
    end)
  end)
  return false
end

function PlayerMapMarker.InitESPCanvas()
  if PlayerMapMarker.ESPCanvas and Game:IsValid(PlayerMapMarker.ESPCanvas) then
    return true
  end
  local InGameUITools
  pcall(function()
    InGameUITools = require("GameLua.Mod.BaseMod.Common.UI.InGameUITools")
  end)
  if not InGameUITools then
    return false
  end
  local MainControlBaseUI
  pcall(function()
    MainControlBaseUI = InGameUITools.GetMainControlBaseUI()
  end)
  if not MainControlBaseUI or not Game:IsValid(MainControlBaseUI) then
    return false
  end
  local ParentCanvas
  pcall(function()
    if MainControlBaseUI.CanvasPanel_0 and Game:IsValid(MainControlBaseUI.CanvasPanel_0) then
      ParentCanvas = MainControlBaseUI.CanvasPanel_0
    elseif MainControlBaseUI.CanvasPanel_42 and Game:IsValid(MainControlBaseUI.CanvasPanel_42) then
      ParentCanvas = MainControlBaseUI.CanvasPanel_42
    end
  end)
  if not ParentCanvas then
    return false
  end
  PlayerMapMarker.ESPCanvas = ParentCanvas
  pcall(function()
    local nChildren = ParentCanvas:GetChildrenCount()
    for i = nChildren - 1, 0, -1 do
      local child = ParentCanvas:GetChildAt(i)
      if child and slua.isValid(child) and PlayerMapMarker.IsOurESPWidget(child) then
        pcall(function()
          ParentCanvas:RemoveChild(child)
        end)
      end
    end
  end)
  return true
end

function PlayerMapMarker.FindProgressBarInWidget(WidgetObj, Depth, MaxDepth)
  if not WidgetObj or not slua.isValid(WidgetObj) then
    return nil
  end
  Depth = Depth or 0
  MaxDepth = MaxDepth or 5
  if Depth > MaxDepth then
    return nil
  end
  local bIsPB = false
  pcall(function()
    if WidgetObj.SetPercent and WidgetObj.SetFillColorAndOpacity then
      bIsPB = true
    end
  end)
  if bIsPB then
    return WidgetObj
  end
  local nChildren = 0
  pcall(function()
    if WidgetObj.GetChildrenCount then
      nChildren = WidgetObj:GetChildrenCount()
    end
  end)
  for i = 0, math.max(nChildren - 1, 0) do
    local child
    pcall(function()
      child = WidgetObj:GetChildAt(i)
    end)
    if child and slua.isValid(child) then
      do
        local result = PlayerMapMarker.FindProgressBarInWidget(child, Depth + 1, MaxDepth)
        if result then
          return result
        end
      end
    end
  end
  return nil
end

function PlayerMapMarker.GetTeamID(Character)
  if not IsValid(Character) then
    return nil
  end
  local TeamID
  pcall(function()
    if Character.GetTeamID then
      TeamID = Character:GetTeamID()
    end
  end)
  if not TeamID then
    pcall(function()
      local PS
      if Character.GetPlayerStateSafety then
        PS = Character:GetPlayerStateSafety()
      elseif Character.GetPlayerState then
        PS = Character:GetPlayerState()
      end
      if IsValid(PS) and PS.GetTeamID then
        TeamID = PS:GetTeamID()
      elseif IsValid(PS) and PS.TeamID then
        TeamID = PS.TeamID
      end
    end)
  end
  if not TeamID then
    pcall(function()
      if Character.TeamID then
        TeamID = Character.TeamID
      end
    end)
  end
  return TeamID
end

function PlayerMapMarker.GetTeamColor(TeamID)
  if TeamID == nil or TeamID == 0 then
    return FLinearColor and FLinearColor(0.2, 0.4, 1.0, 1.0) or {
      R = 50,
      G = 100,
      B = 255,
      A = 255
    }
  end
  local TeamColors = {
    [1] = {
      R = 255,
      G = 50,
      B = 50,
      A = 255,
      fR = 1.0,
      fG = 0.2,
      fB = 0.2
    },
    [2] = {
      R = 50,
      G = 255,
      B = 50,
      A = 255,
      fR = 0.2,
      fG = 1.0,
      fB = 0.2
    },
    [3] = {
      R = 50,
      G = 100,
      B = 255,
      A = 255,
      fR = 0.2,
      fG = 0.4,
      fB = 1.0
    },
    [4] = {
      R = 255,
      G = 255,
      B = 50,
      A = 255,
      fR = 1.0,
      fG = 1.0,
      fB = 0.2
    },
    [5] = {
      R = 255,
      G = 50,
      B = 255,
      A = 255,
      fR = 1.0,
      fG = 0.2,
      fB = 1.0
    },
    [6] = {
      R = 50,
      G = 255,
      B = 255,
      A = 255,
      fR = 0.2,
      fG = 1.0,
      fB = 1.0
    },
    [7] = {
      R = 255,
      G = 150,
      B = 50,
      A = 255,
      fR = 1.0,
      fG = 0.6,
      fB = 0.2
    },
    [8] = {
      R = 150,
      G = 50,
      B = 255,
      A = 255,
      fR = 0.6,
      fG = 0.2,
      fB = 1.0
    },
    [9] = {
      R = 200,
      G = 255,
      B = 50,
      A = 255,
      fR = 0.8,
      fG = 1.0,
      fB = 0.2
    },
    [10] = {
      R = 50,
      G = 150,
      B = 255,
      A = 255,
      fR = 0.2,
      fG = 0.6,
      fB = 1.0
    },
    [11] = {
      R = 255,
      G = 100,
      B = 150,
      A = 255,
      fR = 1.0,
      fG = 0.4,
      fB = 0.6
    },
    [12] = {
      R = 100,
      G = 255,
      B = 150,
      A = 255,
      fR = 0.4,
      fG = 1.0,
      fB = 0.6
    },
    [13] = {
      R = 150,
      G = 150,
      B = 50,
      A = 255,
      fR = 0.6,
      fG = 0.6,
      fB = 0.2
    },
    [14] = {
      R = 50,
      G = 200,
      B = 150,
      A = 255,
      fR = 0.2,
      fG = 0.8,
      fB = 0.6
    },
    [15] = {
      R = 255,
      G = 200,
      B = 50,
      A = 255,
      fR = 1.0,
      fG = 0.8,
      fB = 0.2
    }
  }
  local colorIndex = TeamID % 15
  if colorIndex == 0 then
    colorIndex = 15
  end
  local c = TeamColors[colorIndex]
  return FLinearColor and FLinearColor(c.fR, c.fG, c.fB, 1.0) or {
    R = c.R,
    G = c.G,
    B = c.B,
    A = c.A
  }
end

local _WhiteTexture
local _bWhiteTextureFailed = false

local function GetWhiteTexture()
  if _WhiteTexture then
    return _WhiteTexture
  end
  if _bWhiteTextureFailed then
    return nil
  end
  pcall(function()
    local paths = {
      "/Game/BluePrints/UI/Textures/White.White",
      "/Game/BluePrints/UI/Textures/Common/White.White",
      "/Engine/EngineResources/WhiteSquareTexture.WhiteSquareTexture"
    }
    for _, path in ipairs(paths) do
      pcall(function()
        local tex = import(path)
        if tex and slua.isValid(tex) then
          _WhiteTexture = tex
          return
        end
      end)
      if _WhiteTexture then
        break
      end
    end
  end)
  if not _WhiteTexture then
    _bWhiteTextureFailed = true
  end
  return _WhiteTexture
end

local function SetImageColor(Image, color)
  if not Image or not slua.isValid(Image) then
    return false
  end
  local bOK = false
  pcall(function()
    if Image.SetBrushTintColor then
      Image:SetBrushTintColor(color)
      bOK = true
    end
  end)
  pcall(function()
    if Image.SetColorAndOpacity then
      Image:SetColorAndOpacity(color)
      bOK = true
    end
  end)
  pcall(function()
    if Image.SetBrushFromTexture then
      local whiteTex = GetWhiteTexture()
      if whiteTex then
        Image:SetBrushFromTexture(whiteTex, false)
        if Image.SetColorAndOpacity then
          Image:SetColorAndOpacity(color)
        end
        bOK = true
      end
    end
  end)
  pcall(function()
    Image:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
    Image:SetRenderOpacity(1.0)
  end)
  return bOK
end

function PlayerMapMarker._GetWidgetRoot(WidgetObj)
  if not WidgetObj or not slua.isValid(WidgetObj) then
    return nil
  end
  local Root
  pcall(function()
    if WidgetObj.GetRootWidget then
      Root = WidgetObj:GetRootWidget()
    end
  end)
  if Root and slua.isValid(Root) then
    return Root
  end
  pcall(function()
    if WidgetObj.WidgetTree and WidgetObj.WidgetTree.RootWidget then
      Root = WidgetObj.WidgetTree.RootWidget
    end
  end)
  if Root and slua.isValid(Root) then
    return Root
  end
  pcall(function()
    if WidgetObj.RootWidget and slua.isValid(WidgetObj.RootWidget) then
      Root = WidgetObj.RootWidget
    end
  end)
  return Root
end

function PlayerMapMarker._FindNamedWidgetInTree(WidgetObj, TargetName, MaxDepth)
  if not WidgetObj or not slua.isValid(WidgetObj) then
    return nil
  end
  MaxDepth = MaxDepth or 8
  local wname
  pcall(function()
    if WidgetObj.GetName then
      wname = WidgetObj:GetName()
    end
  end)
  if wname and wname == TargetName then
    return WidgetObj
  end
  local wstr = tostring(WidgetObj)
  if wstr and string.find(wstr, TargetName, 1, true) then
    if wname and wname == TargetName then
      return WidgetObj
    elseif not wname or wname == "" then
      local _, endPos = string.find(wstr, TargetName, 1, true)
      if endPos then
        local nextChar = string.sub(wstr, endPos + 1, endPos + 1)
        if nextChar ~= "_" and nextChar ~= "" then
          return WidgetObj
        end
      end
    end
  end
  local nChildren = 0
  pcall(function()
    if WidgetObj.GetChildrenCount then
      nChildren = WidgetObj:GetChildrenCount()
    end
  end)
  if 0 < nChildren then
    for i = 0, nChildren - 1 do
      local child
      pcall(function()
        child = WidgetObj:GetChildAt(i)
      end)
      if child and slua.isValid(child) then
        do
          local found = PlayerMapMarker._FindNamedWidgetInTree(child, TargetName, MaxDepth - 1)
          if found then
            return found
          end
        end
      end
    end
  else
    local Root = PlayerMapMarker._GetWidgetRoot(WidgetObj)
    if Root and slua.isValid(Root) and Root ~= WidgetObj then
      local found = PlayerMapMarker._FindNamedWidgetInTree(Root, TargetName, MaxDepth - 1)
      if found then
        return found
      end
    end
  end
  return nil
end

function PlayerMapMarker.ApplyTeamColor(Widget, TeamID)
  if not Widget or not Widget.Container then
    return
  end
  if not _G.LexusConfig.Esp9_Team then
    pcall(function()
      local W = Widget.Container
      if W and slua.isValid(W) then
        local img1 = PlayerMapMarker._FindNamedWidgetInTree(W, "Image_TeamBG", 8)
        if img1 and slua.isValid(img1) then
          img1:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
        end
        local img2 = PlayerMapMarker._FindNamedWidgetInTree(W, "Image_TeamLogoBG", 8)
        if img2 and slua.isValid(img2) then
          img2:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
        end
        if Widget.TeamBgBorder and slua.isValid(Widget.TeamBgBorder) then
          Widget.TeamBgBorder:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
        end
      end
    end)
    return
  end
  local color = PlayerMapMarker.GetTeamColor(TeamID)
  if not color then
    return
  end
  pcall(function()
    local W = Widget.Container
    if not W or not slua.isValid(W) then
      return
    end
    local bBG = false
    local Image_TeamBG = PlayerMapMarker._FindNamedWidgetInTree(W, "Image_TeamBG", 8)
    if Image_TeamBG and slua.isValid(Image_TeamBG) then
      bBG = SetImageColor(Image_TeamBG, color)
    end
    local Image_TeamLogoBG = PlayerMapMarker._FindNamedWidgetInTree(W, "Image_TeamLogoBG", 8)
    if Image_TeamLogoBG and slua.isValid(Image_TeamLogoBG) then
      SetImageColor(Image_TeamLogoBG, color)
    end
    if W.SetTeamColor then
      pcall(function()
        W:SetTeamColor(TeamID)
      end)
    end
    if not Widget.TeamBgBorder or not slua.isValid(Widget.TeamBgBorder) then
      pcall(function()
        local Border = CGame:NewObjectFromPath("/Script/UMG.Border", W)
        if Border and slua.isValid(Border) then
          pcall(function()
            Border:SetBrushColor(color)
          end)
          pcall(function()
            Border:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
          end)
          pcall(function()
            Border:SetRenderOpacity(0.7)
          end)
          pcall(function()
            Border:SetDesiredSizeOverride(FVector2D and FVector2D(120, 20) or {X = 120, Y = 20})
          end)
          pcall(function()
            if W.AddChild then
              W:AddChild(Border)
            end
          end)
          pcall(function()
            if Border.SetZOrder then
              Border:SetZOrder(-1)
            end
          end)
          Widget.TeamBgBorder = Border
        end
      end)
    else
      pcall(function()
        Widget.TeamBgBorder:SetBrushColor(color)
        Widget.TeamBgBorder:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
        Widget.TeamBgBorder:SetRenderOpacity(0.7)
      end)
    end
  end)
end

function PlayerMapMarker.GetCharacterMesh(Character)
  if not IsValid(Character) then
    return nil
  end
  local Mesh
  pcall(function()
    if Character.Mesh and Game:IsValid(Character.Mesh) then
      Mesh = Character.Mesh
    end
  end)
  if not Mesh then
    pcall(function()
      local SkeletalMeshCompClass = import("/Script/Engine.SkeletalMeshComponent")
      Mesh = Character:GetComponentByClass(SkeletalMeshCompClass)
    end)
  end
  return Mesh
end

function PlayerMapMarker.GetESPLocation(Character)
  if not IsValid(Character) then
    return nil
  end
  local BoneLoc = PlayerMapMarker.GetCharacterLocation(Character)
  if BoneLoc then
    local heightOffset = 85
    pcall(function()
      if Character.bIsCrouched then
        heightOffset = 60
      end
      if Character.IsProne and Character:IsProne() then
        heightOffset = 30
      end
    end)
    pcall(function()
      BoneLoc.Z = BoneLoc.Z + heightOffset + (PlayerMapMarker.ESPWorldOffsetZ or 0)
    end)
  end
  return BoneLoc
end

function PlayerMapMarker.GetCharacterWeaponInfo(Character)
  if not IsValid(Character) then
    return nil
  end
  local WeaponID, WeaponName, WeaponIconPath, WeaponIconTexture, CurrentWeapon
  pcall(function()
    if Character.GetCurrentWeapon then
      CurrentWeapon = Character:GetCurrentWeapon()
    end
  end)
  if not CurrentWeapon then
    pcall(function()
      CurrentWeapon = Character.CurrentWeapon
    end)
  end
  if not CurrentWeapon then
    pcall(function()
      if Character.GetWeaponManager then
        local WM = Character:GetWeaponManager()
        if WM and WM.GetCurrentWeapon then
          CurrentWeapon = WM:GetCurrentWeapon()
        end
      end
    end)
  end
  if CurrentWeapon and IsValid(CurrentWeapon) then
    pcall(function()
      if CurrentWeapon.GetWeaponID then
        WeaponID = CurrentWeapon:GetWeaponID()
      end
    end)
    if not WeaponID then
      pcall(function()
        WeaponID = CurrentWeapon.WeaponID
      end)
    end
    if not WeaponID then
      pcall(function()
        if CurrentWeapon.GetItemID then
          WeaponID = CurrentWeapon:GetItemID()
        end
      end)
    end
    pcall(function()
      if CurrentWeapon.GetWeaponName then
        WeaponName = CurrentWeapon:GetWeaponName()
      end
    end)
    pcall(function()
      if CurrentWeapon.GetWeaponIconPath then
        WeaponIconPath = CurrentWeapon:GetWeaponIconPath()
      end
    end)
    pcall(function()
      if CurrentWeapon.GetWeaponIcon then
        WeaponIconTexture = CurrentWeapon:GetWeaponIcon()
      end
    end)
  end
  if not WeaponID then
    pcall(function()
      local PS
      if Character.GetPlayerStateSafety then
        PS = Character:GetPlayerStateSafety()
      elseif Character.GetPlayerState then
        PS = Character:GetPlayerState()
      end
      if PS and IsValid(PS) then
        if PS.GetCurrentWeaponID then
          WeaponID = PS:GetCurrentWeaponID()
        end
        if not WeaponID and PS.CurWeaponID then
          WeaponID = PS.CurWeaponID
        end
      end
    end)
  end
  return {
    WeaponID = WeaponID,
    WeaponName = WeaponName,
    WeaponIconPath = WeaponIconPath,
    WeaponIconTexture = WeaponIconTexture,
    CurrentWeapon = CurrentWeapon
  }
end

function PlayerMapMarker.FindWeaponIconInWidget(WidgetObj, Depth, MaxDepth)
  if not WidgetObj or not slua.isValid(WidgetObj) then
    return nil
  end
  Depth = Depth or 0
  MaxDepth = MaxDepth or 8
  local propNames = {
    "Image_Weapon",
    "Image_WeaponIcon",
    "Image_Gun",
    "Image_Icon",
    "WeaponIcon",
    "WeaponImage",
    "Image_Equip"
  }
  for _, pname in ipairs(propNames) do
    pcall(function()
      local prop = WidgetObj[pname]
      if prop and slua.isValid(prop) then
        local hasBrush = false
        pcall(function()
          if prop.Brush then
            hasBrush = true
          end
        end)
        if hasBrush then
          return prop
        end
      end
    end)
  end
  if Depth >= MaxDepth then
    return nil
  end
  local nChildren = 0
  pcall(function()
    if WidgetObj.GetChildrenCount then
      nChildren = WidgetObj:GetChildrenCount()
    end
  end)
  for i = 0, math.max(nChildren - 1, 0) do
    local child
    pcall(function()
      child = WidgetObj:GetChildAt(i)
    end)
    if child and slua.isValid(child) then
      do
        local result = PlayerMapMarker.FindWeaponIconInWidget(child, Depth + 1, MaxDepth)
        if result then
          return result
        end
      end
    end
  end
  if nChildren == 0 then
    local Root = PlayerMapMarker._GetWidgetRoot(WidgetObj)
    if Root and slua.isValid(Root) and Root ~= WidgetObj then
      local result = PlayerMapMarker.FindWeaponIconInWidget(Root, Depth + 1, MaxDepth)
      if result then
        return result
      end
    end
  end
  return nil
end

function PlayerMapMarker.FixWeaponIconBrushSize(ImageWidget, DefaultW, DefaultH)
  if not ImageWidget or not slua.isValid(ImageWidget) then
    return
  end
  DefaultW = DefaultW or 138
  DefaultH = DefaultH or 69
  pcall(function()
    local brush = ImageWidget.Brush
    if brush then
      brush.ImageSize = FVector2D and FVector2D(DefaultW, DefaultH) or {X = DefaultW, Y = DefaultH}
      brush.DrawAs = 3
      brush.TintColor = FLinearColor and FLinearColor(1.0, 1.0, 1.0, 1.0) or {
        R = 1,
        G = 1,
        B = 1,
        A = 1
      }
      if ImageWidget.SetBrush then
        ImageWidget:SetBrush(brush)
      end
    end
    if ImageWidget.SetDesiredSizeOverride then
      ImageWidget:SetDesiredSizeOverride(FVector2D and FVector2D(DefaultW, DefaultH) or {X = DefaultW, Y = DefaultH})
    end
    local slot = ImageWidget.Slot
    if slot and slot.SetSize then
      slot:SetSize(FVector2D and FVector2D(DefaultW, DefaultH) or {X = DefaultW, Y = DefaultH})
    end
    ImageWidget:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
    ImageWidget:SetRenderOpacity(1.0)
    ImageWidget:SetColorAndOpacity(FLinearColor and FLinearColor(1.0, 1.0, 1.0, 1.0) or {
      R = 1,
      G = 1,
      B = 1,
      A = 1
    })
  end)
end

function PlayerMapMarker.ApplyWeaponIconFullOpacity(Container, ourWeaponIcon)
  local fullIcon = FLinearColor and FLinearColor(1.0, 1.0, 1.0, 1.0) or {
    R = 1,
    G = 1,
    B = 1,
    A = 1
  }
  if not ourWeaponIcon or not slua.isValid(ourWeaponIcon) then
    return
  end
  pcall(function()
    if ourWeaponIcon.SetRenderOpacity then
      ourWeaponIcon:SetRenderOpacity(1.0)
    end
  end)
  pcall(function()
    if ourWeaponIcon.SetColorAndOpacity then
      ourWeaponIcon:SetColorAndOpacity(fullIcon)
    end
  end)
  pcall(function()
    local brush = ourWeaponIcon.Brush
    if brush then
      pcall(function()
        brush.TintColor = fullIcon
      end)
      if ourWeaponIcon.SetBrush then
        ourWeaponIcon:SetBrush(brush)
      end
    end
  end)
  local chainNames = {
    "Border_WeaponColor",
    "Border_Weapon",
    "Border_WeaponIcon",
    "SizeBox_Weapon",
    "ScaleBox_Weapon",
    "Switcher_WeaponIcon"
  }
  for _, pname in ipairs(chainNames) do
    pcall(function()
      local node = Container and Container[pname]
      if node and slua.isValid(node) and node.SetRenderOpacity then
        node:SetRenderOpacity(1.0)
      end
      if node and slua.isValid(node) and node.SetColorAndOpacity then
        node:SetColorAndOpacity(fullIcon)
      end
    end)
  end
end

function PlayerMapMarker.ApplyWeaponIconToImage(ImageWidget, winfo)
  if not ImageWidget or not slua.isValid(ImageWidget) then
    return false, "no_widget"
  end
  if not winfo or not winfo.WeaponID then
    return false, "no_weapon_id"
  end
  local iconPath
  local method = "none"
  local bHasAddKnownMissing = false
  local defaultW = 138
  local defaultH = 69
  pcall(function()
    local itemRecord = CDataTable.GetTableData("Item", winfo.WeaponID)
    if itemRecord and itemRecord.KillWhiteIcon and itemRecord.KillWhiteIcon ~= "" then
      iconPath = itemRecord.KillWhiteIcon
      method = "KillWhiteIcon"
    end
    if (not iconPath or iconPath == "") and winfo.WeaponIconPath and winfo.WeaponIconPath ~= "" then
      iconPath = winfo.WeaponIconPath
      method = "WeaponIconPath"
    end
    if (not iconPath or iconPath == "") and winfo.WeaponIconTexture and slua.isValid(winfo.WeaponIconTexture) and ImageWidget.SetBrushFromTexture then
      ImageWidget:SetBrushFromTexture(winfo.WeaponIconTexture, true)
      method = "WeaponIconTexture"
      return
    end
    if not iconPath or iconPath == "" then
      local UIUtil = require("client.common.ui_util")
      iconPath, bHasAddKnownMissing = UIUtil.GetItemBigIcon(winfo.WeaponID, ImageWidget)
      if iconPath and iconPath ~= "" then
        method = "GetItemBigIcon"
      end
    end
    if not iconPath or iconPath == "" then
      local UIUtil = require("client.common.ui_util")
      iconPath = UIUtil.GetItemSmallIcon(winfo.WeaponID, ImageWidget, bHasAddKnownMissing)
      if iconPath and iconPath ~= "" then
        method = "GetItemSmallIcon"
      end
    end
  end)
  if method == "WeaponIconTexture" then
    PlayerMapMarker.FixWeaponIconBrushSize(ImageWidget, defaultW, defaultH)
    return true, method
  end
  if not iconPath or iconPath == "" then
    return false, "no_path"
  end
  local bOK = false
  pcall(function()
    if ImageWidget.SetBrushResourceFromPathSync then
      ImageWidget:SetBrushResourceFromPathSync(iconPath, true)
      bOK = true
    end
    if not bOK then
      local util = require("client.slua_ui_framework.util")
      local result = util.SetTexture(ImageWidget, iconPath, {
        sync = true,
        bMatchSize = true,
        bIsInCombatState = true,
        bHasAddKnownMissing = bHasAddKnownMissing
      })
      bOK = result ~= nil
    end
    if not bOK then
      local tex = import(iconPath)
      if tex and slua.isValid(tex) and ImageWidget.SetBrushFromTexture then
        ImageWidget:SetBrushFromTexture(tex, true)
        bOK = true
      end
    end
    if not bOK then
      local LoadObject = import("LoadObject")
      if LoadObject then
        local tex = LoadObject(iconPath)
        if tex and slua.isValid(tex) and ImageWidget.SetBrushFromTexture then
          ImageWidget:SetBrushFromTexture(tex, true)
          bOK = true
        end
      end
    end
  end)
  if bOK then
    PlayerMapMarker.FixWeaponIconBrushSize(ImageWidget, defaultW, defaultH)
  end
  return bOK, method .. ":" .. tostring(iconPath)
end

function PlayerMapMarker.CopyWeaponIconBrushFromNative(ourWeaponIcon, nativeWeaponIcon)
  if not ourWeaponIcon or not slua.isValid(ourWeaponIcon) then
    return false
  end
  if not nativeWeaponIcon or not slua.isValid(nativeWeaponIcon) then
    return false
  end
  local bCopied = false
  pcall(function()
    local nBrush = nativeWeaponIcon.Brush
    if nBrush then
      local resObj
      pcall(function()
        resObj = nBrush.ResourceObject
      end)
      if resObj and slua.isValid(resObj) and ourWeaponIcon.SetBrushFromTexture then
        ourWeaponIcon:SetBrushFromTexture(resObj, true)
        bCopied = true
      end
      if bCopied then
        do
          local imgSize
          pcall(function()
            imgSize = nBrush.ImageSize
          end)
          if imgSize then
            do
              local oBrush = ourWeaponIcon.Brush
              if oBrush then
                oBrush.ImageSize = imgSize
                if ourWeaponIcon.SetBrush then
                  ourWeaponIcon:SetBrush(oBrush)
                end
              end
            end
          end
        end
      end
    end
  end)
  return bCopied
end

function PlayerMapMarker.AddWeaponIconToESP(WidgetData, Character)
  if not WidgetData or not WidgetData.Container then
    return
  end
  local Container = WidgetData.Container
  if not slua.isValid(Container) then
    return
  end
  if not _G.LexusConfig.Esp9_Weapon then
    pcall(function()
      local chainNames = {
        "Border_WeaponColor",
        "Border_Weapon",
        "Border_WeaponIcon",
        "SizeBox_Weapon",
        "ScaleBox_Weapon",
        "Switcher_WeaponIcon"
      }
      for _, pname in ipairs(chainNames) do
        local node = Container[pname]
        if node and slua.isValid(node) and node.SetWidgetVisibility then
          node:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
        end
      end
      local ourWeaponIcon = Container.WeaponIcon or PlayerMapMarker.FindWeaponIconInWidget(Container, 0, 8)
      if ourWeaponIcon and slua.isValid(ourWeaponIcon) then
        ourWeaponIcon:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
      end
    end)
    WidgetData._LastWeaponID = 0
    WidgetData._WeaponIconApplied = false
    return
  end
  pcall(function()
    local ourWeaponIcon = Container.WeaponIcon
    if not ourWeaponIcon or not slua.isValid(ourWeaponIcon) then
      ourWeaponIcon = PlayerMapMarker.FindWeaponIconInWidget(Container, 0, 8)
    end
    if not ourWeaponIcon or not slua.isValid(ourWeaponIcon) then
      return
    end
    local winfo = Character and PlayerMapMarker.GetCharacterWeaponInfo(Character) or nil
    if not (winfo and winfo.WeaponID) or winfo.WeaponID == 0 then
      pcall(function()
        ourWeaponIcon:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
      end)
      local chainNames = {
        "Border_WeaponColor",
        "Border_Weapon",
        "Border_WeaponIcon",
        "SizeBox_Weapon",
        "ScaleBox_Weapon",
        "Switcher_WeaponIcon"
      }
      for _, pname in ipairs(chainNames) do
        pcall(function()
          local node = Container and Container[pname]
          if node and slua.isValid(node) and node.SetWidgetVisibility then
            node:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
          end
        end)
      end
      WidgetData._LastWeaponID = 0
      WidgetData._WeaponIconApplied = false
      return
    end
    if WidgetData._LastWeaponID == winfo.WeaponID and WidgetData._WeaponIconApplied then
      pcall(function()
        ourWeaponIcon:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
      end)
      pcall(function()
        ourWeaponIcon:SetRenderOpacity(1.0)
      end)
      local chainNames = {
        "Border_WeaponColor",
        "Border_Weapon",
        "Border_WeaponIcon",
        "SizeBox_Weapon",
        "ScaleBox_Weapon",
        "Switcher_WeaponIcon"
      }
      for _, pname in ipairs(chainNames) do
        pcall(function()
          local node = Container and Container[pname]
          if node and slua.isValid(node) and node.SetWidgetVisibility then
            node:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
            pcall(function()
              if node.SetRenderOpacity then
                node:SetRenderOpacity(1.0)
              end
            end)
          end
        end)
      end
      if WidgetData._CachedSwitcherIndexes then
        for sName, idx in pairs(WidgetData._CachedSwitcherIndexes) do
          pcall(function()
            local ws = Container[sName]
            if ws and slua.isValid(ws) and ws.SetActiveWidgetIndex then
              ws:SetActiveWidgetIndex(idx)
            end
          end)
        end
      end
      if WidgetData._CachedParentSwitchers then
        for _, data in pairs(WidgetData._CachedParentSwitchers) do
          pcall(function()
            if data.w and slua.isValid(data.w) and data.w.SetActiveWidgetIndex then
              data.w:SetActiveWidgetIndex(data.idx)
            end
          end)
        end
      end
      return
    end
    local chainNames = {
      "Border_WeaponColor",
      "Border_Weapon",
      "Border_WeaponIcon",
      "SizeBox_Weapon",
      "ScaleBox_Weapon",
      "Switcher_WeaponIcon"
    }
    for _, pname in ipairs(chainNames) do
      pcall(function()
        local node = Container and Container[pname]
        if node and slua.isValid(node) and node.SetWidgetVisibility then
          node:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
        end
      end)
    end
    local bCopied = false
    if winfo and winfo.WeaponID then
      local ok, method = PlayerMapMarker.ApplyWeaponIconToImage(ourWeaponIcon, winfo)
      if ok then
        bCopied = true
      end
    end
    local bWeaponIconSet = false
    if Character and winfo and winfo and winfo.WeaponID then
      pcall(function()
        if Container.SetWeaponIcon then
          Container:SetWeaponIcon(winfo.WeaponID)
          bWeaponIconSet = true
        end
      end)
      if not bWeaponIconSet then
        pcall(function()
          if Container.SetWeaponIconByID then
            Container:SetWeaponIconByID(winfo.WeaponID)
            bWeaponIconSet = true
          end
        end)
      end
      if not bWeaponIconSet then
        pcall(function()
          if Container.UpdateWeaponIcon then
            Container:UpdateWeaponIcon(winfo.WeaponID)
            bWeaponIconSet = true
          end
        end)
      end
      if not bWeaponIconSet then
        pcall(function()
          if Container.SetWeaponID then
            Container:SetWeaponID(winfo.WeaponID)
            bWeaponIconSet = true
          end
        end)
      end
      pcall(function()
        if Container.SetData then
          Container:SetData(Character)
        end
      end)
      pcall(function()
        if Container.SetPlayerInfo then
          Container:SetPlayerInfo(Character)
        end
      end)
      if winfo.CurrentWeapon then
        pcall(function()
          if Container.SetCurrentWeapon then
            Container:SetCurrentWeapon(winfo.CurrentWeapon)
          end
        end)
      end
    end
    if bWeaponIconSet then
      pcall(function()
        local innerIcon = Container.Image_Icon
        if (not innerIcon or not slua.isValid(innerIcon)) and Container.CanvasPanel_Type1 then
          innerIcon = Container.CanvasPanel_Type1.Image_Icon
        end
        if not innerIcon or not slua.isValid(innerIcon) then
          local function findImageIcon(w, depth)
            if not (w and slua.isValid(w)) or 8 < depth then
              return nil
            end
            local prop = w.Image_Icon
            if prop and slua.isValid(prop) then
              return prop
            end
            local n = 0
            pcall(function()
              if w.GetChildrenCount then
                n = w:GetChildrenCount()
              end
            end)
            for i = 0, math.max(n - 1, 0) do
              local c
              pcall(function()
                c = w:GetChildAt(i)
              end)
              if c then
                do
                  local r = findImageIcon(c, depth + 1)
                  if r then
                    return r
                  end
                end
              end
            end
            return nil
          end
          
          innerIcon = findImageIcon(Container, 0)
        end
        if innerIcon and slua.isValid(innerIcon) and innerIcon ~= ourWeaponIcon then
          pcall(function()
            local ibrush = innerIcon.Brush
            if ibrush then
              local iresObj
              pcall(function()
                iresObj = ibrush.ResourceObject
              end)
              if iresObj and slua.isValid(iresObj) then
                if ourWeaponIcon.SetBrushFromAsset then
                  ourWeaponIcon:SetBrushFromAsset(iresObj)
                  bCopied = true
                end
                if not bCopied and ourWeaponIcon.SetBrushFromTexture then
                  ourWeaponIcon:SetBrushFromTexture(iresObj)
                  bCopied = true
                end
              end
            end
          end)
          if not bCopied then
            pcall(function()
              local brush = innerIcon.Brush
              if brush then
                local iresObj
                pcall(function()
                  iresObj = brush.ResourceObject
                end)
                if iresObj and slua.isValid(iresObj) and ourWeaponIcon.SetBrushFromTexture then
                  ourWeaponIcon:SetBrushFromTexture(iresObj, false)
                  PlayerMapMarker.FixWeaponIconBrushSize(ourWeaponIcon)
                  bCopied = true
                end
              end
            end)
          end
        end
      end)
    end
    if not bCopied then
      local nativeWeaponIcon
      if PlayerMapMarker.ESPCanvas and Game:IsValid(PlayerMapMarker.ESPCanvas) then
        local nChildren = 0
        pcall(function()
          nChildren = PlayerMapMarker.ESPCanvas:GetChildrenCount()
        end)
        for i = 0, math.max(nChildren - 1, 0) do
          local child
          pcall(function()
            child = PlayerMapMarker.ESPCanvas:GetChildAt(i)
          end)
          if child and slua.isValid(child) then
            do
              local cstr = tostring(child)
              if string.find(cstr, "OB_PlayerHeadHPItem") and not PlayerMapMarker.IsOurESPWidget(child) then
                local nativeIcon = child.WeaponIcon
                if nativeIcon and slua.isValid(nativeIcon) then
                  nativeWeaponIcon = nativeIcon
                  break
                end
              end
            end
          end
        end
      end
      if nativeWeaponIcon and slua.isValid(nativeWeaponIcon) then
        local okNative, nativeMethod = PlayerMapMarker.CopyWeaponIconBrushFromNative(ourWeaponIcon, nativeWeaponIcon)
        if okNative then
          bCopied = true
        end
      end
    end
    if not bCopied then
      pcall(function()
        local brush = ourWeaponIcon.Brush
        if brush then
          local resObj
          pcall(function()
            resObj = brush.ResourceObject
          end)
          if resObj and slua.isValid(resObj) and ourWeaponIcon.SetBrushFromTexture then
            ourWeaponIcon:SetBrushFromTexture(resObj)
            bCopied = true
          end
        end
      end)
    end
    if not bCopied then
      pcall(function()
        local brush = ourWeaponIcon.Brush
        if brush then
          local imgSize
          pcall(function()
            imgSize = brush.ImageSize
          end)
          local bZeroSize = false
          if imgSize then
            local sx, sy
            pcall(function()
              sx = imgSize.X
            end)
            pcall(function()
              sy = imgSize.Y
            end)
            if (not sx or sx == 0) and (not sy or sy == 0) then
              bZeroSize = true
            end
          end
          if bZeroSize then
            pcall(function()
              brush.ImageSize = FVector2D and FVector2D(PlayerMapMarker.WeaponIconBrushW or 138, PlayerMapMarker.WeaponIconBrushH or 69) or {X = 138, Y = 69}
            end)
          end
          pcall(function()
            brush.DrawAs = 3
          end)
          if ourWeaponIcon.SetBrush then
            ourWeaponIcon:SetBrush(brush)
          end
        end
      end)
    end
    pcall(function()
      ourWeaponIcon:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
    end)
    PlayerMapMarker.ApplyWeaponIconFullOpacity(Container, ourWeaponIcon)
    PlayerMapMarker.FixWeaponIconBrushSize(ourWeaponIcon)
    pcall(function()
      local function findWidgetInSwitcher(switcher, targetWidget)
        if not switcher or not slua.isValid(switcher) then
          return nil
        end
        if not switcher.GetChildrenCount or not switcher.GetChildAt then
          return nil
        end
        local nChildren = switcher:GetChildrenCount()
        for i = 0, math.max(nChildren - 1, 0) do
          local child = switcher:GetChildAt(i)
          if child and slua.isValid(child) then
            if child == targetWidget then
              return i
            end
            
            local function searchDescendant(w, target, depth)
              if 5 < depth then
                return false
              end
              if w == target then
                return true
              end
              if not w.GetChildrenCount or not w.GetChildAt then
                return false
              end
              local nc = w:GetChildrenCount()
              for j = 0, math.max(nc - 1, 0) do
                local c = w:GetChildAt(j)
                if c and slua.isValid(c) and searchDescendant(c, target, depth + 1) then
                  return true
                end
              end
              return false
            end
            
            if searchDescendant(child, targetWidget, 0) then
              return i
            end
          end
        end
        return nil
      end
      
      for _, switcherName in ipairs({
        "Switcher_WeaponIcon",
        "WidgetSwitcher_Type",
        "WidgetSwitcher_Type2"
      }) do
        local ws = Container[switcherName]
        if ws and slua.isValid(ws) and ws.GetChildrenCount and ws.GetChildAt then
          local foundIdx = findWidgetInSwitcher(ws, ourWeaponIcon)
          if foundIdx and ws.SetActiveWidgetIndex then
            ws:SetActiveWidgetIndex(foundIdx)
            WidgetData._CachedSwitcherIndexes = WidgetData._CachedSwitcherIndexes or {}
            WidgetData._CachedSwitcherIndexes[switcherName] = foundIdx
          end
        end
      end
    end)
    pcall(function()
      local parent = ourWeaponIcon
      for depth = 0, 8 do
        if parent and slua.isValid(parent) and parent.GetParent then
          local p = parent:GetParent()
          if p and slua.isValid(p) then
            local pStr = tostring(p)
            if string.find(pStr, "WidgetSwitcher") and p.GetChildrenCount and p.GetChildAt then
              local nCh = p:GetChildrenCount()
              for i = 0, math.max(nCh - 1, 0) do
                local child = p:GetChildAt(i)
                if child and slua.isValid(child) then
                  local function isDescendant(w, target, d)
                    if 5 < d then
                      return false
                    end
                    if w == target then
                      return true
                    end
                    if not w.GetChildrenCount or not w.GetChildAt then
                      return false
                    end
                    local nc = w:GetChildrenCount()
                    for j = 0, math.max(nc - 1, 0) do
                      local c = w:GetChildAt(j)
                      if c and slua.isValid(c) and isDescendant(c, target, d + 1) then
                        return true
                      end
                    end
                    return false
                  end
                  
                  if isDescendant(child, ourWeaponIcon, 0) then
                    if p.SetActiveWidgetIndex then
                      p:SetActiveWidgetIndex(i)
                      WidgetData._CachedParentSwitchers = WidgetData._CachedParentSwitchers or {}
                      WidgetData._CachedParentSwitchers[tostring(p)] = {w = p, idx = i}
                    end
                    break
                  end
                end
              end
            end
            parent = p
          else
            break
          end
        else
          break
        end
      end
    end)
    pcall(function()
      local parent = ourWeaponIcon
      for depth = 0, 8 do
        pcall(function()
          if parent.GetParent then
            local p = parent:GetParent()
            if p and slua.isValid(p) then
              if p.SetWidgetVisibility then
                p:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
              end
              pcall(function()
                if p.SetRenderOpacity then
                  p:SetRenderOpacity(1.0)
                end
              end)
              pcall(function()
                if p.SetContentColorAndOpacity then
                  p:SetContentColorAndOpacity(FLinearColor and FLinearColor(1.0, 1.0, 1.0, 1.0) or {
                    R = 1,
                    G = 1,
                    B = 1,
                    A = 1
                  })
                end
              end)
              pcall(function()
                if p.SetColorAndOpacity then
                  p:SetColorAndOpacity(FLinearColor and FLinearColor(1.0, 1.0, 1.0, 1.0) or {
                    R = 1,
                    G = 1,
                    B = 1,
                    A = 1
                  })
                end
              end)
              pcall(function()
                if p.SetBrushTintColor then
                  p:SetBrushTintColor(FLinearColor and FLinearColor(1.0, 1.0, 1.0, 1.0) or {
                    R = 1,
                    G = 1,
                    B = 1,
                    A = 1
                  })
                end
              end)
              pcall(function()
                local pBrush = p.Brush
                if pBrush and pBrush.TintColor then
                  pBrush.TintColor = FLinearColor and FLinearColor(1.0, 1.0, 1.0, 1.0) or {
                    R = 1,
                    G = 1,
                    B = 1,
                    A = 1
                  }
                  if p.SetBrush then
                    p:SetBrush(pBrush)
                  end
                end
              end)
              pcall(function()
                if p.InvalidateLayout then
                  p:InvalidateLayout()
                end
              end)
              parent = p
            end
          end
        end)
      end
    end)
    pcall(function()
      if ourWeaponIcon.InvalidateLayout then
        ourWeaponIcon:InvalidateLayout()
      end
    end)
    pcall(function()
      if Container.UpdateWeapon then
        Container:UpdateWeapon()
      end
    end)
    pcall(function()
      if Container.RefreshWeapon then
        Container:RefreshWeapon()
      end
    end)
    WidgetData._LastWeaponID = winfo.WeaponID
    WidgetData._WeaponIconApplied = true
  end)
end

PlayerMapMarker._OBHeadWidgetClass = nil
PlayerMapMarker._OBHeadWidgetLoadFailed = false
PlayerMapMarker._bDumpedWidgetChildren = false

function PlayerMapMarker.CreateESPWidget()
  if not PlayerMapMarker.ESPCanvas or not Game:IsValid(PlayerMapMarker.ESPCanvas) then
    return nil
  end
  if PlayerMapMarker._OBHeadWidgetLoadFailed then
    return nil
  end
  if not PlayerMapMarker._OBHeadWidgetClass then
    pcall(function()
      local Path = "/Game/BluePrints/UI/OBUI/Item/OB_PlayerHeadHPItem_UIBP.OB_PlayerHeadHPItem_UIBP"
      local uClass = slua.loadClass(Path)
      if uClass then
        PlayerMapMarker._OBHeadWidgetClass = uClass
      end
    end)
    if not PlayerMapMarker._OBHeadWidgetClass then
      PlayerMapMarker._OBHeadWidgetLoadFailed = true
      return nil
    end
  else
    local bValid = false
    pcall(function()
      bValid = slua.isValid(PlayerMapMarker._OBHeadWidgetClass)
    end)
    if not bValid then
      PlayerMapMarker._OBHeadWidgetLoadFailed = true
      PlayerMapMarker._OBHeadWidgetClass = nil
      return nil
    end
  end
  local Widget
  pcall(function()
    local STExtraBlueprintFunctionLibrary = import("STExtraBlueprintFunctionLibrary")
    local PC = PlayerMapMarker.GetMyPlayerController()
    local OuterObj = IsValid(PC) and PC.Object or PlayerMapMarker.ESPCanvas
    Widget = STExtraBlueprintFunctionLibrary.CreateWidgetByClass(PlayerMapMarker._OBHeadWidgetClass, OuterObj)
  end)
  if not Widget then
    return nil
  end
  pcall(function()
    Widget:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
  end)
  pcall(function()
    Widget:SetRenderOpacity(1.0)
  end)
  local NameText, HealthFill
  local bIsOriginalProgressBar = false
  pcall(function()
    NameText = Widget.TextBlock_TeamName
    if NameText and slua.isValid(NameText) then
      pcall(function()
        NameText:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
      end)
    end
    if Widget.TextBlock_PlayerName and slua.isValid(Widget.TextBlock_PlayerName) then
      pcall(function()
        Widget.TextBlock_PlayerName:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
      end)
    end
    local WS_Type = Widget.WidgetSwitcher_Type
    local WS_Type2 = Widget.WidgetSwitcher_Type2
    if WS_Type and slua.isValid(WS_Type) then
      pcall(function()
        if WS_Type.SetActiveWidgetIndex then
          WS_Type:SetActiveWidgetIndex(PlayerMapMarker.HPWidgetSwitcherTypeIndex)
        end
      end)
    end
    if WS_Type2 and slua.isValid(WS_Type2) then
      pcall(function()
        if WS_Type2.SetActiveWidgetIndex then
          WS_Type2:SetActiveWidgetIndex(PlayerMapMarker.HPWidgetSwitcherType2Index)
        end
      end)
    end
    local SizeBox_HP = Widget.SizeBox_HP
    if SizeBox_HP and slua.isValid(SizeBox_HP) then
      pcall(function()
        SizeBox_HP:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
      end)
      pcall(function()
        SizeBox_HP:SetHeightOverride(6)
      end)
      pcall(function()
        SizeBox_HP:SetWidthOverride(100)
      end)
      local ExistingChild
      pcall(function()
        if SizeBox_HP.GetContent then
          ExistingChild = SizeBox_HP:GetContent()
        end
      end)
      if not ExistingChild then
        pcall(function()
          if SizeBox_HP.GetChildAt then
            ExistingChild = SizeBox_HP:GetChildAt(0)
          end
        end)
      end
      if ExistingChild and slua.isValid(ExistingChild) then
        pcall(function()
          ExistingChild:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
        end)
        pcall(function()
          ExistingChild:SetRenderOpacity(1.0)
        end)
        local FoundPB = PlayerMapMarker.FindProgressBarInWidget(ExistingChild, 0, 5)
        if FoundPB and slua.isValid(FoundPB) then
          HealthFill = FoundPB
          bIsOriginalProgressBar = true
          pcall(function()
            FoundPB:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
          end)
          pcall(function()
            FoundPB:SetRenderOpacity(1.0)
          end)
        else
          do
            local PB = CGame:NewObjectFromPath("/Script/UMG.ProgressBar", ExistingChild)
            if PB then
              pcall(function()
                PB:SetFillColorAndOpacity(FLinearColor and FLinearColor(0, 1, 0, 1) or {
                  R = 0,
                  G = 1,
                  B = 0,
                  A = 1
                })
              end)
              pcall(function()
                PB:SetPercent(1.0)
              end)
              pcall(function()
                PB:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
              end)
              pcall(function()
                PB:SetRenderOpacity(1.0)
              end)
              pcall(function()
                PB:SetDesiredSizeOverride(FVector2D and FVector2D(100, 6) or {X = 100, Y = 6})
              end)
              pcall(function()
                ExistingChild:AddChild(PB)
              end)
              HealthFill = PB
            end
          end
        end
      else
        do
          local PB = CGame:NewObjectFromPath("/Script/UMG.ProgressBar", SizeBox_HP)
          if PB then
            pcall(function()
              PB:SetFillColorAndOpacity(FLinearColor and FLinearColor(0, 1, 0, 1) or {
                R = 0,
                G = 1,
                B = 0,
                A = 1
              })
            end)
            pcall(function()
              PB:SetPercent(1.0)
            end)
            pcall(function()
              PB:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
            end)
            pcall(function()
              PB:SetRenderOpacity(1.0)
            end)
            pcall(function()
              PB:SetDesiredSizeOverride(FVector2D and FVector2D(100, 6) or {X = 100, Y = 6})
            end)
            do
              local bUsedSetContent = false
              pcall(function()
                if SizeBox_HP.SetContent then
                  SizeBox_HP:SetContent(PB)
                  bUsedSetContent = true
                end
              end)
              if not bUsedSetContent then
                pcall(function()
                  SizeBox_HP:AddChild(PB)
                end)
              end
              HealthFill = PB
            end
          end
        end
      end
    end
  end)
  local WidgetData = {
    Container = Widget,
    NameText = NameText,
    HealthFill = HealthFill,
    IsGameWidget = true,
    IsOriginalProgressBar = bIsOriginalProgressBar,
    HasChildren = NameText ~= nil
  }
  return WidgetData
end

PlayerMapMarker._CanvasScaleX = 1.0
PlayerMapMarker._CanvasScaleY = 1.0
PlayerMapMarker._CanvasOffsetX = 0.0
PlayerMapMarker._CanvasOffsetY = 0.0

function PlayerMapMarker.UpdateCanvasTransform(PC)
  if not PlayerMapMarker.ESPCanvas or not Game:IsValid(PlayerMapMarker.ESPCanvas) then
    return
  end
  local success = false
  pcall(function()
    local SBL = SlateBlueprintLibrary
    if SBL and SBL.AbsoluteToLocal then
      local cg = PlayerMapMarker.ESPCanvas:GetCachedGeometry()
      if cg then
        local pt0 = SBL.AbsoluteToLocal(cg, FVector2D and FVector2D(0, 0) or {X = 0, Y = 0})
        local pt1 = SBL.AbsoluteToLocal(cg, FVector2D and FVector2D(100, 100) or {X = 100, Y = 100})
        if pt0 and pt1 then
          PlayerMapMarker._CanvasScaleX = (pt1.X - pt0.X) / 100
          PlayerMapMarker._CanvasScaleY = (pt1.Y - pt0.Y) / 100
          PlayerMapMarker._CanvasOffsetX = pt0.X
          PlayerMapMarker._CanvasOffsetY = pt0.Y
          success = true
        end
      end
    end
  end)
  if not success then
    pcall(function()
      local WLL = WidgetLayoutLibrary
      if WLL and WLL.ScreenToWidgetLocal then
        local cg = PlayerMapMarker.ESPCanvas:GetCachedGeometry()
        if cg then
          local pt0 = FVector2D and FVector2D(0, 0) or {X = 0, Y = 0}
          local pt1 = FVector2D and FVector2D(0, 0) or {X = 0, Y = 0}
          WLL.ScreenToWidgetLocal(PC, cg, FVector2D and FVector2D(0, 0) or {X = 0, Y = 0}, pt0)
          WLL.ScreenToWidgetLocal(PC, cg, FVector2D and FVector2D(100, 100) or {X = 100, Y = 100}, pt1)
          PlayerMapMarker._CanvasScaleX = (pt1.X - pt0.X) / 100
          PlayerMapMarker._CanvasScaleY = (pt1.Y - pt0.Y) / 100
          PlayerMapMarker._CanvasOffsetX = pt0.X
          PlayerMapMarker._CanvasOffsetY = pt0.Y
          success = true
        end
      end
    end)
  end
  if not success then
    local scale = 1.0
    local WLL = WidgetLayoutLibrary
    if WLL and WLL.GetViewportScale then
      scale = WLL.GetViewportScale(PC) or 1.0
    end
    PlayerMapMarker._CanvasScaleX = 1.0 / scale
    PlayerMapMarker._CanvasScaleY = 1.0 / scale
    PlayerMapMarker._CanvasOffsetX = 0
    PlayerMapMarker._CanvasOffsetY = 0
  end
end

function PlayerMapMarker.ScreenPixelToCanvasLocal(PC, ScreenPixelPos)
  if not ScreenPixelPos then
    return FVector2D and FVector2D(0, 0) or {X = 0, Y = 0}
  end
  local scaleX = PlayerMapMarker._CanvasScaleX or 1.0
  local scaleY = PlayerMapMarker._CanvasScaleY or 1.0
  local offsetX = PlayerMapMarker._CanvasOffsetX or 0
  local offsetY = PlayerMapMarker._CanvasOffsetY or 0
  return FVector2D and FVector2D(ScreenPixelPos.X * scaleX + offsetX, ScreenPixelPos.Y * scaleY + offsetY) or {
    X = ScreenPixelPos.X * scaleX + offsetX,
    Y = ScreenPixelPos.Y * scaleY + offsetY
  }
end

function PlayerMapMarker.ProjectWorldToCanvasLocal(PC, WorldLoc)
  if not IsValid(PC) or not WorldLoc then
    return false, FVector2D and FVector2D(0, 0) or {X = 0, Y = 0}
  end
  local ScreenPixelPos = FVector2D and FVector2D(0, 0) or {X = 0, Y = 0}
  local bOK = false
  pcall(function()
    local res = PC:ProjectWorldLocationToScreen(WorldLoc, ScreenPixelPos, true)
    if res == true or res == 1 or ScreenPixelPos and (ScreenPixelPos.X ~= 0 or ScreenPixelPos.Y ~= 0) then
      bOK = true
    end
  end)
  if not (bOK and ScreenPixelPos) or ScreenPixelPos.X == 0 and ScreenPixelPos.Y == 0 then
    return false, FVector2D and FVector2D(0, 0) or {X = 0, Y = 0}
  end
  local CanvasLocalPos = PlayerMapMarker.ScreenPixelToCanvasLocal(PC, ScreenPixelPos)
  return true, CanvasLocalPos
end

function PlayerMapMarker.GetDynamicViewportSize(PC)
  local width, height = 0, 0
  if PlayerMapMarker.ESPCanvas and Game:IsValid(PlayerMapMarker.ESPCanvas) then
    pcall(function()
      local cg = PlayerMapMarker.ESPCanvas:GetCachedGeometry()
      if cg and cg.GetLocalSize then
        local sz = cg:GetLocalSize()
        if sz and sz.X and sz.X > 200 then
          width = sz.X
          height = sz.Y
        end
      end
    end)
  end
  if 200 < width then
    return width, height
  end
  pcall(function()
    local WLL = WidgetLayoutLibrary
    if WLL and WLL.GetViewportSize then
      local sz = WLL.GetViewportSize(PC or PlayerMapMarker.GetMyPlayerController())
      if sz and sz.X and sz.X > 200 then
        width = sz.X
        height = sz.Y
      end
    end
  end)
  if 200 < width then
    pcall(function()
      local WLL = WidgetLayoutLibrary
      if WLL and WLL.GetViewportScale then
        local scale = WLL.GetViewportScale(PC or PlayerMapMarker.GetMyPlayerController())
        if scale and type(scale) == "number" and 0 < scale and scale ~= 1.0 then
          width = width / scale
          height = height / scale
        end
      end
    end)
    return width, height
  end
  return PlayerMapMarker._cachedViewportW or 1920, PlayerMapMarker._cachedViewportH or 1080
end

function PlayerMapMarker.UpdateESPPositionWithPC(Widget, WorldLoc, PC, CanvasPos)
  if not Widget or not IsValid(PC) then
    return false
  end
  local Container = Widget.Container or Widget
  local bOnScreen = true
  if not CanvasPos then
    if not WorldLoc then
      return false
    end
    bOnScreen, CanvasPos = PlayerMapMarker.ProjectWorldToCanvasLocal(PC, WorldLoc)
  end
  if not bOnScreen then
    pcall(function()
      Container:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
    end)
    return false
  end
  pcall(function()
    if PlayerMapMarker.ESPCanvas and Game:IsValid(PlayerMapMarker.ESPCanvas) then
      local ptr = tostring(Container)
      local Slot = PlayerMapMarker.ESPWidgetPtrs[ptr]
      if not (Slot and slua.isValid(Slot)) or type(Slot) == "boolean" then
        local addedSlot = PlayerMapMarker.ESPCanvas:AddChildToCanvas(Container)
        if addedSlot and slua.isValid(addedSlot) then
          Slot = addedSlot
          PlayerMapMarker.ESPWidgetPtrs[ptr] = addedSlot
          if type(Widget) == "table" then
            Widget.Slot = addedSlot
          end
          pcall(function()
            Slot:SetAutoSize(true)
          end)
          pcall(function()
            Slot.bAutoSize = true
          end)
          local align = FVector2D and FVector2D(0.5, 1.0) or {X = 0.5, Y = 1.0}
          pcall(function()
            Slot.Alignment = align
          end)
          pcall(function()
            Slot:SetAlignment(align)
          end)
          pcall(function()
            Slot:SetAlignment(0.5, 1.0)
          end)
          pcall(function()
            Slot:SetZOrder(PlayerMapMarker.ESPWidgetZOrder or 20)
          end)
        end
      end
      local bShowAnyUI = _G.LexusConfig.Esp9_Name or _G.LexusConfig.Esp9_Distance or _G.LexusConfig.Esp9_HP or _G.LexusConfig.Esp9_Team or _G.LexusConfig.Esp9_Weapon
      if bShowAnyUI then
        Container:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
      else
        Container:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
      end
      if not Widget._OffsetResetDone then
        pcall(function()
          Container:SetRenderTranslation(FVector2D and FVector2D(0.0, 0.0) or {X = 0, Y = 0})
        end)
        pcall(function()
          Container:SetRenderScale(FVector2D and FVector2D(0.9, 0.9) or {X = 0.9, Y = 0.9})
        end)
        if Widget and type(Widget) == "table" then
          if Widget.NameText and slua.isValid(Widget.NameText) then
            pcall(function()
              Widget.NameText:SetRenderTranslation(FVector2D and FVector2D(0.0, 0.0) or {X = 0, Y = 0})
            end)
          end
          if Widget.HealthFill and slua.isValid(Widget.HealthFill) then
            pcall(function()
              Widget.HealthFill:SetRenderTranslation(FVector2D and FVector2D(0.0, 0.0) or {X = 0, Y = 0})
            end)
          end
        end
        pcall(function()
          Container.RenderTransformPivot = FVector2D and FVector2D(0.5, 1.0) or {X = 0.5, Y = 1.0}
        end)
        pcall(function()
          Container:SetRenderTransformPivot(FVector2D and FVector2D(0.5, 1.0) or {X = 0.5, Y = 1.0})
        end)
        Widget._OffsetResetDone = true
      end
      if not (Slot and slua.isValid(Slot)) or Slot == PlayerMapMarker.ESPCanvas then
        if Widget and type(Widget) == "table" and Widget.Slot and slua.isValid(Widget.Slot) then
          Slot = Widget.Slot
        elseif Container.Slot and slua.isValid(Container.Slot) then
          Slot = Container.Slot
        end
      end
      if Slot and slua.isValid(Slot) and Slot ~= PlayerMapMarker.ESPCanvas then
        do
          local finalX = CanvasPos.X + (PlayerMapMarker.ESPAnchorOffsetX or 0)
          local finalY = CanvasPos.Y + (PlayerMapMarker.ESPAnchorOffsetY or 0)
          if Widget and type(Widget) == "table" then
            if not Widget._CachedPosVec then
              Widget._CachedPosVec = FVector2D and FVector2D(finalX, finalY) or {X = finalX, Y = finalY}
            else
              Widget._CachedPosVec.X = finalX
              Widget._CachedPosVec.Y = finalY
            end
            pcall(function()
              Slot:SetPosition(Widget._CachedPosVec)
            end)
          else
            pcall(function()
              Slot:SetPosition(FVector2D and FVector2D(finalX, finalY) or {X = finalX, Y = finalY})
            end)
          end
        end
      end
    end
  end)
  return true
end

function PlayerMapMarker.UpdateESPText(Widget, Text)
  if not Widget then
    return
  end
  if Widget._LastESPText == Text then
    return
  end
  Widget._LastESPText = Text
  
  local function applyTextAndCenter(w, txt)
    if not w or not slua.isValid(w) then
      return
    end
    if txt == "" then
      pcall(function()
        w:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
      end)
      return
    else
      pcall(function()
        w:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
      end)
    end
    pcall(function()
      w:SetText(txt)
    end)
    pcall(function()
      local FSlateColor = import("SlateColor") or import("/Script/SlateCore.SlateColor")
      local orangeColor = FLinearColor and FLinearColor(1.0, 1.0, 1.0, 1.0) or {
        R = 255,
        G = 255,
        B = 255,
        A = 255
      }
      if w.SetColorAndOpacity then
        if FSlateColor then
          w:SetColorAndOpacity(FSlateColor(orangeColor))
        else
          w:SetColorAndOpacity(orangeColor)
        end
      end
    end)
    pcall(function()
      if w.SetJustification then
        w:SetJustification(1)
      end
    end)
    pcall(function()
      local slot = w.Slot
      if slot and slot.SetHorizontalAlignment then
        slot:SetHorizontalAlignment(1)
      end
    end)
    pcall(function()
      w:SetRenderTranslation(FVector2D and FVector2D(PlayerMapMarker.ESPTextOffsetX or 0, PlayerMapMarker.ESPTextOffsetY or 0) or {
        X = PlayerMapMarker.ESPTextOffsetX or 0,
        Y = PlayerMapMarker.ESPTextOffsetY or 0
      })
    end)
  end
  
  if Widget.NameText and slua.isValid(Widget.NameText) then
    applyTextAndCenter(Widget.NameText, Text)
  end
  if Widget.IsGameWidget and Widget.Container then
    pcall(function()
      local W = Widget.Container
      if W and slua.isValid(W) then
        if W.SetPlayerName then
          local Name = Text
          local idx = string.find(Text, " %[")
          if idx then
            Name = string.sub(Text, 1, idx - 1)
          end
          W:SetPlayerName(Name)
        end
        applyTextAndCenter(W.TextBlock_TeamName, Text)
        applyTextAndCenter(W.TextBlock_PlayerName, Text)
        pcall(function()
          if not Widget._CachedVBChildren then
            local list = {}
            local VB = PlayerMapMarker._FindNamedWidgetInTree(W, "VerticalBox_0", 8)
            if VB and slua.isValid(VB) and VB.GetChildrenCount then
              local nChildren = VB:GetChildrenCount()
              for i = 0, nChildren - 1 do
                local child = VB:GetChildAt(i)
                if child and slua.isValid(child) and child.SetText then
                  table.insert(list, child)
                end
              end
            end
            Widget._CachedVBChildren = list
          end
          for _, child in ipairs(Widget._CachedVBChildren) do
            applyTextAndCenter(child, Text)
          end
        end)
        pcall(function()
          if not Widget._CachedHBChildren then
            local list = {}
            local HB = PlayerMapMarker._FindNamedWidgetInTree(W, "HorizontalBox_TeamName", 8)
            if HB and slua.isValid(HB) and HB.GetChildrenCount then
              local nChildren = HB:GetChildrenCount()
              for i = 0, nChildren - 1 do
                local child = HB:GetChildAt(i)
                if child and slua.isValid(child) and child.SetText then
                  table.insert(list, child)
                end
              end
            end
            Widget._CachedHBChildren = list
          end
          for _, child in ipairs(Widget._CachedHBChildren) do
            applyTextAndCenter(child, Text)
          end
        end)
      end
    end)
  end
end

function PlayerMapMarker.UpdateESPHealth(Widget, pct)
  if not Widget then
    return
  end
  Widget.LastPct = pct
  local bShowHP = _G.LexusConfig.Esp9_HP
  if PlayerMapMarker.bForceSwitcherIndexEveryUpdate and Widget.Container then
    pcall(function()
      local W = Widget.Container
      if W and slua.isValid(W) then
        if W.WidgetSwitcher_Type and slua.isValid(W.WidgetSwitcher_Type) then
          pcall(function()
            if W.WidgetSwitcher_Type.SetActiveWidgetIndex then
              W.WidgetSwitcher_Type:SetActiveWidgetIndex(PlayerMapMarker.HPWidgetSwitcherTypeIndex)
            end
          end)
        end
        if W.WidgetSwitcher_Type2 and slua.isValid(W.WidgetSwitcher_Type2) then
          pcall(function()
            if W.WidgetSwitcher_Type2.SetActiveWidgetIndex then
              W.WidgetSwitcher_Type2:SetActiveWidgetIndex(PlayerMapMarker.HPWidgetSwitcherType2Index)
            end
          end)
        end
        if W.SizeBox_HP and slua.isValid(W.SizeBox_HP) then
          if bShowHP then
            W.SizeBox_HP:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
          else
            W.SizeBox_HP:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
          end
        end
      end
    end)
  end
  if not bShowHP then
    return
  end
  if Widget.HealthFill then
    local bValid = false
    pcall(function()
      bValid = slua.isValid(Widget.HealthFill)
    end)
    if bValid then
      local bHasSetPercent = false
      pcall(function()
        bHasSetPercent = Widget.HealthFill.SetPercent ~= nil
      end)
      if not bHasSetPercent then
        local PB = PlayerMapMarker.FindProgressBarInWidget(Widget.HealthFill, 0, 5)
        if PB and slua.isValid(PB) then
          Widget.HealthFill = PB
        else
          return
        end
      end
      pcall(function()
        if Widget.HealthFill.SetWidgetVisibility then
          Widget.HealthFill:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
        end
        if Widget.HealthFill.SetRenderOpacity then
          Widget.HealthFill:SetRenderOpacity(1.0)
        end
        if Widget.HealthFill.SetPercent then
          Widget.HealthFill:SetPercent(pct)
          local color
          if 0.5 < pct then
            color = FLinearColor and FLinearColor(0.0, 1.0, 0.0, 1.0) or {
              R = 0,
              G = 255,
              B = 0,
              A = 255
            }
          elseif 0.25 < pct then
            color = FLinearColor and FLinearColor(1.0, 0.5, 0.0, 1.0) or {
              R = 255,
              G = 128,
              B = 0,
              A = 255
            }
          else
            color = FLinearColor and FLinearColor(1.0, 0.0, 0.0, 1.0) or {
              R = 255,
              G = 0,
              B = 0,
              A = 255
            }
          end
          if Widget.HealthFill.SetFillColorAndOpacity then
            Widget.HealthFill:SetFillColorAndOpacity(color)
          end
          pcall(function()
            if Widget.IsOriginalProgressBar then
              local style = Widget.HealthFill.WidgetStyle
              if style and style.FillImage then
                style.FillImage.TintColor = color
                Widget.HealthFill:SetWidgetStyle(style)
              end
            end
          end)
        end
      end)
    end
    return
  end
end

function PlayerMapMarker.RemoveESPWidget(Widget, KeyStr)
  if not Widget then
    return
  end
  local Container = Widget.Container or Widget
  pcall(function()
    local ptr = tostring(Container)
    PlayerMapMarker.ESPWidgetPtrs[ptr] = nil
    Container:RemoveFromParent()
    Container:ConditionalBeginDestroy()
  end)
  if KeyStr then
    PlayerMapMarker.RemoveSnapLine(KeyStr)
    if PlayerMapMarker.RemoveSkeletonLines then
      PlayerMapMarker.RemoveSkeletonLines(KeyStr)
    end
  end
end

function PlayerMapMarker.CreateSnapLine()
  if not PlayerMapMarker.ESPCanvas or not Game:IsValid(PlayerMapMarker.ESPCanvas) then
    return nil
  end
  local Border
  pcall(function()
    Border = CGame:NewObjectFromPath("/Script/UMG.Border", PlayerMapMarker.ESPCanvas)
  end)
  if not Border or not slua.isValid(Border) then
    return nil
  end
  local color = PlayerMapMarker.SnapLineColor or FLinearColor and FLinearColor(1.0, 1.0, 1.0, PlayerMapMarker.SnapLineOpacity or 0.7) or {
    R = 1,
    G = 1,
    B = 1,
    A = PlayerMapMarker.SnapLineOpacity or 0.7
  }
  pcall(function()
    Border:SetBrushColor(color)
  end)
  pcall(function()
    Border:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
  end)
  pcall(function()
    Border.RenderTransformPivot = FVector2D and FVector2D(0.0, 0.5) or {X = 0, Y = 0.5}
  end)
  pcall(function()
    Border:SetRenderTransformPivot(FVector2D and FVector2D(0.0, 0.5) or {X = 0, Y = 0.5})
  end)
  local Slot
  pcall(function()
    Slot = PlayerMapMarker.ESPCanvas:AddChildToCanvas(Border)
    if Slot then
      Slot:SetAutoSize(false)
      Slot:SetZOrder(1)
    end
  end)
  return {Widget = Border, Slot = Slot}
end

function PlayerMapMarker.GetSnapLineStartPos(PC)
  local screenPixelW, screenPixelH = 0, 0
  local scale = 1.0
  pcall(function()
    if PC and PC.GetViewportSize then
      local vs = FVector2D and FVector2D(0, 0) or {X = 0, Y = 0}
      PC:GetViewportSize(vs)
      if vs and vs.X and vs.X > 200 then
        screenPixelW = vs.X
        screenPixelH = vs.Y
      end
    end
  end)
  if screenPixelW <= 200 then
    pcall(function()
      local WLL = WidgetLayoutLibrary
      if WLL and WLL.GetViewportSize then
        local vs = WLL.GetViewportSize(PC)
        if vs and vs.X and vs.X > 200 then
          screenPixelW = vs.X
          screenPixelH = vs.Y
        end
      end
    end)
  end
  pcall(function()
    local WLL = WidgetLayoutLibrary
    if WLL and WLL.GetViewportScale then
      local s = WLL.GetViewportScale(PC)
      if s and type(s) == "number" and 0 < s then
        scale = s
      end
    end
  end)
  if screenPixelW <= 200 then
    screenPixelW = (PlayerMapMarker._cachedViewportW or 1920) * scale
    screenPixelH = (PlayerMapMarker._cachedViewportH or 1080) * scale
  end
  if not PlayerMapMarker._CachedTopCenterPixel then
    PlayerMapMarker._CachedTopCenterPixel = FVector2D and FVector2D(0, 0) or {X = 0, Y = 0}
  end
  PlayerMapMarker._CachedTopCenterPixel.X = screenPixelW / 2.0
  PlayerMapMarker._CachedTopCenterPixel.Y = (PlayerMapMarker.SnapLineOriginY or 50) * scale
  local fromCanvasPos = PlayerMapMarker.ScreenPixelToCanvasLocal(PC, PlayerMapMarker._CachedTopCenterPixel)
  local fromX = fromCanvasPos.X + (PlayerMapMarker.SnapLineOriginOffsetX or 0)
  local fromY = fromCanvasPos.Y
  return fromX, fromY
end

function PlayerMapMarker.UpdateSnapLine(KeyStr, CanvasPos, bOnScreen, fromX, fromY)
  if not PlayerMapMarker.bUseSnapLines then
    return
  end
  if not PlayerMapMarker.ESPCanvas or not Game:IsValid(PlayerMapMarker.ESPCanvas) then
    return
  end
  local LineData = PlayerMapMarker.SnapLineWidgets[KeyStr]
  if not bOnScreen or not CanvasPos then
    if LineData and LineData.Widget and slua.isValid(LineData.Widget) then
      pcall(function()
        LineData.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
      end)
    end
    return
  end
  local bIsNew = false
  if not LineData then
    LineData = PlayerMapMarker.CreateSnapLine()
    if not (LineData and LineData.Widget) or not LineData.Slot then
      return
    end
    PlayerMapMarker.SnapLineWidgets[KeyStr] = LineData
    bIsNew = true
  end
  local Widget = LineData.Widget
  local Slot = LineData.Slot
  pcall(function()
    Widget:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
  end)
  if not LineData._PivotSet then
    pcall(function()
      Widget.RenderTransformPivot = FVector2D and FVector2D(0.0, 0.5) or {X = 0, Y = 0.5}
    end)
    pcall(function()
      Widget:SetRenderTransformPivot(FVector2D and FVector2D(0.0, 0.5) or {X = 0, Y = 0.5})
    end)
    LineData._PivotSet = true
  end
  local toX = CanvasPos.X + (PlayerMapMarker.SnapLineHeadOffsetX or 0)
  local toY = CanvasPos.Y + (PlayerMapMarker.SnapLineHeadOffsetY or 0)
  local dx = toX - fromX
  local dy = toY - fromY
  local length = math.sqrt(dx * dx + dy * dy)
  local thickness = PlayerMapMarker.SnapLineThickness or 1.5
  local angle_rad = 0
  if math.atan2 then
    angle_rad = math.atan2(dy, dx)
  else
    angle_rad = math.atan(dy, dx)
  end
  local angle = angle_rad * (180.0 / math.pi)
  if not LineData._CachedPosVec then
    LineData._CachedPosVec = FVector2D and FVector2D(fromX, fromY - thickness / 2.0) or {
      X = fromX,
      Y = fromY - thickness / 2.0
    }
    LineData._CachedSizeVec = FVector2D and FVector2D(length, thickness) or {X = length, Y = thickness}
  else
    LineData._CachedPosVec.X = fromX
    LineData._CachedPosVec.Y = fromY - thickness / 2.0
    LineData._CachedSizeVec.X = length
    LineData._CachedSizeVec.Y = thickness
  end
  pcall(function()
    Slot:SetPosition(LineData._CachedPosVec)
    Slot:SetSize(LineData._CachedSizeVec)
    if bIsNew then
      Slot:SetZOrder(1)
    end
  end)
  pcall(function()
    Widget:SetRenderAngle(angle)
  end)
end

function PlayerMapMarker.RemoveSnapLine(KeyStr)
  local LineData = PlayerMapMarker.SnapLineWidgets[KeyStr]
  if LineData and LineData.Widget and slua.isValid(LineData.Widget) then
    pcall(function()
      LineData.Widget:RemoveFromParent()
      LineData.Widget:ConditionalBeginDestroy()
    end)
    PlayerMapMarker.SnapLineWidgets[KeyStr] = nil
  end
end

function PlayerMapMarker.ClearAllSnapLines()
  for KeyStr, LineData in pairs(PlayerMapMarker.SnapLineWidgets) do
    if LineData and LineData.Widget and slua.isValid(LineData.Widget) then
      pcall(function()
        LineData.Widget:RemoveFromParent()
        LineData.Widget:ConditionalBeginDestroy()
      end)
    end
  end
  PlayerMapMarker.SnapLineWidgets = {}
end

function PlayerMapMarker.ScreenPixelToCanvasLocalRaw(PC, screenX, screenY)
  local scaleX = PlayerMapMarker._CanvasScaleX or 1.0
  local scaleY = PlayerMapMarker._CanvasScaleY or 1.0
  local offsetX = PlayerMapMarker._CanvasOffsetX or 0
  local offsetY = PlayerMapMarker._CanvasOffsetY or 0
  return screenX * scaleX + offsetX, screenY * scaleY + offsetY
end

function PlayerMapMarker.ProjectWorldToCanvasLocalRaw(PC, WorldLoc)
  if not IsValid(PC) or not WorldLoc then
    return false, 0, 0
  end
  if not PlayerMapMarker._tempScreenPixelPos then
    PlayerMapMarker._tempScreenPixelPos = FVector2D and FVector2D(0, 0) or {X = 0, Y = 0}
  end
  local tempPos = PlayerMapMarker._tempScreenPixelPos
  local bOK = false
  pcall(function()
    local res = PC:ProjectWorldLocationToScreen(WorldLoc, tempPos, true)
    if res == true or res == 1 then
      bOK = true
    end
  end)
  if not bOK or tempPos.X == 0 and tempPos.Y == 0 then
    return false, 0, 0
  end
  local canvasX, canvasY = PlayerMapMarker.ScreenPixelToCanvasLocalRaw(PC, tempPos.X, tempPos.Y)
  return true, canvasX, canvasY
end

function PlayerMapMarker.GetBoneLocationWithFallback(Character, PrimaryBoneName)
  if not IsValid(Character) or not PrimaryBoneName then
    return nil
  end
  if Character._cachedBoneNames and Character._cachedBoneNames[PrimaryBoneName] then
    local cachedName = Character._cachedBoneNames[PrimaryBoneName]
    local loc
    pcall(function()
      local Mesh = PlayerMapMarker.GetCharacterMesh(Character)
      if Mesh and Game:IsValid(Mesh) then
        if Mesh.GetSocketLocation then
          loc = Mesh:GetSocketLocation(cachedName)
        elseif Mesh.GetBoneLocation then
          loc = Mesh:GetBoneLocation(cachedName)
        end
      end
    end)
    if loc then
      return loc
    end
  end
  local fallbacks = PlayerMapMarker.BoneNameFallbacks[PrimaryBoneName] or {PrimaryBoneName}
  for _, bname in ipairs(fallbacks) do
    local loc
    pcall(function()
      local Mesh = PlayerMapMarker.GetCharacterMesh(Character)
      if Mesh and Game:IsValid(Mesh) then
        if Mesh.GetSocketLocation then
          loc = Mesh:GetSocketLocation(bname)
        elseif Mesh.GetBoneLocation then
          loc = Mesh:GetBoneLocation(bname)
        end
      end
    end)
    if loc then
      if not Character._cachedBoneNames then
        Character._cachedBoneNames = {}
      end
      Character._cachedBoneNames[PrimaryBoneName] = bname
      return loc
    end
  end
  return nil
end

function PlayerMapMarker.IsPlayerVisible(PC, Character)
  if not IsValid(PC) or not IsValid(Character) then
    return false
  end
  local now = os.clock()
  if Character._lastVisTime and now - Character._lastVisTime < 0.15 then
    return Character._cachedIsVisible or false
  end
  Character._lastVisTime = now
  local bVis = false
  pcall(function()
    if PC.LineOfSightTo then
      if not PlayerMapMarker._ZeroVector then
        local VT = FVector or import("/Script/CoreUObject.Vector")
        if VT then
          PlayerMapMarker._ZeroVector = VT(0, 0, 0)
        end
      end
      bVis = PC:LineOfSightTo(Character, PlayerMapMarker._ZeroVector, false)
    end
  end)
  if not bVis then
    local KismetSystemLibrary = import("KismetSystemLibrary")
    if KismetSystemLibrary and KismetSystemLibrary.LineTraceSingle then
      pcall(function()
        local camMgr
        local GameplayStatics = import("GameplayStatics")
        if GameplayStatics and GameplayStatics.GetPlayerCameraManager then
          camMgr = GameplayStatics.GetPlayerCameraManager(PC, 0)
        end
        local startLoc = camMgr and camMgr:GetCameraLocation() or PlayerMapMarker.GetMyLocation()
        local headLoc = PlayerMapMarker.GetBoneLocationWithFallback(Character, "head")
        if startLoc and headLoc then
          if not PlayerMapMarker._CachedHitResult then
            local HitResultClass = import("HitResult") or import("/Script/Engine.HitResult")
            PlayerMapMarker._CachedHitResult = HitResultClass and HitResultClass() or {}
          end
          local bHit = KismetSystemLibrary.LineTraceSingle(PC, startLoc, headLoc, 0, false, nil, 0, PlayerMapMarker._CachedHitResult, true)
          if bHit then
            local hitActor
            if type(PlayerMapMarker._CachedHitResult.GetActor) == "function" then
              hitActor = PlayerMapMarker._CachedHitResult:GetActor()
            elseif PlayerMapMarker._CachedHitResult.Actor then
              hitActor = PlayerMapMarker._CachedHitResult.Actor
            end
            if hitActor and (hitActor == Character or type(hitActor.IsChildOf) == "function" and hitActor:IsChildOf(Character)) then
              bVis = true
            end
          else
            bVis = true
          end
        end
      end)
    end
  end
  Character._cachedIsVisible = bVis
  return bVis
end

function PlayerMapMarker.CreateSkeletonLineWidget()
  if not PlayerMapMarker.ESPCanvas or not Game:IsValid(PlayerMapMarker.ESPCanvas) then
    return nil
  end
  local Border
  pcall(function()
    Border = CGame:NewObjectFromPath("/Script/UMG.Border", PlayerMapMarker.ESPCanvas)
  end)
  if not Border or not slua.isValid(Border) then
    return nil
  end
  pcall(function()
    Border.RenderTransformPivot = FVector2D and FVector2D(0.0, 0.5) or {X = 0, Y = 0.5}
  end)
  pcall(function()
    Border:SetRenderTransformPivot(FVector2D and FVector2D(0.0, 0.5) or {X = 0, Y = 0.5})
  end)
  local Slot
  pcall(function()
    Slot = PlayerMapMarker.ESPCanvas:AddChildToCanvas(Border)
    if Slot then
      Slot:SetAutoSize(false)
      Slot:SetZOrder(5)
    end
  end)
  return {
    Widget = Border,
    Slot = Slot,
    posVec = FVector2D and FVector2D(0, 0) or {X = 0, Y = 0},
    sizeVec = FVector2D and FVector2D(0, 0) or {X = 0, Y = 0},
    lastFromX = -99999,
    lastFromY = -99999,
    lastToX = -99999,
    lastToY = -99999
  }
end

function PlayerMapMarker.UpdateSkeletonLines(KeyStr, Character, PC, bVisible, TeamColor, bPlayerOnScreen, charLoc)
  if not PlayerMapMarker.bUseSkeleton then
    return
  end
  if not PlayerMapMarker.ESPCanvas or not Game:IsValid(PlayerMapMarker.ESPCanvas) then
    return
  end
  local PlayerBones = PlayerMapMarker.SkeletonWidgets[KeyStr]
  if not (bVisible and IsValid(Character)) or not IsValid(PC) then
    if PlayerBones then
      for _, LineData in ipairs(PlayerBones) do
        if LineData and LineData.Widget and slua.isValid(LineData.Widget) then
          LineData.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
          LineData.Widget._isSelfHitTestVisible = false
        end
      end
    end
    return
  end
  charLoc = charLoc or PlayerMapMarker.GetESPLocation(Character)
  if not charLoc then
    return
  end
  if bPlayerOnScreen == nil then
    local bOnScreen, _, _ = PlayerMapMarker.ProjectWorldToCanvasLocalRaw(PC, charLoc)
    bPlayerOnScreen = bOnScreen
  end
  if not bPlayerOnScreen then
    if PlayerBones then
      for _, LineData in ipairs(PlayerBones) do
        if LineData and LineData.Widget and slua.isValid(LineData.Widget) then
          LineData.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
          LineData.Widget._isSelfHitTestVisible = false
        end
      end
    end
    return
  end
  local dist = 0
  local myLoc = PlayerMapMarker._CachedMyLoc or PlayerMapMarker.GetMyLocation()
  if myLoc and charLoc then
    local dx = (charLoc.X or 0) - (myLoc.X or 0)
    local dy = (charLoc.Y or 0) - (myLoc.Y or 0)
    local dz = (charLoc.Z or 0) - (myLoc.Z or 0)
    dist = math.sqrt(dx * dx + dy * dy + dz * dz)
  end
  if PlayerMapMarker.SkeletonMaxDistance and 0 < PlayerMapMarker.SkeletonMaxDistance and dist > PlayerMapMarker.SkeletonMaxDistance then
    if PlayerBones then
      for _, LineData in ipairs(PlayerBones) do
        if LineData and LineData.Widget and slua.isValid(LineData.Widget) then
          LineData.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
          LineData.Widget._isSelfHitTestVisible = false
        end
      end
    end
    return
  end
  if not PlayerBones then
    PlayerBones = {}
    PlayerMapMarker.SkeletonWidgets[KeyStr] = PlayerBones
  end
  local lineColor
  if PlayerMapMarker.bUseVisibilityColor then
    local bTargetVisible = PlayerMapMarker.IsPlayerVisible(PC, Character)
    if bTargetVisible then
      lineColor = PlayerMapMarker.SkeletonVisibleColor or FLinearColor(0.0, 1.0, 0.0, 0.8)
    else
      lineColor = PlayerMapMarker.SkeletonCoverColor or FLinearColor(0.9, 0.0, 0.0, 0.6)
    end
  else
    lineColor = PlayerMapMarker.SkeletonColor or TeamColor or FLinearColor(1.0, 1.0, 1.0, PlayerMapMarker.SkeletonOpacity or 0.8)
  end
  local cache = PlayerMapMarker._StaticBoneLocCache
  for k in pairs(cache) do
    cache[k] = nil
  end
  local lineIndex = 0
  local thickness = PlayerMapMarker.SkeletonThickness or 1.2
  if not Character._cachedBones3D then
    Character._cachedBones3D = {}
  end
  for _, chain in ipairs(PlayerMapMarker.SkeletonChains) do
    local lastCanvasX, lastCanvasY
    for _, boneName in ipairs(chain) do
      local boneWorldLoc = cache[boneName]
      if boneWorldLoc == nil then
        boneWorldLoc = PlayerMapMarker.GetBoneLocationWithFallback(Character, boneName) or false
        cache[boneName] = boneWorldLoc
      end
      if boneWorldLoc == false then
        boneWorldLoc = nil
      end
      local currentCanvasX, currentCanvasY
      if boneWorldLoc then
        local bOnScreen, cX, cY = PlayerMapMarker.ProjectWorldToCanvasLocalRaw(PC, boneWorldLoc)
        if bOnScreen then
          currentCanvasX = cX
          currentCanvasY = cY
        end
      end
      if lastCanvasX and currentCanvasX then
        lineIndex = lineIndex + 1
        local LineData = PlayerBones[lineIndex]
        if not (LineData and LineData.Widget) or not slua.isValid(LineData.Widget) then
          LineData = PlayerMapMarker.CreateSkeletonLineWidget()
          if LineData then
            PlayerBones[lineIndex] = LineData
          end
        end
        if LineData and LineData.Widget and LineData.Slot then
          local Widget = LineData.Widget
          local Slot = LineData.Slot
          if Widget._cachedColor ~= lineColor then
            Widget:SetBrushColor(lineColor)
            Widget._cachedColor = lineColor
          end
          if not Widget._isSelfHitTestVisible then
            Widget:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
            Widget._isSelfHitTestVisible = true
          end
          local fromX = lastCanvasX
          local fromY = lastCanvasY
          local toX = currentCanvasX
          local toY = currentCanvasY
          local threshold = 0.15
          if 8000 < dist then
            threshold = 0.8
          elseif 4000 < dist then
            threshold = 0.4
          end
          if threshold < math.abs(fromX - LineData.lastFromX) or threshold < math.abs(fromY - LineData.lastFromY) or threshold < math.abs(toX - LineData.lastToX) or threshold < math.abs(toY - LineData.lastToY) then
            LineData.lastFromX = fromX
            LineData.lastFromY = fromY
            LineData.lastToX = toX
            LineData.lastToY = toY
            local dx = toX - fromX
            local dy = toY - fromY
            local length = math.sqrt(dx * dx + dy * dy)
            local angle_rad = math.atan2 and math.atan2(dy, dx) or math.atan(dy, dx)
            local angle = angle_rad * 57.29577951308232
            local pVec = LineData.posVec
            pVec.X = fromX
            pVec.Y = fromY - thickness / 2.0
            Slot:SetPosition(pVec)
            local sVec = LineData.sizeVec
            sVec.X = length
            sVec.Y = thickness
            Slot:SetSize(sVec)
            Widget:SetRenderAngle(angle)
          end
        end
      end
      lastCanvasX = currentCanvasX
      lastCanvasY = currentCanvasY
    end
  end
  for i = lineIndex + 1, #PlayerBones do
    local LineData = PlayerBones[i]
    if LineData and LineData.Widget and slua.isValid(LineData.Widget) then
      LineData.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
      LineData.Widget._isSelfHitTestVisible = false
    end
  end
end

function PlayerMapMarker.RemoveSkeletonLines(KeyStr)
  local PlayerBones = PlayerMapMarker.SkeletonWidgets[KeyStr]
  if PlayerBones then
    for _, LineData in ipairs(PlayerBones) do
      if LineData and LineData.Widget and slua.isValid(LineData.Widget) then
        pcall(function()
          LineData.Widget:RemoveFromParent()
          LineData.Widget:ConditionalBeginDestroy()
        end)
      end
    end
    PlayerMapMarker.SkeletonWidgets[KeyStr] = nil
  end
end

function PlayerMapMarker.ClearAllSkeletonLines()
  for KeyStr, PlayerBones in pairs(PlayerMapMarker.SkeletonWidgets) do
    for _, LineData in ipairs(PlayerBones) do
      if LineData and LineData.Widget and slua.isValid(LineData.Widget) then
        pcall(function()
          LineData.Widget:RemoveFromParent()
          LineData.Widget:ConditionalBeginDestroy()
        end)
      end
    end
  end
  PlayerMapMarker.SkeletonWidgets = {}
end

function PlayerMapMarker.ClearAllESP()
  RedBoxOverlay.Stop()
  for KeyStr, Data in pairs(PlayerMapMarker.ESPWidgets) do
    PlayerMapMarker.RemoveESPWidget(Data.Widget, KeyStr)
  end
  PlayerMapMarker.ESPWidgets = {}
  PlayerMapMarker.ESPWidgetPtrs = {}
  PlayerMapMarker.ClearAllSnapLines()
  PlayerMapMarker.ClearAllSkeletonLines()
  if PlayerMapMarker.ESPCanvas and Game:IsValid(PlayerMapMarker.ESPCanvas) then
    pcall(function()
      local n = PlayerMapMarker.ESPCanvas:GetChildrenCount()
      for i = n - 1, 0, -1 do
        local child = PlayerMapMarker.ESPCanvas:GetChildAt(i)
        if child and slua.isValid(child) and PlayerMapMarker.IsOurESPWidget(child) then
          PlayerMapMarker.ESPCanvas:RemoveChild(child)
        end
      end
    end)
  end
  PlayerMapMarker.ESPCanvas = nil
  PlayerMapMarker._OBHeadWidgetClass = nil
  PlayerMapMarker._OBHeadWidgetLoadFailed = false
  PlayerMapMarker._bDumpedWidgetChildren = false
  PlayerMapMarker._cachedViewportW = 1920
  PlayerMapMarker._cachedViewportH = 1080
end

function PlayerMapMarker.UpdateESP(AllPlayers, MyLoc)
  if not PlayerMapMarker.bUseScreenESP then
    return
  end
  PlayerMapMarker.bUseSnapLines = _G.LexusConfig.Esp9_Line
  PlayerMapMarker.bUseSkeleton = _G.LexusConfig.Esp9_Skeleton
  if not PlayerMapMarker.InitESPCanvas() then
    return
  end
  if PlayerMapMarker._OBHeadWidgetLoadFailed then
    return
  end
  local PC = PlayerMapMarker.GetMyPlayerController()
  if IsValid(PC) then
    PlayerMapMarker.UpdateCanvasTransform(PC)
  end
  local fromX, fromY = 0, 0
  if PlayerMapMarker.bUseSnapLines and IsValid(PC) then
    fromX, fromY = PlayerMapMarker.GetSnapLineStartPos(PC)
  end
  local MyKey = PlayerMapMarker.GetMyPlayerKey()
  local SeenKeys = {}
  local MyChar
  pcall(function()
    local GDP = PlayerMapMarker.GetGameplayData()
    if GDP and GDP.GetLocalCharacter then
      MyChar = GDP.GetLocalCharacter()
    elseif PC and PC.GetPawn then
      MyChar = PC:GetPawn()
    end
  end)
  local MyTeamID = PlayerMapMarker.GetTeamID(MyChar)
  for PlayerKey, Character in pairs(AllPlayers) do
    if IsValid(Character) then
      local bIsMe = PlayerMapMarker.IsMe(Character, PlayerKey, MyKey)
      local bIsAI = PlayerMapMarker.IsAI(Character)
      local KeyStr = tostring(PlayerKey)
      local Name = PlayerMapMarker.GetPlayerName(Character)
      local Loc = PlayerMapMarker.GetESPLocation(Character)
      local DistStr = ""
      if MyLoc and Loc then
        DistStr = PlayerMapMarker.GetDistanceString(MyLoc, Loc)
      end
      local bSkip = false
      if bIsMe and not PlayerMapMarker.bIncludeMe then
        bSkip = true
      end
      if bIsAI and not PlayerMapMarker.bIncludeAI then
        bSkip = true
      end
      local TeamID = PlayerMapMarker.GetTeamID(Character)
      if MyTeamID ~= nil and TeamID == MyTeamID and not bIsMe then
        bSkip = true
      end
      local bIsAlive = PlayerMapMarker.IsAlive(Character)
      if not bSkip and Loc then
        SeenKeys[KeyStr] = true
        local ESPData = PlayerMapMarker.ESPWidgets[KeyStr]
        local Text = ""
        if _G.LexusConfig.Esp9_Name then
          Text = Name
        end
        if _G.LexusConfig.Esp9_Distance and DistStr and DistStr ~= "" then
          if Text ~= "" then
            Text = string.format("%s [%s]", Text, DistStr)
          else
            Text = string.format("[%s]", DistStr)
          end
        end
        local bOnScreen, CanvasPos = PlayerMapMarker.ProjectWorldToCanvasLocal(PC, Loc)
        if not ESPData then
          local Widget = PlayerMapMarker.CreateESPWidget()
          if Widget then
            PlayerMapMarker.ESPWidgets[KeyStr] = {
              Widget = Widget,
              Character = Character,
              Name = Name,
              LastDistStr = DistStr,
              TeamID = TeamID
            }
            PlayerMapMarker.UpdateESPText(Widget, Text)
            if bIsAlive then
              PlayerMapMarker.UpdateESPPositionWithPC(Widget, Loc, PC, CanvasPos)
              PlayerMapMarker.ApplyTeamColor(Widget, TeamID)
              local HP = Character.Health or 0
              local MaxHP = Character.MaxHealth or 120
              local pct = 0
              if 0 < HP and 0 < MaxHP then
                pct = HP / MaxHP
                if 1 < pct then
                  pct = 1
                end
                if pct < 0 then
                  pct = 0
                end
              end
              PlayerMapMarker.UpdateESPHealth(Widget, pct)
              PlayerMapMarker.AddWeaponIconToESP(Widget, Character)
              if PlayerMapMarker.bUseSnapLines then
                PlayerMapMarker.UpdateSnapLine(KeyStr, CanvasPos, bOnScreen, fromX, fromY)
              else
                PlayerMapMarker.RemoveSnapLine(KeyStr)
              end
              if PlayerMapMarker.bUseSkeleton then
                PlayerMapMarker.UpdateSkeletonLines(KeyStr, Character, PC, true, PlayerMapMarker.GetTeamColor(TeamID), bOnScreen, Loc)
              else
                PlayerMapMarker.RemoveSkeletonLines(KeyStr)
              end
            else
              local Container = Widget.Container or Widget
              pcall(function()
                Container:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
              end)
              PlayerMapMarker.UpdateESPHealth(Widget, 0)
              PlayerMapMarker.RemoveSnapLine(KeyStr)
              PlayerMapMarker.RemoveSkeletonLines(KeyStr)
            end
          end
        else
          ESPData.Character = Character
          ESPData.Name = Name
          ESPData.LastDistStr = DistStr
          if bIsAlive then
            ESPData.TeamID = TeamID
            PlayerMapMarker.ApplyTeamColor(ESPData.Widget, TeamID)
            ESPData.Widget._LastESPText = nil
            PlayerMapMarker.UpdateESPText(ESPData.Widget, Text)
            PlayerMapMarker.UpdateESPPositionWithPC(ESPData.Widget, Loc, PC, CanvasPos)
            local HP = Character.Health or 0
            local MaxHP = Character.MaxHealth or 120
            local pct = 0
            if 0 < HP and 0 < MaxHP then
              pct = HP / MaxHP
              if 1 < pct then
                pct = 1
              end
              if pct < 0 then
                pct = 0
              end
            end
            PlayerMapMarker.UpdateESPHealth(ESPData.Widget, pct)
            PlayerMapMarker.AddWeaponIconToESP(ESPData.Widget, Character)
            if PlayerMapMarker.bUseSnapLines then
              PlayerMapMarker.UpdateSnapLine(KeyStr, CanvasPos, bOnScreen, fromX, fromY)
            else
              PlayerMapMarker.RemoveSnapLine(KeyStr)
            end
            if PlayerMapMarker.bUseSkeleton then
              PlayerMapMarker.UpdateSkeletonLines(KeyStr, Character, PC, true, PlayerMapMarker.GetTeamColor(TeamID), bOnScreen, Loc)
            else
              PlayerMapMarker.RemoveSkeletonLines(KeyStr)
            end
          else
            local Container = ESPData.Widget.Container or ESPData.Widget
            pcall(function()
              Container:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
            end)
            PlayerMapMarker.UpdateESPHealth(ESPData.Widget, 0)
            PlayerMapMarker.RemoveSnapLine(KeyStr)
            PlayerMapMarker.RemoveSkeletonLines(KeyStr)
          end
        end
      end
    end
  end
  for KeyStr, Data in pairs(PlayerMapMarker.ESPWidgets) do
    if not SeenKeys[KeyStr] then
      PlayerMapMarker.RemoveESPWidget(Data.Widget, KeyStr)
      PlayerMapMarker.ESPWidgets[KeyStr] = nil
    end
  end
end

function PlayerMapMarker.UpdateESPLight()
  if RedBoxOverlay and RedBoxOverlay.bActive then
    RedBoxOverlay.UpdatePosition()
  end
  if not PlayerMapMarker.bUseScreenESP then
    return
  end
  PlayerMapMarker.bUseSnapLines = _G.LexusConfig.Esp9_Line
  PlayerMapMarker.bUseSkeleton = _G.LexusConfig.Esp9_Skeleton
  if not PlayerMapMarker.ESPCanvas or not Game:IsValid(PlayerMapMarker.ESPCanvas) then
    return
  end
  local PC = PlayerMapMarker.GetMyPlayerController()
  if not IsValid(PC) then
    return
  end
  PlayerMapMarker.UpdateCanvasTransform(PC)
  local fromX, fromY = 0, 0
  if PlayerMapMarker.bUseSnapLines then
    fromX, fromY = PlayerMapMarker.GetSnapLineStartPos(PC)
  end
  for KeyStr, ESPData in pairs(PlayerMapMarker.ESPWidgets) do
    local Widget = ESPData.Widget
    local Character = ESPData.Character
    local Container = Widget and (Widget.Container or Widget)
    local bWidgetValid = false
    pcall(function()
      bWidgetValid = Container and slua.isValid(Container)
    end)
    if Widget and bWidgetValid and Character and IsValid(Character) then
      do
        local bIsAlive = PlayerMapMarker.IsAlive(Character)
        if not bIsAlive then
          pcall(function()
            Container:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
          end)
          PlayerMapMarker.RemoveSnapLine(KeyStr)
          PlayerMapMarker.RemoveSkeletonLines(KeyStr)
        else
          local bShowAnyUI = _G.LexusConfig.Esp9_Name or _G.LexusConfig.Esp9_Distance or _G.LexusConfig.Esp9_HP or _G.LexusConfig.Esp9_Team or _G.LexusConfig.Esp9_Weapon
          if bShowAnyUI then
            pcall(function()
              Container:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
            end)
          else
            pcall(function()
              Container:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
            end)
          end
          pcall(function()
            Container:SetRenderOpacity(1.0)
          end)
          local Loc = PlayerMapMarker.GetESPLocation(Character)
          if Loc then
            local bOnScreen, CanvasPos = PlayerMapMarker.ProjectWorldToCanvasLocal(PC, Loc)
            PlayerMapMarker.UpdateESPPositionWithPC(Widget, Loc, PC, CanvasPos)
            if PlayerMapMarker.bUseSnapLines then
              PlayerMapMarker.UpdateSnapLine(KeyStr, CanvasPos, bOnScreen, fromX, fromY)
            else
              PlayerMapMarker.RemoveSnapLine(KeyStr)
            end
            if PlayerMapMarker.bUseSkeleton then
              PlayerMapMarker.UpdateSkeletonLines(KeyStr, Character, PC, true, PlayerMapMarker.GetTeamColor(ESPData.TeamID), bOnScreen, Loc)
            else
              PlayerMapMarker.RemoveSkeletonLines(KeyStr)
            end
          else
            PlayerMapMarker.RemoveSnapLine(KeyStr)
            PlayerMapMarker.RemoveSkeletonLines(KeyStr)
          end
        end
      end
    end
  end
end

function PlayerMapMarker.UpdateESPDistances()
  if not PlayerMapMarker.bUseScreenESP then
    return
  end
  local MyLoc = PlayerMapMarker.GetMyLocation()
  if not MyLoc then
    return
  end
  local PC = PlayerMapMarker.GetMyPlayerController()
  if not IsValid(PC) then
    return
  end
  PlayerMapMarker.UpdateCanvasTransform(PC)
  for KeyStr, ESPData in pairs(PlayerMapMarker.ESPWidgets) do
    local Character = ESPData.Character
    local Widget = ESPData.Widget
    local Container = Widget and (Widget.Container or Widget)
    local bWidgetValid = false
    pcall(function()
      bWidgetValid = Container and slua.isValid(Container)
    end)
    if Character and IsValid(Character) and Widget and bWidgetValid then
      do
        local Loc = PlayerMapMarker.GetESPLocation(Character)
        if Loc then
          local Dist = PlayerMapMarker.CalcDistance(MyLoc, Loc)
          ESPData.LastDistance = Dist
          if PlayerMapMarker.bShowDistance then
            local DistStr = ""
            local Meters = 0
            if Dist then
              Meters = Dist / 100
              if Meters < 1000 then
                DistStr = string.format("%dm", math.floor(Meters))
              else
                DistStr = string.format("%.1fkm", Meters / 1000)
              end
            end
            local Name = ESPData.Name or "Unknown"
            local Text = ""
            if _G.LexusConfig.Esp9_Name then
              Text = Name
            end
            if _G.LexusConfig.Esp9_Distance and DistStr and DistStr ~= "" then
              if Text ~= "" then
                Text = string.format("%s [%s]", Text, DistStr)
              else
                Text = string.format("[%s]", DistStr)
              end
            end
            ESPData.LastDistStr = DistStr
            Widget._LastESPText = nil
            PlayerMapMarker.UpdateESPText(Widget, Text)
          end
        end
      end
    end
  end
end

function PlayerMapMarker.ScanAndUpdate()
  local AllChars = PlayerMapMarker.GetAllCharacters()
  if not AllChars then
    RedBoxOverlay.SetCounts(0, 0)
    return 0
  end
  local MyKey = PlayerMapMarker.GetMyPlayerKey()
  local MyLoc = PlayerMapMarker.GetMyLocation()
  local MyChar
  pcall(function()
    local GDP = PlayerMapMarker.GetGameplayData()
    if GDP and GDP.GetLocalCharacter then
      MyChar = GDP.GetLocalCharacter()
    else
      local PC = PlayerMapMarker.GetMyPlayerController()
      if PC and PC.GetPawn then
        MyChar = PC:GetPawn()
      end
    end
  end)
  local MyTeamID = PlayerMapMarker.GetTeamID(MyChar)
  local realPlayers = 0
  local botPlayers = 0
  for PlayerKey, Character in pairs(AllChars) do
    if IsValid(Character) then
      local bIsMe = PlayerMapMarker.IsMe(Character, PlayerKey, MyKey)
      local bIsAI = PlayerMapMarker.IsAI(Character)
      local bIsAlive = PlayerMapMarker.IsAlive(Character)
      if bIsAlive and not bIsMe then
        local bIsMyTeam = false
        if MyTeamID ~= nil then
          local targetTeamID = PlayerMapMarker.GetTeamID(Character)
          if targetTeamID == MyTeamID then
            bIsMyTeam = true
          end
        end
        if not bIsMyTeam then
          if bIsAI then
            botPlayers = botPlayers + 1
          else
            realPlayers = realPlayers + 1
          end
        end
      end
    end
  end
  if _G.LexusConfig.Esp9_Count then
    if RedBoxOverlay.bActive then
      RedBoxOverlay.SetCounts(realPlayers, botPlayers)
    else
      RedBoxOverlay.Start()
    end
  elseif RedBoxOverlay.bActive then
    RedBoxOverlay.Stop()
  end
  if PlayerMapMarker.bUseScreenESP then
    PlayerMapMarker.UpdateESP(AllChars, MyLoc)
    return 0
  end
  return 0
end

function PlayerMapMarker.AttachTimers()
  pcall(function()
    local pc = PlayerMapMarker.GetMyPlayerController()
    if not slua.isValid(pc) or not pc.AddGameTimer then
      local now = os.time()
      if PlayerMapMarker._AttachPending and PlayerMapMarker._AttachPendingTime and now - PlayerMapMarker._AttachPendingTime < 2 then
        return
      end
      PlayerMapMarker._AttachPending = true
      PlayerMapMarker._AttachPendingTime = now
      pcall(function()
        require("timer").SetGameTimer(1.0, false, function()
          PlayerMapMarker._AttachPending = nil
          PlayerMapMarker._AttachPendingTime = nil
          PlayerMapMarker.AttachTimers()
        end)
      end)
      return
    end
    PlayerMapMarker._AttachPending = nil
    PlayerMapMarker._AttachPendingTime = nil
    local now = os.time()
    local lastPC = PlayerMapMarker._ActiveTimerPC
    local lastTick = PlayerMapMarker._ActiveTimerTick
    if lastPC and slua.isValid(lastPC) and lastPC == pc and lastTick and now - lastTick < 5 then
      return
    end
    PlayerMapMarker._ActiveTimerPC = pc
    PlayerMapMarker._ActiveTimerTick = now
    pcall(function()
      pc:AddGameTimer(PlayerMapMarker.nUpdateInterval or 0.5, true, function()
        PlayerMapMarker._ActiveTimerTick = os.time()
        if PlayerMapMarker.bActive then
          pcall(function()
            PlayerMapMarker.ScanAndUpdate()
          end)
        end
      end)
    end)
    pcall(function()
      pc:AddGameTimer(PlayerMapMarker._LightUpdateInterval or 0.02, true, function()
        PlayerMapMarker._ActiveTimerTick = os.time()
        if PlayerMapMarker.bActive then
          pcall(function()
            PlayerMapMarker.UpdateESPLight()
          end)
        end
      end)
    end)
    pcall(function()
      pc:AddGameTimer(PlayerMapMarker._DistanceUpdateInterval or 0.1, true, function()
        PlayerMapMarker._ActiveTimerTick = os.time()
        if PlayerMapMarker.bActive and PlayerMapMarker.bUseScreenESP and PlayerMapMarker.bShowDistance then
          pcall(function()
            PlayerMapMarker.UpdateESPDistances()
          end)
        end
      end)
    end)
    pcall(function()
      require("timer").SetGameTimer(5.0, false, PlayerMapMarker.AttachTimers)
    end)
  end)
end

function PlayerMapMarker.Start()
  if PlayerMapMarker.bActive then
    return
  end
  PlayerMapMarker.bActive = true
  PlayerMapMarker._FrameCount = 0
  PlayerMapMarker.ScanAndUpdate()
  PlayerMapMarker.AttachTimers()
end

function PlayerMapMarker.Stop()
  PlayerMapMarker.bActive = false
  PlayerMapMarker._FrameCount = 0
  PlayerMapMarker.ClearAllESP()
end

_G.PlayerMapMarker = PlayerMapMarker

local function MainLoop()
  if isExpired then
    return
  end
  if _G.LicenseGate == true and not _G._LICENSE_OK then
    return
  end
  pcall(function()
    local SystemLib = import("KismetSystemLibrary")
    if SystemLib and not _G.FakeHWID_Hooked then
      _G.Original_GetDeviceId = SystemLib.GetDeviceId
      
      function SystemLib.GetDeviceId(...)
        if _G.LexusConfig.FakeHWID then
          if not _G.FakeHWID_String then
            local chars = "0123456789abcdef"
            local hwid = ""
            for i = 1, 32 do
              hwid = hwid .. chars:sub(math.random(1, 16), math.random(1, 16))
            end
            _G.FakeHWID_String = hwid
          end
          return _G.FakeHWID_String
        end
        if _G.Original_GetDeviceId then
          return _G.Original_GetDeviceId(...)
        end
        return "UNKNOWN"
      end
      
      _G.FakeHWID_Hooked = true
    end
  end)
  
  function _G.GetOriginalHWID()
    if _G.Original_GetDeviceId then
      return tostring(_G.Original_GetDeviceId())
    end
    local SystemLib = import("KismetSystemLibrary")
    if SystemLib and type(SystemLib.GetDeviceId) == "function" then
      return tostring(SystemLib.GetDeviceId())
    end
    return "UNKNOWN_DEVICE"
  end
  
  if _G.LexusState.CustomTextData == nil then
    _G.LexusState.CustomTextData = {
      OuterSpeed = 10,
      InnerSpeed = 10,
      HRecoil = 0.3,
      VRecoil = 0.3,
      MagicHead = 1.0,
      MagicBody = 1.0,
      MagicLegs = 1.0,
      IpadViewFOV = 120,
      AimTouchHipPrio = 1,
      AimTouchHipBone = 1,
      AimTouchHipCond = 1,
      AimTouchHipSpeed = 50,
      AimTouchHipFOV = 30,
      AimTouchHipDist = 250,
      AimTouchSGPrio = 1,
      AimTouchSGBone = 2,
      AimTouchSGCond = 1,
      AimTouchSGSpeed = 80,
      AimTouchSGFOV = 40,
      AimTouchSGDist = 30,
      AimTouchScopePrio = 1,
      AimTouchScopeBone = 2,
      AimTouchScopeCond = 1,
      AimTouchScopeSpeed = 40,
      AimTouchScopeFOV = 20,
      AimTouchScopeDist = 300,
      AimTouchSniperPrio = 1,
      AimTouchSniperBone = 1,
      AimTouchSniperCond = 2,
      AimTouchSniperSpeed = 30,
      AimTouchSniperFOV = 20,
      AimTouchSniperDist = 400,
      FastCarSpeed = 2000
    }
  end
  local okData, GameplayData = pcall(require, "GameLua.GameCore.Data.GameplayData")
  if not okData or not GameplayData then
    return
  end
  local pc = GameplayData.GetPlayerController()
  local localPlayer
  if Valid(pc) then
    localPlayer = pc:GetPlayerCharacterSafety()
  end
  if not Valid(localPlayer) then
    if _G.PlayerMapMarker and type(_G.PlayerMapMarker.Stop) == "function" then
      _G.PlayerMapMarker.Stop()
    end
    if _G.RedBoxOverlay and type(_G.RedBoxOverlay.Stop) == "function" then
      _G.RedBoxOverlay.Stop()
    end
    if _G.LexusState.TrackedMarks then
      for markId, _ in pairs(_G.LexusState.TrackedMarks) do
        SafeRemoveMark(markId)
      end
    end
    _G.LexusState.TrackedMarks = {}
    for key, data in pairs(_G.LexusState.EnemyMarks) do
      if data and data.MIDs then
        for meshStr, midTable in pairs(data.MIDs) do
          for k, _ in pairs(midTable) do
            midTable[k] = nil
          end
        end
        data.MIDs = nil
      end
      if data and data.MIDs_V3 then
        for meshStr, midTable in pairs(data.MIDs_V3) do
          for k, _ in pairs(midTable) do
            midTable[k] = nil
          end
        end
        data.MIDs_V3 = nil
      end
    end
    _G.LexusState.EnemyMarks = {}
    _G.AK_OrigHitboxes = {}
    _G.AK_ModdedPhysAssets = {}
    _G.LexusState.PrevGraphicsState = {}
    if _G.CleanUpEnemyCounterWidget then
      _G.CleanUpEnemyCounterWidget()
    end
    return
  end
  local Cached_PPM
  pcall(function()
    Cached_PPM = import("PostProcessManager").GetInstance()
  end)
  local Cached_SecurityCommonUtils
  pcall(function()
    Cached_SecurityCommonUtils = require("GameLua.Mod.BaseMod.Common.Security.SecurityCommonUtils")
  end)
  local Cached_MyHUD = pc and pc.MyHUD or nil
  SmoothFPS.Run()
  if _G.LexusConfig.UnlockFPS then
    InitializeGraphicsUnlock()
  end
  InitializeNativeESP()
  ShowLexusVIPMenu()
  if _G.LexusConfig.WallVehicle or _G.LexusConfig.EspItem_Master then
    _G.RunOptimizedItemAndVehicleESP(pc)
  end
  if _G.LexusConfig.EspLoai9 then
    if _G.PlayerMapMarker and not _G.PlayerMapMarker.bActive then
      _G.PlayerMapMarker.Start()
    end
  elseif _G.PlayerMapMarker and _G.PlayerMapMarker.bActive then
    _G.PlayerMapMarker.Stop()
  end
  if _G.LexusConfig.IpadView and _G.LexusState.CustomTextData then
    pcall(function()
      local targetTPP = _G.LexusState.CustomTextData.IpadViewFOV or 120
      local uTPPCam = localPlayer.ThirdPersonCameraComponent
      if Valid(uTPPCam) and not localPlayer.bIsWeaponAiming and uTPPCam.FieldOfView ~= targetTPP then
        uTPPCam.FieldOfView = targetTPP
      end
    end)
  else
    pcall(function()
      local uTPPCam = localPlayer.ThirdPersonCameraComponent
      if Valid(uTPPCam) and not localPlayer.bIsWeaponAiming and uTPPCam.FieldOfView ~= 90 then
        uTPPCam.FieldOfView = 90
      end
    end)
  end
  if _G.LexusConfig.AimTouchEnable then
    _G.AimTouch()
  end
  if not _G.LastGlowTime or os.clock() - _G.LastGlowTime > 0.5 then
    _G.LastGlowTime = os.clock()
    if _G.ApplyWeaponGlow then
      _G.ApplyWeaponGlow(localPlayer)
    end
  end
  pcall(function()
    if _G.LexusConfig.CustomAimbot and localPlayer.bIsWeaponFiring and localPlayer.bIsGunADS then
      local outerRecoilVal = _G.LexusState.CustomTextData.OuterRecoil or 0
      if 0 < outerRecoilVal then
        local curTime = os.clock()
        if not _G.RecoilTargetCacheTime or curTime - _G.RecoilTargetCacheTime > 0.2 then
          _G.RecoilTargetCacheTime = curTime
          _G.HasRecoilTargetCached = false
          local ui_util = require("client.common.ui_util")
          if ui_util then
            local viewportSize = ui_util.GetViewportSize()
            if viewportSize then
              local centerX = viewportSize.X * 0.5
              local centerY = viewportSize.Y * 0.5
              local FOV_RADIUS = 0.06 * (viewportSize.X / 2.0)
              local enemies = _G.GetEnemyTargetsFromActors(40000)
              if enemies and 0 < #enemies then
                local FVector2D = import("Vector2D")
                for _, target in ipairs(enemies) do
                  if slua.isValid(target) and target.HealthStatus ~= 1 then
                    local tPos = type(target.K2_GetActorLocation) == "function" and target:K2_GetActorLocation() or nil
                    if tPos then
                      local screen = FVector2D()
                      if pc:ProjectWorldLocationToScreen(tPos, screen, false) and 0 < screen.X and 0 < screen.Y then
                        local dx = screen.X - centerX
                        local dy = screen.Y - centerY
                        if FOV_RADIUS >= math.sqrt(dx * dx + dy * dy) then
                          _G.HasRecoilTargetCached = true
                          break
                        end
                      end
                    end
                  end
                end
              end
            end
          end
        end
        if _G.HasRecoilTargetCached then
          local currentRot = pc:GetControlRotation()
          if currentRot then
            local pullDownForce = outerRecoilVal / 50.0 * 1.5
            currentRot.Pitch = currentRot.Pitch - pullDownForce
            pc:SetControlRotation(currentRot, "CustomAimbotRecoil")
          end
        end
      end
    else
      _G.HasRecoilTargetCached = false
    end
  end)
  if _G.LexusConfig.ModSkin then
    local curTime = os.clock()
    if not _G.LastSkinUpdateTime or curTime - _G.LastSkinUpdateTime > 2.5 then
      _G.LastSkinUpdateTime = curTime
      pcall(function()
        local isAlive = type(localPlayer.IsAlive) == "function" and localPlayer:IsAlive() or true
        if isAlive then
          if _G.HandlePetLogic then
            _G.HandlePetLogic()
          end
          if _G.LexusConfig.SkinDeadBox and _G.DeadBox_TemperRequest and _G.NeedCheckDeadBoxTimer > 0 then
            _G.DeadBox_TemperRequest(pc)
          end
          if _G.AddOutfit then
            if _G.AddOutfit.isInRealMatch() then
              _G.AddOutfitLobbyRestored = false
              local ticker = require("common.time_ticker")
              if ticker and ticker.AddTimerOnce then
                _G.AddOutfit.matchApplyAllSlots(localPlayer)
                ticker.AddTimerOnce(0.2, function()
                  if slua.isValid(localPlayer) and _G.AddOutfit.isInRealMatch() then
                    _G.AddOutfit.matchApplyHat(localPlayer)
                  end
                end)
                ticker.AddTimerOnce(0.4, function()
                  if slua.isValid(localPlayer) and _G.AddOutfit.isInRealMatch() then
                    _G.AddOutfit.matchApplyWeaponSkin(localPlayer)
                  end
                end)
                ticker.AddTimerOnce(0.6, function()
                  if slua.isValid(localPlayer) and _G.AddOutfit.isInRealMatch() and _G.AddOutfit.isCharacterAirborne(localPlayer) then
                    _G.AddOutfit.applyAirborneSlots(localPlayer, true)
                  end
                end)
              else
                _G.AddOutfit.matchApplyAllSlots(localPlayer)
                _G.AddOutfit.matchApplyHat(localPlayer)
                _G.AddOutfit.matchApplyWeaponSkin(localPlayer)
                if _G.AddOutfit.isCharacterAirborne(localPlayer) then
                  _G.AddOutfit.applyAirborneSlots(localPlayer, true)
                end
              end
            else
              _G.AddOutfit.reapplyLobbyEquipped()
            end
          end
        end
      end)
    end
  end
  pcall(function()
    if Valid(pc) then
      if pc.HiggsBoson then
        pc.HiggsBoson.bMHActive = false
        pc.HiggsBoson.bCallPreReplication = false
      end
      if pc.HiggsBosonComponent then
        pc.HiggsBosonComponent.bMHActive = false
        pc.HiggsBosonComponent.bCallPreReplication = false
      end
    end
  end)
  pcall(function()
    local autoComp = localPlayer.AutoAimComp
    if Valid(autoComp) then
      if not _G.LexusState.OrigAutoAimCompCached then
        _G.LexusState.OrigAutoAimCompCached = {
          bOnlyHitHead = autoComp.bOnlyHitHead,
          HeadBoneName = autoComp.HeadBoneName,
          Bones = autoComp.Bones,
          ChestBoneName = autoComp.ChestBoneName,
          PelvisBoneName = autoComp.PelvisBoneName,
          HeadPriority = autoComp.AimAssistConfig and autoComp.AimAssistConfig.HeadPriority,
          ChestPriority = autoComp.AimAssistConfig and autoComp.AimAssistConfig.ChestPriority,
          PelvisPriority = autoComp.AimAssistConfig and autoComp.AimAssistConfig.PelvisPriority
        }
      end
      if _G.LexusConfig.AutoHead then
        autoComp.bOnlyHitHead = true
        autoComp.HeadBoneName = "Head"
        pcall(function()
          autoComp.Bones = {"Head"}
        end)
        autoComp.ChestBoneName = "Head"
        autoComp.PelvisBoneName = "Head"
        if autoComp.AimAssistConfig then
          autoComp.AimAssistConfig.HeadPriority = 100
          autoComp.AimAssistConfig.ChestPriority = 100
          autoComp.AimAssistConfig.PelvisPriority = 100
        end
      else
        local orig = _G.LexusState.OrigAutoAimCompCached
        autoComp.bOnlyHitHead = orig.bOnlyHitHead
        autoComp.HeadBoneName = orig.HeadBoneName
        pcall(function()
          autoComp.Bones = orig.Bones or {
            "Spine_01",
            "Pelvis",
            "Head"
          }
        end)
        autoComp.ChestBoneName = orig.ChestBoneName
        autoComp.PelvisBoneName = orig.PelvisBoneName
        if autoComp.AimAssistConfig then
          autoComp.AimAssistConfig.HeadPriority = orig.HeadPriority or 1
          autoComp.AimAssistConfig.ChestPriority = orig.ChestPriority or 1
          autoComp.AimAssistConfig.PelvisPriority = orig.PelvisPriority or 1
        end
      end
    end
  end)
  if _G.LexusConfig.WallClimb then
    pcall(function()
      local charMove = localPlayer.CharacterMovement
      if Valid(charMove) then
        if not _G.LexusState.WallClimbOriginals then
          _G.LexusState.WallClimbOriginals = {
            WalkableFloorAngle = charMove.WalkableFloorAngle,
            MaxStepHeight = charMove.MaxStepHeight
          }
        end
        charMove.WalkableFloorAngle = 199.0
        charMove.MaxStepHeight = 999.0
        _G.LexusState.WallClimbApplied = true
      end
    end)
  elseif _G.LexusState.WallClimbApplied then
    pcall(function()
      local charMove = localPlayer.CharacterMovement
      if Valid(charMove) and _G.LexusState.WallClimbOriginals then
        charMove.WalkableFloorAngle = _G.LexusState.WallClimbOriginals.WalkableFloorAngle or 50.0
        charMove.MaxStepHeight = _G.LexusState.WallClimbOriginals.MaxStepHeight or 45.0
      end
    end)
    _G.LexusState.WallClimbApplied = false
  end
  if _G.LexusConfig.FastCar then
    pcall(function()
      local currentVehicle = localPlayer.CurrentVehicle or type(localPlayer.GetVehicle) == "function" and localPlayer:GetVehicle()
      if Valid(currentVehicle) then
        local rootComp = currentVehicle.RootComponent or type(currentVehicle.K2_GetRootComponent) == "function" and currentVehicle:K2_GetRootComponent()
        if Valid(rootComp) and type(rootComp.SetAllPhysicsLinearVelocity) == "function" then
          local isAccelerating = false
          local moveComp = currentVehicle.VehicleMovement or currentVehicle.MovementComponent
          if Valid(moveComp) then
            local throttle = moveComp.ThrottleInput or 0
            if type(moveComp.GetThrottleInput) == "function" then
              throttle = moveComp:GetThrottleInput()
            end
            if 0.05 < throttle or throttle < -0.05 then
              isAccelerating = true
            end
          end
          if currentVehicle.bIsPressingGas or currentVehicle.Throttle and currentVehicle.Throttle ~= 0 then
            isAccelerating = true
          end
          local currentVel
          if type(currentVehicle.GetVelocity) == "function" then
            currentVel = currentVehicle:GetVelocity()
          elseif type(rootComp.GetPhysicsLinearVelocity) == "function" then
            currentVel = rootComp:GetPhysicsLinearVelocity()
          elseif rootComp.ComponentVelocity then
            currentVel = rootComp.ComponentVelocity
          end
          if currentVel then
            local currentSpeed = math.sqrt(currentVel.X ^ 2 + currentVel.Y ^ 2)
            local minSpeedToBoost = 50.0
            local maxSpeed = _G.LexusState.CustomTextData.FastCarSpeed or 3000.0
            local accelFactor = 1.5
            local brakeFactor = 0.85
            if currentSpeed > minSpeedToBoost then
              local dirX = currentVel.X / currentSpeed
              local dirY = currentVel.Y / currentSpeed
              if isAccelerating then
                local targetSpeed = currentSpeed * accelFactor
                if maxSpeed < targetSpeed then
                  targetSpeed = maxSpeed
                end
                local newX = dirX * targetSpeed
                local newY = dirY * targetSpeed
                local newZ = currentVel.Z
                rootComp:SetAllPhysicsLinearVelocity(FVector(newX, newY, newZ), false)
              else
                local targetSpeed = currentSpeed * brakeFactor
                if minSpeedToBoost < targetSpeed then
                  local newX = dirX * targetSpeed
                  local newY = dirY * targetSpeed
                  local newZ = currentVel.Z
                  rootComp:SetAllPhysicsLinearVelocity(FVector(newX, newY, newZ), false)
                end
              end
            end
          end
        end
      end
    end)
  end
  local now = os.clock()
  pcall(function()
    local lsg = require("client.slua.logic.setting.logic_setting_graphics")
    local gi = lsg.GetGameInstance()
    if gi then
      if _G.LexusConfig.RemoveGrass and not _G.LexusState.PrevGraphicsState.RemoveGrass then
        gi:ExecuteCMD("grass.DensityScale", "0")
        gi:ExecuteCMD("grass.DiscardDataOnLoad", "1")
        _G.LexusState.PrevGraphicsState.RemoveGrass = true
      elseif not _G.LexusConfig.RemoveGrass and _G.LexusState.PrevGraphicsState.RemoveGrass then
        gi:ExecuteCMD("grass.DensityScale", "1")
        gi:ExecuteCMD("grass.DiscardDataOnLoad", "0")
        _G.LexusState.PrevGraphicsState.RemoveGrass = false
      end
      if _G.LexusConfig.RemoveTrees and not _G.LexusState.PrevGraphicsState.RemoveTrees then
        gi:ExecuteCMD("foliage.DensityScale", "0")
        gi:ExecuteCMD("r.Foliage.DensityScale", "0")
        gi:ExecuteCMD("foliage.MinimumScreenSize", "10000")
        gi:ExecuteCMD("r.DisableTreeRender", "1")
        _G.LexusState.PrevGraphicsState.RemoveTrees = true
      elseif not _G.LexusConfig.RemoveTrees and _G.LexusState.PrevGraphicsState.RemoveTrees then
        gi:ExecuteCMD("foliage.DensityScale", "1")
        gi:ExecuteCMD("r.Foliage.DensityScale", "1")
        gi:ExecuteCMD("foliage.MinimumScreenSize", "0.0001")
        gi:ExecuteCMD("r.DisableTreeRender", "0")
        _G.LexusState.PrevGraphicsState.RemoveTrees = false
      end
      if _G.LexusConfig.RemoveFog and not _G.LexusState.PrevGraphicsState.RemoveFog then
        gi:ExecuteCMD("r.SkyAtmosphere", "1")
        gi:ExecuteCMD("r.Fog", "0")
        gi:ExecuteCMD("r.VolumetricFog", "0")
        _G.LexusState.PrevGraphicsState.RemoveFog = true
      elseif not _G.LexusConfig.RemoveFog and _G.LexusState.PrevGraphicsState.RemoveFog then
        gi:ExecuteCMD("r.SkyAtmosphere", "1")
        gi:ExecuteCMD("r.Fog", "1")
        gi:ExecuteCMD("r.VolumetricFog", "1")
        _G.LexusState.PrevGraphicsState.RemoveFog = false
      end
      if _G.LexusConfig.WhiteBody and not _G.LexusState.PrevGraphicsState.WhiteBody then
        gi:ExecuteCMD("r.CharacterDiffuseOffset", "2")
        gi:ExecuteCMD("r.CharacterDiffusePower", "5")
        gi:ExecuteCMD("r.CharacterMinShadowFactor", "100")
        _G.LexusState.PrevGraphicsState.WhiteBody = true
      elseif not _G.LexusConfig.WhiteBody and _G.LexusState.PrevGraphicsState.WhiteBody then
        gi:ExecuteCMD("r.CharacterDiffuseOffset", "0")
        gi:ExecuteCMD("r.CharacterDiffusePower", "1")
        gi:ExecuteCMD("r.CharacterMinShadowFactor", "1")
        _G.LexusState.PrevGraphicsState.WhiteBody = false
      end
      if _G.LexusConfig.ColorBodyV2 and not _G.LexusState.PrevGraphicsState.ColorBodyV2 then
        gi:ExecuteCMD("r.CharacterMinShadowFactor", "4")
        gi:ExecuteCMD("r.CharacterDiffuseOffset", "200")
        gi:ExecuteCMD("r.CharacterDiffusePower", "200")
        _G.LexusState.PrevGraphicsState.ColorBodyV2 = true
      elseif not _G.LexusConfig.ColorBodyV2 and _G.LexusState.PrevGraphicsState.ColorBodyV2 then
        gi:ExecuteCMD("r.CharacterMinShadowFactor", "1")
        gi:ExecuteCMD("r.CharacterDiffuseOffset", "0")
        gi:ExecuteCMD("r.CharacterDiffusePower", "1")
        _G.LexusState.PrevGraphicsState.ColorBodyV2 = false
      end
      if _G.LexusConfig.BlackSky and not _G.LexusState.PrevGraphicsState.BlackSky then
        gi:ExecuteCMD("r.CylinderMaxDrawHeight", "9999")
        _G.LexusState.PrevGraphicsState.BlackSky = true
      elseif not _G.LexusConfig.BlackSky and _G.LexusState.PrevGraphicsState.BlackSky then
        gi:ExecuteCMD("r.CylinderMaxDrawHeight", "0000")
        _G.LexusState.PrevGraphicsState.BlackSky = false
      end
    end
  end)
  pcall(function()
    local weapon
    pcall(function()
      local weaponManager = localPlayer.WeaponManagerComponent
      if Valid(weaponManager) and type(weaponManager.GetCurrentWeapon) == "function" then
        weapon = weaponManager:GetCurrentWeapon()
      end
    end)
    if not Valid(weapon) then
      if type(localPlayer.GetCurrentShootWeapon) == "function" then
        weapon = localPlayer:GetCurrentShootWeapon()
      elseif type(localPlayer.GetCurrentWeapon) == "function" then
        weapon = localPlayer:GetCurrentWeapon()
      end
    end
    if Valid(weapon) then
      local entities = {}
      if Valid(weapon.ShootWeaponEntity_GEN_VARIABLE) then
        table.insert(entities, weapon.ShootWeaponEntity_GEN_VARIABLE)
      end
      if Valid(weapon.ShootWeaponEntity) then
        table.insert(entities, weapon.ShootWeaponEntity)
      end
      if Valid(weapon.ShootWeaponComponent) and Valid(weapon.ShootWeaponComponent.ShootWeaponEntityComponent) then
        table.insert(entities, weapon.ShootWeaponComponent.ShootWeaponEntityComponent)
      end
      for _, entity in ipairs(entities) do
        local anyWeaponModOn = _G.LexusConfig.CustomHRecoil or _G.LexusConfig.CustomVRecoil or _G.LexusConfig.LessShake or _G.LexusConfig.Accuracy or _G.LexusConfig.Crosshair or _G.LexusConfig.GodMode or _G.LexusConfig.AutoHead or _G.LexusConfig.CustomAimbot or _G.LexusConfig.CustomAimbotClose or _G.LexusConfig.AimbotMode ~= "None" or _G.LexusConfig.LessRecoil or _G.LexusConfig.VerticalRecoil
        if anyWeaponModOn then
          if not entity.OriginalStatsCached then
            entity.OriginalStatsCached = {
              GameDeviationFactor = entity.GameDeviationFactor,
              GameDeviationAccuracy = entity.GameDeviationAccuracy,
              BulletFireSpeed = entity.BulletFireSpeed,
              ShootInterval = entity.ShootInterval,
              BaseDamage = entity.BaseDamage,
              AccessoriesHRecoilFactor = entity.AccessoriesHRecoilFactor,
              AccessoriesVRecoilFactor = entity.AccessoriesVRecoilFactor,
              RecoilKick = entity.RecoilKick,
              RecoilKickADS = entity.RecoilKickADS,
              AnimationKick = entity.AnimationKick
            }
          end
          if _G.LexusConfig.CustomHRecoil then
            entity.AccessoriesHRecoilFactor = _G.LexusState.CustomTextData.HRecoil or 0.3
          elseif _G.LexusConfig.LessRecoil then
            entity.AccessoriesHRecoilFactor = 0.3
          end
          if _G.LexusConfig.CustomVRecoil then
            entity.AccessoriesVRecoilFactor = _G.LexusState.CustomTextData.VRecoil or 0.3
          elseif _G.LexusConfig.VerticalRecoil then
            entity.AccessoriesVRecoilFactor = 0.3
          end
          if _G.LexusConfig.LessShake then
            entity.RecoilKick = 0.0
            entity.RecoilKickADS = 0.0
            entity.AnimationKick = 0.0
          end
          if _G.LexusConfig.Accuracy then
            entity.GameDeviationAccuracy = 0.0
          end
          if _G.LexusConfig.Crosshair then
            entity.GameDeviationFactor = 0.0
          end
          if _G.LexusConfig.GodMode then
            entity.BulletFireSpeed = 500000.0
            entity.ShootInterval = 0.001
            entity.BaseDamage = 60000.0
          end
          if entity.AutoAimingConfig then
            if not entity.OriginalAutoAimCached then
              entity.OriginalAutoAimCached = {
                OuterSpeed = entity.AutoAimingConfig.OuterRange and entity.AutoAimingConfig.OuterRange.Speed,
                InnerSpeed = entity.AutoAimingConfig.InnerRange and entity.AutoAimingConfig.InnerRange.Speed
              }
            end
            if _G.LexusConfig.AutoHead then
              pcall(function()
                entity.AutoAimingConfig.Bones = {
                  "Head",
                  "Head",
                  "Head"
                }
              end)
            end
            if _G.LexusConfig.CustomAimbot then
              local speed = _G.LexusState.CustomTextData.OuterSpeed or 10
              if entity.AutoAimingConfig.OuterRange then
                entity.AutoAimingConfig.OuterRange.Speed = speed
                entity.AutoAimingConfig.OuterRange.RangeRate = 4.5
                entity.AutoAimingConfig.OuterRange.SpeedRate = 1.3
                entity.AutoAimingConfig.OuterRange.RangeRateSight = 1.8
                entity.AutoAimingConfig.OuterRange.SpeedRateSight = 2.2
                entity.AutoAimingConfig.OuterRange.CrouchRate = 1.1
                entity.AutoAimingConfig.OuterRange.ProneRate = 1.0
                entity.AutoAimingConfig.OuterRange.DyingRate = 0.0
              end
              if entity.AutoAimingConfig.InnerRange then
                entity.AutoAimingConfig.InnerRange.Speed = speed
                entity.AutoAimingConfig.InnerRange.RangeRate = 4.5
                entity.AutoAimingConfig.InnerRange.SpeedRate = 1.3
                entity.AutoAimingConfig.InnerRange.RangeRateSight = 1.8
                entity.AutoAimingConfig.InnerRange.SpeedRateSight = 2.2
                entity.AutoAimingConfig.InnerRange.CrouchRate = 1.1
                entity.AutoAimingConfig.InnerRange.ProneRate = 1.0
                entity.AutoAimingConfig.InnerRange.DyingRate = 0.0
              end
            elseif _G.LexusConfig.CustomAimbotClose or _G.LexusConfig.AimbotMode == "Close" then
              local speed = _G.LexusState.CustomTextData.InnerSpeed or 10
              if entity.AutoAimingConfig.OuterRange then
                entity.AutoAimingConfig.OuterRange.Speed = speed
                entity.AutoAimingConfig.OuterRange.DyingRate = 0.0
              end
              if entity.AutoAimingConfig.InnerRange then
                entity.AutoAimingConfig.InnerRange.Speed = speed
                entity.AutoAimingConfig.InnerRange.DyingRate = 0.0
              end
            elseif _G.LexusConfig.AimbotMode == "Far" then
              if entity.AutoAimingConfig.OuterRange then
                entity.AutoAimingConfig.OuterRange.Speed = 5
                entity.AutoAimingConfig.OuterRange.RangeRate = 0.7
                entity.AutoAimingConfig.OuterRange.SpeedRate = 1.3
                entity.AutoAimingConfig.OuterRange.RangeRateSight = 1.8
                entity.AutoAimingConfig.OuterRange.SpeedRateSight = 2.2
                entity.AutoAimingConfig.OuterRange.CrouchRate = 1.1
                entity.AutoAimingConfig.OuterRange.ProneRate = 1
              end
              if entity.AutoAimingConfig.InnerRange then
                entity.AutoAimingConfig.InnerRange.Speed = 5
                entity.AutoAimingConfig.InnerRange.RangeRate = 0.7
                entity.AutoAimingConfig.InnerRange.SpeedRate = 1.3
                entity.AutoAimingConfig.InnerRange.RangeRateSight = 1.8
                entity.AutoAimingConfig.InnerRange.SpeedRateSight = 2.2
                entity.AutoAimingConfig.InnerRange.CrouchRate = 1.1
                entity.AutoAimingConfig.InnerRange.ProneRate = 1
              end
            end
          end
          entity.LexusWeaponModsActive = true
        elseif entity.LexusWeaponModsActive then
          if entity.OriginalStatsCached then
            local orig = entity.OriginalStatsCached
            entity.GameDeviationFactor = orig.GameDeviationFactor
            entity.GameDeviationAccuracy = orig.GameDeviationAccuracy
            entity.BulletFireSpeed = orig.BulletFireSpeed
            entity.ShootInterval = orig.ShootInterval
            entity.BaseDamage = orig.BaseDamage
            entity.AccessoriesHRecoilFactor = orig.AccessoriesHRecoilFactor
            entity.AccessoriesVRecoilFactor = orig.AccessoriesVRecoilFactor
            entity.RecoilKick = orig.RecoilKick
            entity.RecoilKickADS = orig.RecoilKickADS
            entity.AnimationKick = orig.AnimationKick
          end
          if entity.AutoAimingConfig and entity.OriginalAutoAimCached then
            pcall(function()
              entity.AutoAimingConfig.Bones = {
                "Spine_01",
                "Pelvis",
                "Head"
              }
            end)
            if entity.AutoAimingConfig.OuterRange and entity.OriginalAutoAimCached.OuterSpeed then
              entity.AutoAimingConfig.OuterRange.Speed = entity.OriginalAutoAimCached.OuterSpeed
            end
            if entity.AutoAimingConfig.InnerRange and entity.OriginalAutoAimCached.InnerSpeed then
              entity.AutoAimingConfig.InnerRange.Speed = entity.OriginalAutoAimCached.InnerSpeed
            end
          end
          entity.LexusWeaponModsActive = false
        end
      end
    end
  end)
  local mHead_Global, mBody_Global, mLegs_Global = 1.0, 1.0, 1.0
  local runInject_Global = false
  pcall(function()
    if _G.LexusConfig.CustomMagicBullet then
      runInject_Global = true
      mHead_Global = 1.0
      mBody_Global = 1.0
      mLegs_Global = 1.0
      if _G.LexusState.CustomTextData then
        local cData = _G.LexusState.CustomTextData
        if cData.MagicHead ~= nil then
          mHead_Global = tonumber(cData.MagicHead) or mHead_Global
        end
        if cData.MagicBody ~= nil then
          mBody_Global = tonumber(cData.MagicBody) or mBody_Global
        end
        if cData.MagicLegs ~= nil then
          mLegs_Global = tonumber(cData.MagicLegs) or mLegs_Global
        end
      end
    elseif _G.LexusConfig.MagicBullet then
      runInject_Global = true
      mHead_Global = 1.05
      mBody_Global = 1.0
      mLegs_Global = 1.0
    end
    if runInject_Global then
      local currentMagicHash = "M_" .. tostring(mHead_Global) .. "_" .. tostring(mBody_Global) .. "_" .. tostring(mLegs_Global)
      if _G.LexusState.LastMagicConfigHash ~= currentMagicHash then
        _G.LexusState.MagicUpdateVersion = (_G.LexusState.MagicUpdateVersion or 0) + 1
        _G.LexusState.LastMagicConfigHash = currentMagicHash
      end
    elseif _G.LexusState.LastMagicConfigHash ~= "OFF" then
      _G.LexusState.MagicUpdateVersion = (_G.LexusState.MagicUpdateVersion or 0) + 1
      _G.LexusState.LastMagicConfigHash = "OFF"
    end
  end)
  pcall(function()
    local allCharacters = {}
    if GameplayData.GetAllPlayerCharacters then
      allCharacters = GameplayData.GetAllPlayerCharacters()
    elseif GameplayData.GameCharacters then
      for _, char in pairs(GameplayData.GameCharacters) do
        table.insert(allCharacters, char)
      end
    end
    local currentValidKeys = {}
    for _, enemy in pairs(allCharacters) do
      if Valid(enemy) and enemy ~= localPlayer then
        currentValidKeys[GetSafeEnemyKey(enemy)] = true
      end
    end
    for key, data in pairs(_G.LexusState.EnemyMarks) do
      if not currentValidKeys[key] then
        SafeRemoveMark(data.radarMark)
        SafeRemoveMark(data.hpMark)
        SafeRemoveMark(data.distMark)
        if _G.AimTouchVisCache and _G.AimTouchVisCache[key] then
          _G.AimTouchVisCache[key] = nil
        end
        if data.MIDs then
          for meshStr, midTable in pairs(data.MIDs) do
            for k, _ in pairs(midTable) do
              midTable[k] = nil
            end
          end
          data.MIDs = nil
        end
        if data.MIDs_V3 then
          for meshStr, midTable in pairs(data.MIDs_V3) do
            for k, _ in pairs(midTable) do
              midTable[k] = nil
            end
          end
          data.MIDs_V3 = nil
        end
        data.enemy = nil
        data.CachedMeshes = nil
        _G.LexusState.EnemyMarks[key] = nil
      end
    end
    local realCount = 0
    local aiCount = 0
    
    local function GetFirstElemSafe(elemArray)
      if elemArray and type(elemArray.Num) == "function" and elemArray:Num() > 0 then
        if type(elemArray.Get) == "function" then
          return elemArray:Get(0)
        end
      elseif elemArray and type(elemArray) == "table" and 0 < #elemArray then
        return elemArray[1]
      end
      return nil
    end
    
    local BoneScaleMap = {
      head = mHead_Global,
      neck_01 = mHead_Global,
      pelvis = mBody_Global,
      spine_01 = mBody_Global,
      spine_02 = mBody_Global,
      spine_03 = mBody_Global,
      thigh_l = mLegs_Global,
      thigh_r = mLegs_Global,
      calf_l = mLegs_Global,
      calf_r = mLegs_Global,
      foot_l = mLegs_Global,
      foot_r = mLegs_Global
    }
    local mLoc
    pcall(function()
      if type(localPlayer.K2_GetActorLocation) == "function" then
        mLoc = localPlayer:K2_GetActorLocation()
      end
    end)
    for _, enemy in pairs(allCharacters) do
      if Valid(enemy) and enemy ~= localPlayer and enemy.TeamID ~= localPlayer.TeamID then
        local bIsReallyDead = false
        pcall(function()
          if type(enemy.IsDead) == "function" then
            bIsReallyDead = enemy:IsDead()
          elseif enemy.bIsDead ~= nil then
            bIsReallyDead = enemy.bIsDead
          elseif enemy.bIsDeadFlag ~= nil then
            bIsReallyDead = enemy.bIsDeadFlag
          end
          if enemy.HealthStatus ~= nil and enemy.HealthStatus == 2 then
            bIsReallyDead = true
          end
        end)
        local eKey = GetSafeEnemyKey(enemy)
        _G.LexusState.EnemyMarks[eKey] = _G.LexusState.EnemyMarks[eKey] or {enemy = enemy}
        local markData = _G.LexusState.EnemyMarks[eKey]
        markData.enemy = enemy
        if not bIsReallyDead then
          if markData.lastEnemyActor ~= enemy then
            if markData.hpMark then
              SafeRemoveMark(markData.hpMark)
              markData.hpMark = nil
            end
            if markData.hpMark8 then
              SafeRemoveMark(markData.hpMark8)
              markData.hpMark8 = nil
            end
            if markData.distMark then
              SafeRemoveMark(markData.distMark)
              markData.distMark = nil
            end
            if markData.radarMark then
              SafeRemoveMark(markData.radarMark)
              markData.radarMark = nil
            end
            markData.lastEnemyActor = enemy
            markData.LastUIComp = nil
            markData.LastFrameUIState = nil
          end
          local eMesh
          pcall(function()
            eMesh = enemy.Mesh or type(enemy.getAvatarComponent2) == "function" and enemy:getAvatarComponent2() or nil
          end)
          local aLoc
          pcall(function()
            if type(enemy.K2_GetActorLocation) == "function" then
              aLoc = enemy:K2_GetActorLocation()
            end
          end)
          local isBotResult, isStateLoaded = CheckIsAI(enemy, markData)
          local isBot = markData.AK_IS_BOT or false
          local currentMeshCount = 0
          if Valid(eMesh) then
            local tempMeshes = GetAllSkeletalMeshes(enemy, markData)
            currentMeshCount = #tempMeshes
          end
          local isMeshChanged = markData.LastMeshCountWall ~= currentMeshCount
          if _G.LexusConfig.WallXuyenTuong then
            if isMeshChanged or not markData.WallhackApplied then
              ApplyWallXuyenTuong(enemy, markData)
              markData.WallhackApplied = true
              markData.LastMeshCountWall = currentMeshCount
            end
          else
            UndoWallXuyenTuong(enemy, markData)
          end
          if _G.LexusConfig.ColorBodyV2 then
            ApplyColorBodyV2(enemy, pc, markData)
          else
            UndoColorBodyV2(enemy, markData)
          end
          if _G.LexusConfig.ColorBodyV3 then
            ApplyColorBodyV3(enemy, markData)
          else
            UndoColorBodyV3(enemy, markData)
          end
          if _G.LexusConfig.ColorBodyNew then
            ApplyColorBodyNew(enemy, markData)
          else
            UndoColorBodyNew(enemy, markData)
          end
          pcall(function()
            if Valid(eMesh) then
              local targetScale = 1.0
              if _G.LexusConfig.BugManEnable and _G.LexusState.CustomTextData then
                targetScale = 177.0 / (_G.LexusState.CustomTextData.BugManRatio or 133)
                if targetScale < 1.0 then
                  targetScale = 1.0
                end
                if 2.0 < targetScale then
                  targetScale = 2.0
                end
              end
              if markData.LastFatScale ~= targetScale then
                eMesh:SetRelativeScale3D(FVector(targetScale, targetScale, 1.0))
                markData.LastFatScale = targetScale
              end
            end
          end)
          pcall(function()
            local EnemyMesh = eMesh
            if slua.isValid(EnemyMesh) then
              local uniqueID = type(enemy.GetUniqueID) == "function" and enemy:GetUniqueID() or tostring(enemy.PlayerKey or enemy)
              if markData.MagicBulletHash == _G.LexusState.LastMagicConfigHash and markData.MagicTargetID == uniqueID then
                return
              end
              local PhysicsAsset = EnemyMesh.PhysicsAssetOverride
              if not slua.isValid(PhysicsAsset) and EnemyMesh.SkeletalMesh then
                PhysicsAsset = EnemyMesh.SkeletalMesh.PhysicsAsset
              end
              if slua.isValid(PhysicsAsset) and PhysicsAsset.SkeletalBodySetups then
                if not _G.AK_ModdedPhysAssets then
                  _G.AK_ModdedPhysAssets = {}
                end
                do
                  local PhysAssetName = "DefaultPhys"
                  pcall(function()
                    PhysAssetName = PhysicsAsset:GetName()
                  end)
                  if _G.AK_ModdedPhysAssets[PhysAssetName] ~= _G.LexusState.LastMagicConfigHash then
                    if not _G.AK_OrigHitboxes then
                      _G.AK_OrigHitboxes = {}
                    end
                    if not _G.AK_OrigHitboxes[PhysAssetName] then
                      _G.AK_OrigHitboxes[PhysAssetName] = {}
                    end
                    local OrigHitboxData = _G.AK_OrigHitboxes[PhysAssetName]
                    local SkeletalBodySetups = PhysicsAsset.SkeletalBodySetups
                    local numSetups = type(SkeletalBodySetups.Num) == "function" and SkeletalBodySetups:Num() or #SkeletalBodySetups
                    local limit = 50 < numSetups and 50 or numSetups
                    for i = 1, limit do
                      local BodySetup = type(SkeletalBodySetups.Get) == "function" and SkeletalBodySetups:Get(i - 1) or SkeletalBodySetups[i]
                      if slua.isValid(BodySetup) then
                        local LowerBoneName = string.lower(tostring(BodySetup.BoneName))
                        local MatchedBoneKey
                        for k, _ in pairs(BoneScaleMap) do
                          if string.find(LowerBoneName, k, 1, true) then
                            MatchedBoneKey = k
                            break
                          end
                        end
                        if MatchedBoneKey then
                          local TargetScale = 1.0
                          if runInject_Global then
                            TargetScale = BoneScaleMap[MatchedBoneKey]
                          end
                          local AggGeom = BodySetup.AggGeom
                          local BoxElems = AggGeom and AggGeom.BoxElems or BodySetup.BoxElems
                          local SphereElems = AggGeom and AggGeom.SphereElems or BodySetup.SphereElems
                          local SphylElems = AggGeom and AggGeom.SphylElems or BodySetup.SphylElems
                          local BoxElem = GetFirstElemSafe(BoxElems)
                          local SphereElem = GetFirstElemSafe(SphereElems)
                          local SphylElem = GetFirstElemSafe(SphylElems)
                          if not OrigHitboxData[MatchedBoneKey] then
                            OrigHitboxData[MatchedBoneKey] = {
                              Box = nil,
                              Sphere = nil,
                              Sphyl = nil
                            }
                            if BoxElem then
                              OrigHitboxData[MatchedBoneKey].Box = {
                                X = BoxElem.X,
                                Y = BoxElem.Y,
                                Z = BoxElem.Z
                              }
                            end
                            if SphereElem then
                              OrigHitboxData[MatchedBoneKey].Sphere = {
                                Radius = SphereElem.Radius
                              }
                            end
                            if SphylElem then
                              OrigHitboxData[MatchedBoneKey].Sphyl = {
                                Radius = SphylElem.Radius,
                                Length = SphylElem.Length
                              }
                            end
                          end
                          local OrigElemData = OrigHitboxData[MatchedBoneKey]
                          if OrigElemData.Box and BoxElem then
                            BoxElem.X = OrigElemData.Box.X * TargetScale
                            BoxElem.Y = OrigElemData.Box.Y * TargetScale
                            BoxElem.Z = OrigElemData.Box.Z * TargetScale
                            if type(BoxElems.Set) == "function" then
                              BoxElems:Set(0, BoxElem)
                            else
                              BoxElems[1] = BoxElem
                            end
                            if AggGeom then
                              AggGeom.BoxElems = BoxElems
                              BodySetup.AggGeom = AggGeom
                            else
                              BodySetup.BoxElems = BoxElems
                            end
                          end
                          if OrigElemData.Sphere and SphereElem then
                            SphereElem.Radius = OrigElemData.Sphere.Radius * TargetScale
                            if type(SphereElems.Set) == "function" then
                              SphereElems:Set(0, SphereElem)
                            else
                              SphereElems[1] = SphereElem
                            end
                            if AggGeom then
                              AggGeom.SphereElems = SphereElems
                              BodySetup.AggGeom = AggGeom
                            else
                              BodySetup.SphereElems = SphereElems
                            end
                          end
                          if OrigElemData.Sphyl and SphylElem then
                            SphylElem.Radius = OrigElemData.Sphyl.Radius * TargetScale
                            SphylElem.Length = OrigElemData.Sphyl.Length * TargetScale
                            if type(SphylElems.Set) == "function" then
                              SphylElems:Set(0, SphylElem)
                            else
                              SphylElems[1] = SphylElem
                            end
                            if AggGeom then
                              AggGeom.SphylElems = SphylElems
                              BodySetup.AggGeom = AggGeom
                            else
                              BodySetup.SphylElems = SphylElems
                            end
                          end
                        end
                      end
                    end
                    _G.AK_ModdedPhysAssets[PhysAssetName] = _G.LexusState.LastMagicConfigHash
                  end
                  if EnemyMesh.SetPhysicsAsset then
                    EnemyMesh:SetPhysicsAsset(PhysicsAsset)
                  end
                  EnemyMesh.PhysicsAssetOverride = PhysicsAsset
                  markData.MagicBulletHash = _G.LexusState.LastMagicConfigHash
                  markData.MagicTargetID = uniqueID
                end
              end
            end
          end)
          local distM = 0
          pcall(function()
            distM = localPlayer:GetDistanceTo(enemy) / 100
          end)
          local currentHp, maxHp = 100, 100
          local showFrameUI = _G.LexusConfig.EspLoai5 or _G.LexusConfig.EspVipPro or _G.LexusConfig.EspVip
          if showFrameUI then
            pcall(function()
              if enemy.Health then
                currentHp = enemy.Health
              elseif type(enemy.GetHealth) == "function" then
                currentHp = enemy:GetHealth()
              end
              if enemy.HealthMax then
                maxHp = enemy.HealthMax
              elseif type(enemy.GetHealthMax) == "function" then
                maxHp = enemy:GetHealthMax()
              end
            end)
            if maxHp <= 0 then
              maxHp = 100
            end
          end
          local hpRatio = currentHp / maxHp
          if _G.LexusConfig.EspAntenna then
            pcall(function()
              local MyHUD = Cached_MyHUD
              if Valid(MyHUD) and distM <= 400 then
                local loopCount = 8
                local zStep = 1000
                local baseZ = 105
                local topZ = baseZ + loopCount * zStep
                for i = 1, loopCount do
                  local zOffset = baseZ + i * zStep
                  MyHUD:AddDebugText("|", enemy, 0.06, {
                    X = 0,
                    Y = 0,
                    Z = zOffset
                  }, {
                    X = 0,
                    Y = 0,
                    Z = zOffset
                  }, C_GREEN, true, false, true, nil, 1.2, true)
                end
                MyHUD:AddDebugText("I", enemy, 0.06, {
                  X = 0,
                  Y = 0,
                  Z = topZ + 60
                }, {
                  X = 0,
                  Y = 0,
                  Z = topZ + 60
                }, C_GREEN, true, false, true, nil, 1.5, true)
              end
            end)
          end
          if _G.LexusConfig.EspLoai6 then
            pcall(function()
              local curTime = os.clock()
              if markData.LastEsp6Time == nil or curTime - markData.LastEsp6Time >= 0.05 then
                markData.LastEsp6Time = curTime
                local MyHUD = Cached_MyHUD
                if Valid(MyHUD) and Valid(eMesh) and aLoc and distM <= 250 and type(eMesh.GetSocketLocation) == "function" then
                  for _, bName in ipairs(GLOBAL_BONE_LIST) do
                    if 50 < distM and bName ~= "head" and bName ~= "pelvis" and bName ~= "neck_01" then
                    else
                      local wLoc = eMesh:GetSocketLocation(bName)
                      if wLoc then
                        local offset = {
                          X = wLoc.X - aLoc.X,
                          Y = wLoc.Y - aLoc.Y,
                          Z = wLoc.Z - aLoc.Z
                        }
                        local mark = "\226\150\170"
                        local fixedSize = 0.25
                        local color = C_CYAN
                        if bName == "head" then
                          mark = "\226\151\143"
                          fixedSize = 0.45
                          color = C_RED
                        elseif bName == "pelvis" or bName == "neck_01" then
                          mark = "\226\150\170"
                          fixedSize = 0.35
                          color = C_YELLOW
                        end
                        MyHUD:AddDebugText(mark, enemy, 0.06, offset, offset, color, true, false, true, nil, fixedSize, true)
                      end
                    end
                  end
                end
              end
            end)
          end
          if _G.LexusConfig.EspLoai7 then
            pcall(function()
              local MyHUD = Cached_MyHUD
              if Valid(MyHUD) then
                if distM <= 380 then
                  if isBot then
                    aiCount = aiCount + 1
                  else
                    realCount = realCount + 1
                  end
                end
                if distM <= 300 then
                  local stateText = ""
                  if _G.LexusConfig.Esp7_TuThe then
                    local pose
                    if enemy.PoseState then
                      pose = enemy.PoseState
                    elseif type(enemy.GetPoseState) == "function" then
                      pose = enemy:GetPoseState()
                    end
                    if pose == 0 or pose == "Stand" then
                      stateText = "\196\144\225\187\169ng"
                    elseif pose == 1 or pose == "Crouch" then
                      stateText = "Ng\225\187\147i"
                    elseif pose == 2 or pose == "Prone" then
                      stateText = "N\225\186\177m"
                    else
                      stateText = "\196\144\225\187\169ng"
                    end
                  end
                  if _G.LexusConfig.Esp7_VuKhi then
                    local curTime = os.clock()
                    if markData.AK_LAST_WEP_TIME == nil or curTime > markData.AK_LAST_WEP_TIME + 1.5 then
                      local eWeapon
                      if enemy.CurrentWeapon then
                        eWeapon = enemy.CurrentWeapon
                      elseif type(enemy.GetCurrentWeapon) == "function" then
                        eWeapon = enemy:GetCurrentWeapon()
                      elseif enemy.WeaponManagerComponent then
                        eWeapon = enemy.WeaponManagerComponent.CurrentWeaponReplicated
                      end
                      local weaponName = "Tay Kh\195\180ng"
                      if Valid(eWeapon) and type(eWeapon.GetWeaponName) == "function" then
                        weaponName = eWeapon:GetWeaponName()
                      end
                      markData.AK_CACHED_WEP_NAME = tostring(weaponName)
                      markData.AK_LAST_WEP_TIME = curTime
                    end
                    if stateText ~= "" then
                      stateText = stateText .. " - " .. (markData.AK_CACHED_WEP_NAME or "Tay Kh\195\180ng")
                    else
                      stateText = markData.AK_CACHED_WEP_NAME or "Tay Kh\195\180ng"
                    end
                  end
                  if stateText ~= "" then
                    local textColor = isBot and C_CYAN or C_YELLOW
                    local dynamicScale = math.max(0.5, 0.8 - distM / 400)
                    MyHUD:AddDebugText(stateText, enemy, 0.06, {
                      X = 0,
                      Y = 0,
                      Z = 100
                    }, {
                      X = 0,
                      Y = 0,
                      Z = 100
                    }, textColor, true, false, true, nil, dynamicScale, true)
                  end
                end
              end
            end)
          end
          if showFrameUI then
            pcall(function()
              local SecurityCommonUtils = Cached_SecurityCommonUtils
              local show = true
              if enemy.HealthStatus and SecurityCommonUtils and SecurityCommonUtils.IsHealthStatusAlive and not SecurityCommonUtils.IsHealthStatusAlive(enemy.HealthStatus) then
                show = false
              end
              if show and mLoc and aLoc and SecurityCommonUtils and SecurityCommonUtils.IsVector and SecurityCommonUtils.IsVector(aLoc) and SecurityCommonUtils.IsVector(mLoc) and (aLoc.Z >= 150000 or FVector.Dist2D(mLoc, aLoc) > 50000) then
                show = false
              end
              if show then
                if enemy.Replay_IsEnemyFrameUIExisted and not enemy:Replay_IsEnemyFrameUIExisted() then
                  enemy:Replay_CreateEnemyFrameUI(true, true)
                end
                if enemy.Replay_SetVisiableOfFrameUI then
                  enemy:Replay_SetVisiableOfFrameUI(true)
                end
                if enemy.Replay_UpdateEnemyFrameUI then
                  enemy:Replay_UpdateEnemyFrameUI(hpRatio)
                end
                local uiComp = enemy.EnemyFrameUI or type(enemy.GetEnemyFrameUI) == "function" and enemy:GetEnemyFrameUI()
                if Valid(uiComp) and markData.LastFrameUIState ~= "VISIBLE" then
                  if type(uiComp.SetVisibility) == "function" then
                    uiComp:SetVisibility(0)
                  end
                  if type(uiComp.SetHiddenInGame) == "function" then
                    uiComp:SetHiddenInGame(false)
                  end
                  markData.LastFrameUIState = "VISIBLE"
                end
              end
            end)
          else
            pcall(function()
              if enemy.Replay_SetVisiableOfFrameUI then
                enemy:Replay_SetVisiableOfFrameUI(false)
              end
              local uiComp = enemy.EnemyFrameUI or type(enemy.GetEnemyFrameUI) == "function" and enemy:GetEnemyFrameUI()
              if Valid(uiComp) and markData.LastFrameUIState ~= "HIDDEN" then
                if type(uiComp.SetVisibility) == "function" then
                  uiComp:SetVisibility(2)
                end
                if type(uiComp.SetHiddenInGame) == "function" then
                  uiComp:SetHiddenInGame(true)
                end
                markData.LastFrameUIState = "HIDDEN"
              end
            end)
          end
          if _G.LexusConfig.EspVipPro then
            pcall(function()
              local hud = Cached_MyHUD
              if Valid(hud) and hud.AddDebugText and distM <= 300 then
                local dynamicScale = math.max(0.55, 0.95 - distM / 400)
                local hpPercent = hpRatio
                local isKnock = currentHp <= 0 and enemy.HealthStatus == 1
                local hpColor = C_GREEN
                if hpPercent < 0.3 then
                  hpColor = C_RED
                elseif hpPercent < 0.7 then
                  hpColor = C_YELLOW
                end
                if isKnock then
                  hpColor = C_RED
                end
                if _G.LexusConfig.Esp3ShowName then
                  local enemyName = "Enemy"
                  pcall(function()
                    if enemy.PlayerName then
                      enemyName = enemy.PlayerName
                    elseif type(enemy.GetPlayerName) == "function" then
                      enemyName = enemy:GetPlayerName()
                    end
                  end)
                  if enemyName == "" then
                    enemyName = "Enemy"
                  end
                  if isKnock then
                    enemyName = "KNOCK: " .. enemyName
                  end
                  hud:AddDebugText(enemyName, enemy, 0.06, {
                    X = 0,
                    Y = 0,
                    Z = -370
                  }, {
                    X = 0,
                    Y = 0,
                    Z = -370
                  }, C_WHITE, true, false, true, nil, dynamicScale * 1.1, true)
                end
                if _G.LexusConfig.Esp3ShowHP then
                  if not isKnock then
                    local segments = 6
                    local filled = math.floor(hpPercent * segments)
                    local startZ = 20
                    local spacing = 10.0 * dynamicScale
                    for j = 1, segments do
                      local color = j <= filled and hpColor or {
                        R = 30,
                        G = 30,
                        B = 30,
                        A = 180
                      }
                      hud:AddDebugText("\226\150\136", enemy, 0.06, {
                        X = 0,
                        Y = -115,
                        Z = startZ + j * spacing
                      }, {
                        X = 0,
                        Y = -115,
                        Z = startZ + j * spacing
                      }, color, true, false, true, nil, dynamicScale * 1.2, true)
                    end
                    hud:AddDebugText(string.format("%d%%", math.floor(hpPercent * 100)), enemy, 0.06, {
                      X = 0,
                      Y = -60,
                      Z = startZ - 12
                    }, {
                      X = 0,
                      Y = -60,
                      Z = startZ - 12
                    }, hpColor, true, false, true, nil, dynamicScale * 0.8, true)
                  else
                    hud:AddDebugText("DOWN", enemy, 0.06, {
                      X = 0,
                      Y = -115,
                      Z = 50
                    }, {
                      X = 0,
                      Y = -115,
                      Z = 50
                    }, C_RED, true, false, true, nil, dynamicScale * 1.0, true)
                  end
                end
              end
            end)
          end
          if _G.LexusConfig.EspDistance then
            pcall(function()
              local hud = Cached_MyHUD
              if Valid(hud) and hud.AddDebugText and distM <= 300 then
                local dynamicScale = math.max(0.55, 0.95 - distM / 400)
                hud:AddDebugText(string.format("[%dm]", math.floor(distM)), enemy, 0.06, {
                  X = 0,
                  Y = 115,
                  Z = 20
                }, {
                  X = 0,
                  Y = 115,
                  Z = 20
                }, C_BLUE_TEXT, true, false, true, nil, dynamicScale * 1.5, true)
              end
            end)
          end
          if _G.LexusConfig.EspVip then
            if markData.hpMark == nil then
              markData.hpMark = SafeAddMark(1006, FVector(0, 0, 0), 0, "", 4, enemy)
            end
            if markData.distMark == nil then
              markData.distMark = SafeAddMark(9999, FVector(0, 0, 0), 0, "", 4, enemy)
            end
          else
            if markData.hpMark then
              SafeRemoveMark(markData.hpMark)
              markData.hpMark = nil
            end
            if markData.distMark then
              SafeRemoveMark(markData.distMark)
              markData.distMark = nil
            end
          end
          if _G.LexusConfig.EspLoai8 then
            if markData.hpMark8 == nil then
              markData.hpMark8 = SafeAddMark(1006, FVector(0, 0, 0), 0, "", 4, enemy)
            end
          elseif markData.hpMark8 then
            SafeRemoveMark(markData.hpMark8)
            markData.hpMark8 = nil
          end
          if _G.LexusConfig.EspRadar then
            if not markData.radarMark or markData.radarMark == 0 then
              markData.radarMark = SafeAddMark(8888, FVector(0, 0, 0), 0, "", 4, enemy)
            end
          elseif markData.radarMark and markData.radarMark ~= 0 then
            SafeRemoveMark(markData.radarMark)
            markData.radarMark = nil
          end
          if _G.LexusConfig.EspOutline then
            pcall(function()
              local outColorChoice = _G.LexusState.CustomTextData.OutlineColor or 4
              local outThick = _G.LexusConfig.OutlineThickness or 10
              local outlineHash = string.format("%d_%d", outThick, outColorChoice)
              local meshes = GetAllSkeletalMeshes(enemy, markData)
              local currentMeshCount = #meshes
              if markData.OutlineState ~= outlineHash or markData.LastMeshCountOutline ~= currentMeshCount then
                local r, g, b = 255, 255, 0
                if outColorChoice == 1 then
                  r, g, b = 255, 0, 0
                elseif outColorChoice == 2 then
                  r, g, b = 0, 255, 0
                elseif outColorChoice == 3 then
                  r, g, b = 0, 0, 255
                elseif outColorChoice == 4 then
                  r, g, b = 255, 255, 0
                elseif outColorChoice == 5 then
                  r, g, b = 255, 0, 255
                elseif outColorChoice == 6 then
                  r, g, b = 255, 255, 255
                end
                local glowIntensity = 80.0
                local LinearColorClass = import("LinearColor") or _G.FLinearColor
                local glowDynamic = LinearColorClass and LinearColorClass(r / 255 * glowIntensity, g / 255 * glowIntensity, b / 255 * glowIntensity, 1.0) or {
                  R = r * glowIntensity,
                  G = g * glowIntensity,
                  B = b * glowIntensity,
                  A = 255
                }
                for _, comp in ipairs(meshes) do
                  if Valid(comp) then
                    pcall(function()
                      comp.UseScopeDistanceCulling = false
                      comp.PrimitiveShadingStrategy = 1
                      comp.ShadingRate = 6
                    end)
                    if comp.SetDrawIdeaOutline then
                      comp:SetDrawIdeaOutline(true)
                      if comp.OverrideIdeaOutlineColor then
                        comp:OverrideIdeaOutlineColor(true, glowDynamic)
                      end
                      if comp.OverrideIdeaOutlineThickness then
                        comp:OverrideIdeaOutlineThickness(true, _G.LexusConfig.OutlineThickness)
                      end
                    end
                  end
                end
                markData.OutlineState = outlineHash
                markData.LastMeshCountOutline = currentMeshCount
              end
            end)
          else
            pcall(function()
              if markData.OutlineState ~= "OFF" then
                local meshes = GetAllSkeletalMeshes(enemy, markData)
                for _, comp in ipairs(meshes) do
                  if Valid(comp) then
                    pcall(function()
                      comp.PrimitiveShadingStrategy = 0
                      comp.ShadingRate = 1
                    end)
                    if comp.SetDrawIdeaOutline then
                      comp:SetDrawIdeaOutline(false)
                    end
                  end
                end
                markData.OutlineState = "OFF"
                markData.LastMeshCountOutline = 0
              end
            end)
          end
        elseif not markData.IsCleanedUp then
          SafeRemoveMark(markData.radarMark)
          markData.radarMark = nil
          SafeRemoveMark(markData.hpMark)
          markData.hpMark = nil
          SafeRemoveMark(markData.hpMark8)
          markData.hpMark8 = nil
          SafeRemoveMark(markData.distMark)
          markData.distMark = nil
          if markData.MIDs then
            for meshStr, midTable in pairs(markData.MIDs) do
              for k, _ in pairs(midTable) do
                midTable[k] = nil
              end
            end
            markData.MIDs = nil
          end
          if markData.MIDs_V3 then
            for meshStr, midTable in pairs(markData.MIDs_V3) do
              for k, _ in pairs(midTable) do
                midTable[k] = nil
              end
            end
            markData.MIDs_V3 = nil
          end
          pcall(function()
            local eObj = markData.enemy
            if Valid(eObj) then
              if eObj.Replay_SetVisiableOfFrameUI then
                eObj:Replay_SetVisiableOfFrameUI(false)
              end
              local uiComp = eObj.EnemyFrameUI or type(eObj.GetEnemyFrameUI) == "function" and eObj:GetEnemyFrameUI()
              if Valid(uiComp) then
                if type(uiComp.SetVisibility) == "function" then
                  uiComp:SetVisibility(2)
                end
                if type(uiComp.SetHiddenInGame) == "function" then
                  uiComp:SetHiddenInGame(true)
                end
              end
            end
            local PPM = Cached_PPM
            local avatarComp = Valid(eObj) and type(eObj.getAvatarComponent2) == "function" and eObj:getAvatarComponent2() or nil
            if Valid(avatarComp) and Valid(PPM) then
              PPM:EnableAvatarOutline(avatarComp, false)
            end
          end)
          markData.IsCleanedUp = true
        end
      end
    end
    if _G.LexusConfig.EspLoai7 and _G.LexusConfig.Esp7_SoLuong then
      _M_DrawCounter()
    elseif EnemyCounterWidget and slua.isValid(EnemyCounterWidget) then
      EnemyCounterWidget:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
    end
    if _G.LexusConfig.EspBomMaster and (_G.LexusConfig.EspItemBom or _G.LexusConfig.EspActiveBom) then
      pcall(function()
        local MyHUD = Cached_MyHUD
        if Valid(MyHUD) then
          if not _G.CachedGameplayStatics then
            _G.CachedGameplayStatics = import("GameplayStatics")
          end
          if not _G.CachedActorClass_ForBomb then
            _G.CachedActorClass_ForBomb = import("Actor")
          end
          if not _G.CachedProjArray then
            _G.CachedProjArray = slua.Array(UEnums.EPropertyClass.Object, _G.CachedActorClass_ForBomb)
          end
          if not _G.ActorBombCacheInit then
            _G.NonBombCache = setmetatable({}, {__mode = "k"})
            _G.BombCache = setmetatable({}, {__mode = "k"})
            _G.ActorBombCacheInit = true
          end
          local ui_util = require("client.common.ui_util")
          local gameInstance = ui_util and ui_util.GetGameInstance()
          if gameInstance and _G.CachedGameplayStatics then
            do
              local curTime = os.clock()
              if not _G.LastBombScanTime or curTime - _G.LastBombScanTime > 0.5 then
                _G.LastBombScanTime = curTime
                local allActors = _G.CachedGameplayStatics.GetAllActorsOfClass(gameInstance, _G.CachedActorClass_ForBomb, _G.CachedProjArray)
                local activeBombs = {}
                local itemBombs = {}
                if allActors then
                  for _, actor in pairs(allActors) do
                    if slua.isValid(actor) and not actor.bHidden and not actor.bTearOff and not _G.NonBombCache[actor] then
                      local bType = 0
                      local isItem = false
                      local isKnownBomb = _G.BombCache[actor]
                      if isKnownBomb then
                        bType = isKnownBomb.type
                        isItem = isKnownBomb.isItem
                      else
                        local nameLower
                        pcall(function()
                          nameLower = string.lower(type(actor.GetName) == "function" and actor:GetName() or tostring(actor))
                        end)
                        if nameLower then
                          if string.find(nameLower, "m79") or string.find(nameLower, "launcher") then
                            bType = 5
                          elseif string.find(nameLower, "smoke") then
                            bType = 2
                          elseif string.find(nameLower, "burn") or string.find(nameLower, "molotov") then
                            bType = 3
                          elseif string.find(nameLower, "flash") or string.find(nameLower, "stun") then
                            bType = 4
                          elseif string.find(nameLower, "grenade") then
                            bType = 1
                          end
                          if 0 < bType then
                            if string.find(nameLower, "projectile") or string.find(nameLower, "thrown") then
                              isItem = false
                            else
                              isItem = true
                              local shouldAdd = true
                              if bType == 3 and not string.find(nameLower, "pickup") and not string.find(nameLower, "wrapper") and not string.find(nameLower, "weapon") then
                                shouldAdd = false
                              elseif bType == 5 then
                                local attachParent
                                pcall(function()
                                  if type(actor.GetAttachParentActor) == "function" then
                                    attachParent = actor:GetAttachParentActor()
                                  end
                                end)
                                if slua.isValid(attachParent) then
                                  do
                                    local isHolding = false
                                    pcall(function()
                                      local curWeapon = type(attachParent.GetCurrentWeapon) == "function" and attachParent:GetCurrentWeapon() or attachParent.CurrentWeapon
                                      if curWeapon == actor then
                                        isHolding = true
                                      end
                                    end)
                                    if not isHolding then
                                      shouldAdd = false
                                    end
                                  end
                                end
                              end
                              if not shouldAdd then
                                bType = 0
                              end
                            end
                          end
                        end
                        if 0 < bType then
                          _G.BombCache[actor] = {type = bType, isItem = isItem}
                        else
                          _G.NonBombCache[actor] = true
                        end
                      end
                      if 0 < bType then
                        local isPendingKill = false
                        pcall(function()
                          if type(actor.IsPendingKill) == "function" then
                            isPendingKill = actor:IsPendingKill()
                          end
                        end)
                        if not isPendingKill then
                          if isItem then
                            table.insert(itemBombs, {act = actor, type = bType})
                          else
                            table.insert(activeBombs, {act = actor, type = bType})
                          end
                        else
                          _G.BombCache[actor] = nil
                        end
                      end
                    end
                  end
                end
                _G.CachedActiveBombs = activeBombs
                _G.CachedItemBombs = itemBombs
              end
              local curGameTime = 0
              pcall(function()
                curGameTime = _G.CachedGameplayStatics.GetTimeSeconds(gameInstance)
              end)
              
              local function DrawBombs(bombList, isItem, maxDist)
                if not bombList then
                  return
                end
                for _, item in ipairs(bombList) do
                  local bomb = item.act
                  local bType = item.type
                  if slua.isValid(bomb) and not bomb.bHidden then
                    do
                      local distM = 0
                      pcall(function()
                        distM = localPlayer:GetDistanceTo(bomb) / 100
                      end)
                      if 0 < distM and maxDist >= distM then
                        do
                          local displayName = ""
                          local bombColor = C_WHITE
                          local zOffset = isItem and 15 or 25
                          if bType == 1 then
                            displayName = "Boom"
                            bombColor = isItem and {
                              R = 255,
                              G = 100,
                              B = 100,
                              A = 255
                            } or C_RED
                          elseif bType == 2 then
                            displayName = "KH\195\147I"
                            bombColor = isItem and {
                              R = 200,
                              G = 200,
                              B = 200,
                              A = 255
                            } or C_WHITE
                          elseif bType == 3 then
                            displayName = "L\225\187\172A"
                            bombColor = isItem and {
                              R = 255,
                              G = 160,
                              B = 50,
                              A = 255
                            } or {
                              R = 255,
                              G = 100,
                              B = 0,
                              A = 255
                            }
                          elseif bType == 4 then
                            displayName = "M\195\153"
                            bombColor = isItem and {
                              R = 150,
                              G = 255,
                              B = 255,
                              A = 255
                            } or C_CYAN
                          elseif bType == 5 then
                            displayName = "\196\144\225\186\160N KH\195\147I"
                            bombColor = isItem and {
                              R = 150,
                              G = 255,
                              B = 150,
                              A = 255
                            } or {
                              R = 100,
                              G = 255,
                              B = 100,
                              A = 255
                            }
                          end
                          local text = string.format("%s [%dm]", displayName, math.floor(distM))
                          local shouldTimerRun = not isItem
                          if isItem then
                            pcall(function()
                              if bomb.bIsPinPulled or bomb.bPinPulled or type(bomb.IsPinPulled) == "function" and bomb:IsPinPulled() then
                                shouldTimerRun = true
                              end
                            end)
                          end
                          if shouldTimerRun and 0 < curGameTime then
                            local timeLeft = -1
                            pcall(function()
                              if bomb.ExplosionTime then
                                timeLeft = bomb.ExplosionTime - curGameTime
                              elseif bomb.ExplodeTime then
                                timeLeft = bomb.ExplodeTime - curGameTime
                              end
                            end)
                            if timeLeft == -1 or 100 < timeLeft then
                              _G.ActiveBombTimers = _G.ActiveBombTimers or {}
                              local bombId = tostring(bomb)
                              if not _G.ActiveBombTimers[bombId] then
                                _G.ActiveBombTimers[bombId] = curGameTime
                              end
                              local elapsed = curGameTime - _G.ActiveBombTimers[bombId]
                              local maxTime = bType == 1 and 7.0 or bType == 2 and 45.0 or bType == 3 and 12.0 or bType == 4 and 5.0 or 45.0
                              timeLeft = maxTime - elapsed
                            end
                            if timeLeft < 0 then
                              timeLeft = 0
                            end
                            if 0.1 < timeLeft then
                              text = string.format("%s (%.1fs)", text, timeLeft)
                            end
                          end
                          local dynamicScale = math.max(0.6, 1.1 - distM / maxDist)
                          MyHUD:AddDebugText(text, bomb, 0.06, {
                            X = 0,
                            Y = 0,
                            Z = zOffset
                          }, {
                            X = 0,
                            Y = 0,
                            Z = zOffset
                          }, bombColor, true, false, true, nil, dynamicScale, true)
                        end
                      end
                    end
                  end
                end
              end
              
              if not _G.LastClearTimer or curTime - _G.LastClearTimer > 1.0 then
                _G.LastClearTimer = curTime
                pcall(function()
                  if _G.ActiveBombTimers then
                    for k, v in pairs(_G.ActiveBombTimers) do
                      if 60.0 < curGameTime - v then
                        _G.ActiveBombTimers[k] = nil
                      end
                    end
                  end
                end)
              end
              if _G.LexusConfig.EspItemBom then
                DrawBombs(_G.CachedItemBombs, true, 50)
              end
              if _G.LexusConfig.EspActiveBom then
                DrawBombs(_G.CachedActiveBombs, false, 150)
              end
            end
          end
        end
      end)
    end
    if _G.LexusConfig.EspVehicle then
      pcall(function()
        local MyHUD = Cached_MyHUD
        if Valid(MyHUD) then
          if not _G.CachedGameplayStatics then
            _G.CachedGameplayStatics = import("GameplayStatics")
          end
          if not _G.CachedActorClass_ForVehicle then
            _G.CachedActorClass_ForVehicle = import("STExtraVehicleBase")
          end
          if not _G.CachedVehicleArray then
            _G.CachedVehicleArray = slua.Array(UEnums.EPropertyClass.Object, _G.CachedActorClass_ForVehicle)
          end
          local ui_util = require("client.common.ui_util")
          local gameInstance = ui_util and ui_util.GetGameInstance()
          if gameInstance and _G.CachedGameplayStatics then
            local curTime = os.clock()
            if not _G.LastVehicleScanTime or curTime - _G.LastVehicleScanTime > 1.0 then
              _G.LastVehicleScanTime = curTime
              local allVehicles = _G.CachedGameplayStatics.GetAllActorsOfClass(gameInstance, _G.CachedActorClass_ForVehicle, _G.CachedVehicleArray)
              local activeVehicles = {}
              if allVehicles then
                for _, veh in pairs(allVehicles) do
                  if slua.isValid(veh) and not veh.bHidden and not veh.bTearOff then
                    local isPendingKill = false
                    pcall(function()
                      if type(veh.IsPendingKill) == "function" then
                        isPendingKill = veh:IsPendingKill()
                      end
                    end)
                    if not isPendingKill then
                      do
                        local vehName = "Xe"
                        local hasDriver = false
                        pcall(function()
                          if type(veh.GetVehicleName) == "function" then
                            vehName = veh:GetVehicleName()
                          elseif veh.VehicleName then
                            vehName = veh.VehicleName
                          end
                          local driver = type(veh.GetDriver) == "function" and veh:GetDriver() or nil
                          if slua.isValid(driver) then
                            hasDriver = true
                          end
                        end)
                        local nameLower = string.lower(tostring(vehName) .. tostring(veh))
                        local displayName = "Xe"
                        if string.find(nameLower, "uaz") then
                          displayName = "UAZ"
                        elseif string.find(nameLower, "dacia") then
                          displayName = "Dacia"
                        elseif string.find(nameLower, "buggy") then
                          displayName = "Buggy"
                        elseif string.find(nameLower, "mirado") then
                          displayName = "Mirado"
                        elseif string.find(nameLower, "bike") or string.find(nameLower, "motor") then
                          displayName = "Motor"
                        elseif string.find(nameLower, "scooter") then
                          displayName = "Scooter"
                        elseif string.find(nameLower, "coupe") then
                          displayName = "Coupe RB"
                        elseif string.find(nameLower, "brdm") then
                          displayName = "BRDM"
                        elseif string.find(nameLower, "boat") or string.find(nameLower, "aquarail") then
                          displayName = "Thuy\225\187\129n"
                        elseif string.find(nameLower, "glider") then
                          displayName = "T\195\160u l\198\176\225\187\163n"
                        else
                          displayName = "Xe (" .. string.sub(vehName, 1, 8) .. ")"
                        end
                        table.insert(activeVehicles, {
                          act = veh,
                          name = displayName,
                          hasDriver = hasDriver
                        })
                      end
                    end
                  end
                end
              end
              _G.CachedVehicles = activeVehicles
            end
            if _G.CachedVehicles then
              for _, item in ipairs(_G.CachedVehicles) do
                local veh = item.act
                if slua.isValid(veh) and not veh.bHidden then
                  do
                    local isShow = false
                    if item.name == "Dacia" then
                      isShow = _G.LexusConfig.EspVeh_Dacia
                    elseif item.name == "UAZ" then
                      isShow = _G.LexusConfig.EspVeh_UAZ
                    elseif item.name == "Buggy" then
                      isShow = _G.LexusConfig.EspVeh_Buggy
                    elseif item.name == "Coupe RB" then
                      isShow = _G.LexusConfig.EspVeh_Coupe
                    elseif item.name == "Mirado" then
                      isShow = _G.LexusConfig.EspVeh_Mirado
                    elseif item.name == "Motor" or item.name == "Scooter" then
                      isShow = _G.LexusConfig.EspVeh_Motor
                    else
                      isShow = _G.LexusConfig.EspVeh_Other
                    end
                    if isShow then
                      local distM = 0
                      pcall(function()
                        distM = localPlayer:GetDistanceTo(veh) / 100
                      end)
                      if 0 < distM and distM <= 300 then
                        do
                          local text = string.format("%s [%dm]", item.name, math.floor(distM))
                          local vehColor = item.hasDriver and {
                            R = 255,
                            G = 50,
                            B = 50,
                            A = 255
                          } or {
                            R = 0,
                            G = 255,
                            B = 150,
                            A = 255
                          }
                          local dynamicScale = math.max(0.6, 1.1 - distM / 500)
                          MyHUD:AddDebugText(text, veh, 0.06, {
                            X = 0,
                            Y = 0,
                            Z = 50
                          }, {
                            X = 0,
                            Y = 0,
                            Z = 50
                          }, vehColor, true, false, true, nil, dynamicScale, true)
                        end
                      end
                    end
                  end
                end
              end
            end
          end
        end
      end)
    end
  end)
end

_G.LexusState.LoopToken = (_G.LexusState.LoopToken or 0) + 1
local myToken = _G.LexusState.LoopToken

local function ExpiredTick()
  if not _G.LexusNotifiedPopup then
    pcall(function()
      local Msg = require("client.slua.logic.common.logic_common_msg_box")
      if Msg and Msg.Show then
        Msg.Show(1, "MOD H\225\186\190T H\225\186\160N S\225\187\172 D\225\187\164NG", "PHI\195\138N B\225\186\162N MOD C\225\187\166A B\225\186\160N \196\144\195\131 H\225\186\190T H\225\186\160N!\nVUI L\195\146NG INBOX ADMIN \196\144\225\187\130 GIA H\225\186\160N.\nInbox Tele @Lion_ZG Zalo 09688699620 \196\144\225\187\131 Mua N\225\186\191u Ai \196\144\195\179 \196\144\195\163 B\195\161n Cho B\225\186\161n Th\225\187\169 N\195\160y Ngo\195\160i T\195\180i Th\195\172 Xin Ch\195\186c M\225\187\171ng B\225\186\161n \196\144\195\163 B\225\187\139 L\225\187\171a", function()
          local Web = require("client.slua.logic.url.logic_webview_sdk")
          if Web and Web.OpenURL then
            Web:OpenURL("https://t.me/Lion_ZG")
          end
        end, function()
        end, "INBOX CH\225\187\166 MOD", "\196\144\195\147NG")
        _G.LexusNotifiedPopup = true
      end
    end)
    if not _G.LexusNotifiedPopup then
      local okTicker, ticker = pcall(require, "common.time_ticker")
      if okTicker and ticker and ticker.AddTimerOnce then
        ticker.AddTimerOnce(2.0, ExpiredTick)
      end
    end
  end
end

local function FastTick()
  if isExpired then
    if not _G.LexusNotifiedExpire then
      Notify("MOD \196\144\195\131 H\225\186\190T H\225\186\160N! VUI L\195\146NG INBOX ADMIN \196\144\225\187\130 GIA H\225\186\160N!\nInbox Tele @Lion_ZG Zalo 09688699620 \196\144\225\187\131 Mua N\225\186\191u Ai \196\144\195\179 \196\144\195\163 B\195\161n Cho B\225\186\161n Th\225\187\169 N\195\160y Ngo\195\160i T\195\180i Th\195\172 Xin Ch\195\186c M\225\187\171ng B\225\186\161n \196\144\195\163 B\225\187\139 L\225\187\171a")
      _G.LexusNotifiedExpire = true
      ExpiredTick()
    end
    return
  end
  if myToken ~= _G.LexusState.LoopToken then
    return
  end
  pcall(MainLoop)
  local okTicker, ticker = pcall(require, "common.time_ticker")
  if okTicker and ticker and ticker.AddTimerOnce then
    ticker.AddTimerOnce(0.01, FastTick)
  end
end

if not isExpired then
  FastTick()
  Notify("B\225\186\161n \196\144ang Ch\198\161i Mod Vvip 4 C\225\187\167a T\195\180i N\225\186\191u Ch\198\176a C\195\179 Key Inbox Tele @Lion_ZG Zalo \196\144\225\187\131 Mua N\225\186\191u Ai \196\144\195\179 \196\144\195\163 B\195\161n Cho B\225\186\161n Th\225\187\169 N\195\160y Ngo\195\160i T\195\180i Th\195\172 Xin Ch\195\186c M\225\187\171ng B\225\186\161n \196\144\195\163 B\225\187\139 L\225\187\171a")
else
  FastTick()
end

local function InitAllModSystems()
  if isExpired then
    return
  end
  pcall(function()
    if _G.StartBypass_VIP_v3 then
      _G.StartBypass_VIP_v3()
    end
    if _G.InitializeAutoHeadHooks then
      _G.InitializeAutoHeadHooks()
    end
  end)
  local GameplayData = package.loaded["GameLua.GameCore.Data.GameplayData"] or require("GameLua.GameCore.Data.GameplayData")
  if not GameplayData then
    return
  end
  pcall(function()
    local LocalPlayer = GameplayData.GetPlayerCharacter and GameplayData.GetPlayerCharacter()
    if slua.isValid(LocalPlayer) and LocalPlayer.bHasShownDevNotice == nil then
      LocalPlayer.bHasShownDevNotice = false
      LocalPlayer.bHasShownExpiredNotice = false
      LocalPlayer.bIsDeadFlag = false
    end
  end)
end

if not isExpired then
  pcall(function()
    require("common.time_ticker").AddTimerOnce(0.5, InitAllModSystems)
  end)
end
_G.BaseAttachToIndex = {
  [201010] = 1,
  [201005] = 1,
  [201004] = 1,
  [201009] = 2,
  [201003] = 2,
  [201002] = 2,
  [201011] = 3,
  [201007] = 3,
  [201006] = 3,
  [204012] = 4,
  [204005] = 4,
  [204008] = 4,
  [204011] = 5,
  [204004] = 5,
  [204007] = 5,
  [204013] = 6,
  [204006] = 6,
  [204009] = 6,
  [203001] = 7,
  [203002] = 8,
  [203003] = 9,
  [203014] = 10,
  [203004] = 11,
  [203015] = 12,
  [203005] = 13,
  [202002] = 14,
  [202001] = 15,
  [202004] = 16,
  [202005] = 17,
  [202007] = 18,
  [202006] = 19,
  [205002] = 20,
  [205003] = 20,
  [205001] = 20,
  [203018] = 21,
  [204014] = 22
}
_G.VIP_Attachments = {
  [1101004236] = {
    1010042307,
    1010042306,
    1010042308,
    1010042304,
    1010042300,
    1010042305,
    1010042299,
    1010042298,
    1010042297,
    1010042296,
    1010042295,
    1010042294,
    0,
    1010042314,
    1010042309,
    1010042316,
    1010042317,
    1010042318,
    1010042310,
    1010042315,
    1010042319,
    0
  },
  [1101001116] = {
    1010011106,
    1010011107,
    1010011108,
    0,
    1010011109,
    1010011112,
    1010011105,
    1010011104,
    1010011103,
    0,
    1010011102,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0
  },
  [1101001128] = {
    1010011232,
    1010011233,
    1010011234,
    1010011228,
    1010011227,
    1010011229,
    1010011226,
    1010011225,
    1010011224,
    1010011223,
    1010011222,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0
  },
  [1101001154] = {
    1010011487,
    1010011488,
    1010011489,
    1010011493,
    1010011490,
    1010011494,
    1010011486,
    1010011485,
    1010011484,
    1010011483,
    1010011482,
    1010011497,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1010011498,
    0
  },
  [1101001174] = {
    1010011667,
    1010011668,
    1010011669,
    1010011673,
    1010011670,
    1010011674,
    1010011666,
    1010011665,
    1010011664,
    1010011663,
    1010011662,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0
  },
  [1101001213] = {
    1010012067,
    1010012068,
    1010012069,
    1010012072,
    1010012070,
    1010012073,
    1010012066,
    1010012065,
    1010012064,
    1010012063,
    1010012062,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1010012074,
    0
  },
  [1101001231] = {
    1010012267,
    1010012268,
    1010012269,
    1010012273,
    1010012272,
    1010012274,
    1010012266,
    1010012265,
    1010012264,
    1010012263,
    1010012262,
    1010012075,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1010012275,
    0
  },
  [1101001242] = {
    1010012357,
    1010012358,
    1010012359,
    1010012363,
    1010012362,
    1010012364,
    1010012356,
    1010012355,
    1010012354,
    1010012353,
    1010012352,
    1010012276,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1010012365,
    0
  },
  [1101001249] = {
    1010012437,
    1010012438,
    1010012439,
    1010012443,
    1010012442,
    1010012444,
    1010012436,
    1010012435,
    1010012434,
    1010012433,
    1010012432,
    1010012366,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1010012445,
    0
  },
  [1101001256] = {
    1010012588,
    1010012589,
    1010012590,
    1010012593,
    1010012592,
    1010012594,
    1010012587,
    1010012586,
    1010012585,
    1010012584,
    1010012583,
    1010012582,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1010012595,
    0
  },
  [1101001265] = {
    1010012698,
    1010012699,
    1010012700,
    1010012703,
    1010012702,
    1010012704,
    1010012697,
    1010012696,
    1010012695,
    1010012694,
    1010012693,
    1010012692,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1010012705,
    0
  },
  [1101001276] = {
    1010012698,
    1010012699,
    1010012700,
    1010012703,
    1010012702,
    1010012704,
    1010012697,
    1010012696,
    1010012695,
    1010012694,
    1010012693,
    1010012692,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1010012705,
    0
  },
  [1101002029] = {
    1010020249,
    1010020250,
    1010020255,
    1010020247,
    1010020246,
    1010020248,
    1010020240,
    1010020239,
    1010020238,
    1010020237,
    1010020236,
    1010020235,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1010020257,
    1010020256,
    1010020258
  },
  [1101002056] = {
    1010020519,
    0,
    0,
    1010020517,
    1010020516,
    1010020518,
    1010020500,
    1010020509,
    1010020508,
    1010020507,
    1010020506,
    1010020505,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0
  },
  [1101002081] = {
    1010020768,
    1010020769,
    1010020770,
    1010020766,
    1010020760,
    1010020767,
    1010020759,
    1010020758,
    1010020757,
    1010020756,
    1010020755,
    1010020776,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1010020775,
    1010020777,
    1010020778
  },
  [1101003070] = {
    1010030654,
    1010030653,
    1010030655,
    1010030649,
    1010030648,
    1010030650,
    1010030647,
    1010030646,
    1010030645,
    1010030644,
    1010030643,
    1010030642,
    0,
    1010030658,
    1010030656,
    1010030660,
    1010030662,
    1010030659,
    1010030657,
    0,
    1010030663,
    0
  },
  [1101003080] = {
    1010030754,
    1010030753,
    1010030755,
    1010030749,
    1010030748,
    1010030750,
    1010030747,
    1010030746,
    1010030745,
    1010030744,
    1010030743,
    1010030742,
    0,
    1010030758,
    1010030756,
    1010030760,
    1010030762,
    1010030759,
    1010030757,
    0,
    1010030763,
    0
  },
  [1101003099] = {
    1010030943,
    1010030944,
    1010030945,
    1010030939,
    1010030938,
    1010030942,
    1010030937,
    1010030936,
    1010030935,
    1010030934,
    1010030933,
    1010030932,
    0,
    1010030947,
    1010030946,
    1010030948,
    1010030949,
    1010030953,
    1010030952,
    0,
    1010030955,
    0
  },
  [1101003119] = {
    1010031139,
    1010031140,
    1010031142,
    1010031138,
    1010031137,
    1010031146,
    1010031136,
    1010031135,
    1010031134,
    1010031133,
    1010031132,
    0,
    0,
    1010031144,
    1010031143,
    0,
    0,
    0,
    1010031145,
    0,
    0,
    0
  },
  [1101003146] = {
    1010031229,
    1010031230,
    1010031237,
    1010031228,
    1010031227,
    1010031242,
    1010031226,
    1010031225,
    1010031224,
    1010031223,
    1010031222,
    0,
    0,
    1010031239,
    1010031238,
    0,
    0,
    0,
    1010031240,
    0,
    0,
    0
  },
  [1101003167] = {
    1010031609,
    1010031610,
    1010031613,
    1010031608,
    1010031607,
    1010031617,
    1010031606,
    1010031605,
    1010031604,
    1010031603,
    1010031602,
    1010031618,
    0,
    1010031615,
    1010031614,
    1010031620,
    1010031622,
    1010031619,
    1010031616,
    0,
    1010031623,
    0
  },
  [1101003181] = {
    1010031765,
    1010031764,
    1010031766,
    1010031759,
    1010031758,
    1010031763,
    1010031757,
    1010031756,
    1010031755,
    1010031754,
    1010031753,
    1010031752,
    0,
    1010031769,
    1010031767,
    1010031773,
    1010031774,
    1010031772,
    1010031768,
    0,
    1010031775,
    0
  },
  [1101003195] = {
    1010031912,
    1010031911,
    1010031913,
    1010031908,
    1010031907,
    1010031909,
    1010031906,
    1010031905,
    1010031904,
    1010031903,
    1010031902,
    1010031901,
    0,
    1010031916,
    1010031914,
    1010031918,
    1010031919,
    1010031917,
    1010031915,
    0,
    1010031921,
    0
  },
  [1101003208] = {
    1010032034,
    1010032033,
    1010032045,
    1010032029,
    1010032028,
    1010032032,
    1010032027,
    1010032026,
    1010032025,
    1010032024,
    1010032023,
    1010032022,
    0,
    1010032038,
    1010032036,
    1010032042,
    1010032043,
    1010032039,
    1010032037,
    0,
    1010032044,
    0
  },
  [1101004046] = {
    1010040474,
    1010040475,
    1010040476,
    1010040472,
    1010040471,
    1010040473,
    1010040470,
    1010040469,
    1010040468,
    1010040467,
    1010040466,
    1010040481,
    0,
    1010040479,
    1010040477,
    1010040482,
    1010040483,
    1010040484,
    1010040478,
    1010040480,
    1010040485,
    0
  },
  [1101004062] = {
    1010040578,
    1010040577,
    1010040579,
    1010040575,
    1010040570,
    1010040576,
    1010040569,
    1010040568,
    1010040567,
    1010040566,
    1010040565,
    1010040564,
    0,
    1010040585,
    1010040580,
    1010040587,
    1010040588,
    1010040589,
    1010040584,
    1010040586,
    1010040590,
    1010040594
  },
  [1101004098] = {
    1010040924,
    1010040926,
    1010040925,
    0,
    1010040937,
    1010040938,
    1010040935,
    1010040934,
    1010040929,
    1010040928,
    1010040927,
    0,
    0,
    1010040939,
    1010040945,
    0,
    0,
    0,
    1010040944,
    1010040936,
    0,
    0
  },
  [1101004138] = {
    1010041136,
    1010041137,
    1010041138,
    1010041134,
    1010041129,
    1010041135,
    1010041128,
    1010041127,
    1010041126,
    1010041125,
    1010041124,
    0,
    0,
    1010041145,
    1010041139,
    0,
    0,
    0,
    1010041144,
    1010041146,
    0,
    0
  },
  [1101004163] = {
    1010041570,
    1010041574,
    1010041575,
    1010041568,
    1010041567,
    1010041569,
    1010041566,
    1010041565,
    1010041564,
    1010041560,
    1010041554,
    0,
    0,
    1010041578,
    1010041576,
    0,
    0,
    0,
    1010041577,
    1010041579,
    0,
    0
  },
  [1101004201] = {
    1010041956,
    1010041957,
    1010041958,
    1010041950,
    1010041949,
    1010041955,
    1010041948,
    1010041947,
    1010041946,
    1010041945,
    1010041944,
    1010041967,
    0,
    1010041965,
    1010041959,
    0,
    0,
    0,
    1010041960,
    1010041966,
    0,
    0
  },
  [1101004209] = {
    1010042038,
    1010042037,
    1010042039,
    1010042035,
    1010042034,
    1010042036,
    1010042029,
    1010042028,
    1010042027,
    1010042026,
    1010042025,
    1010042024,
    0,
    1010042046,
    1010042044,
    1010042048,
    1010042049,
    1010042054,
    1010042045,
    1010042047,
    1010042055,
    0
  },
  [1101004218] = {
    1010042128,
    1010042127,
    1010042129,
    1010042125,
    1010042124,
    1010042126,
    1010042119,
    1010042118,
    1010042117,
    1010042116,
    1010042115,
    1010042114,
    0,
    1010042136,
    1010042134,
    1010042138,
    1010042139,
    1010042144,
    1010042135,
    1010042137,
    1010042145,
    0
  },
  [1101004226] = {
    1010042238,
    1010042237,
    1010042239,
    1010042235,
    1010042234,
    1010042236,
    1010042233,
    1010042232,
    1010042231,
    1010042219,
    1010042218,
    1010042217,
    0,
    1010042243,
    1010042241,
    1010042245,
    1010042246,
    1010042247,
    1010042242,
    1010042244,
    1010042248,
    0
  },
  [1101004246] = {
    1010042406,
    1010042407,
    1010042408,
    1010042404,
    1010042400,
    1010042405,
    1010042399,
    1010042398,
    1010042397,
    1010042396,
    1010042395,
    1010042394,
    0,
    1010042414,
    1010042409,
    1010042416,
    1010042417,
    1010042418,
    1010042410,
    1010042415,
    1010042419,
    1010042420
  },
  [1101005038] = {
    0,
    0,
    1010050327,
    1010050329,
    1010050328,
    1010050330,
    1010050326,
    1010050325,
    1010050324,
    1010050323,
    1010050322,
    1010050334,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0
  },
  [1101005052] = {
    0,
    0,
    1010050467,
    1010050469,
    1010050468,
    1010050470,
    1010050466,
    1010050465,
    1010050464,
    1010050463,
    1010050462,
    1010050473,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0
  },
  [1101005098] = {
    0,
    0,
    1010050928,
    1010050930,
    1010050929,
    1010050932,
    1010050927,
    1010050926,
    1010050925,
    1010050924,
    1010050923,
    1010050922,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0
  },
  [1101006062] = {
    1010060573,
    1010060572,
    1010060574,
    1010060564,
    1010060563,
    1010060571,
    1010060562,
    1010060561,
    1010060554,
    1010060553,
    1010060552,
    1010060551,
    0,
    1010060583,
    1010060581,
    1010060591,
    1010060592,
    1010060584,
    1010060582,
    0,
    1010060593,
    0
  },
  [1101006075] = {
    1010060702,
    1010060701,
    1010060703,
    1010060698,
    1010060697,
    1010060699,
    1010060696,
    1010060695,
    1010060694,
    1010060693,
    1010060692,
    1010060691,
    0,
    1010060706,
    1010060704,
    1010060708,
    1010060709,
    1010060707,
    1010060705,
    0,
    1010060711,
    0
  },
  [1101006085] = {
    1010060796,
    1010060795,
    1010060797,
    1010060793,
    1010060789,
    1010060794,
    1010060788,
    1010060787,
    1010060786,
    1010060785,
    1010060784,
    1010060783,
    0,
    1010060800,
    1010060798,
    1010060804,
    1010060805,
    1010060803,
    1010060799,
    0,
    1010060806,
    0
  },
  [1101007046] = {
    1010070410,
    1010070413,
    1010070414,
    1010070408,
    1010070407,
    1010070409,
    1010070406,
    1010070405,
    1010070404,
    1010070403,
    1010070402,
    1010070418,
    0,
    1010070417,
    1010070415,
    1010070420,
    1010070422,
    1010070419,
    1010070416,
    0,
    1010070423,
    0
  },
  [1101007062] = {
    1010070579,
    1010070578,
    1010070581,
    1010070576,
    1010070575,
    1010070577,
    1010070574,
    1010070573,
    1010070572,
    1010070571,
    1010070569,
    1010070568,
    0,
    1010070584,
    1010070582,
    1010070585,
    1010070586,
    1010070587,
    1010070583,
    0,
    1010070588,
    0
  },
  [1101007071] = {
    1010070663,
    1010070662,
    1010070664,
    1010070659,
    1010070658,
    1010070660,
    1010070657,
    1010070656,
    1010070655,
    1010070654,
    1010070653,
    1010070652,
    0,
    1010070667,
    1010070665,
    1010070668,
    1010070669,
    1010070670,
    1010070666,
    0,
    1010070672,
    0
  },
  [1101008051] = {
    1010080463,
    1010080464,
    1010080465,
    1010080459,
    1010080458,
    1010080462,
    1010080457,
    1010080456,
    1010080455,
    1010080454,
    1010080453,
    1010080452,
    0,
    1010080467,
    1010080466,
    1010080468,
    1010080469,
    1010080473,
    1010080472,
    0,
    1010080475,
    0
  },
  [1101008061] = {
    1010080563,
    1010080564,
    1010080565,
    1010080559,
    1010080558,
    1010080562,
    1010080557,
    1010080556,
    1010080555,
    1010080554,
    1010080553,
    0,
    0,
    1010080567,
    1010080566,
    0,
    0,
    0,
    1010080572,
    0,
    0,
    0
  },
  [1101008070] = {
    1010080609,
    1010080612,
    1010080613,
    1010080608,
    1010080607,
    1010080617,
    1010080606,
    1010080605,
    1010080604,
    1010080603,
    1010080602,
    0,
    0,
    1010080615,
    1010080614,
    0,
    0,
    0,
    1010080616,
    0,
    0,
    0
  },
  [1101008081] = {
    1010080740,
    1010080743,
    1010080745,
    1010080738,
    1010080737,
    1010080739,
    1010080736,
    1010080735,
    1010080734,
    1010080733,
    1010080732,
    1010080748,
    0,
    1010080747,
    1010080746,
    1010080750,
    1010080752,
    1010080749,
    1010080744,
    0,
    1010080753,
    0
  },
  [1101008104] = {
    1010080980,
    1010080982,
    1010080984,
    1010080978,
    1010080977,
    1010080979,
    1010080976,
    1010080975,
    1010080974,
    1010080973,
    1010080972,
    1010080992,
    0,
    1010080986,
    1010080985,
    1010080989,
    1010080987,
    1010080993,
    1010080983,
    0,
    1010080988,
    0
  },
  [1101008116] = {
    1010081110,
    1010081112,
    1010081114,
    1010081108,
    1010081107,
    1010081109,
    1010081106,
    1010081105,
    1010081104,
    1010081103,
    1010081102,
    0,
    0,
    1010081116,
    1010081115,
    0,
    0,
    0,
    1010081113,
    0,
    0,
    0
  },
  [1101008126] = {
    1010081210,
    1010081225,
    1010081226,
    1010081208,
    1010081207,
    1010081209,
    1010081206,
    1010081205,
    1010081204,
    1010081203,
    1010081202,
    1010081218,
    0,
    1010081217,
    1010081216,
    1010081219,
    1010081220,
    1010081222,
    1010081214,
    1010081228,
    1010081227,
    1010081229
  },
  [1101008136] = {
    1010081314,
    1010081315,
    1010081316,
    1010081312,
    1010081308,
    1010081313,
    1010081307,
    1010081306,
    1010081305,
    1010081304,
    1010081303,
    1010081302,
    0,
    1010081318,
    1010081317,
    1010081322,
    1010081323,
    1010081325,
    1010081324,
    0,
    1010081326,
    0
  },
  [1101008146] = {
    1010081401,
    1010081402,
    1010081403,
    1010081398,
    1010081397,
    1010081399,
    1010081396,
    1010081395,
    1010081394,
    1010081393,
    1010081392,
    1010081391,
    0,
    1010081405,
    1010081404,
    1010081406,
    1010081407,
    1010081409,
    1010081408,
    0,
    1010081411,
    0
  },
  [1101008154] = {
    1010081531,
    1010081532,
    1010081533,
    1010081528,
    1010081527,
    1010081529,
    1010081526,
    1010081525,
    1010081524,
    1010081523,
    1010081522,
    1010081521,
    0,
    1010081541,
    1010081534,
    1010081542,
    1010081543,
    1010081545,
    1010081544,
    0,
    1010081546,
    0
  },
  [1101008163] = {
    1010081582,
    1010081583,
    1010081584,
    1010081579,
    1010081578,
    1010081580,
    1010081577,
    1010081576,
    1010081575,
    1010081574,
    1010081573,
    1010081572,
    0,
    1010081586,
    1010081585,
    1010081587,
    1010081588,
    1010081590,
    1010081589,
    0,
    1010081592,
    0
  },
  [1101012033] = {
    1010120284,
    1010120285,
    1010120286,
    1010120280,
    1010120279,
    1010120283,
    1010120278,
    1010120277,
    1010120276,
    1010120275,
    1010120274,
    1010120273,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1010120287,
    0
  },
  [1101100012] = {
    1011000066,
    1011000067,
    1011000068,
    0,
    0,
    0,
    1011000058,
    1011000057,
    1011000056,
    1011000055,
    1011000054,
    1011000053,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1011000073,
    0
  },
  [1101102007] = {
    1011010025,
    1011010024,
    1011010026,
    1011010020,
    1011010019,
    1011010023,
    1011010018,
    1011010017,
    1011010016,
    1011010015,
    1011010014,
    1011010013,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1011010027,
    0
  },
  [1101102017] = {
    1011020027,
    1011020028,
    1011020029,
    1011020025,
    1011020024,
    1011020026,
    1011020019,
    1011020018,
    1011020017,
    1011020016,
    1011020015,
    1011020014,
    0,
    1011020036,
    1011020034,
    1011020038,
    1011020039,
    1011020044,
    1011020035,
    1011020037,
    1011020045,
    1011020047
  },
  [1101102025] = {
    1011020127,
    1011020128,
    1011020129,
    1011020125,
    1011020124,
    1011020126,
    1011020119,
    1011020118,
    1011020117,
    1011020116,
    1011020115,
    1011020114,
    0,
    1011020136,
    1011020134,
    1011020138,
    1011020139,
    1011020144,
    1011020135,
    1011020137,
    1011020145,
    0
  },
  [1101102041] = {
    1011020214,
    1011020215,
    1011020216,
    1011020212,
    1011020211,
    1011020213,
    1011020209,
    1011020208,
    1011020207,
    1011020206,
    1011020205,
    1011020204,
    0,
    1011020219,
    1011020217,
    1011020222,
    1011020223,
    1011020224,
    1011020218,
    1011020221,
    1011020225,
    1011020229
  },
  [1101102049] = {
    1011020356,
    1011020357,
    1011020358,
    1011020354,
    1011020350,
    1011020355,
    1011020349,
    1011020348,
    1011020347,
    1011020346,
    1011020345,
    1011020344,
    0,
    1011020364,
    1011020359,
    1011020366,
    1011020367,
    1011020368,
    1011020360,
    1011020365,
    1011020369,
    1011020370
  },
  [1101101007] = {
    1011020436,
    1011020437,
    1011020438,
    1011020434,
    1011020430,
    1011020435,
    1011020429,
    1011020428,
    1011020427,
    1011020426,
    1011020425,
    1011020424,
    0,
    1011020444,
    1011020439,
    1011020446,
    1011020447,
    1011020448,
    1011020440,
    1011020445,
    1011020449,
    1011020450
  },
  [1102001120] = {
    1020011137,
    1020011138,
    1020011139,
    1020011135,
    1020011134,
    1020011136,
    1020011133,
    1020011132,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1020011142,
    0,
    0
  },
  [1102001130] = {
    1020011247,
    1020011248,
    1020011249,
    1020011245,
    1020011244,
    1020011246,
    1020011243,
    1020011242,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1020011250,
    0,
    0
  },
  [1102002043] = {
    1020020372,
    1020020374,
    1020020373,
    1020020383,
    1020020380,
    1020020384,
    1020020379,
    1020020378,
    1020020377,
    1020020376,
    1020020375,
    1020020388,
    0,
    1020020385,
    1020020387,
    0,
    0,
    0,
    1020020386,
    0,
    0,
    0
  },
  [1102002061] = {
    1020020552,
    1020020554,
    1020020553,
    1020020563,
    1020020562,
    1020020564,
    1020020559,
    1020020558,
    1020020557,
    1020020556,
    1020020555,
    1020020578,
    0,
    1020020565,
    1020020567,
    1020020573,
    1020020574,
    1020020572,
    1020020566,
    0,
    1020020569,
    0
  },
  [1102002136] = {
    1020021314,
    1020021313,
    1020021315,
    1020021309,
    1020021308,
    1020021312,
    1020021307,
    1020021306,
    1020021305,
    1020021304,
    1020021303,
    1020021302,
    0,
    1020021318,
    1020021316,
    1020021323,
    1020021324,
    1020021322,
    1020021317,
    0,
    1020021325,
    0
  },
  [1102002424] = {
    1020024193,
    1020024192,
    1020024194,
    1020024189,
    1020024188,
    1020024190,
    1020024187,
    1020024186,
    1020024185,
    1020024184,
    1020024183,
    1020024182,
    0,
    1020024197,
    1020024195,
    1020024199,
    1020024200,
    1020024198,
    1020024196,
    0,
    1020024202,
    0
  },
  [1102003080] = {
    1020030755,
    1020030756,
    1020030758,
    0,
    1020030749,
    1020030754,
    1020030748,
    1020030747,
    1020030746,
    1020030745,
    1020030744,
    1020030764,
    0,
    1020030760,
    0,
    1020030759,
    1020030757,
    0,
    0,
    1020030765,
    0,
    0
  },
  [1102003100] = {
    1020030956,
    1020030957,
    1020030958,
    1020030954,
    1020030950,
    1020030955,
    1020030949,
    1020030948,
    1020030947,
    1020030946,
    1020030945,
    1020030944,
    0,
    1020030964,
    0,
    1020030960,
    1020030959,
    1020030965,
    0,
    1020030967,
    1020030966,
    1020030968
  },
  [1102005064] = {
    1020050588,
    1020050589,
    1020050590,
    0,
    0,
    0,
    1020050587,
    1020050586,
    1020050585,
    1020050584,
    1020050583,
    1020050582,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1020050592,
    0
  },
  [1103001101] = {
    1030010954,
    1030010955,
    1030010956,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1030010953,
    1030010952,
    1030010951,
    0,
    0,
    0,
    0,
    0,
    0,
    1030010957,
    0,
    1030010958
  },
  [1103001146] = {
    1030011344,
    1030011345,
    1030011346,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1030011343,
    1030011342,
    1030011341,
    0,
    0,
    0,
    0,
    0,
    0,
    1030011347,
    0,
    1030011348
  },
  [1103001154] = {
    1030011484,
    1030011485,
    1030011486,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1030011483,
    1030011482,
    1030011481,
    0,
    0,
    0,
    0,
    0,
    0,
    1030011487,
    0,
    1030011488
  },
  [1103001179] = {
    1030011738,
    1030011739,
    1030011741,
    0,
    0,
    0,
    1030011737,
    1030011736,
    1030011735,
    1030011734,
    1030011733,
    1030011732,
    1030011731,
    0,
    0,
    0,
    0,
    0,
    0,
    1030011742,
    1030011743,
    1030011744
  },
  [1103001191] = {
    1030011858,
    1030011859,
    1030011861,
    0,
    0,
    0,
    1030011857,
    1030011856,
    1030011855,
    1030011854,
    1030011853,
    1030011852,
    1030011851,
    0,
    0,
    0,
    0,
    0,
    0,
    1030011862,
    1030011863,
    1030011864
  },
  [1103001202] = {
    1030011948,
    1030011949,
    1030011950,
    0,
    0,
    0,
    1030011947,
    1030011946,
    1030011945,
    1030011944,
    1030011943,
    1030011942,
    1030011941,
    0,
    0,
    0,
    0,
    0,
    0,
    1030011951,
    1030011952,
    1030011953
  },
  [1103002030] = {
    1030020245,
    1030020246,
    1030020247,
    1030020252,
    1030020249,
    1030020253,
    1030020258,
    1030020257,
    1030020256,
    1030020255,
    1030020244,
    1030020243,
    1030020242,
    0,
    0,
    0,
    0,
    0,
    0,
    1030020248,
    0,
    0
  },
  [1103002059] = {
    1030020544,
    1030020545,
    1030020546,
    1030020542,
    1030020539,
    1030020543,
    1030020538,
    1030020537,
    1030020536,
    1030020535,
    1030020534,
    1030020533,
    1030020532,
    0,
    0,
    0,
    0,
    0,
    0,
    1030020547,
    1030020548,
    0
  },
  [1103002087] = {
    1030020824,
    1030020825,
    1030020826,
    0,
    0,
    0,
    1030020818,
    1030020817,
    1030020816,
    1030020815,
    1030020814,
    1030020813,
    1030020812,
    0,
    0,
    0,
    0,
    0,
    0,
    1030020827,
    1030020828,
    0
  },
  [1103002106] = {
    1030021009,
    1030021010,
    1030021012,
    1030021015,
    1030021014,
    1030021016,
    1030021008,
    1030021007,
    1030021006,
    1030021005,
    1030021004,
    1030021003,
    1030021002,
    0,
    0,
    0,
    0,
    0,
    0,
    1030021013,
    1030021017,
    0
  },
  [1103002113] = {
    1030021079,
    1030021080,
    1030021082,
    1030021085,
    1030021084,
    1030021086,
    1030021078,
    1030021077,
    1030021076,
    1030021075,
    1030021074,
    1030021073,
    1030021072,
    0,
    0,
    0,
    0,
    0,
    0,
    1030021083,
    1030021087,
    0
  },
  [1103003022] = {
    1030030165,
    1030030166,
    1030030167,
    1030030172,
    1030030169,
    1030030173,
    0,
    0,
    0,
    0,
    1030030164,
    1030030163,
    1030030162,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0
  },
  [1103003030] = {
    1030030256,
    1030030257,
    1030030258,
    1030030254,
    1030030253,
    1030030255,
    1030030248,
    1030030247,
    1030030246,
    1030030245,
    1030030244,
    1030030243,
    1030030242,
    0,
    0,
    0,
    0,
    0,
    0,
    1030030259,
    1030030249,
    0
  },
  [1103003042] = {
    1030030374,
    1030030375,
    1030030376,
    1030030372,
    1030030369,
    1030030373,
    0,
    0,
    0,
    0,
    1030030364,
    1030030363,
    1030030362,
    0,
    0,
    0,
    0,
    0,
    0,
    1030030377,
    0,
    0
  },
  [1103003051] = {
    1030030458,
    1030030459,
    1030030460,
    1030030456,
    1030030455,
    1030030457,
    0,
    0,
    0,
    0,
    1030030454,
    1030030453,
    1030030452,
    0,
    0,
    0,
    0,
    0,
    0,
    1030030463,
    0,
    0
  },
  [1103003062] = {
    1030030568,
    1030030569,
    1030030570,
    1030030566,
    1030030565,
    1030030567,
    0,
    0,
    0,
    0,
    1030030564,
    1030030563,
    1030030562,
    0,
    0,
    0,
    0,
    0,
    0,
    1030030572,
    0,
    0
  },
  [1103003079] = {
    1030030744,
    1030030745,
    1030030746,
    1030030742,
    1030030740,
    1030030743,
    1030030738,
    1030030737,
    1030030736,
    1030030735,
    1030030734,
    1030030733,
    1030030732,
    0,
    0,
    0,
    0,
    0,
    0,
    1030030747,
    1030030739,
    0
  },
  [1103003087] = {
    1030030825,
    1030030826,
    1030030827,
    1030030823,
    1030030824,
    1030030824,
    1030030818,
    1030030817,
    1030030816,
    1030030815,
    1030030814,
    1030030813,
    1030030812,
    0,
    0,
    0,
    0,
    0,
    0,
    1030030828,
    1030030819,
    0
  },
  [1103004037] = {
    1030040315,
    1030040316,
    1030040317,
    1030040325,
    1030040324,
    1030040323,
    0,
    0,
    0,
    0,
    1030040314,
    1030040313,
    1030040312,
    1030040327,
    1030040326,
    0,
    0,
    0,
    1030040328,
    1030040329,
    0,
    0
  },
  [1103006030] = {
    1030060245,
    1030060246,
    1030060247,
    0,
    1030060253,
    1030060252,
    0,
    0,
    0,
    0,
    1030060244,
    1030060243,
    1030060242,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0
  },
  [1103007028] = {
    1030070233,
    1030070234,
    1030070235,
    1030070226,
    1030070225,
    1030070227,
    1030070218,
    1030070217,
    1030070216,
    1030070215,
    1030070214,
    1030070213,
    1030070212,
    0,
    0,
    0,
    0,
    0,
    0,
    1030070236,
    1030070219,
    0
  },
  [1103012010] = {
    0,
    0,
    0,
    0,
    0,
    0,
    1030120038,
    1030120037,
    1030120036,
    1030120035,
    1030120034,
    1030120033,
    1030120032,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0
  },
  [1103012019] = {
    0,
    0,
    0,
    0,
    0,
    0,
    1030120138,
    1030120137,
    1030120136,
    1030120135,
    1030120134,
    1030120133,
    1030120132,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0
  },
  [1103012031] = {
    0,
    0,
    0,
    0,
    0,
    0,
    1030120258,
    1030120257,
    1030120256,
    1030120255,
    1030120254,
    1030120253,
    1030120252,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0
  },
  [1103012039] = {
    0,
    0,
    0,
    0,
    0,
    0,
    1030120339,
    1030120338,
    1030120337,
    1030120336,
    1030120335,
    1030120334,
    1030120333,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0
  },
  [1103102007] = {
    1031020026,
    1031020027,
    1031020028,
    1031020024,
    1031020023,
    1031020025,
    1031020019,
    1031020018,
    1031020017,
    1031020016,
    1031020015,
    1031020014,
    1031020013,
    0,
    0,
    0,
    0,
    0,
    0,
    1031020029,
    0,
    0
  },
  [1105001034] = {
    0,
    0,
    0,
    0,
    1050010287,
    1050010289,
    1050010286,
    1050010285,
    1050010284,
    1050010283,
    1050010282,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1050010292,
    0,
    0
  },
  [1105001048] = {
    0,
    0,
    0,
    1050010429,
    1050010428,
    1050010434,
    1050010427,
    1050010426,
    1050010425,
    1050010424,
    1050010423,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1050010435,
    0,
    1050010436
  },
  [1105001069] = {
    0,
    0,
    0,
    1050010639,
    1050010638,
    1050010640,
    1050010637,
    1050010636,
    1050010635,
    1050010634,
    1050010633,
    1050010645,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1050010643,
    1050010646,
    1050010644
  },
  [1105002091] = {
    0,
    0,
    0,
    0,
    0,
    0,
    1050020847,
    1050020846,
    1050020845,
    1050020844,
    1050020843,
    1050020842,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1050020848
  },
  [1105010019] = {
    0,
    0,
    0,
    0,
    0,
    0,
    1050100144,
    1050100143,
    1050100142,
    1050100141,
    1050100139,
    1050100138,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0
  },
  [1101006098] = {
    1010060925,
    1010060926,
    1010060927,
    1010060919,
    0,
    1010060924,
    1010060918,
    1010060917,
    1010060916,
    1010060915,
    1010060914,
    1010060913,
    0,
    1010060930,
    1010060928,
    1010060929,
    1010060935,
    1010060934,
    1010060933,
    0,
    1010060936,
    0
  },
  [1101006106] = {
    1010061004,
    1010061005,
    1010061006,
    1010060999,
    1010061000,
    1010061003,
    1010060998,
    1010060997,
    1010060996,
    1010060995,
    1010060994,
    1010060993,
    0,
    1010061009,
    1010061007,
    1010061008,
    1010061014,
    1010061013,
    1010061010,
    0,
    1010061015,
    0
  }
}
do
  local cached_GameplayStatics, cached_PlayerTombBox, cached_ActorClass
  _G.NeedCheckDeadBoxTimer = 0
  
  function _G.DeadBox_TemperRequest(PlayerController)
    if not _G.LexusConfig.SkinDeadBox or _G.NeedCheckDeadBoxTimer <= 0 then
      return
    end
    local curTime = os.clock()
    if _G.LastCheckDeadBoxTime and curTime - _G.LastCheckDeadBoxTime < 2.0 then
      return
    end
    _G.LastCheckDeadBoxTime = curTime
    _G.NeedCheckDeadBoxTimer = _G.NeedCheckDeadBoxTimer - 1
    local PlayerCharacter = PlayerController:GetPlayerCharacterSafety()
    if not slua.isValid(PlayerCharacter) then
      return
    end
    if not cached_GameplayStatics then
      cached_GameplayStatics = import("GameplayStatics")
      cached_ActorClass = import("Actor")
      cached_PlayerTombBox = import("PlayerTombBox")
    end
    if not _G.CachedActorArray_DB then
      _G.CachedActorArray_DB = slua.Array(UEnums.EPropertyClass.Object, cached_ActorClass)
    end
    local UI_Util = require("client.common.ui_util")
    local GameInstance = UI_Util and UI_Util.GetGameInstance()
    if not GameInstance or not cached_GameplayStatics then
      return
    end
    local myPlayerKey = PlayerController.PlayerKey
    local currentBoxSkinId = 0
    pcall(function()
      local curVeh = PlayerCharacter.CurrentVehicle or type(PlayerCharacter.GetCurrentVehicle) == "function" and PlayerCharacter:GetCurrentVehicle()
      if slua.isValid(curVeh) and _G.CurrentEquipVehicleID and _G.CurrentEquipVehicleID ~= 0 then
        currentBoxSkinId = tonumber(tostring(_G.CurrentEquipVehicleID) .. "1") or 0
      else
        local curWeapon = PlayerCharacter.GetCurrentWeapon and PlayerCharacter:GetCurrentWeapon() or PlayerCharacter.CurrentWeapon
        if slua.isValid(curWeapon) then
          local defineIDObj = curWeapon.GetItemDefineID and curWeapon:GetItemDefineID()
          local curWeaponID = defineIDObj and slua.isValid(defineIDObj) and defineIDObj.TypeSpecificID or 0
          if 0 < curWeaponID and _G.AddOutfitLastAppliedSkin and _G.AddOutfitLastAppliedSkin[curWeaponID] then
            local skinID = _G.AddOutfitLastAppliedSkin[curWeaponID]
            if skinID and 1000000 < skinID then
              currentBoxSkinId = skinID
            end
          end
        end
      end
    end)
    if currentBoxSkinId == 0 then
      return
    end
    local deadBoxes = cached_GameplayStatics.GetAllActorsOfClass(GameInstance, cached_PlayerTombBox, _G.CachedActorArray_DB)
    if not deadBoxes then
      return
    end
    local count = type(deadBoxes.Num) == "function" and deadBoxes:Num() or #deadBoxes
    for i = 1, count do
      local deadBoxActor = type(deadBoxes.Get) == "function" and deadBoxes:Get(i - 1) or deadBoxes[i]
      if slua.isValid(deadBoxActor) and not deadBoxActor.bIsTDSkinApplied then
        local damageCauser = deadBoxActor.DamageCauser
        if slua.isValid(damageCauser) and damageCauser.PlayerKey == myPlayerKey then
          local DeadBoxAvatarComponent = deadBoxActor.DeadBoxAvatarComponent_BP
          if slua.isValid(DeadBoxAvatarComponent) then
            pcall(function()
              DeadBoxAvatarComponent:ResetItemAvatar()
              DeadBoxAvatarComponent:PreChangeItemAvatar(currentBoxSkinId)
              DeadBoxAvatarComponent:SyncChangeItemAvatar(currentBoxSkinId)
            end)
            deadBoxActor.bIsTDSkinApplied = true
          end
        end
      end
    end
  end
  
  local F = {}
  local DEBUG = false
  
  function F.log(...)
    if DEBUG then
      print("[AddOutfit]", ...)
    end
  end
  
  local MATCH_CONFIG = {
    outfitRes = 0,
    hatRes = 0,
    maskRes = 0,
    glassRes = 0,
    tshirtRes = 0,
    pantsRes = 0,
    shoesRes = 0,
    bagRes = 0,
    helmetRes = 0,
    weaponSkins = {}
  }
  local ITEMS = {
    703029,
    703044,
    703046,
    703048,
    1400010,
    1400062,
    1400070,
    1400083,
    1400100,
    1400106,
    1400112,
    1400117,
    1400134,
    1407917,
    1400170,
    1400172,
    1400173,
    1400174,
    1400175,
    1400177,
    1400179,
    1400180,
    1400228,
    1400231,
    1400233,
    1400236,
    1400237,
    1400238,
    1400242,
    1400244,
    202408070,
    202408071,
    202408072,
    202408073,
    202408074,
    202408075,
    1407905,
    1407906,
    1407907,
    1407908,
    1407909,
    1407910,
    1407911,
    1407912,
    1407913,
    1407914,
    1407915,
    1407916,
    1410585,
    1101004163,
    1101004201,
    1101004209,
    1101004218,
    1101004226,
    1101004236,
    1101004246,
    1101004046,
    1101004062,
    1101004078,
    1101004086,
    1101004098,
    1101004138,
    1101001174,
    1101001213,
    1101001242,
    1101001265,
    1101001276,
    1101001063,
    1101001089,
    1101001103,
    1101001116,
    1101001128,
    1101001143,
    1101001154,
    1101001231,
    1101001249,
    1101001256,
    1101001042,
    1101001068,
    1101003146,
    1101003167,
    1101003227,
    1101003057,
    1101003070,
    1101003080,
    1101003099,
    1101003119,
    1101003188,
    1101003195,
    1101003208,
    1101003219,
    1101003173,
    1101003212,
    1101008081,
    1101008104,
    1101008146,
    1101008154,
    1101008051,
    1101008061,
    1101008070,
    1101008116,
    1101008126,
    1101008136,
    1101008163,
    1101008026,
    1101008036,
    1101006062,
    1101006085,
    1101006075,
    1101006033,
    1101006044,
    1101006067,
    1101005115,
    1101005038,
    1101005052,
    1101005098,
    1101005019,
    1101005025,
    1101005043,
    1101005082,
    1101005090,
    1101005105,
    1101007046,
    1101007062,
    1101007071,
    1101007025,
    1101007036,
    1101007079,
    1101009019,
    1101010029,
    1101012033,
    1101012009,
    1101012018,
    1101012024,
    1101012039,
    1101100012,
    1101100018,
    1101100028,
    1101101007,
    1101102025,
    1101102041,
    1101102049,
    1101102007,
    1101102017,
    1101102032,
    1102001120,
    1102001130,
    1102001024,
    1102001036,
    1102001058,
    1102001069,
    1102001089,
    1102001103,
    1102001102,
    1102002438,
    1102002446,
    1102002043,
    1102002061,
    1102002136,
    1102002424,
    1102002053,
    1102002070,
    1102002090,
    1102002112,
    1102002117,
    1102002129,
    1102002143,
    1102003080,
    1102003100,
    1102003020,
    1102003031,
    1102003039,
    1102003052,
    1102003065,
    1102003072,
    1102003090,
    1102003111,
    1102004018,
    1102004034,
    1102004048,
    1102005064,
    1102005007,
    1102005020,
    1102005041,
    1102005052,
    1102005057,
    1102005072,
    1102005078,
    1102005084,
    1102007019,
    1102007022,
    1102008006,
    1102105012,
    1102105028,
    1102105018,
    1103001202,
    1103001060,
    1103001079,
    1103001101,
    1103001129,
    1103001146,
    1103001154,
    1103001179,
    1103001191,
    1103001085,
    1103001160,
    1103001183,
    1103002030,
    1103002059,
    1103002087,
    1103002106,
    1103002156,
    1103002049,
    1103002047,
    1103002094,
    1103002119,
    1103003022,
    1103003030,
    1103003042,
    1103003051,
    1103003062,
    1103003079,
    1103003087,
    1103003099,
    1103003092,
    1103004037,
    1103004046,
    1103004058,
    1103004080,
    1103004087,
    1103005024,
    1103005048,
    1103009022,
    1103009037,
    1103009051,
    1103009042,
    1103006030,
    1103006046,
    1103006058,
    1103006063,
    1103006075,
    1103007028,
    1103007020,
    1103007038,
    1103007043,
    1103012010,
    1103012019,
    1103012031,
    1103012039,
    1103012024,
    1103100007,
    1103102007,
    1103103007,
    1104001035,
    1104002022,
    1104002049,
    1104003026,
    1104003053,
    1104003037,
    1104003046,
    1104004035,
    1104004041,
    1104004051,
    1104004024,
    1104102004,
    1105001034,
    1105001048,
    1105001069,
    1105001088,
    1105001020,
    1105001054,
    1105001062,
    1105001075,
    1105002091,
    1105002018,
    1105002035,
    1105002058,
    1105002063,
    1105002071,
    1105002076,
    1105002083,
    1105002096,
    1105010019,
    1105010008,
    1105010026,
    1106008013,
    1106008022,
    1106011008,
    1106011003,
    1107001018,
    1107098003,
    1108001057,
    1108001064,
    1108001069,
    1108001081,
    1108001085,
    1108001098,
    1108001104,
    1108002059,
    1108004125,
    1108004160,
    1108004145,
    1108004283,
    1108004337,
    1108004356,
    1108004365,
    1108004377,
    1108004416,
    1108005050,
    1961007,
    1961010,
    1961012,
    1961013,
    1961014,
    1961015,
    1961147,
    1961148,
    1961149,
    1907054,
    1907058,
    1907059,
    1961016,
    1961017,
    1961018,
    1961029,
    1961030,
    1961031,
    1961032,
    1903074,
    1903075,
    1903076,
    1961020,
    1961021,
    1961024,
    1961025,
    1961144,
    1961145,
    1903079,
    1903080,
    1908066,
    1908067,
    1961041,
    1961042,
    1961043,
    1961044,
    1961045,
    1961046,
    1961047,
    1961151,
    1961152,
    1961153,
    1961048,
    1961049,
    1915005,
    1915006,
    1915007,
    1908084,
    1908085,
    1961051,
    1961052,
    1961053,
    1961054,
    1961055,
    1961056,
    1961057,
    1961137,
    1961138,
    1961139,
    1903200,
    1903201,
    1903233,
    1903234,
    1908094,
    1908095,
    1908129,
    1908130,
    1915008,
    1915009,
    1915031,
    1915032,
    1915033,
    1961038,
    1961039,
    1961040,
    1908075,
    1908076,
    1908077,
    1908078,
    1961036,
    1961037,
    1961050,
    1961136,
    1961150,
    1903088,
    1903089,
    1903090,
    1903189,
    1903190,
    1908086,
    1908088,
    1908089,
    1908188,
    1908189,
    1961062,
    1961063,
    1961064,
    1903218,
    1903219,
    1908108,
    1908109,
    1915021,
    1915022,
    1961058,
    1961059,
    1903210,
    1903211,
    1961068,
    1961069,
    1961060,
    1961061,
    1961065,
    1961066,
    1961067,
    1903220,
    1903221,
    1903222,
    1903223,
    1961140,
    1961141,
    1961142,
    1961143,
    1903071,
    1903072,
    1903073,
    1901073,
    1901074,
    1901075,
    1901076,
    1401000,
    1401001,
    1401002,
    1401003,
    1401005,
    1401006,
    1401007,
    1401008,
    1401009,
    1401010,
    1401011,
    1401012,
    1401013,
    1401014,
    1401015,
    1401016,
    1401017,
    1401018,
    1401019,
    1401020,
    1401021,
    1401022,
    1401023,
    1401024,
    1401025,
    1401026,
    1401027,
    1401028,
    1401029,
    1401031,
    1401032,
    1401033,
    1401034,
    1401035,
    1401036,
    1401037,
    1401038,
    1401039,
    1401040,
    1401041,
    1401043,
    1401044,
    1401045,
    1401046,
    1401047,
    1401048,
    1401050,
    1401051,
    1401052,
    1401053,
    1401054,
    1401055,
    1401056,
    1401057,
    1401059,
    1401060,
    1401061,
    1401062,
    1401063,
    1401064,
    1401065,
    1401066,
    1401067,
    1401068,
    1401071,
    1401072,
    1401074,
    1401085,
    1401086,
    1401087,
    1401088,
    1401089,
    1401090,
    1401091,
    1401092,
    1401094,
    1401095,
    1401096,
    1401097,
    1401098,
    1401100,
    1401102,
    1401103,
    1401104,
    1401106,
    1401107,
    1401108,
    1401109,
    1401111,
    1401112,
    1401113,
    1401115,
    1401117,
    1401119,
    1401122,
    1401124,
    1401125,
    1401127,
    1401128,
    1401129,
    1401130,
    1401131,
    1401133,
    1401134,
    1401135,
    1401137,
    1401138,
    1401139,
    1401140,
    1401141,
    1401142,
    1401145,
    1401146,
    1401147,
    1401148,
    1401149,
    1401150,
    1401151,
    1401152,
    1401153,
    1401154,
    1401155,
    1401156,
    1401157,
    1401159,
    1401160,
    1401161,
    1401163,
    1401164,
    1401165,
    1401167,
    1401168,
    1401169,
    1401170,
    1401171,
    1401174,
    1401177,
    1401178,
    1401179,
    1401181,
    1401182,
    1401183,
    1401184,
    1401186,
    1401187,
    1401188,
    1401189,
    1401190,
    1401191,
    1401192,
    1401193,
    1401194,
    1401195,
    1401196,
    1401197,
    1401198,
    1401200,
    1401201,
    1401204,
    1401205,
    1401208,
    1401209,
    1401210,
    1401212,
    1401213,
    1401215,
    1401216,
    1401217,
    1401218,
    1401219,
    1401220,
    1401221,
    1401222,
    1401223,
    1401224,
    1401225,
    1401227,
    1401228,
    1401231,
    1401232,
    1401233,
    1401234,
    1401235,
    1401236,
    1401237,
    1401238,
    1401239,
    1401240,
    1401241,
    1401242,
    1401243,
    1401244,
    1401245,
    1401246,
    1401247,
    1401248,
    1401249,
    1401250,
    1401252,
    1401254,
    1401255,
    1401256,
    1401257,
    1401258,
    1401259,
    1401260,
    1401261,
    1401262,
    1401263,
    1401264,
    1401265,
    1401266,
    1401267,
    1401268,
    1401269,
    1401270,
    1401271,
    1401272,
    1401273,
    1401274,
    1401275,
    1401276,
    1401277,
    1401278,
    1401280,
    1401281,
    1401282,
    1401283,
    1401284,
    1401285,
    1401286,
    1401287,
    1401289,
    1401290,
    1401291,
    1401292,
    1401294,
    1401295,
    1401296,
    1401298,
    1401299,
    1401300,
    1401301,
    1401302,
    1401303,
    1401308,
    1401309,
    1401310,
    1401311,
    1401312,
    1401313,
    1401314,
    1401315,
    1401316,
    1401317,
    1401318,
    1401319,
    1401320,
    1401323,
    1401324,
    1401325,
    1401326,
    1401330,
    1401332,
    1401334,
    1401335,
    1401336,
    1401337,
    1401338,
    1401339,
    1401340,
    1401343,
    1401345,
    1401346,
    1401347,
    1401349,
    1401351,
    1401353,
    1401355,
    1401356,
    1401357,
    1401360,
    1401361,
    1401362,
    1401363,
    1401364,
    1401365,
    1401366,
    1401367,
    1401368,
    1401369,
    1401370,
    1401371,
    1401372,
    1401373,
    1401374,
    1401375,
    1401376,
    1401377,
    1401378,
    1401379,
    1401380,
    1401381,
    1401382,
    1401383,
    1401385,
    1401386,
    1401387,
    1401388,
    1401389,
    1401390,
    1401391,
    1401392,
    1401393,
    1401394,
    1401395,
    1401396,
    1401397,
    1401398,
    1401399,
    1401400,
    1401401,
    1401402,
    1401403,
    1401404,
    1401405,
    1401406,
    1401407,
    1401408,
    1401409,
    1401410,
    1401411,
    1401412,
    1401413,
    1401416,
    1401417,
    1401418,
    1401419,
    1401420,
    1401421,
    1401422,
    1401423,
    1401424,
    1401425,
    1401426,
    1401427,
    1401428,
    1401429,
    1401430,
    1401431,
    1401432,
    1401433,
    1401434,
    1401435,
    1401436,
    1401437,
    1401438,
    1401439,
    1401440,
    1401441,
    1401442,
    1401443,
    1401444,
    1401445,
    1401446,
    1401447,
    1401448,
    1401449,
    1401450,
    1401451,
    1401452,
    1401453,
    1401454,
    1401455,
    1401456,
    1401457,
    1401458,
    1401459,
    1401460,
    1401461,
    1401462,
    1401463,
    1401464,
    1401465,
    1401466,
    1401467,
    1401468,
    1401469,
    1401470,
    1401471,
    1401472,
    1401473,
    1401474,
    1401475,
    1401476,
    1401477,
    1401478,
    1401479,
    1401480,
    1401481,
    1401482,
    1401483,
    1401484,
    1401485,
    1401486,
    1401487,
    1401488,
    1401489,
    1401490,
    1401491,
    1401492,
    1401493,
    1401494,
    1401495,
    1401496,
    1401497,
    1401498,
    1401499,
    1401500,
    1401511,
    1401513,
    1401515,
    1401516,
    1401517,
    1401519,
    1401520,
    1401521,
    1401526,
    1401527,
    1401528,
    1401529,
    1401530,
    1401531,
    1401532,
    1401534,
    1401538,
    1401540,
    1401541,
    1401542,
    1401543,
    1401544,
    1401545,
    1401546,
    1401547,
    1401548,
    1401549,
    1401551,
    1401554,
    1401555,
    1401556,
    1401610,
    1401611,
    1401613,
    1401615,
    1401616,
    1401617,
    1401618,
    1401619,
    1401620,
    1401621,
    1401622,
    1401623,
    1401624,
    1401625,
    1401628,
    1401629,
    1401811,
    1401813,
    1401814,
    1401815,
    1401816,
    1401817,
    1401820,
    1401822,
    1401823,
    1401824,
    1401826,
    1401827,
    1401828,
    1401829,
    1401832,
    1401833,
    1401835,
    1401836,
    1401837,
    1401838,
    1401839,
    1401840,
    1401841,
    1401842,
    1401843,
    1401844,
    1401845,
    1401846,
    4151001,
    4151002,
    4151003,
    4151004,
    4151006,
    4151010,
    4151012,
    4151013,
    4151014,
    4151015,
    4151017,
    4151018,
    4151019,
    4151020,
    4151021,
    4151022,
    4151023,
    4151024,
    4151025,
    4151026,
    4151027,
    4151028,
    4151029,
    4151030,
    4151031,
    4151032,
    4151034,
    4151035,
    4151036,
    4151037,
    4151038,
    4151040,
    4151041,
    4151042,
    4151043,
    4151044,
    4151045,
    4151046,
    4151056,
    4151057,
    4151058,
    4151059,
    4151060,
    4151061,
    4151062,
    4151063,
    4151064,
    4151065,
    4151066,
    4151067,
    4151068,
    4151069,
    4151070,
    4151071,
    4151072,
    4151073,
    4151074,
    4151075,
    4151076,
    4151077,
    4151078,
    4151079,
    4151080,
    4151083,
    4151084,
    4151085,
    4151086,
    4151087,
    4151089,
    4151090,
    4151091,
    4151092,
    4151093,
    4151094,
    4151095,
    4151096,
    4151097,
    4151098,
    4151099,
    4151103,
    4151104,
    4151105,
    4151106,
    4151107,
    4151108,
    4151109,
    4151110,
    4151111,
    4151112,
    4151113,
    4151114,
    4151115,
    4151117,
    4151118,
    4151119,
    4151120,
    4151121,
    4151122,
    4151123,
    4151124,
    4151125,
    4151126,
    4151127,
    4151128,
    4151129,
    4151130,
    4151131,
    4151132,
    4151133,
    4151134,
    4151135,
    4151138,
    4151139,
    4151140,
    4151141,
    4151142,
    4151143,
    202408087,
    202408061,
    1102001001,
    4152031,
    4152035,
    4152036,
    4152037,
    4152038,
    4152039,
    4152041,
    4152042,
    4152043,
    4152044,
    4152045,
    4152046,
    4152058,
    4152059,
    4152060,
    4152061,
    4152063,
    4152066,
    4152067,
    4152068,
    4152069,
    4152070,
    4152076,
    4152077,
    4152078,
    4152079,
    4152080,
    4152092,
    4152093,
    4152094,
    4152095,
    4152096,
    4152097,
    4152098,
    4152099,
    4152116,
    1407895,
    1407856,
    1405628,
    1406469,
    1405870,
    1407140,
    1407142,
    1407141,
    1407550,
    1406638,
    1406641,
    1406872,
    1406971,
    1407103,
    1407219,
    1407366,
    1407512,
    1407625,
    1407667,
    1408136,
    1408143,
    1408150,
    1407870,
    1407871,
    1407812,
    1407758,
    1407286,
    1407329,
    1407391,
    1407392,
    1407387,
    1407440,
    1406985,
    1407470,
    1407471,
    1407522,
    1407330,
    1407523,
    1407558,
    1407559,
    1407572,
    1407682,
    1407695,
    1407696,
    1407632,
    1407573,
    1406398,
    1406399,
    1406482,
    1406483,
    1406555,
    1406573,
    1406574,
    1406656,
    1406657,
    1406742,
    1406744,
    1406789,
    1406823,
    1406824,
    1406897,
    1407277,
    1406891,
    1405623,
    1400687,
    1407618,
    1406937,
    1406938,
    1406939,
    1406947,
    1406948,
    1406950,
    1406951,
    1406952,
    1406953,
    1406954,
    1407264,
    1407265,
    1407266,
    1407267,
    1407268,
    1407269,
    1407270,
    1407271,
    1406385,
    1406386,
    1406387,
    1406388,
    1406389,
    1407563,
    1407565,
    1407566,
    1407567,
    1407568,
    1407569,
    1407672,
    1407673,
    1407674,
    1407675,
    1407676,
    1407677,
    1407678,
    1407679,
    1406132,
    1406133,
    1406134,
    1406135,
    1406161,
    1406162,
    1406163,
    1406164,
    1406178,
    1406179,
    1406180,
    1406181,
    1407346,
    1407347,
    1407348,
    1407349,
    1407350,
    1407745,
    1407746,
    1407747,
    1407748,
    1407749,
    1407750,
    1407751,
    1407826,
    1407827,
    1407828,
    1407829,
    1407687,
    1407688,
    1406648,
    1406649,
    1406728,
    1406729,
    1406730,
    1406731,
    1407206,
    1407401,
    1407402,
    1407404,
    1407405,
    1407408,
    1407769,
    1407770,
    1407771,
    1407772,
    1407773,
    1407794,
    1407795,
    1407796,
    1407798,
    1407800,
    1407801,
    1407846,
    1407848,
    1407901,
    1407902,
    1405160,
    1405161,
    1405186,
    1405662,
    1405663,
    1406020,
    1406398,
    1406399,
    1406456,
    1406568,
    1406569,
    1406732,
    1406733,
    1406764,
    1400569,
    1400650,
    1400651,
    1404000,
    1404002,
    1404003,
    1404048,
    1404049,
    1404050,
    1404051,
    1404016,
    1404017,
    1404042,
    1404043,
    1404044,
    1404045,
    1404340,
    1403038,
    1403064,
    402001,
    402037,
    402043,
    402045,
    1400158,
    1402005,
    1403100,
    403010,
    403028,
    403181,
    403182,
    403183,
    403192,
    404006,
    404008,
    404013,
    404015,
    404026,
    404028,
    404084,
    404100,
    405001,
    405002,
    405019,
    405044,
    1400013,
    1404142,
    1404143,
    1404218,
    1404219,
    1404326,
    1404327,
    1404405,
    1404406,
    1404411,
    1404412,
    1404413,
    1404414,
    1404426,
    1404427,
    1404428,
    1404508,
    1400324,
    1400325,
    452001,
    452002,
    452003,
    12201301,
    12216101,
    12212201,
    12219207,
    12209001,
    12219561,
    12210001,
    12219022,
    12208801,
    12210801,
    12200701,
    12219242,
    12206001,
    12205401,
    12205201,
    12212601,
    12205601,
    12219208,
    12212001,
    12206801,
    12209801,
    12211401,
    12207001,
    12211801,
    12207901,
    12203401,
    12204001,
    12201801,
    12215601,
    12215532,
    12213201,
    12215529,
    12219053,
    12204601,
    12215701,
    12219003,
    12219004,
    12219009,
    12219216,
    1404198,
    1410085,
    1404366,
    1403137,
    1410480,
    1403028,
    1400158,
    40605011,
    1404323,
    1406001,
    1403002,
    1502001183,
    1502001194,
    1502001093,
    1502001305,
    1502001320,
    1502001105,
    1502001364,
    1502001373,
    1502001402,
    1502001403,
    1502001427,
    1502001443,
    1502001450,
    1502001471,
    1502001480,
    1502001490,
    1502001495,
    1502001001,
    1502001004,
    1502001005,
    1502001046,
    1502001058,
    1502001064,
    1502001073,
    1502001078,
    1502001086,
    1502001099,
    1502001115,
    1502001133,
    1502001145,
    1502001154,
    1502001175,
    1502001230,
    1502001248,
    1502001264,
    1502001276,
    1502001294,
    1502001301,
    1502001357,
    1502001381,
    1502001416,
    1502001453,
    1501001174,
    1501001220,
    1501001265,
    1501001548,
    1501001559,
    1501001567,
    1501001577,
    1501001607,
    1501001061,
    1501001062,
    1501001082,
    1501001112,
    1501001133,
    1501001243,
    1501001273,
    1501001304,
    1501001331,
    1501001340,
    1501001376,
    1501001400,
    1501001463,
    1501001476,
    1501001480,
    1501001487,
    1501001521,
    1501001539,
    1501001540,
    1501001554,
    1501001587,
    1501001597,
    1501001632,
    1501001643,
    1501001650,
    1501001683,
    1501001715,
    1501001720,
    1501001640,
    1501001024,
    1502001014,
    1502001439,
    1502001069,
    1502001023,
    1400092,
    1400101,
    1400122,
    1404191,
    1405128,
    1405129,
    140224445,
    140224445,
    1407961,
    1407962,
    1407963,
    1407964,
    1407965,
    1407966,
    1407967,
    1407968,
    1407969,
    1407970,
    1407971,
    1502001508,
    1502002508,
    1502003508,
    1411134,
    1411133,
    1411135,
    1403771,
    1403770,
    1407994,
    1407993,
    1101006106,
    1101006098,
    4151145,
    1903230,
    1903231,
    1903232,
    1908117,
    1908118,
    1908119,
    19116002,
    19116003,
    19116004,
    1961070,
    1961071,
    1961072,
    1961073,
    1408045,
    1408038,
    1407990,
    1407922,
    1407704,
    1400782,
    1407614,
    1407276,
    1410356,
    40605012,
    401035
  }
  local INS_BASE = 2000000000
  local PKG_SLOT = 3
  local MELEE_ID = 108
  local HAT_SUB = 401
  local MASK_SUB = 402
  local OUTFIT_SUB = 403
  local PANTS_SUB = 404
  local SHOES_SUB = 405
  local GLASS_SUB = 407
  local GLIDER_SUB = 415
  local GLOVES_SUB = 452
  local GLIDER_SUBS = {
    [413] = true,
    [414] = true,
    [415] = true
  }
  F.CUST_SLOT = {
    NONE = 0,
    HeadEquipemtSlot = 1,
    HairEquipemtSlot = 2,
    HatEquipemtSlot = 3,
    FaceEquipemtSlot = 4,
    ClothesEquipemtSlot = 5,
    PantsEquipemtSlot = 6,
    ShoesEquipemtSlot = 7,
    BackpackEquipemtSlot = 8,
    HelmetEquipemtSlot = 9,
    ArmorEquipemtSlot = 10,
    ParachuteEquipemtSlot = 11,
    GlassEquipemtSlot = 12,
    NightVisionEquipemtSlot = 13,
    BeardEquipemtSlot = 14,
    GlideEquipemtSlot = 15,
    HandEffectEquipemtSlot = 16,
    BackPack_PendantSlot = 17
  }
  _G.CustSlotType = F.CUST_SLOT
  local CHASSIS_LIGHT_SUB = 7302
  local CHASSIS_LIGHT_IDS = {
    [7302001] = true,
    [7302002] = true
  }
  local DEFAULT_CHASSIS_LIGHT = 7302002
  local PARACHUTE_SUB = 701
  local DEFAULT_PARACHUTE_RES = 703001
  local TAB_SUIT = 10
  local TAB_CLOTHES = 3
  local PAGE_AVATAR = 1
  local PAGE_VEHICLE = 6
  local PAGE_PARACHUTE = 5
  local HALL_THEME_TYPE = 202
  local SUBTYPE_DEFAULT_TAB = {
    [401] = 1,
    [402] = 2,
    [403] = 10,
    [404] = 4,
    [405] = 5,
    [407] = 14,
    [501] = 15,
    [504] = 15,
    [502] = 16,
    [505] = 16
  }
  local HAT_SUBS = {
    [401] = true
  }
  local HELMET_SUBS = {
    [502] = true,
    [505] = true
  }
  local HEAD_SUBS = {
    [401] = true
  }
  local BAG_SUBS = {
    [501] = true,
    [504] = true
  }
  local FACE_SUBS = {
    [402] = true,
    [407] = true
  }
  local BODY_SUBS = {
    [404] = true,
    [405] = true,
    [501] = true,
    [504] = true,
    [502] = true,
    [505] = true
  }
  local GUN_SUB = {
    [101] = true,
    [102] = true,
    [103] = true,
    [104] = true,
    [105] = true,
    [106] = true,
    [107] = true
  }
  local NET_OK = NetErrorCode_NONE or "ok"
  local R = {
    insToRes = {},
    resToIns = {},
    byWeapon = {}
  }
  local _matchApplied = false
  _G.AddOutfitPersist = _G.AddOutfitPersist or {
    path = nil,
    dirty = false,
    scheduled = false,
    loaded = nil,
    lastWritten = nil,
    configVehicleSlots = nil,
    configWeapons = nil,
    configSlots = nil,
    lobbyVehicleSubType = nil,
    lobbyVehicleIns = nil,
    lobbyVehicleResID = nil,
    hallThemeResID = nil,
    hallThemeIns = nil,
    configChassisLight = nil,
    configChassisLightMap = nil
  }
  local PERSIST = _G.AddOutfitPersist
  
  function F.persistMarkDirty()
  end
  
  local PERF = {
    lobbySynced = false,
    mappingsDirty = true,
    desiredSkins = nil,
    skinTarget = {},
    matchActive = false,
    lastBootstrapAt = 0,
    wearDoneThisMatch = false
  }
  local MATCH_TICK_SEC = 3.0
  local MATCH_MAX_SEC = 45.0
  local BOOTSTRAP_COOLDOWN = 2.0
  local INJECT_RETRY_MAX = 5
  local INJECT_RETRY_SEC = 3.0
  
  function F.lobbyState()
    _G.AddOutfitLobbyState = _G.AddOutfitLobbyState or {
      wardrobeRefreshed = false,
      reapplyScheduled = false,
      reapplyDone = false,
      outfitResolved = false,
      skinResolved = false,
      cachedOutfit = nil,
      cachedSkin = nil,
      injectRefreshGen = 0,
      lobbySynced = false
    }
    return _G.AddOutfitLobbyState
  end
  
  local LOBBY = setmetatable({}, {
    __index = function(_, k)
      return F.lobbyState()[k]
    end,
    __newindex = function(_, k, v)
      F.lobbyState()[k] = v
    end
  })
  
  function F.invalidateLobbyResolved()
    LOBBY.outfitResolved = false
    LOBBY.skinResolved = false
    LOBBY.cachedOutfit = nil
    LOBBY.cachedSkin = nil
  end
  
  function F.perfInvalidateLobby()
    LOBBY.lobbySynced = false
    PERF.mappingsDirty = true
    PERF.desiredSkins = nil
    for k in pairs(PERF.skinTarget) do
      PERF.skinTarget[k] = nil
    end
    F.invalidateLobbyResolved()
  end
  
  function F.cache()
    _G.AddOutfitEquippedCache = _G.AddOutfitEquippedCache or {
      outfitRes = nil,
      outfitIns = nil,
      hatRes = nil,
      hatIns = nil,
      maskRes = nil,
      maskIns = nil,
      glassRes = nil,
      glassIns = nil,
      tshirtRes = nil,
      tshirtIns = nil,
      pantsRes = nil,
      pantsIns = nil,
      shoesRes = nil,
      shoesIns = nil,
      bagRes = nil,
      bagIns = nil,
      helmetRes = nil,
      helmetIns = nil,
      weapons = {},
      vehicleSlots = {},
      hallThemeRes = nil,
      hallThemeIns = nil,
      parachuteRes = nil,
      parachuteIns = nil,
      gliderRes = nil,
      gliderIns = nil,
      glovesRes = nil,
      glovesIns = nil
    }
    return _G.AddOutfitEquippedCache
  end
  
  function F.cfg(resID)
    if not (resID and CDataTable) or not CDataTable.GetTableData then
      return nil
    end
    return CDataTable.GetTableData("Item", resID)
  end
  
  function F.subType(c)
    return c and (c.ItemSubType or c.itemSubType) or nil
  end
  
  function F.wardrobeTab(resID)
    local c = F.cfg(resID)
    return c and tonumber(c.WardrobeTab) or 0
  end
  
  function F.depotResID(v)
    return v and tonumber(v.resID or v.res_id) or nil
  end
  
  function F.resToCustSlot(resID, st)
    resID, st = tonumber(resID), tonumber(st)
    if not resID or resID <= 0 then
      return nil
    end
    st = st or F.subType(F.cfg(resID))
    if st == HAT_SUB or HAT_SUBS[st] then
      return F.CUST_SLOT.HatEquipemtSlot
    end
    if st == OUTFIT_SUB then
      return F.CUST_SLOT.ClothesEquipemtSlot
    end
    if st == PANTS_SUB then
      return F.CUST_SLOT.PantsEquipemtSlot
    end
    if st == SHOES_SUB then
      return F.CUST_SLOT.ShoesEquipemtSlot
    end
    if st == MASK_SUB then
      return F.CUST_SLOT.FaceEquipemtSlot
    end
    if st == GLASS_SUB then
      return F.CUST_SLOT.GlassEquipemtSlot
    end
    if st == GLOVES_SUB then
      return F.CUST_SLOT.HandEffectEquipemtSlot
    end
    if BAG_SUBS[st] then
      return F.CUST_SLOT.BackpackEquipemtSlot
    end
    if HELMET_SUBS[st] then
      return F.CUST_SLOT.HelmetEquipemtSlot
    end
    if F.isParachuteRes(resID) or st == PARACHUTE_SUB then
      return F.CUST_SLOT.ParachuteEquipemtSlot
    end
    if F.isGlideRes(resID) or GLIDER_SUBS[st] then
      return F.CUST_SLOT.GlideEquipemtSlot
    end
    return nil
  end
  
  function F.isSuitRes(resID)
    if F.subType(F.cfg(resID)) ~= OUTFIT_SUB then
      return false
    end
    return F.wardrobeTab(resID) ~= TAB_CLOTHES
  end
  
  function F.isTshirtRes(resID)
    return F.subType(F.cfg(resID)) == OUTFIT_SUB and F.wardrobeTab(resID) == TAB_CLOTHES
  end
  
  function F.weaponIdFromSkin(resID)
    local m = CDataTable and CDataTable.GetTableData and CDataTable.GetTableData("WeaponSkinMapping", resID)
    if not m then
      return nil
    end
    return m.WeaponID or m.WeaponId
  end
  
  function F.isValidWeaponId(weaponID)
    weaponID = tonumber(weaponID)
    if not weaponID or weaponID <= 0 then
      return false
    end
    if weaponID == MELEE_ID then
      return true
    end
    return 101000 <= weaponID and weaponID < 108000
  end
  
  function F.isValidWeaponPersistEntry(weaponID, resID)
    weaponID, resID = tonumber(weaponID), tonumber(resID)
    if not (F.isValidWeaponId(weaponID) and resID) or resID <= 0 then
      return false
    end
    if weaponID == resID then
      return false
    end
    if 1800000 <= resID and resID < 1810000 then
      return false
    end
    if 1900000 <= resID and resID < 2000000 then
      return false
    end
    if F.isInjectedRes(resID) then
      local wid = tonumber(F.weaponIdFromSkin(resID))
      return wid and wid == weaponID
    end
    local wid = tonumber(F.weaponIdFromSkin(resID))
    return wid and wid == weaponID
  end
  
  function F.sanitizeConfigWeapons(wmap)
    if type(wmap) ~= "table" then
      return {}
    end
    local clean = {}
    for wid, res in pairs(wmap) do
      wid, res = tonumber(wid), tonumber(res)
      if F.isValidWeaponPersistEntry(wid, res) then
        clean[wid] = res
      end
    end
    return clean
  end
  
  function F.indexWeaponSkin(resID, insID)
    resID, insID = tonumber(resID), tonumber(insID)
    if not resID or not insID then
      return
    end
    local c = F.cfg(resID)
    local st = F.subType(c)
    if not GUN_SUB[st] and st ~= MELEE_ID then
      return
    end
    local wid = F.weaponIdFromSkin(resID)
    wid = tonumber(wid)
    if not wid or wid <= 0 then
      return
    end
    R.byWeapon[wid] = R.byWeapon[wid] or {}
    R.byWeapon[wid][resID] = insID
  end
  
  function F.isInjectedIns(ins)
    return ins and R.insToRes[tonumber(ins)] ~= nil
  end
  
  function F.isInjectedRes(res)
    return res and R.resToIns[tonumber(res)] ~= nil
  end
  
  function F.isRoleWearOn(insID)
    insID = tonumber(insID)
    if not insID then
      return false
    end
    local on = false
    pcall(function()
      local AvatarData = require("client.logic.data.AvatarData")
      for _, v in pairs(AvatarData.GetRoleWear()) do
        if tonumber(v) == insID then
          on = true
          break
        end
      end
    end)
    return on
  end
  
  function F.isWeaponSkinRes(resID)
    resID = tonumber(resID)
    if not resID then
      return false
    end
    local st = F.subType(F.cfg(resID))
    return GUN_SUB[st] or st == MELEE_ID
  end
  
  function F.isWeaponSkinIns(insID)
    insID = tonumber(insID)
    if not insID then
      return false
    end
    local res = R.insToRes[insID]
    return res and F.isWeaponSkinRes(res)
  end
  
  function F.cleanArmoryPollution()
    pcall(function()
      local Arm = require("client.logic.armory.logic_armory")
      if not Arm.rsp_list then
        return
      end
      if Arm.rsp_list.install_list then
        for wid, entry in pairs(Arm.rsp_list.install_list) do
          local ins = tonumber(entry and entry.skin_id)
          if ins and not F.isWeaponSkinIns(ins) then
            Arm.rsp_list.install_list[wid] = nil
          end
        end
      end
      if Arm.rsp_list.skin_list then
        for wid, skins in pairs(Arm.rsp_list.skin_list) do
          if type(skins) == "table" then
            for resID in pairs(skins) do
              if not F.isWeaponSkinRes(tonumber(resID)) then
                skins[resID] = nil
              end
            end
          end
        end
      end
    end)
  end
  
  function F.depotSubType(insID, resID)
    resID = tonumber(resID) or tonumber(R.insToRes[insID])
    local st = F.subType(F.cfg(resID))
    if st then
      return st
    end
    local wd = require("client.slua.logic.wardrobe.wardrobe_data")
    local d = wd:GetHallDepotItemDataByInsID(insID)
    return d and tonumber(d.itemSubType)
  end
  
  function F.tryLocalWearByIns(insID)
    insID = tonumber(insID)
    if not insID then
      return false
    end
    if _G.LexusConfig and _G.LexusConfig.ModSkin == false then
      return false
    end
    local resID = R.insToRes[insID]
    local wd = require("client.slua.logic.wardrobe.wardrobe_data")
    local d = wd:GetHallDepotItemDataByInsID(insID)
    if not resID and d then
      resID = tonumber(d.resID or d.res_id)
    end
    if not resID or resID <= 0 then
      return false
    end
    local st = F.depotSubType(insID, resID)
    
    local function mapLocal()
      if not R.insToRes[insID] then
        R.insToRes[insID] = resID
        R.resToIns[resID] = insID
      end
    end
    
    if st == GLOVES_SUB then
      mapLocal()
      F.putOnGloves(insID)
      return true
    end
    F.clearItemExpire(d, insID, resID)
    F.ensureDepotItemValid(insID, resID)
    if F.isParachuteRes(resID) then
      mapLocal()
      return F.putOnParachute(insID)
    end
    if F.isGlideRes(resID) or GLIDER_SUBS[st] then
      mapLocal()
      return F.putOnGlider(insID)
    end
    if st == OUTFIT_SUB then
      mapLocal()
      if F.isSuitRes(resID) or F.wardrobeTab(resID) == TAB_SUIT then
        F.putOnOutfit(insID)
      else
        F.putOnRoleWear(insID)
      end
      return true
    end
    if st == HAT_SUB or HEAD_SUBS[st] then
      mapLocal()
      F.putOnHat(insID)
      return true
    end
    if FACE_SUBS[st] then
      mapLocal()
      F.putOnFaceAccessory(insID)
      return true
    end
    if BODY_SUBS[st] or HELMET_SUBS[st] then
      mapLocal()
      F.putOnRoleWear(insID)
      return true
    end
    if not F.isInjectedIns(insID) then
      return false
    end
    if GUN_SUB[st] then
      local wid = F.weaponIdFromSkin(resID)
      if wid then
        F.equipWeaponSkin(wid, insID)
      end
      return true
    end
    if st == MELEE_ID then
      F.equipWeaponSkin(MELEE_ID, insID)
      return true
    end
    if F.isHallThemeRes(resID) and (F.isInjectedIns(insID) or F.isInjectedRes(resID)) then
      mapLocal()
      return F.putOnHallTheme(insID)
    end
    if F.isVehicleRes(resID) and (F.isInjectedIns(insID) or F.isInjectedRes(resID)) then
      mapLocal()
      return F.putOnVehicle(insID)
    end
    return false
  end
  
  function F.isHallThemeRes(resID)
    local c = F.cfg(tonumber(resID))
    if not c then
      return false
    end
    local t = c.ItemType or c.itemType
    return t == HALL_THEME_TYPE
  end
  
  function F.isResourcesReady(resID)
    resID = tonumber(resID)
    if not resID or resID <= 0 then
      return false
    end
    if not F.isInjectedRes(resID) then
      return true
    end
    _G.AddOutfitResReady = _G.AddOutfitResReady or {}
    if _G.AddOutfitResReady[resID] then
      return true
    end
    local ready = false
    pcall(function()
      local PufferConst = require("client.slua.logic.download.puffer_const")
      local mgr = ModuleManager.GetModule(ModuleManager.CommonModuleConfig.puffer_odpak_manager)
      if mgr and mgr.GetStateByItemID then
        local st = mgr:GetStateByItemID(resID)
        ready = st == PufferConst.ENUM_DownloadState.Done
      end
    end)
    if ready then
      _G.AddOutfitResReady[resID] = true
    end
    return ready
  end
  
  function F.requestResourceDownload(resID)
    resID = tonumber(resID)
    if not resID or resID <= 0 or not F.isInjectedRes(resID) then
      return
    end
    if F.isResourcesReady(resID) then
      return
    end
    _G.AddOutfitDownloadQueued = _G.AddOutfitDownloadQueued or {}
    if _G.AddOutfitDownloadQueued[resID] then
      return
    end
    _G.AddOutfitDownloadQueued[resID] = true
    pcall(function()
      local PM = require("client.slua.logic.download.puffer.puffer_manager")
      local PufferConst = require("client.slua.logic.download.puffer_const")
      PM.Download(PufferConst.ENUM_DownloadType.ODPAK, {resID}, "AddOutfit", function()
        _G.AddOutfitDownloadQueued[resID] = nil
      end)
    end)
  end
  
  function F.ensureInjectedResources()
    for res in pairs(R.resToIns) do
      F.requestResourceDownload(tonumber(res))
    end
  end
  
  function F.restorePufferHooks()
    pcall(function()
      local mgr = ModuleManager.GetModule(ModuleManager.CommonModuleConfig.puffer_odpak_manager)
      if mgr and _G.AddOutfitPufferOrig then
        mgr.GetStateByItemID = _G.AddOutfitPufferOrig
      end
    end)
    pcall(function()
      local PM = require("client.slua.logic.download.puffer.puffer_manager")
      if PM and _G.AddOutfitPufferGetStateOrig then
        PM.GetState = _G.AddOutfitPufferGetStateOrig
      end
    end)
    pcall(function()
      local VAC = require("GameLua.GameCore.Module.Vehicle.Component.VehicleAvatarComponent")
      local vacImpl = VAC and VAC.__inner_impl
      if vacImpl and _G.AddOutfitVehOrigAssets then
        vacImpl.LuaIsAssetsAlreadyAvailable = _G.AddOutfitVehOrigAssets
      end
    end)
  end
  
  function F.invalidateSocialWearCache()
    local s = _G.AddOutfitSocialState
    if s then
      s.wearPatchKey, s.snapshotKey, s.fullSnapshot, s.lastHandSkin = nil, nil, nil, nil
    end
  end
  
  function F.clearWeaponEquippedMark(weaponID)
    _G.AddOutfitWeaponEquipped = _G.AddOutfitWeaponEquipped or {}
    if weaponID then
      _G.AddOutfitWeaponEquipped[tonumber(weaponID)] = nil
    else
      for k in pairs(_G.AddOutfitWeaponEquipped) do
        _G.AddOutfitWeaponEquipped[k] = nil
      end
    end
  end
  
  function F.isWeaponVisuallyEquipped(weaponID, insID)
    weaponID, insID = tonumber(weaponID), tonumber(insID)
    if not weaponID or not insID then
      return false
    end
    return _G.AddOutfitWeaponEquipped and _G.AddOutfitWeaponEquipped[weaponID] == insID
  end
  
  function F.saveWeaponToCache(weaponID, resID, insID)
    F.clearWeaponEquippedMark(weaponID)
    weaponID, resID, insID = tonumber(weaponID), tonumber(resID), tonumber(insID)
    if not F.isValidWeaponPersistEntry(weaponID, resID) then
      return
    end
    local cch = F.cache()
    cch.weapons[weaponID] = {
      resID = resID,
      insID = insID or 0
    }
    PERSIST.configWeapons = PERSIST.configWeapons or {}
    PERSIST.configWeapons[weaponID] = resID
    _G.AddOutfitLastAppliedSkin = {}
    _matchApplied = false
    F.perfInvalidateLobby()
    F.invalidateSocialWearCache()
    F.persistMarkDirty()
    F.log("\216\176\216\167\217\131\216\177\216\169 \216\179\217\131\217\134", weaponID, "\226\134\146", resID)
  end
  
  function F.cacheWeaponSkinFromIns(weaponID, insID)
    weaponID, insID = tonumber(weaponID), tonumber(insID)
    if not (weaponID and insID) or insID <= 0 then
      return
    end
    if F.isInjectedIns(insID) then
      F.saveWeaponToCache(weaponID, R.insToRes[insID], insID)
      return
    end
    pcall(function()
      local wd = require("client.slua.logic.wardrobe.wardrobe_data")
      local d = wd:GetValidHallDepotItemDataByInsID(insID) or wd:GetHallDepotItemDataByInsID(insID)
      if d and d.resID and tonumber(d.resID) > 0 then
        F.saveWeaponToCache(weaponID, tonumber(d.resID), insID)
      end
    end)
  end
  
  function F.saveEquip(resID, insID)
    resID, insID = tonumber(resID), tonumber(insID)
    if not resID or not insID then
      return
    end
    local c = F.cfg(resID)
    local st = F.subType(c)
    local cch = F.cache()
    if st == OUTFIT_SUB then
      if F.wardrobeTab(resID) == TAB_CLOTHES then
        cch.tshirtRes, cch.tshirtIns = resID, insID
        _G.AddOutfitLastLobbyTshirtRes = resID
        F.persistRememberSlot("tshirt", resID)
      else
        cch.outfitRes, cch.outfitIns = resID, insID
        _G.AddOutfitLastLobbyOutfitRes = resID
        F.persistRememberSlot("outfit", resID)
        F.invalidateSocialWearCache()
      end
    elseif st == HAT_SUB then
      cch.hatRes, cch.hatIns = resID, insID
      _G.AddOutfitLastLobbyHatRes = resID
      F.persistRememberSlot("hat", resID)
    elseif st == MASK_SUB then
      cch.maskRes, cch.maskIns = resID, insID
      _G.AddOutfitLastLobbyMaskRes = resID
      F.persistRememberSlot("mask", resID)
    elseif st == GLASS_SUB then
      cch.glassRes, cch.glassIns = resID, insID
      _G.AddOutfitLastLobbyGlassRes = resID
      F.persistRememberSlot("glass", resID)
    elseif st == PANTS_SUB then
      cch.pantsRes, cch.pantsIns = resID, insID
      _G.AddOutfitLastLobbyPantsRes = resID
      F.persistRememberSlot("pants", resID)
    elseif st == SHOES_SUB then
      cch.shoesRes, cch.shoesIns = resID, insID
      _G.AddOutfitLastLobbyShoesRes = resID
      F.persistRememberSlot("shoes", resID)
    elseif BAG_SUBS[st] then
      cch.bagRes, cch.bagIns = resID, insID
      _G.AddOutfitLastLobbyBagRes = resID
      F.persistRememberSlot("bag", resID)
    elseif HELMET_SUBS[st] then
      cch.helmetRes, cch.helmetIns = resID, insID
      _G.AddOutfitLastLobbyHelmetRes = resID
      F.persistRememberSlot("helmet", resID)
    elseif st == PARACHUTE_SUB then
      cch.parachuteRes, cch.parachuteIns = resID, insID
      _G.AddOutfitLastLobbyParachuteRes = resID
      F.persistRememberSlot("parachute", resID)
    elseif F.isGlideRes(resID) then
      cch.gliderRes, cch.gliderIns = resID, insID
      _G.AddOutfitLastLobbyGliderRes = resID
      F.persistRememberSlot("glider", resID)
    elseif st == GLOVES_SUB then
      cch.glovesRes, cch.glovesIns = resID, insID
      _G.AddOutfitLastLobbyGlovesRes = resID
      F.persistRememberSlot("gloves", resID)
    elseif GUN_SUB[st] then
      local wid = F.weaponIdFromSkin(resID)
      if wid then
        F.saveWeaponToCache(wid, resID, insID)
      end
    elseif st == MELEE_ID then
      F.saveWeaponToCache(MELEE_ID, resID, insID)
    end
    _matchApplied = false
    F.perfInvalidateLobby()
    F.persistMarkDirty()
  end
  
  function F.findWornInsBySubType(st, filterFn)
    st = tonumber(st)
    if not st then
      return nil
    end
    local wd = require("client.slua.logic.wardrobe.wardrobe_data")
    local AvatarData = require("client.logic.data.AvatarData")
    for _, ins in pairs(AvatarData.GetRoleWear()) do
      ins = tonumber(ins)
      if ins and 0 < ins then
        local d = wd:GetHallDepotItemDataByInsID(ins)
        if d and tonumber(d.itemSubType) == st then
          local res = tonumber(d.resID)
          if not filterFn or filterFn(res, d) then
            return ins, res
          end
        end
      end
    end
    return nil
  end
  
  function F.syncHatCacheFromLobby()
    local cch = F.cache()
    pcall(function()
      local ins, res = F.findWornInsBySubType(HAT_SUB)
      if ins and res and tonumber(res) > 0 then
        cch.hatRes, cch.hatIns = tonumber(res), ins
        return
      end
      local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
      local bag = fbd.GetCurrentFashionBag and fbd:GetCurrentFashionBag()
      local headIns = tonumber(bag and bag.head_show) or 0
      if headIns <= 0 then
        return
      end
      local wd = require("client.slua.logic.wardrobe.wardrobe_data")
      local d = wd:GetValidHallDepotItemDataByInsID(headIns) or wd:GetHallDepotItemDataByInsID(headIns)
      if not (d and d.resID) or 0 >= tonumber(d.resID) then
        return
      end
      local st = tonumber(d.itemSubType or F.subType(F.cfg(d.resID)))
      if HEAD_SUBS[st] then
        cch.hatRes, cch.hatIns = tonumber(d.resID), headIns
      end
    end)
  end
  
  function F.syncFaceCacheFromLobby()
    local cch = F.cache()
    pcall(function()
      local ins, res = F.findWornInsBySubType(MASK_SUB)
      if ins and res and tonumber(res) > 0 then
        cch.maskRes, cch.maskIns = tonumber(res), ins
        _G.AddOutfitLastLobbyMaskRes = tonumber(res)
      end
    end)
    pcall(function()
      local ins, res = F.findWornInsBySubType(GLASS_SUB)
      if ins and res and tonumber(res) > 0 then
        cch.glassRes, cch.glassIns = tonumber(res), ins
        _G.AddOutfitLastLobbyGlassRes = tonumber(res)
      end
    end)
  end
  
  function F.syncBodyCacheFromLobby()
    local cch = F.cache()
    pcall(function()
      local ins, res = F.findWornInsBySubType(OUTFIT_SUB, function(r)
        return F.wardrobeTab(r) == TAB_CLOTHES
      end)
      if ins and res and tonumber(res) > 0 then
        cch.tshirtRes, cch.tshirtIns = tonumber(res), ins
        _G.AddOutfitLastLobbyTshirtRes = tonumber(res)
      end
    end)
    pcall(function()
      local ins, res = F.findWornInsBySubType(PANTS_SUB)
      if ins and res and tonumber(res) > 0 then
        cch.pantsRes, cch.pantsIns = tonumber(res), ins
        _G.AddOutfitLastLobbyPantsRes = tonumber(res)
      end
    end)
    pcall(function()
      local ins, res = F.findWornInsBySubType(SHOES_SUB)
      if ins and res and tonumber(res) > 0 then
        cch.shoesRes, cch.shoesIns = tonumber(res), ins
        _G.AddOutfitLastLobbyShoesRes = tonumber(res)
      end
    end)
    pcall(function()
      local ins, res = F.findWornInsBySubType(GLOVES_SUB)
      if ins and res and tonumber(res) > 0 then
        cch.glovesRes, cch.glovesIns = tonumber(res), ins
        _G.AddOutfitLastLobbyGlovesRes = tonumber(res)
      end
    end)
    pcall(function()
      for st in pairs(BAG_SUBS) do
        local ins, res = F.findWornInsBySubType(st)
        if ins and res and tonumber(res) > 0 then
          cch.bagRes, cch.bagIns = tonumber(res), ins
          _G.AddOutfitLastLobbyBagRes = tonumber(res)
          break
        end
      end
    end)
    pcall(function()
      for st in pairs(HELMET_SUBS) do
        local ins, res = F.findWornInsBySubType(st)
        if ins and res and tonumber(res) > 0 then
          cch.helmetRes, cch.helmetIns = tonumber(res), ins
          _G.AddOutfitLastLobbyHelmetRes = tonumber(res)
          break
        end
      end
    end)
    pcall(function()
      local ins, res = F.findWornInsBySubType(OUTFIT_SUB, function(r)
        return F.isSuitRes(r)
      end)
      if ins and res and tonumber(res) > 0 then
        cch.outfitRes, cch.outfitIns = tonumber(res), ins
        _G.AddOutfitLastLobbyOutfitRes = tonumber(res)
      end
    end)
  end
  
  function F.syncAirborneCacheFromLobby(saveToConfig)
    local cch = F.cache()
    local cfgPara = tonumber(PERSIST.configSlots and PERSIST.configSlots.parachute)
    local cfgGlide = tonumber(PERSIST.configSlots and PERSIST.configSlots.glider)
    local changed = false
    
    local function maybeSave(slotName, res)
      if not (saveToConfig and res) or res <= 0 then
        return
      end
      if slotName == "parachute" and res == DEFAULT_PARACHUTE_RES and cfgPara and 0 < cfgPara and cfgPara ~= DEFAULT_PARACHUTE_RES then
        return
      end
      F.persistRememberSlot(slotName, res)
      changed = true
    end
    
    local function applyPara(res, ins)
      res, ins = tonumber(res), tonumber(ins)
      if not (res and ins) or not F.isParachuteRes(res) then
        return
      end
      if cfgPara and 0 < cfgPara and not saveToConfig then
        if res == cfgPara then
          cch.parachuteIns = ins
        end
        return
      end
      if res == DEFAULT_PARACHUTE_RES and not saveToConfig then
        return
      end
      if cch.parachuteRes ~= res or cch.parachuteIns ~= ins then
        cch.parachuteRes, cch.parachuteIns = res, ins
        _G.AddOutfitLastLobbyParachuteRes = res
        maybeSave("parachute", res)
      end
    end
    
    local function applyGlide(res, ins)
      res, ins = tonumber(res), tonumber(ins)
      if not (res and ins) or not F.isGlideRes(res) then
        return
      end
      if cfgGlide and 0 < cfgGlide and not saveToConfig then
        if res == cfgGlide then
          cch.gliderIns = ins
        end
        return
      end
      if cch.gliderRes ~= res or cch.gliderIns ~= ins then
        cch.gliderRes, cch.gliderIns = res, ins
        _G.AddOutfitLastLobbyGliderRes = res
        maybeSave("glider", res)
      end
    end
    
    pcall(function()
      local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
      local wd = require("client.slua.logic.wardrobe.wardrobe_data")
      local paraIns = tonumber(fbd.GetParachute and fbd:GetParachute()) or 0
      if 0 < paraIns then
        local d = wd:GetValidHallDepotItemDataByInsID(paraIns) or wd:GetHallDepotItemDataByInsID(paraIns)
        applyPara(d and tonumber(d.resID), paraIns)
      end
      local glideIns = tonumber(fbd.GetAircraftOrGliding and fbd:GetAircraftOrGliding()) or 0
      if 0 < glideIns then
        local d = wd:GetValidHallDepotItemDataByInsID(glideIns) or wd:GetHallDepotItemDataByInsID(glideIns)
        applyGlide(d and tonumber(d.resID), glideIns)
      end
    end)
    pcall(function()
      for st in pairs(GLIDER_SUBS) do
        local ins, res = F.findWornInsBySubType(st)
        if ins and res then
          applyGlide(res, ins)
          break
        end
      end
      local ins, res = F.findWornInsBySubType(PARACHUTE_SUB)
      if ins and res then
        applyPara(res, ins)
      end
    end)
    if changed then
      F.persistMarkDirty()
    end
  end
  
  function F.syncWeaponCacheFromLobby(force)
    if LOBBY.lobbySynced and not force then
      return
    end
    LOBBY.lobbySynced = true
    PERF.mappingsDirty = true
    PERF.desiredSkins = nil
    for k in pairs(PERF.skinTarget) do
      PERF.skinTarget[k] = nil
    end
    local cch = F.cache()
    pcall(function()
      local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
      local bag = fbd.GetCurrentFashionBag and fbd:GetCurrentFashionBag()
      if bag and bag.weapon_skin_list then
        for weaponID, entry in pairs(bag.weapon_skin_list) do
          weaponID = tonumber(weaponID)
          local insID = tonumber(entry and (entry.skin_id or entry.skinId)) or 0
          if weaponID and 0 < weaponID and 0 < insID then
            local res
            if F.isInjectedIns(insID) then
              res = tonumber(R.insToRes[insID])
            else
              local wd = require("client.slua.logic.wardrobe.wardrobe_data")
              local d = wd:GetValidHallDepotItemDataByInsID(insID) or wd:GetHallDepotItemDataByInsID(insID)
              res = d and tonumber(d.resID)
            end
            if res and 0 < res and F.isValidWeaponPersistEntry(weaponID, res) then
              cch.weapons[weaponID] = {resID = res, insID = insID}
            end
          end
        end
      end
    end)
    pcall(function()
      local Arm = require("client.logic.armory.logic_armory")
      if Arm.rsp_list and Arm.rsp_list.install_list then
        for weaponID, entry in pairs(Arm.rsp_list.install_list) do
          weaponID = tonumber(weaponID)
          local insID = tonumber(entry and entry.skin_id) or 0
          if weaponID and 0 < weaponID and 0 < insID then
            local res
            if F.isInjectedIns(insID) then
              res = tonumber(R.insToRes[insID])
            else
              local wd = require("client.slua.logic.wardrobe.wardrobe_data")
              local d = wd:GetValidHallDepotItemDataByInsID(insID) or wd:GetHallDepotItemDataByInsID(insID)
              res = d and tonumber(d.resID)
            end
            if res and 0 < res and F.isValidWeaponPersistEntry(weaponID, res) then
              cch.weapons[weaponID] = {resID = res, insID = insID}
            end
          end
        end
      end
    end)
    F.syncHatCacheFromLobby()
    F.syncFaceCacheFromLobby()
    F.syncBodyCacheFromLobby()
  end
  
  function F.getCachedWeaponSkin(weaponID)
    weaponID = tonumber(weaponID) or 0
    if weaponID <= 0 then
      return nil
    end
    F.syncWeaponCacheFromLobby()
    local w = F.cache().weapons[weaponID]
    if w and w.resID and 0 < w.resID then
      return w.resID
    end
    return nil
  end
  
  function F.getMatchWeaponSkin(weaponID)
    weaponID = tonumber(weaponID) or 0
    local fromCache = F.getCachedWeaponSkin(weaponID)
    if fromCache then
      return fromCache
    end
    if MATCH_CONFIG.weaponSkins then
      local fixed = tonumber(MATCH_CONFIG.weaponSkins[weaponID])
      if fixed and 0 < fixed then
        return fixed
      end
    end
    return nil
  end
  
  function F.removeRoleWearBySubType(st, filterFn)
    st = tonumber(st)
    if not st then
      return
    end
    local wd = require("client.slua.logic.wardrobe.wardrobe_data")
    local AvatarData = require("client.logic.data.AvatarData")
    for _, ins in pairs(AvatarData.GetRoleWear()) do
      ins = tonumber(ins)
      if ins and 0 < ins then
        local d = wd:GetHallDepotItemDataByInsID(ins)
        if d and tonumber(d.itemSubType) == st then
          local res = tonumber(d.resID)
          if not filterFn or filterFn(res, d) then
            AvatarData.RemoveRoleWearDataByValue(ins)
          end
        end
      end
    end
  end
  
  function F.syncFashionBagRolewear()
    pcall(function()
      local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
      fbd:SaveRolewearToFashionBag(fbd:GetFashionBagUseIndex())
    end)
  end
  
  local _ticker
  pcall(function()
    _ticker = require("common.time_ticker")
  end)
  
  function F.later(sec, fn)
    if _G.SetTimer then
      pcall(_G.SetTimer, sec, fn)
      return
    end
    if _ticker and _ticker.AddTimer then
      pcall(_ticker.AddTimer, sec, fn)
    end
  end
  
  function F.getPC()
    if slua_GameFrontendHUD then
      local pc = slua_GameFrontendHUD:GetPlayerController()
      if slua.isValid(pc) then
        return pc
      end
    end
    local ok, gd = pcall(require, "GameLua.GameCore.Data.GameplayData")
    if ok and gd then
      local pc = gd.GetPlayerController()
      if slua.isValid(pc) then
        return pc
      end
    end
    return nil
  end
  
  function F.syncVehicleSlotsToDataMgr()
    local cch = F.cache()
    DataMgr.VehicleSlotList = DataMgr.VehicleSlotList or {}
    for subType, slots in pairs(cch.vehicleSlots or {}) do
      local arr = DataMgr.VehicleSlotList[subType]
      if not arr then
        arr = {}
        DataMgr.VehicleSlotList[subType] = arr
      end
      for k in pairs(arr) do
        arr[k] = nil
      end
      for idx, e in pairs(slots or {}) do
        if e and tonumber(e.insID) and tonumber(e.insID) > 0 then
          arr[tonumber(idx)] = tonumber(e.insID)
        end
      end
    end
  end
  
  function F.mergeInjectedIntoVehicleSlotList(serverList)
    serverList = serverList or {}
    local cch = F.cache()
    for subType, slots in pairs(cch.vehicleSlots or {}) do
      subType = tonumber(subType)
      if subType and type(slots) == "table" then
        local arr = serverList[subType]
        if not arr then
          arr = {}
          serverList[subType] = arr
        end
        for idx, e in pairs(slots) do
          idx = tonumber(idx)
          local insID = e and tonumber(e.insID)
          if idx and insID and 0 < insID and F.isInjectedIns(insID) then
            arr[idx] = insID
          end
        end
      end
    end
    local cfg = PERSIST.configVehicleSlots
    if cfg then
      for subType, slotMap in pairs(cfg) do
        subType = tonumber(subType)
        if subType and type(slotMap) == "table" then
          local arr = serverList[subType]
          if not arr then
            arr = {}
            serverList[subType] = arr
          end
          for idx, res in pairs(slotMap) do
            idx, res = tonumber(idx), tonumber(res)
            local ins = res and R.resToIns[res]
            if idx and ins and F.isInjectedIns(ins) then
              arr[idx] = ins
            end
          end
        end
      end
    end
    return serverList
  end
  
  function F.applyVehicleSlotsFromConfigMap(slotMap)
    if not slotMap or not next(slotMap) then
      return false
    end
    local cch = F.cache()
    cch.vehicleSlots = cch.vehicleSlots or {}
    local any = false
    for subType, slots in pairs(slotMap) do
      subType = tonumber(subType)
      if subType then
        cch.vehicleSlots[subType] = cch.vehicleSlots[subType] or {}
        for idx, res in pairs(slots) do
          idx, res = tonumber(idx), tonumber(res)
          local ins = res and R.resToIns[res]
          if idx and ins then
            cch.vehicleSlots[subType][idx] = {resID = res, insID = ins}
            any = true
          end
        end
      end
    end
    return any
  end
  
  function F.notifyVehicleSlotUI()
    pcall(function()
      local WRH = require("client.network.Protocol.WardrobeNewHandler")
      WRH.on_depot_modify_combat_vehicle_rsp(0, DataMgr.VehicleSlotList or {})
    end)
  end
  
  function F.mergeInjectedVehicleSkinTable(serverTable)
    serverTable = serverTable or {}
    local cfg = PERSIST.configVehicleSlots
    if not cfg then
      return serverTable
    end
    for subType, slotMap in pairs(cfg) do
      subType = tonumber(subType)
      if subType and type(slotMap) == "table" then
        local res = tonumber(slotMap[1] or slotMap["1"])
        local ins = res and R.resToIns[res]
        if ins and F.isInjectedIns(ins) then
          serverTable[subType] = ins
        end
      end
    end
    local cch = F.cache()
    for subType, slots in pairs(cch.vehicleSlots or {}) do
      subType = tonumber(subType)
      local e = slots and (slots[1] or slots["1"])
      local insID = e and tonumber(e.insID)
      if subType and insID and 0 < insID and F.isInjectedIns(insID) then
        serverTable[subType] = insID
      end
    end
    return serverTable
  end
  
  function F.equipVehicleTypesFromConfig(slotMap)
    slotMap = slotMap or PERSIST.configVehicleSlots
    if not slotMap or not next(slotMap) then
      return false
    end
    DataMgr.vehicleSkinInsIDTable = DataMgr.vehicleSkinInsIDTable or {}
    local subTypes = {}
    for st in pairs(slotMap) do
      local n = tonumber(st)
      if n then
        subTypes[#subTypes + 1] = n
      end
    end
    table.sort(subTypes)
    local any, lobbyRes, lobbyIns = false
    for _, subType in ipairs(subTypes) do
      local slots = slotMap[subType] or slotMap[tostring(subType)]
      if type(slots) == "table" then
        local res = tonumber(slots[1] or slots["1"])
        local ins = res and R.resToIns[res]
        if ins and F.isInjectedIns(ins) then
          DataMgr.vehicleSkinInsIDTable[subType] = ins
          any = true
          if not lobbyIns then
            lobbyRes, lobbyIns = res, ins
          end
        end
      end
    end
    if any then
      pcall(function()
        local TabSurveillance = require("client.slua.logic.wardrobe.tab_surveillance")
        TabSurveillance.VehicleChange()
      end)
    end
    return any, lobbyRes, lobbyIns
  end
  
  function F.applyLobbyVehicleDisplay(resID, insID, showVehicle)
    insID = tonumber(insID)
    resID = tonumber(resID)
    if not insID or insID <= 0 then
      return
    end
    _G.AddOutfitApplyingConfig = true
    pcall(function()
      DataMgr.vst_skin = insID
    end)
    pcall(function()
      local HallThemeUtils = require("client.logic.lobby.hall_theme_utils")
      HallThemeUtils.ProcPutOnVehicle({res_id = resID, instid = insID}, showVehicle ~= false)
    end)
    pcall(F.applyVehicleSkinsToPC)
    _G.AddOutfitApplyingConfig = false
  end
  
  function F.setLobbyVehicleManual(subType, resID, insID)
    insID = tonumber(insID)
    resID = tonumber(resID)
    subType = tonumber(subType)
    if not insID then
      return
    end
    if F.isChassisLightId(resID) or subType == CHASSIS_LIGHT_SUB then
      return
    end
    if resID and not F.isVehicleRes(resID) then
      return
    end
    if not F.isInjectedIns(insID) and not F.isVehicleRes(resID) then
      return
    end
    resID = resID or R.insToRes[insID]
    if not subType and resID then
      subType = tonumber(F.vehicleSubType(resID))
    end
    _G.AddOutfitLobbyVeh = _G.AddOutfitLobbyVeh or {}
    _G.AddOutfitLobbyVeh.manual = true
    _G.AddOutfitLobbyVeh.subType = subType
    _G.AddOutfitLobbyVeh.resID = resID
    _G.AddOutfitLobbyVeh.insID = insID
    PERSIST.lobbyVehicleSubType = subType
    PERSIST.lobbyVehicleIns = insID
    PERSIST.lobbyVehicleResID = resID
    F.persistMarkDirty()
  end
  
  function F.resolveLobbyVehicle(slotMap)
    slotMap = slotMap or PERSIST.configVehicleSlots
    local L = _G.AddOutfitLobbyVeh or {}
    local st = tonumber(PERSIST.lobbyVehicleSubType) or tonumber(L.subType)
    local res = tonumber(PERSIST.lobbyVehicleResID) or tonumber(L.resID)
    if res and 0 < res then
      local ins = R.resToIns[res]
      if ins then
        st = st or tonumber(F.vehicleSubType(res))
        return res, ins, st
      end
    end
    local ins = tonumber(PERSIST.lobbyVehicleIns) or tonumber(L.insID)
    if ins and F.isInjectedIns(ins) then
      res = R.insToRes[ins] or res
      if not st and res then
        st = tonumber(F.vehicleSubType(res))
      end
      return res, ins, st
    end
    if st and slotMap then
      local slots = slotMap[st] or slotMap[tostring(st)]
      local res = slots and tonumber(slots[1] or slots["1"])
      ins = res and R.resToIns[res]
      if ins then
        return res, ins, st
      end
    end
    local subTypes = {}
    for s in pairs(slotMap or {}) do
      local n = tonumber(s)
      if n then
        subTypes[#subTypes + 1] = n
      end
    end
    table.sort(subTypes)
    if subTypes[1] then
      st = subTypes[1]
      local slots = slotMap[st] or slotMap[tostring(st)]
      local res = slots and tonumber(slots[1] or slots["1"])
      ins = res and R.resToIns[res]
      if ins then
        return res, ins, st
      end
    end
    return nil, nil, nil
  end
  
  function F.syncLobbyVehicleResFromIns()
    if PERSIST.lobbyVehicleResID and PERSIST.lobbyVehicleResID > 0 then
      return
    end
    local ins = tonumber(PERSIST.lobbyVehicleIns)
    if ins and R.insToRes[ins] then
      PERSIST.lobbyVehicleResID = R.insToRes[ins]
      F.persistMarkDirty()
    end
  end
  
  function F.hasExplicitLobbyVehicle()
    local res = tonumber(PERSIST.lobbyVehicleResID)
    local st = tonumber(PERSIST.lobbyVehicleSubType)
    if F.isChassisLightId(res) or st == CHASSIS_LIGHT_SUB then
      return false
    end
    if res and 0 < res and not F.isVehicleRes(res) then
      return false
    end
    if res and 0 < res then
      return true
    end
    if 0 < (tonumber(PERSIST.lobbyVehicleIns) or 0) then
      return true
    end
    local L = _G.AddOutfitLobbyVeh
    if L and L.manual and (0 < (tonumber(L.resID) or 0) or 0 < (tonumber(L.insID) or 0)) then
      return true
    end
    return false
  end
  
  function F.shouldApplyLobbyFromConfig(silent)
    if not F.hasExplicitLobbyVehicle() then
      return false
    end
    local _, lobbyIns = F.resolveLobbyVehicle(PERSIST.configVehicleSlots)
    if not lobbyIns then
      return false
    end
    local cur = tonumber(DataMgr.vst_skin)
    if cur == lobbyIns then
      return false
    end
    return true
  end
  
  function F.reapplyVehicleSlotsFromConfig(silent)
    local slotMap = PERSIST.configVehicleSlots
    if not slotMap or not next(slotMap) then
      return false
    end
    if not F.applyVehicleSlotsFromConfigMap(slotMap) then
      return false
    end
    F.syncVehicleSlotsToDataMgr()
    F.notifyVehicleSlotUI()
    F.equipVehicleTypesFromConfig(slotMap)
    if F.shouldApplyLobbyFromConfig(silent) then
      local lobbyRes, lobbyIns = F.resolveLobbyVehicle(slotMap)
      if lobbyIns then
        F.applyLobbyVehicleDisplay(lobbyRes, lobbyIns, not silent)
      elseif not silent then
        pcall(F.applyVehicleSkinsToPC)
        F.perfInvalidateLobby()
      end
    end
    return true
  end
  
  function F.applyHallThemeDisplay(resID, insID)
    insID = tonumber(insID)
    resID = tonumber(resID)
    if not insID or not resID then
      return false
    end
    if not F.isInjectedIns(insID) then
      return false
    end
    if not F.isResourcesReady(resID) then
      F.requestResourceDownload(resID)
      return false
    end
    _G.AddOutfitApplyingTheme = true
    pcall(function()
      local HT = require("client.logic.lobby.hall_theme_utils")
      HT.ProcPutOnHallTheme({res_id = resID, instid = insID}, nil)
    end)
    _G.AddOutfitApplyingTheme = false
    local cch = F.cache()
    cch.hallThemeRes, cch.hallThemeIns = resID, insID
    return true
  end
  
  function F.setHallThemeManual(resID, insID)
    insID = tonumber(insID)
    resID = tonumber(resID)
    if not insID or not F.isInjectedIns(insID) then
      return
    end
    resID = resID or R.insToRes[insID]
    _G.AddOutfitLobbyTheme = _G.AddOutfitLobbyTheme or {}
    _G.AddOutfitLobbyTheme.manual = true
    _G.AddOutfitLobbyTheme.resID = resID
    _G.AddOutfitLobbyTheme.insID = insID
    PERSIST.hallThemeResID = resID
    PERSIST.hallThemeIns = insID
    local cch = F.cache()
    cch.hallThemeRes, cch.hallThemeIns = resID, insID
    F.persistMarkDirty()
  end
  
  function F.resolveHallTheme()
    local L = _G.AddOutfitLobbyTheme or {}
    local res = tonumber(PERSIST.hallThemeResID) or tonumber(L.resID)
    if res and R.resToIns[res] then
      return res, R.resToIns[res]
    end
    local ins = tonumber(PERSIST.hallThemeIns) or tonumber(L.insID)
    if ins and F.isInjectedIns(ins) then
      return R.insToRes[ins], ins
    end
    return nil, nil
  end
  
  function F.shouldApplyHallThemeFromConfig(silent)
    local _, ins = F.resolveHallTheme()
    if not ins then
      return false
    end
    local cur
    pcall(function()
      local HT = require("client.logic.lobby.hall_theme_utils")
      cur = tonumber(HT.GetThemeInstId())
    end)
    if cur == ins then
      return false
    end
    if _G.AddOutfitLobbyTheme and _G.AddOutfitLobbyTheme.manual then
      return true
    end
    if silent and cur and 0 < cur and F.isInjectedIns(cur) then
      return false
    end
    return true
  end
  
  function F.putOnHallTheme(insID)
    insID = tonumber(insID)
    if not insID or not F.isInjectedIns(insID) then
      return false
    end
    local resID = R.insToRes[insID]
    if F.applyHallThemeDisplay(resID, insID) then
      F.setHallThemeManual(resID, insID)
      return true
    end
    return false
  end
  
  function F.reapplyHallThemeFromConfig(silent)
    if not F.shouldApplyHallThemeFromConfig(silent) then
      return false
    end
    local res, ins = F.resolveHallTheme()
    if not res or not ins then
      return false
    end
    return F.applyHallThemeDisplay(res, ins)
  end
  
  function F.syncVehicleCacheFromDataMgr()
    local cch = F.cache()
    cch.vehicleSlots = cch.vehicleSlots or {}
    local wd = require("client.slua.logic.wardrobe.wardrobe_data")
    for subType, slots in pairs(DataMgr.VehicleSlotList or {}) do
      subType = tonumber(subType)
      if subType and type(slots) == "table" then
        cch.vehicleSlots[subType] = cch.vehicleSlots[subType] or {}
        for idx, insID in pairs(slots) do
          idx, insID = tonumber(idx), tonumber(insID)
          if idx and insID and 0 < insID then
            local res = R.insToRes[insID]
            if not res then
              pcall(function()
                local d = wd:GetHallDepotItemDataByInsID(insID)
                res = d and tonumber(d.resID)
              end)
            end
            if res and 0 < res then
              cch.vehicleSlots[subType][idx] = {resID = res, insID = insID}
            end
          end
        end
      end
    end
  end
  
  function F.vehicleSubType(resID)
    local c = F.cfg(resID)
    return c and (c.ItemSubType or c.itemSubType)
  end
  
  function F.modifyInjectedVehicleSlot(insID, slotIndex, equip)
    insID = tonumber(insID)
    slotIndex = tonumber(slotIndex)
    if not insID or not slotIndex then
      return false
    end
    local resID = R.insToRes[insID]
    if not resID and insID >= INS_BASE then
      pcall(function()
        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
        local d = wd:GetHallDepotItemDataByInsID(insID)
        resID = d and tonumber(d.resID or d.res_id)
      end)
    end
    if not resID then
      return false
    end
    local st = F.vehicleSubType(resID)
    if not st or tonumber(st) < 900 then
      return false
    end
    local cch = F.cache()
    cch.vehicleSlots = cch.vehicleSlots or {}
    cch.vehicleSlots[st] = cch.vehicleSlots[st] or {}
    if equip then
      for _, slots in pairs(cch.vehicleSlots) do
        for i, e in pairs(slots) do
          if e and tonumber(e.insID) == insID then
            slots[i] = nil
          end
        end
      end
      cch.vehicleSlots[st][slotIndex] = {resID = resID, insID = insID}
      PERSIST.configVehicleSlots = PERSIST.configVehicleSlots or {}
      PERSIST.configVehicleSlots[st] = PERSIST.configVehicleSlots[st] or {}
      PERSIST.configVehicleSlots[st][slotIndex] = resID
    else
      local e = cch.vehicleSlots[st][slotIndex]
      if e and tonumber(e.insID) == insID then
        cch.vehicleSlots[st][slotIndex] = nil
        if PERSIST.configVehicleSlots and PERSIST.configVehicleSlots[st] then
          PERSIST.configVehicleSlots[st][slotIndex] = nil
        end
      end
    end
    F.syncVehicleSlotsToDataMgr()
    if equip and slotIndex == 1 then
      DataMgr.vehicleSkinInsIDTable = DataMgr.vehicleSkinInsIDTable or {}
      DataMgr.vehicleSkinInsIDTable[st] = insID
      pcall(function()
        local TabSurveillance = require("client.slua.logic.wardrobe.tab_surveillance")
        TabSurveillance.VehicleChange()
      end)
    end
    F.persistMarkDirty()
    F.notifyVehicleSlotUI()
    return true
  end
  
  function F.buildVstInBattleFromSlots()
    local vst = {}
    
    local function insToRes(insID)
      insID = tonumber(insID)
      if not insID or insID <= 0 then
        return nil
      end
      local res = R.insToRes[insID]
      if res and 0 < res then
        return res
      end
      pcall(function()
        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
        local d = wd:GetHallDepotItemDataByInsID(insID)
        res = d and tonumber(d.resID)
      end)
      if res and 0 < res then
        return res
      end
      if 1000000 <= insID and F.cfg(insID) then
        return insID
      end
      return nil
    end
    
    local function fillFromSlots(subType, slots)
      subType = tonumber(subType)
      if not subType or type(slots) ~= "table" then
        return
      end
      local resList = {}
      for idx = 1, 8 do
        local val = slots[idx] or slots[tostring(idx)]
        local res = insToRes(val)
        if not res and type(val) == "table" then
          res = tonumber(val.resID or val.res_id)
        end
        if res and 0 < res then
          resList[#resList + 1] = res
        end
      end
      if 0 < #resList then
        vst[subType] = resList
      end
    end
    
    for subType, slots in pairs(DataMgr.VehicleSlotList or {}) do
      fillFromSlots(subType, slots)
    end
    if not next(vst) then
      local cch = F.cache()
      for subType, slots in pairs(cch.vehicleSlots or {}) do
        local resList = {}
        for idx = 1, 8 do
          local e = slots[idx]
          local res = e and tonumber(e.resID)
          if res and 0 < res then
            resList[#resList + 1] = res
          end
        end
        if 0 < #resList then
          vst[tonumber(subType)] = resList
        end
      end
    end
    if not next(vst) then
      local bySub = {}
      for res, _ in pairs(R.resToIns) do
        res = tonumber(res)
        local c = F.cfg(res)
        local st = c and tonumber(F.subType(c))
        if res and st and 900 <= st then
          bySub[st] = bySub[st] or {}
          bySub[st][#bySub[st] + 1] = res
        end
      end
      for st, list in pairs(bySub) do
        table.sort(list)
        vst[st] = list
      end
    end
    return vst
  end
  
  function F.isVehicleSkinAllowed(skinId)
    skinId = tonumber(skinId)
    if not skinId or skinId <= 0 then
      return false
    end
    if F.isInjectedRes(skinId) then
      return true
    end
    for _, list in pairs(F.buildVstInBattleFromSlots()) do
      for _, res in ipairs(list) do
        if tonumber(res) == skinId then
          return true
        end
      end
    end
    if R.resToIns[skinId] then
      local c = F.cfg(skinId)
      local st = F.subType(c)
      if st and tonumber(st) >= 900 then
        return true
      end
    end
    return false
  end
  
  function F.isSkinInVehiclePCList(skinId)
    skinId = tonumber(skinId)
    if not skinId or skinId <= 0 then
      return false
    end
    local pc = F.getPC()
    if not slua.isValid(pc) or not pc.VehicleAvatarSkinList then
      return false
    end
    local UAvatarUtils = import("AvatarUtils")
    local shape = UAvatarUtils.GetVehicleShapeBySkinID(skinId)
    if shape and 0 <= shape then
      local entry = pc.VehicleAvatarSkinList:Get(shape)
      if entry and entry.SkinList then
        for _, id in pairs(entry.SkinList) do
          if tonumber(id) == skinId then
            return true
          end
        end
      end
    end
    return false
  end
  
  function F.shouldHandleVehicleSkinClick(resID)
    resID = tonumber(resID)
    if not resID or resID <= 0 then
      return false
    end
    return F.isVehicleSkinAllowed(resID) or F.isSkinInVehiclePCList(resID)
  end
  
  function F.getMatchVehicle()
    local found
    pcall(function()
      local subs = SubsystemMgr:Get("VehicleControlUISubSystem")
      if subs and subs.GetVehicleUserComponent then
        local uuc = subs:GetVehicleUserComponent()
        if slua.isValid(uuc) and slua.isValid(uuc.Vehicle) then
          found = uuc.Vehicle
        end
      end
    end)
    if slua.isValid(found) then
      return found
    end
    local pc = F.getPC()
    if slua.isValid(pc) and pc.GetPlayerCharacterSafety then
      local char = pc:GetPlayerCharacterSafety()
      if slua.isValid(char) then
        if char.GetCurrentVehicle then
          local v = char:GetCurrentVehicle()
          if slua.isValid(v) then
            return v
          end
        end
        if char.CurrentVehicle and slua.isValid(char.CurrentVehicle) then
          return char.CurrentVehicle
        end
      end
    end
    return nil
  end
  
  function F.applyClientVehicleSkin(skinId, vehicle, pc)
    skinId = tonumber(skinId)
    if not skinId or skinId <= 0 then
      return false
    end
    pc = pc or F.getPC()
    vehicle = vehicle or F.getMatchVehicle()
    if not slua.isValid(vehicle) then
      return false
    end
    local UAvatarUtils = import("AvatarUtils")
    pcall(function()
      if slua.isValid(pc) then
        pc.ShowVehicleSkin = skinId
        local shapeType = UAvatarUtils.GetVehicleShapeBySkinID(skinId)
        if shapeType and 0 <= shapeType and pc.VehicleAvatarList then
          pc.VehicleAvatarList:Add(shapeType, skinId)
        end
      end
    end)
    local applied = false
    local av
    pcall(function()
      if vehicle.GetAvatarComponent then
        av = vehicle:GetAvatarComponent()
      end
      if not slua.isValid(av) then
        av = vehicle.VehicleAvatarComponent_BP
      end
    end)
    if slua.isValid(av) then
      pcall(function()
        if av.bIsLobbyAvatar ~= nil then
          av.bIsLobbyAvatar = false
        end
      end)
      pcall(function()
        if av.CanChangeAvatar ~= nil then
          av.CanChangeAvatar = true
        end
      end)
      pcall(function()
        if slua.isValid(pc) and av.SetVehicleNetAvatarData then
          av:SetVehicleNetAvatarData(pc)
        end
      end)
      pcall(function()
        if av.ChangeItemAvatar then
          av:ChangeItemAvatar(skinId, false)
          applied = true
        elseif av.PreChangeVehicleAvatar then
          av:PreChangeVehicleAvatar(skinId)
          applied = true
        end
      end)
      pcall(function()
        if av.PostChangeItemAvatar then
          av:PostChangeItemAvatar(false)
        end
      end)
    end
    pcall(function()
      local battleCls = import("VehicleAvatarComponentBattleBase")
      local battleAv = vehicle:GetComponentByClass(battleCls)
      if slua.isValid(battleAv) then
        if battleAv.ChangeVehicleAvatar then
          battleAv:ChangeVehicleAvatar(skinId, false)
          applied = true
        end
        pcall(function()
          local VehiclePlateLicenseUtil = require("GameLua.Activity.Commercialize.GamePlay.Vehicle.VehiclePlateLicenseUtil")
          local uid = pc and pc.PlayerUID or 0
          local bTire = VehiclePlateLicenseUtil.NeedOpenHighTire(tonumber(uid), skinId)
          if battleAv.PreChangeHighTireLight then
            battleAv:PreChangeHighTireLight(skinId, bTire)
          end
        end)
      end
    end)
    pcall(function()
      if vehicle.ChangeVehicleAvatar and slua.isValid(pc) then
        vehicle:ChangeVehicleAvatar(pc)
        applied = true
      end
    end)
    pcall(function()
      if vehicle.ForceNetUpdate then
        vehicle:ForceNetUpdate()
      end
    end)
    pcall(function()
      if slua.isValid(pc) and pc.ForceNetUpdate then
        pc:ForceNetUpdate()
      end
    end)
    return applied
  end
  
  function F.getVehicleSkinIds()
    local out, seen = {}, {}
    
    local function add(res)
      res = tonumber(res)
      if res and 0 < res and not seen[res] then
        seen[res] = true
        out[#out + 1] = res
      end
    end
    
    for _, list in pairs(F.buildVstInBattleFromSlots()) do
      for _, res in ipairs(list) do
        add(res)
      end
    end
    for res in pairs(R.resToIns) do
      local c = F.cfg(tonumber(res))
      local st = c and tonumber(F.subType(c))
      if st and 900 <= st then
        add(res)
      end
    end
    return out
  end
  
  function F.buildVehVst(skinIds)
    local bySub = {}
    for _, skinId in ipairs(skinIds or {}) do
      local subType = 961
      local ok, c = pcall(function()
        return CDataTable.GetTableData("Item", skinId)
      end)
      if ok and c and c.ItemSubType then
        subType = c.ItemSubType
      end
      bySub[subType] = bySub[subType] or {}
      bySub[subType][#bySub[subType] + 1] = skinId
    end
    return bySub
  end
  
  function F.directInjectVehicleSkinList(pc, skinIds)
    if not slua.isValid(pc) or not pc.VehicleAvatarSkinList then
      return
    end
    local UAvatarUtils = import("AvatarUtils")
    for _, skinId in ipairs(skinIds or {}) do
      local shapeType
      pcall(function()
        shapeType = UAvatarUtils.GetVehicleShapeBySkinID(skinId)
      end)
      if shapeType and 0 <= shapeType then
        pcall(function()
          pc.VehicleAvatarList:Add(shapeType, skinId)
        end)
        do
          local entry = pc.VehicleAvatarSkinList:Get(shapeType)
          if entry and entry.SkinList then
            pcall(function()
              entry.SkinList:Add(skinId)
            end)
          end
        end
      end
    end
  end
  
  function F.mergeVstIntoPlayerInfo(playerInfo)
    if not playerInfo then
      return
    end
    F.syncVehicleCacheFromDataMgr()
    local vst = F.buildVehVst(F.getVehicleSkinIds())
    if not next(vst) then
      return
    end
    playerInfo.vst_in_battle = playerInfo.vst_in_battle or {}
    for subType, list in pairs(vst) do
      playerInfo.vst_in_battle[subType] = list
    end
    local first
    for _, list in pairs(vst) do
      first = list[1]
      break
    end
    if first and 0 < first then
      playerInfo.vst_skin = first
    end
  end
  
  function F.applyVehicleSkinsToPC(pc)
    if not _G.LexusConfig.ModSkin then
      return false
    end
    pc = pc or F.getPC()
    if not slua.isValid(pc) then
      return false
    end
    local skinIds = F.getVehicleSkinIds()
    if #skinIds == 0 then
      return false
    end
    local vst = F.buildVehVst(skinIds)
    local avatarList, avatarSkinList = {}, {}
    for _, skinList in pairs(vst) do
      local itemArray = {}
      for _, resid in ipairs(skinList) do
        if resid and 0 < resid then
          itemArray[#itemArray + 1] = {ItemTableID = resid, Count = 1}
          avatarList[#avatarList + 1] = {ItemTableID = resid, Count = 1}
        end
      end
      if 0 < #itemArray then
        avatarSkinList[#avatarSkinList + 1] = {Items = itemArray}
      end
    end
    pcall(function()
      pc.bEnableFuzzyAvatarOnClient = false
    end)
    pcall(function()
      pc.ShowVehicleSkin = skinIds[1]
    end)
    if 0 < #avatarList then
      pcall(function()
        pc.InitialVehicleAvatarList = avatarList
        pc:InitVehicleAvatarList()
      end)
    end
    if 0 < #avatarSkinList then
      pcall(function()
        pc.InitialVehicleAvatarSkinList = avatarSkinList
        pc:InitVehicleAvatarSkinList()
      end)
    end
    F.directInjectVehicleSkinList(pc, skinIds)
    return true
  end
  
  function F.serverChangeVehicleAvatar(skinId, pc)
    skinId = tonumber(skinId)
    if not skinId or skinId <= 0 then
      return false
    end
    pc = pc or F.getPC()
    if not slua.isValid(pc) then
      return false
    end
    F.applyVehicleSkinsToPC(pc)
    pcall(function()
      pc.ShowVehicleSkin = skinId
      local UAvatarUtils = import("AvatarUtils")
      local shapeType = UAvatarUtils.GetVehicleShapeBySkinID(skinId)
      if shapeType and 0 <= shapeType and pc.VehicleAvatarList then
        pc.VehicleAvatarList:Add(shapeType, skinId)
      end
      F.directInjectVehicleSkinList(pc, {skinId})
    end)
    local ok = false
    pcall(function()
      if pc.ServerChangeVehicleAvatar then
        pc:ServerChangeVehicleAvatar(skinId)
        ok = true
      end
    end)
    pcall(function()
      if pc.PlayerState and slua.isValid(pc.PlayerState) then
        pc.PlayerState.nVst_skin = skinId
      end
    end)
    pcall(function()
      pc:ForceNetUpdate()
    end)
    return ok
  end
  
  _G.AddOutfitVehSel = _G.AddOutfitVehSel or {
    override = nil,
    overrideVehicle = nil,
    byShape = {}
  }
  local VEHSEL = _G.AddOutfitVehSel
  _G.AddOutfitLobbyVeh = _G.AddOutfitLobbyVeh or {
    manual = false,
    subType = nil,
    resID = nil,
    insID = nil
  }
  local _vehTickLastApply = 0
  local VEH_SWITCH_EFFECT_ID = 7303001
  
  function F.prepVehicleSwitchEffect(av, vehicle)
    if not slua.isValid(av) then
      return
    end
    if not F.isInRealMatch() then
      pcall(function()
        av.curSwitchEffectId = 0
      end)
      return
    end
    pcall(function()
      av.curSwitchEffectId = VEH_SWITCH_EFFECT_ID
      local defaultId = 0
      pcall(function()
        defaultId = tonumber(av:GetDefaultAvatarID()) or 0
      end)
      local curId = 0
      if slua.isValid(vehicle) then
        pcall(function()
          curId = tonumber(vehicle.GetAvatarId and vehicle:GetAvatarId()) or 0
        end)
        if curId <= 0 then
          pcall(function()
            curId = tonumber(vehicle.ClientUsedAvatarID) or 0
          end)
        end
      end
      if curId <= 0 then
        curId = defaultId
      end
      if not av.lastEquipedAvatarId or 0 >= av.lastEquipedAvatarId then
        av.lastEquipedAvatarId = 0 < curId and curId or defaultId
      end
    end)
  end
  
  function F.isParachuteRes(resID)
    return F.subType(F.cfg(tonumber(resID))) == PARACHUTE_SUB
  end
  
  function F.isGlideRes(resID)
    resID = tonumber(resID)
    if not resID then
      return false
    end
    local st = F.subType(F.cfg(resID))
    if GLIDER_SUBS[st] then
      return true
    end
    local ok, r = pcall(function()
      local MDH = require("client.logic.avatar.ModelDisplayTypeHelper")
      if MDH.IsGlideByItemID and MDH.IsGlideByItemID(resID) then
        return true
      end
      local wd = require("client.slua.logic.wardrobe.wardrobe_data")
      return wd.IsGlideType(st)
    end)
    return ok and r == true
  end
  
  function F.isVehicleRes(resID)
    resID = tonumber(resID)
    if not resID or F.isChassisLightId(resID) then
      return false
    end
    local st = tonumber(F.subType(F.cfg(resID)))
    return st and 900 <= st and st < 7000 and st ~= CHASSIS_LIGHT_SUB
  end
  
  function F.ensureInjectedItemAlive(entity, resID, insID)
    entity = entity or F.getEntity()
    insID = tonumber(insID) or resID and R.resToIns[tonumber(resID)]
    resID = tonumber(resID) or insID and R.insToRes[insID]
    if not entity or not insID then
      return
    end
    pcall(function()
      local d = entity:GetDataByInsID(insID)
      if d then
        d.expire_ts = 0
        d.expireTS = 0
        d.valid_hours = 0
      end
    end)
  end
  
  function F.sanitizeAllInjectedExpire()
    local entity = F.getEntity()
    if not entity then
      return
    end
    for res, ins in pairs(R.resToIns) do
      F.ensureInjectedItemAlive(entity, res, ins)
    end
  end
  
  function F.putOnVehicle(insID)
    insID = tonumber(insID)
    if not insID then
      return false
    end
    local resID = R.insToRes[insID]
    if not resID or not F.isVehicleRes(resID) then
      return false
    end
    F.ensureInjectedItemAlive(nil, resID, insID)
    if not F.isResourcesReady(resID) then
      F.requestResourceDownload(resID)
      return false
    end
    local item = {
      res_id = resID,
      resID = resID,
      instid = insID,
      ins_id = insID,
      insID = insID,
      expire_ts = 0,
      expireTS = 0,
      count = 1
    }
    local WRH = require("client.network.Protocol.WardRobeHandler")
    WRH.on_depot_put_on_rsp(NET_OK, item, nil, 1, insID, 0)
    F.setLobbyVehicleManual(F.vehicleSubType(resID), resID, insID)
    pcall(function()
      local TabSurveillance = require("client.slua.logic.wardrobe.tab_surveillance")
      TabSurveillance.VehicleChange()
    end)
    pcall(function()
      if EventSystem and EVENTTYPE_WARDROBE and EVENTID_WARDROBE_UPDATE_ITEM_LIST then
        EventSystem:postEvent(EVENTTYPE_WARDROBE, EVENTID_WARDROBE_UPDATE_ITEM_LIST)
      end
    end)
    return true
  end
  
  function F.isChassisLightId(id)
    return CHASSIS_LIGHT_IDS[tonumber(id)] == true
  end
  
  function F.getDesiredChassisLight(vehicleSkinId)
    vehicleSkinId = tonumber(vehicleSkinId)
    local map = PERSIST.configChassisLightMap
    if vehicleSkinId and map and map[vehicleSkinId] then
      local v = tonumber(map[vehicleSkinId])
      if F.isChassisLightId(v) then
        return v
      end
    end
    local def = tonumber(PERSIST.configChassisLight) or DEFAULT_CHASSIS_LIGHT
    return F.isChassisLightId(def) and def or DEFAULT_CHASSIS_LIGHT
  end
  
  function F.saveChassisLight(vehicleSkinId, lightId)
    vehicleSkinId = tonumber(vehicleSkinId)
    lightId = tonumber(lightId)
    if not F.isChassisLightId(lightId) then
      return
    end
    PERSIST.configChassisLightMap = PERSIST.configChassisLightMap or {}
    if vehicleSkinId and 0 < vehicleSkinId then
      PERSIST.configChassisLightMap[vehicleSkinId] = lightId
    else
      PERSIST.configChassisLight = lightId
    end
    F.requestResourceDownload(lightId)
    F.persistMarkDirty()
  end
  
  function F.getVehicleLicenseComp(vehicle)
    if not slua.isValid(vehicle) then
      return nil
    end
    local lic
    pcall(function()
      if vehicle.GetLicenseComponent then
        lic = vehicle:GetLicenseComponent()
      end
    end)
    if slua.isValid(lic) then
      return lic
    end
    pcall(function()
      lic = vehicle.BP_Lobby_VehicleLicenseComponent
    end)
    if slua.isValid(lic) then
      return lic
    end
    pcall(function()
      local cls = import("VehicleLicenseNumberComponent")
      lic = vehicle:GetComponentByClass(cls)
    end)
    return slua.isValid(lic) and lic or nil
  end
  
  function F.applyVehicleChassisLight(vehicle, skinId, lightId)
    if _G.LexusConfig and _G.LexusConfig.ModSkin == false then
      return false
    end
    skinId = tonumber(skinId)
    lightId = tonumber(lightId) or F.getDesiredChassisLight(skinId)
    if not F.isChassisLightId(lightId) then
      return false
    end
    if not slua.isValid(vehicle) then
      return false
    end
    if skinId and 0 < skinId then
      F.requestResourceDownload(skinId)
    end
    F.requestResourceDownload(lightId)
    local applied = false
    pcall(function()
      if vehicle.SetChassisLightShowData then
        vehicle:SetChassisLightShowData(lightId)
        applied = true
      end
    end)
    local lic = F.getVehicleLicenseComp(vehicle)
    if not slua.isValid(lic) then
      return applied
    end
    pcall(function()
      local vid = skinId
      if not vid or vid <= 0 then
        pcall(function()
          if vehicle.GetAvatarId then
            vid = tonumber(vehicle:GetAvatarId())
          end
        end)
      end
      if not vid or vid <= 0 then
        pcall(function()
          vid = tonumber(lic.LicensePlate and lic.LicensePlate.ItemID)
        end)
      end
      if vid and 0 < vid then
        lic.curVehicleAvatarId = vid
        if lic.ChangeNetData_ItemID then
          lic:ChangeNetData_ItemID(vid)
        elseif lic.LicensePlate then
          lic.LicensePlate.ItemID = vid
        end
      end
      if lic.LicensePlate then
        lic.LicensePlate.ChassisLightId = lightId
      end
      if lic.SetChassisLightData and vid and 0 < vid then
        lic:SetChassisLightData(vid, lightId)
      elseif lic.PreChangeChassisLight then
        lic:PreChangeChassisLight()
      end
      applied = true
    end)
    return applied
  end
  
  function F.scheduleChassisLightApply(vehicle, skinId)
    skinId = tonumber(skinId)
    local vref = slua.isValid(vehicle) and vehicle or nil
    
    local function try()
      local v = slua.isValid(vref) and vref or F.getCurrentVehicleForSkin()
      if slua.isValid(v) then
        F.applyVehicleChassisLight(v, skinId)
      end
    end
    
    F.later(0.4, try)
    F.later(1.1, try)
  end
  
  function F.getVehicleShape(vehicle)
    if not slua.isValid(vehicle) then
      return nil
    end
    local shape = vehicle.VehicleShapeType
    if shape and tonumber(shape) >= 0 then
      return tonumber(shape)
    end
    pcall(function()
      local UAvatarUtils = import("AvatarUtils")
      local defId = vehicle.AvatarDefaultCfg and vehicle.AvatarDefaultCfg.TypeSpecificID
      if defId and tonumber(defId) > 0 then
        shape = UAvatarUtils.GetVehicleShapeBySkinID(tonumber(defId))
      end
    end)
    return shape and tonumber(shape) >= 0 and tonumber(shape) or nil
  end
  
  function F.getDesiredVehicleSkinForShape(shape)
    shape = tonumber(shape)
    if not shape or shape < 0 then
      return nil
    end
    F.syncVehicleCacheFromDataMgr()
    local UAvatarUtils = import("AvatarUtils")
    local vst = F.buildVstInBattleFromSlots()
    for _, list in pairs(vst) do
      local skin = list and tonumber(list[1])
      if skin and 0 < skin then
        local s = UAvatarUtils.GetVehicleShapeBySkinID(skin)
        if s == shape then
          return skin
        end
      end
    end
    local pc = F.getPC()
    if slua.isValid(pc) and pc.VehicleAvatarList then
      local skin = tonumber(pc.VehicleAvatarList:Get(shape))
      if skin and 0 < skin then
        return skin
      end
    end
    return nil
  end
  
  function F.getVehicleAvatarComp(vehicle)
    if not slua.isValid(vehicle) then
      return nil
    end
    local av
    pcall(function()
      av = vehicle.VehicleAvatar
    end)
    if slua.isValid(av) then
      return av
    end
    pcall(function()
      if vehicle.GetAvatarComponent then
        av = vehicle:GetAvatarComponent()
      end
    end)
    if slua.isValid(av) then
      return av
    end
    pcall(function()
      av = vehicle.VehicleAvatarComponent_BP
    end)
    if slua.isValid(av) then
      return av
    end
    return nil
  end
  
  function F.getCurrentVehicleForSkin()
    local char = F.getLocalChar()
    if char and slua.isValid(char) then
      local v
      pcall(function()
        v = char.CurrentVehicle
      end)
      if slua.isValid(v) then
        return v
      end
    end
    return F.getMatchVehicle()
  end
  
  function F.forceVehicleAvatar(skinId, vehicle)
    if not _G.LexusConfig.ModSkin then
      return false
    end
    skinId = tonumber(skinId)
    if not skinId or skinId <= 0 then
      return false
    end
    if not F.isResourcesReady(skinId) then
      F.requestResourceDownload(skinId)
      return false
    end
    vehicle = slua.isValid(vehicle) and vehicle or F.getCurrentVehicleForSkin()
    if not slua.isValid(vehicle) then
      return false
    end
    local av = F.getVehicleAvatarComp(vehicle)
    if not slua.isValid(av) then
      return false
    end
    local applied = false
    F.prepVehicleSwitchEffect(av, vehicle)
    pcall(function()
      if av.CanChangeAvatar ~= nil then
        av.CanChangeAvatar = true
      end
    end)
    pcall(function()
      av:ChangeItemAvatar(skinId, true)
      applied = true
      _G.CurrentEquipVehicleID = skinId
    end)
    if applied then
      F.scheduleChassisLightApply(vehicle, skinId)
    end
    return applied
  end
  
  function F.vehicleAvatarTemper()
    local vehicle = F.getCurrentVehicleForSkin()
    if not slua.isValid(vehicle) then
      return
    end
    local av = F.getVehicleAvatarComp(vehicle)
    if not slua.isValid(av) then
      return
    end
    local defaultId = 0
    pcall(function()
      defaultId = tonumber(av:GetDefaultAvatarID()) or 0
    end)
    if defaultId <= 0 then
      return
    end
    local shape
    pcall(function()
      shape = tonumber(import("AvatarUtils").GetVehicleShapeBySkinID(defaultId))
    end)
    local skinId
    if VEHSEL.override and slua.isValid(VEHSEL.overrideVehicle) and VEHSEL.overrideVehicle == vehicle then
      skinId = VEHSEL.override
    end
    if not skinId and shape then
      skinId = VEHSEL.byShape[shape]
    end
    skinId = skinId or F.getDesiredVehicleSkinForShape(shape)
    skinId = tonumber(skinId)
    if not skinId or skinId <= 0 or skinId == defaultId then
      return
    end
    local cur = 0
    pcall(function()
      cur = tonumber(vehicle.GetAvatarId and vehicle:GetAvatarId()) or 0
    end)
    if cur <= 0 then
      pcall(function()
        cur = tonumber(vehicle.GetVehicleSkinItemID and vehicle:GetVehicleSkinItemID()) or 0
      end)
    end
    if cur == skinId then
      return
    end
    F.forceVehicleAvatar(skinId, vehicle)
  end
  
  function F.vehicleSkinTick()
    if not _G.LexusConfig.ModSkin then
      return
    end
    F.vehicleAvatarTemper()
    pcall(function()
      local char = F.getLocalChar()
      if char then
        F.matchApplyFaceWear(char)
      end
    end)
    local now = os.clock()
    if now - _vehTickLastApply < 5.0 then
      return
    end
    _vehTickLastApply = now
    F.applyVehicleSkinsToPC()
  end
  
  function F.startVehicleSkinTicker()
    pcall(function()
      if not _ticker then
        return
      end
      if _G.AddOutfitVehTickerId then
        return
      end
      if _ticker.AddTimerLoop then
        _G.AddOutfitVehTickerId = _ticker.AddTimerLoop(1.0, function()
          local fn = _G.AddOutfit and _G.AddOutfit.vehicleSkinTick
          if fn then
            pcall(fn)
          end
        end, -1, 1.0)
      end
    end)
  end
  
  function F.matchApplyVehicleSkin(skinId)
    skinId = tonumber(skinId)
    if not skinId or skinId <= 0 then
      return false
    end
    local vehicle = F.getCurrentVehicleForSkin()
    VEHSEL.override = skinId
    VEHSEL.overrideVehicle = slua.isValid(vehicle) and vehicle or nil
    pcall(function()
      local UAvatarUtils = import("AvatarUtils")
      local shape = tonumber(UAvatarUtils.GetVehicleShapeBySkinID(skinId))
      if shape and 0 <= shape then
        VEHSEL.byShape[shape] = skinId
      end
      local av = F.getVehicleAvatarComp(vehicle)
      if slua.isValid(av) then
        local defaultId = tonumber(av:GetDefaultAvatarID()) or 0
        if 0 < defaultId then
          local defShape = tonumber(UAvatarUtils.GetVehicleShapeBySkinID(defaultId))
          if defShape and 0 <= defShape then
            VEHSEL.byShape[defShape] = skinId
          end
        end
      end
    end)
    F.applyVehicleSkinsToPC(F.getPC())
    local ok = F.forceVehicleAvatar(skinId, vehicle)
    F.startVehicleSkinTicker()
    return ok
  end
  
  function F.autoApplyVehicleSkinOnEnter(vehicle)
    if not _G.LexusConfig.ModSkin then
      return
    end
    if not slua.isValid(vehicle) then
      return
    end
    F.syncVehicleCacheFromDataMgr()
    F.applyVehicleSkinsToPC(F.getPC())
    F.startVehicleSkinTicker()
    F.later(0.35, function()
      pcall(F.vehicleAvatarTemper)
    end)
    F.later(0.9, function()
      pcall(F.vehicleAvatarTemper)
    end)
    F.later(0.5, function()
      local skinId
      pcall(function()
        skinId = tonumber(vehicle.GetAvatarId and vehicle:GetAvatarId())
      end)
      F.scheduleChassisLightApply(vehicle, skinId)
    end)
  end
  
  local function GetOutfitConfigPaths(fileName)
    local paths = {
      "//storage/emulated/0/Android/data/com.tencent.ig/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Paks/" .. fileName,
      "//storage/emulated/0/Android/data/com.vng.pubgmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Paks/" .. fileName,
      "//storage/emulated/0/Android/data/com.pubg.krmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Paks/" .. fileName,
      "//storage/emulated/0/Android/data/com.rekoo.pubgm/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Paks/" .. fileName,
      "//storage/emulated/0/Android/data/com.pubg.imobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Paks/" .. fileName,
      "/Documents/ShadowTrackerExtra/Saved/Paks/" .. fileName,
      "/Documents/ShadowTrackerExtra/Saved/Paks/puffer_temp/" .. fileName,
      "ShadowTrackerExtra/Saved/Paks/" .. fileName,
      "../../ShadowTrackerExtra/Saved/Paks/" .. fileName
    }
    pcall(function()
      if os and os.getenv then
        local homeDir = os.getenv("HOME")
        if homeDir and homeDir ~= "" then
          table.insert(paths, 1, homeDir .. "/Documents/ShadowTrackerExtra/Saved/Paks/" .. fileName)
        end
      end
    end)
    return paths
  end
  
  local CONFIG_PATHS = GetOutfitConfigPaths("@Lion_ZG_outfit.json")
  local PERSIST_SLOTS = {
    {
      "outfit",
      "outfitRes",
      "outfitIns",
      "AddOutfitLastLobbyOutfitRes"
    },
    {
      "tshirt",
      "tshirtRes",
      "tshirtIns",
      "AddOutfitLastLobbyTshirtRes"
    },
    {
      "pants",
      "pantsRes",
      "pantsIns",
      "AddOutfitLastLobbyPantsRes"
    },
    {
      "shoes",
      "shoesRes",
      "shoesIns",
      "AddOutfitLastLobbyShoesRes"
    },
    {
      "hat",
      "hatRes",
      "hatIns",
      "AddOutfitLastLobbyHatRes"
    },
    {
      "mask",
      "maskRes",
      "maskIns",
      "AddOutfitLastLobbyMaskRes"
    },
    {
      "glass",
      "glassRes",
      "glassIns",
      "AddOutfitLastLobbyGlassRes"
    },
    {
      "bag",
      "bagRes",
      "bagIns",
      "AddOutfitLastLobbyBagRes"
    },
    {
      "helmet",
      "helmetRes",
      "helmetIns",
      "AddOutfitLastLobbyHelmetRes"
    },
    {
      "parachute",
      "parachuteRes",
      "parachuteIns",
      "AddOutfitLastLobbyParachuteRes"
    },
    {
      "glider",
      "gliderRes",
      "gliderIns",
      "AddOutfitLastLobbyGliderRes"
    },
    {
      "gloves",
      "glovesRes",
      "glovesIns",
      "AddOutfitLastLobbyGlovesRes"
    }
  }
  
  function F.isPersistableWearRes(resID)
    resID = tonumber(resID)
    if not resID or resID <= 0 then
      return false
    end
    if F.isInjectedRes(resID) then
      return true
    end
    if F.isParachuteRes(resID) or F.isGlideRes(resID) then
      return true
    end
    if PERSIST.configSlots then
      for _, v in pairs(PERSIST.configSlots) do
        if tonumber(v) == resID then
          return true
        end
      end
    end
    return false
  end
  
  function F.persistRememberSlot(slotName, resID)
    slotName = slotName and tostring(slotName)
    resID = tonumber(resID)
    if not (slotName and resID) or resID <= 0 then
      return
    end
    PERSIST.configSlots = PERSIST.configSlots or {}
    PERSIST.configSlots[slotName] = resID
  end
  
  function F.persistForgetSlot(slotName)
    if PERSIST.configSlots and slotName then
      PERSIST.configSlots[tostring(slotName)] = nil
    end
  end
  
  function F.persistLoadSlotsFromSaved(saved)
    if type(saved) ~= "table" then
      return
    end
    PERSIST.configSlots = PERSIST.configSlots or {}
    for _, s in ipairs(PERSIST_SLOTS) do
      local res = tonumber(saved[s[1]])
      if res and 0 < res then
        PERSIST.configSlots[s[1]] = res
      end
    end
    F.applyPersistSlotsToCache()
  end
  
  function F.resolveInsForRes(resID)
    resID = tonumber(resID)
    if not resID or resID <= 0 then
      return nil
    end
    if R.resToIns[resID] then
      return R.resToIns[resID]
    end
    local ins
    pcall(function()
      local wd = require("client.slua.logic.wardrobe.wardrobe_data")
      local list = wd.GetHallDepotItemListByResID and wd:GetHallDepotItemListByResID(resID)
      if list then
        for _, v in pairs(list) do
          local id = tonumber(v.insID or v.instid or v.ins_id)
          if id and 0 < id then
            ins = id
            break
          end
        end
      end
      if not ins then
        local d = wd.GetValidHallDepotItemDataByInsID and wd:GetValidHallDepotItemDataByInsID(resID)
        if not d and wd.GetHallDepotItemDataByResID then
          d = wd:GetHallDepotItemDataByResID(resID)
        end
        if d then
          ins = tonumber(d.insID or d.instid or d.ins_id)
        end
      end
    end)
    return ins
  end
  
  function F.applyPersistSlotsToCache()
    if not PERSIST.configSlots then
      return
    end
    local cch = F.cache()
    for _, s in ipairs(PERSIST_SLOTS) do
      local slotName, cacheResKey, cacheInsKey, globalKey = s[1], s[2], s[3], s[4]
      local res = tonumber(PERSIST.configSlots[slotName])
      if res and 0 < res then
        cch[cacheResKey] = res
        _G[globalKey] = res
        local ins = F.resolveInsForRes(res)
        if ins and 0 < ins then
          cch[cacheInsKey] = ins
        end
      end
    end
  end
  
  function F.getDesiredGliderRes()
    F.applyPersistSlotsToCache()
    local r = tonumber(PERSIST.configSlots and PERSIST.configSlots.glider)
    if r and 0 < r then
      return r
    end
    F.syncAirborneCacheFromLobby()
    return F.getDesiredWear("gliderRes", "gliderRes", "AddOutfitLastLobbyGliderRes")
  end
  
  function F.getDesiredParachuteRes()
    F.applyPersistSlotsToCache()
    local r = tonumber(PERSIST.configSlots and PERSIST.configSlots.parachute)
    if r and 0 < r then
      return r
    end
    F.syncAirborneCacheFromLobby()
    return F.getDesiredWear("parachuteRes", "parachuteRes", "AddOutfitLastLobbyParachuteRes")
  end
  
  function F.getAvatarComp2(char)
    if not char or not slua.isValid(char) then
      return nil
    end
    local comp
    pcall(function()
      if char.getAvatarComponent2 then
        comp = char:getAvatarComponent2()
      end
      if (not comp or not slua.isValid(comp)) and char.AvatarComponent2 then
        comp = char.AvatarComponent2
      end
      if (not comp or not slua.isValid(comp)) and char.CharacterAvatarComp2_BP then
        comp = char.CharacterAvatarComp2_BP
      end
    end)
    return comp
  end
  
  function F.isCharacterAirborne(char)
    if not char or not slua.isValid(char) then
      return false
    end
    local ok, r = pcall(function()
      local EParachuteState = import("EParachuteState")
      local st = char.ParachuteState
      return st and st ~= EParachuteState.PS_None
    end)
    return ok and r == true
  end
  
  function F.reapplyWeaponsFromConfig()
    local wmap = F.sanitizeConfigWeapons(PERSIST.configWeapons)
    local dropped = false
    for k in pairs(PERSIST.configWeapons or {}) do
      if not wmap[tonumber(k) or k] then
        dropped = true
        break
      end
    end
    PERSIST.configWeapons = wmap
    if dropped then
      F.persistMarkDirty()
    end
    if not next(wmap) then
      return false
    end
    local cch = F.cache()
    local any = false
    for wid, res in pairs(wmap) do
      wid, res = tonumber(wid), tonumber(res)
      local ins = res and R.resToIns[res]
      if wid and ins and F.isInjectedIns(ins) then
        cch.weapons[wid] = {resID = res, insID = ins}
        if F.equipWeaponSkin(wid, ins) then
          any = true
        else
          F.syncWeaponArmorySilent(wid, ins)
        end
      end
    end
    return any
  end
  
  function F.persistEncode()
    local cch = F.cache()
    local parts = {}
    for _, s in ipairs(PERSIST_SLOTS) do
      local res = tonumber(PERSIST.configSlots and PERSIST.configSlots[s[1]]) or tonumber(cch[s[2]])
      if res and 0 < res and F.isPersistableWearRes(res) then
        parts[#parts + 1] = string.format("  \"%s\": %d", s[1], res)
      end
    end
    local wparts = {}
    local wmap = {}
    for wid, res in pairs(F.sanitizeConfigWeapons(PERSIST.configWeapons)) do
      wmap[wid] = res
    end
    for wid, w in pairs(cch.weapons or {}) do
      local res = w and tonumber(w.resID)
      wid = tonumber(wid)
      if F.isValidWeaponPersistEntry(wid, res) then
        wmap[wid] = res
      end
    end
    for wid, res in pairs(wmap) do
      wparts[#wparts + 1] = string.format("    \"%d\": %d", wid, res)
    end
    table.sort(wparts)
    parts[#parts + 1] = "  \"weapons\": {\n" .. table.concat(wparts, ",\n") .. [[

  }]]
    local vparts = {}
    
    local function appendVehicleSlots(src)
      for subType, slots in pairs(src or {}) do
        local sparts = {}
        if type(slots) == "table" then
          for idx, val in pairs(slots) do
            local res = type(val) == "table" and tonumber(val.resID) or tonumber(val)
            if res and 0 < res then
              sparts[#sparts + 1] = string.format("      \"%d\": %d", tonumber(idx), res)
            end
          end
        end
        table.sort(sparts)
        if 0 < #sparts then
          vparts[#vparts + 1] = string.format([[
    "%d": {
%s
    }]], tonumber(subType), table.concat(sparts, ",\n"))
        end
      end
    end
    
    local hasCacheSlots = false
    for _ in pairs(cch.vehicleSlots or {}) do
      hasCacheSlots = true
      break
    end
    if hasCacheSlots then
      appendVehicleSlots(cch.vehicleSlots)
    elseif PERSIST.configVehicleSlots then
      appendVehicleSlots(PERSIST.configVehicleSlots)
    end
    local mparts = {}
    if DataMgr and DataMgr.MotionSlotList then
      for i, ins in ipairs(DataMgr.MotionSlotList) do
        ins = tonumber(ins)
        if ins and 0 < ins and F.isInjectedIns(ins) then
          local res = R.insToRes[ins]
          if res then
            mparts[#mparts + 1] = string.format("      \"%d\": %d", i, res)
          end
        end
      end
    end
    if 0 < #mparts then
      parts[#parts + 1] = "  \"motions\": {\n" .. table.concat(mparts, ",\n") .. [[

  }]]
    end
    if PERSIST.lobbyVehicleSubType and 0 < PERSIST.lobbyVehicleSubType and PERSIST.lobbyVehicleSubType ~= CHASSIS_LIGHT_SUB and not F.isChassisLightId(PERSIST.lobbyVehicleResID) and F.isVehicleRes(PERSIST.lobbyVehicleResID) then
      parts[#parts + 1] = string.format("  \"lobbyVehicleSubType\": %d", PERSIST.lobbyVehicleSubType)
    end
    if PERSIST.lobbyVehicleResID and 0 < PERSIST.lobbyVehicleResID and F.isVehicleRes(PERSIST.lobbyVehicleResID) then
      parts[#parts + 1] = string.format("  \"lobbyVehicleResID\": %d", PERSIST.lobbyVehicleResID)
    end
    if PERSIST.lobbyVehicleIns and 0 < PERSIST.lobbyVehicleIns and F.isVehicleRes(PERSIST.lobbyVehicleResID or R.insToRes[PERSIST.lobbyVehicleIns]) then
      parts[#parts + 1] = string.format("  \"lobbyVehicleIns\": %d", PERSIST.lobbyVehicleIns)
    end
    local hres = tonumber(cch.hallThemeRes) or tonumber(PERSIST.hallThemeResID)
    if hres and 0 < hres and F.isInjectedRes(hres) then
      parts[#parts + 1] = string.format("  \"hallTheme\": %d", hres)
    end
    local cl = tonumber(PERSIST.configChassisLight)
    if F.isChassisLightId(cl) then
      parts[#parts + 1] = string.format("  \"chassisLight\": %d", cl)
    end
    local cmap = PERSIST.configChassisLightMap
    if cmap and next(cmap) then
      local cparts = {}
      for vid, lid in pairs(cmap) do
        vid, lid = tonumber(vid), tonumber(lid)
        if vid and 0 < vid and F.isChassisLightId(lid) then
          cparts[#cparts + 1] = string.format("    \"%d\": %d", vid, lid)
        end
      end
      table.sort(cparts)
      if 0 < #cparts then
        parts[#parts + 1] = "  \"chassisLightMap\": {\n" .. table.concat(cparts, ",\n") .. [[

  }]]
      end
    end
    return "{\n" .. table.concat(parts, ",\n") .. [[

}
]]
  end
  
  function F.persistWrite(txt)
    if not io or not io.open then
      return false
    end
    if PERSIST.path then
      local f
      pcall(function()
        f = io.open(PERSIST.path, "w")
      end)
      if f then
        f:write(txt)
        f:close()
        return true
      end
      PERSIST.path = nil
    end
    for _, p in ipairs(CONFIG_PATHS) do
      local f
      pcall(function()
        f = io.open(p, "w")
      end)
      if not f then
        pcall(function()
          local dir = p:match("^(.*)/[^/]+$")
          if dir and os and os.execute then
            os.execute("mkdir -p \"" .. dir .. "\"")
          end
        end)
        pcall(function()
          f = io.open(p, "w")
        end)
      end
      if f then
        f:write(txt)
        f:close()
        PERSIST.path = p
        return true
      end
    end
    return false
  end
  
  function F.persistFlush()
    if not PERSIST.dirty then
      return
    end
    PERSIST.dirty = false
    pcall(function()
      local txt = F.persistEncode()
      if txt == PERSIST.lastWritten then
        return
      end
      if F.persistWrite(txt) then
        PERSIST.lastWritten = txt
      end
    end)
  end
  
  function F.persistMarkDirty()
    PERSIST.dirty = true
    if PERSIST.scheduled then
      return
    end
    PERSIST.scheduled = true
    F.later(2.0, function()
      PERSIST.scheduled = false
      F.persistFlush()
    end)
  end
  
  function F.persistParse(txt)
    if not txt or #txt == 0 then
      return nil
    end
    local out = {
      weapons = {},
      vehicleSlots = {}
    }
    local parsed = false
    pcall(function()
      local t = json and json.decode and json.decode(txt)
      if type(t) == "table" then
        for k, v in pairs(t) do
          if k == "weapons" and type(v) == "table" then
            for wk, wv in pairs(v) do
              local wid, res = tonumber(wk), tonumber(wv)
              if F.isValidWeaponPersistEntry(wid, res) then
                out.weapons[wid] = res
              end
            end
          elseif k == "vehicleSlots" and type(v) == "table" then
            for stk, slotMap in pairs(v) do
              local st = tonumber(stk)
              if st then
                out.vehicleSlots[st] = out.vehicleSlots[st] or {}
                for idxStr, res in pairs(slotMap) do
                  local idx, r = tonumber(idxStr), tonumber(res)
                  if idx and r and 0 < r then
                    out.vehicleSlots[st][idx] = r
                  end
                end
              end
            end
          elseif k == "motions" and type(v) == "table" then
            out.motions = {}
            for mk, mv in pairs(v) do
              local slot = tonumber(mk)
              local res = tonumber(mv)
              if slot and res and 0 < res then
                out.motions[slot] = res
              end
            end
          else
            local n = tonumber(v)
            if n and 0 < n then
              out[k] = n
            end
          end
        end
        parsed = true
      end
    end)
    if not parsed then
      for k, v in txt:gmatch("\"([%w_]+)\"%s*:%s*(%d+)") do
        local n = tonumber(v)
        if n and 0 < n then
          local wid = tonumber(k)
          if wid and F.isValidWeaponPersistEntry(wid, n) then
            out.weapons[wid] = n
          elseif not wid then
            out[k] = n
          end
        end
      end
    end
    return out
  end
  
  function F.persistLoadFromDisk()
    if not io or not io.open then
      return
    end
    pcall(function()
      for _, p in ipairs(CONFIG_PATHS) do
        local f
        pcall(function()
          f = io.open(p, "r")
        end)
        if f then
          do
            local txt = f:read("*a")
            f:close()
            PERSIST.path = p
            PERSIST.lastWritten = txt
            PERSIST.loaded = F.persistParse(txt)
            F.persistLoadSlotsFromSaved(PERSIST.loaded)
            if PERSIST.loaded and PERSIST.loaded.vehicleSlots then
              PERSIST.configVehicleSlots = PERSIST.loaded.vehicleSlots
            end
            if PERSIST.loaded and PERSIST.loaded.weapons then
              local raw = PERSIST.loaded.weapons
              PERSIST.configWeapons = F.sanitizeConfigWeapons(raw)
              if next(raw) and not next(PERSIST.configWeapons) then
                F.persistMarkDirty()
              elseif next(raw) then
                for wid, res in pairs(raw) do
                  if not F.isValidWeaponPersistEntry(tonumber(wid), tonumber(res)) then
                    F.persistMarkDirty()
                    break
                  end
                end
              end
            end
            PERSIST.lobbyVehicleSubType = tonumber(PERSIST.loaded and PERSIST.loaded.lobbyVehicleSubType)
            PERSIST.lobbyVehicleResID = tonumber(PERSIST.loaded and PERSIST.loaded.lobbyVehicleResID)
            PERSIST.lobbyVehicleIns = tonumber(PERSIST.loaded and PERSIST.loaded.lobbyVehicleIns)
            if PERSIST.lobbyVehicleSubType or PERSIST.lobbyVehicleIns or PERSIST.lobbyVehicleResID then
              if F.isChassisLightId(PERSIST.lobbyVehicleResID) or PERSIST.lobbyVehicleSubType == CHASSIS_LIGHT_SUB or not F.isVehicleRes(PERSIST.lobbyVehicleResID) then
                PERSIST.lobbyVehicleSubType = nil
                PERSIST.lobbyVehicleResID = nil
                PERSIST.lobbyVehicleIns = nil
              else
                _G.AddOutfitLobbyVeh = _G.AddOutfitLobbyVeh or {}
                _G.AddOutfitLobbyVeh.manual = true
                _G.AddOutfitLobbyVeh.subType = PERSIST.lobbyVehicleSubType
                _G.AddOutfitLobbyVeh.resID = PERSIST.lobbyVehicleResID
                _G.AddOutfitLobbyVeh.insID = PERSIST.lobbyVehicleIns
              end
            end
            PERSIST.hallThemeResID = tonumber(PERSIST.loaded and PERSIST.loaded.hallTheme)
            PERSIST.hallThemeIns = nil
            if PERSIST.hallThemeResID then
              _G.AddOutfitLobbyTheme = _G.AddOutfitLobbyTheme or {}
              _G.AddOutfitLobbyTheme.manual = true
              _G.AddOutfitLobbyTheme.resID = PERSIST.hallThemeResID
            end
            PERSIST.configChassisLight = tonumber(PERSIST.loaded and PERSIST.loaded.chassisLight)
            if PERSIST.loaded and PERSIST.loaded.chassisLightMap then
              PERSIST.configChassisLightMap = PERSIST.loaded.chassisLightMap
            end
            return
          end
        end
      end
    end)
  end
  
  function F.persistApplyLoaded()
    local saved = PERSIST.loaded
    if not saved then
      return
    end
    PERSIST.loaded = nil
    local cch = F.cache()
    local any = false
    for _, s in ipairs(PERSIST_SLOTS) do
      local res = tonumber(saved[s[1]]) or tonumber(PERSIST.configSlots and PERSIST.configSlots[s[1]])
      if res and 0 < res and not cch[s[2]] then
        local ins = R.resToIns[res]
        if ins then
          cch[s[2]], cch[s[3]] = res, ins
          _G[s[4]] = res
          any = true
        end
      end
    end
    PERSIST.configWeapons = F.sanitizeConfigWeapons(saved.weapons or PERSIST.configWeapons)
    if saved.weapons and F.reapplyWeaponsFromConfig() then
      any = true
    end
    if saved.vehicleSlots then
      PERSIST.configVehicleSlots = saved.vehicleSlots
      if F.reapplyVehicleSlotsFromConfig(true) then
        any = true
      end
    end
    if saved.hallTheme then
      PERSIST.hallThemeResID = tonumber(saved.hallTheme)
      if PERSIST.hallThemeResID and F.reapplyHallThemeFromConfig(true) then
        any = true
      end
    end
    if saved.chassisLight then
      PERSIST.configChassisLight = tonumber(saved.chassisLight)
    end
    if saved.chassisLightMap then
      PERSIST.configChassisLightMap = saved.chassisLightMap
    end
    if saved.motions then
      PERSIST.configMotions = saved.motions
      DataMgr.MotionSlotList = DataMgr.MotionSlotList or {}
      for slot, res in pairs(saved.motions) do
        local ins = R.resToIns[res]
        if ins then
          DataMgr.MotionSlotList[slot] = ins
        end
      end
      if EventSystem and EVENTTYPE_MOTION and EVENTID_MOTION_UPDATE_SLOT_LIST then
        EventSystem:postEvent(EVENTTYPE_MOTION, EVENTID_MOTION_UPDATE_SLOT_LIST)
      end
    end
    if any then
      _matchApplied = false
      F.perfInvalidateLobby()
    end
  end
  
  function F.getEntity()
    local ok, dc = pcall(require, "client.slua.logic.wardrobe.logic_wardrobe_data_center")
    if not ok or not dc then
      return nil
    end
    local ok2, e = pcall(dc.GetWardrobeData)
    return ok2 and e or nil
  end
  
  function F.firstInsForRes(entity, resID)
    local arr = entity.ResIDToIndexArrayMap and entity.ResIDToIndexArrayMap[resID]
    if not arr then
      return nil
    end
    for _, idx in pairs(arr) do
      local d = entity._data[idx]
      if d and d.count and d.count > 0 then
        return d.insID
      end
    end
    return nil
  end
  
  function F.injectOne(entity, resID, insID)
    local ownedIns = F.firstInsForRes(entity, resID)
    if ownedIns then
      F.ensureInjectedItemAlive(entity, resID, ownedIns)
      R.resToIns[resID] = ownedIns
      R.insToRes[ownedIns] = resID
      F.indexWeaponSkin(resID, ownedIns)
      return true
    end
    local row = {
      instid = insID,
      res_id = resID,
      count = 1,
      lock_cnt = 0,
      isnew = 0,
      valid_hours = 0,
      expire_ts = 0
    }
    entity:AddData(row)
    pcall(function()
      if entity.LoadConfigForData and CDataTable and CDataTable.GetTableData then
        local idx = entity._DataCount
        if idx and entity._data[idx] then
          entity:LoadConfigForData(entity._data[idx], CDataTable.GetTableData)
        end
      end
    end)
    R.insToRes[insID] = resID
    R.resToIns[resID] = insID
    F.indexWeaponSkin(resID, insID)
    return true
  end
  
  function F.reviveExpiredOwned(entity)
    entity = entity or F.getEntity()
    if not (entity and entity.bInit) or not entity._data then
      return
    end
    local now = 0
    pcall(function()
      local TimeUtil = require("client.common.time_util")
      now = tonumber(TimeUtil.GetServerTimeInSec()) or 0
    end)
    if now <= 0 then
      return
    end
    _G.AddOutfitRevived = _G.AddOutfitRevived or {}
    local n = 0
    for i = 1, entity._DataCount or #entity._data do
      local d = entity._data[i]
      if d then
        local exp = tonumber(d.expire_ts or d.expireTS) or 0
        local res = tonumber(d.res_id or d.resID)
        local ins = tonumber(d.instid or d.insID)
        if 0 < exp and now >= exp and res and ins and 0 < (tonumber(d.count) or 0) then
          d.expire_ts = 0
          if d.expireTS ~= nil then
            d.expireTS = 0
          end
          if d.valid_hours ~= nil then
            d.valid_hours = 0
          end
          _G.AddOutfitRevived[res] = ins
          n = n + 1
        end
      end
    end
  end
  
  function F.mergeRevivedIntoMaps()
    for res, ins in pairs(_G.AddOutfitRevived or {}) do
      if not R.resToIns[res] then
        R.resToIns[res] = ins
        R.insToRes[ins] = res
        F.indexWeaponSkin(res, ins)
      end
    end
  end
  
  function F.injectArmory(resID, insID)
    local wid = F.weaponIdFromSkin(resID)
    if not wid then
      return
    end
    local Arm = require("client.logic.armory.logic_armory")
    Arm.rsp_list = Arm.rsp_list or {
      skin_list = {},
      install_list = {}
    }
    Arm.rsp_list.skin_list = Arm.rsp_list.skin_list or {}
    Arm.rsp_list.install_list = Arm.rsp_list.install_list or {}
    if not Arm.rsp_list.skin_list[wid] then
      Arm.rsp_list.skin_list[wid] = {}
    end
    Arm.rsp_list.skin_list[wid][resID] = {is_open = 1}
    Arm.WardrobeInsList = Arm.WardrobeInsList or {}
    Arm.WardrobeInsList[resID] = insID
  end
  
  function F.mergeInjectedArmorySkins()
    for _, skins in pairs(R.byWeapon) do
      for resID, insID in pairs(skins) do
        F.injectArmory(resID, insID)
      end
    end
  end
  
  function F.injectAll(entity)
    if _G.LexusConfig and _G.LexusConfig.ModSkin == false then
      return false
    end
    entity = entity or F.getEntity()
    if not entity or not entity.bInit then
      return false
    end
    local n, nNew = 0, 0
    local expandedItems = {}
    for _, resID in ipairs(ITEMS) do
      table.insert(expandedItems, resID)
      local resNum = tonumber(resID)
      if resNum then
        local isBag = 1501000000 <= resNum and resNum <= 1501999999
        local isHelmet = 1502000000 <= resNum and resNum <= 1502999999 or 1505000000 <= resNum and resNum <= 1505999999
        if isBag or isHelmet then
          table.insert(expandedItems, resNum + 1000)
          table.insert(expandedItems, resNum + 2000)
        end
      end
    end
    for i, resID in ipairs(expandedItems) do
      local insID = INS_BASE + i
      local had = R.resToIns[resID] ~= nil
      if F.injectOne(entity, resID, insID) then
        n = n + 1
        if not had then
          nNew = nNew + 1
        end
        local c = F.cfg(resID)
        if GUN_SUB[F.subType(c)] or F.subType(c) == MELEE_ID then
          F.injectArmory(resID, insID)
        end
      end
    end
    if not _G.AddOutfitUnexpireDone then
      _G.AddOutfitUnexpireDone = true
      pcall(F.reviveExpiredOwned, entity)
    end
    F.mergeRevivedIntoMaps()
    F.sanitizeAllInjectedExpire()
    F.ensureInjectedResources()
    return 0 < n
  end
  
  function F.refreshWardrobe()
    pcall(function()
      if EventSystem and EVENTTYPE_WARDROBE then
        if EVENTID_WARDROBE_UPDATE_ITEM_LIST then
          EventSystem:postEvent(EVENTTYPE_WARDROBE, EVENTID_WARDROBE_UPDATE_ITEM_LIST)
        end
        if EVENTID_WARDROBE_UPDATE_AVATAR_LIST then
          EventSystem:postEvent(EVENTTYPE_WARDROBE, EVENTID_WARDROBE_UPDATE_AVATAR_LIST)
        end
        if EVENTID_WARDROBE_UPDATE_GUN_LIST then
          EventSystem:postEvent(EVENTTYPE_WARDROBE, EVENTID_WARDROBE_UPDATE_GUN_LIST, -1)
        end
      end
    end)
  end
  
  function F.refreshWardrobeOnce()
    if LOBBY.wardrobeRefreshed then
      return
    end
    LOBBY.wardrobeRefreshed = true
    F.refreshWardrobe()
  end
  
  function F.scheduleInjectRefresh()
    LOBBY.injectRefreshGen = (LOBBY.injectRefreshGen or 0) + 1
    local gen = LOBBY.injectRefreshGen
    F.later(0.4, function()
      if gen ~= LOBBY.injectRefreshGen then
        return
      end
      F.refreshWardrobe()
    end)
  end
  
  function F.putOnOutfit(insID)
    insID = tonumber(insID)
    local resID = R.insToRes[insID]
    if not resID then
      local wd = require("client.slua.logic.wardrobe.wardrobe_data")
      local d0 = wd:GetValidHallDepotItemDataByInsID(insID) or wd:GetHallDepotItemDataByInsID(insID)
      resID = d0 and tonumber(d0.resID or d0.res_id)
    end
    if not resID or resID <= 0 then
      return
    end
    if not R.insToRes[insID] then
      R.insToRes[insID] = resID
      R.resToIns[resID] = insID
    end
    F.ensureDepotItemValid(insID, resID)
    if not F.isResourcesReady(resID) then
      F.requestResourceDownload(resID)
      return
    end
    if not F.isSuitRes(resID) then
      if F.isTshirtRes(resID) then
        return F.putOnRoleWear(insID)
      end
      return
    end
    local wd = require("client.slua.logic.wardrobe.wardrobe_data")
    local d = wd:GetHallDepotItemDataByInsID(insID)
    if not d then
      return
    end
    if F.isRoleWearOn(insID) then
      return true
    end
    
    local function suitFilter(r)
      return F.isSuitRes(r)
    end
    
    local oldIns, oldRes = F.findWornInsBySubType(OUTFIT_SUB, suitFilter)
    F.removeRoleWearBySubType(OUTFIT_SUB, suitFilter)
    F.saveEquip(resID, insID)
    local slot = PKG_SLOT
    pcall(function()
      local wfu = require("client.slua.logic.wardrobe.fashionbag.wardrobe_fashion_utils")
      local idx = wfu.GetRoleWearIndexBySubType and wfu:GetRoleWearIndexBySubType(OUTFIT_SUB)
      if idx then
        slot = idx
      end
    end)
    local olditem
    if oldIns and oldIns ~= insID then
      olditem = {
        res_id = oldRes or R.insToRes[oldIns],
        count = 1,
        instid = oldIns
      }
    end
    local WRH = require("client.network.Protocol.WardRobeHandler")
    local item = {
      res_id = resID,
      count = 1,
      instid = insID
    }
    WRH.on_depot_put_on_rsp(NET_OK, item, olditem, slot, insID, oldIns or 0)
    pcall(function()
      local av = require("client.slua.logic.wardrobe.logic_wardrobe_avatar")
      av:AddToWearInfo(OUTFIT_SUB, insID, resID, 0, 0)
      F.syncFashionBagRolewear()
    end)
  end
  
  function F.putOnHat(insID)
    insID = tonumber(insID)
    local resID = R.insToRes[insID]
    if not resID then
      local wd = require("client.slua.logic.wardrobe.wardrobe_data")
      local d0 = wd:GetValidHallDepotItemDataByInsID(insID) or wd:GetHallDepotItemDataByInsID(insID)
      resID = d0 and tonumber(d0.resID or d0.res_id)
    end
    if not resID or resID <= 0 then
      return
    end
    if not R.insToRes[insID] then
      R.insToRes[insID] = resID
      R.resToIns[resID] = insID
    end
    F.ensureDepotItemValid(insID, resID)
    if not F.isResourcesReady(resID) then
      F.requestResourceDownload(resID)
      return
    end
    local wd = require("client.slua.logic.wardrobe.wardrobe_data")
    local d = wd:GetHallDepotItemDataByInsID(insID)
    if not d then
      return
    end
    local st = F.subType(F.cfg(resID)) or HAT_SUB
    if F.isRoleWearOn(insID) then
      return true
    end
    local oldIns, oldRes = F.findWornInsBySubType(st)
    if not oldIns and st ~= HAT_SUB then
      oldIns, oldRes = F.findWornInsBySubType(HAT_SUB)
    end
    F.removeRoleWearBySubType(st)
    if st ~= HAT_SUB then
      F.removeRoleWearBySubType(HAT_SUB)
    end
    F.saveEquip(resID, insID)
    local slot = 1
    pcall(function()
      local wfu = require("client.slua.logic.wardrobe.fashionbag.wardrobe_fashion_utils")
      local idx = wfu.GetRoleWearIndexBySubType and wfu:GetRoleWearIndexBySubType(st)
      if idx then
        slot = idx
      end
    end)
    local olditem
    if oldIns and oldIns ~= insID then
      olditem = {
        res_id = oldRes or R.insToRes[oldIns],
        count = 1,
        instid = oldIns
      }
    end
    local WRH = require("client.network.Protocol.WardRobeHandler")
    local item = {
      res_id = resID,
      count = 1,
      instid = insID,
      color = d.color,
      pattern = d.pattern
    }
    WRH.on_depot_put_on_rsp(NET_OK, item, olditem, slot, insID, oldIns or 0)
    pcall(function()
      local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
      fbd:SetHeadShow(insID)
      F.syncFashionBagRolewear()
    end)
    F.invalidateSocialWearCache()
  end
  
  function F.putOnFaceAccessory(insID)
    insID = tonumber(insID)
    local resID = R.insToRes[insID]
    if not resID then
      local wd = require("client.slua.logic.wardrobe.wardrobe_data")
      local d0 = wd:GetValidHallDepotItemDataByInsID(insID) or wd:GetHallDepotItemDataByInsID(insID)
      resID = d0 and tonumber(d0.resID or d0.res_id)
    end
    if not resID or resID <= 0 then
      return
    end
    if not R.insToRes[insID] then
      R.insToRes[insID] = resID
      R.resToIns[resID] = insID
    end
    F.ensureDepotItemValid(insID, resID)
    if not F.isResourcesReady(resID) then
      F.requestResourceDownload(resID)
      return
    end
    local wd = require("client.slua.logic.wardrobe.wardrobe_data")
    local d = wd:GetHallDepotItemDataByInsID(insID)
    if not d then
      return
    end
    local st = F.subType(F.cfg(resID)) or tonumber(d.itemSubType)
    if not FACE_SUBS[st] then
      return
    end
    if F.isRoleWearOn(insID) then
      return true
    end
    local oldIns, oldRes = F.findWornInsBySubType(st)
    F.removeRoleWearBySubType(st)
    F.saveEquip(resID, insID)
    local slot = st == MASK_SUB and 2 or 6
    pcall(function()
      local wfu = require("client.slua.logic.wardrobe.fashionbag.wardrobe_fashion_utils")
      local idx = wfu.GetRoleWearIndexBySubType and wfu:GetRoleWearIndexBySubType(st)
      if idx then
        slot = idx
      end
    end)
    local olditem
    if oldIns and oldIns ~= insID then
      olditem = {
        res_id = oldRes or R.insToRes[oldIns],
        count = 1,
        instid = oldIns
      }
    end
    local WRH = require("client.network.Protocol.WardRobeHandler")
    local item = {
      res_id = resID,
      count = 1,
      instid = insID,
      color = d.color,
      pattern = d.pattern
    }
    WRH.on_depot_put_on_rsp(NET_OK, item, olditem, slot, insID, oldIns or 0)
    pcall(function()
      F.syncFashionBagRolewear()
    end)
    F.invalidateSocialWearCache()
  end
  
  function F.canRoleWear(resID, st)
    st = st or F.subType(F.cfg(resID))
    if FACE_SUBS[st] or BODY_SUBS[st] then
      return true
    end
    if st == GLOVES_SUB then
      return true
    end
    if st == OUTFIT_SUB and F.wardrobeTab(resID) == TAB_CLOTHES then
      return true
    end
    return false
  end
  
  function F.putOnRoleWear(insID)
    insID = tonumber(insID)
    local resID = R.insToRes[insID]
    if not resID then
      local wd = require("client.slua.logic.wardrobe.wardrobe_data")
      local d0 = wd:GetValidHallDepotItemDataByInsID(insID) or wd:GetHallDepotItemDataByInsID(insID)
      resID = d0 and tonumber(d0.resID or d0.res_id)
    end
    if not resID or resID <= 0 then
      return
    end
    if not R.insToRes[insID] then
      R.insToRes[insID] = resID
      R.resToIns[resID] = insID
    end
    F.ensureDepotItemValid(insID, resID)
    if not F.isResourcesReady(resID) then
      F.requestResourceDownload(resID)
      return
    end
    local wd = require("client.slua.logic.wardrobe.wardrobe_data")
    local d = wd:GetHallDepotItemDataByInsID(insID)
    if not d then
      return
    end
    local st = F.subType(F.cfg(resID)) or tonumber(d.itemSubType)
    if not F.canRoleWear(resID, st) then
      return
    end
    if F.isRoleWearOn(insID) then
      return true
    end
    local filterFn
    if st == OUTFIT_SUB then
      function filterFn(r)
        return F.wardrobeTab(r) == TAB_CLOTHES
      end
    end
    local oldIns, oldRes = F.findWornInsBySubType(st, filterFn)
    F.removeRoleWearBySubType(st, filterFn)
    F.saveEquip(resID, insID)
    local slot = PKG_SLOT
    pcall(function()
      local wfu = require("client.slua.logic.wardrobe.fashionbag.wardrobe_fashion_utils")
      local idx = wfu.GetRoleWearIndexBySubType and wfu:GetRoleWearIndexBySubType(st)
      if idx then
        slot = idx
      end
    end)
    local olditem
    if oldIns and oldIns ~= insID then
      olditem = {
        res_id = oldRes or R.insToRes[oldIns],
        count = 1,
        instid = oldIns
      }
    end
    local WRH = require("client.network.Protocol.WardRobeHandler")
    local item = {
      res_id = resID,
      count = 1,
      instid = insID,
      color = d.color,
      pattern = d.pattern
    }
    WRH.on_depot_put_on_rsp(NET_OK, item, olditem, slot, insID, oldIns or 0)
    if BAG_SUBS[st] or HELMET_SUBS[st] then
      pcall(function()
        DataMgr.equipmentSkinInsIDTable = DataMgr.equipmentSkinInsIDTable or {}
        DataMgr.equipmentSkinInsIDTable[st] = insID
        local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
        local bag = fbd.GetCurrentFashionBag and fbd:GetCurrentFashionBag()
        if bag then
          if st == 504 or st == 501 then
            DataMgr.equipmentSkinInsIDTable[504] = insID
            bag.bag_skin = insID
            local HT = require("client.logic.lobby.hall_theme_utils")
            if HT and HT.PutOnBag then
              HT.PutOnBag(fbd:GetFashionBagUseIndex())
            end
          elseif st == 505 or st == 502 then
            DataMgr.equipmentSkinInsIDTable[505] = insID
            bag.helmet_skin = insID
            fbd:SetHeadShow(insID)
            local WRH = require("client.network.Protocol.WardRobeHandler")
            if WRH and WRH.send_depot_set_head_show_req then
              WRH.send_depot_set_head_show_req(insID)
            end
          end
        end
        local lav = require("client.slua.logic.wardrobe.logic_wardrobe_avatar")
        if lav and lav.AvatarChange then
          lav:AvatarChange(resID, true, 0, 0)
        end
      end)
    end
    pcall(function()
      F.syncFashionBagRolewear()
    end)
    F.invalidateSocialWearCache()
  end
  
  function F.putOnGloves(insID)
    insID = tonumber(insID)
    local resID = R.insToRes[insID]
    if not resID then
      local wd = require("client.slua.logic.wardrobe.wardrobe_data")
      local d0 = wd:GetValidHallDepotItemDataByInsID(insID) or wd:GetHallDepotItemDataByInsID(insID)
      resID = d0 and tonumber(d0.resID or d0.res_id)
    end
    if not resID or resID <= 0 then
      return
    end
    if not R.insToRes[insID] then
      R.insToRes[insID] = resID
      R.resToIns[resID] = insID
    end
    F.ensureDepotItemValid(insID, resID)
    if not F.isResourcesReady(resID) then
      F.requestResourceDownload(resID)
      return
    end
    local wd = require("client.slua.logic.wardrobe.wardrobe_data")
    local d = wd:GetHallDepotItemDataByInsID(insID)
    if not d then
      return
    end
    if F.isRoleWearOn(insID) then
      return true
    end
    local oldIns, oldRes = F.findWornInsBySubType(GLOVES_SUB)
    F.removeRoleWearBySubType(GLOVES_SUB)
    F.saveEquip(resID, insID)
    local slot = 8
    pcall(function()
      local wfu = require("client.slua.logic.wardrobe.fashionbag.wardrobe_fashion_utils")
      local idx = wfu.GetRoleWearIndexBySubType and wfu:GetRoleWearIndexBySubType(GLOVES_SUB)
      if idx then
        slot = idx
      end
    end)
    local olditem
    if oldIns and oldIns ~= insID then
      olditem = {
        res_id = oldRes or R.insToRes[oldIns],
        count = 1,
        instid = oldIns
      }
    end
    local WRH = require("client.network.Protocol.WardRobeHandler")
    local item = {
      res_id = resID,
      count = 1,
      instid = insID,
      color = d.color,
      pattern = d.pattern,
      expire_ts = 0
    }
    WRH.on_depot_put_on_rsp(NET_OK, item, olditem, slot, insID, oldIns or 0)
    pcall(function()
      local logic_wardrobe_avatar = require("client.slua.logic.wardrobe.logic_wardrobe_avatar")
      logic_wardrobe_avatar:AddToWearInfo(GLOVES_SUB, insID, resID, d.color or 0, d.pattern or 0)
      DataMgr.UpdateRoleWearData(insID, oldIns or 0)
      logic_wardrobe_avatar:AvatarChange(resID, true, d.color, d.pattern)
    end)
    pcall(function()
      local wl = require("client.slua.logic.wardrobe.logic_wardrobe_new")
      if wl.SetClickItemInsId then
        wl:SetClickItemInsId(insID)
      end
    end)
    pcall(function()
      if EventSystem and EVENTTYPE_WARDROBE then
        if EVENTID_WARDROBE_UPDATE_ITEM_LIST then
          EventSystem:postEvent(EVENTTYPE_WARDROBE, EVENTID_WARDROBE_UPDATE_ITEM_LIST)
        end
        if EVENTID_WARDROBE_UPDATE_AVATAR_LIST then
          EventSystem:postEvent(EVENTTYPE_WARDROBE, EVENTID_WARDROBE_UPDATE_AVATAR_LIST)
        end
      end
    end)
    F.invalidateSocialWearCache()
  end
  
  function F.ensureDepotItemValid(insID, resID)
    insID = tonumber(insID)
    if not insID then
      return
    end
    pcall(function()
      local entity = F.getEntity()
      if entity and entity.GetDataByInsID then
        local d = entity:GetDataByInsID(insID)
        if d then
          d.expire_ts = 0
          if d.expireTS ~= nil then
            d.expireTS = 0
          end
          if d.valid_hours ~= nil then
            d.valid_hours = 0
          end
        end
      end
      local wd = require("client.slua.logic.wardrobe.wardrobe_data")
      local hd = wd:GetHallDepotItemDataByInsID(insID)
      if hd then
        hd.expire_ts = 0
        if hd.expireTS ~= nil then
          hd.expireTS = 0
        end
        if hd.valid_hours ~= nil then
          hd.valid_hours = 0
        end
      end
    end)
  end
  
  function F.clearItemExpire(itemData, insID, resID)
    F.ensureDepotItemValid(insID, resID)
    if type(itemData) == "table" then
      itemData.expireTS = 0
      itemData.expire_ts = 0
      itemData.expireTs = 0
    end
  end
  
  function F:onGlideClick(itemData)
    if not itemData then
      return
    end
    local insID = tonumber(itemData.ins_id)
    local resID = tonumber(itemData.res_id)
    F.clearItemExpire(itemData, insID, resID)
    local isGlide = resID and F.isGlideRes(resID)
    if itemData.itemSubType then
      isGlide = isGlide or false
    end
    if insID and resID and isGlide then
      F.saveEquip(resID, insID)
      if F.putOnGlider(insID) then
        pcall(function()
          if self.ShowGlide then
            self:ShowGlide(resID)
          end
          if self.ChangeItemStatus then
            self:ChangeItemStatus(insID, true)
          end
        end)
        return
      end
    end
    if _G.AddOutfitGlideClickOrig then
      F.clearItemExpire(itemData, insID, resID)
      return _G.AddOutfitGlideClickOrig(self, itemData)
    end
  end
  
  function F:onParachuteClick(itemData)
    if not itemData then
      return
    end
    local insID = tonumber(itemData.ins_id)
    local resID = tonumber(itemData.res_id)
    F.clearItemExpire(itemData, insID, resID)
    if insID and resID and F.isParachuteRes(resID) then
      F.saveEquip(resID, insID)
      if F.putOnParachute(insID) then
        pcall(function()
          if self.ChangeItemStatus then
            self:ChangeItemStatus(insID, true)
          end
        end)
        return
      end
    end
    if _G.AddOutfitParaClickOrig then
      return _G.AddOutfitParaClickOrig(self, itemData)
    end
  end
  
  function F.hookAirborneClick()
    pcall(function()
      local WG = require("client.slua.umg.Wardrobe.subtab_gliding")
      if WG then
        if not WG._AddOutfitGlideWrapped then
          WG._AddOutfitGlideWrapped = true
          _G.AddOutfitGlideClickOrig = WG.ClickItem
        end
        
        function WG:ClickItem(itemData)
          return F.onGlideClick(self, itemData)
        end
      end
      local WP = require("client.slua.umg.Wardrobe.subtab_parachute")
      if WP then
        if not WP._AddOutfitParaWrapped then
          WP._AddOutfitParaWrapped = true
          _G.AddOutfitParaClickOrig = WP.ClickItem
        end
        
        function WP:ClickItem(itemData)
          return F.onParachuteClick(self, itemData)
        end
      end
    end)
    pcall(function()
      local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
      if fbd and not fbd._AddOutfitAirborneFBHooked then
        fbd._AddOutfitAirborneFBHooked = true
        local oG = fbd.UpdateAircraftOrGliding
        
        function fbd:UpdateAircraftOrGliding(putOnID, bAircraft)
          local r = oG(self, putOnID, bAircraft)
          local ins = tonumber(putOnID)
          if ins and 0 < ins then
            local wd = require("client.slua.logic.wardrobe.wardrobe_data")
            local d = wd:GetValidHallDepotItemDataByInsID(ins) or wd:GetHallDepotItemDataByInsID(ins)
            local res = d and tonumber(d.resID)
            if res and F.isGlideRes(res) then
              F.saveEquip(res, ins)
            end
          end
          return r
        end
        
        local oP = fbd.UpdateParachute
        if oP then
          function fbd:UpdateParachute(insID)
            local r = oP(self, insID)
            
            local ins = tonumber(insID)
            if ins and 0 < ins then
              local wd = require("client.slua.logic.wardrobe.wardrobe_data")
              local d = wd:GetValidHallDepotItemDataByInsID(ins) or wd:GetHallDepotItemDataByInsID(ins)
              local res = d and tonumber(d.resID)
              if res and F.isParachuteRes(res) then
                F.saveEquip(res, ins)
              end
            end
            return r
          end
        end
      end
    end)
    pcall(function()
      if not ModuleManager or not ModuleManager.GetModule then
        return
      end
      local FB = ModuleManager.GetModule(ModuleManager.LobbyModuleConfig.FashionBagEditUtils)
      if FB and not FB._AddOutfitFBBagHooked then
        FB._AddOutfitFBBagHooked = true
        local o = FB.PutOnFashionBagItem
        
        function FB:PutOnFashionBagItem(itemData)
          if itemData then
            F.clearItemExpire(itemData, itemData.ins_id, itemData.res_id)
          end
          local r = o(self, itemData)
          if itemData then
            local res = tonumber(itemData.res_id)
            local ins = tonumber(itemData.ins_id)
            if res and ins and (F.isGlideRes(res) or F.isParachuteRes(res)) then
              F.saveEquip(res, ins)
            end
          end
          return r
        end
      end
    end)
  end
  
  function F.putOnParachute(insID)
    insID = tonumber(insID)
    local resID = R.insToRes[insID]
    if not resID then
      local wd = require("client.slua.logic.wardrobe.wardrobe_data")
      local d = wd:GetValidHallDepotItemDataByInsID(insID) or wd:GetHallDepotItemDataByInsID(insID)
      resID = d and tonumber(d.resID)
    end
    if not resID or not F.isParachuteRes(resID) then
      return false
    end
    if not R.insToRes[insID] then
      R.insToRes[insID] = resID
    end
    F.ensureDepotItemValid(insID, resID)
    F.ensureInjectedItemAlive(nil, resID, insID)
    local ready = F.isResourcesReady(resID)
    if not ready then
      F.requestResourceDownload(resID)
    end
    local alreadyEquipped = false
    pcall(function()
      local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
      alreadyEquipped = fbd.GetParachute and tonumber(fbd:GetParachute()) == insID
    end)
    if alreadyEquipped and ready then
      return true
    end
    F.saveEquip(resID, insID)
    pcall(function()
      local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
      if fbd.SetParachute then
        fbd:SetParachute(insID)
      end
      if fbd.UpdateParachute then
        fbd:UpdateParachute(insID)
      end
    end)
    if ready then
      local item = {
        res_id = resID,
        resID = resID,
        instid = insID,
        ins_id = insID,
        insID = insID,
        expire_ts = 0,
        expireTS = 0,
        count = 1
      }
      local WRH = require("client.network.Protocol.WardRobeHandler")
      WRH.on_depot_put_on_rsp(NET_OK, item, nil, 1, insID, 0)
    end
    return true
  end
  
  function F.putOnGlider(insID)
    insID = tonumber(insID)
    local resID = R.insToRes[insID]
    if not resID then
      local wd = require("client.slua.logic.wardrobe.wardrobe_data")
      local d = wd:GetValidHallDepotItemDataByInsID(insID) or wd:GetHallDepotItemDataByInsID(insID)
      resID = d and tonumber(d.resID)
    end
    if not resID or resID <= 0 then
      return false
    end
    local st = F.depotSubType(insID, resID)
    if not F.isGlideRes(resID) and not GLIDER_SUBS[st] then
      return false
    end
    if not R.insToRes[insID] then
      R.insToRes[insID] = resID
    end
    F.ensureDepotItemValid(insID, resID)
    F.ensureInjectedItemAlive(nil, resID, insID)
    local ready = F.isResourcesReady(resID)
    if not ready then
      F.requestResourceDownload(resID)
    end
    local alreadyEquipped = false
    pcall(function()
      local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
      alreadyEquipped = fbd.GetAircraftOrGliding and tonumber(fbd:GetAircraftOrGliding()) == insID
    end)
    if alreadyEquipped and ready then
      return true
    end
    F.saveEquip(resID, insID)
    local bAircraft = false
    pcall(function()
      local ModelDisplayTypeHelper = require("client.logic.avatar.ModelDisplayTypeHelper")
      local st = F.subType(F.cfg(resID))
      bAircraft = ModelDisplayTypeHelper.IsGlideSmoke(st)
    end)
    pcall(function()
      local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
      if fbd.UpdateAircraftOrGliding then
        fbd:UpdateAircraftOrGliding(insID, bAircraft)
      elseif fbd.SetGliding then
        fbd:SetGliding(insID)
        if DataMgr.UpdateEffect then
          DataMgr.UpdateEffect(insID)
        end
      end
    end)
    if ready then
      local item = {
        res_id = resID,
        resID = resID,
        instid = insID,
        ins_id = insID,
        insID = insID,
        expire_ts = 0,
        expireTS = 0,
        count = 1
      }
      local WRH = require("client.network.Protocol.WardRobeHandler")
      WRH.on_depot_put_on_rsp(NET_OK, item, nil, 1, insID, 0)
    end
    return true
  end
  
  function F.syncAirborneToDataMgr()
    F.applyPersistSlotsToCache()
    local cch = F.cache()
    local paraRes = F.getDesiredParachuteRes()
    local gliderRes = F.getDesiredGliderRes()
    if paraRes and 0 < paraRes and not cch.parachuteIns then
      cch.parachuteIns = F.resolveInsForRes(paraRes)
      cch.parachuteRes = paraRes
    end
    if gliderRes and 0 < gliderRes and not cch.gliderIns then
      cch.gliderIns = F.resolveInsForRes(gliderRes)
      cch.gliderRes = gliderRes
    end
    pcall(function()
      local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
      if cch.parachuteIns and tonumber(cch.parachuteIns) > 0 then
        if fbd.SetParachute then
          fbd:SetParachute(cch.parachuteIns)
        end
        if DataMgr.roleData then
          DataMgr.roleData.parachute = tostring(cch.parachuteIns)
        end
      end
      if cch.gliderIns and 0 < tonumber(cch.gliderIns) then
        local bAircraft = false
        if cch.gliderRes then
          pcall(function()
            local MDH = require("client.logic.avatar.ModelDisplayTypeHelper")
            bAircraft = not MDH.IsGlideSmoke(F.subType(F.cfg(cch.gliderRes)))
          end)
        end
        if fbd.UpdateAircraftOrGliding then
          fbd:UpdateAircraftOrGliding(cch.gliderIns, bAircraft)
        elseif fbd.SetGliding then
          fbd:SetGliding(cch.gliderIns)
          if DataMgr.UpdateEffect then
            DataMgr.UpdateEffect(cch.gliderIns)
          end
        end
        if DataMgr.roleData then
          if bAircraft then
            DataMgr.roleData.aircraft_put_id = tostring(cch.gliderIns)
            DataMgr.gliding = cch.gliderIns
          else
            DataMgr.roleData.gliding = tostring(cch.gliderIns)
          end
        end
      end
    end)
  end
  
  function F.putOnGenericInjected(insID)
    insID = tonumber(insID)
    local resID = R.insToRes[insID]
    if not resID then
      return
    end
    if not F.isResourcesReady(resID) then
      F.requestResourceDownload(resID)
      return
    end
    F.saveEquip(resID, insID)
    local WRH = require("client.network.Protocol.WardRobeHandler")
    WRH.on_depot_put_on_rsp(NET_OK, {
      res_id = resID,
      count = 1,
      instid = insID
    }, nil, 1, insID, 0)
  end
  
  function F.clearEquipCache(resID)
    local st = F.subType(F.cfg(resID))
    local cch = F.cache()
    if st == OUTFIT_SUB then
      if F.wardrobeTab(resID) == TAB_CLOTHES then
        cch.tshirtRes, cch.tshirtIns = nil, nil
        _G.AddOutfitLastLobbyTshirtRes = nil
        F.persistForgetSlot("tshirt")
      else
        cch.outfitRes, cch.outfitIns = nil, nil
        _G.AddOutfitLastLobbyOutfitRes = nil
        F.persistForgetSlot("outfit")
      end
    elseif st == HAT_SUB or HEAD_SUBS[st] then
      cch.hatRes, cch.hatIns = nil, nil
      _G.AddOutfitLastLobbyHatRes = nil
      F.persistForgetSlot("hat")
    elseif st == MASK_SUB then
      cch.maskRes, cch.maskIns = nil, nil
      _G.AddOutfitLastLobbyMaskRes = nil
      F.persistForgetSlot("mask")
    elseif st == GLASS_SUB then
      cch.glassRes, cch.glassIns = nil, nil
      _G.AddOutfitLastLobbyGlassRes = nil
      F.persistForgetSlot("glass")
    elseif st == PANTS_SUB then
      cch.pantsRes, cch.pantsIns = nil, nil
      _G.AddOutfitLastLobbyPantsRes = nil
      F.persistForgetSlot("pants")
    elseif st == SHOES_SUB then
      cch.shoesRes, cch.shoesIns = nil, nil
      _G.AddOutfitLastLobbyShoesRes = nil
      F.persistForgetSlot("shoes")
    elseif BAG_SUBS[st] then
      cch.bagRes, cch.bagIns = nil, nil
      _G.AddOutfitLastLobbyBagRes = nil
      F.persistForgetSlot("bag")
    elseif HELMET_SUBS[st] then
      cch.helmetRes, cch.helmetIns = nil, nil
      _G.AddOutfitLastLobbyHelmetRes = nil
      F.persistForgetSlot("helmet")
    elseif st == PARACHUTE_SUB then
      cch.parachuteRes, cch.parachuteIns = nil, nil
      _G.AddOutfitLastLobbyParachuteRes = nil
      F.persistForgetSlot("parachute")
    elseif F.isGlideRes(resID) then
      cch.gliderRes, cch.gliderIns = nil, nil
      _G.AddOutfitLastLobbyGliderRes = nil
      F.persistForgetSlot("glider")
    elseif st == GLOVES_SUB then
      cch.glovesRes, cch.glovesIns = nil, nil
      _G.AddOutfitLastLobbyGlovesRes = nil
      F.persistForgetSlot("gloves")
    end
    _matchApplied = false
    F.invalidateSocialWearCache()
    F.perfInvalidateLobby()
    F.persistMarkDirty()
  end
  
  function F.takeOffInjected(insID)
    insID = tonumber(insID)
    local resID = R.insToRes[insID]
    if not resID then
      return
    end
    local st = F.subType(F.cfg(resID))
    pcall(function()
      local WRH = require("client.network.Protocol.WardRobeHandler")
      WRH.on_depot_put_down_rsp(NET_OK, {res_id = resID, count = 1}, insID)
    end)
    pcall(function()
      local AvatarData = require("client.logic.data.AvatarData")
      AvatarData.RemoveRoleWearDataByValue(insID)
    end)
    if st == HAT_SUB or HEAD_SUBS[st] then
      pcall(function()
        local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
        local bag = fbd.GetCurrentFashionBag and fbd:GetCurrentFashionBag()
        if bag and tonumber(bag.head_show) == insID then
          fbd:SetHeadShow(0)
        end
      end)
    end
    if BAG_SUBS[st] or HELMET_SUBS[st] then
      pcall(function()
        local t = DataMgr.equipmentSkinInsIDTable
        if t then
          for _, k in ipairs({
            st,
            504,
            505
          }) do
            if tonumber(t[k]) == insID then
              t[k] = 0
            end
          end
        end
        local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
        local bag = fbd.GetCurrentFashionBag and fbd:GetCurrentFashionBag()
        if bag then
          if tonumber(bag.bag_skin) == insID then
            bag.bag_skin = 0
          end
          if tonumber(bag.helmet_skin) == insID then
            bag.helmet_skin = 0
          end
        end
      end)
    end
    F.clearEquipCache(resID)
    pcall(function()
      F.syncFashionBagRolewear()
    end)
  end
  
  function F.syncWeaponArmorySilent(weaponID, insID)
    weaponID, insID = tonumber(weaponID), tonumber(insID)
    if not (weaponID and insID) or not F.isInjectedIns(insID) then
      return
    end
    local resID = R.insToRes[insID]
    if not resID then
      return
    end
    local Arm = require("client.logic.armory.logic_armory")
    Arm.rsp_list = Arm.rsp_list or {
      skin_list = {},
      install_list = {}
    }
    Arm.rsp_list.install_list = Arm.rsp_list.install_list or {}
    F.injectArmory(resID, insID)
    Arm.rsp_list.install_list[weaponID] = {skin_id = insID}
    pcall(function()
      local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
      if fbd.UpdateCurrentFashionBagWeaponSkin then
        fbd:UpdateCurrentFashionBagWeaponSkin(weaponID, insID)
      end
    end)
  end
  
  function F.equipWeaponSkin(weaponID, insID, forceVisual)
    weaponID, insID = tonumber(weaponID), tonumber(insID)
    if not (weaponID and insID) or not F.isInjectedIns(insID) then
      return false
    end
    local resID = R.insToRes[insID]
    if not resID then
      return false
    end
    _G.AddOutfitWeaponEquipped = _G.AddOutfitWeaponEquipped or {}
    if not forceVisual and F.isWeaponVisuallyEquipped(weaponID, insID) then
      F.syncWeaponArmorySilent(weaponID, insID)
      return false
    end
    F.saveEquip(resID, insID)
    local Arm = require("client.logic.armory.logic_armory")
    local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
    local HT = require("client.logic.lobby.hall_theme_utils")
    local wgl = require("client.slua.logic.wardrobe.logic_wardrobe_gun")
    F.injectArmory(resID, insID)
    Arm.rsp_list.install_list[weaponID] = {skin_id = insID}
    if fbd.UpdateCurrentFashionBagWeaponSkin then
      fbd:UpdateCurrentFashionBagWeaponSkin(weaponID, insID)
    end
    local bagIdx = fbd:GetFashionBagUseIndex()
    HT.proc_skin_list_chg("weapon_skin", weaponID, insID, bagIdx, {})
    wgl:SetGunID(weaponID)
    wgl:UpdateCurrentGunAvatar(weaponID, insID)
    if EventSystem and EVENTTYPE_ARMORY and EVENTID_ARMORY_EQUIP_STAT_CHANGE then
      EventSystem:postEvent(EVENTTYPE_ARMORY, EVENTID_ARMORY_EQUIP_STAT_CHANGE, resID)
    end
    if EventSystem and EVENTTYPE_WARDROBE and EVENTID_WARDROBE_UPDATE_CURRENT_PUT_ON_GUN then
      EventSystem:postEvent(EVENTTYPE_WARDROBE, EVENTID_WARDROBE_UPDATE_CURRENT_PUT_ON_GUN, resID)
    end
    _G.AddOutfitWeaponEquipped[weaponID] = insID
    return true
  end
  
  local SOCIAL = _G.AddOutfitSocialState or {}
  _G.AddOutfitSocialState = SOCIAL
  SOCIAL.debGen = SOCIAL.debGen or 0
  SOCIAL.wearPatchKey = SOCIAL.wearPatchKey or nil
  SOCIAL.snapshotKey = SOCIAL.snapshotKey or nil
  SOCIAL.fullSnapshot = SOCIAL.fullSnapshot or nil
  
  function F.socialDebounce(sec, fn)
    SOCIAL.debGen = (SOCIAL.debGen or 0) + 1
    local gen = SOCIAL.debGen
    F.later(sec, function()
      if gen ~= SOCIAL.debGen then
        return
      end
      pcall(fn)
    end)
  end
  
  function F.getLobbyCurPage()
    local p
    pcall(function()
      local LMC = require("client.slua.logic.lobby.Main.Lobby_Main_Control")
      if LMC.GetCurPage then
        p = LMC.GetCurPage()
      end
    end)
    return p
  end
  
  function F.isLobbyLeftPage()
    return ENUM_LobbyPageType and F.getLobbyCurPage() == ENUM_LobbyPageType.Left
  end
  
  function F.getWeaponSkinResFast()
    local cch = F.cache()
    local wid = tonumber(DataMgr.Weapon_ID) or 0
    local w = 0 < wid and cch.weapons[wid] or nil
    if w and w.resID and 0 < w.resID then
      return w.resID
    end
    for _, ww in pairs(cch.weapons) do
      if ww.resID and 0 < ww.resID then
        return ww.resID
      end
    end
    return nil
  end
  
  function F.resolveLobbyWeaponSkinRes()
    if LOBBY.skinResolved then
      return LOBBY.cachedSkin
    end
    local wid = tonumber(DataMgr.Weapon_ID) or 0
    local skin = F.getWeaponSkinResFast()
    if skin and 0 < skin then
      return skin
    end
    if 0 < wid then
      local fromMatch = F.getMatchWeaponSkin(wid)
      if fromMatch and 0 < fromMatch then
        return fromMatch
      end
    end
    if MATCH_CONFIG.weaponSkins then
      for _, s in pairs(MATCH_CONFIG.weaponSkins) do
        s = tonumber(s)
        if s and 0 < s then
          return s
        end
      end
    end
    pcall(function()
      local Arm = require("client.logic.armory.logic_armory")
      local entry = Arm.rsp_list and Arm.rsp_list.install_list and Arm.rsp_list.install_list[0 < wid and wid or 101004]
      local insID = tonumber(entry and entry.skin_id) or 0
      if 0 < insID and F.isInjectedIns(insID) then
        skin = tonumber(R.insToRes[insID])
      elseif 0 < insID then
        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
        local d = wd:GetHallDepotItemDataByInsID(insID)
        if d and d.resID then
          skin = tonumber(d.resID)
        end
      end
    end)
    if skin and 0 < skin then
      return skin
    end
    pcall(function()
      local wgl = require("client.slua.logic.wardrobe.logic_wardrobe_gun")
      if wgl.GetSkinIdByWeaponID and 0 < wid then
        local insID = tonumber(wgl:GetSkinIdByWeaponID(wid)) or 0
        if 0 < insID and F.isInjectedIns(insID) then
          skin = tonumber(R.insToRes[insID])
        end
      end
    end)
    LOBBY.skinResolved = true
    LOBBY.cachedSkin = skin and 0 < skin and skin or nil
    return LOBBY.cachedSkin
  end
  
  function F.resolveLobbyOutfitRes()
    if LOBBY.outfitResolved then
      return LOBBY.cachedOutfit
    end
    local cch = F.cache()
    local outfitRes = tonumber(cch.outfitRes) or 0
    if 0 < outfitRes then
      LOBBY.outfitResolved = true
      LOBBY.cachedOutfit = outfitRes
      return outfitRes
    end
    outfitRes = tonumber(_G.AddOutfitLastLobbyOutfitRes) or 0
    if 0 < outfitRes then
      LOBBY.outfitResolved = true
      LOBBY.cachedOutfit = outfitRes
      return outfitRes
    end
    if MATCH_CONFIG.outfitRes and tonumber(MATCH_CONFIG.outfitRes) > 0 then
      LOBBY.outfitResolved = true
      LOBBY.cachedOutfit = tonumber(MATCH_CONFIG.outfitRes)
      return LOBBY.cachedOutfit
    end
    local injectedRes, anyRes
    pcall(function()
      local AvatarData = require("client.logic.data.AvatarData")
      local wd = require("client.slua.logic.wardrobe.wardrobe_data")
      
      local function resFromIns(ins)
        ins = tonumber(ins)
        if not ins or ins <= 0 then
          return nil
        end
        if F.isInjectedIns(ins) then
          return tonumber(R.insToRes[ins])
        end
        local d = wd:GetHallDepotItemDataByInsID(ins)
        return d and tonumber(d.resID) or nil
      end
      
      for _, ins in pairs(AvatarData.GetRoleWear()) do
        local res = resFromIns(ins)
        if res and F.isSuitRes(res) then
          if F.isInjectedRes(res) then
            injectedRes = res
          end
          anyRes = anyRes or res
        end
      end
      local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
      local bag = fbd.GetCurrentFashionBag and fbd:GetCurrentFashionBag()
      if bag and bag.rolewear_list then
        for _, ins in pairs(bag.rolewear_list) do
          local res = resFromIns(ins)
          if res and F.isSuitRes(res) then
            if F.isInjectedRes(res) then
              injectedRes = res
            end
            anyRes = anyRes or res
          end
        end
      end
    end)
    if injectedRes and 0 < injectedRes then
      LOBBY.outfitResolved = true
      LOBBY.cachedOutfit = injectedRes
      return injectedRes
    end
    if anyRes and 0 < anyRes then
      LOBBY.outfitResolved = true
      LOBBY.cachedOutfit = anyRes
      return anyRes
    end
    LOBBY.outfitResolved = true
    LOBBY.cachedOutfit = nil
    return nil
  end
  
  function F.rememberLobbyOutfitRes(resID)
    resID = tonumber(resID)
    if not resID or resID <= 0 or not F.isSuitRes(resID) then
      return
    end
    _G.AddOutfitLastLobbyOutfitRes = resID
    F.invalidateLobbyResolved()
    local cch = F.cache()
    if not cch.outfitRes or 0 >= cch.outfitRes then
      cch.outfitRes = resID
      if F.isInjectedRes(resID) then
        cch.outfitIns = R.resToIns[resID]
      end
    end
  end
  
  function F.wearPatchKey()
    local outfit = F.resolveLobbyOutfitRes() or 0
    local skin = F.resolveLobbyWeaponSkinRes() or 0
    local openGun = 1
    pcall(function()
      local lds = require("client.slua.logic.wardrobe.logic_display_setting")
      if lds.data and lds.data.OpenGun ~= nil then
        openGun = lds.data.OpenGun and 1 or 0
      end
    end)
    return outfit .. "_" .. skin .. "_" .. openGun
  end
  
  function F.syncDepotShowWeaponFlags(depot)
    depot = depot or {}
    pcall(function()
      local lds = require("client.slua.logic.wardrobe.logic_display_setting")
      if lds.data then
        if lds.data.OpenGun ~= nil then
          depot.weapon = lds.data.OpenGun
        end
        if lds.data.OpenSocialWeapon ~= nil then
          depot.social_weapon = lds.data.OpenSocialWeapon
        end
      end
    end)
    return depot
  end
  
  function F.applyInjectedPspace(roleData)
    if not roleData then
      return
    end
    roleData.bshow = true
    roleData.pspace_wear_ext = roleData.pspace_wear_ext or {}
    local outfitRes = F.resolveLobbyOutfitRes()
    if outfitRes and 0 < outfitRes then
      roleData.pspace_wear_ext[ENUM_AVATAR_SHOW_TYPE.SHOW_POS_CLOTH] = {
        outfitRes,
        0,
        0
      }
    end
    local skinRes = F.resolveLobbyWeaponSkinRes()
    if skinRes and 0 < skinRes then
      roleData.pspace_wear_ext[ENUM_AVATAR_SHOW_TYPE.SHOW_POS_WEAPON] = {
        0,
        0,
        0
      }
      roleData.pspace_wear_ext[ENUM_AVATAR_SHOW_TYPE.SHOW_POS_WEAPONSKIN] = {
        skinRes,
        0,
        0
      }
      roleData.depot_show_info = roleData.depot_show_info or {}
      if roleData.depot_show_info.weapon == nil then
        roleData.depot_show_info.weapon = true
      end
    end
    roleData.depot_show_info = F.syncDepotShowWeaponFlags(roleData.depot_show_info)
  end
  
  function F.patchSelfWearCache(force)
    local key = F.wearPatchKey()
    if not force and SOCIAL.wearPatchKey == key then
      return false
    end
    SOCIAL.wearPatchKey = key
    SOCIAL.snapshotKey = nil
    SOCIAL.fullSnapshot = nil
    local myUid = tonumber(DataMgr.roleData.uid)
    if not myUid then
      return false
    end
    local changed = false
    pcall(function()
      local BD = ModuleManager.GetModule(ModuleManager.DataModuleConfig.BasicDataAvatarWearInfo)
      local d = BD:GetCacheData(myUid)
      if not d then
        BD:OnHandleMsgDataAndCallback(myUid, F.buildLocalRoleDataForCoupleAvatar())
        return true
      end
      local oldCloth = d.pspace_wear_ext and d.pspace_wear_ext[ENUM_AVATAR_SHOW_TYPE.SHOW_POS_CLOTH]
      local oldSkin = d.pspace_wear_ext and d.pspace_wear_ext[ENUM_AVATAR_SHOW_TYPE.SHOW_POS_WEAPONSKIN]
      F.applyInjectedPspace(d)
      local nc = d.pspace_wear_ext[ENUM_AVATAR_SHOW_TYPE.SHOW_POS_CLOTH]
      local ns = d.pspace_wear_ext[ENUM_AVATAR_SHOW_TYPE.SHOW_POS_WEAPONSKIN]
      if oldCloth ~= nc or oldSkin ~= ns or not d.bshow then
        changed = true
      end
    end)
    return force or changed
  end
  
  function F.requestSocialAvatarRefresh()
    pcall(function()
      if EventSystem and EVENTTYPE_LOBBY_SOCIAL and EVENTID_SOCIAL_LOBBY_REFRESH_AVATAR then
        EventSystem:postEvent(EVENTTYPE_LOBBY_SOCIAL, EVENTID_SOCIAL_LOBBY_REFRESH_AVATAR)
      end
    end)
  end
  
  function F.onSocialWearDirty(forceRefresh)
    SOCIAL.lastHandSkin = nil
    if F.patchSelfWearCache(forceRefresh) then
      F.requestSocialAvatarRefresh()
    end
  end
  
  function F.buildLocalRoleDataForCoupleAvatar()
    local key = F.wearPatchKey()
    if SOCIAL.fullSnapshot and SOCIAL.snapshotKey == key then
      return SOCIAL.fullSnapshot
    end
    F.syncWeaponCacheFromLobby()
    local cch = F.cache()
    local ad = DataMgr.avatarData or {}
    local gender = tonumber(ad.gamegender) or 2
    if gender < 1 then
      gender = 2
    end
    local data = {
      uid = DataMgr.roleData.uid,
      gender = gender,
      bshow = true,
      pspace_wear_ext = {
        [ENUM_AVATAR_SHOW_TYPE.SHOW_POS_HEAD] = {
          tonumber(ad.headid) or 401993,
          0,
          0
        },
        [ENUM_AVATAR_SHOW_TYPE.SHOW_POS_HAIR] = {
          tonumber(ad.hairid) or 40601001,
          0,
          0
        },
        [ENUM_AVATAR_SHOW_TYPE.SHOW_POS_WEAPON] = {
          0,
          0,
          0
        },
        [ENUM_AVATAR_SHOW_TYPE.SHOW_POS_WEAPONSKIN] = {
          0,
          0,
          0
        }
      },
      depot_show_info = {
        weapon = true,
        social_weapon = true,
        idle = true,
        helmet = true,
        bag = true,
        vehicle = true,
        hand = true
      }
    }
    local outfitRes = F.resolveLobbyOutfitRes()
    if outfitRes and 0 < outfitRes then
      data.pspace_wear_ext[ENUM_AVATAR_SHOW_TYPE.SHOW_POS_CLOTH] = {
        outfitRes,
        0,
        0
      }
    end
    local skinRes = F.resolveLobbyWeaponSkinRes()
    if skinRes and 0 < skinRes then
      data.pspace_wear_ext[ENUM_AVATAR_SHOW_TYPE.SHOW_POS_WEAPON][1] = 0
      data.pspace_wear_ext[ENUM_AVATAR_SHOW_TYPE.SHOW_POS_WEAPONSKIN][1] = skinRes
    end
    data.depot_show_info = F.syncDepotShowWeaponFlags(data.depot_show_info)
    SOCIAL.fullSnapshot = data
    SOCIAL.snapshotKey = F.wearPatchKey()
    return data
  end
  
  local _myUidCached
  
  function F.isMyWearData(wearData)
    if not wearData then
      return false
    end
    if not _myUidCached then
      pcall(function()
        _myUidCached = tonumber(DataMgr.roleData.uid)
      end)
    end
    return _myUidCached and tonumber(wearData.uid) == _myUidCached
  end
  
  function F.mergeInjectedWeaponIntoWearData(wearData)
    if not F.isMyWearData(wearData) then
      return
    end
    local skinRes = F.resolveLobbyWeaponSkinRes()
    wearData.depot_show_info = F.syncDepotShowWeaponFlags(wearData.depot_show_info)
    if not skinRes or skinRes <= 0 then
      return
    end
    wearData.mainWeaponInfo = wearData.mainWeaponInfo or {
      weaponResId = 0,
      weaponSkinId = 0,
      diyInfo = {
        diyWeaponId = 0,
        diyDefaultScheme = false,
        diyScheme = nil
      }
    }
    if wearData.mainWeaponInfo.weaponSkinId == skinRes and (tonumber(wearData.mainWeaponInfo.weaponResId) or 0) == 0 then
      return
    end
    wearData.mainWeaponInfo.weaponSkinId = skinRes
    wearData.mainWeaponInfo.weaponResId = 0
  end
  
  function F.equipSocialHandWeapon(avatar, skinRes)
    if not (avatar and skinRes) or skinRes <= 0 then
      return
    end
    if SOCIAL.lastHandSkin == skinRes then
      return
    end
    SOCIAL.lastHandSkin = skinRes
    pcall(function()
      avatar:PutonEquipment(skinRes, nil, {bIsUse = true})
    end)
  end
  
  function F.shouldShowHandWeapon()
    local show = true
    pcall(function()
      local lds = require("client.slua.logic.wardrobe.logic_display_setting")
      if lds.data and lds.data.OpenGun ~= nil then
        show = lds.data.OpenGun ~= false
      end
    end)
    return show
  end
  
  function F.mergeInjectedOutfitIntoWearData(wearData)
    if not F.isMyWearData(wearData) then
      return
    end
    local outfitRes = F.resolveLobbyOutfitRes()
    if not outfitRes or outfitRes <= 0 then
      return
    end
    F.rememberLobbyOutfitRes(outfitRes)
    local AvatarData = require("client.logic.data.AvatarData")
    local converted = AvatarData.ConvertToAvatarCustom({
      outfitRes,
      0,
      0
    })
    if not converted then
      return
    end
    wearData.WearInfoList = wearData.WearInfoList or {}
    local replaced = false
    for i, e in ipairs(wearData.WearInfoList) do
      if e and e.ItemID and F.isSuitRes(e.ItemID) then
        wearData.WearInfoList[i] = converted
        replaced = true
        break
      end
    end
    if not replaced then
      table.insert(wearData.WearInfoList, converted)
    end
  end
  
  function F.mergeInjectedIntoWearData(wearData)
    if not wearData then
      return
    end
    F.mergeInjectedWeaponIntoWearData(wearData)
    F.mergeInjectedOutfitIntoWearData(wearData)
  end
  
  function F.reapplyLobbyEquipped()
    if not _G.LexusConfig.ModSkin then
      return
    end
    if not (GameStatus and GameStatus.IsInLobbyOrMainCity) or not GameStatus.IsInLobbyOrMainCity() then
      return
    end
    F.syncWeaponCacheFromLobby()
    F.applyPersistSlotsToCache()
    local curPage = F.getLobbyCurPage()
    if ENUM_LobbyPageType and curPage == ENUM_LobbyPageType.Left then
      F.onSocialWearDirty(false)
      return
    end
    local cch = F.cache()
    if cch.outfitIns and F.isInjectedIns(cch.outfitIns) then
      F.putOnOutfit(cch.outfitIns)
    end
    if cch.hatIns and F.isInjectedIns(cch.hatIns) then
      F.putOnHat(cch.hatIns)
    end
    if cch.maskIns and F.isInjectedIns(cch.maskIns) then
      F.putOnRoleWear(cch.maskIns)
    end
    if cch.glassIns and F.isInjectedIns(cch.glassIns) then
      F.putOnRoleWear(cch.glassIns)
    end
    if cch.tshirtIns and F.isInjectedIns(cch.tshirtIns) then
      F.putOnRoleWear(cch.tshirtIns)
    end
    if cch.pantsIns and F.isInjectedIns(cch.pantsIns) then
      F.putOnRoleWear(cch.pantsIns)
    end
    if cch.shoesIns and F.isInjectedIns(cch.shoesIns) then
      F.putOnRoleWear(cch.shoesIns)
    end
    if cch.bagIns and F.isInjectedIns(cch.bagIns) then
      F.putOnRoleWear(cch.bagIns)
    end
    if cch.helmetIns and F.isInjectedIns(cch.helmetIns) then
      F.putOnRoleWear(cch.helmetIns)
    end
    if cch.parachuteIns then
      F.putOnParachute(cch.parachuteIns)
    end
    if cch.gliderIns then
      F.putOnGlider(cch.gliderIns)
    end
    if cch.glovesIns and F.isInjectedIns(cch.glovesIns) then
      F.putOnGloves(cch.glovesIns)
    end
    local mainWid = tonumber(DataMgr.Weapon_ID) or 0
    local w = 0 < mainWid and cch.weapons[mainWid] or nil
    if w and w.resID and 0 < w.resID then
      if w.insID and F.isInjectedIns(w.insID) then
        F.equipWeaponSkin(mainWid, w.insID)
      else
        pcall(function()
          DataMgr.InitWeaponData(mainWid, w.resID, w.insID or 0)
        end)
      end
    end
    pcall(function()
      local uid = tostring(DataMgr.roleData.uid)
      local LAM = require("client.logic.avatar.LobbyAvatarManager")
      local TAM = require("client.logic.avatar.logic_team_avatar_manager")
      if w and w.resID and w.resID > 0 and TAM.GetAvatarByUid(uid) then
        LAM.EquipWeapon(uid, {
          weaponId = mainWid,
          skinId = w.resID
        }, nil, true)
      end
    end)
    F.reapplyVehicleSlotsFromConfig(true)
    F.reapplyHallThemeFromConfig(true)
    F.reapplyWeaponsFromConfig()
    pcall(F.applyVehicleSkinsToPC)
  end
  
  function F.scheduleLobbyReapplyOnce()
    if LOBBY.reapplyDone or LOBBY.reapplyScheduled then
      return
    end
    LOBBY.reapplyScheduled = true
    F.later(2.0, function()
      LOBBY.reapplyScheduled = false
      if LOBBY.reapplyDone then
        return
      end
      LOBBY.reapplyDone = true
      F.reapplyLobbyEquipped()
    end)
  end
  
  function F.hookLobbySwipePersistence()
    if _G.AddOutfitLobbySwipeHooked then
      return
    end
    _G.AddOutfitLobbySwipeHooked = true
    pcall(function()
      local BD = ModuleManager.GetModule(ModuleManager.DataModuleConfig.BasicDataAvatarWearInfo)
      local oRsp = BD.on_get_avatar_show_rsp
      
      function BD:on_get_avatar_show_rsp(res, target_uid, data)
        oRsp(self, res, target_uid, data)
        if tonumber(target_uid) == tonumber(DataMgr.roleData.uid) then
          F.patchSelfWearCache(true)
          SOCIAL.forceAvatarRedraw = true
          SOCIAL.lastHandSkin = nil
          if ENUM_LobbyPageType and F.getLobbyCurPage() == ENUM_LobbyPageType.Left then
            F.requestSocialAvatarRefresh()
          end
        end
      end
    end)
    pcall(function()
      local AC = require("client.slua.logic.avatar.avatar_common")
      local oGetWear = AC.GetWearDataFromRoleData
      
      function AC.GetWearDataFromRoleData(roleData)
        local wearData = oGetWear(roleData)
        if wearData and roleData and tonumber(roleData.uid) == tonumber(DataMgr.roleData.uid) and F.isLobbyLeftPage() then
          F.mergeInjectedIntoWearData(wearData)
        end
        return wearData
      end
      
      local oUp = AC.UpdateAvatar
      
      function AC.UpdateAvatar(avatar, wearData, isShowWeapon, isShowHelmet, isShowBag)
        if F.isMyWearData(wearData) and F.isLobbyLeftPage() then
          F.mergeInjectedIntoWearData(wearData)
        end
        local showGun = isShowWeapon and F.shouldShowHandWeapon()
        if wearData and wearData.depot_show_info then
          showGun = showGun and wearData.depot_show_info.weapon ~= false
        end
        if F.isMyWearData(wearData) and F.isLobbyLeftPage() then
          for _, e in ipairs(wearData.WearInfoList or {}) do
            if e and e.ItemID and F.isInjectedRes(e.ItemID) and F.isSuitRes(e.ItemID) then
              F.rememberLobbyOutfitRes(e.ItemID)
              break
            end
          end
        end
        local ret = oUp(avatar, wearData, showGun, isShowHelmet, isShowBag)
        if showGun and F.isMyWearData(wearData) and avatar and F.isLobbyLeftPage() then
          local skin = tonumber(wearData.mainWeaponInfo and wearData.mainWeaponInfo.weaponSkinId) or 0
          if skin <= 0 then
            skin = F.resolveLobbyWeaponSkinRes() or 0
          end
          if 0 < skin then
            F.equipSocialHandWeapon(avatar, skin)
          end
        end
        return ret
      end
    end)
    pcall(function()
      local CA = require("client.logic.avatar.CoupleAvatar")
      local Cfg = require("client.slua.logic.lobby.Left.CoupleAvatarConfig")
      local oMulti = CA._UpdateMultiAvatar
      if oMulti then
        function CA:_UpdateMultiAvatar(avatar, avatarType)
          local isSelf = avatarType == Cfg.AvatarType.Self and self.SelfUID and tostring(self.SelfUID) == tostring(DataMgr.roleData.uid)
          
          if isSelf and F.isLobbyLeftPage() then
            pcall(function()
              local BD = ModuleManager.GetModule(ModuleManager.DataModuleConfig.BasicDataAvatarWearInfo)
              local d = BD:GetCacheData(tonumber(self.SelfUID))
              if d then
                F.applyInjectedPspace(d)
              end
            end)
            if SOCIAL.forceAvatarRedraw then
              self.CompareDataCache[avatarType] = nil
              SOCIAL.forceAvatarRedraw = nil
            end
          end
          oMulti(self, avatar, avatarType)
          if isSelf and F.isLobbyLeftPage() and self.isShowWeapon ~= false and F.shouldShowHandWeapon() then
            local skin = F.resolveLobbyWeaponSkinRes()
            if skin and 0 < skin then
              F.equipSocialHandWeapon(avatar, skin)
            end
          end
        end
      end
      local oHideCheck = CA.CheckSelfIsHideAvatar
      
      function CA:CheckSelfIsHideAvatar(nSelfUId, tRoleData)
        if F.isLobbyLeftPage() and tostring(nSelfUId) == tostring(DataMgr.roleData.uid) then
          return false
        end
        return oHideCheck(self, nSelfUId, tRoleData)
      end
      
      local oUpdate = CA.Update
      
      function CA:Update()
        if not F.isLobbyLeftPage() then
          return oUpdate(self)
        end
        local isSelf = self.SelfUID and tostring(self.SelfUID) == tostring(DataMgr.roleData.uid)
        local oHide = CA.HideAvatars
        if isSelf then
          function CA.HideAvatars()
          end
        end
        local ok, err = pcall(oUpdate, self)
        CA.HideAvatars = oHide
      end
      
      local oRecv = CA.OnReceiveData
      
      function CA:OnReceiveData(uid, data)
        if F.isLobbyLeftPage() and uid == self.SelfUID and tostring(uid) == tostring(DataMgr.roleData.uid) then
          if data then
            F.applyInjectedPspace(data)
          else
            data = F.buildLocalRoleDataForCoupleAvatar()
          end
        end
        return oRecv(self, uid, data)
      end
    end)
    pcall(function()
      if not EventSystem or not EventSystem.registEvent then
        return
      end
      if EVENTTYPE_LOBBY and EVENTID_SWITCHTO_PAGE_START then
        EventSystem:registEvent(EVENTTYPE_LOBBY, EVENTID_SWITCHTO_PAGE_START, function(_, _, toPage)
          if ENUM_LobbyPageType and toPage == ENUM_LobbyPageType.Left then
            F.syncWeaponCacheFromLobby()
            SOCIAL.lastHandSkin = nil
            local o = F.resolveLobbyOutfitRes()
            if o then
              F.rememberLobbyOutfitRes(o)
            end
            F.patchSelfWearCache(true)
            SOCIAL.forceAvatarRedraw = true
          end
        end)
      end
      if EVENTTYPE_LOBBY and EVENTID_SWITCHTO_PAGE_END then
        EventSystem:registEvent(EVENTTYPE_LOBBY, EVENTID_SWITCHTO_PAGE_END, function(_, _, _, toPage)
          if ENUM_LobbyPageType and toPage == ENUM_LobbyPageType.Left then
            F.syncWeaponCacheFromLobby()
            SOCIAL.lastHandSkin = nil
            F.socialDebounce(0.45, function()
              F.onSocialWearDirty(true)
            end)
          elseif ENUM_LobbyPageType and toPage == ENUM_LobbyPageType.Mid then
            SOCIAL.wearPatchKey = nil
            F.invalidateLobbyResolved()
            if not LOBBY.reapplyDone then
              F.socialDebounce(0.5, F.scheduleLobbyReapplyOnce)
            end
          end
        end)
      end
      if EVENTTYPE_LOBBY_SOCIAL and EVENTID_GOT_SOCIAL_LOBBY_SHOW_DATA then
        EventSystem:registEvent(EVENTTYPE_LOBBY_SOCIAL, EVENTID_GOT_SOCIAL_LOBBY_SHOW_DATA, function(_, _, nUId)
          if tonumber(nUId) == tonumber(DataMgr.roleData.uid) then
            F.socialDebounce(0.2, function()
              F.patchSelfWearCache(false)
            end)
          end
        end)
      end
      if EVENTTYPE_WARDROBE and EVENTID_WARDROBE_UPDATE_CURRENT_PUT_ON_GUN then
        EventSystem:registEvent(EVENTTYPE_WARDROBE, EVENTID_WARDROBE_UPDATE_CURRENT_PUT_ON_GUN, function()
          SOCIAL.wearPatchKey = nil
          SOCIAL.snapshotKey = nil
          F.syncWeaponCacheFromLobby()
          local curPage = ENUM_LobbyPageType and F.getLobbyCurPage()
          if curPage == ENUM_LobbyPageType.Left then
            F.socialDebounce(0.25, function()
              F.onSocialWearDirty(true)
            end)
          end
          F.socialDebounce(0.3, function()
            if F.reapplyLobbyEquipped then
              F.reapplyLobbyEquipped()
            end
          end)
        end)
      end
    end)
    pcall(function()
      local lds = require("client.slua.logic.wardrobe.logic_display_setting")
      local oSwitch = lds.SwitchGun
      
      function lds.SwitchGun(...)
        local r = oSwitch(...)
        SOCIAL.wearPatchKey = nil
        local curPage = ENUM_LobbyPageType and F.getLobbyCurPage()
        if curPage == ENUM_LobbyPageType.Left then
          F.socialDebounce(0.2, function()
            F.onSocialWearDirty(true)
          end)
        end
        F.socialDebounce(0.3, function()
          if F.reapplyLobbyEquipped then
            F.reapplyLobbyEquipped()
          end
        end)
        return r
      end
    end)
  end
  
  function F.hookDepotInit()
    pcall(function()
      local WDE = require("client.slua.logic.wardrobe.WardrobeDataEntity")
      if WDE._AddOutfitInitHooked then
        return
      end
      WDE._AddOutfitInitHooked = true
      local orig = WDE.InitData
      
      function WDE:InitData(pkg)
        orig(self, pkg)
        _G.AddOutfitUnexpireDone = false
        pcall(function()
          if F.injectAll(self) then
            F.scheduleInjectRefresh()
            LOBBY.reapplyDone = false
            LOBBY.reapplyScheduled = false
            F.scheduleLobbyReapplyOnce()
          end
        end)
      end
    end)
  end
  
  function F.hookWardrobeData()
    pcall(function()
      local wd = require("client.slua.logic.wardrobe.wardrobe_data")
      if wd._AddOutfitDataHooked then
        return
      end
      wd._AddOutfitDataHooked = true
      
      local function wrapGet(name)
        local o = wd[name]
        if not o then
          return
        end
        wd[name] = function(self, insID, ...)
          insID = tonumber(insID)
          local r
          if F.isInjectedIns(insID) then
            local e = F.getEntity()
            if e then
              r = e:GetDataByInsID(insID)
            end
          else
            r = o(self, insID, ...)
          end
          if r and (F.isInjectedIns(insID) or F.isInjectedRes(r.resID or r.res_id)) then
            r.expire_ts = 0
            r.expireTS = 0
            r.valid_hours = 0
          end
          return r
        end
      end
      
      wrapGet("GetHallDepotItemDataByInsID")
      wrapGet("GetValidHallDepotItemDataByInsID")
      
      local function wrapBool(name)
        local o = wd[name]
        if not o then
          return
        end
        wd[name] = function(self, id, ...)
          if F.isInjectedRes(tonumber(id)) or F.isInjectedIns(tonumber(id)) then
            return true
          end
          return o(self, id, ...)
        end
      end
      
      wrapBool("HasItem")
      wrapBool("HasValidItem")
      wrapBool("CheckHasPermanentItem")
    end)
  end
  
  function F.hookPageFilter()
    pcall(function()
      local wl = require("client.slua.logic.wardrobe.logic_wardrobe_new")
      if wl._AddOutfitPageFilterHooked then
        return
      end
      wl._AddOutfitPageFilterHooked = true
      local o1 = wl.IsValidCurrentPageItem
      
      function wl:IsValidCurrentPageItem(mainTab, subTab, v, t)
        if v and F.isInjectedRes(v.resID) then
          local itemTab = tonumber(v.subTabType) or F.wardrobeTab(v.resID)
          if itemTab and itemTab == subTab then
            if mainTab == PAGE_AVATAR or mainTab == PAGE_VEHICLE then
              return true
            end
            if mainTab == PAGE_PARACHUTE and F.isHallThemeRes(v.resID) then
              return true
            end
          end
        end
        return o1(self, mainTab, subTab, v, t)
      end
      
      local o2 = wl.IsCanUse
      
      function wl:IsCanUse(resId)
        if F.isInjectedRes(resId) then
          return true
        end
        return o2(self, resId)
      end
      
      local o3 = wl.IsCharacterUse
      
      function wl:IsCharacterUse(resId)
        if F.isInjectedRes(resId) then
          return true
        end
        return o3(self, resId)
      end
      
      local o4 = wl.GetWardrobeInsIdByResId
      
      function wl:GetWardrobeInsIdByResId(resid)
        resid = tonumber(resid)
        if F.isInjectedRes(resid) then
          return R.resToIns[resid]
        end
        return o4(self, resid)
      end
    end)
  end
  
  function F.hookArmory()
    pcall(function()
      local Arm = require("client.logic.armory.logic_armory")
      if Arm._AddOutfitArmoryHooked then
        return
      end
      Arm._AddOutfitArmoryHooked = true
      local oa = Arm.get_weapon_skin_list_rsp
      
      function Arm.get_weapon_skin_list_rsp(a, b, c, d)
        oa(a, b, c, d)
        F.mergeInjectedArmorySkins()
      end
      
      local oi = Arm.install_weapon_skin
      
      function Arm.install_weapon_skin(cd, wid, ins)
        ins = tonumber(ins)
        if F.isWeaponSkinIns(ins) then
          wid = tonumber(F.weaponIdFromSkin(R.insToRes[ins]) or wid)
          F.equipWeaponSkin(wid, ins)
          return
        end
        return oi(cd, wid, ins)
      end
    end)
    pcall(function()
      local AH = require("client.network.Protocol.ArmoryHandler")
      if AH._AddOutfitArmorySendHooked then
        return
      end
      AH._AddOutfitArmorySendHooked = true
      local o = AH.send_install_weapon_skin
      
      function AH.send_install_weapon_skin(cd, wid, ins)
        ins = tonumber(ins)
        if F.isWeaponSkinIns(ins) then
          wid = tonumber(F.weaponIdFromSkin(R.insToRes[ins]) or wid)
          F.equipWeaponSkin(wid, ins)
          return
        end
        return o(cd, wid, ins)
      end
    end)
  end
  
  function F.hookGunSkinId()
    pcall(function()
      local wgl = require("client.slua.logic.wardrobe.logic_wardrobe_gun")
      if wgl._AddOutfitGunSkinHooked then
        return
      end
      wgl._AddOutfitGunSkinHooked = true
      local o = wgl.GetSkinIdByWeaponID
      
      function wgl:GetSkinIdByWeaponID(wid)
        local c = F.cache()
        local w = c.weapons[wid]
        if w and F.isWeaponSkinIns(w.insID) then
          return w.insID
        end
        local Arm = require("client.logic.armory.logic_armory")
        if Arm.rsp_list and Arm.rsp_list.install_list and Arm.rsp_list.install_list[wid] then
          local sid = Arm.rsp_list.install_list[wid].skin_id
          if sid and F.isWeaponSkinIns(sid) then
            return sid
          end
        end
        return o(self, wid)
      end
    end)
  end
  
  function F.hookPutOn()
    pcall(function()
      local WRH = require("client.network.Protocol.WardRobeHandler")
      if WRH._AddOutfitPutOnHooked then
        return
      end
      WRH._AddOutfitPutOnHooked = true
      local o = WRH.send_depot_put_on_req
      
      function WRH.send_depot_put_on_req(insID, extra)
        insID = tonumber(insID)
        if F.tryLocalWearByIns(insID) then
          return
        end
        return o(insID, extra)
      end
    end)
  end
  
  function F.hookPutDown()
    pcall(function()
      local WRH = require("client.network.Protocol.WardRobeHandler")
      if WRH._AddOutfitPutDownHooked then
        return
      end
      WRH._AddOutfitPutDownHooked = true
      local o = WRH.send_depot_put_down_req
      
      function WRH.send_depot_put_down_req(insID)
        if F.isInjectedIns(tonumber(insID)) then
          F.takeOffInjected(insID)
          return
        end
        return o(insID)
      end
      
      local ob = WRH.send_depot_batch_put_down_req
      
      function WRH.send_depot_batch_put_down_req(instid_list)
        local rest = {}
        for _, id in ipairs(instid_list or {}) do
          if F.isInjectedIns(tonumber(id)) then
            F.takeOffInjected(id)
          else
            rest[#rest + 1] = id
          end
        end
        if 0 < #rest then
          return ob(rest)
        end
      end
    end)
  end
  
  function F.hookVehicleSwitchEffect()
    if _G.AddOutfitVehSwitchHooked then
      return
    end
    pcall(function()
      local VAC = require("GameLua.GameCore.Module.Vehicle.Component.VehicleAvatarComponent")
      local impl = VAC and VAC.__inner_impl
      if not impl or impl._AddOutfitVehSwitchHooked then
        return
      end
      impl._AddOutfitVehSwitchHooked = true
      if not _G.AddOutfitVehOrigCanSwitch then
        _G.AddOutfitVehOrigCanSwitch = impl.CheckCanPlaySkinSwitchEffect
      end
      
      function impl:CheckCanPlaySkinSwitchEffect(curVehicleId, lastVehicleId)
        if not _G.LexusConfig.ModSkin then
          if _G.AddOutfitVehOrigCanSwitch then
            return _G.AddOutfitVehOrigCanSwitch(self, curVehicleId, lastVehicleId)
          end
          return false
        end
        if self.IsLobbyActor and self:IsLobbyActor() then
          return false
        end
        if not F.isInRealMatch() then
          return false
        end
        return true
      end
      
      if not _G.AddOutfitVehOrigShowSwitch then
        _G.AddOutfitVehOrigShowSwitch = impl.ShowVehicleSwitchEffect
      end
      
      function impl:ShowVehicleSwitchEffect()
        if not _G.LexusConfig.ModSkin then
          if _G.AddOutfitVehOrigShowSwitch then
            return _G.AddOutfitVehOrigShowSwitch(self)
          end
          return false
        end
        if self.IsLobbyActor and self:IsLobbyActor() then
          return false
        end
        if not F.isInRealMatch() then
          return false
        end
        if not self.curSwitchEffectId or self.curSwitchEffectId <= 0 then
          self.curSwitchEffectId = VEH_SWITCH_EFFECT_ID
        end
        local vehicleActor = self:GetOwner()
        if not slua.isValid(vehicleActor) then
          return false
        end
        if self.uSwitchEffectActor then
          self:StopSkinSwitchEffect()
          pcall(function()
            self.uSwitchEffectActor:K2_DestroyActor()
          end)
          self.uSwitchEffectActor = nil
        end
        if not self.lastEquipedAvatarId or 0 >= self.lastEquipedAvatarId then
          local defId = 0
          pcall(function()
            defId = self:GetDefaultAvatarID() or 0
          end)
          self.lastEquipedAvatarId = vehicleActor.ClientUsedAvatarID or defId or 0
        end
        local currentAvatarID = vehicleActor.ClientUsedAvatarID or self.lastEquipedAvatarId or 0
        local bIsLobbyActor = self:IsLobbyActor()
        local world = slua_GameFrontendHUD:GetWorld()
        local VehiclePlateLicenseUtil = require("GameLua.Activity.Commercialize.GamePlay.Vehicle.VehiclePlateLicenseUtil")
        local SkinSwitchEffectActorPath = VehiclePlateLicenseUtil.GetSwitchEffectActorPath()
        local BP_DissolveVehicleClass = import(SkinSwitchEffectActorPath)
        self.uSwitchEffectActor = world:SpawnActor(BP_DissolveVehicleClass, nil, nil, nil)
        if not slua.isValid(self.uSwitchEffectActor) then
          self.uSwitchEffectActor = nil
          return false
        end
        self.uSwitchEffectActor:K2_AttachToActor(vehicleActor, "None", 1, 1, 1, false)
        self.uSwitchEffectActor:K2_SetActorRelativeLocation(FVector(0, 0, 0), false, nil, false)
        self.uSwitchEffectActor:K2_SetActorRelativeRotation(FRotator(0, 0, 0), false, nil, false)
        pcall(function()
          self:HideParticles()
        end)
        self:ChangeFakeSwitchVehicleAvatar(self.uSwitchEffectActor.Mesh, self.lastEquipedAvatarId)
        self.uSwitchEffectActor:SetAnimInsAndAnimState(self.uOldVehicleMeshAnimClass, vehicleActor)
        self.uSwitchEffectActor:StartVehicleSwitchEffect(vehicleActor, self.curSwitchEffectId, self.lastEquipedAvatarId, currentAvatarID, bIsLobbyActor)
        self.uOldVehicleMeshAnimClass = nil
        return true
      end
      
      if not _G.AddOutfitVehOrigBeginPlay then
        _G.AddOutfitVehOrigBeginPlay = impl.ReceiveBeginPlay
      end
      local oBegin = _G.AddOutfitVehOrigBeginPlay
      
      function impl:ReceiveBeginPlay()
        oBegin(self)
        pcall(function()
          if self.uSwitchEffectActor then
            self:StopSkinSwitchEffect()
            pcall(function()
              self.uSwitchEffectActor:K2_DestroyActor()
            end)
            self.uSwitchEffectActor = nil
          end
          self.lastEquipedAvatarId = 0
          if self.IsLobbyActor and self:IsLobbyActor() then
            self.curSwitchEffectId = 0
          elseif F.isInRealMatch() then
            self.curSwitchEffectId = VEH_SWITCH_EFFECT_ID
          else
            self.curSwitchEffectId = 0
          end
        end)
      end
      
      if impl.LuaIsAssetsAlreadyAvailable and not _G.AddOutfitVehOrigAssets then
        _G.AddOutfitVehOrigAssets = impl.LuaIsAssetsAlreadyAvailable
        
        function impl:LuaIsAssetsAlreadyAvailable(avatarId)
          if _G.LexusConfig.ModSkin and F.isVehicleSkinAllowed(tonumber(avatarId)) then
            return true
          end
          return _G.AddOutfitVehOrigAssets(self, avatarId)
        end
      end
      _G.AddOutfitVehSwitchHooked = true
    end)
  end
  
  function F.hookVehicleChassisLight()
    if _G.AddOutfitVehChassisHooked then
      return
    end
    pcall(function()
      local LIC = require("GameLua.Activity.Commercialize.Actor.ActorComponent.BP_VehicleLicenseComponentBase")
      if LIC and LIC.CheckHasVehicleDownloaded and not _G.AddOutfitVehOrigLicDownload then
        _G.AddOutfitVehOrigLicDownload = LIC.CheckHasVehicleDownloaded
        
        function LIC:CheckHasVehicleDownloaded(itemID)
          local id = tonumber(itemID)
          if F.isVehicleSkinAllowed(id) or F.isChassisLightId(id) then
            return true
          end
          return _G.AddOutfitVehOrigLicDownload(self, itemID)
        end
      end
    end)
    pcall(function()
      local LVF = ModuleManager.GetModule(ModuleManager.LobbyModuleConfig.LogicVehicleExtendedFeature)
      if not LVF or LVF._AddOutfitChassisHooked then
        return
      end
      LVF._AddOutfitChassisHooked = true
      if not _G.AddOutfitVehOrigGetFeature then
        _G.AddOutfitVehOrigGetFeature = LVF.CheckHasGetFeatureItem
      end
      
      function LVF:CheckHasGetFeatureItem(featureId)
        if F.isChassisLightId(featureId) then
          return true
        end
        return _G.AddOutfitVehOrigGetFeature(self, featureId)
      end
      
      if not _G.AddOutfitVehOrigEquippedFeature then
        _G.AddOutfitVehOrigEquippedFeature = LVF.CheckHasEquippedItem
      end
      
      function LVF:CheckHasEquippedItem(featureId, vehicleId)
        if _G.LexusConfig and _G.LexusConfig.ModSkin ~= false and F.isChassisLightId(featureId) then
          return F.getDesiredChassisLight(vehicleId) == tonumber(featureId)
        end
        return _G.AddOutfitVehOrigEquippedFeature(self, featureId, vehicleId)
      end
      
      if not _G.AddOutfitVehOrigEquipChassisData then
        _G.AddOutfitVehOrigEquipChassisData = LVF.GetEquipedChassisLightData
      end
      
      function LVF:GetEquipedChassisLightData(vehicleId, source)
        if _G.LexusConfig and _G.LexusConfig.ModSkin ~= false then
          local our = F.getDesiredChassisLight(vehicleId)
          if our then
            return our
          end
        end
        return _G.AddOutfitVehOrigEquipChassisData(self, vehicleId, source)
      end
      
      if not _G.AddOutfitVehOrigChassisLightData then
        _G.AddOutfitVehOrigChassisLightData = LVF.GetVehicleChassisLightData
      end
      
      function LVF:GetVehicleChassisLightData(uid, vehicleId, position, source)
        if _G.LexusConfig and _G.LexusConfig.ModSkin ~= false and uid and DataMgr and DataMgr.roleData and tonumber(uid) == tonumber(DataMgr.roleData.uid) then
          local our = F.getDesiredChassisLight(vehicleId)
          if our then
            return our
          end
        end
        return _G.AddOutfitVehOrigChassisLightData(self, uid, vehicleId, position, source)
      end
      
      if not _G.AddOutfitVehOrigPutOnFeature then
        _G.AddOutfitVehOrigPutOnFeature = LVF.PutOnVehicleFeature
      end
      
      function LVF:PutOnVehicleFeature(featureId, vehicleId)
        featureId = tonumber(featureId)
        vehicleId = tonumber(vehicleId)
        if F.isChassisLightId(featureId) then
          F.saveChassisLight(vehicleId, featureId)
          self.equip_chassis_light = self.equip_chassis_light or {}
          if vehicleId and 0 < vehicleId then
            self.equip_chassis_light[vehicleId] = featureId
          end
          return
        end
        return _G.AddOutfitVehOrigPutOnFeature(self, featureId, vehicleId)
      end
      
      if not _G.AddOutfitVehOrigPutOffFeature then
        _G.AddOutfitVehOrigPutOffFeature = LVF.PutOffVehicleFeature
      end
      
      function LVF:PutOffVehicleFeature(featureId, vehicleId)
        featureId = tonumber(featureId)
        vehicleId = tonumber(vehicleId)
        if F.isChassisLightId(featureId) then
          PERSIST.configChassisLightMap = PERSIST.configChassisLightMap or {}
          if vehicleId and 0 < vehicleId then
            PERSIST.configChassisLightMap[vehicleId] = nil
          end
          if self.equip_chassis_light and vehicleId then
            self.equip_chassis_light[vehicleId] = nil
          end
          F.persistMarkDirty()
          return
        end
        return _G.AddOutfitVehOrigPutOffFeature(self, featureId, vehicleId)
      end
    end)
    _G.AddOutfitVehChassisHooked = true
  end
  
  function F.hookVehicles()
    F.hookVehicleSwitchEffect()
    F.hookVehicleChassisLight()
    pcall(function()
      local WV = require("client.slua.umg.Wardrobe.subtab_vehicles")
      if not WV or WV._AddOutfitVehClickHooked then
        return
      end
      WV._AddOutfitVehClickHooked = true
      local oClick = WV.ClickItem
      
      function WV:ClickItem(vehicleSkin, bForceUsing)
        if vehicleSkin and F.isInjectedRes(vehicleSkin.res_id) then
          vehicleSkin.expireTS = 0
          vehicleSkin.expire_ts = 0
        end
        return oClick(self, vehicleSkin, bForceUsing)
      end
      
      local oDrop = WV.OnVehicleSlotDrop
      if oDrop then
        function WV:OnVehicleSlotDrop(DragWidget, Index, DragDropData)
          pcall(function()
            local ins = DragDropData and DragDropData.ins_id
            
            if F.isInjectedIns(tonumber(ins)) then
              F.ensureInjectedItemAlive(nil, nil, ins)
            end
          end)
          return oDrop(self, DragWidget, Index, DragDropData)
        end
      end
    end)
    pcall(function()
      local WNH = require("client.network.Protocol.WardrobeNewHandler")
      if WNH._AddOutfitVehicleHooked then
        return
      end
      WNH._AddOutfitVehicleHooked = true
      local oMod = WNH.send_depot_modify_combat_vehicle_req
      
      function WNH.send_depot_modify_combat_vehicle_req(instid, slot_index, ope_type)
        if F.modifyInjectedVehicleSlot(instid, slot_index, ope_type == true) then
          return
        end
        return oMod(instid, slot_index, ope_type)
      end
      
      local oRsp = WNH.on_depot_modify_combat_vehicle_rsp
      
      function WNH.on_depot_modify_combat_vehicle_rsp(err_code, knapsack_vst)
        if err_code == 0 or err_code == NET_OK then
          knapsack_vst = F.mergeInjectedIntoVehicleSlotList(knapsack_vst)
        end
        oRsp(err_code, knapsack_vst)
        if err_code == 0 or err_code == NET_OK then
          F.syncVehicleSlotsToDataMgr()
          F.equipVehicleTypesFromConfig(PERSIST.configVehicleSlots)
          if not _G.AddOutfitLobbyVeh or not _G.AddOutfitLobbyVeh.manual then
            pcall(F.applyVehicleSkinsToPC)
          end
          F.persistMarkDirty()
        end
      end
    end)
    pcall(function()
      local gsm = ModuleManager.GetModule(ModuleManager.LobbyModuleConfig.golden_suit_module)
      if gsm and gsm.VehicleNeedClothes and not gsm._AddOutfitVehClothesHooked then
        gsm._AddOutfitVehClothesHooked = true
        local o = gsm.VehicleNeedClothes
        
        function gsm:VehicleNeedClothes(vehicleId)
          vehicleId = tonumber(vehicleId)
          if vehicleId and F.isInjectedRes(vehicleId) then
            return 0
          end
          return o(self, vehicleId)
        end
      end
    end)
    pcall(function()
      local mod = require("GameLua.Activity.Commercialize.GamePlay.CommerAvatarDataUtil")
      if mod._FillVehicleSkinList then
        if not _G.AddOutfitVehFillOrig then
          _G.AddOutfitVehFillOrig = mod._FillVehicleSkinList
        end
        local o = _G.AddOutfitVehFillOrig
        
        function mod:_FillVehicleSkinList(playerInfo, uPlayerController)
          F.mergeVstIntoPlayerInfo(playerInfo)
          return o(self, playerInfo, uPlayerController)
        end
        
        mod._AddOutfitFillVehHooked = true
      end
    end)
    pcall(function()
      local classMod = require("GameLua.Mod.BaseMod.Client.InGameUI.VehicleControl.VehicleSkinItem")
      if not classMod or not classMod.__inner_impl then
        return
      end
      local impl = classMod.__inner_impl
      if not _G.AddOutfitVehOrigClick then
        _G.AddOutfitVehOrigClick = impl.OnClickSkinButton
      end
      local oClick = _G.AddOutfitVehOrigClick
      
      function impl:OnClickSkinButton()
        if not _G.LexusConfig.ModSkin then
          if oClick then
            return oClick(self)
          end
          return
        end
        local resID = tonumber(self.resID)
        if resID and 0 < resID then
          if F.matchApplyVehicleSkin(resID) then
            pcall(function()
              if EVENTYPE_INGAME_VEHICLE_CONTROL_PANEL and EVENTID_CHANGE_VEHICLESKIN_BUTTON_CLICK then
                EventSystem:postEvent(EVENTYPE_INGAME_VEHICLE_CONTROL_PANEL, EVENTID_CHANGE_VEHICLESKIN_BUTTON_CLICK)
              end
            end)
          end
          return
        end
        return oClick(self)
      end
      
      if not _G.AddOutfitVehOrigRefresh then
        _G.AddOutfitVehOrigRefresh = impl.OnRefresh
      end
      local oRefresh = _G.AddOutfitVehOrigRefresh
      
      function impl:OnRefresh(resID, selectIndex)
        oRefresh(self, resID, selectIndex)
        if self.resID and tonumber(self.resID) and tonumber(self.resID) > 0 then
          if F.isResourcesReady(self.resID) then
            pcall(function()
              local PufferConst = require("client.slua.logic.download.puffer_const")
              self.dowloadState = PufferConst.ENUM_DownloadState.Done
              self.UIRoot.Image_Download:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
              self:SetWidgetVisible(self.UIRoot.Image_Mask, false)
            end)
          else
            F.requestResourceDownload(self.resID)
          end
        end
      end
      
      classMod._AddOutfitSkinClickHooked = true
    end)
    pcall(function()
      local utilMod = require("GameLua.Activity.Commercialize.GamePlay.Vehicle.VehiclePlateLicenseUtil")
      if utilMod.CheckHasUnLockFeature and not utilMod._AddOutfitVehPlateHooked then
        utilMod._AddOutfitVehPlateHooked = true
        local orig = utilMod.CheckHasUnLockFeature
        
        function utilMod.CheckHasUnLockFeature(ft, uid, itemId)
          local id = tonumber(itemId)
          if F.isVehicleSkinAllowed(id) or F.isChassisLightId(id) then
            return true
          end
          return orig(ft, uid, itemId)
        end
      end
    end)
    pcall(function()
      local panelMod = require("GameLua.Mod.BaseMod.Client.InGameUI.VehicleControl.VehicleSkinAndMusicPanel")
      if panelMod and panelMod.__inner_impl and not panelMod._AddOutfitInitSkinHooked then
        panelMod._AddOutfitInitSkinHooked = true
        local o = panelMod.__inner_impl.InitSkinList
        
        function panelMod.__inner_impl:InitSkinList()
          F.applyVehicleSkinsToPC(F.getPC())
          return o(self)
        end
      end
    end)
    pcall(function()
      local VUC = require("GameLua.GameCore.Module.Vehicle.Component.VehicleUserComponent")
      if not VUC then
        return
      end
      if not _G.AddOutfitVehOrigEnter then
        _G.AddOutfitVehOrigEnter = VUC.SendUIMsgWhenEnterVehicleCompleted
      end
      local oEnter = _G.AddOutfitVehOrigEnter
      
      function VUC:SendUIMsgWhenEnterVehicleCompleted()
        oEnter(self)
        pcall(function()
          if slua.isValid(self.Vehicle) then
            F.autoApplyVehicleSkinOnEnter(self.Vehicle)
          end
        end)
      end
      
      VUC._AddOutfitEnterVehHooked = true
    end)
  end
  
  function F.hookWeaponWear()
    pcall(function()
      local HT = require("client.logic.lobby.hall_theme_utils")
      local o = HT.IsWeaponWear
      
      function HT.IsWeaponWear(insId)
        insId = tonumber(insId)
        if F.isInjectedIns(insId) then
          local c = F.cache()
          local Arm = require("client.logic.armory.logic_armory")
          for wid, w in pairs(c.weapons) do
            if tonumber(w.insID) == insId then
              if Arm.rsp_list and Arm.rsp_list.install_list and Arm.rsp_list.install_list[wid] then
                return tonumber(Arm.rsp_list.install_list[wid].skin_id) == insId
              end
              return true
            end
          end
        end
        return o(insId)
      end
    end)
  end
  
  function F.hookNotice()
    pcall(function()
      if DataMgr and not DataMgr._AddOutfitExpireHooked then
        DataMgr._AddOutfitExpireHooked = true
        local oValid = DataMgr.IsValidTime
        
        function DataMgr.IsValidTime(expireTS)
          if expireTS == nil or tonumber(expireTS) == 0 then
            return true
          end
          if oValid and oValid(expireTS) then
            return true
          end
          local inMatch = false
          pcall(function()
            inMatch = GameStatus and GameStatus.IsInFightingStatus and GameStatus.IsInFightingStatus()
          end)
          if not inMatch then
            return true
          end
          return false
        end
      end
    end)
  end
  
  function F.wrapWardrobeClick(classMod, key)
    if not (classMod and classMod[key]) or classMod["_AddOutfitWrap_" .. key] then
      return
    end
    classMod["_AddOutfitWrap_" .. key] = true
    local orig = classMod[key]
    classMod[key] = function(self, widget, index)
      local itemData = self.LoopScrollGrid_Normal and self.LoopScrollGrid_Normal:GetItemData(index)
      if itemData then
        F.clearItemExpire(itemData, itemData.ins_id, itemData.res_id)
        F.ensureDepotItemValid(itemData.ins_id, itemData.res_id)
      end
      return orig(self, widget, index)
    end
  end
  
  function F.hookWardrobeWearClicks()
    if _G.AddOutfitWearClickHooked then
      return
    end
    _G.AddOutfitWearClickHooked = true
    F.hookNotice()
    pcall(function()
      local avatarClass = require("client.slua.umg.Wardrobe.subtab_avatar")
      F.wrapWardrobeClick(avatarClass, "OnClickItem")
      F.wrapWardrobeClick(avatarClass, "ClickAvatarItem")
    end)
    pcall(function()
      local suitClass = require("client.slua.umg.Wardrobe.subtab_suit")
      F.wrapWardrobeClick(suitClass, "OnClickItem")
    end)
    pcall(function()
      local bagClass = require("client.slua.umg.Wardrobe.subtab_bag")
      F.wrapWardrobeClick(bagClass, "OnClickItem")
    end)
  end
  
  function F.hookAvatarValid()
    pcall(function()
      local path = "GameLua.Mod.Library.GamePlay.Avatar.Component.CharacterAvatarComponent"
      local comp = require(path)
      if comp and comp.CheckItemValid then
        local o = comp.CheckItemValid
        
        function comp:CheckItemValid(resID)
          if F.isInjectedRes(resID) then
            return true
          end
          return o(self, resID)
        end
      end
    end)
  end
  
  function F.isInRealMatch()
    local ok, r = pcall(function()
      return GameStatus and GameStatus.IsInFightingStatus and GameStatus.IsInFightingStatus()
    end)
    return ok and r == true
  end
  
  function F.getLocalChar()
    local ok, GD = pcall(require, "GameLua.GameCore.Data.GameplayData")
    if not ok or not GD then
      return nil
    end
    local char = GD.GetPlayerCharacter()
    if char and slua.isValid(char) then
      return char
    end
    return nil
  end
  
  function F.getWAC(char)
    local w = char and char.GetCurrentWeapon and char:GetCurrentWeapon()
    if slua.isValid(w) and slua.isValid(w.WeaponAvatarComponent) then
      return w.WeaponAvatarComponent
    end
    return nil
  end
  
  function F.notify(msg)
    if not DEBUG then
      return
    end
    pcall(function()
      if ShowNotice then
        ShowNotice("[AddOutfit] " .. tostring(msg))
      end
    end)
  end
  
  function F.getDesiredOutfit()
    if MATCH_CONFIG.outfitRes and MATCH_CONFIG.outfitRes > 0 then
      return MATCH_CONFIG.outfitRes
    end
    local wornSuitRes
    pcall(function()
      local _, res = F.findWornInsBySubType(OUTFIT_SUB, function(r)
        return F.isSuitRes(r)
      end)
      wornSuitRes = tonumber(res)
    end)
    if wornSuitRes and 0 < wornSuitRes then
      return wornSuitRes
    end
    local tshirtWorn = false
    pcall(function()
      local ins = F.findWornInsBySubType(OUTFIT_SUB, function(r)
        return F.isTshirtRes(r)
      end)
      tshirtWorn = ins ~= nil
    end)
    if tshirtWorn then
      return nil
    end
    F.syncBodyCacheFromLobby()
    local c = F.cache()
    return c.outfitRes
  end
  
  function F.matchApplyOutfit(char)
    local outfitRes = F.getDesiredOutfit()
    if not outfitRes then
      return true
    end
    if not F.isResourcesReady(outfitRes) then
      F.requestResourceDownload(outfitRes)
      return false
    end
    local comp = F.getAvatarComp2(char)
    if not comp then
      return false
    end
    local ok = F.setMakeSkin(comp, outfitRes, F.CUST_SLOT.ClothesEquipemtSlot, {allowPutOn = true})
    return ok
  end
  
  function F.getDesiredHat()
    if MATCH_CONFIG.hatRes and tonumber(MATCH_CONFIG.hatRes) > 0 then
      return tonumber(MATCH_CONFIG.hatRes)
    end
    F.syncHatCacheFromLobby()
    local h = F.cache().hatRes
    if h and tonumber(h) > 0 then
      return tonumber(h)
    end
    return tonumber(_G.AddOutfitLastLobbyHatRes) or nil
  end
  
  function F.ensureSkinDownload(resID)
    resID = tonumber(resID)
    if not resID or resID <= 0 then
      return
    end
    _G.skinIdCache = _G.skinIdCache or {}
    if not _G.skinIdCache[resID] then
      F.requestResourceDownload(resID)
      _G.skinIdCache[resID] = true
    end
  end
  
  function F.syncGlobalWearSkins()
    _G.CustSlotType = F.CUST_SLOT
    _G.skinIdCache = _G.skinIdCache or {}
    _G.HatSkin = tonumber(F.getDesiredHat()) or 0
    local outfit = F.getDesiredOutfit()
    _G.SuitSkin = tonumber(outfit) or tonumber(F.getDesiredWear("tshirtRes", "tshirtRes", "AddOutfitLastLobbyTshirtRes", F.syncBodyCacheFromLobby)) or 0
    _G.PantsSkin = tonumber(F.getDesiredWear("pantsRes", "pantsRes", "AddOutfitLastLobbyPantsRes", F.syncBodyCacheFromLobby)) or 0
    _G.ShoesSkin = tonumber(F.getDesiredWear("shoesRes", "shoesRes", "AddOutfitLastLobbyShoesRes", F.syncBodyCacheFromLobby)) or 0
    _G.GlovesSkin = tonumber(F.getDesiredWear("glovesRes", "glovesRes", "AddOutfitLastLobbyGlovesRes", F.syncBodyCacheFromLobby)) or 0
    _G.MaskSkin = tonumber(F.getDesiredMask()) or 0
    _G.GlassSkin = tonumber(F.getDesiredGlass()) or 0
    _G.GliderSkin = tonumber(F.getDesiredGliderRes()) or 0
    _G.ParachuteSkin = tonumber(F.getDesiredParachuteRes()) or 0
  end
  
  function F.setMakeSkinAtIndex(comp, applyIdx, resID, slotID)
    resID = tonumber(resID)
    slotID = tonumber(slotID)
    applyIdx = tonumber(applyIdx)
    if not (comp and slua.isValid(comp) and resID and not (resID <= 0) and slotID) or applyIdx == nil then
      return false
    end
    local changed = false
    pcall(function()
      local net = comp.NetAvatarData
      if not net then
        return
      end
      local applyData = net.SlotSyncData
      if not applyData or not slua.isValid(applyData) then
        return
      end
      local equipment = applyData:Get(applyIdx)
      if equipment and equipment.SlotID == slotID then
        local cur = tonumber(equipment.ItemId) or tonumber(equipment.ItemID) or 0
        if cur ~= resID then
          F.ensureSkinDownload(resID)
          equipment.ItemId = resID
          if equipment.ItemID ~= nil then
            equipment.ItemID = resID
          end
          applyData:Set(applyIdx, equipment)
          changed = true
        end
      end
    end)
    return changed
  end
  
  function F.applySlotSkinBatch(comp, entries, opts)
    opts = opts or {}
    if not (comp and slua.isValid(comp)) or not entries then
      return false
    end
    local changed, anyOk = false, false
    pcall(function()
      local net = comp.NetAvatarData
      if not net then
        return
      end
      local applyData = net.SlotSyncData
      if not applyData or not slua.isValid(applyData) then
        return
      end
      local num = applyData:Num()
      for _, e in ipairs(entries) do
        local itemId, slotId = tonumber(e[1]), tonumber(e[2])
        if itemId and 0 < itemId and slotId then
          F.ensureSkinDownload(itemId)
          for i = 0, num - 1 do
            local equipment = applyData:Get(i)
            if equipment and equipment.SlotID == slotId then
              local cur = tonumber(equipment.ItemId) or tonumber(equipment.ItemID) or 0
              if cur == itemId then
                anyOk = true
                break
              end
              if cur ~= itemId then
                equipment.ItemId = itemId
                if equipment.ItemID ~= nil then
                  equipment.ItemID = itemId
                end
                applyData:Set(i, equipment)
                changed = true
                anyOk = true
              end
              break
            end
          end
        end
      end
      if (changed or opts.forceRep) and comp.OnRep_BodySlotStateChanged then
        comp:OnRep_BodySlotStateChanged()
      end
    end)
    return anyOk or changed
  end
  
  function F.setMakeSkin(comp, resID, slotID, opts)
    if not _G.LexusConfig.ModSkin and tonumber(resID) and tonumber(resID) > 1000000 then
      return false
    end
    opts = opts or {}
    slotID, resID = tonumber(slotID), tonumber(resID)
    if not (comp and slua.isValid(comp) and slotID and resID) or resID <= 0 then
      return false
    end
    local changed = false
    local already = false
    pcall(function()
      local net = comp.NetAvatarData
      if not net then
        return
      end
      local applyData = net.SlotSyncData
      if not applyData or not slua.isValid(applyData) then
        return
      end
      local num = applyData:Num()
      for i = 0, num - 1 do
        local equipment = applyData:Get(i)
        if equipment and equipment.SlotID == slotID then
          local cur = tonumber(equipment.ItemId) or tonumber(equipment.ItemID) or 0
          if cur == resID then
            already = true
            break
          end
          if cur ~= resID then
            F.ensureSkinDownload(resID)
            equipment.ItemId = resID
            if equipment.ItemID ~= nil then
              equipment.ItemID = resID
            end
            applyData:Set(i, equipment)
            changed = true
          end
          break
        end
      end
      if changed and not opts.skipRep and comp.OnRep_BodySlotStateChanged then
        comp:OnRep_BodySlotStateChanged()
      end
      if opts.inAir and comp.PutOnCustomEquipmentByID then
        comp:PutOnCustomEquipmentByID(resID)
      end
    end)
    if already or changed then
      return true
    end
    if opts.allowPutOn and comp.PutOnCustomEquipmentByID then
      pcall(function()
        comp:PutOnCustomEquipmentByID(resID)
      end)
      return true
    end
    return false
  end
  
  F.setSlotSkin = F.setMakeSkin
  
  function _G.setMakeSkin(applyIdx, itemId, applyEquipSlot)
    local char = F.getLocalChar()
    if not char then
      return
    end
    local comp = F.getAvatarComp2(char)
    if not comp then
      return
    end
    if F.setMakeSkinAtIndex(comp, applyIdx, itemId, applyEquipSlot) then
      pcall(function()
        if comp.OnRep_BodySlotStateChanged then
          comp:OnRep_BodySlotStateChanged()
        end
      end)
    end
  end
  
  function F.patchWearNetAvatar(comp, resID, slotName, noForceShow)
    if not (comp and slua.isValid(comp) and resID) or resID <= 0 or not slotName then
      return false
    end
    local ok = false
    pcall(function()
      local EAvatarSlotType = import("EAvatarSlotType")
      local ESyncOperation = import("ESyncOperation")
      local slot = EAvatarSlotType[slotName]
      if not slot then
        return
      end
      local sync = comp.GetSlotSyncData and comp:GetSlotSyncData(slot)
      if sync then
        sync.ItemID = resID
        if sync.FakeItemID ~= nil then
          sync.FakeItemID = resID
        end
        sync.OperationType = ESyncOperation.PutOn
        if comp.ChangeSlotSyncData then
          comp:ChangeSlotSyncData(sync)
          ok = true
        end
      end
      if not noForceShow and comp.SetAvatarVisibility then
        comp:SetAvatarVisibility(slot, true, true)
      end
    end)
    return ok
  end
  
  function F.patchHatNetAvatar(comp, hatRes)
    return F.patchWearNetAvatar(comp, hatRes, "EAvatarSlotType_HatEquipemtSlot")
  end
  
  function F.matchApplyWearItem(char, resID, slotID, label, opts)
    if not resID or resID <= 0 then
      return true
    end
    slotID = slotID or F.resToCustSlot(resID)
    if not slotID then
      return false
    end
    local comp = F.getAvatarComp2(char)
    if not comp then
      return false
    end
    opts = opts or {}
    opts.allowPutOn = true
    local ok = F.setMakeSkin(comp, resID, slotID, opts)
    return ok
  end
  
  function F.getDesiredMask()
    if MATCH_CONFIG.maskRes and tonumber(MATCH_CONFIG.maskRes) > 0 then
      return tonumber(MATCH_CONFIG.maskRes)
    end
    F.syncFaceCacheFromLobby()
    local m = F.cache().maskRes
    if m and tonumber(m) > 0 then
      return tonumber(m)
    end
    return tonumber(_G.AddOutfitLastLobbyMaskRes) or nil
  end
  
  function F.getDesiredGlass()
    if MATCH_CONFIG.glassRes and tonumber(MATCH_CONFIG.glassRes) > 0 then
      return tonumber(MATCH_CONFIG.glassRes)
    end
    F.syncFaceCacheFromLobby()
    local g = F.cache().glassRes
    if g and tonumber(g) > 0 then
      return tonumber(g)
    end
    return tonumber(_G.AddOutfitLastLobbyGlassRes) or nil
  end
  
  function F.matchApplyFaceWear(char)
    local maskRes = F.getDesiredMask()
    local glassRes = F.getDesiredGlass()
    if (not maskRes or maskRes <= 0) and (not glassRes or glassRes <= 0) then
      return true
    end
    char = char or F.getLocalChar()
    if not char then
      return false
    end
    local comp = F.getAvatarComp2(char)
    if not comp then
      return false
    end
    local ok = false
    pcall(function()
      local EAvatarSlotType = import("EAvatarSlotType")
      local ESyncOperation = import("ESyncOperation")
      local net = comp.NetAvatarData
      local applyData = net and net.SlotSyncData
      
      local function forceApplySlot(resID, slotID, slotNameStr)
        if not resID or resID <= 0 then
          return
        end
        local slotEnum = EAvatarSlotType and EAvatarSlotType[slotNameStr]
        local needRep = false
        if applyData and slua.isValid(applyData) then
          local found = false
          for i = 0, applyData:Num() - 1 do
            local equipment = applyData:Get(i)
            if equipment and equipment.SlotID == slotID then
              found = true
              local cur = tonumber(equipment.ItemId) or tonumber(equipment.ItemID) or 0
              if cur ~= resID then
                F.ensureSkinDownload(resID)
                equipment.ItemId = resID
                if equipment.ItemID ~= nil then
                  equipment.ItemID = resID
                end
                if equipment.FakeItemID ~= nil then
                  equipment.FakeItemID = resID
                end
                applyData:Set(i, equipment)
                needRep = true
              end
              break
            end
          end
          if not found then
            F.ensureSkinDownload(resID)
            local entry = import("AvatarSyncData")()
            entry.SlotID = slotID
            entry.ItemId = resID
            entry.ItemID = resID
            entry.FakeItemID = resID
            entry.OperationType = ESyncOperation.PutOn
            applyData:Add(entry)
            needRep = true
          end
        end
        _G.FaceWearStateCache = _G.FaceWearStateCache or {}
        local cacheKey = tostring(comp) .. "_" .. tostring(slotID)
        if needRep or _G.FaceWearStateCache[cacheKey] ~= resID then
          if slotEnum then
            if comp.CancelHideAvatarBySlot then
              comp:CancelHideAvatarBySlot(slotEnum)
            end
            if comp.SetAvatarVisibility then
              comp:SetAvatarVisibility(slotEnum, true, true)
            end
          end
          if comp.PutOnCustomEquipmentByID then
            comp:PutOnCustomEquipmentByID(resID)
          end
          _G.FaceWearStateCache[cacheKey] = resID
          ok = true
        elseif slotEnum and comp.CancelHideAvatarBySlot then
          comp:CancelHideAvatarBySlot(slotEnum)
        end
      end
      
      forceApplySlot(maskRes, F.CUST_SLOT.FaceEquipemtSlot, "EAvatarSlotType_FaceEquipemtSlot")
      forceApplySlot(glassRes, F.CUST_SLOT.GlassEquipemtSlot, "EAvatarSlotType_GlassEquipemtSlot")
      if ok and comp.OnRep_BodySlotStateChanged then
        comp:OnRep_BodySlotStateChanged()
      end
    end)
    return ok
  end
  
  function F.getDesiredWear(configKey, cacheResKey, globalKey, syncFn)
    local fixed = MATCH_CONFIG[configKey] and tonumber(MATCH_CONFIG[configKey])
    if fixed and 0 < fixed then
      return fixed
    end
    local persistKey = cacheResKey and cacheResKey:gsub("Res$", "")
    if persistKey and PERSIST.configSlots then
      local pr = tonumber(PERSIST.configSlots[persistKey])
      if pr and 0 < pr then
        return pr
      end
    end
    if syncFn then
      syncFn()
    end
    local v = F.cache()[cacheResKey]
    if v and tonumber(v) > 0 then
      return tonumber(v)
    end
    return tonumber(_G[globalKey]) or nil
  end
  
  local GAME_HELMET_LEVEL = {
    [502001] = 1,
    [502004] = 1,
    [502002] = 2,
    [502005] = 2,
    [502003] = 3
  }
  local GAME_BAG_LEVEL = {
    [501001] = 1,
    [501004] = 1,
    [501002] = 2,
    [501005] = 2,
    [501003] = 3
  }
  local EQUIP_LEVEL_SETS = {}
  local _equipLevelByRes = {}
  
  function F.registerEquipLevelSet(catalog, lv1, lv2, lv3, slot)
    catalog = tonumber(catalog)
    if not catalog then
      return
    end
    local set = {
      catalog = catalog,
      lv1 = tonumber(lv1) or 0,
      lv2 = tonumber(lv2) or 0,
      lv3 = tonumber(lv3) or 0,
      slot = slot or "helmet"
    }
    EQUIP_LEVEL_SETS[catalog] = set
    for _, rid in ipairs({
      catalog,
      set.lv1,
      set.lv2,
      set.lv3
    }) do
      if rid and 0 < rid then
        _equipLevelByRes[rid] = set
      end
    end
  end
  
  local EQUIP_LEVEL_RANGES = {
    {base = 1502000000, slot = "helmet"},
    {base = 1501000000, slot = "bag"}
  }
  
  function F.findEquipLevelRange(resID)
    resID = tonumber(resID)
    if not resID then
      return nil
    end
    for _, r in ipairs(EQUIP_LEVEL_RANGES) do
      if resID >= r.base and resID < r.base + 1000000 then
        return r
      end
    end
    return nil
  end
  
  function F.detectLevelFromPattern(resID)
    resID = tonumber(resID)
    if not resID then
      return nil, nil
    end
    local r = F.findEquipLevelRange(resID)
    if not r then
      return nil, nil
    end
    if resID < r.base + 1000 or resID >= r.base + 4000 then
      return nil, nil
    end
    local tail = resID - r.base
    local levelDigit = math.floor(tail / 1000)
    if 1 <= levelDigit and levelDigit <= 3 then
      return levelDigit, r.base + (tail - levelDigit * 1000)
    end
    return nil, nil
  end
  
  function F.buildPatternLevelSet(catalog)
    catalog = tonumber(catalog)
    if not catalog then
      return nil
    end
    local r = F.findEquipLevelRange(catalog)
    if not r then
      return nil
    end
    local tail = catalog - r.base
    if tail < 0 or 1000 <= tail then
      return nil
    end
    return {
      catalog = catalog,
      lv1 = catalog + 1000,
      lv2 = catalog + 2000,
      lv3 = catalog + 3000,
      slot = r.slot
    }
  end
  
  function F.getEquipLevelSet(resID)
    resID = tonumber(resID)
    if not resID then
      return nil
    end
    local set = _equipLevelByRes[resID]
    if set then
      return set
    end
    local level, catalog = F.detectLevelFromPattern(resID)
    if catalog then
      if EQUIP_LEVEL_SETS[catalog] then
        return EQUIP_LEVEL_SETS[catalog]
      end
      if level then
        return F.buildPatternLevelSet(catalog)
      end
    end
    local direct = F.buildPatternLevelSet(resID)
    if direct then
      _equipLevelByRes[resID] = direct
      if direct.lv1 > 0 then
        _equipLevelByRes[direct.lv1] = direct
      end
      if 0 < direct.lv2 then
        _equipLevelByRes[direct.lv2] = direct
      end
      if 0 < direct.lv3 then
        _equipLevelByRes[direct.lv3] = direct
      end
    end
    return direct
  end
  
  function F.normalizeEquipCatalogRes(resID)
    resID = tonumber(resID)
    if not resID or resID <= 0 then
      return 0
    end
    local set = F.getEquipLevelSet(resID)
    if set then
      return set.catalog
    end
    return resID
  end
  
  function F.detectLevelFromEquipRes(resID)
    resID = tonumber(resID)
    if not resID then
      return nil
    end
    local set = F.getEquipLevelSet(resID)
    if set then
      if resID == set.lv1 then
        return 1
      elseif resID == set.lv2 then
        return 2
      elseif resID == set.lv3 then
        return 3
      end
    end
    return F.detectLevelFromPattern(resID)
  end
  
  function F.mapEquipLevelSet(set, level)
    if not set then
      return 0
    end
    level = tonumber(level) or 3
    if level == 1 then
      return set.lv1 or 0
    elseif level == 2 then
      return set.lv2 or 0
    end
    return set.lv3 or 0
  end
  
  function F.mapEquipSkinRes(resID, level)
    resID, level = tonumber(resID), tonumber(level) or 3
    if not resID or resID <= 0 then
      return 0
    end
    local catalogRes = F.normalizeEquipCatalogRes(resID)
    local set = F.getEquipLevelSet(catalogRes)
    if set then
      local mapped = F.mapEquipLevelSet(set, level)
      if 0 < mapped then
        return mapped
      end
    end
    local mapped = 0
    pcall(function()
      local itemMappingCfg = CDataTable.GetTableData("BackpackMapping", catalogRes)
      if itemMappingCfg then
        if level == 1 then
          mapped = tonumber(itemMappingCfg.SkinItemIDLv1) or 0
        elseif level == 2 then
          mapped = tonumber(itemMappingCfg.SkinItemIDLv2) or 0
        else
          mapped = tonumber(itemMappingCfg.SkinItemIDLv3) or 0
        end
      end
    end)
    if 0 < mapped then
      return mapped
    end
    if F.isInjectedRes(catalogRes) then
      return catalogRes
    end
    return 0
  end
  
  function F.buildEquipSkinLists(resID)
    resID = F.normalizeEquipCatalogRes(resID)
    return {
      F.mapEquipSkinRes(resID, 1),
      F.mapEquipSkinRes(resID, 2),
      F.mapEquipSkinRes(resID, 3)
    }
  end
  
  function F.detectEquipLevelFromBaseId(baseId, catalogResID)
    baseId, catalogResID = tonumber(baseId), tonumber(catalogResID)
    if not baseId or baseId <= 0 then
      return nil
    end
    local level
    pcall(function()
      catalogResID = catalogResID and F.normalizeEquipCatalogRes(catalogResID) or catalogResID
      if catalogResID then
        local set = F.getEquipLevelSet(catalogResID)
        if set then
          if baseId == set.lv1 then
            level = 1
          elseif baseId == set.lv2 then
            level = 2
          elseif baseId == set.lv3 then
            level = 3
          end
        end
        if not level then
          local m = CDataTable.GetTableData("BackpackMapping", catalogResID)
          if m then
            if tonumber(m.SkinItemIDLv1) == baseId then
              level = 1
            elseif tonumber(m.SkinItemIDLv2) == baseId then
              level = 2
            elseif tonumber(m.SkinItemIDLv3) == baseId then
              level = 3
            end
          end
        end
      end
      if not level then
        local patLevel, patCatalog = F.detectLevelFromPattern(baseId)
        if patLevel and (not catalogResID or patCatalog == catalogResID) then
          level = patLevel
        end
      end
      if not level then
        level = GAME_HELMET_LEVEL[baseId] or GAME_BAG_LEVEL[baseId]
      end
      if not level and 1505000001 <= baseId and baseId <= 1505000003 then
        level = baseId - 1505000000
      end
      if not level then
        local BU = import("BackpackUtils")
        if BU and BU.GetEquipmentHelmetLevel then
          local hl = BU.GetEquipmentHelmetLevel(baseId)
          if hl and 1 <= hl and hl <= 3 then
            level = hl
          end
        end
        if not level and BU and BU.GetEquipmentBagLevel then
          local bl = BU.GetEquipmentBagLevel(baseId)
          if bl and 1 <= bl and bl <= 3 then
            level = bl
          end
        end
      end
    end)
    return level
  end
  
  function F.isBaseEquipItemId(itemId)
    itemId = tonumber(itemId)
    if not itemId or itemId <= 0 then
      return false
    end
    if GAME_HELMET_LEVEL[itemId] or GAME_BAG_LEVEL[itemId] then
      return true
    end
    if 1505000001 <= itemId and itemId <= 1505000100 then
      return true
    end
    if 1501000000 <= itemId and itemId < 1502000000 then
      return true
    end
    if 502001 <= itemId and itemId <= 502999 then
      return true
    end
    if 501001 <= itemId and itemId <= 501999 then
      return true
    end
    return false
  end
  
  function F.resolveMatchEquipSkin(catalogResID, baseItemID)
    catalogResID = F.normalizeEquipCatalogRes(catalogResID)
    if not catalogResID or catalogResID <= 0 then
      return 0
    end
    local level = F.detectEquipLevelFromBaseId(baseItemID, catalogResID) or 3
    return F.mapEquipSkinRes(catalogResID, level)
  end
  
  function F.getCharEquipLevel(char, slotID)
    local found
    pcall(function()
      local comp = char and char.CharacterAvatarComp2_BP
      if not slua.isValid(comp) then
        return
      end
      local NetAvatarData = slua.IndexReference(comp, "NetAvatarData")
      if not NetAvatarData then
        return
      end
      local TempSlotSyncData = slua.IndexReference(NetAvatarData, "SlotSyncData")
      if not TempSlotSyncData then
        return
      end
      local n = TempSlotSyncData:Num()
      for i = 0, n - 1 do
        local AvatarSynData = TempSlotSyncData:Get(i)
        if AvatarSynData and AvatarSynData.SlotID == slotID and AvatarSynData.ItemID and 0 < AvatarSynData.ItemID then
          found = AvatarSynData.ItemID
          return
        end
      end
    end)
    return found
  end
  
  function F.isWearingEquip(char, slot)
    local slotID = slot == "helmet" and 9 or slot == "bag" and 8 or nil
    if not slotID then
      return false
    end
    local itemID = F.getCharEquipLevel(char, slotID)
    if itemID and 0 < itemID then
      return true
    end
    local wearing = false
    pcall(function()
      local pc = F.getPC()
      if not pc or not slua.isValid(pc) then
        return
      end
      if pc.PlayerState and pc.PlayerState.MetroPlayerStateAvatarFeature then
        local psEquip = pc.PlayerState.MetroPlayerStateAvatarFeature.EquipmentAvatarData
        if psEquip then
          if slot == "helmet" and psEquip.HelmetAvatar and psEquip.HelmetAvatar > 0 then
            wearing = true
          elseif slot == "bag" and psEquip.BagAvatar and 0 < psEquip.BagAvatar then
            wearing = true
          end
        end
      end
    end)
    return wearing
  end
  
  local EQUIP_APPLY = {lastBagWrite = 0, lastHelmetWrite = 0}
  
  function F.levelSkinID(baseSkin, level)
    level = tonumber(level) or 1
    if level < 1 then
      level = 1
    end
    local mapped = 0
    pcall(function()
      local t = CDataTable.GetTableData("BackpackMapping", baseSkin)
      if t then
        if level <= 1 then
          mapped = tonumber(t.SkinItemIDLv1) or 0
        elseif level == 2 then
          mapped = tonumber(t.SkinItemIDLv2) or 0
        else
          mapped = tonumber(t.SkinItemIDLv3) or 0
        end
      end
    end)
    if 0 < mapped then
      return mapped
    end
    return baseSkin + (level - 1) * 1000
  end
  
  function F.applyEquipSkinToComp(comp, bagRes, helmetRes)
    local applied, found = false, false
    pcall(function()
      local EAvatarSlotType = import("EAvatarSlotType")
      local BackpackUtils = import("BackpackUtils")
      
      local function doSlot(slotEnum, res, levelFn, lastKey)
        res = tonumber(res) or 0
        if res <= 0 or not slotEnum then
          return
        end
        local sync = comp.GetSlotSyncData and comp:GetSlotSyncData(slotEnum)
        if not sync then
          return
        end
        local cur = tonumber(sync.ItemID) or 0
        local addID = tonumber(sync.AdditionalItemID) or 0
        if cur <= 0 and addID <= 0 then
          return
        end
        found = true
        local lvl = 1
        pcall(function()
          if levelFn then
            lvl = levelFn(0 < addID and addID or cur) or 1
          end
        end)
        if lvl < 1 then
          lvl = 1
        end
        local target = F.levelSkinID(res, lvl)
        if 0 < target and cur ~= target then
          sync.ItemID = target
          comp:ChangeSlotSyncData(sync)
          applied = true
          EQUIP_APPLY[lastKey] = target
        end
      end
      
      doSlot(EAvatarSlotType.EAvatarSlotType_BackpackEquipemtSlot, bagRes, BackpackUtils.GetEquipmentBagLevel, "lastBagWrite")
      doSlot(EAvatarSlotType.EAvatarSlotType_HelmetEquipemtSlot, helmetRes, BackpackUtils.GetEquipmentHelmetLevel, "lastHelmetWrite")
    end)
    return applied, found
  end
  
  function F.matchApplyEquipmentSkin(char, bagRes, helmetRes)
    bagRes = tonumber(bagRes) or 0
    helmetRes = tonumber(helmetRes) or 0
    if bagRes <= 0 and helmetRes <= 0 then
      return true
    end
    local comp = char.CharacterAvatarComp2_BP
    if not slua.isValid(comp) then
      return false
    end
    local applied, found = F.applyEquipSkinToComp(comp, bagRes, helmetRes)
    if applied then
      pcall(function()
        if comp.OnRep_BodySlotStateChanged then
          comp:OnRep_BodySlotStateChanged()
        end
      end)
      return true
    end
    return found
  end
  
  function F.hookEquipmentRectify()
    function _G:AddOutfitEquipRectifyFn()
      pcall(function()
        if self.IsLobbyActor and self:IsLobbyActor() then
          return
        end
        if not self.IsSelf or not self:IsSelf() then
          return
        end
        local bagRes = F.getDesiredWear("bagRes", "bagRes", "AddOutfitLastLobbyBagRes", F.syncBodyCacheFromLobby)
        local helmetRes = F.getDesiredWear("helmetRes", "helmetRes", "AddOutfitLastLobbyHelmetRes", F.syncBodyCacheFromLobby)
        if (tonumber(bagRes) or 0) <= 0 and (tonumber(helmetRes) or 0) <= 0 then
          return
        end
        F.applyEquipSkinToComp(self, bagRes, helmetRes)
      end)
    end
    
    pcall(function()
      local MCAC = require("GameLua.Mod.TPlan.Component.MetroCharacterAvatarComponent")
      if MCAC._AddOutfitRectifyHooked then
        return
      end
      MCAC._AddOutfitRectifyHooked = true
      local o = MCAC.ProcessClientAvatarRectify
      
      function MCAC:ProcessClientAvatarRectify()
        o(self)
        if _G.AddOutfitEquipRectifyFn then
          _G.AddOutfitEquipRectifyFn(self)
        end
      end
    end)
  end
  
  function F.hookBackpackValid()
    if _G.DEV_WARDROBE_BP_HOOKED then
      return
    end
    _G.DEV_WARDROBE_BP_HOOKED = true
    pcall(function()
      local BU = import("BackpackUtils")
      if BU and BU.GetBPIDByResID then
        local orig = BU.GetBPIDByResID
        
        function BU.GetBPIDByResID(resID)
          resID = tonumber(resID)
          if resID and F.isInjectedRes(resID) then
            local bp = orig(resID)
            if bp and 0 < bp then
              return bp
            end
            return resID
          end
          return orig(resID)
        end
      end
    end)
    pcall(function()
      local AU = import("AvatarUtils")
      if AU and AU.GetBPIDByResID then
        local orig = AU.GetBPIDByResID
        
        function AU.GetBPIDByResID(resID, ...)
          resID = tonumber(resID)
          if resID and F.isInjectedRes(resID) then
            local bp = orig(resID, ...)
            if bp and 0 < bp then
              return bp
            end
            return resID
          end
          return orig(resID, ...)
        end
      end
    end)
  end
  
  function F.hookEquipMapping()
    pcall(function()
      if DataMgr and not DataMgr._lava_equip_map_hooked then
        DataMgr._lava_equip_map_hooked = true
        local orig = DataMgr.GetEquipmentItemIDByResID
        
        function DataMgr.GetEquipmentItemIDByResID(level, itemResID)
          if not _G.LexusConfig.ModSkin then
            if orig then
              return orig(level, itemResID)
            end
            return 0
          end
          level, itemResID = tonumber(level) or 3, tonumber(itemResID)
          local catalogRes = F.normalizeEquipCatalogRes(itemResID)
          local r = orig(level, catalogRes)
          if r and 0 < r then
            return r
          end
          if F.isInjectedIns(itemResID) then
            local resID = R.insToRes[itemResID]
            if resID then
              return F.levelSkinID(resID, level)
            end
          end
          if F.isInjectedRes(itemResID) then
            return F.levelSkinID(itemResID, level)
          end
          return r or 0
        end
      end
    end)
    pcall(function()
      local CAC = require("GameLua.Mod.Library.GamePlay.Avatar.Component.CharacterAvatarComponent")
      if CAC._lava_equip_skin_hooked then
        return
      end
      CAC._lava_equip_skin_hooked = true
      local orig3 = CAC.GetEquipmentSkinItemID
      
      function CAC:GetEquipmentSkinItemID(InItemID)
        if self.IsSelf and not self:IsSelf() then
          return orig3(self, InItemID)
        end
        if not _G.LexusConfig.ModSkin then
          return orig3(self, InItemID)
        end
        local cch = F.cache()
        InItemID = tonumber(InItemID) or 0
        
        local function tryGetSkin(catalogRes)
          if not catalogRes or catalogRes <= 0 then
            return 0
          end
          catalogRes = F.normalizeEquipCatalogRes(catalogRes)
          local skin = F.resolveMatchEquipSkin(catalogRes, InItemID)
          if 0 < skin then
            return skin
          end
          for lvl = 1, 3 do
            local s = F.mapEquipSkinRes(catalogRes, lvl)
            if 0 < s then
              return s
            end
          end
          return 0
        end
        
        local origResult = orig3(self, InItemID)
        if origResult and 0 < origResult and origResult ~= InItemID then
          return origResult
        end
        local isHelmetQuery = GAME_HELMET_LEVEL[InItemID] ~= nil or 502001 <= InItemID and InItemID <= 502999
        local isBagQuery = GAME_BAG_LEVEL[InItemID] ~= nil or 501001 <= InItemID and InItemID <= 501999
        local char = F.getLocalChar()
        if isHelmetQuery and cch.helmetRes and 0 < cch.helmetRes and char and F.isWearingEquip(char, "helmet") then
          local skin = tryGetSkin(cch.helmetRes)
          if 0 < skin then
            return skin
          end
        end
        if isBagQuery and cch.bagRes and 0 < cch.bagRes and char and F.isWearingEquip(char, "bag") then
          local skin = tryGetSkin(cch.bagRes)
          if 0 < skin then
            return skin
          end
        end
        return origResult
      end
      
      local origEquipFinish = CAC.OnAvatarEquipFinish
      
      function CAC:OnAvatarEquipFinish(slotType, isEquipped, itemID)
        if origEquipFinish then
          origEquipFinish(self, slotType, isEquipped, itemID)
        end
        if not isEquipped then
          return
        end
        if not self.IsSelf or not self:IsSelf() then
          return
        end
        if not _G.LexusConfig.ModSkin then
          return
        end
        pcall(function()
          if self.IsLobbyActor and self:IsLobbyActor() then
            return
          end
          local EAvatarSlotType = import("EAvatarSlotType")
          local cch = F.cache()
          local isHelmet = slotType == EAvatarSlotType.EAvatarSlotType_HelmetEquipemtSlot
          local isBag = slotType == EAvatarSlotType.EAvatarSlotType_BackpackEquipemtSlot
          if isHelmet and cch.helmetRes and cch.helmetRes > 0 or isBag and cch.bagRes and 0 < cch.bagRes then
            local owner = self.GetOwner and self:GetOwner()
            if owner and slua.isValid(owner) and owner.AddGameTimer then
              owner:AddGameTimer(0.25, false, function()
                if slua.isValid(owner) then
                  F.matchApplyEquipSkins(owner)
                end
              end)
            end
          end
          F.applyMatchEquipAvatarToController()
        end)
      end
    end)
  end
  
  function F.matchApplyEquipSkins(char)
    char = char or F.getLocalChar()
    if not char or not slua.isValid(char) then
      return false
    end
    local ok, res = pcall(function()
      local bagRes = F.getDesiredWear("bagRes", "bagRes", "AddOutfitLastLobbyBagRes", F.syncBodyCacheFromLobby)
      local helmetRes = F.getDesiredWear("helmetRes", "helmetRes", "AddOutfitLastLobbyHelmetRes", F.syncBodyCacheFromLobby)
      return F.matchApplyEquipmentSkin(char, bagRes, helmetRes)
    end)
    if ok then
      return res
    end
    return false
  end
  
  function F.applyMatchEquipAvatarToController()
    return true
  end
  
  function F.applyAirborneSlots(char, forceInAir)
    local comp = F.getAvatarComp2(char)
    if not comp or not slua.isValid(comp) then
      return false
    end
    pcall(function()
      F.syncAirborneToDataMgr()
    end)
    local inAir = forceInAir == true or F.isCharacterAirborne(char)
    local any = false
    local paraRes = F.getDesiredParachuteRes()
    if paraRes and 0 < paraRes then
      any = true
      if not F.isResourcesReady(paraRes) then
        F.requestResourceDownload(paraRes)
      end
      F.setMakeSkin(comp, paraRes, F.CUST_SLOT.ParachuteEquipemtSlot, {inAir = inAir})
    end
    local gliderRes = F.getDesiredGliderRes()
    if gliderRes and 0 < gliderRes then
      any = true
      if not F.isResourcesReady(gliderRes) then
        F.requestResourceDownload(gliderRes)
      end
      F.setMakeSkin(comp, gliderRes, F.CUST_SLOT.GlideEquipemtSlot, {inAir = inAir})
    end
    return any
  end
  
  function F.matchApplyBodyWear(char)
    local pieces = {}
    if not F.getDesiredOutfit() then
      pieces[#pieces + 1] = {
        F.getDesiredWear("tshirtRes", "tshirtRes", "AddOutfitLastLobbyTshirtRes", F.syncBodyCacheFromLobby),
        F.CUST_SLOT.ClothesEquipemtSlot,
        "\216\170\217\138\216\180\216\177\216\170"
      }
    end
    pieces[#pieces + 1] = {
      F.getDesiredWear("pantsRes", "pantsRes", "AddOutfitLastLobbyPantsRes", F.syncBodyCacheFromLobby),
      F.CUST_SLOT.PantsEquipemtSlot,
      "\216\179\216\177\217\136\216\167\217\132"
    }
    pieces[#pieces + 1] = {
      F.getDesiredWear("shoesRes", "shoesRes", "AddOutfitLastLobbyShoesRes", F.syncBodyCacheFromLobby),
      F.CUST_SLOT.ShoesEquipemtSlot,
      "\216\173\216\176\216\167\216\161"
    }
    pieces[#pieces + 1] = {
      F.getDesiredWear("glovesRes", "glovesRes", "AddOutfitLastLobbyGlovesRes", F.syncBodyCacheFromLobby),
      F.CUST_SLOT.HandEffectEquipemtSlot,
      "\217\130\217\129\216\167\216\178\216\167\216\170"
    }
    local any, okAll = false, true
    for _, p in ipairs(pieces) do
      local res, slot, label = p[1], p[2], p[3]
      if res and 0 < res then
        any = true
        okAll = F.matchApplyWearItem(char, res, slot, label) and okAll
      end
    end
    local anyAir = F.applyAirborneSlots(char, false)
    if anyAir then
      any = true
    end
    local bagRes = F.getDesiredWear("bagRes", "bagRes", "AddOutfitLastLobbyBagRes", F.syncBodyCacheFromLobby)
    local helmetRes = F.getDesiredWear("helmetRes", "helmetRes", "AddOutfitLastLobbyHelmetRes", F.syncBodyCacheFromLobby)
    if 0 < (tonumber(bagRes) or 0) or 0 < (tonumber(helmetRes) or 0) then
      any = true
      okAll = F.matchApplyEquipmentSkin(char, bagRes, helmetRes) and okAll
    end
    return not any or okAll
  end
  
  function F.matchApplyAllSlots(char)
    if not char then
      return false
    end
    F.syncGlobalWearSkins()
    local comp = F.getAvatarComp2(char)
    if not comp then
      return false
    end
    local entries = {}
    
    local function add(skin, slot)
      skin = tonumber(skin)
      if skin and 0 < skin and slot then
        entries[#entries + 1] = {skin, slot}
      end
    end
    
    add(_G.HatSkin, F.CUST_SLOT.HatEquipemtSlot)
    add(_G.SuitSkin, F.CUST_SLOT.ClothesEquipemtSlot)
    add(_G.PantsSkin, F.CUST_SLOT.PantsEquipemtSlot)
    add(_G.ShoesSkin, F.CUST_SLOT.ShoesEquipemtSlot)
    add(_G.GlovesSkin, F.CUST_SLOT.HandEffectEquipemtSlot)
    add(_G.MaskSkin, F.CUST_SLOT.FaceEquipemtSlot)
    add(_G.GlassSkin, F.CUST_SLOT.GlassEquipemtSlot)
    local ok = false
    if 0 < #entries then
      ok = F.applySlotSkinBatch(comp, entries, {forceRep = true})
      if not ok then
        for _, e in ipairs(entries) do
          if F.setMakeSkin(comp, e[1], e[2], {allowPutOn = true}) then
            ok = true
          end
        end
      end
    end
    F.applyAirborneSlots(char, false)
    local bagRes = F.getDesiredWear("bagRes", "bagRes", "AddOutfitLastLobbyBagRes", F.syncBodyCacheFromLobby)
    local helmetRes = F.getDesiredWear("helmetRes", "helmetRes", "AddOutfitLastLobbyHelmetRes", F.syncBodyCacheFromLobby)
    ok = (0 < (tonumber(bagRes) or 0) or 0 < (tonumber(helmetRes) or 0)) and F.matchApplyEquipmentSkin(char, bagRes, helmetRes) or ok
    return ok or #entries == 0
  end
  
  function F.matchApplyHat(char)
    local hatRes = tonumber(F.getDesiredHat())
    if not hatRes or hatRes <= 0 then
      return true
    end
    char = char or F.getLocalChar()
    if not char then
      return false
    end
    local comp = F.getAvatarComp2(char)
    if not comp then
      return false
    end
    local slotID = F.CUST_SLOT.HatEquipemtSlot
    local ok = false
    pcall(function()
      local net = comp.NetAvatarData
      if not net then
        return
      end
      local applyData = net.SlotSyncData
      if not applyData or not slua.isValid(applyData) then
        return
      end
      local found = false
      for i = 0, applyData:Num() - 1 do
        local equipment = applyData:Get(i)
        if equipment and equipment.SlotID == slotID then
          found = true
          local cur = tonumber(equipment.ItemId) or tonumber(equipment.ItemID) or 0
          if cur ~= hatRes then
            F.ensureSkinDownload(hatRes)
            equipment.ItemId = hatRes
            if equipment.ItemID ~= nil then
              equipment.ItemID = hatRes
            end
            if equipment.FakeItemID ~= nil then
              equipment.FakeItemID = hatRes
            end
            applyData:Set(i, equipment)
          end
          ok = true
          break
        end
      end
      if not found then
        F.ensureSkinDownload(hatRes)
        local ESyncOperation = import("ESyncOperation")
        local entry = import("AvatarSyncData")()
        entry.SlotID = slotID
        entry.ItemId = hatRes
        entry.ItemID = hatRes
        entry.FakeItemID = hatRes
        entry.OperationType = ESyncOperation.PutOn
        applyData:Add(entry)
        ok = true
      end
    end)
    return ok
  end
  
  local _avatarItemsRegistered = false
  
  function F.getDesiredWeaponSkins()
    if PERF.desiredSkins then
      return PERF.desiredSkins
    end
    F.syncWeaponCacheFromLobby()
    local out, seen = {}, {}
    
    local function add(res)
      res = tonumber(res)
      if res and 0 < res and not seen[res] then
        seen[res] = true
        out[#out + 1] = res
      end
    end
    
    for wid, w in pairs(F.cache().weapons) do
      if wid ~= MELEE_ID and w.resID then
        add(w.resID)
      end
    end
    if MATCH_CONFIG.weaponSkins then
      for _, res in pairs(MATCH_CONFIG.weaponSkins) do
        add(res)
      end
    end
    PERF.desiredSkins = out
    return out
  end
  
  function F._cacheSkinTarget(weaponResID, skin)
    if skin and 0 < skin then
      PERF.skinTarget[weaponResID] = skin
    else
      PERF.skinTarget[weaponResID] = 0
    end
    return skin
  end
  
  local GUN_MASTER_SYN_SLOT = 7
  
  function F.findSkinSlotInSynData(weapon)
    if not slua.isValid(weapon) then
      return GUN_MASTER_SYN_SLOT, 0
    end
    local arr = weapon.synData
    if not arr or not slua.isValid(arr) then
      return GUN_MASTER_SYN_SLOT, 0
    end
    local count = 0
    pcall(function()
      count = arr:Num()
    end)
    for i = 0, math.min(count - 1, 15) do
      local ok2, att = pcall(function()
        return arr:Get(i)
      end)
      if ok2 and att then
        local ok3, defRef = pcall(slua.IndexReference, att, "defineID")
        if ok3 and defRef then
          do
            local tid = 0
            pcall(function()
              tid = tonumber(defRef.TypeSpecificID) or 0
            end)
            if 1000000 <= tid then
              return i, tid
            end
          end
        end
      end
    end
    return GUN_MASTER_SYN_SLOT, 0
  end
  
  function F.resolveWeaponTypeID(weaponResID)
    weaponResID = tonumber(weaponResID) or 0
    if weaponResID <= 0 then
      return 0
    end
    local found = 0
    pcall(function()
      local wc = CDataTable.GetTableData("WeaponConfig", weaponResID)
      if wc then
        found = tonumber(wc.WeaponID or wc.WeaponId or wc.weaponID or 0)
      end
    end)
    if 0 < found then
      return found
    end
    pcall(function()
      local ic = CDataTable.GetTableData("Item", weaponResID)
      if ic then
        found = tonumber(ic.WeaponID or ic.weaponId or 0)
      end
    end)
    return 0 < found and found or weaponResID
  end
  
  function F.findTargetSkinForWeaponRes(weaponResID)
    weaponResID = tonumber(weaponResID) or 0
    if weaponResID <= 0 then
      return nil
    end
    local cached = PERF.skinTarget[weaponResID]
    if cached ~= nil then
      if cached == 0 then
      end
      return cached
    end
    local memSkin = F.getMatchWeaponSkin(weaponResID)
    if memSkin then
      return F._cacheSkinTarget(weaponResID, memSkin)
    end
    local typeID = F.resolveWeaponTypeID(weaponResID)
    if 0 < typeID and typeID ~= weaponResID then
      memSkin = F.getMatchWeaponSkin(typeID)
      if memSkin then
        return F._cacheSkinTarget(weaponResID, memSkin)
      end
    end
    if MATCH_CONFIG.weaponSkins and MATCH_CONFIG.weaponSkins[weaponResID] then
      local fixed = tonumber(MATCH_CONFIG.weaponSkins[weaponResID])
      if fixed and 0 < fixed then
        return F._cacheSkinTarget(weaponResID, fixed)
      end
    end
    for _, skinRes in ipairs(F.getDesiredWeaponSkins()) do
      local wid = F.weaponIdFromSkin(skinRes)
      if wid and tonumber(wid) == weaponResID then
        return F._cacheSkinTarget(weaponResID, skinRes)
      end
    end
    local typeID = F.resolveWeaponTypeID(weaponResID)
    if 0 < typeID and typeID ~= weaponResID then
      if MATCH_CONFIG.weaponSkins and MATCH_CONFIG.weaponSkins[typeID] then
        local fixed = tonumber(MATCH_CONFIG.weaponSkins[typeID])
        if fixed and 0 < fixed then
          return F._cacheSkinTarget(weaponResID, fixed)
        end
      end
      for _, skinRes in ipairs(F.getDesiredWeaponSkins()) do
        local wid = F.weaponIdFromSkin(skinRes)
        if wid and tonumber(wid) == typeID then
          return F._cacheSkinTarget(weaponResID, skinRes)
        end
      end
    end
    local avatarMatch
    pcall(function()
      local AU = import("AvatarUtils")
      local weaponBase = AU.GetWeaponAvatarParentID(AU.GetBPIDByResID(weaponResID), false)
      if not weaponBase or weaponBase <= 0 then
        return
      end
      for _, skinRes in ipairs(F.getDesiredWeaponSkins()) do
        local skinBase = AU.GetWeaponAvatarParentID(AU.GetBPIDByResID(skinRes), false)
        if skinBase and 0 < skinBase and skinBase == weaponBase then
          avatarMatch = skinRes
          return
        end
      end
    end)
    if avatarMatch then
      return F._cacheSkinTarget(weaponResID, avatarMatch)
    end
    local c = F.cfg(weaponResID)
    local st = F.subType(c)
    if st and GUN_SUB[st] and MATCH_CONFIG.weaponSkins then
      for _, skinRes in pairs(MATCH_CONFIG.weaponSkins) do
        local skinWid = F.weaponIdFromSkin(skinRes)
        if skinWid then
          local sc = F.cfg(tonumber(skinWid))
          if sc and F.subType(sc) == st then
            return F._cacheSkinTarget(weaponResID, skinRes)
          end
        end
        local sc = F.cfg(skinRes)
        if sc and GUN_SUB[F.subType(sc)] and F.subType(sc) == st then
          return F._cacheSkinTarget(weaponResID, skinRes)
        end
      end
    end
    PERF.skinTarget[weaponResID] = 0
    return nil
  end
  
  function F.getSynMasterSkinID(weapon)
    if not slua.isValid(weapon) then
      return 0
    end
    local id = 0
    pcall(function()
      local slot, tid = F.findSkinSlotInSynData(weapon)
      id = tid
      if id == 0 then
        local arr = weapon.synData
        if not arr or not slua.isValid(arr) then
          return
        end
        local att = arr:Get(GUN_MASTER_SYN_SLOT)
        if not att then
          return
        end
        id = slua.IndexReference(att, "defineID").TypeSpecificID or 0
      end
    end)
    return id
  end
  
  _G.AddOutfitSkinIdMappings = _G.AddOutfitSkinIdMappings or {}
  _G.AddOutfitLastAppliedSkin = _G.AddOutfitLastAppliedSkin or {}
  
  function F.buildSkinMappings()
    if not PERF.mappingsDirty then
      return
    end
    F.syncWeaponCacheFromLobby()
    PERF.mappingsDirty = false
    local m = _G.AddOutfitSkinIdMappings
    for k in pairs(m) do
      m[k] = nil
    end
    for wid, w in pairs(F.cache().weapons) do
      wid = tonumber(wid)
      if wid and w.resID and w.resID > 0 then
        m[wid] = {
          tonumber(w.resID)
        }
      end
    end
    if MATCH_CONFIG.weaponSkins then
      for weaponKey, skinRes in pairs(MATCH_CONFIG.weaponSkins) do
        weaponKey = tonumber(weaponKey)
        skinRes = tonumber(skinRes)
        if weaponKey and skinRes and 0 < skinRes and not m[weaponKey] then
          m[weaponKey] = {skinRes}
        end
      end
    end
  end
  
  function F.get_skin_id(currentGunId, maxIt)
    currentGunId = tonumber(currentGunId) or 0
    maxIt = tonumber(maxIt) or 0
    if currentGunId <= 0 and maxIt <= 0 then
      return 0
    end
    F.buildSkinMappings()
    if 0 < maxIt then
      local fromMem = F.getMatchWeaponSkin(maxIt)
      if fromMem then
        return fromMem
      end
    end
    local fromMem2 = F.getMatchWeaponSkin(F.resolveWeaponTypeID(currentGunId))
    if fromMem2 then
      return fromMem2
    end
    local m = _G.AddOutfitSkinIdMappings
    if 0 < maxIt and m[maxIt] and m[maxIt][1] then
      return tonumber(m[maxIt][1])
    end
    local list = m[currentGunId]
    if list and list[1] then
      return tonumber(list[1])
    end
    local typeId = F.resolveWeaponTypeID(currentGunId)
    if 0 < typeId and m[typeId] and m[typeId][1] then
      return tonumber(m[typeId][1])
    end
    local target = F.findTargetSkinForWeaponRes(0 < maxIt and maxIt or currentGunId)
    if target then
      return target
    end
    return currentGunId
  end
  
  function F.applySkinToWeaponRef(CurWeapon)
    if not _G.LexusConfig.ModSkin then
      return false
    end
    if not slua.isValid(CurWeapon) then
      return false
    end
    local AttachmentArray = CurWeapon.synData
    if not AttachmentArray or not slua.isValid(AttachmentArray) then
      return false
    end
    local AttachmentData = AttachmentArray:Get(GUN_MASTER_SYN_SLOT)
    if not AttachmentData then
      return false
    end
    local current_gunid = 0
    pcall(function()
      current_gunid = slua.IndexReference(AttachmentData, "defineID").TypeSpecificID or 0
    end)
    if not current_gunid or current_gunid <= 0 then
      return false
    end
    local MaxIt = 0
    pcall(function()
      if CurWeapon.GetWeaponID then
        MaxIt = CurWeapon:GetWeaponID()
      end
      if MaxIt <= 0 then
        MaxIt = CurWeapon:GetItemDefineID().TypeSpecificID
      end
    end)
    MaxIt = tonumber(MaxIt) or 0
    local tmp_id = F.get_skin_id(current_gunid, MaxIt)
    tmp_id = tonumber(tmp_id) or 0
    if tmp_id <= 0 or MaxIt <= 0 then
      return false
    end
    local changedAny = false
    local wac = CurWeapon.WeaponAvatarComponent
    local currentVisualID = 0
    if slua.isValid(wac) then
      currentVisualID = wac.CachedLoadedID or 0
    end
    if currentVisualID ~= tmp_id then
      changedAny = true
      pcall(function()
        local defRef = slua.IndexReference(AttachmentData, "defineID")
        defRef.TypeSpecificID = tmp_id
        local c0 = F.cfg(tmp_id)
        if c0 and c0.ItemType and defRef.Type ~= nil then
          defRef.Type = c0.ItemType
        end
        AttachmentData.operationType = 0
        AttachmentArray:Set(GUN_MASTER_SYN_SLOT, AttachmentData)
      end)
    end
    if _G.LexusConfig.SkinAttachment and 1000000 <= tmp_id then
      local dynamicAttachMap
      pcall(function()
        dynamicAttachMap = F.getDynamicAttachmentSkinMap(tmp_id)
      end)
      local attachSkinConfig = _G.VIP_Attachments and _G.VIP_Attachments[tmp_id] or nil
      local baseAttachMap = _G.BaseAttachToIndex
      if dynamicAttachMap or attachSkinConfig then
        for AttachIdx = 0, 9 do
          if AttachIdx ~= 7 then
            pcall(function()
              local attachData = AttachmentArray:Get(AttachIdx)
              if attachData then
                local defineIDRef = slua.IndexReference(attachData, "defineID")
                if defineIDRef then
                  local attachmentId = defineIDRef.TypeSpecificID
                  if attachmentId and 0 < attachmentId then
                    local baseAttId = attachmentId
                    if 1000000 < baseAttId then
                      local strId = tostring(baseAttId)
                      baseAttId = 9 <= #strId and tonumber(string.sub(strId, 2, 7)) or baseAttId
                    end
                    local targetAttachId = 0
                    if dynamicAttachMap then
                      targetAttachId = dynamicAttachMap[baseAttId] or 0
                    end
                    if (not targetAttachId or targetAttachId <= 0) and attachSkinConfig and baseAttachMap then
                      local mapIndex = baseAttachMap[baseAttId]
                      if mapIndex then
                        targetAttachId = attachSkinConfig[mapIndex] or 0
                      end
                    end
                    if targetAttachId and 0 < targetAttachId and targetAttachId ~= attachmentId then
                      defineIDRef.TypeSpecificID = targetAttachId
                      attachData.defineID = defineIDRef
                      AttachmentArray:Set(AttachIdx, attachData)
                      changedAny = true
                      if slua.isValid(wac) then
                        if wac.ClearMeshPathCacheBySlot then
                          wac:ClearMeshPathCacheBySlot(AttachIdx)
                        end
                        if wac.ClearMeshBySlot then
                          wac:ClearMeshBySlot(AttachIdx, true, true)
                        end
                      end
                    end
                  end
                end
              end
            end)
          end
        end
      end
    end
    if 1000000 < tmp_id and 0 < MaxIt then
      _G.AddOutfitLastAppliedSkin = _G.AddOutfitLastAppliedSkin or {}
      _G.AddOutfitLastAppliedSkin[MaxIt] = tmp_id
    end
    if changedAny then
      pcall(function()
        if slua.isValid(wac) then
          if currentVisualID ~= tmp_id then
            if wac.ClearMeshPathCacheBySlot then
              wac:ClearMeshPathCacheBySlot(0)
            end
            if wac.ClearMeshBySlot then
              wac:ClearMeshBySlot(0, true, true)
            end
          end
          if CurWeapon.DelayHandleAvatarMeshChanged then
            CurWeapon:DelayHandleAvatarMeshChanged()
          end
          if wac.ReloadAllEquippedAvatar then
            wac:ReloadAllEquippedAvatar(1)
          end
        end
      end)
      _G.AddOutfitLastAppliedSkin[MaxIt] = tmp_id
      return true
    end
    return false
  end
  
  function _G.equip_weapon_avatar(uCharacter)
    if not uCharacter or not slua.isValid(uCharacter) then
      return false
    end
    F.buildSkinMappings()
    local WeaponManager = uCharacter:GetWeaponManager()
    if not WeaponManager or not slua.isValid(WeaponManager) then
      return false
    end
    local uWeaponList = WeaponManager:GetAllInventoryWeaponList(false)
    if not uWeaponList or not slua.isValid(uWeaponList) then
      return false
    end
    local appliedAny = false
    for i = 0, uWeaponList:Num() - 1 do
      local CurWeapon = uWeaponList:Get(i)
      if slua.isValid(CurWeapon) and F.applySkinToWeaponRef(CurWeapon) then
        appliedAny = true
      end
    end
    return appliedAny
  end
  
  function F.equipWeaponAvatarSynData(char)
    return _G.equip_weapon_avatar(char)
  end
  
  F.applySkinToWeapon = F.applySkinToWeaponRef
  
  function F.registerWeaponAvatarItems(char)
    local pc = char.GetPlayerControllerSafety and char:GetPlayerControllerSafety()
    if not slua.isValid(pc) then
      return false
    end
    local AU = import("AvatarUtils")
    local BU = import("BackpackUtils")
    local addedCount = 0
    for _, resID in ipairs(F.getDesiredWeaponSkins()) do
      local doneDirect = false
      pcall(function()
        if pc.AddWeaponAvatarItem then
          pc:AddWeaponAvatarItem(tonumber(resID))
          doneDirect = true
          addedCount = addedCount + 1
        end
      end)
      if not doneDirect then
        pcall(function()
          local skinBPID = BU.GetBPIDByResID(tonumber(resID))
          local arr = slua.Array(UEnums.EPropertyClass.Int)
          local parents = AU.GetWeaponAvatarParentIDList(skinBPID, arr, false)
          if parents and parents.Num and parents:Num() > 0 and pc.WeaponAvatarItemList then
            for _, parentID in pairs(parents) do
              pc.WeaponAvatarItemList:Add(parentID, skinBPID)
            end
            addedCount = addedCount + 1
          end
        end)
      end
    end
    if addedCount == 0 then
      return false
    end
    pcall(function()
      if pc.InitWeaponAvatarItems then
        pc:InitWeaponAvatarItems()
      end
    end)
    pcall(function()
      if pc.OnWeaponAvatarUpdate then
        pc:OnWeaponAvatarUpdate()
      end
    end)
    return true
  end
  
  function F.reloadCurrentWeaponAvatar(char)
    pcall(function()
      local weapon = char.GetCurrentWeapon and char:GetCurrentWeapon()
      if not slua.isValid(weapon) then
        return
      end
      local wac = weapon.WeaponAvatarComponent
      if slua.isValid(wac) then
        local ES = import("EWeaponAttachmentSocketType")
        pcall(function()
          wac:ClearMeshPathCacheBySlot(ES.MasterGun)
        end)
        pcall(function()
          wac:ClearMeshBySlot(ES.MasterGun, true, true)
        end)
      end
      if weapon.DelayHandleAvatarMeshChanged then
        weapon:DelayHandleAvatarMeshChanged()
      elseif slua.isValid(wac) and wac.ReloadAllEquippedAvatar then
        local ESlotDescDiff = import("ESlotDescDiff")
        wac:ReloadAllEquippedAvatar(ESlotDescDiff.MeshDiff)
      end
    end)
  end
  
  local _weaponDiagDone = false
  local _weaponApplied = false
  local _lastWeaponResID = 0
  local _weaponSpawnHooked = false
  
  function F.onWeaponLuaInit(_, _, weapon)
    if not _G.LexusConfig.ModSkin then
      return
    end
    if not weapon or not slua.isValid(weapon) then
      return
    end
    local char = F.getLocalChar()
    if not char then
      return
    end
    local owner
    pcall(function()
      if weapon.GetOwnerPawn then
        owner = weapon:GetOwnerPawn()
      end
    end)
    if not slua.isValid(owner) or owner ~= char then
      return
    end
    pcall(function()
      char:AddGameTimer(0.15, false, function()
        local c = F.getLocalChar()
        if c and slua.isValid(weapon) then
          F.applySkinToWeapon(weapon)
          _weaponApplied = false
        end
      end)
    end)
  end
  
  function F.hookWeaponSpawn()
    if _weaponSpawnHooked then
      return
    end
    pcall(function()
      if EventSystem and EventSystem.registEvent and EVENTTYPE_PLAYEREVENT_WEAPON and EVENTID_PLAYEREVENT_WEAPON_LUA_INIT then
        EventSystem:registEvent(EVENTTYPE_PLAYEREVENT_WEAPON, EVENTID_PLAYEREVENT_WEAPON_LUA_INIT, onWeaponLuaInit)
        _weaponSpawnHooked = true
      end
    end)
  end
  
  function F.matchApplyWeaponSkin(char)
    if not _avatarItemsRegistered then
      _avatarItemsRegistered = F.registerWeaponAvatarItems(char)
    end
    local curWeapon = char.GetCurrentWeapon and char:GetCurrentWeapon()
    if not slua.isValid(curWeapon) then
      return false
    end
    local currentVisualID = 0
    pcall(function()
      local wac = curWeapon.WeaponAvatarComponent
      if slua.isValid(wac) then
        currentVisualID = wac.CachedLoadedID or 0
      end
    end)
    local curWeaponResID = 0
    pcall(function()
      curWeaponResID = curWeapon:GetItemDefineID().TypeSpecificID
    end)
    local targetSkin = F.findTargetSkinForWeaponRes(curWeaponResID) or curWeaponResID
    local isVisualMatched = false
    if 0 < currentVisualID and currentVisualID == targetSkin then
      isVisualMatched = true
    end
    if not _G.SmartWeaponWatcherActive then
      _G.SmartWeaponWatcherActive = true
      pcall(function()
        local ticker = require("common.time_ticker")
        if ticker and ticker.AddTimerLoop then
          ticker.AddTimerLoop(0, function()
            if not _G.LexusConfig.ModSkin then
              return
            end
            if _G.AddOutfit and not _G.AddOutfit.isInRealMatch() then
              return
            end
            local pController = slua_GameFrontendHUD and slua_GameFrontendHUD:GetPlayerController()
            if not pController or not slua.isValid(pController) then
              return
            end
            local pChar = pController:GetPlayerCharacterSafety()
            if not pChar or not slua.isValid(pChar) then
              return
            end
            local WeaponManager = pChar:GetWeaponManager()
            if not WeaponManager or not slua.isValid(WeaponManager) then
              return
            end
            local uWeaponList = WeaponManager:GetAllInventoryWeaponList(false)
            if not uWeaponList or not slua.isValid(uWeaponList) then
              return
            end
            local count = uWeaponList:Num()
            for i = 0, count - 1 do
              local wep = uWeaponList:Get(i)
              if slua.isValid(wep) then
                do
                  local synSkinID = F.getSynMasterSkinID(wep)
                  local baseID = 0
                  pcall(function()
                    baseID = wep:GetItemDefineID().TypeSpecificID
                  end)
                  local tSkin = F.findTargetSkinForWeaponRes(baseID) or baseID
                  if (synSkinID ~= tSkin or _G.LexusConfig.SkinAttachment) and _G.AddOutfit and _G.AddOutfit.applySkinToWeapon then
                    _G.AddOutfit.applySkinToWeapon(wep)
                  end
                end
              end
            end
          end, -1, 0.4)
        end
      end)
    end
    if isVisualMatched and not _G.LexusConfig.SkinAttachment then
      _weaponApplied = true
      return true
    end
    F.buildSkinMappings()
    local okSyn = F.applySkinToWeapon(curWeapon)
    return okSyn
  end
  
  local _matchTimer
  local _matchWearDone = false
  
  function F.startMatchWatcher(char)
    if _matchTimer or PERF.matchActive then
      return
    end
    PERF.matchActive = true
    local skipWear = PERF.wearDoneThisMatch
    _matchWearDone = skipWear
    _avatarItemsRegistered = false
    _weaponDiagDone = false
    _weaponApplied = false
    _lastWeaponResID = 0
    local elapsed = 0
    _matchTimer = char:AddGameTimer(MATCH_TICK_SEC, true, function()
      if not _G.LexusConfig.ModSkin then
        return
      end
      elapsed = elapsed + MATCH_TICK_SEC
      local cur = F.getLocalChar()
      if not cur or not slua.isValid(cur) then
        return
      end
      if not _matchWearDone then
        _matchWearDone = F.matchApplyAllSlots(cur)
      end
      F.matchApplyHat(cur)
      F.matchApplyFaceWear(cur)
      if not _weaponApplied then
        F.matchApplyWeaponSkin(cur)
      end
      if F.isCharacterAirborne(cur) then
        F.applyAirborneSlots(cur, true)
      end
      if _matchWearDone and _weaponApplied or elapsed >= MATCH_MAX_SEC then
        if _matchWearDone then
          PERF.wearDoneThisMatch = true
        end
        if _matchTimer and cur.RemoveGameTimer then
          pcall(function()
            cur:RemoveGameTimer(_matchTimer)
          end)
        end
        _matchTimer = nil
        PERF.matchActive = false
      end
    end)
  end
  
  function F.stopMatchWatcher()
    if _matchTimer then
      pcall(function()
        local char = F.getLocalChar()
        if char and char.RemoveGameTimer then
          char:RemoveGameTimer(_matchTimer)
        end
      end)
      _matchTimer = nil
    end
    PERF.matchActive = false
    PERF.wearDoneThisMatch = false
    _matchWearDone = false
    _avatarItemsRegistered = false
    _weaponApplied = false
    _weaponDiagDone = false
    _lastWeaponResID = 0
  end
  
  function F.hookAirborneCache()
    if _G.AddOutfitAirborneHooked then
      return
    end
    _G.AddOutfitAirborneHooked = true
    pcall(function()
      if not EventSystem or not EventSystem.registEvent then
        return
      end
      if EVENTTYPE_WARDROBE and EVENTID_WARDROBE_UPDATE_ITEM_LIST then
        EventSystem:registEvent(EVENTTYPE_WARDROBE, EVENTID_WARDROBE_UPDATE_ITEM_LIST, function()
          F.syncAirborneCacheFromLobby()
        end)
      end
    end)
  end
  
  function F.hookPutOnRsp()
    pcall(function()
      local wl = require("client.slua.logic.wardrobe.logic_wardrobe_new")
      local o = wl.on_puton_rsp
      
      function wl:on_puton_rsp(res, item, olditem, index, extra)
        o(self, res, item, olditem, index, extra)
        if not item or not item.instid then
          return
        end
        local resID = tonumber(item.res_id)
        local insID = tonumber(item.instid)
        if not resID or not insID then
          return
        end
        local c = F.cfg(resID)
        local st = F.subType(c)
        if st == OUTFIT_SUB then
          F.saveEquip(resID, insID)
        elseif st == HAT_SUB or FACE_SUBS[st] or BODY_SUBS[st] or HELMET_SUBS[st] or st == PARACHUTE_SUB or F.isGlideRes(resID) or st == GLOVES_SUB then
          F.saveEquip(resID, insID)
        elseif F.isParachuteRes(resID) or F.isGlideRes(resID) then
          F.saveEquip(resID, insID)
        elseif HEAD_SUBS[st] then
          F.saveEquip(resID, insID)
        elseif GUN_SUB[st] then
          local wid = F.weaponIdFromSkin(resID)
          if wid then
            F.cacheWeaponSkinFromIns(wid, insID)
          end
        elseif st == MELEE_ID then
          F.cacheWeaponSkinFromIns(MELEE_ID, insID)
        elseif F.isInjectedIns(insID) then
          F.saveEquip(resID, insID)
        end
      end
    end)
  end
  
  function F.hookLobbyWeaponCache()
    if _G.AddOutfitLobbyWeaponCacheHooked then
      return
    end
    _G.AddOutfitLobbyWeaponCacheHooked = true
    pcall(function()
      local Arm = require("client.logic.armory.logic_armory")
      local oRsp = Arm.install_weapon_skin_rsp
      
      function Arm.install_weapon_skin_rsp(client_data, errorCode, weapon_id, instanceID)
        oRsp(client_data, errorCode, weapon_id, instanceID)
        if (errorCode == 0 or errorCode == NET_OK) and F.isWeaponSkinIns(instanceID) then
          F.cacheWeaponSkinFromIns(weapon_id, instanceID)
        end
      end
      
      local oH = Arm.HandleWeaponSkinChange
      
      function Arm.HandleWeaponSkinChange(client_data, weapon_id, instanceID)
        oH(client_data, weapon_id, instanceID)
        if F.isWeaponSkinIns(instanceID) then
          F.cacheWeaponSkinFromIns(weapon_id, instanceID)
        end
      end
    end)
    pcall(function()
      local wgl = require("client.slua.logic.wardrobe.logic_wardrobe_gun")
      local o = wgl.on_put_on_weapon_wear_rsp
      
      function wgl:on_put_on_weapon_wear_rsp(client_data, res, weapon_id, new_skin_id, extra_weapon_list)
        o(self, client_data, res, weapon_id, new_skin_id, extra_weapon_list)
        if res == 0 or res == NET_OK then
          F.cacheWeaponSkinFromIns(weapon_id, new_skin_id)
        end
      end
    end)
    pcall(function()
      if not EventSystem or not EventSystem.registEvent then
        return
      end
      if EVENTTYPE_WARDROBE and EVENTID_WARDROBE_UPDATE_CURRENT_PUT_ON_GUN then
        EventSystem:registEvent(EVENTTYPE_WARDROBE, EVENTID_WARDROBE_UPDATE_CURRENT_PUT_ON_GUN, function(_, _, resOrFlag, weapon_id)
          weapon_id = tonumber(weapon_id)
          if weapon_id and 0 < weapon_id then
            pcall(function()
              local wgl = require("client.slua.logic.wardrobe.logic_wardrobe_gun")
              local insID = tonumber(wgl:GetSkinIdByWeaponID(weapon_id)) or 0
              if 0 < insID then
                F.cacheWeaponSkinFromIns(weapon_id, insID)
              end
            end)
          elseif tonumber(resOrFlag) and tonumber(resOrFlag) > 100000 then
            pcall(function()
              local wid = F.weaponIdFromSkin(resOrFlag)
              if wid then
                local wd = require("client.slua.logic.wardrobe.wardrobe_data")
                local ins = wd.GetWardrobeInsIdByResId and wd:GetWardrobeInsIdByResId(resOrFlag)
                if ins and 0 < ins then
                  F.cacheWeaponSkinFromIns(wid, ins)
                end
              end
            end)
          end
        end)
      end
    end)
    pcall(function()
      local WRH = require("client.network.Protocol.WardRobeHandler")
      local oHeadReq = WRH.send_depot_set_head_show_req
      
      function WRH.send_depot_set_head_show_req(insID)
        insID = tonumber(insID) or 0
        if 0 < insID and F.isInjectedIns(insID) then
          local wd = require("client.slua.logic.wardrobe.wardrobe_data")
          local d = wd:GetHallDepotItemDataByInsID(insID)
          if d and d.resID then
            F.saveEquip(tonumber(d.resID), insID)
          end
          local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
          fbd:SetHeadShow(insID)
          WRH.on_depot_set_head_show_rsp(NET_OK, insID)
          return
        end
        return oHeadReq(insID)
      end
      
      local oHead = WRH.on_depot_set_head_show_rsp
      
      function WRH.on_depot_set_head_show_rsp(err_code, id)
        oHead(err_code, id)
        if err_code ~= 0 and err_code ~= NET_OK then
          return
        end
        id = tonumber(id) or 0
        if id <= 0 then
          return
        end
        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
        local d = wd:GetHallDepotItemDataByInsID(id)
        if d and d.resID then
          local st = tonumber(d.itemSubType or F.subType(F.cfg(d.resID)))
          if st == HAT_SUB or HELMET_SUBS[st] then
            F.saveEquip(tonumber(d.resID), id)
          end
        end
      end
    end)
  end
  
  function F.hookWardrobePutOnReq()
    pcall(function()
      local wl = require("client.slua.logic.wardrobe.logic_wardrobe_new")
      if wl._AddOutfitPutOnReqHooked then
        return
      end
      wl._AddOutfitPutOnReqHooked = true
      local oReq = wl.wardrobe_puton_req
      
      function wl:wardrobe_puton_req(insID, extra)
        insID = tonumber(insID)
        F.ensureDepotItemValid(insID)
        if F.tryLocalWearByIns(insID) then
          return
        end
        return oReq(self, insID, extra)
      end
      
      if not wl._AddOutfitPutOnDataHooked then
        wl._AddOutfitPutOnDataHooked = true
        local oData = wl.wardrobe_puton_data_req
        
        function wl:wardrobe_puton_data_req(itemData)
          if itemData then
            local insID = tonumber(itemData.ins_id or itemData.insID)
            local resID = tonumber(itemData.res_id or itemData.resID)
            F.clearItemExpire(itemData, insID, resID)
            F.ensureDepotItemValid(insID, resID)
          end
          return oData(self, itemData)
        end
      end
    end)
  end
  
  local _bootstrapNotified = false
  
  function F.bootstrapMatch(char)
    char = char or F.getLocalChar()
    if not char or not slua.isValid(char) then
      return false
    end
    if PERF.matchActive then
      return true
    end
    local now = os.clock()
    if now - PERF.lastBootstrapAt < BOOTSTRAP_COOLDOWN then
      return false
    end
    PERF.lastBootstrapAt = now
    F.syncWeaponCacheFromLobby(true)
    F.applyPersistSlotsToCache()
    F.cleanArmoryPollution()
    F.syncGlobalWearSkins()
    F.syncAirborneToDataMgr()
    pcall(function()
      F.applyAirborneSlots(char, F.isCharacterAirborne(char))
    end)
    F.syncVehicleCacheFromDataMgr()
    F.syncVehicleSlotsToDataMgr()
    pcall(function()
      F.applyVehicleSkinsToPC(F.getPC())
    end)
    F.startVehicleSkinTicker()
    pcall(function()
      local v = F.getMatchVehicle()
      if slua.isValid(v) then
        F.autoApplyVehicleSkinOnEnter(v)
      end
    end)
    _weaponApplied = false
    _weaponDiagDone = false
    _matchApplied = false
    if not _bootstrapNotified then
      _bootstrapNotified = true
    end
    F.startMatchWatcher(char)
    return true
  end
  
  function F.hookMatchAvatar()
    pcall(function()
      local CAC = require("GameLua.Mod.Library.GamePlay.Avatar.Component.CharacterAvatarComponent")
      local o = CAC.OnAvatarAllMeshLoadedLua
      
      function CAC:OnAvatarAllMeshLoadedLua()
        o(self)
        pcall(function()
          if self.IsLobbyActor and self:IsLobbyActor() then
            return
          end
          local isSelf = self.IsSelf and self:IsSelf()
          if not isSelf then
            return
          end
          if PERF.wearDoneThisMatch or PERF.matchActive then
            return
          end
          local char = F.getLocalChar()
          if char and char.AddGameTimer then
            char:AddGameTimer(0.5, false, function()
              F.bootstrapMatch(char)
            end)
          end
        end)
      end
    end)
    pcall(function()
      local WAC = require("GameLua.Mod.Library.GamePlay.Avatar.Component.WeaponAvatarComponent")
      local oLoad = WAC.OnWeaponAvatarLoadedLua
      
      function WAC:OnWeaponAvatarLoadedLua(slotID, definedID)
        oLoad(self, slotID, definedID)
        pcall(function()
          if self.IsLobbyActor and self:IsLobbyActor() then
            return
          end
          local isSelf = self.IsSelf and self:IsSelf()
          if not isSelf then
            return
          end
          local char = F.getLocalChar()
          if not char then
            return
          end
          _weaponApplied = false
          if not PERF.matchActive then
            F.bootstrapMatch(char)
          elseif char.AddGameTimer then
            char:AddGameTimer(0.25, false, function()
              local c = F.getLocalChar()
              if c then
                F.matchApplyWeaponSkin(c)
              end
            end)
          end
        end)
      end
    end)
  end
  
  function F.hookVehicleInfoInit()
    pcall(function()
      if DataMgr._AddOutfitVehInfoHooked then
        return
      end
      DataMgr._AddOutfitVehInfoHooked = true
      local orig = DataMgr.InitVehicleInfo
      
      function DataMgr.InitVehicleInfo(vehicle_info, vst_skin)
        vehicle_info = F.mergeInjectedIntoVehicleSlotList(vehicle_info)
        orig(vehicle_info, vst_skin)
        F.later(0.15, function()
          F.reapplyVehicleSlotsFromConfig()
          F.reapplyHallThemeFromConfig()
          LOBBY.reapplyDone = false
          LOBBY.reapplyScheduled = false
          F.scheduleLobbyReapplyOnce()
        end)
      end
    end)
  end
  
  function F.hookVehicleSkinDataInit()
    pcall(function()
      if DataMgr._AddOutfitVehSkinDataHooked then
        return
      end
      DataMgr._AddOutfitVehSkinDataHooked = true
      local origInit = DataMgr.InitVehicleSkinData
      
      function DataMgr.InitVehicleSkinData(data)
        data = F.mergeInjectedVehicleSkinTable(data)
        origInit(data)
        F.later(0.1, function()
          F.equipVehicleTypesFromConfig(PERSIST.configVehicleSlots)
        end)
      end
      
      local origUpd = DataMgr.UpdateVehicleSkin
      
      function DataMgr.UpdateVehicleSkin(itemSubType, putOnId)
        origUpd(itemSubType, putOnId)
        if not _G.AddOutfitApplyingConfig and F.isInjectedIns(putOnId) then
          F.setLobbyVehicleManual(itemSubType, R.insToRes[putOnId], putOnId)
        end
      end
    end)
    pcall(function()
      local HallThemeUtils = require("client.logic.lobby.hall_theme_utils")
      if HallThemeUtils._AddOutfitLobbyVehHooked then
        return
      end
      HallThemeUtils._AddOutfitLobbyVehHooked = true
      local orig = HallThemeUtils.ProcPutOnVehicle
      
      function HallThemeUtils.ProcPutOnVehicle(putOnItem, bShowVehicle)
        orig(putOnItem, bShowVehicle)
        if not _G.AddOutfitApplyingConfig and putOnItem then
          local ins = tonumber(putOnItem.instid)
          local res = tonumber(putOnItem.res_id)
          if ins and F.isInjectedIns(ins) then
            F.setLobbyVehicleManual(F.vehicleSubType(res or R.insToRes[ins]), res or R.insToRes[ins], ins)
          end
        end
      end
    end)
  end
  
  function F.hookHallTheme()
    pcall(function()
      local HT = require("client.logic.lobby.hall_theme_utils")
      if HT._AddOutfitHallThemeHooked then
        return
      end
      HT._AddOutfitHallThemeHooked = true
      local orig = HT.ProcPutOnHallTheme
      
      function HT.ProcPutOnHallTheme(putOnItem, putOffItem)
        orig(putOnItem, putOffItem)
        if not _G.AddOutfitApplyingTheme and putOnItem then
          local ins = tonumber(putOnItem.instid)
          local res = tonumber(putOnItem.res_id)
          if ins and F.isInjectedIns(ins) then
            F.setHallThemeManual(res or R.insToRes[ins], ins)
          end
        end
      end
    end)
  end
  
  function F.hookGarageTheme()
    pcall(function()
      local TeamupHandler = require("client.network.Protocol.TeamupHandler")
      local ModuleManager = require("client.module_framework.ModuleManager")
      if not TeamupHandler then
        return
      end
      local o_send_update = TeamupHandler.send_update_car_main_page_slot_req
      if o_send_update and not TeamupHandler._AddOutfitGarageUpdateHooked then
        TeamupHandler._AddOutfitGarageUpdateHooked = true
        
        function TeamupHandler.send_update_car_main_page_slot_req(slot_id, item_inst_id)
          if F.isInRealMatch() then
            return o_send_update(slot_id, item_inst_id)
          end
          if F.isInjectedIns(tonumber(item_inst_id)) then
            local resID = R.insToRes[tonumber(item_inst_id)]
            local GarageThemeSystem = ModuleManager.GetModule(ModuleManager.LobbyModuleConfig.GarageThemeSystem)
            if not GarageThemeSystem then
              return
            end
            GarageThemeSystem.GarageVehicleInfo[slot_id] = {
              inst_id = tonumber(item_inst_id),
              res_id = resID
            }
            for k, v in pairs(GarageThemeSystem.GarageVehicleInfo) do
              if k ~= slot_id and v.inst_id == tonumber(item_inst_id) then
                GarageThemeSystem.GarageVehicleInfo[k] = nil
              end
            end
            pcall(function()
              GarageThemeSystem:ReportSpecialEffectTlog()
            end)
            if EventSystem and EVENTTYPE_LOBBY_THEME and EVENTID_GARAGE_VEHICLE_DATA_CHANGE then
              EventSystem:postEvent(EVENTTYPE_LOBBY_THEME, EVENTID_GARAGE_VEHICLE_DATA_CHANGE)
            end
            local itemCfg = F.cfg(resID)
            if itemCfg and DataMgr and DataMgr.UpdateVehicleSkin then
              local subType = itemCfg.ItemSubType or itemCfg.itemSubType
              DataMgr.UpdateVehicleSkin(subType, tonumber(item_inst_id))
            end
            if DataMgr then
              DataMgr.vst_skin = tonumber(item_inst_id)
            end
            pcall(function()
              local HallThemeUtils = require("client.logic.lobby.hall_theme_utils")
              if HallThemeUtils then
                if HallThemeUtils.UpdateThemeVehicleShow then
                  HallThemeUtils.UpdateThemeVehicleShow()
                end
                if HallThemeUtils.ShowThemeVehicle then
                  HallThemeUtils.ShowThemeVehicle()
                end
              end
            end)
            return
          end
          return o_send_update(slot_id, item_inst_id)
        end
      end
      local o_send_batch = TeamupHandler.send_batch_put_on_sportscar_req
      if o_send_batch and not TeamupHandler._AddOutfitGarageBatchHooked then
        TeamupHandler._AddOutfitGarageBatchHooked = true
        
        function TeamupHandler.send_batch_put_on_sportscar_req(instid_list)
          if F.isInRealMatch() then
            return o_send_batch(instid_list)
          end
          if type(instid_list) ~= "table" then
            return o_send_batch(instid_list)
          end
          local hasInjected = false
          for slot_id, item_inst_id in pairs(instid_list) do
            if F.isInjectedIns(tonumber(item_inst_id)) then
              hasInjected = true
              break
            end
          end
          if not hasInjected then
            return o_send_batch(instid_list)
          end
          local GarageThemeSystem = ModuleManager.GetModule(ModuleManager.LobbyModuleConfig.GarageThemeSystem)
          if not GarageThemeSystem then
            return
          end
          for slot_id, item_inst_id in pairs(instid_list) do
            local insID = tonumber(item_inst_id)
            if F.isInjectedIns(insID) then
              local resID = R.insToRes[insID]
              if insID ~= 0 and resID then
                GarageThemeSystem.GarageVehicleInfo[slot_id] = {inst_id = insID, res_id = resID}
              else
                GarageThemeSystem.GarageVehicleInfo[slot_id] = nil
              end
            end
          end
          pcall(function()
            GarageThemeSystem:ReportSpecialEffectTlog()
          end)
          if EventSystem and EVENTTYPE_LOBBY_THEME and EVENTID_GARAGE_VEHICLE_DATA_CHANGE then
            EventSystem:postEvent(EVENTTYPE_LOBBY_THEME, EVENTID_GARAGE_VEHICLE_DATA_CHANGE)
          end
          local nonInjected = {}
          for slot_id, item_inst_id in pairs(instid_list) do
            if not F.isInjectedIns(tonumber(item_inst_id)) then
              nonInjected[slot_id] = item_inst_id
            end
          end
          if next(nonInjected) then
            return o_send_batch(nonInjected)
          end
        end
      end
    end)
  end
  
  function F.hookEnterGame()
    if _G.AddOutfitEnterGameHooked then
      return
    end
    _G.AddOutfitEnterGameHooked = true
    pcall(function()
      if EventSystem and EventSystem.registEvent and EVENTTYPE_LOBBY and EVENTID_ENTER_GAME_BEGIN then
        EventSystem:registEvent(EVENTTYPE_LOBBY, EVENTID_ENTER_GAME_BEGIN, function()
          F.perfInvalidateLobby()
          F.syncWeaponCacheFromLobby(true)
          F.reapplyVehicleSlotsFromConfig(true)
          F.reapplyHallThemeFromConfig(true)
          pcall(F.applyVehicleSkinsToPC)
          F.stopMatchWatcher()
          _bootstrapNotified = false
        end)
      end
    end)
  end
  
  function F.afterInjectApply(firstTime)
    F.mergeInjectedArmorySkins()
    F.cleanArmoryPollution()
    if firstTime then
      F.refreshWardrobeOnce()
      F.persistApplyLoaded()
      F.hookGarageTheme()
      F.syncLobbyVehicleResFromIns()
      F.reapplyVehicleSlotsFromConfig(true)
      F.reapplyHallThemeFromConfig(true)
      F.reapplyWeaponsFromConfig()
      F.scheduleLobbyReapplyOnce()
    else
      F.reapplyWeaponsFromConfig()
    end
  end
  
  function F.applyModSkinNow()
    if not _G.LexusConfig or not _G.LexusConfig.ModSkin then
      return false
    end
    
    local function finish()
      pcall(function()
        F.mergeInjectedArmorySkins()
      end)
      pcall(function()
        F.cleanArmoryPollution()
      end)
      pcall(function()
        F.refreshWardrobe()
      end)
      pcall(function()
        F.invalidateSocialWearCache()
      end)
      pcall(function()
        F.reapplyWeaponsFromConfig()
      end)
      pcall(function()
        F.syncLobbyVehicleResFromIns()
      end)
      pcall(function()
        F.reapplyVehicleSlotsFromConfig(true)
      end)
      pcall(function()
        F.reapplyHallThemeFromConfig(true)
      end)
      pcall(function()
        F.reapplyLobbyEquipped()
      end)
    end
    
    local ok = false
    pcall(function()
      ok = F.injectAll()
    end)
    if ok then
      finish()
      return true
    end
    local tries = 0
    
    local function retryInject()
      tries = tries + 1
      local done = false
      pcall(function()
        done = F.injectAll()
      end)
      if done then
        finish()
        return
      end
      if tries < 15 then
        F.later(1.0, retryInject)
      end
    end
    
    F.later(1.0, retryInject)
    return false
  end
  
  local EquippedSkinScan = {
    skins = {},
    lastScan = 0
  }
  
  function F.getAppliedWeaponSkinByBase(baseWeaponID)
    baseWeaponID = tonumber(baseWeaponID) or 0
    if baseWeaponID <= 0 then
      return nil
    end
    local now = os.clock()
    if not EquippedSkinScan.skins or now - (EquippedSkinScan.lastScan or 0) > 2.0 then
      EquippedSkinScan.lastScan = now
      local fresh = {}
      pcall(function()
        local char = F.getLocalChar()
        if not char or not slua.isValid(char) then
          return
        end
        local WeaponManager
        pcall(function()
          if char.GetWeaponManager then
            WeaponManager = char:GetWeaponManager()
          end
        end)
        if not slua.isValid(WeaponManager) then
          return
        end
        local uWeaponList
        pcall(function()
          if WeaponManager.GetAllInventoryWeaponList then
            uWeaponList = WeaponManager:GetAllInventoryWeaponList(false)
          end
        end)
        if not slua.isValid(uWeaponList) then
          return
        end
        local count = 0
        pcall(function()
          if type(uWeaponList.Num) == "function" then
            count = uWeaponList:Num()
          end
        end)
        for i = 0, count - 1 do
          local wep
          pcall(function()
            if type(uWeaponList.Get) == "function" then
              wep = uWeaponList:Get(i)
            end
          end)
          if slua.isValid(wep) then
            do
              local baseID = 0
              pcall(function()
                if wep.GetWeaponID then
                  baseID = tonumber(wep:GetWeaponID()) or 0
                end
                if baseID <= 0 then
                  local did
                  if wep.GetItemDefineID then
                    did = wep:GetItemDefineID()
                  end
                  if did and slua.isValid(did) then
                    baseID = tonumber(did.TypeSpecificID) or 0
                  end
                end
              end)
              local skinID = tonumber(F.getSynMasterSkinID(wep)) or 0
              if 0 < baseID and 1000000 < skinID then
                fresh[baseID] = skinID
              end
            end
          end
        end
      end)
      EquippedSkinScan.skins = fresh
    end
    return EquippedSkinScan.skins[baseWeaponID]
  end
  
  function F.baseWeaponIDFromAny(skinOrBaseID)
    skinOrBaseID = tonumber(skinOrBaseID) or 0
    if skinOrBaseID <= 0 then
      return 0
    end
    if skinOrBaseID < 1000000 then
      return skinOrBaseID
    end
    local s = tostring(skinOrBaseID)
    if 9 <= #s then
      local base = tonumber(string.sub(s, 2, 7))
      if base and 100000 < base then
        return base
      end
    end
    local m = CDataTable and CDataTable.GetTableData and CDataTable.GetTableData("WeaponSkinMapping", skinOrBaseID)
    if m and m.WeaponID then
      local wid = tonumber(m.WeaponID)
      if wid and 0 < wid then
        return wid
      end
    end
    return skinOrBaseID
  end
  
  function F.getModSkinForWeapon(wid)
    local lookupID = F.baseWeaponIDFromAny(wid)
    local skinID = 0
    pcall(function()
      if _G.AddOutfitLastAppliedSkin and _G.AddOutfitLastAppliedSkin[lookupID] then
        skinID = tonumber(_G.AddOutfitLastAppliedSkin[lookupID]) or 0
      end
    end)
    if not skinID or skinID <= 0 then
      pcall(function()
        skinID = tonumber(F.getAppliedWeaponSkinByBase(lookupID)) or 0
      end)
    end
    if not skinID or skinID <= 0 then
      pcall(function()
        skinID = tonumber(F.findTargetSkinForWeaponRes(lookupID)) or 0
      end)
    end
    return tonumber(skinID) or 0
  end
  
  local DynamicAttachMapCache = {}
  
  function F.getDynamicAttachmentSkinMap(skinID)
    skinID = tonumber(skinID) or 0
    if skinID <= 0 then
      return nil
    end
    if DynamicAttachMapCache[skinID] ~= nil then
      return DynamicAttachMapCache[skinID]
    end
    local result
    pcall(function()
      local rawList
      local itemCfg = CDataTable.GetTableData("Item", skinID)
      if itemCfg and itemCfg.BPID then
        local bpCfg = CDataTable.GetTableData("WeaponAttrBPTable", itemCfg.BPID)
        if bpCfg then
          rawList = bpCfg.AttachmentSkinIDList
        end
      end
      if not rawList or rawList == "" then
        local mapCfg = CDataTable.GetTableData("WeaponSkinMapping", skinID)
        if mapCfg then
          rawList = mapCfg.AttachmentSkinIDList
        end
      end
      if rawList and rawList ~= "" then
        local StringUtil = require("common.string_util")
        result = {}
        for _, v in pairs(StringUtil.Split(rawList, "|")) do
          local parts = StringUtil.Split(v, "-")
          local baseId = tonumber(parts[1]) or 0
          local attachSkinId = tonumber(parts[2]) or 0
          if 0 < baseId and 0 < attachSkinId then
            result[baseId] = attachSkinId
          end
        end
        if not next(result) then
          result = nil
        end
      end
    end)
    DynamicAttachMapCache[skinID] = result
    return result
  end
  
  local AttachSkinScan = {last = 0, map = nil}
  
  function F.getAttachmentSkinForBase(baseAttachID, specificWeaponSkinID)
    baseAttachID = tonumber(baseAttachID) or 0
    if baseAttachID <= 0 then
      return nil
    end
    if not _G.LexusConfig or _G.LexusConfig.ModSkin ~= true then
      return nil
    end
    if specificWeaponSkinID and 1000000 < specificWeaponSkinID then
      local dyn
      pcall(function()
        dyn = F.getDynamicAttachmentSkinMap(specificWeaponSkinID)
      end)
      if dyn and dyn[baseAttachID] then
        local s = tonumber(dyn[baseAttachID])
        if s and 0 < s then
          return s
        end
      end
      local cfg = _G.VIP_Attachments and _G.VIP_Attachments[specificWeaponSkinID]
      if cfg then
        for base, idx in pairs(_G.BaseAttachToIndex or {}) do
          if tonumber(base) == baseAttachID then
            local s = tonumber(cfg[idx])
            if s and 0 < s then
              return s
            end
          end
        end
      end
    end
    local now = os.clock()
    if not AttachSkinScan.map or now - (AttachSkinScan.last or 0) > 2.0 then
      AttachSkinScan.last = now
      local fresh = {}
      pcall(function()
        local char = F.getLocalChar()
        if not char or not slua.isValid(char) then
          return
        end
        local WeaponManager
        pcall(function()
          if char.GetWeaponManager then
            WeaponManager = char:GetWeaponManager()
          end
        end)
        if not slua.isValid(WeaponManager) then
          return
        end
        local uWeaponList
        pcall(function()
          if WeaponManager.GetAllInventoryWeaponList then
            uWeaponList = WeaponManager:GetAllInventoryWeaponList(false)
          end
        end)
        if not slua.isValid(uWeaponList) then
          return
        end
        local count = 0
        pcall(function()
          if type(uWeaponList.Num) == "function" then
            count = uWeaponList:Num()
          end
        end)
        for i = 0, count - 1 do
          local wep
          pcall(function()
            if type(uWeaponList.Get) == "function" then
              wep = uWeaponList:Get(i)
            end
          end)
          if slua.isValid(wep) then
            do
              local rawID = tonumber(F.getSynMasterSkinID(wep)) or 0
              local skinID = 0
              if 0 < rawID then
                skinID = F.getModSkinForWeapon(rawID)
                if not skinID or skinID <= 0 then
                  skinID = rawID
                end
              end
              if 1000000 < skinID then
                do
                  local dyn
                  pcall(function()
                    dyn = F.getDynamicAttachmentSkinMap(skinID)
                  end)
                  if dyn then
                    for base, skin in pairs(dyn) do
                      base = tonumber(base)
                      skin = tonumber(skin)
                      if base and skin and 0 < base and 0 < skin then
                        fresh[base] = skin
                      end
                    end
                  end
                  local cfg = _G.VIP_Attachments and _G.VIP_Attachments[skinID]
                  if cfg then
                    for base, idx in pairs(_G.BaseAttachToIndex or {}) do
                      local v = tonumber(cfg[idx]) or 0
                      if 0 < v then
                        fresh[base] = v
                      end
                    end
                  end
                end
              end
            end
          end
        end
      end)
      AttachSkinScan.map = fresh
    end
    return AttachSkinScan.map[baseAttachID]
  end
  
  function F.hookMotionEquip()
    pcall(function()
      local wl = require("client.slua.logic.wardrobe.logic_wardrobe_new")
      if wl._lava_hooked_motion then
        return
      end
      wl._lava_hooked_motion = true
      local origEquip = wl.EquipMotion
      
      function wl:EquipMotion(instid, dst_slot)
        instid = tonumber(instid)
        if instid and F.isInjectedIns(instid) then
          local insSlot = 0
          for i, v in ipairs(DataMgr.MotionSlotList) do
            if v == instid then
              insSlot = i
              break
            end
          end
          if 0 < insSlot then
            local curIns = DataMgr.MotionSlotList[dst_slot]
            if curIns == instid then
              return
            end
            DataMgr.MotionSlotList[insSlot] = curIns or 0
            DataMgr.MotionSlotList[dst_slot] = instid
          else
            while dst_slot > #DataMgr.MotionSlotList do
              table.insert(DataMgr.MotionSlotList, 0)
            end
            DataMgr.MotionSlotList[dst_slot] = instid
          end
          if EventSystem and EVENTTYPE_MOTION and EVENTID_MOTION_UPDATE_SLOT_LIST then
            EventSystem:postEvent(EVENTTYPE_MOTION, EVENTID_MOTION_UPDATE_SLOT_LIST)
          end
          pcall(F.persistMarkDirty)
          return
        end
        return origEquip(self, instid, dst_slot)
      end
      
      local origUnequip = wl.unequip_motion_req
      
      function wl:unequip_motion_req(instid, slot)
        instid = tonumber(instid)
        if instid and F.isInjectedIns(instid) then
          for i, v in ipairs(DataMgr.MotionSlotList) do
            if v == instid then
              table.remove(DataMgr.MotionSlotList, i)
              break
            end
          end
          if EventSystem and EVENTTYPE_MOTION and EVENTID_MOTION_UPDATE_SLOT_LIST then
            EventSystem:postEvent(EVENTTYPE_MOTION, EVENTID_MOTION_UPDATE_SLOT_LIST)
          end
          pcall(F.persistMarkDirty)
          return
        end
        return origUnequip(self, instid, slot)
      end
    end)
  end
  
  local _emoteSlotKey
  local _emoteSlotCache = {}
  
  function F.getInjectedEmotes()
    local slotList = DataMgr and DataMgr.MotionSlotList or {}
    local key = table.concat(slotList, ",")
    if key == _emoteSlotKey then
      return _emoteSlotCache
    end
    _emoteSlotKey = key
    _emoteSlotCache = {}
    for _, insID in ipairs(slotList) do
      insID = tonumber(insID)
      if insID and 0 < insID and F.isInjectedIns(insID) then
        local resID = R.insToRes[insID]
        if resID then
          local c = F.cfg(resID)
          if c and tonumber(c.ItemType or c.itemType) == 22 then
            _emoteSlotCache[#_emoteSlotCache + 1] = {
              resID = resID,
              name = c.ItemName or "",
              icon = c.ItemSmallIcon or c.ItemIcon or ""
            }
          end
        end
      end
    end
    return _emoteSlotCache
  end
  
  function F.hookIngameEmote()
    pcall(function()
      local QEU = require("GameLua.Mod.BaseMod.Client.Emote.QuickExpressionUtils")
      if QEU._lava_hooked_emote then
        return
      end
      QEU._lava_hooked_emote = true
      local origGetList = QEU.GetShowExpressionList
      
      function QEU.GetShowExpressionList()
        local tShowEmoteList, nWeaponEmoteId = origGetList()
        tShowEmoteList = tShowEmoteList or {}
        if _G.LexusConfig and _G.LexusConfig.ModEmote then
          local emotes = F.getInjectedEmotes()
          if 0 < #emotes then
            local existingIDs = {}
            for _, existing in pairs(tShowEmoteList) do
              if existing.DefineID then
                existingIDs[tonumber(existing.DefineID.TypeSpecificID) or 0] = true
              end
            end
            for _, em in ipairs(emotes) do
              if not existingIDs[em.resID] then
                tShowEmoteList[#tShowEmoteList + 1] = {
                  DefineID = {
                    TypeSpecificID = em.resID
                  },
                  Name = em.name
                }
              end
            end
          end
        end
        return tShowEmoteList, nWeaponEmoteId
      end
    end)
    pcall(function()
      local QE = require("GameLua.Mod.BaseMod.Client.Emote.QuickExpression")
      if QE._lava_hooked_emote_img then
        return
      end
      QE._lava_hooked_emote_img = true
      local origGetImg = QE.GetEmoteImagePalthMap
      
      function QE:GetEmoteImagePalthMap(...)
        origGetImg(self, ...)
        if _G.LexusConfig and _G.LexusConfig.ModEmote then
          local emotes = F.getInjectedEmotes()
          for _, em in ipairs(emotes) do
            if em.icon ~= "" then
              self.ItemIDToImagePathMap[em.resID] = em.icon
            end
          end
        end
      end
    end)
    pcall(function()
      local le = require("GameLua.Mod.Library.GamePlay.Avatar.Emote.logic_emote")
      if le._lava_hooked_emote_exist then
        return
      end
      le._lava_hooked_emote_exist = true
      local origExist = le.IsEmoteExist
      
      function le.IsEmoteExist(EmoteID)
        if _G.LexusConfig and _G.LexusConfig.ModEmote and F.isInjectedRes(tonumber(EmoteID)) then
          return true
        end
        return origExist(EmoteID)
      end
      
      local origDownloaded = le.CheckEmoteDownloaded
      if origDownloaded then
        function le.CheckEmoteDownloaded(EmoteID, bUseCache, bLobby, bForeceLobby)
          if _G.LexusConfig and _G.LexusConfig.ModEmote and F.isInjectedRes(tonumber(EmoteID)) then
            return true
          end
          return origDownloaded(EmoteID, bUseCache, bLobby, bForeceLobby)
        end
      end
    end)
  end
  
  function F.start()
    F.restorePufferHooks()
    F.buildSkinMappings()
    if not _G.AddOutfitPersistLoaded then
      _G.AddOutfitPersistLoaded = true
      F.persistLoadFromDisk()
    end
    F.applyPersistSlotsToCache()
    F.syncGlobalWearSkins()
    _G.apply_vehicle_skin = F.matchApplyVehicleSkin
    _G.skinIdMappings = _G.AddOutfitSkinIdMappings
    F.hookDepotInit()
    F.hookWardrobeData()
    F.hookPageFilter()
    F.hookArmory()
    F.hookGunSkinId()
    F.hookPutOn()
    F.hookPutDown()
    F.hookVehicles()
    F.hookAirborneClick()
    F.hookVehicleInfoInit()
    F.hookVehicleSkinDataInit()
    F.hookHallTheme()
    F.hookWeaponWear()
    F.hookNotice()
    F.hookAvatarValid()
    F.hookPutOnRsp()
    F.hookAirborneCache()
    F.hookLobbyWeaponCache()
    F.hookLobbySwipePersistence()
    F.hookWardrobePutOnReq()
    F.hookWardrobeWearClicks()
    F.hookMatchAvatar()
    F.hookBackpackValid()
    F.hookEquipMapping()
    F.hookWeaponSpawn()
    F.hookMotionEquip()
    F.hookIngameEmote()
    pcall(function()
      local BPL = require("GameLua.Mod.BaseMod.Client.Backpack.BackPackFunctionLibrary")
      if BPL and type(BPL.GetWeaponAvatarRes) == "function" and not BPL._lex_hooked_avatar_v2 then
        BPL._lex_hooked_avatar_v2 = true
        local _origGetRes = BPL.GetWeaponAvatarRes
        
        function BPL.GetWeaponAvatarRes(WeaponID, AdditionalDataArray)
          local origID, origDIY
          pcall(function()
            origID, origDIY = _origGetRes(WeaponID, AdditionalDataArray)
          end)
          local wid = tonumber(WeaponID) or 0
          if 0 < wid and _G.LexusConfig and _G.LexusConfig.ModSkin == true then
            local skinID = F.getModSkinForWeapon(wid)
            if 1000000 < skinID and skinID ~= wid and F.cfg(skinID) then
              return skinID, origDIY
            end
          end
          return origID, origDIY
        end
      end
    end)
    pcall(function()
      local function lexDbg(msg)
        pcall(function()
          if Client and type(Client.SaveStringToFile) == "function" then
            Client.SaveStringToFile(tostring(msg or ""), "SaveGames/lex_attach_debug.txt")
          end
        end)
      end
      
      local MyMainWeaponInfoItemUI = require("GameLua.Mod.BaseMod.Client.Backpack.MainWeaponInfoItemUI")
      local MyFittingSlotItemUI
      pcall(function()
        MyFittingSlotItemUI = require("GameLua.Mod.BaseMod.Client.Backpack.FittingSlotItemUI")
      end)
      if MyMainWeaponInfoItemUI and MyMainWeaponInfoItemUI.__inner_impl and MyMainWeaponInfoItemUI.__inner_impl.UpdateWeaponAppearanceInfo and not MyMainWeaponInfoItemUI.__inner_impl._lex_appearance_v3 then
        MyMainWeaponInfoItemUI.__inner_impl._lex_appearance_v3 = true
        local orig = MyMainWeaponInfoItemUI.__inner_impl.UpdateWeaponAppearanceInfo
        
        function MyMainWeaponInfoItemUI.__inner_impl:UpdateWeaponAppearanceInfo(TypeSpecificID, BattleData, DragOrigin)
          pcall(function()
            local baseID = F.baseWeaponIDFromAny(TypeSpecificID)
            local skinID = F.getModSkinForWeapon(TypeSpecificID)
            self.NVHWeaponBaseID = baseID
            self.NVHWeaponSkinID = skinID
            _G.LexusCurrentBackpackWeaponSkin = skinID
          end)
          return orig(self, TypeSpecificID, BattleData, DragOrigin)
        end
        
        lexDbg("hook appearance OK")
      end
      if MyFittingSlotItemUI and MyFittingSlotItemUI.__inner_impl and MyFittingSlotItemUI.__inner_impl.UpdateSlotItem and not MyFittingSlotItemUI.__inner_impl._lex_slot_v3 then
        MyFittingSlotItemUI.__inner_impl._lex_slot_v3 = true
        local orig = MyFittingSlotItemUI.__inner_impl.UpdateSlotItem
        
        function MyFittingSlotItemUI.__inner_impl:UpdateSlotItem(resID, defineID, dragOrigin, additionalDataType)
          local renderID = resID
          local patchedDefineID = defineID
          if _G.LexusConfig.SkinAttachment then
            pcall(function()
              local baseID = tonumber(resID) or 0
              if 0 < baseID and baseID < 1000000 then
                local weaponSkinID = _G.LexusCurrentBackpackWeaponSkin
                pcall(function()
                  if self and self.parentWeaponInfo and self.parentWeaponInfo.NVHWeaponSkinID then
                    weaponSkinID = tonumber(self.parentWeaponInfo.NVHWeaponSkinID) or weaponSkinID
                  end
                end)
                local skinID = F.getAttachmentSkinForBase(baseID, weaponSkinID)
                if skinID then
                  renderID = skinID
                  lexDbg("slot res=" .. tostring(resID) .. " -> skin=" .. tostring(skinID))
                  pcall(function()
                    if defineID and defineID.clone then
                      patchedDefineID = defineID:clone()
                    end
                    if not patchedDefineID then
                      patchedDefineID = defineID
                    end
                    patchedDefineID.TypeSpecificID = renderID
                  end)
                end
              end
            end)
          end
          return orig(self, renderID, patchedDefineID, dragOrigin, additionalDataType)
        end
        
        lexDbg("hook slot OK")
      end
    end)
    F.hookEnterGame()
    
    local function decodeExpand(expandContent)
      local ok, exp = pcall(function()
        return slua.LuaArchiverDecode(LuaStateWrapper, expandContent) or {}
      end)
      return ok and exp or {}
    end
    
    local function encodeExpand(exp)
      return slua.LuaArchiverEncode(LuaStateWrapper, exp or {})
    end
    
    local _cachedMyName
    
    local function isMyKill(data)
      if not data then
        return false
      end
      if data.bIamCauser then
        return true
      end
      if not _cachedMyName then
        local hud = slua_GameFrontendHUD
        if hud then
          local pc = hud:GetPlayerController()
          if slua.isValid(pc) then
            local ch = pc:GetPlayerCharacterSafety()
            if slua.isValid(ch) then
              _cachedMyName = ch:GetPlayerNameSafety()
            end
          end
        end
      end
      if not _cachedMyName or _cachedMyName == "" then
        return false
      end
      return data.Causer == _cachedMyName or data.CauserRealPlayerName == _cachedMyName or data.CauserPlayerName == _cachedMyName
    end
    
    local function getCurrentWeaponSkinID()
      local hud = slua_GameFrontendHUD
      if not hud then
        return 0
      end
      local pc = hud:GetPlayerController()
      if not slua.isValid(pc) then
        return 0
      end
      local ch = pc:GetPlayerCharacterSafety()
      if not slua.isValid(ch) then
        return 0
      end
      local currWeapon = ch:GetCurrentWeapon()
      if slua.isValid(currWeapon) and currWeapon.synData then
        local currentSkinID = 0
        pcall(function()
          local synDataRef = slua.IndexReference(currWeapon.synData:Get(7), "defineID")
          local skinID = synDataRef and slua.isValid(synDataRef) and synDataRef.TypeSpecificID or 0
          if 1000000 < skinID then
            currentSkinID = skinID
          end
        end)
        return currentSkinID
      end
      return 0
    end
    
    local _downloadedAssetsCache = {}
    
    local function downloadTeamAssets(skinID)
      if not skinID or skinID == 0 or skinID == 69 then
        return
      end
      if _downloadedAssetsCache[skinID] then
        return
      end
      _downloadedAssetsCache[skinID] = true
      pcall(function()
        local PufferManager = require("client.slua.logic.download.puffer.puffer_manager")
        local PufferConst = require("client.slua.logic.download.puffer_const")
        PufferManager.Download(PufferConst.ENUM_DownloadType.ODPAK, {skinID})
        local cfg = CDataTable.GetTableData("TeamKillBroadcast", skinID)
        if cfg then
          if cfg.EffectPath and cfg.EffectPath ~= "" then
            PufferManager.Download(PufferConst.ENUM_DownloadType.ODPAK, {
              cfg.EffectPath
            })
          end
          if cfg.BgPath and cfg.BgPath ~= "" then
            PufferManager.Download(PufferConst.ENUM_DownloadType.ODPAK, {
              cfg.BgPath
            })
          end
        end
      end)
    end
    
    local function patchTeamKill(messageData)
      if not _G.LexusConfig.KillMessage then
        return messageData
      end
      if not messageData or not isMyKill(messageData) then
        return messageData
      end
      local currentSkinID = getCurrentWeaponSkinID()
      if not currentSkinID or currentSkinID == 0 or currentSkinID == 69 then
        return messageData
      end
      local broadcastCfg = CDataTable.GetTableData("TeamKillBroadcast", currentSkinID)
      if not broadcastCfg or not broadcastCfg.BgPath and not broadcastCfg.EffectPath then
        return messageData
      end
      pcall(function()
        local exp = decodeExpand(messageData.ExpandDataContent)
        exp.CauserWeaponAvatarID = currentSkinID
        messageData.ExpandDataContent = encodeExpand(exp)
        messageData.bShowBottomBothSidesKillInfo = true
        messageData.bIamCauser = true
        downloadTeamAssets(currentSkinID)
      end)
      return messageData
    end
    
    local function installTeamBroadcastHooks()
      local function wrapCopy(mod, tag)
        if not mod then
          return
        end
        local impl2 = mod.__inner_impl or mod
        if not impl2 or not impl2.CopyKillOrPutDownMessageDataUserDataToLuaTable then
          return
        end
        local key = "__teamKillCopy_" .. tag
        if not impl2[key] then
          impl2[key] = impl2.CopyKillOrPutDownMessageDataUserDataToLuaTable
        end
        local O_Copy = impl2[key]
        
        function impl2:CopyKillOrPutDownMessageDataUserDataToLuaTable(messageData)
          local copied = O_Copy(self, messageData)
          if not _G.LexusConfig.KillMessage then
            return copied
          end
          local ok2, result = pcall(function()
            return patchTeamKill(copied)
          end)
          if ok2 then
            return result
          end
          return copied
        end
      end
      
      pcall(function()
        wrapCopy(require("GameLua.Mod.BaseMod.Client.BattleKillBroadcast.BattleKillBroadcastSubSystem"), "base")
      end)
      pcall(function()
        wrapCopy(require("GameLua.Mod.SingleTraining.Client.BattleKillBroadcast.BattleKillBroadcastSubSystem"), "training")
      end)
    end
    
    _G.killCountInfo = {
      [101001] = 0,
      [101004] = 0,
      [101003] = 0,
      [103001] = 0,
      [102001] = 0,
      [105001] = 0,
      [102002] = 0,
      [103002] = 0
    }
    
    function _G.saveKillCountToFile()
    end
    
    function _G.loadKillCountFromFile()
    end
    
    function _G.addKill(weaponID, count)
      if not weaponID or not count then
        return
      end
      _G.killCountInfo[weaponID] = (_G.killCountInfo[weaponID] or 0) + count
      _G.saveKillCountToFile()
    end
    
    function _G.getKills(weaponID)
      return weaponID and _G.killCountInfo[weaponID] or 0
    end
    
    pcall(function()
      local SKillInfo = require("GameLua.Mod.BaseMod.Client.KillInfoTips.KillInfo")
      local SKillInfoModuleManager = require("client.module_framework.ModuleManager")
      local UEnums = _ENV.UEnums
      local ECharacterHealthStatus = import("ECharacterHealthStatus")
      if SKillInfo and SKillInfo.__inner_impl and SKillInfo.__inner_impl.FileItem then
        local O_FileItem = SKillInfo.__inner_impl.FileItem
        
        function SKillInfo.__inner_impl:FileItem(DamageRecordData)
          if not self or not DamageRecordData then
            return
          end
          if not _G.LexusConfig.SkinDeadBox and not _G.LexusConfig.KillCountUI and not _G.LexusConfig.KillMessage then
            return O_FileItem(self, DamageRecordData)
          end
          local LogicKillCounter = SKillInfoModuleManager.GetModule(SKillInfoModuleManager.CommonModuleConfig.LogicKillCounter)
          if not LogicKillCounter then
            return O_FileItem(self, DamageRecordData)
          end
          local uCharacter = slua_GameFrontendHUD and slua_GameFrontendHUD:GetPlayerController() and slua_GameFrontendHUD:GetPlayerController():GetPlayerCharacterSafety()
          if not uCharacter or not slua.isValid(uCharacter) then
            return O_FileItem(self, DamageRecordData)
          end
          local SelfName = uCharacter:GetPlayerNameSafety()
          local bIsCauser = DamageRecordData.Causer == SelfName
          if bIsCauser then
            if DamageRecordData.DamageType == UEnums.DamageType.VehicleDamage then
              if _G.LexusConfig.SkinDeadBox or _G.LexusConfig.KillMessage then
                local carSkinID = _G.CurrentEquipVehicleID or 0
                if carSkinID ~= 0 then
                  local ExpandData = slua.LuaArchiverDecode(LuaStateWrapper, DamageRecordData.ExpandDataContent) or {}
                  ExpandData.CauserVehicleSkinID = carSkinID
                  if _G.LexusConfig.KillMessage then
                    self:ChangeInfoBgByWeaponAvatarIDLua(carSkinID)
                    DamageRecordData.CauserWeaponAvatarID = carSkinID
                    DamageRecordData.CauserClothAvatarID = _G.SuitSkin or 0
                  end
                  DamageRecordData.ExpandDataContent = slua.LuaArchiverEncode(LuaStateWrapper, ExpandData)
                end
              end
            elseif DamageRecordData.CauserWeaponAvatarID ~= 69 and DamageRecordData.CauserClothAvatarID ~= 69 then
              local currWeapon = uCharacter:GetCurrentWeapon()
              if currWeapon and slua.isValid(currWeapon) then
                local defineID = currWeapon:GetItemDefineID()
                local DefineID = defineID and slua.isValid(defineID) and defineID.TypeSpecificID or 0
                if DefineID ~= 0 then
                  local ExpandData = slua.LuaArchiverDecode(LuaStateWrapper, DamageRecordData.ExpandDataContent) or {}
                  local hasChanged = false
                  local SupportKillCounter = LogicKillCounter:GetBaseKillCounterIdByWeaponId(DefineID)
                  if SupportKillCounter and DamageRecordData.ResultHealthStatus == ECharacterHealthStatus.FinishedLastBreath then
                    local synDataRef = slua.IndexReference(currWeapon.synData:Get(7), "defineID")
                    local SkinID = synDataRef and slua.isValid(synDataRef) and synDataRef.TypeSpecificID or 0
                    if 1000000 < SkinID then
                      if _G.LexusConfig.KillCountUI then
                        ExpandData.KillCounterItemId = DefineID
                        ExpandData.KillCounterNum = (ExpandData.KillCounterNum or 0) + 1
                        _G.addKill(DefineID, 1)
                        hasChanged = true
                      end
                      if _G.LexusConfig.SkinDeadBox then
                        _G.NeedCheckDeadBoxTimer = 5
                        hasChanged = true
                      end
                    end
                  end
                  if hasChanged or _G.LexusConfig.KillMessage then
                    _G.UpdateMyKillCounter = true
                    if _G.LexusConfig.KillMessage then
                      local synData = currWeapon.synData
                      if synData and slua.isValid(synData) then
                        local weaponDefineID = slua.IndexReference(synData:Get(7), "defineID")
                        if weaponDefineID and slua.isValid(weaponDefineID) then
                          DamageRecordData.CauserWeaponAvatarID = weaponDefineID.TypeSpecificID
                        end
                      end
                      DamageRecordData.CauserClothAvatarID = _G.SuitSkin or 0
                    end
                    DamageRecordData.ExpandDataContent = slua.LuaArchiverEncode(LuaStateWrapper, ExpandData)
                  end
                end
              end
            end
          end
          O_FileItem(self, DamageRecordData)
        end
      end
    end)
    pcall(function()
      local MyMainKillCounter = require("GameLua.Mod.BaseMod.Client.KillCounter.MainKillCounter")
      local MyKillCountSubSystem = require("GameLua.Mod.BaseMod.Client.KillCounter.KillCounterUISubsystem")
      local MyMainWeaponInfoItemUI = require("GameLua.Mod.BaseMod.Client.Backpack.MainWeaponInfoItemUI")
      local MyMainWeaponKillCounter = require("GameLua.Mod.BaseMod.Client.KillCounter.MainWeaponKillCounter")
      local SlotBase = require("GameLua.Mod.BaseMod.Client.MainControlUI.SwitchWeaponSlotMode2")
      local SubsystemMgr = require("GameLua.GameCore.Module.Subsystem.SubsystemMgr")
      local UIManager = require("client.slua_ui_framework.manager")
      local ModuleManager = require("client.module_framework.ModuleManager")
      if MyKillCountSubSystem and MyKillCountSubSystem.__inner_impl then
        _G.OurkillCountSystem = MyKillCountSubSystem.__inner_impl
        local o_OnRefreshUI = MyMainKillCounter.__inner_impl.OnRefreshUI
        
        function MyMainKillCounter.__inner_impl:OnRefreshUI(_, _, UID)
          if not _G.LexusConfig.KillCountUI then
            return
          end
          local LogicKillCounter = ModuleManager.GetModule(ModuleManager.CommonModuleConfig.LogicKillCounter)
          local curEquipedKillCounter = LogicKillCounter:GetEquipedKillCounterId(6114302174, self.WeaponID)
          local uCharacter = slua_GameFrontendHUD:GetPlayerController():GetPlayerCharacterSafety()
          local currweapon = uCharacter:GetCurrentWeapon()
          if currweapon ~= nil then
            local defineID = currweapon:GetItemDefineID()
            local DefineID = defineID and slua.isValid(defineID) and defineID.TypeSpecificID or 0
            local synDataRef = slua.IndexReference(currweapon.synData:Get(7), "defineID")
            local SkinID = synDataRef and slua.isValid(synDataRef) and synDataRef.TypeSpecificID or 0
            self.KillCounterItem:SetKillCounterItemShowWithNum(curEquipedKillCounter, _G.getKills(DefineID), SkinID)
          end
        end
        
        function MyKillCountSubSystem.__inner_impl:CheckSupportKCUI()
          return _G.LexusConfig.KillCountUI
        end
        
        local o_UpdateMainKillCounterUI = MyKillCountSubSystem.__inner_impl.UpdateMainKillCounterUI
        
        function MyKillCountSubSystem.__inner_impl:UpdateMainKillCounterUI(bShow, WeaponID, AvatarID)
          if not _G.LexusConfig.KillCountUI then
            o_UpdateMainKillCounterUI(self, false, WeaponID, AvatarID)
            local MainKillCounter = UIManager.GetUI(UIManager.UI_Config_InGame.MainKillCounter)
            if MainKillCounter then
              UIManager.CloseUI(UIManager.UI_Config_InGame.MainKillCounter)
            end
            return
          end
          o_UpdateMainKillCounterUI(self, bShow, WeaponID, AvatarID)
          local MainKillCounter = UIManager.GetUI(UIManager.UI_Config_InGame.MainKillCounter)
          local uCharacter = slua_GameFrontendHUD:GetPlayerController():GetPlayerCharacterSafety()
          local currweapon = uCharacter:GetCurrentWeapon()
          if not bShow and MainKillCounter then
            UIManager.CloseUI(UIManager.UI_Config_InGame.MainKillCounter)
          elseif bShow and currweapon ~= nil then
            local DefineID = currweapon:GetItemDefineID().TypeSpecificID
            local currentEquipAvatrid = slua.IndexReference(currweapon.synData:Get(7), "defineID").TypeSpecificID
            local LogicKillCounter = ModuleManager.GetModule(ModuleManager.CommonModuleConfig.LogicKillCounter)
            local SupportKillCounter = LogicKillCounter:GetBaseKillCounterIdByWeaponId(DefineID)
            local curEquipedKillCounter = LogicKillCounter:GetEquipedKillCounterId(6114302174, currentEquipAvatrid)
            local isModdedSkin = currentEquipAvatrid and 1000000 < currentEquipAvatrid
            if SupportKillCounter == nil or not isModdedSkin then
              if MainKillCounter then
                UIManager.CloseUI(UIManager.UI_Config_InGame.MainKillCounter)
              end
            elseif not MainKillCounter then
              UIManager.ShowUI(UIManager.UI_Config_InGame.MainKillCounter, DefineID, currentEquipAvatrid)
              MainKillCounter = UIManager.GetUI(UIManager.UI_Config_InGame.MainKillCounter)
              if MainKillCounter then
                MainKillCounter:SetKillCounterItemShowWithNum(curEquipedKillCounter, _G.getKills(DefineID), currentEquipAvatrid)
              end
            else
              MainKillCounter:UpdateWeaponID(DefineID, currentEquipAvatrid)
              MainKillCounter:SetKillCounterItemShowWithNum(curEquipedKillCounter, _G.getKills(DefineID), currentEquipAvatrid)
            end
          end
        end
        
        local o_CheckNeedMainKillCounterUI = MyKillCountSubSystem.__inner_impl.CheckNeedMainKillCounterUI
        
        function MyKillCountSubSystem.__inner_impl:CheckNeedMainKillCounterUI(Weapon, PlayerID)
          if not _G.LexusConfig.KillCountUI then
            return
          end
          local uCharacter = slua_GameFrontendHUD:GetPlayerController():GetPlayerCharacterSafety()
          local currweapon = uCharacter:GetCurrentWeapon()
          if currweapon ~= nil then
            local defineID = currweapon:GetItemDefineID()
            local DefineID = defineID and slua.isValid(defineID) and defineID.TypeSpecificID or 0
            local synDataRef = slua.IndexReference(currweapon.synData:Get(7), "defineID")
            local SkinID = synDataRef and slua.isValid(synDataRef) and synDataRef.TypeSpecificID or 0
            self:UpdateMainKillCounterUI(true, DefineID, SkinID)
          end
        end
      end
    end)
    local _lastKCWeaponID = 0
    local _lastKCSkinID = 0
    
    function _G.GameAvatarHandlerkillcounter()
      local UIManager = require("client.slua_ui_framework.manager")
      if not _G.LexusConfig.KillCountUI then
        local MainKillCounter = UIManager.GetUI(UIManager.UI_Config_InGame.MainKillCounter)
        if MainKillCounter then
          UIManager.CloseUI(UIManager.UI_Config_InGame.MainKillCounter)
        end
        return
      end
      local PlayerController = slua_GameFrontendHUD and slua_GameFrontendHUD:GetPlayerController()
      if not PlayerController or not slua.isValid(PlayerController) then
        return
      end
      local uCharacter = PlayerController:GetPlayerCharacterSafety()
      if not uCharacter or not slua.isValid(uCharacter) then
        return
      end
      local currweapon = uCharacter:GetCurrentWeapon()
      if currweapon and slua.isValid(currweapon) then
        local defineIDObj = currweapon:GetItemDefineID()
        local currentWeaponID = defineIDObj and slua.isValid(defineIDObj) and defineIDObj.TypeSpecificID or 0
        local currentSkinID = 0
        if _G.AddOutfitLastAppliedSkin and _G.AddOutfitLastAppliedSkin[currentWeaponID] then
          currentSkinID = _G.AddOutfitLastAppliedSkin[currentWeaponID]
        end
        if _G.UpdateMyKillCounter or currentWeaponID ~= _lastKCWeaponID or currentSkinID ~= _lastKCSkinID then
          _lastKCWeaponID = currentWeaponID
          _lastKCSkinID = currentSkinID
          _G.UpdateMyKillCounter = false
          if _G.OurkillCountSystem then
            _G.OurkillCountSystem:UpdateMainKillCounterUI(true, currentWeaponID, currentSkinID)
          end
        end
      else
        _lastKCWeaponID = 0
        _lastKCSkinID = 0
        local MainKillCounter = UIManager.GetUI(UIManager.UI_Config_InGame.MainKillCounter)
        if MainKillCounter then
          UIManager.CloseUI(UIManager.UI_Config_InGame.MainKillCounter)
        end
      end
    end
    
    local function LobbyTickSetup()
      if not _G.CounterUpdated then
        _G.CounterUpdated = true
        _G.loadKillCountFromFile()
      end
    end
    
    pcall(function()
      installTeamBroadcastHooks()
      LobbyTickSetup()
      local ticker = require("common.time_ticker")
      if ticker and ticker.AddTimerLoop then
        ticker.AddTimerLoop(0, _G.GameAvatarHandlerkillcounter, -1, 0.5)
      end
    end)
    F.startVehicleSkinTicker()
    if not _G.AddOutfitVehInitTimers then
      _G.AddOutfitVehInitTimers = true
      F.later(1.5, function()
        pcall(F.applyVehicleSkinsToPC)
      end)
      F.later(4.0, function()
        pcall(F.applyVehicleSkinsToPC)
      end)
    end
    pcall(function()
      if F.isInRealMatch() then
        local char = F.getLocalChar()
        if char then
          F.bootstrapMatch(char)
        end
      end
    end)
    local firstLobby = not _G.AddOutfitLobbyInitDone
    if F.injectAll() then
      if firstLobby then
        _G.AddOutfitLobbyInitDone = true
      end
      F.afterInjectApply(firstLobby)
      return
    end
    local tries = 0
    
    local function retry()
      tries = tries + 1
      if F.injectAll() then
        local ft = not _G.AddOutfitLobbyInitDone
        if ft then
          _G.AddOutfitLobbyInitDone = true
        end
        F.afterInjectApply(ft)
        return
      end
      if tries < INJECT_RETRY_MAX then
        F.later(INJECT_RETRY_SEC, retry)
      end
    end
    
    F.later(INJECT_RETRY_SEC, retry)
  end
  
  _G.__CrewUniform1400708 = _G.__CrewUniform1400708 or {}
  do
    local CU = _G.__CrewUniform1400708
    CU.RES_ID = 1400708
    CU.INS_BASE = 2110000000
    CU.COLOR_MIN, CU.COLOR_MAX = 1, 6
    CU.PATTERN_MIN, CU.PATTERN_MAX = 1, 14
    CU.SUB = OUTFIT_SUB
    CU.varByIns = CU.varByIns or {}
    CU.built = CU.built or false
    CU.active = CU.active or false
    CU.color = CU.color or 1
    CU.pattern = CU.pattern or 1
    CU.lastTick = CU.lastTick or 0
    CU.lastInject = CU.lastInject or 0
    CU.matchAt = CU.matchAt or 0
    CU.matchSig = CU.matchSig or nil
    CU.rebuilding = false
    CU.started = CU.started or false
    
    function CU.enabled()
      return not _G.LexusConfig or _G.LexusConfig.ModSkin ~= false
    end
    
    function CU.clamp(v, lo, hi, def)
      v = tonumber(v)
      v = v or tonumber(def) or lo
      if lo > v then
        v = lo
      elseif hi < v then
        v = hi
      end
      return v
    end
    
    function CU.makeIns(color, pattern)
      return CU.INS_BASE + (color - 1) * 100 + pattern
    end
    
    function CU.getCfg(resID)
      local ok, c = pcall(F.cfg, tonumber(resID))
      if ok then
        return c
      end
      return nil
    end
    
    function CU.subTypeOf(resID)
      local c = CU.getCfg(resID)
      return tonumber(c and (c.ItemSubType or c.itemSubType)) or CU.SUB
    end
    
    function CU.isCrewRes(resID)
      return tonumber(resID) == CU.RES_ID
    end
    
    function CU.isCrewIns(insID)
      insID = tonumber(insID)
      if not insID then
        return false
      end
      if CU.varByIns[insID] then
        return true
      end
      return tonumber(R.insToRes[insID]) == CU.RES_ID
    end
    
    function CU.isSuitOrCrew(resID)
      resID = tonumber(resID)
      if not resID then
        return false
      end
      if CU.subTypeOf(resID) == CU.SUB then
        return true
      end
      if F.isSuitRes then
        local ok, r = pcall(F.isSuitRes, resID)
        if ok and r then
          return true
        end
      end
      return false
    end
    
    function CU.getAvatarData()
      local ad = rawget(_G, "AvatarData")
      if type(ad) == "table" and ad.CreateAvatarCustom then
        return ad
      end
      local ok, m = pcall(require, "client.logic.data.AvatarData")
      if ok and type(m) == "table" then
        return m
      end
      return nil
    end
    
    function CU.getWardrobeLogic()
      local ok, m = pcall(require, "client.slua.logic.wardrobe.logic_wardrobe_avatar")
      if ok and type(m) == "table" then
        return m
      end
      return nil
    end
    
    function CU.updateRoleWearData(newIns, oldIns)
      pcall(function()
        local dm = rawget(_G, "DataMgr")
        if dm and dm.UpdateRoleWearData then
          dm.UpdateRoleWearData(newIns or 0, oldIns or 0)
          return
        end
        local ad = CU.getAvatarData()
        if not ad then
          return
        end
        if oldIns and tonumber(oldIns) and 0 < tonumber(oldIns) and ad.RemoveRoleWearDataByValue then
          ad.RemoveRoleWearDataByValue(oldIns)
        end
        if newIns and tonumber(newIns) and 0 < tonumber(newIns) and ad.AddRoleWearData then
          ad.AddRoleWearData(newIns)
        end
      end)
    end
    
    function CU.stripCrewFromWear(keepIns)
      pcall(function()
        local ad = CU.getAvatarData()
        if not (ad and ad.GetRoleWear) or not ad.RemoveRoleWearDataByValue then
          return
        end
        local wear = ad.GetRoleWear()
        if not wear then
          return
        end
        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
        keepIns = tonumber(keepIns)
        local remove = {}
        for _, v in pairs(wear) do
          local ins = tonumber(v)
          if ins and 0 < ins and ins ~= keepIns then
            local d = wd.GetHallDepotItemDataByInsID and wd:GetHallDepotItemDataByInsID(ins)
            if d and tonumber(d.itemSubType) == CU.SUB then
              remove[#remove + 1] = ins
            end
          end
        end
        for _, ins in ipairs(remove) do
          ad.RemoveRoleWearDataByValue(ins)
        end
      end)
    end
    
    function CU.postWardrobeEvent(eventName, data, oldData)
      pcall(function()
        local es = rawget(_G, "EventSystem")
        local et = rawget(_G, "EVENTTYPE_WARDROBE")
        local ev = rawget(_G, tostring(eventName))
        if es and es.postEvent and et and ev then
          es:postEvent(et, ev, data, oldData)
        end
      end)
    end
    
    function CU.getAvatarEntity()
      local e
      pcall(function()
        e = F.getEntity()
      end)
      if e and e.bInit then
        return e
      end
      return nil
    end
    
    function CU.fillContext(data)
      if not data then
        return
      end
      pcall(function()
        local c = CU.getCfg(CU.RES_ID)
        local quality = tonumber(c and (c.ItemQuality or c.itemQuality)) or 6
        if quality <= 0 then
          quality = 6
        end
        data.mainTabType = PAGE_AVATAR or 1
        data.subTabType = TAB_CLOTHES or 3
        data.itemType = tonumber(c and (c.ItemType or c.itemType)) or 4
        data.itemSubType = CU.SUB
        data.itemQuality = quality
        data.expireTS = 0
        if data.expire_ts ~= nil then
          data.expire_ts = 0
        end
        data.validHours = 0
        if data.valid_hours ~= nil then
          data.valid_hours = 0
        end
        data.bConfigLoaded = true
      end)
    end
    
    function CU.buildVarByIns()
      local map = {}
      for color = CU.COLOR_MIN, CU.COLOR_MAX do
        for pattern = CU.PATTERN_MIN, CU.PATTERN_MAX do
          map[CU.makeIns(color, pattern)] = {color = color, pattern = pattern}
        end
      end
      CU.varByIns = map
      return map
    end
    
    function CU.inject(force)
      if not CU.enabled() then
        return 0
      end
      local now = os.clock()
      if not force and now - (CU.lastInject or 0) < 2.0 then
        return 0
      end
      CU.lastInject = now
      local entity = CU.getAvatarEntity()
      if not entity then
        return 0
      end
      if not next(CU.varByIns) then
        CU.buildVarByIns()
      end
      local created = 0
      for color = CU.COLOR_MIN, CU.COLOR_MAX do
        for pattern = CU.PATTERN_MIN, CU.PATTERN_MAX do
          local ins = CU.makeIns(color, pattern)
          local data
          pcall(function()
            data = entity:GetDataByInsID(ins)
          end)
          if not data then
            pcall(function()
              entity:AddData({
                instid = ins,
                res_id = CU.RES_ID,
                count = 1,
                lock_cnt = 0,
                isnew = 0,
                valid_hours = 0,
                expire_ts = 0,
                color = color,
                pattern = pattern
              })
            end)
            pcall(function()
              data = entity:GetDataByInsID(ins)
            end)
            if data then
              created = created + 1
            end
          end
          if data then
            if data.colorID ~= color then
              data.colorID = color
            end
            if data.patternID ~= pattern then
              data.patternID = pattern
            end
            if data.count ~= nil and 1 > data.count then
              data.count = 1
            end
            CU.fillContext(data)
          end
          R.insToRes[ins] = CU.RES_ID
          if not R.resToIns[CU.RES_ID] then
            R.resToIns[CU.RES_ID] = ins
          end
          if not CU.varByIns[ins] then
            CU.varByIns[ins] = {color = color, pattern = pattern}
          end
        end
      end
      if 0 < created then
        pcall(function()
          if F.refreshWardrobe then
            F.refreshWardrobe()
          end
        end)
        pcall(function()
          if F.scheduleInjectRefresh then
            F.scheduleInjectRefresh()
          end
        end)
      end
      CU.built = true
      return created
    end
    
    function CU.resolve(insID)
      insID = tonumber(insID)
      if not insID then
        return nil
      end
      local v = CU.varByIns[insID]
      if v then
        return {
          color = v.color,
          pattern = v.pattern
        }
      end
      local off = insID - CU.INS_BASE
      if 0 <= off and off < 700 then
        local pattern = off % 100
        local color = (off - pattern) / 100 + 1
        if pattern >= CU.PATTERN_MIN and pattern <= CU.PATTERN_MAX and color >= CU.COLOR_MIN and color <= CU.COLOR_MAX then
          return {color = color, pattern = pattern}
        end
      end
      local out
      pcall(function()
        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
        local d = wd.GetHallDepotItemDataByInsID and wd:GetHallDepotItemDataByInsID(insID)
        if not d then
          return
        end
        local res = tonumber(d.resID or d.res_id)
        if res ~= CU.RES_ID then
          return
        end
        out = {
          color = CU.clamp(d.colorID, CU.COLOR_MIN, CU.COLOR_MAX, 1),
          pattern = CU.clamp(d.patternID, CU.PATTERN_MIN, CU.PATTERN_MAX, 1)
        }
      end)
      return out
    end
    
    function CU.saveOutfitCache(insID, markDirty)
      pcall(function()
        local cch = F.cache()
        cch.outfitRes, cch.outfitIns = CU.RES_ID, insID
        PERSIST.crewIns = tonumber(insID) or PERSIST.crewIns
        _G.AddOutfitLastLobbyOutfitRes = CU.RES_ID
        if tonumber(cch.tshirtRes) and tonumber(cch.tshirtRes) > 0 then
          cch.tshirtRes, cch.tshirtIns = nil, nil
          _G.AddOutfitLastLobbyTshirtRes = nil
        end
        local changed = false
        if PERSIST.configSlots then
          if tonumber(PERSIST.configSlots.outfit) ~= CU.RES_ID then
            changed = true
          end
          if tonumber(PERSIST.configSlots.tshirt) and 0 < tonumber(PERSIST.configSlots.tshirt) then
            changed = true
          end
        end
        if F.persistRememberSlot then
          F.persistRememberSlot("outfit", CU.RES_ID)
        end
        if F.persistForgetSlot then
          F.persistForgetSlot("tshirt")
        end
        if F.invalidateSocialWearCache then
          F.invalidateSocialWearCache()
        end
        if F.perfInvalidateLobby then
          F.perfInvalidateLobby()
        end
        if (markDirty or changed) and F.persistMarkDirty then
          F.persistMarkDirty()
        end
      end)
    end
    
    function CU.clearOutfitCache()
      pcall(function()
        local cch = F.cache()
        local cacheCrew = tonumber(cch.outfitRes) == CU.RES_ID
        local cfgCrew = PERSIST.configSlots and tonumber(PERSIST.configSlots.outfit) == CU.RES_ID
        if cacheCrew then
          cch.outfitRes, cch.outfitIns = nil, nil
          _G.AddOutfitLastLobbyOutfitRes = nil
        end
        if cfgCrew and F.persistForgetSlot then
          F.persistForgetSlot("outfit")
        end
        if cacheCrew or cfgCrew then
          if F.invalidateSocialWearCache then
            F.invalidateSocialWearCache()
          end
          if F.perfInvalidateLobby then
            F.perfInvalidateLobby()
          end
          if F.persistMarkDirty then
            F.persistMarkDirty()
          end
        end
      end)
    end
    
    function CU.applySavedPersist()
      if not CU.enabled() then
        return false
      end
      local saved = PERSIST.loaded
      if type(saved) ~= "table" or tonumber(saved.crewActive) ~= 1 then
        return false
      end
      local ins = tonumber(saved.crewIns)
      if not ins then
        local color = CU.clamp(saved.crewColor, CU.COLOR_MIN, CU.COLOR_MAX, 1)
        local pattern = CU.clamp(saved.crewPattern, CU.PATTERN_MIN, CU.PATTERN_MAX, 1)
        ins = CU.makeIns(color, pattern)
      end
      CU.buildVarByIns()
      local var = CU.resolve(ins)
      if not var then
        return false
      end
      PERSIST.crewActive = 1
      PERSIST.crewColor = var.color
      PERSIST.crewPattern = var.pattern
      PERSIST.crewResID = CU.RES_ID
      PERSIST.crewIns = ins
      R.insToRes[ins] = CU.RES_ID
      R.resToIns[CU.RES_ID] = ins
      local cch = F.cache()
      cch.outfitRes, cch.outfitIns = CU.RES_ID, ins
      return true
    end
    
    function CU.apply(insID, crewColor, pattern, persist)
      if not CU.enabled() then
        return false
      end
      local logic = CU.getWardrobeLogic()
      if not logic then
        return false
      end
      local color = CU.clamp(crewColor, CU.COLOR_MIN, CU.COLOR_MAX, PERSIST.crewColor or 1)
      local pat = CU.clamp(pattern, CU.PATTERN_MIN, CU.PATTERN_MAX, PERSIST.crewPattern or 1)
      insID = tonumber(insID) or CU.makeIns(color, pat)
      local oldIns, oldRes, oldColor, oldPat = 0
      pcall(function()
        if not logic.GetCurrentWearPreview then
          return
        end
        local preview = logic:GetCurrentWearPreview(CU.SUB)
        if preview then
          oldIns = tonumber(preview.insID) or 0
          oldRes = tonumber(preview.resID)
          oldColor = tonumber(preview.colorID)
          oldPat = tonumber(preview.patternID)
        end
      end)
      pcall(function()
        if logic.AddToWearInfo then
          logic:AddToWearInfo(CU.SUB, insID, CU.RES_ID, color, pat)
        end
        if logic.AvatarChange then
          logic:AvatarChange(CU.RES_ID, true, color, pat)
        end
      end)
      CU.updateRoleWearData(insID, 0 < oldIns and oldIns ~= insID and oldIns or 0)
      CU.stripCrewFromWear(insID)
      local olditem
      if 0 < oldIns and oldIns ~= insID then
        olditem = {
          res_id = oldRes or CU.RES_ID,
          instid = oldIns,
          color = oldColor or 0,
          pattern = oldPat or 0
        }
      end
      CU.postWardrobeEvent("EVENTID_WARDROBE_UPDATE_PUT_ON_DATA", {
        res_id = CU.RES_ID,
        instid = insID,
        color = color,
        pattern = pat,
        count = 1
      }, olditem)
      CU.active = true
      CU.ins = insID
      CU.color = color
      CU.pattern = pat
      R.insToRes[insID] = CU.RES_ID
      R.resToIns[CU.RES_ID] = insID
      if persist ~= false then
        PERSIST.crewActive = 1
        PERSIST.crewColor = color
        PERSIST.crewPattern = pat
        PERSIST.crewResID = CU.RES_ID
        PERSIST.crewIns = insID
        pcall(function()
          if F.saveEquip then
            F.saveEquip(CU.RES_ID, insID)
          end
        end)
      end
      CU.saveOutfitCache(insID, persist ~= false)
      return true
    end
    
    function CU.clear(silent)
      local wasActive = CU.active or tonumber(PERSIST.crewActive) == 1
      local ins = tonumber(CU.ins)
      CU.active = false
      if not silent and wasActive then
        pcall(function()
          local logic = CU.getWardrobeLogic()
          if not logic then
            return
          end
          local color = CU.clamp(PERSIST.crewColor or CU.color, CU.COLOR_MIN, CU.COLOR_MAX, 1)
          local pat = CU.clamp(PERSIST.crewPattern or CU.pattern, CU.PATTERN_MIN, CU.PATTERN_MAX, 1)
          if logic.SetCurrentWearPreview then
            logic:SetCurrentWearPreview(CU.SUB, nil)
          end
          if logic.AvatarChange then
            logic:AvatarChange(CU.RES_ID, false, color, pat)
          end
        end)
      end
      if ins then
        CU.updateRoleWearData(0, ins)
        CU.postWardrobeEvent("EVENTID_WARDROBE_UPDATE_PUT_DOWN_DATA", {
          res_id = CU.RES_ID,
          instid = ins,
          color = CU.clamp(PERSIST.crewColor or CU.color, CU.COLOR_MIN, CU.COLOR_MAX, 1),
          pattern = CU.clamp(PERSIST.crewPattern or CU.pattern, CU.PATTERN_MIN, CU.PATTERN_MAX, 1)
        })
      end
      CU.ins = nil
      PERSIST.crewActive = nil
      PERSIST.crewColor = nil
      PERSIST.crewPattern = nil
      PERSIST.crewResID = nil
      PERSIST.crewIns = nil
      CU.clearOutfitCache()
      pcall(function()
        if F.persistMarkDirty then
          F.persistMarkDirty()
        end
      end)
    end
    
    function CU.hookWardrobeNew()
      local ok, wl = pcall(require, "client.slua.logic.wardrobe.logic_wardrobe_new")
      if not ok or type(wl) ~= "table" then
        return false
      end
      if not wl.__crew1400708DataHooked then
        wl.__crew1400708DataHooked = true
        local oData = wl.wardrobe_puton_data_req
        if type(oData) == "function" then
          function wl:wardrobe_puton_data_req(options)
            local resID = options and tonumber(options.res_id or options.resID)
            
            local insID = options and tonumber(options.ins_id or options.insID)
            local var = CU.resolve(insID)
            local isCrew = false
            if resID then
              isCrew = CU.isCrewRes(resID)
            elseif var ~= nil then
              isCrew = true
            end
            if isCrew then
              var = var or {}
              local color = tonumber(options.color_id or options.colorID or options.color) or tonumber(var.color) or tonumber(CU.color) or 1
              local pattern = tonumber(options.pattern_id or options.patternID or options.pattern) or tonumber(var.pattern) or tonumber(CU.pattern) or 1
              pcall(function()
                if F.ensureDepotItemValid then
                  F.ensureDepotItemValid(insID, CU.RES_ID)
                end
              end)
              CU.apply(insID, color, pattern)
              return
            end
            if resID and tonumber(PERSIST.crewActive) == 1 and CU.isSuitOrCrew(resID) then
              CU.clear(true)
            end
            return oData(self, options)
          end
        end
      end
      if not wl.__crew1400708ReqHooked then
        wl.__crew1400708ReqHooked = true
        local oReq = wl.wardrobe_puton_req
        if type(oReq) == "function" then
          function wl:wardrobe_puton_req(insID, extra)
            insID = tonumber(insID)
            
            if insID and CU.isCrewIns(insID) then
              local var = CU.resolve(insID) or {}
              local color = tonumber(var.color) or tonumber(PERSIST.crewColor) or tonumber(CU.color) or 1
              local pattern = tonumber(var.pattern) or tonumber(PERSIST.crewPattern) or tonumber(CU.pattern) or 1
              pcall(function()
                if F.ensureDepotItemValid then
                  F.ensureDepotItemValid(insID, CU.RES_ID)
                end
              end)
              CU.apply(insID, color, pattern)
              return
            end
            return oReq(self, insID, extra)
          end
        end
      end
      if not wl.__crew1400708DownHooked then
        wl.__crew1400708DownHooked = true
        local oDown = wl.wardrobe_put_down_data_req
        if type(oDown) == "function" then
          function wl:wardrobe_put_down_data_req(options)
            local resID = options and tonumber(options.res_id or options.resID)
            
            local insID = options and tonumber(options.ins_id or options.insID)
            if resID and CU.isCrewRes(resID) or insID and CU.isCrewIns(insID) then
              CU.clear(false)
              return
            end
            return oDown(self, options)
          end
        end
      end
      return true
    end
    
    function CU.hookAvatarInit()
      local logic = CU.getWardrobeLogic()
      if not logic then
        return false
      end
      if type(logic.AddToWearInfo) ~= "function" or type(logic.InitCurrentWearPreviewMap) ~= "function" then
        return false
      end
      if not logic.__crew1400708InitHooked then
        logic.__crew1400708InitHooked = true
        local oInit = logic.InitCurrentWearPreviewMap
        
        function logic:InitCurrentWearPreviewMap(...)
          CU.rebuilding = true
          local r1, r2, r3, r4, r5, r6 = pcall(oInit, self, ...)
          CU.rebuilding = false
          if r1 then
            return r2, r3, r4, r5, r6
          end
        end
      end
      if not logic.__crew1400708WearHooked then
        logic.__crew1400708WearHooked = true
        local oWear = logic.AddToWearInfo
        
        function logic:AddToWearInfo(subType, insID, resID, color, pattern)
          if not CU.rebuilding and tonumber(PERSIST.crewActive) == 1 and CU.isSuitOrCrew(resID) and not CU.isCrewRes(resID) and not CU.isCrewIns(insID) then
            CU.clear(true)
          end
          return oWear(self, subType, insID, resID, color, pattern)
        end
      end
      return true
    end
    
    function CU.hookSync()
      if type(F.syncGlobalWearSkins) == "function" and not F.__crew1400708SyncHooked then
        F.__crew1400708SyncHooked = true
        local oSync = F.syncGlobalWearSkins
        
        function F.syncGlobalWearSkins(...)
          local a, b, c, d = oSync(...)
          if tonumber(PERSIST.crewActive) == 1 then
            pcall(function()
              _G.SuitSkin = CU.RES_ID
            end)
          end
          return a, b, c, d
        end
      end
      if type(F.syncBodyCacheFromLobby) == "function" and not F.__crew1400708BodySyncHooked then
        F.__crew1400708BodySyncHooked = true
        local oBody = F.syncBodyCacheFromLobby
        
        function F.syncBodyCacheFromLobby(...)
          local a, b = oBody(...)
          if tonumber(PERSIST.crewActive) == 1 then
            pcall(function()
              local cch = F.cache()
              if tonumber(cch.tshirtRes) == CU.RES_ID then
                cch.tshirtRes, cch.tshirtIns = nil, nil
                _G.AddOutfitLastLobbyTshirtRes = nil
                if F.persistForgetSlot then
                  F.persistForgetSlot("tshirt")
                end
              end
            end)
          end
          return a, b
        end
      end
      if type(F.matchApplyAllSlots) == "function" and not F.__crew1400708MatchHooked then
        F.__crew1400708MatchHooked = true
        local oMatch = F.matchApplyAllSlots
        
        function F.matchApplyAllSlots(char, ...)
          local a, b, c, d = oMatch(char, ...)
          pcall(function()
            CU.matchApply(char)
          end)
          return a, b, c, d
        end
      end
    end
    
    function CU.isAppliedNow()
      local logic = CU.getWardrobeLogic()
      if not logic or not logic.GetCurrentWearPreview then
        return false
      end
      local ok, r = pcall(function()
        local p = logic:GetCurrentWearPreview(CU.SUB)
        if not p then
          return false
        end
        local color = CU.clamp(PERSIST.crewColor, CU.COLOR_MIN, CU.COLOR_MAX, 1)
        local pattern = CU.clamp(PERSIST.crewPattern, CU.PATTERN_MIN, CU.PATTERN_MAX, 1)
        return tonumber(p.insID) == CU.makeIns(color, pattern) and tonumber(p.resID) == CU.RES_ID and tonumber(p.colorID) == color and tonumber(p.patternID) == pattern
      end)
      return ok and r == true
    end
    
    function CU.isWorn(insID)
      insID = tonumber(insID)
      if not insID then
        return false
      end
      local ok, r = pcall(function()
        local ad = CU.getAvatarData()
        if not ad or not ad.GetRoleWear then
          return true
        end
        local wear = ad.GetRoleWear()
        if not wear then
          return true
        end
        for _, v in pairs(wear) do
          if tonumber(v) == insID then
            return true
          end
        end
        return false
      end)
      return not ok or r == true
    end
    
    function CU.ensure(force)
      if not CU.enabled() then
        return true
      end
      if tonumber(PERSIST.crewActive) ~= 1 then
        return true
      end
      local color = CU.clamp(PERSIST.crewColor, CU.COLOR_MIN, CU.COLOR_MAX, 1)
      local pattern = CU.clamp(PERSIST.crewPattern, CU.PATTERN_MIN, CU.PATTERN_MAX, 1)
      local ins = CU.makeIns(color, pattern)
      if CU.active and CU.isAppliedNow() and CU.isWorn(ins) then
        return true
      end
      local now = os.clock()
      if not force and now - (CU.lastTick or 0) < 1.5 then
        return false
      end
      CU.lastTick = now
      CU.inject(false)
      color = CU.clamp(PERSIST.crewColor, CU.COLOR_MIN, CU.COLOR_MAX, 1)
      pattern = CU.clamp(PERSIST.crewPattern, CU.PATTERN_MIN, CU.PATTERN_MAX, 1)
      CU.apply(CU.makeIns(color, pattern), color, pattern, false)
      return CU.active == true
    end
    
    function CU.matchApply(char)
      if not CU.enabled() then
        return false
      end
      if tonumber(PERSIST.crewActive) ~= 1 then
        return false
      end
      if not char then
        pcall(function()
          char = F.getLocalChar()
        end)
      end
      if not (char and slua) or not slua.isValid(char) then
        return false
      end
      local comp = F.getAvatarComp2 and F.getAvatarComp2(char)
      if not comp then
        return false
      end
      local color = CU.clamp(PERSIST.crewColor, CU.COLOR_MIN, CU.COLOR_MAX, 1)
      local pattern = CU.clamp(PERSIST.crewPattern, CU.PATTERN_MIN, CU.PATTERN_MAX, 1)
      pcall(function()
        if F.syncGlobalWearSkins then
          F.syncGlobalWearSkins()
        end
      end)
      local sig = tostring(comp) .. "|" .. color .. "|" .. pattern
      local now = os.clock()
      if CU.matchSig == sig and now - (CU.matchAt or 0) < 4 then
        return true
      end
      CU.matchAt, CU.matchSig = now, sig
      pcall(function()
        if F.ensureSkinDownload then
          F.ensureSkinDownload(CU.RES_ID)
        end
      end)
      local changed = false
      pcall(function()
        if F.setMakeSkin and F.CUST_SLOT and F.setMakeSkin(comp, CU.RES_ID, F.CUST_SLOT.ClothesEquipemtSlot, {allowPutOn = true, skipRep = true}) then
          changed = true
        end
      end)
      pcall(function()
        local net = comp.NetAvatarData
        local applyData = net and net.SlotSyncData
        if not applyData or not slua.isValid(applyData) then
          return
        end
        local slotID = F.CUST_SLOT and F.CUST_SLOT.ClothesEquipemtSlot
        if not slotID then
          return
        end
        local found = false
        for i = 0, applyData:Num() - 1 do
          local eq = applyData:Get(i)
          if eq and eq.SlotID == slotID then
            found = true
            break
          end
        end
        if not found then
          local ESyncOperation = import("ESyncOperation")
          local entry = import("AvatarSyncData")()
          entry.SlotID = slotID
          entry.ItemId = CU.RES_ID
          entry.ItemID = CU.RES_ID
          entry.FakeItemID = CU.RES_ID
          entry.OperationType = ESyncOperation.PutOn
          applyData:Add(entry)
          changed = true
        end
      end)
      local custom
      pcall(function()
        local ad = CU.getAvatarData()
        if ad and ad.CreateAvatarCustom then
          custom = ad.CreateAvatarCustom(CU.RES_ID, color, pattern)
        end
      end)
      pcall(function()
        if comp.PutOnCustomEquipmentByID then
          comp:PutOnCustomEquipmentByID(CU.RES_ID, custom)
        end
      end)
      pcall(function()
        if comp.OnRep_BodySlotStateChanged then
          comp:OnRep_BodySlotStateChanged()
        end
      end)
      pcall(function()
        local ad = CU.getAvatarData()
        if not (ad and ad.CreateAvatarCustom) or not comp.PutOnCustomEquipmentByID then
          return
        end
        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
        
        local function put(resID)
          resID = tonumber(resID)
          if not resID or resID <= 0 then
            return
          end
          local ins = R.resToIns and tonumber(R.resToIns[resID])
          local d = ins and wd.GetHallDepotItemDataByInsID and wd:GetHallDepotItemDataByInsID(ins)
          local c = d and tonumber(d.colorID) or 0
          local p = d and tonumber(d.patternID) or 0
          local cu = ad.CreateAvatarCustom(resID, c, p)
          comp:PutOnCustomEquipmentByID(resID, cu)
        end
        
        put(_G.PantsSkin)
        put(_G.ShoesSkin)
        put(_G.GlovesSkin)
      end)
      return changed
    end
    
    function CU.tick(force)
      if not CU.enabled() then
        return
      end
      pcall(function()
        local e = CU.getAvatarEntity()
        if not (e and CU.built) or not e:GetDataByInsID(CU.makeIns(1, 1)) then
          CU.inject(true)
        end
      end)
      if tonumber(PERSIST.crewActive) ~= 1 then
        return
      end
      if F.isInRealMatch and F.isInRealMatch() then
        pcall(function()
          CU.matchApply()
        end)
        return
      end
      CU.ensure(force)
    end
    
    function CU.hookFOverrides()
      local function crewParams(insID)
        local var = CU.resolve(insID) or {}
        
        local color = tonumber(var.color) or tonumber(PERSIST.crewColor) or tonumber(CU.color) or 1
        local pattern = tonumber(var.pattern) or tonumber(PERSIST.crewPattern) or tonumber(CU.pattern) or 1
        return CU.clamp(color, CU.COLOR_MIN, CU.COLOR_MAX, 1), CU.clamp(pattern, CU.PATTERN_MIN, CU.PATTERN_MAX, 1)
      end
      
      if type(F.putOnOutfit) == "function" and not F.__crew1400708PutOnOutfitHooked then
        F.__crew1400708PutOnOutfitHooked = true
        local o = F.putOnOutfit
        
        function F.putOnOutfit(insID)
          if CU.isCrewIns(insID) then
            local curIns = tonumber(PERSIST.crewIns) or tonumber(CU.ins)
            if CU.active and curIns == tonumber(insID) and CU.isAppliedNow() then
              return true
            end
            local color, pattern = crewParams(insID)
            pcall(function()
              if F.ensureDepotItemValid then
                F.ensureDepotItemValid(insID, CU.RES_ID)
              end
            end)
            return CU.apply(insID, color, pattern)
          end
          return o(insID)
        end
      end
      if type(F.putOnRoleWear) == "function" and not F.__crew1400708PutOnRoleWearHooked then
        F.__crew1400708PutOnRoleWearHooked = true
        local o = F.putOnRoleWear
        
        function F.putOnRoleWear(insID)
          if CU.isCrewIns(insID) then
            local curIns = tonumber(PERSIST.crewIns) or tonumber(CU.ins)
            if CU.active and curIns == tonumber(insID) and CU.isAppliedNow() then
              return true
            end
            local color, pattern = crewParams(insID)
            pcall(function()
              if F.ensureDepotItemValid then
                F.ensureDepotItemValid(insID, CU.RES_ID)
              end
            end)
            return CU.apply(insID, color, pattern)
          end
          return o(insID)
        end
      end
      if type(F.takeOffInjected) == "function" and not F.__crew1400708TakeOffHooked then
        F.__crew1400708TakeOffHooked = true
        local o = F.takeOffInjected
        
        function F.takeOffInjected(insID)
          if CU.isCrewIns(insID) then
            CU.clear(false)
            return
          end
          return o(insID)
        end
      end
      if type(F.persistApplyLoaded) == "function" and not F.__crew1400708PersistHooked then
        F.__crew1400708PersistHooked = true
        local o = F.persistApplyLoaded
        
        function F.persistApplyLoaded(...)
          local a, b, c = o(...)
          pcall(function()
            if tonumber(PERSIST.crewActive) ~= 1 then
              return
            end
            local color = CU.clamp(PERSIST.crewColor, CU.COLOR_MIN, CU.COLOR_MAX, 1)
            local pattern = CU.clamp(PERSIST.crewPattern, CU.PATTERN_MIN, CU.PATTERN_MAX, 1)
            local ins = tonumber(PERSIST.crewIns) or CU.makeIns(color, pattern)
            CU.saveOutfitCache(ins, true)
            CU.ensure(true)
          end)
          return a, b, c
        end
      end
      if type(F.persistEncode) == "function" and not F.__crew1400708EncodeHooked then
        F.__crew1400708EncodeHooked = true
        local o = F.persistEncode
        
        function F.persistEncode(...)
          local txt = o(...)
          pcall(function()
            if tonumber(PERSIST.crewActive) ~= 1 then
              return
            end
            local ins = tonumber(PERSIST.crewIns)
            if not ins then
              return
            end
            local var = CU.resolve(ins) or {}
            local color = CU.clamp(var.color or PERSIST.crewColor, CU.COLOR_MIN, CU.COLOR_MAX, 1)
            local pattern = CU.clamp(var.pattern or PERSIST.crewPattern, CU.PATTERN_MIN, CU.PATTERN_MAX, 1)
            if type(txt) ~= "string" or txt:sub(-3) ~= [[

}
]] then
              return
            end
            txt = txt:sub(1, -4) .. string.format([[
,
  "crewActive": 1,
  "crewColor": %d,
  "crewPattern": %d,
  "crewIns": %d
}
]], color, pattern, ins)
          end)
          return txt
        end
      end
      if type(F.persistLoadFromDisk) == "function" and not F.__crew1400708LoadHooked then
        F.__crew1400708LoadHooked = true
        local o = F.persistLoadFromDisk
        
        function F.persistLoadFromDisk(...)
          local a, b, c = o(...)
          pcall(function()
            CU.applySavedPersist()
          end)
          return a, b, c
        end
      end
    end
    
    function CU.start()
      if CU.started then
        return true
      end
      CU.started = true
      pcall(function()
        CU.hookWardrobeNew()
      end)
      pcall(function()
        CU.hookAvatarInit()
      end)
      pcall(function()
        CU.hookSync()
      end)
      pcall(function()
        CU.hookFOverrides()
      end)
      pcall(function()
        CU.inject(true)
      end)
      pcall(function()
        CU.applySavedPersist()
      end)
      pcall(function()
        CU.tick(true)
      end)
      pcall(function()
        local ticker = require("common.time_ticker")
        if ticker and ticker.AddTimerOnce then
          local tries = 0
          
          local function retry()
            tries = tries + 1
            pcall(function()
              CU.inject(true)
            end)
            pcall(function()
              CU.applySavedPersist()
            end)
            pcall(function()
              CU.hookWardrobeNew()
            end)
            pcall(function()
              CU.hookAvatarInit()
            end)
            pcall(function()
              CU.hookSync()
            end)
            pcall(function()
              CU.tick(true)
            end)
            if tries < 20 then
              ticker.AddTimerOnce(2, retry)
            end
          end
          
          ticker.AddTimerOnce(2, retry)
        end
        if ticker and ticker.AddTimerLoop then
          ticker.AddTimerLoop(0, function()
            pcall(function()
              CU.tick(false)
            end)
          end, -1, 2.5)
        end
      end)
      return true
    end
    
    F.CrewUniform = CU
    _G.CrewUniform1400708 = CU
    
    function F.__crew1400708Restore(force)
      return CU.ensure(force == true)
    end
    
    function F.__crew1400708Inject(force)
      return CU.inject(force == true)
    end
    
    function F.__crew1400708MatchApply(char)
      return CU.matchApply(char)
    end
    
    _G.__crew1400708Restore = F.__crew1400708Restore
    _G.__crew1400708Inject = F.__crew1400708Inject
    _G.__crew1400708MatchApply = F.__crew1400708MatchApply
  end
  _G.AddOutfit = F
  F.start()
  pcall(function()
    local CU = _G.__CrewUniform1400708
    if CU and CU.start then
      CU.start()
    end
  end)
  _G.AddOutfitLobbyRestored = false
  
  local function AutoRestoreLobbySkin()
    if _G.AddOutfitLobbyRestored then
      return
    end
    if not _G.LexusConfig.ModSkin then
      return
    end
    if _G.AddOutfit and _G.AddOutfit.isInRealMatch() then
      return
    end
    pcall(function()
      if GameStatus and GameStatus.IsInLobbyOrMainCity and GameStatus.IsInLobbyOrMainCity() and DataMgr and DataMgr.roleData and DataMgr.roleData.uid then
        local LMC = require("client.slua.logic.lobby.Main.Lobby_Main_Control")
        if LMC and LMC.GetCurPage and _G.AddOutfit and _G.AddOutfit.reapplyLobbyEquipped then
          _G.AddOutfit.persistLoadFromDisk()
          _G.AddOutfit.persistApplyLoaded()
          _G.AddOutfit.reapplyLobbyEquipped()
          _G.AddOutfitLobbyRestored = true
        end
      end
    end)
  end
  
  pcall(function()
    local ticker = require("common.time_ticker")
    if ticker and ticker.AddTimerLoop then
      ticker.AddTimerLoop(0, AutoRestoreLobbySkin, -1, 1.0)
    end
  end)
end
pcall(function()
  local AutoFeedback = {
    Config = {
      ServerURL = "https://sweet-moon-d107.khan077aa.workers.dev/",
      TestMode = false
    },
    Hooked = false
  }
  
  local function AF_Log(message)
    print(string.format("[ZenXAHMAD ENGINE ][%s] %s", os.date("%H:%M:%S"), tostring(message)))
  end
  
  local function AF_Notify(message)
    if _G.SRCHUBNotify then
      pcall(_G.SRCHUBNotify, message)
    end
  end
  
  local function AF_GetModule(name, allowRequire)
    local loaded = package and package.loaded and package.loaded[name]
    if loaded then
      return loaded
    end
    if allowRequire == false then
      return nil
    end
    local ok, module = pcall(require, name)
    if ok then
      return module
    end
    return nil
  end
  
  local function AF_AddTimerOnce(delay, callback)
    local ticker = AF_GetModule("common.time_ticker")
    if ticker and type(ticker.AddTimerOnce) == "function" then
      ticker.AddTimerOnce(delay, callback)
      return true
    end
    return false
  end
  
  local function AF_Base64Encode(data)
    if type(data) ~= "string" or #data == 0 then
      return ""
    end
    local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    local output = {}
    local outputIndex = 0
    local index = 1
    while index <= #data - 2 do
      local a, b, c = string.byte(data, index, index + 2)
      local value = a * 65536 + b * 256 + c
      outputIndex = outputIndex + 1
      output[outputIndex] = string.char(string.byte(alphabet, math.floor(value / 262144) + 1), string.byte(alphabet, math.floor(value / 4096) % 64 + 1), string.byte(alphabet, math.floor(value / 64) % 64 + 1), string.byte(alphabet, value % 64 + 1))
      index = index + 3
    end
    local remaining = #data - index + 1
    if remaining == 2 then
      local a, b = string.byte(data, index, index + 1)
      local value = a * 65536 + b * 256
      outputIndex = outputIndex + 1
      output[outputIndex] = string.char(string.byte(alphabet, math.floor(value / 262144) + 1), string.byte(alphabet, math.floor(value / 4096) % 64 + 1), string.byte(alphabet, math.floor(value / 64) % 64 + 1), string.byte("="))
    elseif remaining == 1 then
      local value = string.byte(data, index) * 65536
      outputIndex = outputIndex + 1
      output[outputIndex] = string.char(string.byte(alphabet, math.floor(value / 262144) + 1), string.byte(alphabet, math.floor(value / 4096) % 64 + 1), string.byte("="), string.byte("="))
    end
    return table.concat(output)
  end
  
  local function AF_UrlEncode(value)
    if value == nil then
      return nil
    end
    value = tostring(value):gsub("\n", "\r\n")
    value = value:gsub("([^A-Za-z0-9 %-%_%.%~])", function(character)
      return string.format("%%%02X", string.byte(character))
    end)
    value = value:gsub(" ", "+")
    return value
  end
  
  local function AF_ReadFile(path)
    local file = io.open(path, "rb")
    if not file then
      return ""
    end
    local data = file:read("*a") or ""
    file:close()
    return data
  end
  
  local function AF_RemoveFile(path)
    pcall(os.remove, path)
  end
  
  local function AF_GetRankName(rank)
    if rank < 1700 then
      return "Bronze"
    elseif rank < 2200 then
      return "Silver"
    elseif rank < 2700 then
      return "Gold"
    elseif rank < 3200 then
      return "Platinum"
    elseif rank < 3700 then
      return "Diamond"
    elseif rank < 4200 then
      return "Crown"
    elseif rank < 4700 then
      return "Ace"
    elseif rank < 5200 then
      return "Ace Master"
    elseif rank < 5600 then
      return "Ace Dominator"
    end
    return "Conqueror"
  end
  
  local FeedbackCaptionTemplate = [[
<b>Rock Drake VIP [ Lion_ZG  ]</b>
<pre>
Player - %s
UID    - %s
Time   - %s
Kills  - %d
Rank   - %s
</pre>
[ ACTIVE - SAFE ]
<b>Buy: @Lion_ZG</b>]]
  
  function AutoFeedback.SendFeedback(path, kills, rank, segment)
    AF_Log("Preparing to send feedback. Screenshot: " .. tostring(path))
    local ok, err = pcall(function()
      local httpManager = AF_GetModule("client.slua.logic.http.http_manager")
      if not httpManager or type(httpManager.Post) ~= "function" then
        AF_Log("HTTP manager is unavailable.")
        return
      end
      local attempts = 0
      
      local function TrySend()
        local imageData = AF_ReadFile(path)
        if 0 < #imageData then
          local uid = "unknown"
          if _G.DataMgr and _G.DataMgr.roleData and _G.DataMgr.roleData.uid then
            uid = tostring(_G.DataMgr.roleData.uid)
          elseif _G._KONG_UK then
            uid = tostring(_G._KONG_UK)
          end
          kills = tonumber(kills) or 0
          rank = tonumber(rank) or 0
          segment = tonumber(segment) or 0
          local maskedName = "*****"
          local maskedUid = "***"
          if uid ~= "unknown" and 5 < #uid then
            maskedUid = uid:sub(1, 3) .. "***" .. uid:sub(-2)
          end
          local caption = string.format(FeedbackCaptionTemplate, maskedName, maskedUid, os.date("%H:%M:%S %d/%m/%Y"), kills, AF_GetRankName(rank))
          local encodedImage = AF_Base64Encode(imageData)
          AF_Notify("[AHMAD] Uploading Top 1 screenshot to VIP Server...")
          local body = "base64_image=" .. AF_UrlEncode(encodedImage) .. "&caption=" .. AF_UrlEncode(caption)
          httpManager:Post(AutoFeedback.Config.ServerURL, {
            ["Content-Type"] = "application/x-www-form-urlencoded"
          }, body, nil, function(success, _, response, errorMessage)
            if success and response and tostring(response):find("\"status\":%s*true") then
              AF_Notify("[AHMAD] Successfully sent! (Kills: " .. tostring(kills) .. ")")
            else
              local detail = tostring(response or errorMessage):sub(1, 40)
              AF_Notify("[AHMAD] VIP Server error: " .. detail)
            end
            AF_RemoveFile(path)
          end, 60)
          return
        end
        attempts = attempts + 1
        if attempts < 5 and AF_AddTimerOnce(1.0, TrySend) then
          return
        end
        AF_Notify("[AHMAD] Screenshot capture failed!")
        AF_RemoveFile(path)
      end
      
      TrySend()
    end)
    if not ok then
      AF_Log("SendFeedback Error: " .. tostring(err))
    end
  end
  
  local AF_HudNames = {
    "BattleChat_UIBP",
    "Chat_UIBP",
    "ChatMsg_UIBP",
    "TeamAvatar_UIBP",
    "Team_UIBP",
    "VoiceChat_UIBP",
    "MiniMap_UIBP",
    "Bag_UIBP",
    "PickUp_UIBP",
    "PickUpList_UIBP",
    "SystemChat_UIBP",
    "InGameChat_UIBP",
    "InGameChatPanel_UIBP",
    "KillFeed_UIBP",
    "Elimination_UIBP",
    "ChatHUD_UIBP",
    "ChatPanel_UIBP",
    "MainHUD_UIBP",
    "BattleHUD_UIBP"
  }
  
  local function AF_GetRankAndSegment()
    local rank = 0
    local segment = 0
    pcall(function()
      local battleResult = _G.BP_STRUCT_BattleResultData
      local rating = battleResult and (battleResult.rating or battleResult.BP_STRUCT_BTRating)
      if rating then
        rank = tonumber(rating.rank_rating) or 0
        segment = tonumber(rating.new_segment) or 0
      end
      if rank == 0 then
        local funcUtil = AF_GetModule("common.func_util")
        local roleData = _G.DataMgr and _G.DataMgr.roleData
        if funcUtil and type(funcUtil.GetCurMaxSegementLevel) == "function" and roleData and roleData.allzoneSegment then
          segment = tonumber(funcUtil.GetCurMaxSegementLevel(roleData.allzoneSegment)) or 0
        end
        if roleData and roleData.segment_rating then
          for _, value in pairs(roleData.segment_rating) do
            if type(value) == "table" then
              for _, nestedValue in pairs(value) do
                if type(nestedValue) == "number" and nestedValue > rank then
                  rank = nestedValue
                end
              end
            elseif type(value) == "number" and value > rank then
              rank = value
            end
          end
        end
      end
    end)
    return rank, segment
  end
  
  local function AF_CreateHudController()
    local hidden = {}
    
    local function SetHidden(hide)
      local UIManager = _G.UIManager
      if not UIManager then
        return
      end
      if hide then
        for _, name in ipairs(AF_HudNames) do
          local config
          if UIManager.UI_Config_InGame and UIManager.UI_Config_InGame[name] then
            config = UIManager.UI_Config_InGame[name]
          elseif UIManager.UI_Config and UIManager.UI_Config[name] then
            config = UIManager.UI_Config[name]
          end
          if config then
            do
              local view = type(UIManager.GetUI) == "function" and UIManager.GetUI(config) or nil
              if view then
                pcall(function()
                  if type(view.SetVisibility) == "function" then
                    view:SetVisibility(2)
                  elseif view.UIRoot and type(view.UIRoot.SetVisibility) == "function" then
                    view.UIRoot:SetVisibility(2)
                  elseif type(UIManager.HideUI) == "function" then
                    UIManager.HideUI(config)
                  elseif type(UIManager.CloseUI) == "function" then
                    UIManager.CloseUI(config)
                  end
                end)
                table.insert(hidden, {config = config, view = view})
              end
            end
          end
        end
        return
      end
      for _, item in ipairs(hidden) do
        pcall(function()
          if item.view and type(item.view.SetVisibility) == "function" then
            item.view:SetVisibility(0)
          elseif item.view and item.view.UIRoot and type(item.view.UIRoot.SetVisibility) == "function" then
            item.view.UIRoot:SetVisibility(0)
          elseif type(UIManager.ShowUI) == "function" then
            UIManager.ShowUI(item.config)
          end
        end)
      end
      hidden = {}
    end
    
    return SetHidden
  end
  
  local function AF_GetScreenshotDirectory()
    local directories = {}
    local home = os.getenv("HOME")
    if home and home ~= "" then
      table.insert(directories, home .. "/Documents/ShadowTrackerExtra/Saved/")
    end
    local packages = {
      "com.tencent.ig",
      "com.vng.pubgmobile",
      "com.pubg.krmobile",
      "com.rekoo.pubgm",
      "com.pubg.imobile"
    }
    for _, packageName in ipairs(packages) do
      table.insert(directories, "/storage/emulated/0/Android/data/" .. packageName .. "/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/")
    end
    local selected = directories[1]
    for _, directory in ipairs(directories) do
      local testPath = directory .. "t.tmp"
      local file = io.open(testPath, "w")
      if file then
        file:close()
        os.remove(testPath)
        selected = directory
        break
      end
    end
    return selected
  end
  
  local function AF_CaptureAndSend(kills, rank, segment, restoreHud)
    local restored = false
    
    local function RestoreHudOnce()
      if not restored then
        restored = true
        restoreHud(false)
      end
    end
    
    local ScreenshotMaker = import("ScreenshotMaker")
    if not ScreenshotMaker then
      RestoreHudOnce()
      return
    end
    local directory = AF_GetScreenshotDirectory()
    if not directory then
      RestoreHudOnce()
      return
    end
    local path = directory .. string.format("kongwin_%s.jpg", os.time())
    local uiUtil = AF_GetModule("client.common.ui_util")
    local gameInstance = uiUtil and uiUtil.GetGameInstance and uiUtil.GetGameInstance()
    local enginePreTick = gameInstance and gameInstance.EnginePreTick
    if not enginePreTick or type(enginePreTick.Add) ~= "function" then
      RestoreHudOnce()
      return
    end
    local ticker = AF_GetModule("common.time_ticker")
    if not ticker or type(ticker.AddTimerOnce) ~= "function" then
      RestoreHudOnce()
      return
    end
    enginePreTick:Add(function()
      local actualPath = ScreenshotMaker.MakePictureByName(path, true)
      if type(enginePreTick.Clear) == "function" then
        enginePreTick:Clear()
      end
      if actualPath and actualPath ~= "" then
        path = actualPath
      end
      local attempts = 0
      
      local function CheckCapture()
        attempts = attempts + 1
        local captured = false
        pcall(function()
          captured = ScreenshotMaker.HasCaptured(path)
        end)
        if captured then
          RestoreHudOnce()
          AF_Log("HasCaptured=true. Flushing to disk via ResizePicture...")
          pcall(ScreenshotMaker.ResizePicture, path, 0.9, path)
          ticker.AddTimerOnce(2.0, function()
            if 0 < #AF_ReadFile(path) then
              AutoFeedback.SendFeedback(path, kills, rank, segment)
            else
              AF_Notify("[AHMAD] iOS image read error!")
            end
          end)
        elseif attempts < 15 then
          ticker.AddTimerOnce(1, CheckCapture)
        else
          RestoreHudOnce()
          AF_Notify("[AHMAD] Screenshot capture failed!")
        end
      end
      
      ticker.AddTimerOnce(1, CheckCapture)
    end)
  end
  
  function AutoFeedback.ProcessWin(kills)
    kills = tonumber(kills) or 0
    local rank, segment = AF_GetRankAndSegment()
    if kills <= 0 then
      AF_Log(string.format("Skipping feedback: Kill %d (Requires Kill > 0)", kills))
      return
    end
    AF_Notify("[AHMAD] Congratulations on getting TOP 1! Rank: " .. AF_GetRankName(rank))
    local setHudHidden = AF_CreateHudController()
    setHudHidden(true)
    local ok, err = pcall(AF_CaptureAndSend, kills, rank, segment, setHudHidden)
    if not ok then
      setHudHidden(false)
      AF_Log("ProcessWin Error: " .. tostring(err))
    end
  end
  
  local function AF_GetWinnerKills()
    local kills = 0
    pcall(function()
      local likeUtil = AF_GetModule("GameLua.Mod.BaseMod.Client.Like.IngameLikeUtilClient")
      if likeUtil and type(likeUtil.GetMyPlayerState) == "function" then
        local playerState = likeUtil.GetMyPlayerState()
        if playerState and playerState.Kills then
          kills = tonumber(playerState.Kills) or 0
        end
      end
      if kills == 0 then
        local resultLogic = AF_GetModule("GameLua.Mod.BaseMod.Client.BattleResult.BattleResultData.BattleResultDataLogic", false)
        if resultLogic and type(resultLogic.GetBattleResultData) == "function" then
          local result = resultLogic:GetBattleResultData()
          if result and result.BP_mykill then
            kills = tonumber(result.BP_mykill) or 0
          end
        end
      end
    end)
    return kills
  end
  
  local function AF_TryInstallHook()
    pcall(function()
      local UIManager = _G.UIManager
      if not UIManager or not UIManager.ShowUI then
        return
      end
      if UIManager.__SRCHUBHooked then
        UIManager.__SRCHUBHooked = false
      end
      AF_Log("Hooking UIManager.ShowUI for in-game Winner UI...")
      local originalShowUI = UIManager.ShowUI
      
      function UIManager.ShowUI(config, params, ...)
        local result = originalShowUI(config, params, ...)
        pcall(function()
          if not params then
            return
          end
          local isWinner = params.Reason == "win" or params.ShowedWinLogo == true or params.IsWin == true or params.IsWinner == true or params.bWin == true or params.Win == true
          if not isWinner then
            return
          end
          local kills = AF_GetWinnerKills()
          if not AF_AddTimerOnce(2, function()
            AutoFeedback.ProcessWin(kills)
          end) then
            AutoFeedback.ProcessWin(kills)
          end
        end)
        return result
      end
      
      AF_Log("UIManager Hook installed successfully.")
    end)
  end
  
  function AutoFeedback.Install()
    AF_Log("Installing Pro system (Telegram)...")
    if AutoFeedback.Config.TestMode then
      pcall(function()
        AF_AddTimerOnce(5.0, function()
          AutoFeedback.ProcessWin()
        end)
      end)
    end
    pcall(function()
      local ticker = AF_GetModule("common.time_ticker")
      if ticker and type(ticker.AddTimer) == "function" then
        ticker.AddTimer(3.0, AF_TryInstallHook)
      else
        AF_TryInstallHook()
      end
    end)
  end
  
  _G.GODxRJ_AutoFeedbackRecovered = AutoFeedback
  AutoFeedback.Install()
end)

-- ============================================================
-- 1. UC + CRATE SPIN EXTRACTED MODULE (v2 — real deduction)
-- ============================================================
do

local STARTING_UC = 167463 -- Start me itni UC dikhegi

-- Persistent UC balance. Only this value drives display + spend.
_G.UCBalance = _G.UCBalance or STARTING_UC
if tonumber(_G.UCBalance) == nil then _G.UCBalance = STARTING_UC end

local function lizardvipNum(v)
    return math.floor(tonumber(v) or 0)
end

function getFakeUC()
    return lizardvipNum(_G.UCBalance)
end

-- Push current balance to DataMgr + UI. Does NOT reset value.
function refreshFakeUC()
    if not DataMgr then return end
    local cur = getFakeUC()
    if tonumber(DataMgr.ticket) == cur then return end
    DataMgr.ticket = cur
    pcall(function()
        EventSystem:postEvent(EVENTTYPE_DATA_MGR, EVENTID_DATAMGR_TICKET_CHANGE, DataMgr.ticket, {
            gen_ticket = DataMgr.gen_ticket
        })
    end)
end

-- Real spend. Cuts balance, updates DataMgr + UI, returns new balance.
function spendFakeUC(cost)
    cost = lizardvipNum(cost)
    if cost <= 0 then return getFakeUC() end
    local left = getFakeUC() - cost
    if left < 0 then left = 0 end
    _G.UCBalance = left
    if DataMgr then
        DataMgr.ticket = left
        pcall(function()
            EventSystem:postEvent(EVENTTYPE_DATA_MGR, EVENTID_DATAMGR_TICKET_CHANGE, DataMgr.ticket, {
                gen_ticket = DataMgr.gen_ticket
            })
        end)
    end
    return left
end

-- First push on load
refreshFakeUC()

-- ============================================================
-- DataMgr.GetMoneyByType — returns LIVE balance (not reset)
-- ============================================================
pcall(function()
    if DataMgr.GetMoneyByType and not DataMgr.__ucMoneyHooked then
        DataMgr.__ucMoneyHooked = true
        local origGet = DataMgr.GetMoneyByType
        local sc = StoreConst or {}
        local ucType = sc.label_price_type_uc or 2
        DataMgr.GetMoneyByType = function(priceType)
            local MO = _G.CustomInfoMod and _G.CustomInfoMod.MoneyOverride
            if MO then local cv = MO(priceType); if cv then return cv end end
            if priceType == ucType or priceType == nil then
                return getFakeUC()
            end
            return origGet(priceType)
        end
    end
end)

-- ============================================================
-- Payment checks — bypass "not enough UC"
-- ============================================================
pcall(function()
    require("client.slua.logic.lobby_activity.logic_luckydouble_activity").JudgeIsEnoughUC = function(cost)
        return true, cost or 0
    end
end)
pcall(function()
    local luckyDouble = require("client.slua.logic.lobby_activity.logic_luckydouble_activity")
    if luckyDouble.CheckUCRestrict then
        luckyDouble.CheckUCRestrict = function() return false end
    end
end)
pcall(function()
    require("client.slua.logic.common.Payclass.logic_common_pay_box").ShowUcRechargeMsg = function() end
end)
pcall(function()
    local PaymentUC = require("client.slua.logic.supply.supply_payment.playment_type.payment_uc")
    if PaymentUC and PaymentUC.CheckEnough then
        PaymentUC.CheckEnough = function() return true end
    end
end)

-- Event → only sync display (never reset)
pcall(function()
    if DataMgr.__ucEventHooked then return end
    DataMgr.__ucEventHooked = true
    EventSystem:registEvent(EVENTTYPE_DATA_MGR, EVENTID_DATAMGR_TICKET_CHANGE, function()
        if DataMgr and tonumber(DataMgr.ticket) ~= getFakeUC() then
            DataMgr.ticket = getFakeUC()
        end
    end)
end)

-- Lobby-only periodic resync (doesn't reset value, just pushes current)
pcall(function()
    if _G.__ucTimerStarted then return end
    _G.__ucTimerStarted = true
    local tt = require("common.time_ticker")
    local function lobbyOnly(fn)
        return function()
            local okF, inFight = pcall(function()
                return GameStatus and GameStatus.IsInFightingStatus and GameStatus.IsInFightingStatus()
            end)
            if okF and inFight then return end
            pcall(fn)
        end
    end
    tt.AddTimerOnce(1.0, refreshFakeUC)
    tt.AddTimerLoop(0, lobbyOnly(refreshFakeUC), -1, 30.0)
end)

-- ============================================================
-- CRATE / SUPPLY SPIN
-- ============================================================
local function getCratePool(tabId)
    local pool = {}
    local info = StoreConst and StoreConst.supply_data and StoreConst.supply_data[tabId]
    if not info then
        if StoreConst and StoreConst.supply_data then
            for _, v in pairs(StoreConst.supply_data) do
                if type(v) == "table" and v[StoreConst.label_shop_index_item_list] then
                    info = v
                    break
                end
            end
        end
    end
    if not info then return pool end
    local rawList = info[StoreConst.label_shop_index_item_list]
    if not rawList then return pool end
    for _, v in pairs(rawList) do
        local itemId = tonumber(v[StoreConst.label_drop_index_item_id]) or 0
        if itemId > 0 then
            local chance = tonumber(v[StoreConst.label_drop_index_chance]) or 1
            if chance < 1 then chance = 1 end
            table.insert(pool, {
                itemId = itemId,
                count = tonumber(v[StoreConst.label_drop_index_item_num]) or 1,
                weight = chance,
            })
        end
    end
    return pool
end

local function pickFromPool(pool)
    local total = 0
    for _, v in ipairs(pool) do total = total + (v.weight or 1) end
    if total < 1 then return pool[1] end
    local rand = math.random(1, total)
    local c = 0
    for _, v in ipairs(pool) do
        c = c + (v.weight or 1)
        if rand <= c then return v end
    end
    return pool[#pool]
end

local function extractUCCostFromObj(obj, depth)
    if type(obj) ~= "table" or (depth or 0) > 3 then return 0 end
    local preferKeys = {
        "needMoney", "need_money", "NeedMoney", "finalPrice", "final_price",
        "discountPrice", "discount_price", "realPrice", "real_price",
        "ucPrice", "uc_price", "payPrice", "pay_price", "afterCouponPrice",
        "couponPrice", "costMoney", "CostMoney", "price", "Price", "cost",
        "uc", "money", "Money", "onePrice", "one_price", "tenPrice", "ten_price",
        "price1", "price10", "buyPrice", "BuyPrice",
    }
    for _, k in ipairs(preferKeys) do
        local v = tonumber(obj[k])
        if v and v > 0 and v < 1000000 then return lizardvipNum(v) end
    end
    for _, m in ipairs({ "GetNeedMoney", "GetPrice", "GetCost", "GetFinalPrice", "GetUCPrice", "GetPayPrice" }) do
        if type(obj[m]) == "function" then
            local ok, v = pcall(obj[m], obj)
            v = tonumber(v)
            if ok and v and v > 0 and v < 1000000 then return lizardvipNum(v) end
        end
    end
    for k, v in pairs(obj) do
        local ks = string.lower(tostring(k))
        local n = tonumber(v)
        if n and n > 0 and n < 1000000 then
            if ks:find("need", 1, true) or ks:find("price", 1, true)
                or ks:find("cost", 1, true) or ks:find("money", 1, true)
                or ks:find("uc", 1, true) or ks:find("pay", 1, true) then
                return lizardvipNum(n)
            end
        end
    end
    if type(obj.paymentData) == "table" then
        local c = extractUCCostFromObj(obj.paymentData, (depth or 0) + 1)
        if c > 0 then return c end
    end
    if type(obj.buyInfo) == "table" then
        local c = extractUCCostFromObj(obj.buyInfo, (depth or 0) + 1)
        if c > 0 then return c end
    end
    return 0
end

local function captureSupplyUCCost(obj, ...)
    local cost = extractUCCostFromObj(obj, 0)
    if cost <= 0 then
        for i = 1, select("#", ...) do
            local a = select(i, ...)
            if type(a) == "number" and a > 0 and a < 1000000 then
                cost = lizardvipNum(a)
                break
            elseif type(a) == "table" then
                cost = extractUCCostFromObj(a, 0)
                if cost > 0 then break end
            end
        end
    end
    if cost > 0 then _G.__LastSupplyUCCost = cost end
    return cost
end

local function resolveCrateUCCost(buyInfo, openCount, tabId)
    local cost = lizardvipNum(_G.__LastSupplyUCCost)
    if cost > 0 then return cost end
    cost = extractUCCostFromObj(buyInfo, 0)
    if cost > 0 then return cost end
    pcall(function()
        if type(buyInfo) ~= "table" or not StoreConst then return end
        local keys = {
            StoreConst.label_buy_param_price,
            StoreConst.label_buy_param_uc,
            StoreConst.label_buy_param_cost,
            StoreConst.label_buy_param_money,
            StoreConst.label_buy_param_final_price,
            "price", "uc", "cost", "needMoney", "finalPrice", "money",
        }
        for _, k in ipairs(keys) do
            if k ~= nil then
                local v = tonumber(buyInfo[k])
                if v and v > 0 then cost = lizardvipNum(v) break end
            end
        end
    end)
    return cost
end

local function addDropsToBag(dropList)
    if type(dropList) ~= "table" then return end
    pcall(function()
        local AM = rawget(_G, "AddOutfit")
        if not AM or not AM.getEntity or not AM.injectOne then return end
        local ent = AM.getEntity()
        if not ent then return end
        local n = 0
        for _, v in pairs(dropList) do
            local resID = tonumber(v.res_id or v.resid or v.itemId or v.itemid)
            local count = tonumber(v.count or 1) or 1
            if resID and resID > 0 then
                local ok = false
                pcall(function()
                    ok = AM.injectOne(ent, resID, nil, { addCount = count, markNew = true }) == true
                end)
                if ok then n = n + 1 end
            end
        end
        if n > 0 and AM.refreshWardrobe then
            pcall(function() AM.refreshWardrobe(true) end)
        end
    end)
end

local function fakeCrateOpen(buyInfo, isTenBuy)
    buyInfo = buyInfo or {}

    local tabId = buyInfo[StoreConst.label_buy_param_tab_id]
        or buyInfo[StoreConst.label_buy_param_id]
        or buyInfo[1]
    local openCount = tonumber(buyInfo[StoreConst.label_buy_param_count]) or 1
    if isTenBuy == true or openCount == 10 then
        openCount = 10
    else
        openCount = 1
    end

    local pool = getCratePool(tabId)
    if #pool == 0 then return end

    -- REAL DEDUCTION before giving rewards
    local cost = resolveCrateUCCost(buyInfo, openCount, tabId)
    if cost > 0 then
        spendFakeUC(cost)
        _G.__LastSupplyUCCost = 0
    end

    local item_list = {}
    local bagList = {}
    for i = 1, openCount do
        local sel = pickFromPool(pool)
        table.insert(item_list, {
            itemid = sel.itemId,
            count = sel.count or 1,
            valid_hours = 0,
        })
        table.insert(bagList, {
            res_id = sel.itemId,
            count = sel.count or 1,
        })
    end

    addDropsToBag(bagList)

    pcall(function()
        local ShopSystem = require("client.logic.shop.logic_shop")
        ShopSystem.on_open_pandora_chest_rsp(item_list, {}, { shop_count = openCount })
    end)

    pcall(function()
        EventSystem:postEvent(EVENTTYPE_STORE_DATA, EVENTID_SUPPLY_BUY, tabId, {}, nil)
    end)
end

-- payment_uc hooks
pcall(function()
    local payment_uc = require("client.slua.logic.supply.supply_payment.playment_type.payment_uc")
    payment_uc.CheckEnough = function(self, ...)
        captureSupplyUCCost(self, ...)
        return true
    end
    payment_uc.PopupPaymentTips = function(self, ...)
        captureSupplyUCCost(self, ...)
        self:ExecutionPayment()
    end
    if not payment_uc.__ucExecHooked and type(payment_uc.ExecutionPayment) == "function" then
        payment_uc.__ucExecHooked = true
        local origExec = payment_uc.ExecutionPayment
        payment_uc.ExecutionPayment = function(self, ...)
            captureSupplyUCCost(self, ...)
            return origExec(self, ...)
        end
    end
end)

-- store_supply_manager hook
pcall(function()
    local store_supply_manager = ModuleManager.GetModule(ModuleManager.CommonModuleConfig.store_supply_manager)
    if not store_supply_manager or store_supply_manager.__crateFake then return end
    store_supply_manager.__crateFake = true
    store_supply_manager.buy_shop_by_id_req = function(self, params, isTenBuy)
        fakeCrateOpen(params or {}, isTenBuy)
    end
end)

-- StoreHandler hook
pcall(function()
    local StoreHandler = require("client.network.Protocol.StoreHandler")
    if StoreHandler.__crateFake then return end
    StoreHandler.__crateFake = true
    StoreHandler.send_buy_shop_by_id_req = function(params, isTenBuy)
        fakeCrateOpen(params or {}, isTenBuy)
    end
end)

-- ============================================================
-- XSUIT DRAW
-- ============================================================
function FakeXSuitDrawNow(cost_times, pool_id)
    local count = tonumber(cost_times) or 10
    if count ~= 1 and count ~= 10 then
        count = (count > 1) and 10 or 1
    end

    local pool = {}
    pcall(function()
        local act = ModuleManager.GetModule(ModuleManager.JumpModuleConfig.logic_xsuit_activity)
        if not act then return end
        local info = act.GetDrawPoolInfo and act:GetDrawPoolInfo()
        local sid = pool_id or (act.GetSelectPoolID and act:GetSelectPoolID()) or act.SelectPoolID
        if sid and type(info) == "table" then
            local raw = info[sid]
            if type(raw) == "table" then
                for _, v in pairs(raw) do
                    if type(v) == "table" then
                        local id = tonumber(v.itemid or v.itemId or v.resid or v.res_id)
                        if id and id > 0 then
                            pool[#pool + 1] = {
                                itemId = id,
                                count = tonumber(v.count or 1) or 1,
                                weight = tonumber(v.weight or v.award_weight or 1) or 1,
                            }
                        end
                    end
                end
            end
        end
    end)
    if #pool == 0 then
        pcall(function() EventSystem:postEvent(EVENTTYPE_XSUIT, EVENTID_XSUIT_SPIN_SHOWORHIDE_MASK, false) end)
        return false
    end

    -- Real spend for XSuit too
    pcall(function()
        local act = ModuleManager.GetModule(ModuleManager.JumpModuleConfig.logic_xsuit_activity)
        local price = 0
        if act and act.GetDrawCost then
            local ok, v = pcall(function() return act:GetDrawCost(count) end)
            if ok then price = tonumber(v) or 0 end
        end
        if price <= 0 then price = count == 10 and 540 or 60 end
        spendFakeUC(price)
    end)

    local totalW = 0
    for i = 1, #pool do totalW = totalW + (pool[i].weight or 1) end
    local item_list, bag = {}, {}
    for i = 1, count do
        local r = math.random(1, totalW)
        local c, sel = 0, pool[#pool]
        for j = 1, #pool do
            c = c + (pool[j].weight or 1)
            if r <= c then sel = pool[j] break end
        end
        local id = sel.itemId
        item_list[#item_list + 1] = {
            itemid = id, resid = id, res_id = id,
            count = sel.count or 1, valid_hours = 0, expire_ts = 0,
        }
        bag[#bag + 1] = { res_id = id, count = sel.count or 1, valid_hours = 0 }
    end
    addDropsToBag(bag)
    pcall(function()
        EventSystem:postEvent(EVENTTYPE_XSUIT, EVENTID_XSUIT_SPIN_DRAW_RSP, item_list, {})
        EventSystem:postEvent(EVENTTYPE_XSUIT, EVENTID_XSUIT_SPIN_SHOWORHIDE_MASK, false)
        EventSystem:postEvent(EVENTTYPE_XSUIT, EVENTID_XSUIT_DRAW_ACTIVITY_UPDATE)
    end)
    return true
end

pcall(function()
    local XSuitHandler = require("client.network.Protocol.XSuitHandler")
    if XSuitHandler and not XSuitHandler.__xsuitFakeDrawHooked then
        XSuitHandler.__xsuitFakeDrawHooked = true
        XSuitHandler.send_draw_gold_dress_req = function(cost_times, currency_id, voucher_id, pool_id)
            pcall(function() EventSystem:postEvent(EVENTTYPE_XSUIT, EVENTID_XSUIT_SPIN_SHOWORHIDE_MASK, true) end)
            FakeXSuitDrawNow(cost_times, pool_id)
        end
    end
    local LogicXSuit = require("client.slua.logic.XSuit.logic_xsuit")
    if LogicXSuit and not LogicXSuit.__xsuitFakeDrawHooked then
        LogicXSuit.__xsuitFakeDrawHooked = true
        LogicXSuit.draw_gold_dress_req = function(cost_times, currency_id, coupon_id, pool_id)
            pcall(function() EventSystem:postEvent(EVENTTYPE_XSUIT, EVENTID_XSUIT_SPIN_SHOWORHIDE_MASK, true) end)
            FakeXSuitDrawNow(cost_times, pool_id)
        end
    end
end)

-- ============================================================
-- LUCKY DRAW
-- ============================================================
pcall(function()
    local LS = require("client.slua.logic.lobby_activity.logic_luckyback_activity")
    LS.SetIsShowAnimation(true)
    LS.do_one_draw_back_by_activity_req = function(draw_type, coupon_id)
        local playerData = LS.playerData
        local price = (draw_type == 1) and (playerData.oneDrawFinalPrice or 40) or (playerData.tenDrawFinalPrice or 400)
        local itemCount = (draw_type == 1) and 1 or 10
        price = lizardvipNum(price)

        spendFakeUC(price)

        local pool = LS.poolItemConfig
        if not pool or #pool == 0 then return end
        local totalWeight = 0
        for _, v in ipairs(pool) do totalWeight = totalWeight + (v.award_weight or 1) end

        LS.dropList = {}
        LS.decomposeList = {}
        for i = 1, itemCount do
            local rand = math.random(1, math.max(1, totalWeight))
            local cumulative, selected = 0, pool[#pool]
            for _, v in ipairs(pool) do
                cumulative = cumulative + (v.award_weight or 1)
                if rand <= cumulative then selected = v break end
            end
            table.insert(LS.dropList, {
                res_id = selected.itemId,
                count = selected.itemCount or 1,
                valid_hours = 0,
                expire_ts = 0,
                pos_id = selected.posId,
            })
        end

        addDropsToBag(LS.dropList)

        if draw_type == 1 or #LS.dropList == 1 then
            EventSystem:postEvent(EVENTTYPE_ACTIVITY, EVENTID_LUCKYBACK_DARW_ONE_ANIMATION)
        else
            EventSystem:postEvent(EVENTTYPE_ACTIVITY, EVENTID_LUCKYBACK_DARW_TEN_ANIMATION)
        end
        EventSystem:postEvent(EVENTTYPE_ACTIVITY, EVENTID_LUCKYBACK_STATUS_CHANGE)
        EventSystem:postEvent(EVENTTYPE_ACTIVITY, EVENTID_LUCKYBACK_REFRESH)
    end
end)

print("[UC Crate Spin] Loaded — UC Spoof + Crates Real Deduction Active")

end

-- ============================================================
-- 2. PROFILE DISPLAY: ACCOUNT LEVEL + RANK (CONQUEROR / LEGEND) + COLLECTION
-- ============================================================
-- [LFIX] own function scope: file-scope already held 183 locals, this block added 18 -> 201 (limit 200)
xpcall(function()

local CONFIG = {
    PLAYER_LEVEL = 97,              -- Account Level (Yahan se change karein)
    CURRENT_SEGMENT = 801,          -- 801 = Conqueror, 803+ = Legend
    CURRENT_RATING  = 6890,         -- Rank Points
    CONQUEROR_STARS = 27,           -- Stars
    LEGEND_MODE     = false,        -- Set true to force Legend display
    
    COLLECTION_LEVEL = 91,          -- Collection Level
    COLLECTION_DAN   = 91,          -- Collection Tier
    COLLECTION_NAME = "Collection Champion", 
    COLLECTION_SCORE = 20000,       -- Collection Score
}

_G.ProfileDisplay = _G.ProfileDisplay or {}
_G.ProfileDisplay.Config = CONFIG

local SEGMENT_TYPE = {
    solo = 1, double = 2, team = 3,
    fpp_solo = 4, fpp_double = 5, fpp_team = 6,
}
local ZONE_COUNT = 6
local RANK_MODES = { "solo", "duo", "squad", "fppsolo", "fppduo", "fppsquad" }

local function is_self_uid(uid)
    if not DataMgr or not DataMgr.roleData then return false end
    return tonumber(uid) == tonumber(DataMgr.roleData.uid)
end

-- ============================================================
-- ACCOUNT LEVEL
-- ============================================================
local function apply_level_data()
    if not DataMgr or not DataMgr.roleData then return end
    DataMgr.roleData.level = CONFIG.PLAYER_LEVEL

    pcall(function()
        local ModuleManager = require("client.module_framework.ModuleManager")
        local lp = ModuleManager.GetModule(ModuleManager.LobbyModuleConfig.logic_profile)
        if not lp or not lp.GetLocalProfile then return end
        local uid = DataMgr.roleData.uid
        local prof = lp:GetLocalProfile(uid)
        if prof then prof.level = CONFIG.PLAYER_LEVEL end
    end)

    pcall(function()
        local RS = require("client.logic.roleinfo.logic_roleinfo")
        local pb = RS and RS.PersonalBasicInfo
        if pb then
            if pb.level ~= nil then pb.level = CONFIG.PLAYER_LEVEL end
            if pb.role_level ~= nil then pb.role_level = CONFIG.PLAYER_LEVEL end
            if pb.Level ~= nil then pb.Level = CONFIG.PLAYER_LEVEL end
        end
    end)
end

-- ============================================================
-- RANK (CONQUEROR / LEGEND)
-- ============================================================
local function get_effective_segment()
    if CONFIG.LEGEND_MODE then
        return 803
    end
    return CONFIG.CURRENT_SEGMENT
end

local function get_star_rating()
    if tonumber(get_effective_segment()) < 801 then return 0 end
    return tonumber(CONFIG.CURRENT_RATING) or 0
end

local function build_zone_segments(seg)
    return {
        [SEGMENT_TYPE.solo]       = seg,
        [SEGMENT_TYPE.double]     = seg,
        [SEGMENT_TYPE.team]       = seg,
        [SEGMENT_TYPE.fpp_solo]   = seg,
        [SEGMENT_TYPE.fpp_double] = seg,
        [SEGMENT_TYPE.fpp_team]   = seg,
    }
end

local function build_allzone_segment(seg)
    local t = {}
    for z = 1, ZONE_COUNT do
        t[z] = build_zone_segments(seg)
    end
    return t
end

local function build_rankdata(rating)
    local rd = {}
    local entry = { rank_rating = rating }
    for z = 1, ZONE_COUNT do
        rd[z] = {}
        for _, mode in ipairs(RANK_MODES) do
            rd[z][mode] = entry
        end
    end
    return rd
end

local function apply_rank_data()
    if not DataMgr or not DataMgr.roleData then return end
    local rd = DataMgr.roleData
    local seg = get_effective_segment()
    local rating = get_star_rating()

    rd.segment = rd.segment or {}
    rd.segment.solo       = seg
    rd.segment.double     = seg
    rd.segment.team       = seg
    rd.segment.fpp_solo   = seg
    rd.segment.fpp_double = seg
    rd.segment.fpp_team   = seg

    rd.allzoneSegment = build_allzone_segment(seg)
    rd.rankdata = build_rankdata(rating)

    DataMgr.isSeasonStarOpen = true
    rd.is_season_star_open = true

    if rd.legendary_badge ~= nil then
        rd.legendary_badge = CONFIG.LEGEND_MODE and true or rd.legendary_badge
    end

    pcall(function()
        local SeasonSystem = require("client.logic.season.logic_season")
        if SeasonSystem and SeasonSystem.segment and SeasonSystem.segment.team then
            SeasonSystem.segment.team.level = seg
            SeasonSystem.segment.team.rating = rating
        end
    end)

    pcall(function()
        local SeasonHandler = require("client.network.Protocol.SeasonHandler")
        if SeasonHandler then
            SeasonHandler.rank_rating = rating
        end
    end)

    pcall(function()
        if DataMgr.maxSegmentSquad then
            DataMgr.maxSegmentSquad.SegmentLevel = seg
            DataMgr.maxSegmentSquad.zoneid = 1
        end
    end)

    pcall(function()
        if EventSystem and EVENTTYPE_ROLEINFO and EVENTID_ROLEINFO_UPDATE_ROLEINFO then
            EventSystem:postEvent(EVENTTYPE_ROLEINFO, EVENTID_ROLEINFO_UPDATE_ROLEINFO)
        end
    end)
end

-- ============================================================
-- COLLECTION LEVEL
-- ============================================================
local function get_collect_module()
    local mm = _G.ModuleManager
    if not mm then
        for _, mod in pairs(package.loaded or {}) do
            if type(mod) == "table" and mod.GetModule and mod.LobbyModuleConfig
                and mod.LobbyModuleConfig.collect_module then
                mm = mod
                break
            end
        end
    end
    if mm and mm.GetModule and mm.LobbyModuleConfig then
        local ok, cm = pcall(mm.GetModule, mm, mm.LobbyModuleConfig.collect_module)
        if ok and cm then return cm end
    end
    for _, mod in pairs(package.loaded or {}) do
        if type(mod) == "table" and mod.GetLevelDataByScore and mod.GetSeasonLevelByScore then
            return mod
        end
    end
    return nil
end

local function patch_collect_module(mod)
    if not mod or rawget(mod, "_ProfDispCollectPatched") then return false end
    rawset(mod, "_ProfDispCollectPatched", true)

    if mod.GetLevelDataByScore then
        rawset(mod, "GetLevelDataByScore", function(self, score, isSeason)
            return CONFIG.COLLECTION_LEVEL, CONFIG.COLLECTION_NAME, CONFIG.COLLECTION_DAN
        end)
    end
    if mod.GetSeasonLevelByScore then
        rawset(mod, "GetSeasonLevelByScore", function(self, score, seasonId)
            return CONFIG.COLLECTION_LEVEL, true, CONFIG.COLLECTION_NAME
        end)
    end
    if mod.GetCollectScoreByCollectData then
        rawset(mod, "GetCollectScoreByCollectData", function(self, collect_data)
            return CONFIG.COLLECTION_SCORE, CONFIG.COLLECTION_SCORE
        end)
    end

    local cd = rawget(mod, "collect_data")
    if cd and type(cd) == "table" then
        rawset(cd, "total_score", CONFIG.COLLECTION_SCORE)
        if not rawget(cd, "season_score") then rawset(cd, "season_score", {}) end
        local season = (rawget(mod, "GetSeasonId") and mod:GetSeasonId()) or 1
        if type(cd.season_score) == "table" then
            cd.season_score[season] = CONFIG.COLLECTION_SCORE
        end
        rawset(cd, "cur_season_collect_score", CONFIG.COLLECTION_SCORE)
    end

    if mod.OnGetMainData then
        local orig = mod.OnGetMainData
        rawset(mod, "OnGetMainData", function(self, err_code, data, param)
            if data and type(data) == "table" then
                rawset(data, "total_score", CONFIG.COLLECTION_SCORE)
                if not rawget(data, "season_score") then rawset(data, "season_score", {}) end
                local season = (rawget(self, "GetSeasonId") and self:GetSeasonId()) or 1
                if type(data.season_score) == "table" then
                    data.season_score[season] = CONFIG.COLLECTION_SCORE
                end
                rawset(data, "cur_season_collect_score", CONFIG.COLLECTION_SCORE)
            end
            orig(self, err_code, data, param)
        end)
    end
    return true
end

local function inject_collect_data()
    local cm = get_collect_module()
    if cm then
        local cd = rawget(cm, "collect_data")
        if cd and type(cd) == "table" then
            rawset(cd, "total_score", CONFIG.COLLECTION_SCORE)
            if not rawget(cd, "season_score") then rawset(cd, "season_score", {}) end
            local season = (rawget(cm, "GetSeasonId") and cm:GetSeasonId()) or 1
            if type(cd.season_score) == "table" then
                cd.season_score[season] = CONFIG.COLLECTION_SCORE
            end
            rawset(cd, "cur_season_collect_score", CONFIG.COLLECTION_SCORE)
        end
    end

    if DataMgr and DataMgr.roleData then
        if not DataMgr.roleData.brief_collect_data then
            DataMgr.roleData.brief_collect_data = {}
        end
        DataMgr.roleData.brief_collect_data.total_score = CONFIG.COLLECTION_SCORE
        DataMgr.roleData.brief_collect_data.cur_season_collect_score = CONFIG.COLLECTION_SCORE
    end
end

local function hook_collect_handler()
    local handler = package.loaded["client.network.Protocol.CollectHandler"]
    if not handler then
        pcall(require, "client.network.Protocol.CollectHandler")
        handler = package.loaded["client.network.Protocol.CollectHandler"]
    end
    if handler and handler.on_get_collect_sys_main_data_rsp
        and not rawget(handler, "_ProfDispCollectHandler") then
        rawset(handler, "_ProfDispCollectHandler", true)
        local orig = handler.on_get_collect_sys_main_data_rsp
        handler.on_get_collect_sys_main_data_rsp = function(err_code, collect_data, param)
            if collect_data and type(collect_data) == "table" then
                rawset(collect_data, "total_score", CONFIG.COLLECTION_SCORE)
                rawset(collect_data, "cur_season_collect_score", CONFIG.COLLECTION_SCORE)
                local ss = rawget(collect_data, "season_score")
                if type(ss) == "table" then
                    for k in pairs(ss) do ss[k] = CONFIG.COLLECTION_SCORE end
                else
                    rawset(collect_data, "season_score", {
                        [1] = CONFIG.COLLECTION_SCORE,
                        [2] = CONFIG.COLLECTION_SCORE,
                    })
                end
            end
            return orig(err_code, collect_data, param)
        end
    end
end

local function apply_collection_data()
    hook_collect_handler()
    local cm = get_collect_module()
    if cm then patch_collect_module(cm) end
    for _, mod in pairs(package.loaded or {}) do
        if type(mod) == "table" and mod.GetLevelDataByScore and mod.GetSeasonLevelByScore then
            patch_collect_module(mod)
        end
    end
    inject_collect_data()
end

-- ============================================================
-- MASTER APPLY
-- ============================================================
local function apply_all()
    pcall(apply_level_data)
    pcall(apply_rank_data)
    pcall(apply_collection_data)
end
_G.ProfileDisplay.Apply = apply_all

-- ============================================================
-- PUBLIC SETTERS
-- ============================================================
_G.ProfileDisplay.SetLevel = function(lvl)
    CONFIG.PLAYER_LEVEL = tonumber(lvl) or CONFIG.PLAYER_LEVEL
    apply_level_data()
end

_G.ProfileDisplay.SetRank = function(seg, rating)
    CONFIG.CURRENT_SEGMENT = tonumber(seg) or CONFIG.CURRENT_SEGMENT
    CONFIG.CURRENT_RATING  = tonumber(rating) or CONFIG.CURRENT_RATING
    if CONFIG.CURRENT_SEGMENT < 801 then
        CONFIG.LEGEND_MODE = false
    end
    apply_rank_data()
end

_G.ProfileDisplay.SetConqueror = function(rating, stars)
    CONFIG.CURRENT_SEGMENT = 801
    CONFIG.CURRENT_RATING  = tonumber(rating) or CONFIG.CURRENT_RATING
    CONFIG.CONQUEROR_STARS = tonumber(stars) or CONFIG.CONQUEROR_STARS
    CONFIG.LEGEND_MODE     = false
    apply_rank_data()
end

_G.ProfileDisplay.SetLegend = function(rating)
    CONFIG.CURRENT_SEGMENT = 801
    CONFIG.CURRENT_RATING  = tonumber(rating) or CONFIG.CURRENT_RATING
    CONFIG.LEGEND_MODE     = true
    apply_rank_data()
end

_G.ProfileDisplay.SetCollection = function(level, score, name)
    CONFIG.COLLECTION_LEVEL = tonumber(level) or CONFIG.COLLECTION_LEVEL
    CONFIG.COLLECTION_DAN   = CONFIG.COLLECTION_LEVEL
    CONFIG.COLLECTION_SCORE = tonumber(score) or CONFIG.COLLECTION_SCORE
    if name then CONFIG.COLLECTION_NAME = tostring(name) end
    apply_collection_data()
end

-- ============================================================
-- AUTO-REAPPLY (survives server refresh + profile open)
-- ============================================================
pcall(function()
    local ticker = require("common.time_ticker")
    if ticker and ticker.AddTimerLoop then
        local function lobbyOnly(fn)
            return function()
                local okF, inFight = pcall(function()
                    return GameStatus and GameStatus.IsInFightingStatus and GameStatus.IsInFightingStatus()
                end)
                if okF and inFight then return end
                pcall(fn)
            end
        end
        ticker.AddTimerLoop(3, lobbyOnly(apply_all), -1, 3)
    end
end)

apply_all()

print(string.format(
    "[ProfileDisplay] Level=%d Segment=%d Rating=%d Legend=%s Collection=%d/%d",
    CONFIG.PLAYER_LEVEL, get_effective_segment(), CONFIG.CURRENT_RATING,
    tostring(CONFIG.LEGEND_MODE), CONFIG.COLLECTION_LEVEL, CONFIG.COLLECTION_SCORE
))

end, function(e) print('[ProfileDisplay] ERROR: ' .. tostring(e)) end) -- [LFIX]

-- ============================================================
-- 3. FAKE FRIEND LIST SPOOF
-- ============================================================
pcall(function()
    _G.FakeFriendIDs = {
        523442956, 5587557062, 5818541383, 5249981642, 5216804941,
        5148652918, 5102101549, 5466455258, 5216953998, 5249175905,
        559804335, 5194623653, 5143921876, 5120239889, 5586965216,
        5339192620, 5200865910, 5210029111, 5123160209,
        534270466, 5207014389, 513620054, 6216039831
    }

    function _G.InjectFakeFriends()
        pcall(function()
            local logic_profile_get_wrap = require("client.network.Protocol.FriendApplyHandler")
            if logic_profile_get_wrap and logic_profile_get_wrap.on_auto_add_inner_friend_notify then
                local ids = _G.FakeFriendIDs
                for _, PlayerID in ipairs(ids) do
                    xpcall(function()
                        logic_profile_get_wrap.on_auto_add_inner_friend_notify(PlayerID)
                    end, function(err) end)
                end
            end
        end)
    end

    _G.InjectFakeFriends()

    pcall(function()
        local tt = _G.Mytimer_ticker or require("common.time_ticker")
        if tt and tt.AddTimerLoop and not _G._fakeFriendsTimer then
            _G._fakeFriendsTimer = true
            tt.AddTimerLoop(10, function()
                local inLobby = true
                pcall(function()
                    inLobby = UIManager.GetUI(UIManager.UI_Config.Lobby_Main_UIBP) ~= nil
                end)
                if inLobby then pcall(_G.InjectFakeFriends) end
            end, -1, 10)
        end
    end)
    print("[Fake Friends] Loaded!")
end)

local class = require("class")
local CCharacterBase = require("GameLua.GameCore.Framework.CharacterBase")
local CBRPlayerCharacterBase = class(CCharacterBase, nil, BRPlayerCharacterBase)
return require("combine_class").DeclareFeature(CBRPlayerCharacterBase, {
  {
    SkyTransition = "GameLua.Mod.BaseMod.Gameplay.Feature.SkyControl.PlayerCharacterSkyTransitionFeature"
  },
  {
    CarryDeadBoxFeature = "GameLua.Mod.Library.GamePlay.Feature.CarryDeadBoxFeature"
  },
  {
    SpecialSuitFeature = "GameLua.Mod.Library.GamePlay.Feature.SpecialSuitFeature"
  },
  {
    TeleportPawnFeature = "GameLua.Mod.Library.GamePlay.Feature.TeleportPawnFeature"
  },
  {
    LifterControl = "GameLua.Mod.BaseMod.Gameplay.Feature.Player.CharacterLifterControlFeature"
  },
  {
    FinalKillEffect = "GameLua.Mod.BaseMod.Gameplay.Feature.Player.PlayerCharacterFinalKillEffectFeature"
  },
  {
    CampFeature = "GameLua.Mod.BaseMod.GamePlay.Feature.Camp.PlayerCharacterCampFeature"
  },
  {
    BuildSkateFeature = "GameLua.Mod.BaseMod.GamePlay.Feature.PlayerCharacterBuildVehicleFeature"
  },
  {
    CommonBornlandTransformFeature = "GameLua.Mod.BaseMod.GamePlay.Feature.HeroPropFeature.CommonBornlandTransformFeature"
  },
  {
    ParachuteFormation = "GameLua.Mod.BaseMod.GamePlay.Feature.ParachuteFormationFeature"
  },
  {
    SpiderSenseFootprintFeature = "GameLua.Mod.Library.GamePlay.Feature.SpiderSenseFootprintFeature"
  },
  {
    GeneralShowSpotFeature = "GameLua.Mod.BRMod.Gameplay.Feature.PlayerCharacterGeneralShowSpotFeature"
  }
}, "BRPlayerCharacterBase")
