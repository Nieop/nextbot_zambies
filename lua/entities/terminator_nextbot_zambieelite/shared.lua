AddCSLuaFile()

ENT.Base = "terminator_nextbot_zambie"
DEFINE_BASECLASS( ENT.Base )
ENT.PrintName = "Elite Zombie"
ENT.Spawnable = false
list.Set( "NPC", "terminator_nextbot_zambieelite", {
    Name = "Elite Zombie",
    Class = "terminator_nextbot_zambieelite",
    Category = "Nextbot Zambies",
} )

local entMeta = FindMetaTable( "Entity" )

-- stats ---------------------------------------------------------------------

-- 72 is the player hull this model is built on, so 82 is +10 tall. scaling is uniform and
-- multiplies the bounds, so the width is divided back out to land on 35 (32 + 3) wide
local BOUND_SCALE = 82 / 72
local HALF_WIDTH = 35 / 2 / BOUND_SCALE

ENT.TERM_MODELSCALE = BOUND_SCALE
ENT.CollisionBounds = { Vector( -HALF_WIDTH, -HALF_WIDTH, 0 ), Vector( HALF_WIDTH, HALF_WIDTH, 72 ) }

ENT.SpawnHealth = 500
ENT.HealthRegen = 10
ENT.HealthRegenInterval = 1

ENT.AccelerationSpeed = 1000
ENT.MoveSpeed = 200
ENT.RunSpeed = 330

-- stock claws roll 15-25 and the base zombie's 0.35 mul cuts that to ~5-9. flat 35 at mul
-- 1 so a hit on a player lands on 35 exactly
ENT.TERM_FISTS = "weapon_term_zombieclaws_elite"
ENT.FistDamageMul = 1

-- the base zombie has CanFindWeaponsOnTheGround = false and no movement_getweapon task, so
-- pickup needs both overrides further down
ENT.CanFindWeaponsOnTheGround = true
ENT.TERM_WEAPON_PROFICIENCY = WEAPON_PROFICIENCY_AVERAGE
ENT.DontShootThroughProps = true -- hold fire unless the shot is clear, like the soldier base

-- animations ----------------------------------------------------------------

local ZOMBIE_IDLE = ACT_HL2MP_IDLE_ZOMBIE
local ZOMBIE_WALK = ACT_HL2MP_WALK_ZOMBIE_01 or ZOMBIE_IDLE
local ZOMBIE_RUN = ACT_HL2MP_RUN_ZOMBIE or ( ZOMBIE_IDLE + 5 )

-- the inherited table maps ACT_MP_RUN to IDLE_ZOMBIE + 2, a walk variant on this model, so
-- at 330 he slid along the floor. these are the model's real run/walk/idle, with some
-- per-bot variation on the walk so a horde does not march in lockstep
local function zambieWalk( ent )
    return ZOMBIE_WALK + ( ent:GetCreationID() % 4 )
end

-- the terminator combine bots have no anim table at all: their armed walk/run is just the
-- HL2MP player set. while the elite holds a gun, use the same per-weapon activities
local holdTypeActs = {
    pistol   = { idle = ACT_HL2MP_IDLE_PISTOL,   walk = ACT_HL2MP_WALK_PISTOL,   run = ACT_HL2MP_RUN_PISTOL },
    revolver = { idle = ACT_HL2MP_IDLE_PISTOL,   walk = ACT_HL2MP_WALK_PISTOL,   run = ACT_HL2MP_RUN_PISTOL },
    smg      = { idle = ACT_HL2MP_IDLE_SMG1,     walk = ACT_HL2MP_WALK_SMG1,     run = ACT_HL2MP_RUN_SMG1 },
    ar2      = { idle = ACT_HL2MP_IDLE_AR2,      walk = ACT_HL2MP_WALK_AR2,      run = ACT_HL2MP_RUN_AR2 },
    shotgun  = { idle = ACT_HL2MP_IDLE_SHOTGUN,  walk = ACT_HL2MP_WALK_SHOTGUN,  run = ACT_HL2MP_RUN_SHOTGUN },
    crossbow = { idle = ACT_HL2MP_IDLE_CROSSBOW, walk = ACT_HL2MP_WALK_CROSSBOW, run = ACT_HL2MP_RUN_CROSSBOW },
    rpg      = { idle = ACT_HL2MP_IDLE_RPG,      walk = ACT_HL2MP_WALK_RPG,      run = ACT_HL2MP_RUN_RPG },
    physgun  = { idle = ACT_HL2MP_IDLE_PHYSGUN,  walk = ACT_HL2MP_WALK_PHYSGUN,  run = ACT_HL2MP_RUN_PHYSGUN },
    slam     = { idle = ACT_HL2MP_IDLE_SLAM,     walk = ACT_HL2MP_WALK_SLAM,     run = ACT_HL2MP_RUN_SLAM },
    grenade  = { idle = ACT_HL2MP_IDLE_GRENADE,  walk = ACT_HL2MP_WALK_GRENADE,  run = ACT_HL2MP_RUN_GRENADE },
    melee    = { idle = ACT_HL2MP_IDLE_MELEE,    walk = ACT_HL2MP_WALK_MELEE,    run = ACT_HL2MP_RUN_MELEE },
}

-- SelectWeightedSequence is not free and this is checked every frame, so cache per model
-- and act. a model that lacks an activity must never be handed it: the sequence search
-- then picks whatever fits, which is how an unarmed zombie ended up with the player run
local actCache = {}

local function modelHasAct( ent, act )
    if not isnumber( act ) then return false end

    local key = ent:GetModel() .. "\n" .. act
    local cached = actCache[ key ]
    if cached == nil then
        local ok, seq = pcall( ent.SelectWeightedSequence, ent, act )
        cached = ok and seq and seq > 0 or false
        actCache[ key ] = cached
    end

    return cached
end

-- nil while empty handed or on the claws
local function armedWeapon( ent )
    local wep = ent:GetActiveWeapon()
    if not IsValid( wep ) then return end
    if wep:GetClass() == ent.TERM_FISTS or ent:IsFists() then return end

    return wep
end

-- nil means "not armed, or this model has no player anim for it", and the caller keeps the
-- zombie animations
local function armedAct( ent, kind )
    local wep = armedWeapon( ent )
    if not wep then return end

    local acts = holdTypeActs[ wep:GetHoldType() ]
    if acts and modelHasAct( ent, acts[ kind ] ) then return acts[ kind ] end

    -- the generic player idle is not a gun pose, so there is no sane idle fallback
    if kind == "idle" then return end

    local generic = ( kind == "run" ) and ACT_HL2MP_RUN or ACT_HL2MP_WALK
    if modelHasAct( ent, generic ) then return generic end
end

local function zombieRun( ent )
    if modelHasAct( ent, ZOMBIE_RUN ) then return ZOMBIE_RUN end

    return zambieWalk( ent )
end

-- the model has no gun animations at all, so firing and reloading must not change the act
-- either: it would swap the legs to a static pose for the duration. resolve both to the act
-- the movement is already playing, so the legs keep cycling while he shoots or reloads
local function currentMoveAct( ent )
    local motionAct = ent.MotionTypeActivities[ ent:GetMotionType() ]
    if not motionAct then return end

    return ent:TranslateActivity( motionAct )
end

ENT.IdleActivityTranslations = {
    [ACT_MP_STAND_IDLE]                 = function( ent ) return armedAct( ent, "idle" ) or ZOMBIE_IDLE end,
    [ACT_MP_WALK]                       = function( ent ) return armedAct( ent, "walk" ) or zambieWalk( ent ) end,
    [ACT_MP_RUN]                        = function( ent ) return armedAct( ent, "run" ) or zombieRun( ent ) end,
    [ACT_MP_CROUCH_IDLE]                = ZOMBIE_IDLE,
    [ACT_MP_CROUCHWALK]                 = ZOMBIE_WALK,
    [ACT_MP_ATTACK_STAND_PRIMARYFIRE]   = currentMoveAct,
    [ACT_MP_ATTACK_CROUCH_PRIMARYFIRE]  = currentMoveAct,
    [ACT_MP_RELOAD_STAND]               = currentMoveAct,
    [ACT_MP_RELOAD_CROUCH]              = currentMoveAct,
    [ACT_MP_JUMP]                       = ACT_HL2MP_JUMP_ZOMBIE or ACT_HL2MP_JUMP_FIST,
    [ACT_MP_SWIM]                       = ACT_HL2MP_SWIM,
    [ACT_LAND]                          = ACT_LAND,
}

-- hooks ---------------------------------------------------------------------

-- anything that still forces an act change (motion type flicking to walk for a frame, a
-- posture restarting) goes through StartActivity, which resets the cycle. carry the old
-- cycle over when the act change lands on the same sequence, so the stride never jumps
local baseStartActivity = BaseClass.StartActivity or entMeta.StartActivity

function ENT:StartActivity( act )
    local seq = self:GetSequence()
    local cycle = self:GetCycle()

    baseStartActivity( self, act )

    if seq > 0 and self:GetSequence() == seq and cycle > 0 then
        self:SetCycle( math.min( cycle, 0.999 ) )
    end
end

-- every successful shot calls this, which plays the translated attack act as a gesture.
-- the model has no firing animation, so that gesture is a second copy of the movement
-- sequence blended in from its first frame each shot -- the legs locking mid-run. nothing
-- to play here, and no caller uses the return value
function ENT:DoRangeGesture()
end

-- the zambie duels from 450, terminator_nextbot from 700. with a gun he should engage at a
-- terminator's distance
local ZOMBIE_DUEL_DIST = 450
local ARMED_DUEL_DIST = 700

function ENT:AdditionalThink()
    BaseClass.AdditionalThink( self )

    self.DuelEnemyDist = armedWeapon( self ) and ARMED_DUEL_DIST or ZOMBIE_DUEL_DIST
end

-- the base's weapon search, prepended to a zambie task that never had it: if it spots a gun
-- worth grabbing it starts movement_getweapon and skips the rest
local function withWeaponSearch( taskName, original )
    return function( bot, data, interval )
        local myTbl = entMeta.GetTable( bot )

        if not myTbl.IsSeeEnemy then
            local canGet, potentialWep = myTbl.canGetWeapon( bot )
            if canGet and myTbl.getTheWeapon( bot, taskName, potentialWep ) then return end
        end

        return original( bot, data, interval )
    end
end

function ENT:DoCustomTasks( defaultTasks )
    BaseClass.DoCustomTasks( self, defaultTasks )

    -- the zambie task list leaves this out, and the soldier tasks are where the pickup lives
    self.TaskList["movement_getweapon"] = defaultTasks["movement_getweapon"]

    for _, taskName in ipairs( { "movement_wander", "movement_followenemy" } ) do
        local task = self.TaskList[ taskName ]
        if task and task.BehaveUpdateMotion then
            task.BehaveUpdateMotion = withWeaponSearch( taskName, task.BehaveUpdateMotion )
        end
    end
end

-- client --------------------------------------------------------------------

if CLIENT then
    language.Add( "terminator_nextbot_zambieelite", ENT.PrintName )

    -- the model has no player_color proxy, so GetPlayerColor alone shows no tint; modulate
    -- the draw instead and put the modulation back to white afterwards
    function ENT:Draw()
        render.SetColorModulation( 1, 0.95, 0.62 )
        self:DrawModel()
        render.SetColorModulation( 1, 1, 1 )
    end
end
