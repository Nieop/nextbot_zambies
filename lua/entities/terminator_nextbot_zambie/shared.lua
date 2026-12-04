AddCSLuaFile()

ENT.Base = "terminator_nextbot"
DEFINE_BASECLASS( ENT.Base )
ENT.PrintName = "Zombie"
ENT.Spawnable = false
list.Set( "NPC", "terminator_nextbot_zambie", {
    Name = "Zombie",
    Class = "terminator_nextbot_zambie",
    Category = "Nextbot Zambies",
} )

terminator_Extras.zambieBaseCoroutineThresh = terminator_Extras.baseCoroutineThresh / 80

ENT.CoroutineThresh = terminator_Extras.zambieBaseCoroutineThresh
ENT.ThreshMulIfDueling = 3 -- thresh is multiplied by this amount if we're closer than DuelEnemyDist
ENT.ThreshMulIfClose = 1.5 -- if we're closer than DuelEnemyDist * 2
ENT.MaxPathingIterations = 2500

ENT.isTerminatorHunterChummy = "zambies"
ENT.Term_NPCCLASS = CLASS_ZOMBIE

ENT.JumpHeight = 80
ENT.Term_Leaps = false
ENT.Term_LeapMinimizesHeight = true -- zombies should always leap as low as possible
ENT.DefaultStepHeight = 18
ENT.StandingStepHeight = ENT.DefaultStepHeight * 1 -- used in crouch toggle in motionoverrides
ENT.CrouchingStepHeight = ENT.DefaultStepHeight * 0.9
ENT.StepHeight = ENT.StandingStepHeight
ENT.PathGoalToleranceFinal = 50
ENT.SpawnHealth = 100
ENT.AimSpeed = 300
ENT.WalkSpeed = 50
ENT.MoveSpeed = 150
ENT.RunSpeed = 250
ENT.AccelerationSpeed = 750
ENT.InformRadius = 20000

ENT.CanUseStuff = nil

ENT.FistDamageMul = 0.35
ENT.NoAnimLayering = nil -- this is what makes it stop moving forward when attacking
ENT.DuelEnemyDist = 450
ENT.CloseEnemyDistance = 500

ENT.CanFindWeaponsOnTheGround = false
ENT.TERM_WEAPON_PROFICIENCY = WEAPON_PROFICIENCY_POOR

ENT.DoMetallicDamage = false -- metallic fx like bullet ricochet sounds
ENT.MetallicMoveSounds = false
ENT.ReallyStrong = false
ENT.ReallyHeavy = false
ENT.DontDropPrimary = true
ENT.CanSwim = true
ENT.BreathesAir = true

ENT.LookAheadOnlyWhenBlocked = nil
ENT.alwaysManiac = nil -- always create feuds between us and other terms/supercops, when they damage us
ENT.HasFists = true
ENT.IsTerminatorZambie = true

ENT.frenzyBoredomEnts = {}
ENT.zamb_nextRandomFrenzy = 0
ENT.zamb_BrainsChance = 20
ENT.zamb_NextPathAttempt = 0

ENT.IsFodder = true
ENT.IsStupid = true
ENT.CanSpeak = true -- enable speaking thinker
ENT.HasBrains = false -- default to no brains

ENT.FriendlyFireMul = 0.01

local ZAMBIE_MODEL = "models/player/zombie_classic.mdl"
ENT.ARNOLD_MODEL = ZAMBIE_MODEL
ENT.TERM_MODELSCALE = function() return math.Rand( 0.95, 1.05 ) end
ENT.MyPhysicsMass = 80

ENT.TERM_FISTS = "weapon_term_zombieclaws"

ENT.MySpecialActions = {
    ["call"] = {
        inBind = IN_RELOAD,
        drawHint = true,
        name = "Call",
        desc = "Let out your anger in a loud call.",
        ratelimit = 4, -- seconds between uses
        svAction = function( _drive, _driver, bot )
            bot:ZAMB_AngeringCall( true, 1, true )

        end,
    }
}

if CLIENT then
    language.Add( "terminator_nextbot_zambie", ENT.PrintName )

    function ENT:AdditionalClientInitialize()
        local myColor = Vector( math.Rand( 0.1, 1 ), math.Rand( 0, 0.5 ), math.Rand( 0, 0.1 ) )
        --https://github.com/Facepunch/garrysmod/blob/master/garrysmod/lua/matproxy/player_color.lua
        self.GetPlayerColor = function()
            return myColor

        end
    end

    return

end

local entMeta = FindMetaTable( "Entity" )

local coroutine_yield = coroutine.yield

CreateConVar( "zambie_nextbot_forcedmodel", ZAMBIE_MODEL, bit.bor( FCVAR_ARCHIVE ), "Override the supercop nextbot's spawned-in model. Model needs to be rigged for player movement" )

local function zambieModel()
    local convar = GetConVar( "zambie_nextbot_forcedmodel" )
    local model = ZAMBIE_MODEL
    if convar then
        local varModel = convar:GetString()
        if varModel and util.IsValidModel( varModel ) then
            model = varModel

        end
    end
    return model

end

if not zambieModel() then
    RunConsoleCommand( "zambie_nextbot_forcedmodel", ZAMBIE_MODEL )

end

ENT.Models = { ZAMBIE_MODEL }

function ENT:canDoRun()
    if self.forcedShouldWalk and self.forcedShouldWalk > CurTime() then return end
    if self.isInTheMiddleOfJump then return end
    local nearObstacleBlockRunning = self.nearObstacleBlockRunning or 0
    if nearObstacleBlockRunning > CurTime() and not self.IsSeeEnemy then return end
    local area = self:GetCurrentNavArea()
    if not IsValid( area ) then return end
    if area:HasAttributes( NAV_MESH_CLIFF ) then return end
    if area:HasAttributes( NAV_MESH_CROUCH ) then return end
    local nextArea = self:GetNextPathArea()
    if self:getMaxPathCurvature( nil, area, self.MoveSpeed ) > 0.45 then return end
    if self:confinedSlope( area, nextArea ) == true then return end
    if not IsValid( nextArea ) then return true end
    local myPos = self:GetPos()
    if myPos:DistToSqr( nextArea:GetClosestPointOnArea( myPos ) ) > ( self.MoveSpeed * 1.25 ) ^ 2 then return true end
    if nextArea:HasAttributes( NAV_MESH_CLIFF ) then return end
    if nextArea:HasAttributes( NAV_MESH_CROUCH ) then return end
    local minSizeNext = math.min( nextArea:GetSizeX(), nextArea:GetSizeY() )
    if minSizeNext < 25 then return end
    return true

end

function ENT:shouldDoWalk()
    if self.forcedShouldWalk and self.forcedShouldWalk > CurTime() then return true end

    local area = self:GetCurrentNavArea()
    if not area then return end
    if not area:IsValid() then return end
    local minSize = math.min( area:GetSizeX(), area:GetSizeY() )
    if minSize < 45 then return true end
    local nextArea = self:GetNextPathArea()
    if self:confinedSlope( area, nextArea ) then return true end
    if self:getMaxPathCurvature( nil, area, self.WalkSpeed, true ) > 0.85 then return true end
    if not nextArea then return end
    if not nextArea:IsValid() then return end
    return true

end

-- bodies rot where zombies die, flies gather, the smart ones steer clear
if SERVER then
    local up = Vector( 0, 0, 1 )
    terminator_Extras.term_Heat.RegisterLayer( "zamb_rot", {
        hotSpot = true,
        onThink = function( state )
            local hotSpot = state.hotSpot
            local rot = state.hotSpotHeat
            if not IsValid( hotSpot ) or rot <= 5 then return end

            local sndPos = hotSpot:GetRandomPoint() + up * math.random( 5, 25 )
            sound.Play( "ambient/creatures/flies" .. math.random( 1, 5 ) .. ".wav", sndPos, 75 + rot / 8, math.random( 95, 105 ) )

        end,
    } )
end

ENT.HeatAvoidance = { zamb_rot = 1, term_deaths = 0, term_hurt = 0 } -- rot already covers it
ENT.zamb_RotAvoidance = 1 -- 0 to not care about body smell

function ENT:GetHeatSensitivity( myTbl, layerName )
    if layerName ~= "zamb_rot" then return BaseClass.GetHeatSensitivity( self, myTbl, layerName ) end
    if not myTbl.HasBrains then return 0 end
    return myTbl.zamb_RotAvoidance * ( self:GetCreationID() % 10 ) / 10 -- some care a lot, some not at all

end

local walkStart = ACT_HL2MP_WALK_ZOMBIE_01
local function randomWalk( ent )
    return walkStart + ( ent:GetCreationID() % 4 )

end

local IdleActivity = ACT_HL2MP_IDLE_ZOMBIE
ENT.IdleActivity = IdleActivity
ENT.IdleActivityTranslations = {
    [ACT_MP_STAND_IDLE]                 = IdleActivity,
    [ACT_MP_WALK]                       = randomWalk,
    [ACT_MP_RUN]                        = IdleActivity + 2,
    [ACT_MP_CROUCH_IDLE]                = ACT_HL2MP_IDLE_CROUCH,
    [ACT_MP_CROUCHWALK]                 = ACT_HL2MP_WALK_CROUCH,
    [ACT_MP_ATTACK_STAND_PRIMARYFIRE]   = IdleActivity + 5,
    [ACT_MP_ATTACK_CROUCH_PRIMARYFIRE]  = IdleActivity + 5,
    [ACT_MP_RELOAD_STAND]               = IdleActivity + 6,
    [ACT_MP_RELOAD_CROUCH]              = IdleActivity + 7,
    [ACT_MP_JUMP]                       = ACT_HL2MP_JUMP_FIST,
    [ACT_MP_SWIM]                       = ACT_HL2MP_SWIM,
    [ACT_LAND]                          = ACT_LAND,
}

ENT.zamb_CallAnim = nil
ENT.FistAttackAnim = ACT_GMOD_GESTURE_RANGE_ZOMBIE

function ENT:DoHardcodedRelations()
    self.term_HardCodedRelations = {
        ["npc_zombie"] = { D_LI, D_LI, 1000 },
        ["npc_zombie_torso"] = { D_LI, D_LI, 1000 },
        ["npc_headcrab"] = { D_LI, D_LI, 1000 },
        ["npc_fastzombie"] = { D_LI, D_LI, 1000 },
        ["npc_fastzombie_torso"] = { D_LI, D_LI, 1000 },
        ["npc_headcrab_fast"] = { D_LI, D_LI, 1000 },
        ["npc_poisonzombie"] = { D_LI, D_LI, 1000 },
        ["npc_headcrab_black"] = { D_LI, D_LI, 1000 },
        ["npc_zombine"] = { D_LI, D_LI, 1000 },
    }
end

function ENT:AdditionalInitialize()
    self:SetModel( zambieModel() )
    self:SetBodygroup( 1, 1 )

    self.nextInterceptTry = 0
    self.term_NextIdleTaunt = CurTime() + 2
    self.CanHearStuff = false
    local hasBrains = math.random( 1, 100 ) < self.zamb_BrainsChance
    if hasBrains then
        self.HasBrains = true
        self.CanHearStuff = true

    end

    self.TakesFallDamage = true
    self.HeightToStartTakingDamage = 200
    self.FallDamagePerHeight = 0.15
    self.DeathDropHeight = 1000
    self.zamb_IdleTauntInterval = nil -- overrides the taunt interval below
    self.walkedAreas = nil -- disables walked area logic, we're fodder, we dont need that

end

local cutoff = 35^2

function ENT:AdditionalThink()
    local cur = CurTime()
    if self.loco:GetVelocity():LengthSqr() > cutoff then
        self.term_NextIdleTaunt = cur + math.Rand( 0.25, 0.5 )
        return

    end
    if self.term_NextIdleTaunt > cur then return end

    local add = self.zamb_IdleTauntInterval or math.Rand( 1, 2 )
    self.term_NextIdleTaunt = cur + add

    self:RunTask( "ZambOnGrumpy" )

end

ENT.FootstepClomping = false
ENT.Term_FootstepMode = "custom" -- make it use the sounds defined below, as opposed to picking right sound for the material its standing on
ENT.Term_FootstepSoundWalking = {
    {
        path = "Zombie.ScuffLeft",
        lvl = 76,
    },
    {
        path = "Zombie.ScuffRight",
        lvl = 76,
    },
}
ENT.Term_FootstepSound = { -- running sounds
    {
        path = "Zombie.FootstepLeft",
        lvl = 85,
    },
    {
        path = "Zombie.FootstepRight",
        lvl = 85,
    },
}

local function angeringCallFunc( me, rate )

    me:RunTask( "ZambAngeringCall" )

    rate = rate or 1

    me:StopMoving()
    me:InvalidatePath( "angeringcall" )
    me.nextNewPath = CurTime() + ( 2 / rate )

    me.term_NextIdleTaunt = CurTime() + 8

    local callAnim = me.zamb_CallAnim or ACT_GMOD_GESTURE_TAUNT_ZOMBIE
    me:DoGesture( callAnim, 0.8 * rate, true )

    local filterAllPlayers = terminator_Extras.recipFilterAllTargetablePlayers() -- only play global sound for players who might fight us
    me:EmitSound( me.term_CallingSound, 120 + me.term_SoundLevelShift, math.random( 95, 105 ) + me.term_SoundPitchShift, 0.5, CHAN_STATIC, sndFlags, nil, filterAllPlayers )
    me:EmitSound( me.term_CallingSmallSound, 85 + me.term_SoundLevelShift, math.random( 75, 85 ) + me.term_SoundPitchShift, 1, CHAN_STATIC, sndFlags, nil )

    local myCallId = me.zamb_CallId
    local myHealth = me:Health()

    for _, ally in ipairs( me:GetNearbyAllies() ) do
        if not IsValid( ally ) then continue end
        local time = math.Rand( 1, 3 )
        if ally.HasBrains then
            time = 0.5

        end
        timer.Simple( time, function()
            if not IsValid( ally ) then return end
            local chainCall = ( not ally.HasBrains and ally:Health() > myHealth and math.random( 0, 100 ) < 55 ) or math.random( 0, 100 ) < 15
            if chainCall and ally.term_CallingSound and myCallId and ( not ally.zamb_CallId or ally.zamb_CallId < myCallId ) then
                ally:ZAMB_AngeringCall( true, 1, false )
                ally.zamb_CallId = myCallId

            else
                ally:Anger( math.random( 55, 75 ) )

            end
        end )
    end

    return true

end

function ENT:ZAMB_AngeringCall( doNow, rate, newCall )
    if not self.term_CallingSound then return end
    if newCall then
        self.zamb_CallId = CurTime()

    end
    if doNow then
        angeringCallFunc( self, rate )

    else
        self:Term_SpeakSound( "blarg", function( me ) angeringCallFunc( me, rate ) end )

    end
end

function ENT:ZAMB_NormalCall()
    local callAnim = self.zamb_CallAnim or ACT_GMOD_GESTURE_TAUNT_ZOMBIE
    if math.random( 1, 100 ) > 75 then
        self:DoGesture( callAnim, 1.1, true )

    else
        self:DoGesture( callAnim, 1.4, self.NoAnimLayering or false )

    end
    self:RejectPathUpdates( entMeta.GetTable( self ) )
    self:Term_SpeakSound( self.term_FindEnemySound )

end

local LEAP_ABANDON_TIME = 0.5 -- a wind up nobody's come back to in this long was abandoned

-- ZambBlockJumpToPos only stops new leaps, a wound up leap always fires.
function ENT:TryAndLeapTo( myTbl, leapPos )
    local cur = CurTime()
    -- our caller moved on mid wind up, don't spring it on the next one
    if myTbl.Zamb_LeapingPrepare and cur - myTbl.Zamb_LastTryAndLeap > LEAP_ABANDON_TIME then
        myTbl.Zamb_LeapingPrepare = nil

    end
    myTbl.Zamb_LastTryAndLeap = cur

    if myTbl.Zamb_NextLeap and myTbl.Zamb_NextLeap > cur then
        return

    end

    local canLeap = myTbl.loco:IsOnGround()
    local addMul = 1
    if myTbl.IsReallyAngry( self ) then
        addMul = 0.25

    end

    if canLeap and myTbl.Zamb_LeapingPrepare then
        if myTbl.Zamb_LeapingPrepare > cur or myTbl.IsGestureActive( self ) then
            return true

        end

        myTbl.JumpToPos( self, leapPos, math.min( myTbl.DistToEnemy, myTbl.JumpHeight ) )
        myTbl.Zamb_NextTryAndLeap = cur + math.Rand( 0, 20 ) * addMul

        myTbl.Zamb_LeapingPrepare = nil
        return true

    end

    if myTbl.RunTask( self, "ZambBlockJumpToPos" ) then return end

    if not myTbl.Zamb_NextTryAndLeap then
        myTbl.Zamb_NextTryAndLeap = cur + math.Rand( 0, 10 ) * addMul

    end

    local wantsToLeap = canLeap and ( myTbl.IsAngry( self ) and myTbl.DistToEnemy < myTbl.JumpHeight * 2 ) and ( myTbl.Unreachable or myTbl.Zamb_NextTryAndLeap < cur )
    if wantsToLeap then
        myTbl.Zamb_NextTryAndLeap = cur + math.Rand( 0, 10 ) * addMul
        local leapable = myTbl.CanJumpToPos( self, myTbl, leapPos, myTbl.DistToEnemy )
        if leapable then
            local add = math.Rand( 0.1, 0.25 )
            myTbl.Zamb_LeapingPrepare = cur + add
            myTbl.overrideCrouch = cur + add
            if not myTbl.IsReallyAngry( self ) then
                myTbl.ZAMB_NormalCall( self )

            end
            return true

        end
    end
end

function ENT:TryLeapAlongPath( myTbl, data )
    if myTbl.RunTask( self, "ZambBlockJumpToPos" ) then return end
    return BaseClass.TryLeapAlongPath( self, myTbl, data )

end

local nextZombieCall = 0
local nextLoneZombieCall = 0

ENT.zamb_LookAheadWhenRunning = true
ENT.FistAttackSpeedMul = 1.1
ENT.FistAttackAdditionalDelay = 0.12 -- every zombie's delay is tied to its speed and attack anim length, keeping the swing rate they were tuned at. D*(1-1/speed) - 0.1*(speed-1)
ENT.term_SoundPitchShift = 0
ENT.term_SoundLevelShift = 0

ENT.zamb_StayOutOfMeleeRange = nil -- never duels, never leaps at enemies, keeps its distance in movement_holdrange instead
ENT.zamb_StayOutOfMeleeRangeUnlessPushed = nil -- but an enemy that gets inside zamb_HoldRangeMin gets walked up to and fought, see ZAMB_UpdatePushed
ENT.zamb_HoldRangeMin = nil -- movement_holdrange backs off when its enemy is closer than this
ENT.zamb_HoldRangeMax = nil -- and closes in when they're farther, see ZAMB_CanHoldRangeHere

ENT.term_LoseEnemySound = "Zombie.Idle"
ENT.term_CallingSound = "ambient/creatures/town_zombie_call1.wav" -- false and we never call, allies' calls just anger us
ENT.term_CallingSmallSound = "npc/zombie/zombie_voice_idle6.wav"
ENT.term_FindEnemySound = "Zombie.Alert"
ENT.term_AttackSound = "Zombie.Alert"
ENT.term_AngerSound = "Zombie.Idle"
ENT.term_DamagedSound = "Zombie.Pain"
ENT.term_DieSound = "Zombie.Die"
ENT.term_JumpSound = "npc/zombie/foot1.wav"

ENT.IdleLoopingSounds = {}
ENT.AngryLoopingSounds = {
    "npc/zombie/moan_loop1.wav",
    "npc/zombie/moan_loop2.wav",
    "npc/zombie/moan_loop3.wav",
    "npc/zombie/moan_loop4.wav",

}

local CUTTING_MDLS = {
    ["models/props_junk/sawblade001a.mdl"] = true,
    ["models/props_c17/trappropeller_blade.mdl"] = true,
}

--local MEMORY_MEMORIZING = 1
--local MEMORY_INERT = 2
local MEMORY_BREAKABLE = 4
local MEMORY_VOLATILE = 8
--local MEMORY_THREAT = 16
--local MEMORY_WEAPONIZEDNPC = 32
--local MEMORY_DAMAGING = 64

ENT.MyClassTask = {
    StartsOnInitialize = true,
    ZambOnGrumpy = function( self, data )
        if not self.loco:IsOnGround() then return end

        local cur = CurTime()
        if self.HasBrains or not self.term_CallingSound or math.random( 1, 100 ) > 25 then
            self:Term_SpeakSound( self.term_FindEnemySound )
            return

        elseif nextZombieCall < cur and self.DistToEnemy > 750 and #self:GetNearbyAllies() >= 8 then
            nextZombieCall = cur + 40
            nextLoneZombieCall = cur + 120
            self:ZAMB_AngeringCall()

        elseif nextLoneZombieCall < CurTime() and self.DistToEnemy > 1000 then
            nextZombieCall = cur + 40
            nextLoneZombieCall = cur + 120
            self:ZAMB_AngeringCall()

        elseif self.DistToEnemy > 750 then
            self:ZAMB_NormalCall()

        end
    end,
    OnBlockingAlly = function( self, data, theAlly, sinceStarted )
        self:ZAMB_GetOutOfTheWay( entMeta.GetTable( self ) )

        local myOffset = self:GetCreationID() % 4
        myOffset = myOffset
        if self:IsCrouching() and sinceStarted >= myOffset then
            self:Anger( math.random( 5, 10 ) )

        elseif self.IsSeeEnemy then
            if self.DistToEnemy < 500 and sinceStarted >= myOffset then
                self:RunTask( "ZambOnGrumpy" )

            elseif sinceStarted >= myOffset then
                self:Anger( math.random( 5, 10 ) )

            end
        elseif sinceStarted >= myOffset then
            self:Anger( math.random( 1, 5 ) )

        end
    end,
    EnemyLost = function( self, data )
        self:Term_SpeakSound( self.term_LoseEnemySound )

    end,
    EnemyFound = function( self, data )
        self:RunTask( "ZambOnGrumpy" )

    end,
    OnAttack = function( self, data )
        self:Term_SpeakSound( self.term_AttackSound )

    end,
    OnJumpToPos = function( self, data, pos, height )
        self:ReallyAnger( 10 )
        self:Term_SpeakSoundNow( self.term_AttackSound )

    end,
    OnLandOnGround = function( self, data, landedOn, height )
        if not self.Term_Leaps then return end
        local add = ( height / 500 )
        if add <= 0 then return end
        self.Zamb_NextLeap = CurTime() + add

    end,
    OnAnger = function( self, data )
        if self.term_lastAngerSound and math.random( CurTime() - 10, CurTime() ) < self.term_lastAngerSound then return end
        self.term_lastAngerSound = CurTime()
        self:Term_SpeakSound( self.term_AngerSound )

    end,
    OnJump = function( self, data )
        self:EmitSound( self.term_JumpSound, 75 + self.term_SoundLevelShift, math.random( 95, 105 ) + self.term_SoundPitchShift, 1, CHAN_VOICE, sndFlags )

    end,
    OnDamaged = function( self, data, damage )
        self:Term_ClearStuffToSay()
        self:Term_SpeakSoundNow( self.term_DamagedSound )

    end,
    PreventBecomeRagdollOnKilled = function( self, data, damage ) -- handle becoming zombie torso
        local torsoData = terminator_Extras.zamb_TorsoZombieClasses[self:GetClass()]
        if not torsoData then return end

        local cur = CurTime()
        local oldDensity = terminator_Extras.zamb_TorsoDensityNum
        if oldDensity > math.random( cur, cur + 60 ) then return end

        local becomeTorso
        local sliced
        local ratio = math.random( 25, 75 )
        if damage:IsExplosionDamage() and damage:GetDamage() < math.min( self:Health() + ratio, ratio ) then
            becomeTorso = true

        end
        if not becomeTorso then
            local inflictor = damage:GetInflictor()
            local dmgPos = damage:GetDamagePosition()
            local hitDistToHead = dmgPos and self:NearestPoint( dmgPos ):Distance( self:GetShootPos() )
            if IsValid( inflictor ) and IsValid( inflictor:GetPhysicsObject() ) and inflictor:GetModel() and CUTTING_MDLS[string.lower( inflictor:GetModel() )] and hitDistToHead > 25 then
                becomeTorso = true
                sliced = true

            elseif damage:IsBulletDamage() and hitDistToHead > 40 then
                becomeTorso = true

            end
        end

        if becomeTorso then
            local torso = ents.Create( torsoData.class )
            if not IsValid( torso ) then return end
            local myPos = self:GetPos()

            local footDistToShoot = self:GetShootPos() - myPos
            local torsoSpawnPos = myPos + footDistToShoot / 1.75
            torsoSpawnPos = torsoSpawnPos + self:GetForward() * footDistToShoot:Length() / 3
            torso:SetPos( torsoSpawnPos )

            torso:SetAngles( self:GetAngles() )
            torso:Spawn()

            hook.Run( "zamb_OnBecomeTorso", self, torso )
            undo.ReplaceEntity( self, torso )
            terminator_Extras.copyMatsOver( self, torso )

            terminator_Extras.zamb_TorsoDensityNum = math.max( oldDensity + torso:Health() / 2, cur + torso:Health() / 2 )

            if sliced then
                torso:EmitSound( "ambient/machines/slicer" .. math.random( 1, 4 ) .. ".wav", 75, math.random( 95, 105 ) )

            end

            local pos = damage:GetDamagePosition()
            local color = self:GetBloodColor()
            if pos then
                timer.Simple( 0, function()
                    local normal = VectorRand()
                    normal.z = math.abs( normal.z )

                    local Data = EffectData()
                    Data:SetOrigin( pos )
                    Data:SetColor( color )
                    Data:SetScale( math.random( 8, 12 ) )
                    Data:SetFlags( 1 )
                    Data:SetNormal( normal )
                    util.Effect( "bloodspray", Data )
                    local toPlay = self
                    if not IsValid( toPlay ) then
                        toPlay = torso

                    end
                    if IsValid( toPlay ) then
                        toPlay:EmitSound( "npc/antlion_grub/squashed.wav", 72, math.random( 150, 200 ), 1, CHAN_STATIC ) -- play in static so it doesnt get overriden

                    end
                end )
            end

            if torsoData.legs then
                if self:GetShouldServerRagdoll() then
                    local legs = ents.Create( "prop_ragdoll" )
                    if IsValid( legs ) then
                        SafeRemoveEntityDelayed( legs, 15 )
                        torso:DeleteOnRemove( legs )
                        legs:SetModel( torsoData.legs )
                        legs:SetPos( self:GetPos() )
                        legs:SetAngles( self:GetAngles() )
                        legs:Spawn()
                        terminator_Extras.copyMatsOver( self, legs )
                        legs:SetVelocity( damage:GetDamageForce() )

                    end
                    SafeRemoveEntity( self )
                    return true

                else
                    self:SetModel( torsoData.legs ) -- this little hack is much better than networking this ragdoll creation imo
                    return

                end
            else
                SafeRemoveEntity( self )
                SafeRemoveEntityDelayed( self, 5 )
                return true

            end
        end
    end,
    OnKilled = function( self, data, damage, rag )
        self:Term_SpeakSoundNow( self.term_DieSound, 0, 4 ) -- +4, deaths were always a touch louder than talking
        local b1, b2 = self:GetSafeCollisionBounds()
        b1 = b1 * 2
        b2 = b2 * 2
        local deadlyAreas = navmesh.FindInBox( self:LocalToWorld( b1 ), self:LocalToWorld( b2 ) )
        if #deadlyAreas > 0 then
            local rotPunishment = self:GetMaxHealth() / #deadlyAreas
            rotPunishment = rotPunishment / 100
            terminator_Extras.term_Heat.Add( "zamb_rot", nil, deadlyAreas, rotPunishment )
        end
    end,
    OnPathFail = function( self )
        self:ReallyAnger( 20 )
        self:RunTask( "ZambOnGrumpy" )

    end,
    ShouldRun = function( self, data )
        local goodToRun = self:IsAngry() and self:canDoRun()
        if not goodToRun then return false end

        local enem = self:GetEnemy()
        if not IsValid( enem ) then
            local creationId = self:GetCreationID()
            local fraction = creationId % 5
            local offsettedCur = CurTime() + creationId
            local timing = 20 + ( creationId % 20 )
            return ( offsettedCur % timing ) < ( timing / fraction )
        end
        return goodToRun
    end,
    ShouldWalk = function( self, data )
        return ( not self.HasBrains and not self:IsAngry() ) or self:shouldDoWalk()

    end,
    BehaveUpdatePriority = function( self, _data )
        if not self.zamb_StayOutOfMeleeRangeUnlessPushed then return end
        self:ZAMB_UpdatePushed()

    end,
    -- pushed, it walks in to fight, it doesn't charge
    ModifyMovementSpeed = function( self, _data, speed )
        if not self.zamb_Pushed then return end
        return math.min( speed, self.WalkSpeed )

    end,
}

local PUSHED_RELEASE_MUL = 1.25 -- they back off this far past zamb_HoldRangeMin before we let it go, or we'd flicker at the line

-- Pushed zamb_StayOutOfMeleeRangeUnlessPushed zambies fight like anyone else, at a walk, until their enemy backs off.
function ENT:ZAMB_UpdatePushed()
    local enemy = self:GetEnemy()
    if not self.zamb_StayOutOfMeleeRange or not IsValid( enemy ) then
        self.zamb_Pushed = nil

    elseif self.zamb_Pushed then
        if self.DistToEnemy > self.zamb_HoldRangeMin * PUSHED_RELEASE_MUL then
            self.zamb_Pushed = nil

        end
    elseif self.IsSeeEnemy and self.DistToEnemy < self.zamb_HoldRangeMin then
        self.zamb_Pushed = true

    end
end

-- zamb_StayOutOfMeleeRange, unless we've been pushed into fighting.
-- Movement tasks ask this, not the field.
function ENT:ZAMB_StaysOutOfMeleeRange()
    return ( self.zamb_StayOutOfMeleeRange and not self.zamb_Pushed ) or false

end

-- The movement task that goes after our enemy, start this instead of naming one.
function ENT:ZAMB_ChaseTask()
    if self:ZAMB_StaysOutOfMeleeRange() then return "movement_holdrange" end
    return "movement_followenemy"

end

-- Whether movement_holdrange can stop and work from where we are.
-- Override it for zambies that need more than seeing their enemy, like a clear throw.
function ENT:ZAMB_CanHoldRangeHere()
    if not self.IsSeeEnemy then return false end
    if not IsValid( self:GetEnemy() ) then return false end
    return self.DistToEnemy <= self.zamb_HoldRangeMax

end

local HOLDRANGE_BACKOFF_YAWS = { 0, 45, -45, 90, -90 } -- straight away first, then angled off if that's a wall

-- A spot about zamb_HoldRangeMin away from us, farther from enemyPos than we are, nil if there's nowhere.
function ENT:ZAMB_FindHoldRangeBackOff( myTbl, enemyPos )
    local myPos = entMeta.GetPos( self )
    local myDistSqr = myPos:DistToSqr( enemyPos )
    local away = myPos - enemyPos
    away.z = 0
    away:Normalize()

    for _, yaw in ipairs( HOLDRANGE_BACKOFF_YAWS ) do
        local dir = Vector( away )
        dir:Rotate( Angle( 0, yaw, 0 ) )

        -- the nearest area to a spot behind us can be on the enemy's side of a wall
        local area = navmesh.GetNearestNavArea( myPos + dir * myTbl.zamb_HoldRangeMin, false, 512 )
        local drowns = area and myTbl.BreathesAir and area:IsUnderwater()
        if area and not drowns and area:GetCenter():DistToSqr( enemyPos ) > myDistSqr and myTbl.areaIsReachable( self, area ) then
            return area:GetCenter()

        end
        coroutine_yield()

    end
end

-- Paths away from enemyPos, cornered, it stands its ground.
function ENT:ZAMB_HoldRangeBackOff( myTbl, data, enemyPos )
    local myPos = entMeta.GetPos( self )
    -- got there, or they've cut us off
    if data.backOffPos and data.backOffPos:DistToSqr( enemyPos ) <= myPos:DistToSqr( enemyPos ) then
        data.backOffPos = nil

    end

    if not data.backOffPos then
        if ( data.nextBackOffSearch or 0 ) > CurTime() then
            coroutine_yield( terminator_Extras.BOT_COROUTINE_RESULTS.WAIT )
            return

        end
        data.nextBackOffSearch = CurTime() + 0.5

        local backOffPos = myTbl.ZAMB_FindHoldRangeBackOff( self, myTbl, enemyPos )
        if not backOffPos then return end

        data.backOffPos = backOffPos
        myTbl.InvalidatePath( self, "backing off" )
        myTbl.SetupPathShell( self, backOffPos )
        coroutine_yield()

    end
    if not myTbl.primaryPathIsValid( self ) then
        data.backOffPos = nil
        return

    end
    if myTbl.TryLeapAlongPath( self, myTbl, data ) then return end
    myTbl.ControlPath2( self, true )

end

-- following rot, movement_rotsmell
-- rot builds up where the enemy kills us, so climbing it finds the fight without any A*
-- brainless ones do it fresh out of spawn, when crowded, or when they're blocking an ally while thinking up a path
-- leaves the pathing budget for the smart ones

local ROTSMELL_COOLDOWN = 20 -- every way out of rotsmell goes to wander, this stops wander sending us straight back
local ROTSMELL_FRESH_SPAWN = 10
local ROTSMELL_CROWD_RADIUS = 400
local ROTSMELL_CROWD_COUNT = 5 -- this many allies within the radius and we're a crowd
local ROTSMELL_MAX_HOPS = 25 -- rot keeps changing under us, so the climb isn't guaranteed to end on its own
local ROTSMELL_PATIENCE = 4 -- hops without smelling anything worse, stops us circling a peak we can't reach
local ROTSMELL_SMELL_RINGS = 4 -- smelling is just a heat lookup, so we smell past dips we can't hop over
local ROTSMELL_HOP_RINGS = 2
local ROTSMELL_EDGE_INSET = 50 -- keeps hops off the very edge, where we'd ride the seam between areas
local ROTSMELL_ARRIVE_DIST = 35
local ROTSMELL_TRACE_LIFT = Vector( 0, 0, 15 ) -- above stairs and lips we'd walk over

local function rotAt( area )
    return terminator_Extras.term_Heat.Get( "zamb_rot", nil, area )

end

local function clampInset( val, lo, hi )
    if hi - lo <= ROTSMELL_EDGE_INSET * 2 then return ( lo + hi ) / 2 end
    return math.Clamp( val, lo + ROTSMELL_EDGE_INSET, hi - ROTSMELL_EDGE_INSET )

end

-- nearest point on the area, stepped in off whichever edges it's against
-- areas are axis aligned, so clamping into the shrunk rectangle does that, corners included
local function hopPosOnArea( area, from )
    local extent = area:GetExtentInfo()
    local lo, hi = extent.lo, extent.hi
    local pos = Vector( clampInset( from.x, lo.x, hi.x ), clampInset( from.y, lo.y, hi.y ), 0 )
    pos.z = area:GetZ( pos )
    return pos

end

-- remembers the area as checked, and whether it's the worst rot yet
local function smellArea( data, area )
    data.CheckedAreas[area] = true
    local rot = rotAt( area )
    if rot > data.WorstRotSmelled then
        data.WorstRotSmelled = rot
        data.WorstRotArea = area
        data.HopsSinceWorse = 0

    end
    return rot

end

-- smells everything within SMELL_RINGS of us
-- returns the areas within HOP_RINGS, and which area each smelled area was reached from
local function smellAround( data, myNav )
    local checked = data.CheckedAreas
    if not checked[myNav] then
        smellArea( data, myNav )

    end

    local hoppable = {}
    local cameFrom = { [myNav] = true }
    local ring = { myNav }
    for depth = 1, ROTSMELL_SMELL_RINGS do
        local nextRing = {}
        for _, area in ipairs( ring ) do
            for _, neighbor in ipairs( area:GetAdjacentAreas() ) do
                if cameFrom[neighbor] then continue end
                cameFrom[neighbor] = area
                nextRing[#nextRing + 1] = neighbor
                if depth <= ROTSMELL_HOP_RINGS then
                    hoppable[#hoppable + 1] = neighbor

                end
                if not checked[neighbor] then
                    smellArea( data, neighbor )

                end
            end
        end
        ring = nextRing
        coroutine_yield()

    end
    return hoppable, cameFrom

end

-- the areas between us and one we smelled this hop, along the nav connections the smell came through
-- nearest first, nil when it wasn't smelled this hop
local function stepsToward( cameFrom, myNav, area )
    local steps = {}
    while area and area ~= myNav do
        table.insert( steps, 1, area )
        area = cameFrom[area]

    end
    if area ~= myNav then return end
    return steps

end

-- where we'd stand on the area, if we can barrel straight there
local function hopPosIfClear( self, myTbl, area, myPos )
    local pos = hopPosOnArea( area, myPos )
    if pos.z - myPos.z > myTbl.JumpHeight then return end
    if not myTbl.ClearOrBreakable( self, myPos + ROTSMELL_TRACE_LIFT, pos + ROTSMELL_TRACE_LIFT ) then return end
    return pos

end

-- done climbing, whatever the reason, wander takes it from here
local function stopFollowingRot( self, myTbl, reason, failed )
    if failed then
        myTbl.TaskFail( self, "movement_rotsmell" )

    else
        myTbl.TaskComplete( self, "movement_rotsmell" )

    end
    myTbl.StartTask( self, "movement_wander", reason )

end

-- a crowd of us all pathing at once is where the lag comes from
local function inACrowd( self )
    local myPos = entMeta.GetPos( self )
    local count = 0
    for _, ally in ipairs( self:GetNearbyAllies() ) do
        if not IsValid( ally ) or myPos:DistToSqr( entMeta.GetPos( ally ) ) > ROTSMELL_CROWD_RADIUS^2 then continue end
        count = count + 1
        if count >= ROTSMELL_CROWD_COUNT then return true end

    end
    return false

end

function ENT:ZAMB_CanFollowRot( myTbl )
    return not myTbl.HasBrains and myTbl.zamb_NextRotSmell < CurTime()

end

function ENT:ZAMB_WantsToFollowRot( myTbl )
    if not myTbl.ZAMB_CanFollowRot( self, myTbl ) then return false end
    if CurTime() - self:GetCreationTime() < ROTSMELL_FRESH_SPAWN then return true end
    return inACrowd( self )

end

-- we're standing in an ally's way thinking up a path, just get moving
-- called from the blocked ally's coroutine, so ours gets restarted, it's mid path build
function ENT:ZAMB_GetOutOfTheWay( myTbl )
    if not myTbl.ZAMB_CanFollowRot( self, myTbl ) then return end
    if myTbl.IsTaskActive( self, "movement_rotsmell" ) then return end
    if not myTbl.IsBusyBuildingPath( self, myTbl ) then return end

    myTbl.KillAllTasksWith( self, "movement" )
    myTbl.StartTask( self, "movement_rotsmell", "im in the way, and thinking too hard" )
    myTbl.RestartMotionCoroutine( self, myTbl )

end

ENT.zamb_NextRotSmell = 0

function ENT:DoCustomTasks( defaultTasks )
    self.TaskList = {
        ["shooting_handler"] = defaultTasks["shooting_handler"],
        ["awareness_handler"] = defaultTasks["awareness_handler"],
        ["enemy_handler"] = defaultTasks["enemy_handler"],
        ["inform_handler"] = defaultTasks["inform_handler"],
        ["reallystuck_handler"] = defaultTasks["reallystuck_handler"],
        ["movement_wait"] = defaultTasks["movement_wait"],
        ["movement_handler"] = {
            StartsOnInitialize = true,
            BehaveUpdateMotion = function( self, data )
                local myTbl = entMeta.GetTable( self )
                if myTbl.IsSeeEnemy then
                    myTbl.TaskComplete( self, "movement_handler" )
                    myTbl.StartTask( self, myTbl.ZAMB_ChaseTask( self ), "i see an enemy!" )
                    return

                else
                    myTbl.TaskComplete( self, "movement_handler" )
                    myTbl.StartTask( self, "movement_wander", "i need to wander!" )
                    return

                end
            end,
        },
        ["movement_followenemy"] = {
            OnStart = function( self, data )
                if not self.isUnstucking then
                    self:InvalidatePath( "followenemy_OnStart" )

                end
                data.startingHealth = entMeta.Health( self )
            end,
            BehaveUpdatePriority = function( self, data )
                local myTbl = entMeta.GetTable( self )
                local enemy = myTbl.GetEnemy( self )
                if not IsValid( enemy ) then return end
                if not myTbl.IsSeeEnemy then return end

                if myTbl.primaryPathIsValid( self ) then return end -- we're moving just fine

                local lostHealth = data.startingHealth - entMeta.Health( self )
                if lostHealth < 5 then return end

                myTbl.TaskFail( self, "movement_followenemy" )
                myTbl.StartTask( self, "movement_duelenemy_near", { overrideDist = myTbl.DistToEnemy }, "i gotta wake up from my trance!" )
                self:RestartMotionCoroutine()

            end,
            BehaveUpdateMotion = function( self, data )
                local myTbl = entMeta.GetTable( self )
                -- intercepts start us here to reach their spot, and ZAMB_StaysOutOfMeleeRange can flip mid chase
                -- unseen, we keep following, that's how we go and look for them
                if myTbl.ZAMB_StaysOutOfMeleeRange( self ) and myTbl.IsSeeEnemy then
                    myTbl.TaskComplete( self, "movement_followenemy" )
                    myTbl.StartTask( self, "movement_holdrange", "i see them, keeping my distance" )
                    return

                end

                local enemy = myTbl.GetEnemy( self )
                local validEnemy = IsValid( enemy )
                local enemyPos = myTbl.EnemyLastPos
                local aliveOrHp = ( validEnemy and enemy.Alive and enemy:Alive() ) or ( validEnemy and enemy.Health and enemy:Health() > 0 )
                local goodEnemy = validEnemy and aliveOrHp
                local toPos = enemyPos

                if not myTbl.IsSeeEnemy and data.overridePos then
                    toPos = data.overridePos

                end

                local distToExit = myTbl.DuelEnemyDist
                if myTbl.term_ExpensivePath then
                    distToExit = distToExit * 0.5

                end

                if goodEnemy and myTbl.NothingOrBreakableBetweenEnemy and myTbl.DistToEnemy < distToExit and not myTbl.terminator_HandlingLadder and myTbl.CanMoveRightUpToEnemy( self, enemy ) then
                    myTbl.TaskComplete( self, "movement_followenemy" )
                    myTbl.StartTask( self, "movement_duelenemy_near", "i gotta slash em" )
                    return

                end

                local nextPathAttempt = myTbl.zamb_NextPathAttempt

                if nextPathAttempt < CurTime() and toPos and not data.Unreachable and myTbl.primaryPathInvalidOrOutdated( self, toPos ) then
                    self:InvalidatePath( "followenemy_NewPath" )
                    coroutine_yield()
                    myTbl.zamb_NextPathAttempt = CurTime() + math.Rand( 0.5, 1 )
                    if myTbl.term_ExpensivePath then
                        myTbl.zamb_NextPathAttempt = CurTime() + math.Rand( 1, 4 )

                    end
                    local result = terminator_Extras.getNearestPosOnNav( toPos )
                    local reachable = myTbl.areaIsReachable( self, result.area )
                    if not reachable then data.Unreachable = true return end

                    data.triedToPath = nil

                    if myTbl.HasBrains and ( myTbl.zamb_AlwaysFlank or math.random( 1, 100 ) > 25 ) then
                        -- split up!
                        local otherHuntersHalfwayPoint = myTbl.GetOtherHuntersProbableEntrance( self )
                        local splitUpResult
                        local splitUpPos
                        local splitUpBubble
                        if otherHuntersHalfwayPoint then
                            splitUpPos = otherHuntersHalfwayPoint
                            splitUpBubble = self:GetPos():Distance( otherHuntersHalfwayPoint ) * 0.7
                            splitUpResult = terminator_Extras.getNearestPosOnNav( splitUpPos )

                        elseif validEnemy and myTbl.zamb_AlwaysFlank then
                            splitUpPos = enemy:GetPos()
                            splitUpResult = terminator_Extras.getNearestPosOnNav( splitUpPos )

                        end

                        if splitUpResult and myTbl.areaIsReachable( self, splitUpResult.area ) then
                            -- flank em!
                            myTbl.SetupFlankingPath( self, enemyPos, splitUpResult.area, splitUpBubble )
                            data.triedToPath = true
                            coroutine_yield()

                        end
                    end
                    -- flank failed or we're not smart enough to flank
                    if not myTbl.primaryPathIsValid( self ) then
                        myTbl.SetupPathShell( self, result.pos )
                        data.triedToPath = true
                        coroutine_yield()

                    end
                    if not myTbl.primaryPathIsValid( self ) then
                        data.overridePos = nil
                        data.Unreachable = true
                        return

                    elseif myTbl.GetPath( self ):GetEnd():Distance( toPos ) > myTbl.DuelEnemyDist then -- path won't get us close, they're unreachable!
                        self:TaskFail( "movement_followenemy" )
                        myTbl.StartTask( self, "movement_duelenemy_near", { overrideDist = myTbl.DistToEnemy + myTbl.DuelEnemyDist }, "i cant get to them" )
                        return

                    end
                end

                coroutine_yield()

                local lookAtGoal = myTbl.zamb_LookAheadWhenRunning or not ( myTbl.IsSeeEnemy and myTbl.HasBrains )
                local result = self:ControlPath2( lookAtGoal )
                coroutine_yield()

                if myTbl.Term_Leaps and not myTbl.ZAMB_StaysOutOfMeleeRange( self ) then
                    local leapPreparing = myTbl.TryAndLeapTo( self, myTbl, enemyPos )
                    if leapPreparing then
                        return

                    end
                end

                if lookAtGoal then
                    myTbl.blockAimingAtEnemy = CurTime() + 0.25

                end

                if false and myTbl.CanBashLockedDoor( self, self:GetPos(), 1000 ) then
                    --self:BashLockedDoor( "movement_followenemy" )
                elseif not goodEnemy and not myTbl.primaryPathIsValid( self ) and data.triedToPath then
                    myTbl.TaskFail( self, "movement_followenemy" )
                    myTbl.StartTask( self, "movement_wander", "i cant get to them/no enemy" )
                    data.overridePos = nil

                elseif IsValid( enemy ) and enemy:WaterLevel() >= 1 and not enemy:OnGround() and self:WaterLevel() >= 2 then
                    myTbl.TaskComplete( self, "movement_followenemy" )
                    myTbl.StartTask( self, "movement_duelenemy_near", "they're swimming and im in the water!" )

                elseif not myTbl.primaryPathIsValid( self ) and data.Unreachable then
                    coroutine_yield()
                    data.overridePos = nil
                    local justDuel = myTbl.zamb_JustTryDuelingUnreachable or 0
                    if justDuel > CurTime() then
                        if not myTbl.HasBrains or ( math.random( 0, 100 ) < 50 and myTbl.CanMoveRightUpToEnemy( self, enemy ) ) then
                            myTbl.ReallyAnger( self, 25 )
                            myTbl.TaskComplete( self, "movement_followenemy" )
                            myTbl.StartTask( self, "movement_duelenemy_near", { overrideDist = myTbl.DistToEnemy + 500 }, "i cant get to them and i tried frenzying" )

                        else
                            myTbl.Anger( self, 25 )
                            myTbl.TaskFail( self, "movement_followenemy" )
                            myTbl.StartTask( self, "movement_wander", "i cant get to them and i tried frenzying" )

                        end
                    elseif math.random( 1, 100 ) < 50 or myTbl.IsReallyAngry( self ) then
                        myTbl.TaskFail( self, "movement_followenemy" )
                        myTbl.StartTask( self, "movement_frenzy", "i cant get to them" )
                        myTbl.zamb_JustTryDuelingUnreachable = CurTime() + math.random( 1, 15 )

                    else
                        myTbl.Anger( self, 5 )
                        myTbl.TaskFail( self, "movement_followenemy" )
                        myTbl.StartTask( self, "movement_wander", "i cant get to them" )

                    end
                elseif result or ( not goodEnemy and self:GetRangeTo( self:GetPath():GetEnd() ) < 150 ) then
                    data.overridePos = nil
                    if not myTbl.IsSeeEnemy then
                        myTbl.TaskFail( self, "movement_followenemy" )
                        myTbl.StartTask( self, "movement_wander", "got there, but no enemy" )

                    end
                end
            end,
        },
        -- For zamb_StayOutOfMeleeRange zambies, stays between zamb_HoldRangeMin and zamb_HoldRangeMax of the enemy.
        -- Backs off when they're too close, stops while ZAMB_CanHoldRangeHere, closes in otherwise.
        -- zamb_StayOutOfMeleeRangeUnlessPushed zambies don't back off, ZAMB_StaysOutOfMeleeRange goes false and they leave to fight.
        ["movement_holdrange"] = {
            OnStart = function( self, _data )
                if not self.isUnstucking then
                    self:InvalidatePath( "holdrange_OnStart" )

                end
            end,
            BehaveUpdateMotion = function( self, data )
                local myTbl = entMeta.GetTable( self )
                local enemy = myTbl.GetEnemy( self )
                if not IsValid( enemy ) then
                    myTbl.TaskComplete( self, "movement_holdrange" )
                    myTbl.StartTask( self, "movement_handler", "no range to hold" )
                    return

                end
                if not myTbl.ZAMB_StaysOutOfMeleeRange( self ) then
                    myTbl.TaskComplete( self, "movement_holdrange" )
                    myTbl.StartTask( self, myTbl.ZAMB_ChaseTask( self ), "not keeping my distance" )
                    return

                end

                if myTbl.IsSeeEnemy and myTbl.DistToEnemy < myTbl.zamb_HoldRangeMin and not myTbl.zamb_StayOutOfMeleeRangeUnlessPushed then
                    data.holding = nil
                    myTbl.ZAMB_HoldRangeBackOff( self, myTbl, data, enemy:GetPos() )
                    return

                end
                data.backOffPos = nil

                if myTbl.ZAMB_CanHoldRangeHere( self ) then
                    if not data.holding then
                        data.holding = true
                        myTbl.InvalidatePath( self, "holding my range" )

                    end
                    return

                end
                data.holding = nil

                -- close in on where we last saw them
                local enemyPos = myTbl.EnemyLastPos
                if not enemyPos then
                    myTbl.TaskFail( self, "movement_holdrange" )
                    myTbl.StartTask( self, "movement_wander", "no idea where they are" )
                    return

                end
                if myTbl.primaryPathInvalidOrOutdated( self, enemyPos ) then
                    if myTbl.zamb_NextPathAttempt > CurTime() then
                        coroutine_yield( terminator_Extras.BOT_COROUTINE_RESULTS.WAIT )
                        return

                    end
                    myTbl.zamb_NextPathAttempt = CurTime() + math.Rand( 0.5, 1 )

                    local result = terminator_Extras.getNearestPosOnNav( enemyPos )
                    if myTbl.areaIsReachable( self, result.area ) then
                        myTbl.SetupPathShell( self, result.pos )
                        coroutine_yield()

                    end
                    if not myTbl.primaryPathIsValid( self ) then
                        myTbl.TaskFail( self, "movement_holdrange" )
                        myTbl.StartTask( self, "movement_wander", "i cant get in range of them" )
                        return

                    end
                end

                if myTbl.TryLeapAlongPath( self, myTbl, data ) then return end
                local lookAtGoal = myTbl.zamb_LookAheadWhenRunning or not ( myTbl.IsSeeEnemy and myTbl.HasBrains )
                local reached = myTbl.ControlPath2( self, lookAtGoal )
                if reached and not myTbl.IsSeeEnemy then
                    myTbl.TaskComplete( self, "movement_holdrange" )
                    myTbl.StartTask( self, "movement_wander", "got there, but they're gone" )

                end
            end,
        },
        ["movement_duelenemy_near"] = {
            OnStart = function( self, data )
                data.badCount = 0
            end,
            BehaveUpdateMotion = function( self, data )
                local myTbl = entMeta.GetTable( self )
                -- checked here, not at the many places that start dueling
                if myTbl.ZAMB_StaysOutOfMeleeRange( self ) then
                    myTbl.TaskComplete( self, "movement_duelenemy_near" )
                    myTbl.StartTask( self, myTbl.ZAMB_ChaseTask( self ), "i stay out of melee range" )
                    return

                end

                local enemy = myTbl.GetEnemy( self )
                local validEnemy = IsValid( enemy )
                local enemyPos = myTbl.EnemyLastPos
                local aliveOrHp = ( validEnemy and enemy.Alive and enemy:Alive() ) or ( validEnemy and enemy.Health and enemy:Health() > 0 )
                local goodEnemy = validEnemy and aliveOrHp
                local maxDuelDist = data.overrideDist or myTbl.DuelEnemyDist + 100
                local waterFight = validEnemy and self:WaterLevel() >= 3 and enemy:GetPos().z - self:GetPos().z > 0

                local badAdd = 0

                if not myTbl.NothingOrBreakableBetweenEnemy and myTbl.GetCurrentSpeed( self ) <= 5 then
                    badAdd = badAdd + 5

                end
                if not myTbl.IsSeeEnemy and not myTbl.NothingOrBreakableBetweenEnemy then
                    badAdd = badAdd + 1

                end
                if goodEnemy and self:GetRangeTo( enemyPos ) > maxDuelDist then
                    badAdd = badAdd + 2
                end
                if not goodEnemy then
                    badAdd = badAdd + 2

                end

                if badAdd then
                    data.badCount = data.badCount + badAdd

                else
                    data.badCount = 0

                end
                coroutine_yield()

                if data.badCount > 25 or not aliveOrHp then
                    coroutine_yield()
                    local propInMyWay = ( myTbl.IsSeeEnemy and not myTbl.NothingOrBreakableBetweenEnemy ) and ( math.random( 1, 100 ) < 75 or myTbl.IsReallyAngry( self ) )
                    local propInMyWay2 = IsValid( myTbl.GetCachedDisrespector( self ) ) and myTbl.IsReallyAngry( self )
                    if propInMyWay or propInMyWay2 then
                        local blocker = myTbl.LastShootBlocker
                        -- blocker is ANOTHER ZOMBIE!
                        -- we're horde-ing all over some enemy, not gonna get bored!
                        if IsValid( blocker ) and blocker.isTerminatorHunterChummy and blocker.isTerminatorHunterChummy == myTbl.isTerminatorHunterChummy then
                            data.badCount = -50
                            return

                        end
                        myTbl.TaskComplete( self, "movement_duelenemy_near" )
                        myTbl.StartTask( self, "movement_frenzy", "got bored" )
                        return

                    else
                        myTbl.TaskComplete( self, "movement_duelenemy_near" )
                        myTbl.StartTask( self, myTbl.ZAMB_ChaseTask( self ), "got bored" )
                        return

                    end
                elseif validEnemy then -- the dueling in question
                    if waterFight and self.loco:IsOnGround() then
                        self:StartSwimming()

                    end
                    coroutine_yield()
                    if not IsValid( enemy ) then return end

                    -- default, just run up to enemy
                    local gotoPos = enemyPos
                    local angy = myTbl.IsAngry( self )

                    -- if we mad though, predict where they will go, and surprise them
                    if myTbl.HasBrains and angy and enemy.GetAimVector then
                        local flat = enemy:GetAimVector()
                        flat.z = 0
                        flat:Normalize()
                        gotoPos = enemyPos + -flat

                    elseif angy then
                        local enemVel = enemy:GetVelocity()
                        enemVel.z = enemVel.z * 0.15
                        local velProduct = math.Clamp( enemVel:Length() * 1.4, 0, myTbl.DistToEnemy * 0.8 )
                        local offset = enemVel:GetNormalized() * velProduct

                        -- determine where player CAN go
                        -- dont build path to somewhere behind walls
                        local mymins, mymaxs = self:GetSafeCollisionBounds()
                        mymins = mymins * 0.5
                        mymaxs = mymaxs * 0.5

                        local pathHull = {}
                        pathHull.start = enemyPos
                        pathHull.endpos = enemyPos + offset
                        pathHull.mask = MASK_SOLID_BRUSHONLY
                        pathHull.mins = mymins
                        pathHull.maxs = mymaxs

                        local whereToInterceptTr = util.TraceHull( pathHull )
                        gotoPos = whereToInterceptTr.HitPos

                    end

                    gotoPos = gotoPos + VectorRand() * 15

                    --debugoverlay.Cross( gotoPos, 10, 1, Color( 255,255,0 ) )
                    coroutine_yield()
                    if myTbl.Term_Leaps and myTbl.DistToEnemy > myTbl.DuelEnemyDist * 0.5 then
                        local leapPos = gotoPos
                        if myTbl.HasBrains then
                            leapPos = enemyPos + enemy:GetVelocity() * 1

                        end
                        local leapPreparing = myTbl.TryAndLeapTo( self, myTbl, leapPos )
                        if leapPreparing then
                            return

                        end
                    end
                    myTbl.GotoPosSimple( self, myTbl, gotoPos, 35 )

                end
            end,
        },

        ["movement_frenzy"] = { -- break props!
            OnStart = function( self, data )
                data.quitCount = 0
                data.currentFrenzyFocus = nil
                data.startingBoredom = 0
                data.maxDist = 500
                data.everFocused = nil
                data.validBeatup = nil
                data.startedWithEnemy = self.IsSeeEnemy
                data.nextDuelQuit = CurTime() + math.Rand( 4, 12 )
            end,
            EnemyFound = function( self, data ) -- break our trance
                local myTbl = entMeta.GetTable( self )
                if data.startedWithEnemy then return end
                if not myTbl.IsSeeEnemy then return end
                if myTbl.DistToEnemy > myTbl.DuelEnemyDist * 2 then return end

                self:TaskComplete( "movement_frenzy" )
                self:StartTask( "movement_handler", "i found an enemy!" )
                self:RestartMotionCoroutine()

            end,
            BehaveUpdatePriority = function( self, data )
                if data.nextDuelQuit > CurTime() then return end
                local myTbl = entMeta.GetTable( self )

                if not myTbl.IsSeeEnemy then return end
                if myTbl.DistToEnemy > myTbl.DuelEnemyDist then return end
                if myTbl.primaryPathIsValid( self ) then return end -- path is good, dont need to end early

                myTbl.TaskComplete( self, "movement_frenzy" )
                myTbl.StartTask( self, "movement_duelenemy_near", "i see an enemy!" )
                self:RestartMotionCoroutine()

            end,
            BehaveUpdateMotion = function( self, data )
                local myTbl = entMeta.GetTable( self )
                local focus = data.currentFrenzyFocus
                local validFocus = IsValid( focus )
                local maxDist = data.maxDist
                if not validFocus then
                    local bestScore = 0
                    for _, curr in ipairs( myTbl.awarenessSubstantialStuff ) do
                        if not IsValid( curr ) then continue end -- this tbl is usually outdated
                        local currsTbl = entMeta.GetTable( curr )
                        if currsTbl.zamb_NeverFrenzyCurious then continue end
                        if currsTbl.isTerminatorHunterChummy and currsTbl.isTerminatorHunterChummy == myTbl.isTerminatorHunterChummy then continue end

                        local range = self:GetRangeTo( curr )
                        if range > maxDist then continue end

                        local currsBoredom = myTbl.frenzyBoredomEnts[ curr ] or 1
                        local entsBoredom = currsTbl.zamb_entsBoredom or 0
                        local boredom = currsBoredom + entsBoredom
                        local score = math.max( maxDist - range, 0 )
                        score = score / boredom
                        if score > bestScore then
                            data.currentFrenzyFocus = curr
                            data.startingBoredom = boredom

                        end
                    end
                    if IsValid( data.currentFrenzyFocus ) and bestScore > 10 then
                        data.everFocused = true
                        --debugoverlay.Text( data.currentFrenzyFocus, tostring( bestScore ), 5, false )
                        data.maxDist = 500
                        validFocus = true
                        focus = data.currentFrenzyFocus

                    else
                        data.maxDist = data.maxDist + 100

                    end
                end

                local boredToQuit = data.startingBoredom
                local boredAdd = 1
                local quitAdd = 0
                if myTbl.NothingOrBreakableBetweenEnemy then
                    quitAdd = quitAdd + 5

                end
                if not validFocus then
                    if data.everFocused then
                        quitAdd = quitAdd + 10

                    else
                        quitAdd = quitAdd + 50

                    end
                else
                    boredToQuit = boredToQuit + 25

                    local memory = myTbl.getMemoryOfObject( myTbl, self, focus )
                    if not data.validBeatup then
                        boredAdd = boredAdd + 5

                    elseif memory == MEMORY_BREAKABLE then
                        quitAdd = quitAdd + -1
                        boredAdd = 0.1
                        boredToQuit = boredToQuit + 50

                    elseif memory == MEMORY_VOLATILE and not myTbl.IsReallyAngry( self ) then -- anger clouds "judgement"
                        boredAdd = boredAdd + 10
                        quitAdd = quitAdd + -1
                        boredToQuit = boredToQuit + 25

                    else
                        quitAdd = quitAdd + 1
                        boredAdd = boredAdd + 1

                    end
                    local obj = focus:GetPhysicsObject()
                    if IsValid( obj ) and not obj:IsMotionEnabled() then
                        boredAdd = boredAdd + 1
                        local old = focus.zamb_entsBoredom or 0
                        focus.zamb_entsBoredom = old + 0.1

                    end

                    local oldBored = myTbl.frenzyBoredomEnts[ focus ] or 0
                    myTbl.frenzyBoredomEnts[ focus ] = math.Clamp( oldBored + boredAdd, 0, math.huge )
                    if myTbl.frenzyBoredomEnts[ focus ] > boredToQuit then
                        data.currentFrenzyFocus = nil
                        return

                    end
                end

                local enemy = myTbl.GetEnemy( self )
                local validEnemy = IsValid( enemy )
                local aliveOrHp = ( validEnemy and enemy.Alive and enemy:Alive() ) or ( validEnemy and entMeta.Health( enemy ) > 0 )
                local goodEnemy = validEnemy and aliveOrHp

                local enemyIsReachable
                if goodEnemy then
                    local result = terminator_Extras.getNearestPosOnNav( enemy:GetPos() )
                    enemyIsReachable = myTbl.areaIsReachable( self, result.area )
                end

                if enemyIsReachable then
                    quitAdd = quitAdd + 10

                end

                data.quitCount = math.Clamp( data.quitCount + quitAdd, 0, math.huge )

                if data.quitCount > 100 then
                    if myTbl.IsSeeEnemy then
                        myTbl.TaskComplete( self, "movement_frenzy" )
                        myTbl.StartTask( self, myTbl.ZAMB_ChaseTask( self ), "got bored" )
                        return

                    else
                        myTbl.TaskComplete( self, "movement_frenzy" )
                        myTbl.StartTask( self, "movement_wander", "got bored" )
                        return

                    end
                else
                    if not myTbl.primaryPathIsValid( self ) and myTbl.zamb_NextPathAttempt > CurTime() then
                        coroutine_yield( terminator_Extras.BOT_COROUTINE_RESULTS.WAIT )

                    else
                        data.validBeatup = myTbl.beatUpEnt( self, myTbl, focus )

                    end
                end
            end,
        },

        -- complex wander, preserves areas already explored, makes bot cross entire map pretty much
        ["movement_wander"] = {
            OnStart = function( self, data )
                local myTbl = entMeta.GetTable( self )
                local lastInterceptTry = myTbl.nextInterceptTry or 0
                myTbl.nextInterceptTry = math.max( CurTime() + 1, lastInterceptTry + 1 )
                if not myTbl.isUnstucking then
                    myTbl.InvalidatePath( self, "wander_OnStart" )
                end
                data.nextDuelQuit = CurTime() + math.Rand( 4, 12 )
            end,
            EnemyFound = function( self, data ) -- break our trance
                local myTbl = entMeta.GetTable( self )
                if not myTbl.IsSeeEnemy then return end
                if myTbl.DistToEnemy > myTbl.DuelEnemyDist * 4 then return end

                self:TaskComplete( "movement_wander" )
                self:StartTask( "movement_handler", "i found an enemy!" )
                self:RestartMotionCoroutine()

            end,
            BehaveUpdatePriority = function( self, data )
                if data.nextDuelQuit > CurTime() then return end
                local myTbl = entMeta.GetTable( self )

                if not myTbl.IsSeeEnemy then return end
                if myTbl.DistToEnemy > myTbl.DuelEnemyDist then return end
                if myTbl.primaryPathIsValid( self ) then return end -- path is good, dont need to end early

                myTbl.TaskComplete( self, "movement_wander" )
                myTbl.StartTask( self, "movement_duelenemy_near", "i see an enemy!" )
                self:RestartMotionCoroutine()

            end,
            BehaveUpdateMotion = function( self, data )
                local myTbl = entMeta.GetTable( self )
                local enemy = myTbl.GetEnemy( self )
                local validEnemy = IsValid( enemy )
                local aliveOrHp = ( validEnemy and enemy.Alive and enemy:Alive() ) or ( validEnemy and enemy.Health and enemy:Health() > 0 )
                local goodEnemy = validEnemy and aliveOrHp
                coroutine_yield()

                local enemyIsReachable
                if goodEnemy then
                    local result = terminator_Extras.getNearestPosOnNav( enemy:GetPos() )
                    enemyIsReachable = myTbl.areaIsReachable( self, result.area )

                end
                coroutine_yield()

                local nextPathAttempt = myTbl.zamb_NextPathAttempt

                if not data.toPos and nextPathAttempt < CurTime() then
                    -- before we spend anything on a path
                    if myTbl.ZAMB_WantsToFollowRot( self, myTbl ) then
                        myTbl.TaskComplete( self, "movement_wander" )
                        myTbl.StartTask( self, "movement_rotsmell", "i smell something" )
                        return

                    end
                    coroutine_yield()
                    myTbl.zamb_NextPathAttempt = CurTime() + math.Rand( 0.5, 1 )
                    if myTbl.term_ExpensivePath then
                        myTbl.zamb_NextPathAttempt = CurTime() + math.Rand( 1, 4 )

                    end
                    local smellySpot = terminator_Extras.term_Heat.GetHotSpot( "zamb_rot" )
                    local foundSomewhereNotBeen = nil
                    if IsValid( smellySpot ) and math.random( 1, 100 ) < 50 and myTbl.areaIsReachable( self, smellySpot ) then
                        data.toPos = smellySpot:GetCenter()

                    else
                        data.beenAreas = data.beenAreas or myTbl.wanderPreserveAreas or {}

                        myTbl.wanderPreserveAreas = nil

                        local canDoUnderWater = self:WaterLevel() > 0
                        local myNavArea = myTbl.GetCurrentNavArea( self )
                        if not IsValid( myNavArea ) then return end

                        local anotherHuntersPos = myTbl.HasBrains and myTbl.GetOtherHuntersProbableEntrance( self ) or nil

                        --normal path
                        local dir = data.dir or self:GetForward()
                        dir = -dir
                        local scoreData = {}
                        local wanderAreasTraversed = {}
                        scoreData.canDoUnderWater = canDoUnderWater
                        scoreData.self = self
                        scoreData.hasBrains = myTbl.HasBrains
                        scoreData.forward = dir:Angle()
                        scoreData.startArea = myNavArea
                        scoreData.startPos = scoreData.startArea:GetCenter()
                        scoreData.beenAreas = data.beenAreas
                        scoreData.ignoreBearing = data.ignoreBearing
                        if anotherHuntersPos then
                            scoreData.doSpreadOut = true
                            scoreData.spreadOutAvoidAreas = {}
                            local areasFound = navmesh.Find( anotherHuntersPos, 500, 100, 100 )

                            for _, currArea in ipairs( areasFound ) do
                                scoreData.spreadOutAvoidAreas[currArea:GetID()] = true

                            end
                        end

                        local scoreFunction = function( scoreData, area1, area2 ) -- this is the function that determines the score of a navarea
                            local dropToArea = area2:ComputeAdjacentConnectionHeightChange( area1 )
                            local area2sCenter = area2:GetCenter()
                            local score = area2sCenter:DistToSqr( scoreData.startPos ) * math.Rand( 0.8, 1.4 )

                            if scoreData.hasBrains and dropToArea > myTbl.loco:GetJumpHeight() then
                                return 0

                            end
                            local area2sId = area2:GetID()

                            if scoreData.beenAreas[area2sId] then -- avoid already been areas
                                score = score * 0.0001

                            else
                                foundSomewhereNotBeen = true

                            end
                            -- dont group up!
                            if scoreData.doSpreadOut and scoreData.spreadOutAvoidAreas[area2sId] then
                                score = score * 0.001

                            end
                            -- go forward
                            if not data.ignoreBearing and math.abs( terminator_Extras.BearingToPos( scoreData.startPos, scoreData.forward, area2sCenter, scoreData.forward ) ) < 22.5 then
                                score = score^1.5

                            end
                            if not scoreData.canDoUnderWater and area2:IsUnderwater() then
                                score = score * 0.001

                            end
                            if math.abs( dropToArea ) > 100 then
                                score = score * 0.001

                            end
                            if area2 == data.lastToArea then
                                score = score * 0.001

                            end

                            --debugoverlay.Text( area2sCenter, tostring( math.Round( score ) ), 8, false )

                            wanderAreasTraversed[area2sId] = true

                            return score

                        end

                        coroutine_yield()
                        data.toPos, data.lastToArea = myTbl.findValidNavResult( self, scoreData, self:GetPos(), math.random( 1000, 2000 ), scoreFunction )

                        table.Merge( data.beenAreas, wanderAreasTraversed )

                    end

                    if not data.toPos then
                        myTbl.zamb_NextPathAttempt = CurTime() + 5
                        data.ignoreBearing = true

                    end

                    if not foundSomewhereNotBeen then
                        data.beenAreas = nil
                        data.ignoreBearing = true

                    else
                        myTbl.wanderPreserveAreas = data.beenAreas
                        data.ignoreBearing = nil

                    end
                end
                coroutine_yield()
                if data.toPos and myTbl.primaryPathInvalidOrOutdated( self, data.toPos ) then
                    self:InvalidatePath( "wander_NewPath" )
                    local result = terminator_Extras.getNearestPosOnNav( data.toPos )
                    local reachable = myTbl.areaIsReachable( self, result.area )
                    if not reachable then
                        myTbl.zamb_NextPathAttempt = CurTime() + math.random( 1, 5 )
                        data.toPos = nil
                        coroutine_yield( terminator_Extras.BOT_COROUTINE_RESULTS.WAIT )
                        return

                    end

                    if myTbl.HasBrains and math.random( 1, 100 ) > 25 then
                        -- split up!
                        local otherHuntersHalfwayPoint = myTbl.GetOtherHuntersProbableEntrance( self )
                        coroutine_yield()
                        local splitUpResult
                        local splitUpPos
                        local splitUpBubble
                        if otherHuntersHalfwayPoint then
                            splitUpPos = otherHuntersHalfwayPoint
                            splitUpBubble = self:GetPos():Distance( otherHuntersHalfwayPoint ) * 0.7
                            splitUpResult = terminator_Extras.getNearestPosOnNav( splitUpPos )

                        end

                        if splitUpResult and myTbl.areaIsReachable( self, splitUpResult.area ) then
                            -- flank em!
                            myTbl.SetupFlankingPath( self, result.pos, splitUpResult.area, splitUpBubble )
                            coroutine_yield()

                        end
                    end
                    -- cant flank
                    if not myTbl.primaryPathIsValid( self ) then
                        myTbl.SetupPathShell( self, result.pos )
                        coroutine_yield()

                    end
                    if not myTbl.primaryPathIsValid( self ) then
                        myTbl.zamb_NextPathAttempt = CurTime() + 5
                        data.toPos = nil
                        coroutine_yield( terminator_Extras.BOT_COROUTINE_RESULTS.WAIT )
                        return

                    end
                end

                local lookAtGoal = myTbl.zamb_LookAheadWhenRunning or not ( myTbl.IsSeeEnemy and myTbl.HasBrains )
                local result = myTbl.ControlPath2( self, lookAtGoal )
                coroutine_yield()

                if lookAtGoal then
                    myTbl.blockAimingAtEnemy = CurTime() + 0.15

                end

                if IsValid( myTbl.GetCachedDisrespector( self ) ) and myTbl.zamb_nextRandomFrenzy < CurTime() then
                    local add = 60
                    if myTbl.IsReallyAngry( self ) then
                        add = 5

                    elseif myTbl.IsAngry( self ) then
                        add = 30

                    end
                    myTbl.zamb_nextRandomFrenzy = CurTime() + add

                    myTbl.TaskComplete( self, "movement_wander" )
                    myTbl.StartTask( self, "movement_frenzy", "i want to attack random stuff" )

                elseif myTbl.nextInterceptTry < CurTime() and myTbl.interceptIfWeCan( self, nil, data ) then
                    coroutine_yield()
                    myTbl.nextInterceptTry = CurTime() + 1
                    if not myTbl.HasBrains then
                        local areasNearby = navmesh.Find( myTbl.lastInterceptPos, 250, 100, 100 )
                        local randomArea = areasNearby[math.random( 1, #areasNearby )]
                        if IsValid( randomArea ) and myTbl.areaIsReachable( self, randomArea ) then
                            myTbl.nextInterceptTry = CurTime() + 5
                            local randomPosNearby = randomArea:GetRandomPoint()
                            myTbl.TaskComplete( self, "movement_wander" )
                            myTbl.StartTask( self, "movement_followenemy", { overridePos = randomPosNearby }, "i can intercept someone" )
                            myTbl.lastInterceptPos = nil

                        end
                    else
                        local nearestArea = terminator_Extras.getNearestNav( myTbl.lastInterceptPos )
                        if IsValid( nearestArea ) and myTbl.areaIsReachable( self, nearestArea ) then
                            myTbl.nextInterceptTry = CurTime() + 15
                            local pos = nearestArea:GetRandomPoint()
                            myTbl.TaskComplete( self, "movement_wander" )
                            myTbl.StartTask( self, "movement_followenemy", { overridePos = pos }, "i can intercept someone" )
                            myTbl.lastInterceptPos = nil

                        end
                    end
                elseif goodEnemy and enemyIsReachable then
                    myTbl.TaskFail( self, "movement_wander" )
                    myTbl.StartTask( self, myTbl.ZAMB_ChaseTask( self ), "new enemy!" )

                elseif result then
                    data.toPos = nil
                    myTbl.zamb_NextPathAttempt = CurTime() + 1
                    coroutine_yield( terminator_Extras.BOT_COROUTINE_RESULTS.WAIT )

                else
                    coroutine_yield()

                end
            end,
        },
        -- climb the rot one hop at a time, no A*, see the top of "following rot"
        -- each hop smells a few rings out, then steps toward the worst rot smelled so far
        -- stops standing on the worst rot it's smelled, when nothing around beats it
        ["movement_rotsmell"] = {
            OnStart = function( self, data )
                local myTbl = entMeta.GetTable( self )
                myTbl.zamb_NextRotSmell = CurTime() + ROTSMELL_COOLDOWN
                if not myTbl.isUnstucking then
                    myTbl.InvalidatePath( self, "rotsmell_OnStart" )

                end
                data.CheckedAreas = {}
                data.WorstRotSmelled = 0
                data.WorstRotArea = nil
                data.HopsSinceWorse = 0
                data.Hops = 0
                data.CurrentTaskGoalPos = nil
                data.CurrentTaskGoalArea = nil
                data.HopGiveUpAt = 0

            end,
            EnemyFound = function( self, data )
                local myTbl = entMeta.GetTable( self )
                if not myTbl.IsSeeEnemy then return end
                local distToEnemy = myTbl.DistToEnemy
                if distToEnemy > myTbl.DuelEnemyDist * 4 then return end

                myTbl.TaskComplete( self, "movement_rotsmell" )
                if distToEnemy <= myTbl.DuelEnemyDist then
                    myTbl.StartTask( self, "movement_duelenemy_near", "i found an enemy, right here!" )

                else
                    myTbl.StartTask( self, "movement_handler", "i found an enemy!" )

                end
                self:RestartMotionCoroutine()

            end,
            BehaveUpdatePriority = function( self, data )
                local myTbl = entMeta.GetTable( self )
                if not myTbl.IsSeeEnemy then return end
                if myTbl.DistToEnemy > myTbl.DuelEnemyDist then return end

                myTbl.TaskComplete( self, "movement_rotsmell" )
                myTbl.StartTask( self, "movement_duelenemy_near", "i see an enemy!" )
                self:RestartMotionCoroutine()

            end,
            BehaveUpdateMotion = function( self, data )
                local myTbl = entMeta.GetTable( self )
                local myNav = myTbl.GetCurrentNavArea( self, myTbl )
                if not IsValid( myNav ) then
                    stopFollowingRot( self, myTbl, "i dont know where i am!", true )
                    return

                end

                local myPos = entMeta.GetPos( self )
                local goal = data.CurrentTaskGoalPos
                -- area too, or a hop that ends near a seam counts before we've stepped onto it
                local arrived = goal and myNav == data.CurrentTaskGoalArea and myPos:DistToSqr( goal ) < ROTSMELL_ARRIVE_DIST^2
                if goal and not arrived and data.HopGiveUpAt < CurTime() then
                    stopFollowingRot( self, myTbl, "i cant get over there", true )
                    return

                end

                if not goal or arrived then
                    if data.Hops >= ROTSMELL_MAX_HOPS then
                        stopFollowingRot( self, myTbl, "i've followed it far enough" )
                        return

                    end

                    local hoppable, cameFrom = smellAround( data, myNav )

                    local worstArea = data.WorstRotArea
                    if data.WorstRotSmelled <= 0 or not IsValid( worstArea ) then
                        stopFollowingRot( self, myTbl, "nothing smells around here" )
                        return

                    elseif worstArea == myNav then -- we've smelled SMELL_RINGS past it, so it really is the peak
                        stopFollowingRot( self, myTbl, "this is the worst rot yet" )
                        return

                    elseif data.HopsSinceWorse >= ROTSMELL_PATIENCE then
                        stopFollowingRot( self, myTbl, "the smell's fading" )
                        return

                    end

                    local bestArea, bestPos

                    -- smelled it this hop, follow the way the smell came, gets us through doors and around walls
                    local steps = stepsToward( cameFrom, myNav, worstArea )
                    if steps then
                        for i = math.min( #steps, ROTSMELL_HOP_RINGS ), 1, -1 do
                            coroutine_yield()
                            local pos = hopPosIfClear( self, myTbl, steps[i], myPos )
                            if pos then
                                bestArea, bestPos = steps[i], pos
                                break

                            end
                        end
                    end

                    -- smelled it on an earlier hop, or the way there's blocked, get as close as the crow flies
                    if not bestPos then
                        local candidates = {}
                        for _, area in ipairs( hoppable ) do
                            local pos = hopPosOnArea( area, myPos )
                            local distToWorst = pos:DistToSqr( worstArea:GetClosestPointOnArea( pos ) )
                            candidates[#candidates + 1] = { area = area, dist = distToWorst }

                        end
                        table.sort( candidates, function( a, b ) return a.dist < b.dist end )

                        for _, candidate in ipairs( candidates ) do
                            coroutine_yield()
                            local pos = hopPosIfClear( self, myTbl, candidate.area, myPos )
                            if pos then
                                bestArea, bestPos = candidate.area, pos
                                break

                            end
                        end
                    end

                    if not bestPos then
                        stopFollowingRot( self, myTbl, "i cant get any closer" )
                        return

                    end

                    data.Hops = data.Hops + 1
                    data.HopsSinceWorse = data.HopsSinceWorse + 1
                    data.CurrentTaskGoalPos = bestPos
                    data.CurrentTaskGoalArea = bestArea
                    -- brainless walk slow, give them time
                    data.HopGiveUpAt = CurTime() + 3 + ( myPos:Distance( bestPos ) / myTbl.WalkSpeed ) * 2

                end

                myTbl.GotoPosSimple( self, myTbl, data.CurrentTaskGoalPos, 10 )

            end,
        },
    }
end

-- radiation AOE -------------------------------------------------------------------------------
-- drops a persisting hot zone at our feet ( or at another spot ). the system is shared, see
-- lua/autorun/server/zambie_radiation.lua, so an atomic elite or anything else calls it the same way:
--
--   self:CreateRadiationField( 300, 8, 10 ) -- radius, damage every 0.5s, lifetime in seconds
--
-- damage is per half second, not a total, and the field never hurts its owner
function ENT:CreateRadiationField( radius, damage, lifetime, pos )
    if not SERVER then return end

    local spawnField = ( terminator_Extras and terminator_Extras.zamb_RadiationField ) or zamb_RadiationField
    if not spawnField then return end

    return spawnField( pos or self:GetPos(), radius, damage, lifetime, self )
end