AddCSLuaFile()

-- the atomic at the mecha elite's size: same corpse, same rocket blast, same hot zone, only the body
-- differs. the engine draws it at 2.25 against the plain atomic's inherited 1.2
ENT.Base = "terminator_nextbot_zambieatomic"
DEFINE_BASECLASS( ENT.Base )
ENT.PrintName = "Zombie Atomic Elite"
ENT.Spawnable = false
ENT.Author = "regunkyle"
list.Set( "NPC", "terminator_nextbot_zambieatomicelite", {
    Name = "Zombie Atomic Elite",
    Class = "terminator_nextbot_zambieatomicelite",
    Category = "Nextbot Zambies",
} )

-- the mecha elite's body, copied whole. the engine scales the mesh uniformly and the base multiplies
-- these bounds by that same scale, so the hull lands on the mecha elite's own footprint: 36 wide and
-- 63 tall once TERM_MODELSCALE is applied
ENT.TERM_MODELSCALE = 2.25
ENT.CollisionBounds = { Vector( -8, -8, 0 ), Vector( 8, 8, 28 ) }
ENT.CrouchCollisionBounds = { Vector( -6, -6, 0 ), Vector( 6, 6, 16 ) }

-- same hull as the mecha elite, so it should shove things like one instead of like the 1000 mass it
-- would otherwise inherit from the plain mecha
ENT.MyPhysicsMass = 5000

ENT.SpawnHealth = 5000

-- the mecha elite's awareness rather than the atomic's: a crowd zambie without an enemy thinks at
-- half rate ( aicore, in the terminator base ), which reads as spotting players much later. the
-- MaxSeeEnemyDistance cap itself is the base 3000 and neither elite touches it, and players ignore
-- that cap but for fog, so the scan rate is the part that actually differs
ENT.IsFodder = false

-- a second, smaller headcrab perched on the right shoulder, beside the one the model already wears.
-- this one is not in the extras list any more: an extras entry is parented to the bone with a fixed
-- local angle, and the shoulder moves with the idle, so whatever angle is baked in at spawn is only
-- right in that one pose. instead it is drawn here each frame (see the CLIENT block), which lets the
-- facing be read from the entity every frame no matter what the shoulder animation is doing

if SERVER then
    util.PrecacheModel( "models/headcrabclassic.mdl" )
end

-- the mecha elite's melee, at its non-enraged number: same 15-25 claw roll, so FistDamageMul 15 gives
-- 225-375 on players, 240-400 on npcs and 270-450 on props. the atomic chain would otherwise inherit
-- the plain mecha's 3 ( 45-75 ). there is no rage state here to raise it to the elite's 21
ENT.FistDamageMul = 15

-- where the crab sits, in the entity's own frame. shared by both realms: the client draws the crab
-- there, and the server fires the salvo from the same point, so the balls leave the crab itself and
-- not the shoulder it happens to be sitting on
local CRAB_RIGHT = 6      -- units toward the zombie's own right, out onto the deltoid
local CRAB_UP    = -3     -- units up, to sit on top of the shoulder
local CRAB_FWD   = 3      -- units forward of the shoulder

-- the shield layers are real entities, one per layer, so each has its own charge counter and its
-- own down clock. the name is needed in both realms and by the client's draw, so it lives up here
local SHIELD_CLASS = "zambie_elite_shield"

-- the personal radiation is a field from the shared system ( see autorun/server/zambie_radiation.lua )
-- rather than a second damage loop of its own, pinned to the bot instead of dropped where it was
-- made: AURA_RADIUS is 360 against a 300 unit outermost shield, so there is no safe ring between
-- "inside the bubbles" and "outside the radiation". AURA_DPS is damage per second - the system
-- ticks twice a second - and the field is re-made well before AURA_LIFETIME runs out
local AURA_RADIUS = 360
local AURA_DPS = 30
local AURA_LIFETIME = 300

-- the skin climbs with the bot: untouched where it spawned, red once it has shed its first third,
-- orange once it is down to its last, and yellow on the body it leaves behind. every stage is the
-- same sheet - the same grain, the same patches in the same places - only recoloured, so the change
-- reads as heat moving through the structure rather than a different creature. each one is
-- self-illuminated through a mask built from its own patches, so in an unlit room the colour
-- survives while the dark grain falls into shadow. the applied name is kept on the entity so the
-- swap only runs when the stage actually changes
local SKIN_NORMAL = ""
local SKIN_RED    = "zambie_elite/elite_red"
local SKIN_ORANGE = "zambie_elite/elite_orange"
local SKIN_DEAD   = "zambie_elite/elite_yellow"

local function skinForStage( stage )
    if stage >= 3 then return SKIN_ORANGE end
    if stage >= 2 then return SKIN_RED end
    return SKIN_NORMAL
end

-- the model is a zombie with a headcrab welded into it, and both share one material list. a
-- whole-entity SetMaterial repaints every slot at once, which paints over the crab as well, so the
-- skin goes on one sub-material at a time and any slot whose material belongs to the crab is left
-- exactly as it shipped. the slot list is read off the model itself, since the order is the model's
local CRAB_MAT_KEY = "headcrab"

local function skinSlots( self )
    local slots = self.ZambieSkinSlots
    if slots then return slots end

    slots = {}
    for i, name in ipairs( self:GetMaterials() ) do
        if not string.find( string.lower( name ), CRAB_MAT_KEY, 1, true ) then
            slots[ #slots + 1 ] = i - 1 -- SetSubMaterial counts from 0, GetMaterials counts from 1
        end
    end

    -- an empty list means the model has not handed its materials out yet, so do not cache that and
    -- the next poll tick simply tries again
    if #slots > 0 then self.ZambieSkinSlots = slots end

    return slots
end

local function syncSkin( self )
    local want = skinForStage( self:GetNWInt( "AtomicStage", 1 ) )
    if self.ZambieSkin == want then return end

    local slots = skinSlots( self )
    if #slots == 0 then return end

    self.ZambieSkin = want

    -- stage one is whatever the spawn left behind: the body slot holds the atomic's concrete sheet
    -- and the rest is the model's own. until a painted stage has been up there is nothing stored to
    -- put back, so touching the slots here would only paint the concrete off the bot
    if want == SKIN_NORMAL then
        local prev = self.ZambieSkinPrev
        if not prev then return end

        self.ZambieSkinPrev = nil
        for _, slot in ipairs( slots ) do
            self:SetSubMaterial( slot, prev[ slot ] or "" )
        end
        return
    end

    -- the originals are stored once, on the first painted stage, and read from the live override
    -- rather than the model: the body slot was handed its concrete material at spawn, and that is
    -- what has to come back on the way down. climbing red into orange just repaints over red
    if not self.ZambieSkinPrev then
        local mats = self:GetMaterials()
        local prev = {}
        for _, slot in ipairs( slots ) do
            local override = self:GetSubMaterial( slot )
            prev[ slot ] = ( override and override ~= "" ) and override or mats[ slot + 1 ]
        end
        self.ZambieSkinPrev = prev
    end

    for _, slot in ipairs( slots ) do
        self:SetSubMaterial( slot, want )
    end
end

-- the corpse is the last state of the skin, not whatever stage it died in. the base copies the
-- bot's materials onto the ragdoll before this runs, so painting the slots here simply covers the
-- copy; the headcrab slot is skipped by the same list the living skin uses, so the crab stays itself
function ENT:AdditionalRagdollDeathEffects( ragdoll )
    if not IsValid( ragdoll ) then return end

    local slots = skinSlots( ragdoll )
    if #slots == 0 then return end

    for _, slot in ipairs( slots ) do
        ragdoll:SetSubMaterial( slot, SKIN_DEAD )
    end
end

if CLIENT then
    language.Add( "terminator_nextbot_zambieatomicelite", ENT.PrintName )

    local CRAB_MODEL = "models/headcrabclassic.mdl"
    local CRAB_BONE  = "ValveBiped.Bip01_R_Clavicle"

    -- the crab rides the right shoulder and is drawn every frame. it is not in the extras list,
    -- because that bakes one pose into the angle; here the facing is set from the entity each frame.
    local CRAB_SCALE = 1.375  -- absolute, not multiplied by the zombie's model scale
    local CRAB_YAW   = 0      -- 0 faces where the zombie faces; +90 turns it to face the worn crab
    local CRAB_ROLL  = 30     -- bank about the crab's own facing axis; flip the sign to bank left
    local CRAB_PITCH = 20     -- nose down about the crab's own right axis; negative tips it up

    local live = {}

    -- where the crab actually is, and how it is turned. solved from the shoulder bone every frame so
    -- the rig's animation carries it; the offset is captured once, in the clavicle's own frame, so
    -- the crab turns and slides with the shoulder instead of staying locked to the entity's yaw
    local function crabTransform( ent )
        local bone = ent.ZambieShoulderCrabBone
        if not bone then
            bone = ent:LookupBone( CRAB_BONE )
            if not bone then return nil end
            ent.ZambieShoulderCrabBone = bone
        end

        local bpos, bang = ent:GetBonePosition( bone )
        if not bpos then return nil end

        if not ent.ZambieCrabLocalPos then
            local entAng = ent:GetAngles()
            local worldAng = Angle( CRAB_PITCH, entAng.y + CRAB_YAW, CRAB_ROLL )
            local worldPos = bpos + entAng:Right() * CRAB_RIGHT + entAng:Up() * CRAB_UP + entAng:Forward() * CRAB_FWD

            local localPos, localAng = WorldToLocal( worldPos, worldAng, bpos, bang )
            ent.ZambieCrabLocalPos = localPos
            ent.ZambieCrabLocalAng = localAng
        end

        local pos, ang = LocalToWorld( ent.ZambieCrabLocalPos, ent.ZambieCrabLocalAng, bpos, bang )

        -- the charge flame reads this too, on a frame where the bone cannot be solved
        ent.ZambieCrabPos = pos
        return pos, ang
    end

    local function updateCrab( ent )
        local csm = ent.ZambieShoulderCrab
        if not IsValid( csm ) then return false end

        local pos, ang = crabTransform( ent )
        if not pos then return false end

        csm:SetPos( pos )
        csm:SetAngles( ang )
        csm:DrawModel()
        return true
    end

    hook.Add( "PreDrawOpaqueRenderables", "zambie_elite_shouldercrab", function()
        for i = #live, 1, -1 do
            local ent = live[ i ]
            if not IsValid( ent ) then
                local csm = ent and ent.ZambieShoulderCrab
                if IsValid( csm ) then csm:Remove() end
                table.remove( live, i )
            else
                -- never drop a live entity on a failed frame: bones and the model are not always
                -- ready the instant the entity appears, so a miss is retried rather than removed
                updateCrab( ent )
            end
        end
    end )

    hook.Add( "EntityRemoved", "zambie_elite_shouldercrab", function( ent )
        if IsValid( ent.ZambieShoulderCrab ) then ent.ZambieShoulderCrab:Remove() end
        ent.ZambieShoulderCrab = nil
    end )

    -- the crab's warning flame --------------------------------------------------------------------
    -- a volley is announced: the crab burns for two seconds before the first ball leaves, so the
    -- fire tells you both that something is coming and where it will come from. the sprite is the
    -- engine's own particle/fire - the same one the fireball's trail burns with - and it ramps up as
    -- the shot closes in. emitted where the crab is drawn, not at the shoulder bone under the shell
    local BURN_TIME = 2 -- matches SALVO_WINDUP on the server

    local CRAB_FIRE = "particle/fire"
    if Material( CRAB_FIRE ):IsError() then CRAB_FIRE = "atomic/mine_glow" end

    local MAX_PUFFS = 180 -- ceiling on live sprites per bot; the ramp tops out far below this

    local burning = {} -- ent -> { emitter, since, parts }

    -- a sprite dropped into the world stays where it was dropped, so a charging elite that keeps
    -- walking drags its own warning flame out behind it and the fire ends up reading as a trail
    -- across the pavement. the puffs are carried instead: each keeps the offset it was born with
    -- and its position is solved again from the crab every frame, so the flame stays wrapped round
    -- the crab whether it is standing still or closing the distance
    local function carryPuffs( state, now, pos )
        local parts = state.parts

        for i = #parts, 1, -1 do
            local p = parts[ i ]

            if not pos or now - p.born >= p.life then
                parts[ i ] = parts[ #parts ]
                parts[ #parts ] = nil
            else
                p.obj:SetPos( pos + p.off + Vector( 0, 0, p.rise * ( now - p.born ) ) )
            end
        end
    end

    hook.Add( "Think", "zambie_elite_crabfire", function()
        local now = CurTime()

        for ent, state in pairs( burning ) do
            if not IsValid( ent ) or not ent:GetNWBool( "CrabCharging" ) then
                -- the sprites already out burn down on their own clock, in under a third of a second
                state.emitter:Finish()
                burning[ ent ] = nil
            end
        end

        for _, ent in ipairs( ents.FindByClass( "terminator_nextbot_zambieatomicelite" ) ) do
            if ent:GetNWBool( "CrabCharging" ) then
                -- the bone, not the last draw: the flame has to lead the render, not trail it
                local pos = crabTransform( ent ) or ent.ZambieCrabPos

                if pos and EyePos():DistToSqr( pos ) < 16000000 then
                    local state = burning[ ent ]
                    if not state then
                        state = { emitter = ParticleEmitter( pos, false ), since = now, parts = {} }
                        burning[ ent ] = state
                    end

                    local frac = math.Clamp( ( now - state.since ) / BURN_TIME, 0, 1 )
                    local puff = state.emitter

                    carryPuffs( state, now, pos )

                    local room = MAX_PUFFS - #state.parts
                    for _ = 1, math.min( 1 + math.floor( frac * 3 ), room ) do
                        local off = VectorRand() * ( 3 + 4 * frac )
                        local p = puff:Add( CRAB_FIRE, pos + off )
                        if p then
                            local life = math.Rand( 0.22, 0.34 )

                            p:SetDieTime( life )
                            p:SetStartAlpha( 160 + 90 * frac )
                            p:SetEndAlpha( 0 )
                            p:SetStartSize( 8 + 8 * frac )
                            p:SetEndSize( 20 + 16 * frac )
                            p:SetLighting( false )
                            p:SetCollide( false )
                            p:SetRoll( math.Rand( 0, 360 ) )
                            p:SetRollDelta( math.Rand( -3, 3 ) )
                            -- the drift is ours now: velocity and gravity are zeroed so nothing
                            -- fights the position that carryPuffs sets every frame
                            p:SetVelocity( Vector( 0, 0, 0 ) )
                            p:SetGravity( Vector( 0, 0, 0 ) )
                            p:SetColor( 255, 190 + math.floor( 55 * frac ), 90 + math.floor( 110 * frac ) )

                            state.parts[ #state.parts + 1 ] = {
                                obj  = p,
                                off  = off,
                                born = now,
                                life = life,
                                rise = 40 + 40 * frac, -- units per second of lift, applied as it ages
                            }
                        end
                    end

                    local dlight = DynamicLight( ent:EntIndex() + 40000 )
                    if dlight then
                        dlight.pos = pos
                        dlight.r = 255
                        dlight.g = 150
                        dlight.b = 60
                        dlight.brightness = 1.2 + frac
                        dlight.Decay = 300
                        dlight.Size = 200
                        dlight.DieTime = now + 0.1
                    end
                end
            end
        end
    end )

    -- called from the base's Initialize, client side only
    function ENT:AdditionalClientInitialize()
        local csm = ClientsideModel( CRAB_MODEL, RENDERGROUP_OPAQUE )
        if not IsValid( csm ) then return end

        csm:SetNoDraw( true )
        csm:SetModelScale( CRAB_SCALE, 0 )
        self.ZambieShoulderCrab = csm
        live[ #live + 1 ] = self
    end

    -- the chest glow: the mine lamp's own sprite, much wider and much dimmer than the lamp, anchored
    -- on the spine bone so it sits at the chest. it breathes slowly and stays low in alpha, so it
    -- reads as light leaking out of the concrete rather than a lamp bolted to the torso
    local CORE_GLOW  = Material( "atomic/mine_glow" )
    local CORE_HALO  = 120  -- world units across: the body is ~63 tall at the elite's scale
    local CORE_INNER = 42
    local CORE_PULSE = 1.4  -- radians a second, a fifth of the mine's
    local CORE_BACK  = 34   -- how far behind the body the sprite sits, so the torso hides its middle
    local CHEST_BONE = "ValveBiped.Bip01_Spine1" -- the bone the chest mine rides

    -- the same flicker the hopper's lamp uses, on the same flag: once the elite's death protection
    -- is spent, the chest leak is running on fumes too - surges, stutters, cuts out - until the
    -- guard re-arms. a plain atomic never sets the flag, so this reads as a steady breath
    local function guardFlicker( ent )
        if not ent:GetNWBool( "AtomicGuardSpent" ) then return 1 end

        local t = CurTime()
        local surge = 0.5 + 0.5 * math.sin( t * 7.3 )
        local beat = 0.5 + 0.5 * math.sin( t * 2.1 + 1.7 )
        local cut = math.sin( t * 11.9 + 0.4 ) > 0.86 and 0.06 or 1

        return ( 0.16 + 0.84 * surge * beat ) * cut
    end

    hook.Add( "PostDrawTranslucentRenderables", "zambie_elite_coreglow", function( drawingDepth, drawingSkybox )
        if drawingDepth or drawingSkybox then return end

        local list = ents.FindByClass( "terminator_nextbot_zambieatomicelite" )
        if #list == 0 then return end

        local breath = 0.55 + 0.45 * ( 0.5 + 0.5 * math.sin( CurTime() * CORE_PULSE ) )
        local eye = EyePos()
        render.SetMaterial( CORE_GLOW )

        for _, ent in ipairs( list ) do
            -- the light belongs to the bot, not to whatever ragdoll it leaves behind
            if ent:Health() > 0 then
                local bone = ent.ZambieCoreGlowBone
                if bone == nil then
                    bone = ent:LookupBone( CHEST_BONE ) or false
                    ent.ZambieCoreGlowBone = bone
                end

                local chest
                if bone then chest = ent:GetBonePosition( bone ) end
                -- the bone is not always valid on the first frame or two after spawn
                if not chest then chest = ent:WorldSpaceCenter() + Vector( 0, 0, 10 ) end

                -- nudging the sprite along the view ray does not move it on screen, it only fixes the
                -- depth: sitting it behind the torso lets the body hide the middle and leaves the
                -- glow spilling around the silhouette, like the light is in the room behind it.
                -- walls still occlude it, so this is a glow, not an x-ray
                local dir = eye - chest
                local dist = dir:Length()
                if dist > 1 then
                    dir:Mul( 1 / dist )
                else
                    dir = vector_origin
                end
                local pos = chest - dir * math.min( CORE_BACK, dist * 0.5 )

                local a = breath * 255 * guardFlicker( ent )
                render.DrawSprite( pos, CORE_HALO, CORE_HALO, Color( 55, 120, 220, math.floor( a * 0.09 ) ) )
                render.DrawSprite( pos, CORE_INNER, CORE_INNER, Color( 165, 215, 255, math.floor( a * 0.13 ) ) )
            end
        end
    end )

    -- the hazard mark: the radiation trefoil rebuilt from the warning symbol, white on transparency
    -- so the same light blue as the chest leak can be laid over it. a billboard above the skull, so
    -- it reads from any angle and never turns with the body
    local RAD_SYMBOL = Material( "atomic/rad_symbol" )
    local HAZARD_HEIGHT = 84 -- the body is 63 tall at the elite's scale
    local HAZARD_PULSE = 1.8

    -- the dome texture is horizontally uniform, so a sphere drawn with it reads as a flat blue
    -- shell instead of a tiled map. the radius of each shell comes from its entity
    local SHIELD_SHELL = Material( "atomic/rad_dome" )

    hook.Add( "PostDrawTranslucentRenderables", "zambie_elite_hazard", function( drawingDepth, drawingSkybox )
        if drawingDepth or drawingSkybox then return end

        local list = ents.FindByClass( "terminator_nextbot_zambieatomicelite" )
        if #list == 0 then return end

        local pulse = 0.5 + 0.5 * math.sin( CurTime() * HAZARD_PULSE )
        local shields = ents.FindByClass( SHIELD_CLASS )

        for _, ent in ipairs( list ) do
            -- the mark belongs to the bot, not to whatever ragdoll it leaves behind
            if ent:Health() > 0 then
                local stage = ent:GetNWInt( "AtomicStage", 1 )

                -- everything drawn here belongs to the damaged half of its life, so the stage is
                -- asked once: stage one wears none of it
                if stage >= 2 then
                    -- the mark is a warning about what is coming, not a label it wears from the
                    -- start. size and brightness climb with the stage, at triple the width it
                    -- began at, so it reads as a projection over the bot rather than a badge
                    local size = ( 74 + stage * 6 ) * 3
                    local alpha = 55 + stage * 25 + pulse * 20

                    render.SetMaterial( RAD_SYMBOL )
                    render.DrawSprite( ent:GetPos() + Vector( 0, 0, HAZARD_HEIGHT ), size, size,
                        Color( 140, 200, 255, math.floor( alpha ) ) )

                    -- every live layer draws, so the shells read as an inner, a middle and an outer
                    -- bubble at 180, 240 and 300 units. a layer that breaks is deleted from the
                    -- world outright, so what is left on screen is only ever the layers that are
                    -- actually up: knock the outermost down and the bubble drops to the next one
                    render.SetMaterial( SHIELD_SHELL )

                    for _, s in ipairs( shields ) do
                        if s:GetElite() == ent then
                            local wear = 1 - s:GetCharges() / math.max( s:GetMaxCharges(), 1 )
                            render.DrawSphere( ent:WorldSpaceCenter(), s:GetRadius(), 16, 16,
                                Color( 96, 158, 222, 26 + 34 * wear ) )
                        end
                    end

                    -- the radiation aura, drawn from the bot every frame so it travels with it,
                    -- and kept on into the third stage where the zone is the last thing keeping
                    -- players off it. a sphere a step outside the outer shell, faint and slow, so
                    -- it reads as a radius to stay out of rather than a fourth bubble to shoot
                    -- through. the tint is white, the same as the radiationpulse effect draws its
                    -- shells: the blue is baked into atomic/rad_dome, so this reads as the
                    -- fireball's own radiation zone rather than the shields' version
                    local auraPulse = 0.5 + 0.5 * math.sin( CurTime() * 2.4 )
                    render.SetMaterial( SHIELD_SHELL )
                    render.DrawSphere( ent:WorldSpaceCenter(), AURA_RADIUS, 20, 20,
                        Color( 255, 255, 255, math.floor( 10 + 18 * auraPulse ) ) )
                end
            end
        end
    end )
    return
end

-- no landing stomp for the elite: the mecha chain's OnLandOnGround calls CreateShockwave at 350+
-- units of fall height, and the atomic ( and so the elite ) inherits that handler unchanged. the
-- arrival should be quiet rather than cratering the street; the death blast and hot zone are separate
-- and stay. CreateShockwave is only ever called from that landing handler ( see mecha/shared.lua )
if SERVER then
    function ENT:CreateShockwave() end
end

-- stages and shields -------------------------------------------------------------------------
-- the elite fights in three states, read from its health fraction on every poll tick: above two
-- thirds it is itself, between two thirds and a third the shoulder crab hoists the shield
-- emitters, and under a third it is running on whatever boilers are left. the shields belong to the
-- damaged half of its life: three layers, and each one further in takes more hits - the outermost
-- shell holds 50, the middle 100, the core 150. a layer that breaks is gone for ten seconds
local STAGE_TWO_AT = 2 / 3
local STAGE_THREE_AT = 1 / 3
local SHIELD_COUNT = 3
local SHIELD_HITS = 50
local SHIELD_HITS_STEP = 50
local SHIELD_BASE = 180
local SHIELD_STEP = 60
local SHIELD_REBUILD = 10

-- death protection. the first hit that would empty the bar is refused and the bot comes back at
-- REVIVE_HEALTH instead. after that it climbs REVIVE_HEAL_PER_SEC per second until it is back in
-- the first stage ( above two thirds ), and only then does the protection re-arm for the next death
local REVIVE_HEALTH = 1000
local REVIVE_HEAL_PER_SEC = 50

-- a shell does not care what hit it: one hit costs one charge, whether it is a pistol round, a
-- shot, a shotgun pellet or a tau slug. that is what keeps every weapon useful against the stack -
-- nothing is shrugged off because its damage number is small, and nothing is amplified because it is
-- big. only the count of hits matters

-- what counts as a projectile. read from the globals rather than written out, so a build missing a
-- damage type simply does not block it instead of erroring at load
local function dmgBit( name )
    local v = _G[ name ]
    if type( v ) ~= "number" then return 0 end
    return v
end

local PROJECTILE_TYPES = bit.bor(
    dmgBit( "DMG_BULLET" ),
    dmgBit( "DMG_BLAST" ),
    dmgBit( "DMG_SNIPER" )
)

-- a layer is a real entity that exists only while it is holding. when its charges run out it is
-- removed from the world outright and a fresh one is built after ten seconds, so a broken layer is
-- not a hidden or faded shell that some other draw could still pick up - there is nothing there at
-- all. the elite keeps one slot per tier: 1 innermost to SHIELD_COUNT outermost, and the charge
-- count climbs as the shell sits deeper: outermost takes SHIELD_HITS hits, each step inward adds
-- SHIELD_HITS_STEP, so three tiers come out 50 / 100 / 150
local function spawnLayer( self, tier )
    local s = ents.Create( SHIELD_CLASS )
    if not IsValid( s ) then return nil end

    s:SetElite( self )
    s:SetTier( tier )
    s:SetRadius( SHIELD_BASE + ( tier - 1 ) * SHIELD_STEP )
    s:SetMaxHP( SHIELD_HITS + ( SHIELD_COUNT - tier ) * SHIELD_HITS_STEP )
    s:SetPos( self:WorldSpaceCenter() )
    s:Spawn()

    return s
end

local function ensureShields( self )
    local list = self.AtomicShields or {}

    for tier = 1, SHIELD_COUNT do
        if not IsValid( list[ tier ] ) then
            local rebuildAt = self.AtomicRebuildAt and self.AtomicRebuildAt[ tier ]

            if not rebuildAt or CurTime() >= rebuildAt then
                list[ tier ] = spawnLayer( self, tier )
                if self.AtomicRebuildAt then self.AtomicRebuildAt[ tier ] = nil end
            end
        end
    end

    self.AtomicShields = list
end

-- a layer that broke stays gone for ten seconds. the tier, not the position in the list, decides
-- which shell it is, so losing the middle one and rebuilding it later does not shift the others
function ENT:ScheduleRebuild( tier )
    self.AtomicRebuildAt = self.AtomicRebuildAt or {}
    self.AtomicRebuildAt[ tier ] = CurTime() + SHIELD_REBUILD
end

local function updateStage( self )
    local maxHp = self:GetMaxHealth()
    if not maxHp or maxHp <= 0 then maxHp = self.SpawnHealth or 1 end

    local frac = self:Health() / maxHp
    local stage = 1
    if frac <= STAGE_THREE_AT then
        stage = 3
    elseif frac <= STAGE_TWO_AT then
        stage = 2
    end

    -- the layers exist from the first tick, whether or not they are switched on. stage one only
    -- disables them: they stop drawing and stop eating anything, but their charges are left exactly
    -- where they were, so a bot that flickers across two thirds does not get free charges back
    ensureShields( self )

    local previous = self.AtomicStage or 1
    if stage == previous then return end

    self.AtomicStage = stage
    self:SetNWInt( "AtomicStage", stage )

    -- passing a stage downward borrows the mecha elite's enrage whole: the strider roar, the shake,
    -- the sparks crawling over the shell and the taunt gesture. it only fires on the way down -
    -- healing back up a stage is a quiet climb, not a second announcement
    if stage > previous then
        self:EmitSound( "npc/strider/strider_pain" .. math.random( 1, 5 ) .. ".wav", 110, 60 )
        self:EmitSound( "ambient/levels/labs/electric_explosion1.wav", 110, 70 )

        util.ScreenShake( self:GetPos(), 25, 10, 2, 3000 )

        for i = 1, 11 do
            timer.Simple( i * 0.1, function()
                if not IsValid( self ) then return end

                local pos = self:WorldSpaceCenter()
                local sparks = EffectData()
                sparks:SetOrigin( pos + VectorRand() * 50 )
                sparks:SetNormal( VectorRand() )
                sparks:SetMagnitude( 10 )
                sparks:SetScale( 5 )
                sparks:SetRadius( 10 )
                util.Effect( "ElectricSpark", sparks )
            end )
        end

        self:ZAMB_AngeringCall( true, 1, false )
    end
end

-- the one place a layer is charged, whatever charged it: the bullet gate, the damage gate, or a
-- shell catching a projectile entity. layers are ranked 1 ( innermost ) to SHIELD_COUNT ( outermost ),
-- so the outer one is eaten first and anything it cannot absorb carries inward. returns the hits
-- still left over, 0 when the stack swallowed the lot
function ENT:SpendShields( hits )
    local list = self.AtomicShields
    if not list or hits <= 0 then return hits end

    -- stage one is the switched-off state: the shells are there, but they hold nothing back
    if self:GetNWInt( "AtomicStage", 1 ) < 2 then return hits end

    local broke = false
    for tier = SHIELD_COUNT, 1, -1 do
        if hits <= 0 then break end

        local s = list[ tier ]
        if IsValid( s ) then
            local left = s:GetCharges()
            if left > 0 then
                local absorbed = math.min( left, hits )
                s:SetCharges( left - absorbed )
                hits = hits - absorbed

                if s:GetCharges() <= 0 then
                    -- out of the world, not just out of sight: nothing can draw or hit it until the
                    -- rebuild clock runs out and ensureShields puts a fresh one in this slot
                    self:ScheduleRebuild( tier )
                    list[ tier ] = nil
                    s:Remove()
                    broke = true
                end
            end
        end
    end

    if broke then
        self:EmitSound( "physics/glass/glass_impact_bullet1.wav", 85, 100 )
    end

    return hits
end

-- true when a point is already past every live shell, i.e. inside the outermost bubble. a shot
-- fired from in there never crosses a layer on its way to the body, so the shields should not bill
-- for it - otherwise anyone standing in the bubble is shooting a bot that cannot be hurt
function ENT:InsideShell( pos )
    local list = self.AtomicShields
    if not list or not pos then return false end

    local best = 0
    for _, s in pairs( list ) do
        if IsValid( s ) then
            local r = s:GetRadius()
            if r > best then best = r end
        end
    end

    if best <= 0 then return false end
    return pos:DistToSqr( self:WorldSpaceCenter() ) <= best * best
end

-- radioactive salvo -------------------------------------------------------------------------
-- the shoulder crab spits green fireballs once the elite is running and has a target, then sits out
-- a 20 second cooldown. while the bot is untouched it is in the base's walk state, so the crab is
-- silent - the first point of damage both starts it running and starts it firing. the miss is a
-- world-space offset rather than a fixed angle: it grows with distance, so a close shot still
-- scatters wide enough to step out of, and it is clamped at the top, so a long shot lands near the
-- target instead of walking off across the map
local SALVO_COOLDOWN = 20
local SALVO_POLL = 0.25
local SALVO_SHOTS = 6        -- and one more for every 500 health the elite is missing
local SALVO_HP_PER_SHOT = 500
local SALVO_STAGGER = 0.3
local SALVO_WINDUP = 2       -- the crab burns this long before the first ball leaves
local SALVO_RANGE = 4000
local SPREAD_PER_UNIT = 0.04
local SPREAD_MIN = 34
local SPREAD_MAX = 120
local FIREBALL_CLASS = "zambie_rad_fireball"
local FIREBALL_SPEED = 3000 -- must match SPEED in zambie_rad_fireball/shared.lua

-- ready from the spawn, so the first sighting fires immediately
ENT.NextSalvoAt = 0

if SERVER then
    local function crabMuzzle( self )
        local bone = self:LookupBone( "ValveBiped.Bip01_R_Clavicle" )
        if bone then
            local bpos = self:GetBonePosition( bone )
            if bpos then
                local ang = self:GetAngles()
                return bpos + ang:Right() * CRAB_RIGHT + ang:Forward() * CRAB_FWD + ang:Up() * CRAB_UP
            end
        end

        return self:WorldSpaceCenter()
    end

    local function launch( self, target )
        local origin = crabMuzzle( self )
        local targetPos = target:WorldSpaceCenter()

        -- lead the shot. even at 3000 u/s the ball takes a real moment to arrive, so aim where the
        -- target will be rather than where it is. two passes, because moving the aim point changes
        -- the distance and so the flight time it is derived from
        local aim = targetPos
        local vel = target:GetVelocity()
        if vel and vel:LengthSqr() > 4 then
            for _ = 1, 2 do
                aim = targetPos + vel * ( origin:Distance( aim ) / FIREBALL_SPEED )
            end
        end

        local dist = origin:Distance( aim )

        if dist > 1 then
            -- scatter inside a disc in the plane facing the shot, so the error is lateral rather
            -- than a short/long miss
            local dir = ( aim - origin ):GetNormalized()
            local right = dir:Cross( Vector( 0, 0, 1 ) )
            if right:LengthSqr() < 0.01 then right = Vector( 1, 0, 0 ) end
            right:Normalize()
            local up = right:Cross( dir ):GetNormalized()

            local miss = math.Clamp( dist * SPREAD_PER_UNIT, SPREAD_MIN, SPREAD_MAX )
            local angle = math.Rand( 0, math.pi * 2 )
            local radius = math.sqrt( math.Rand( 0, 1 ) ) * miss
            aim = aim + right * ( math.cos( angle ) * radius ) + up * ( math.sin( angle ) * radius )
        end

        local ball = ents.Create( FIREBALL_CLASS )
        if not IsValid( ball ) then return end

        ball:SetPos( origin )
        ball.ShootDir = ( aim - origin ):GetNormalized()
        ball:SetOwner( self )
        ball:Spawn()
        ball:Activate()
    end

    local function salvoSize( self )
        local maxHp = self:GetMaxHealth()
        if not maxHp or maxHp <= 0 then maxHp = self.SpawnHealth or 0 end

        -- the more broken the elite already is, the angrier the crab gets: one extra ball per 500
        -- health gone. at full health that is the plain six
        local missing = math.max( maxHp - self:Health(), 0 )
        return SALVO_SHOTS + math.floor( missing / SALVO_HP_PER_SHOT )
    end

    local function trySalvo( self )
        -- the same rule the base uses to decide it may run ( canDoRun / shouldDoWalk ): untouched,
        -- with an enemy in sight and not really angry, it only walks. the crab stays quiet in that
        -- state, so the first point of damage is what starts both the run and the salvo
        if self.IsSeeEnemy and self:Health() >= self:GetMaxHealth() and not self:IsReallyAngry() then
            return
        end
        if CurTime() < self.NextSalvoAt then return end

        local enemy = self:GetEnemy()
        if not IsValid( enemy ) or not self.IsSeeEnemy then return end
        if enemy.Health and enemy:Health() <= 0 then return end
        if self:GetPos():Distance( enemy:GetPos() ) > SALVO_RANGE then return end

        -- the volley is announced before it happens: the crab burns for SALVO_WINDUP and the balls
        -- leave when that flame goes out. NextSalvoAt covers the windup so the poll cannot start a
        -- second one behind it, and the real cooldown is stamped the moment the balls start
        self.NextSalvoAt = CurTime() + SALVO_WINDUP
        self:SetNWBool( "CrabCharging", true )

        local shots = salvoSize( self )

        timer.Simple( SALVO_WINDUP, function()
            if not IsValid( self ) then return end

            -- always drop the flame, even on a dead or healed-away bot: a flag left on would burn
            -- out of the crab forever
            self:SetNWBool( "CrabCharging", false )
            if self:Health() <= 0 then return end

            self.NextSalvoAt = CurTime() + SALVO_COOLDOWN

            for i = 1, shots do
                timer.Simple( ( i - 1 ) * SALVO_STAGGER, function()
                    if not IsValid( self ) or self:Health() <= 0 then return end

                    local aimAt = self:GetEnemy()
                    if IsValid( aimAt ) and ( not aimAt.Health or aimAt:Health() > 0 ) then
                        launch( self, aimAt )
                    end
                end )
            end
        end )
    end

    -- the death protection and the climb that follows it live together: the third stage is the
    -- bot's last-ditch state, and while it is in there it recovers REVIVE_HEAL_PER_SEC per second.
    -- the climb is read off the stage itself rather than a fraction worked out a second time here:
    -- it opens only once the bot has actually crossed into the third stage, and it is cancelled -
    -- protection back on - the moment the bar is back in the first stage. so a bot sitting in the
    -- second stage never heals on its own, and nothing climbs past the two thirds line into stage
    -- one. a refused death drops it straight into that state, so a revive and a plain grind down to
    -- the third stage both climb the same way
    local function updateReviveHeal( self )
        local maxHp = self:GetMaxHealth()
        if not maxHp or maxHp <= 0 then maxHp = self.SpawnHealth or 1 end

        local stage = self.AtomicStage or 1

        -- the first-stage line. the clamp stops on the far side of it so the stop test below fires
        -- on the next tick: leaving the bar a hair under two thirds would keep the bot in stage two
        -- forever, and the protection would never re-arm
        local ceiling = maxHp * STAGE_TWO_AT + 1

        if not self.EliteHealing then
            -- only the third stage opens the climb; stage two waits
            if stage ~= 3 then return end
            self.EliteHealing = true
            self.EliteHealAt = CurTime()
        end

        -- back in the first stage: the climb is over and the next death is guarded again
        if stage == 1 or self:Health() >= ceiling then
            self.EliteHealing = false
            self.EliteGuard = true
            self:SetNWBool( "AtomicGuardSpent", false )
            self.EliteHealAt = nil
            return
        end

        local now = CurTime()
        local dt = now - ( self.EliteHealAt or now )
        self.EliteHealAt = now
        if dt > 0 then
            self:SetHealth( math.min( ceiling, self:Health() + REVIVE_HEAL_PER_SEC * dt ) )
        end
    end

    function ENT:EliteRevive()
        self.EliteGuard = false
        self.EliteHealing = true
        self.EliteHealAt = CurTime()

        -- a max-charge tau fires six pellets and every one of them calls SetHealth( 0 ) on the hit
        -- entity, so spending the guard on the first would leave the second landing on a bot with
        -- nothing left to refuse it. the revive buys a short window in which nothing lands at all:
        -- the damage gate cancels it and the poll puts the bar back if a later pellet zeroed it
        self.EliteImmuneUntil = CurTime() + 1.5

        -- the protection is spent: the hopper lamp and the chest leak start stuttering until the
        -- guard re-arms at stage one, so the lights report the state rather than just looking pretty
        self:SetNWBool( "AtomicGuardSpent", true )

        -- the base keeps this flag to refuse a second death call; a revive has to clear it or the
        -- bot would look half dead for the rest of its life
        self.term_Dead = nil

        self:SetHealth( REVIVE_HEALTH )
        self:EmitSound( "ambient/energy/zap1.wav", 90, 55 )
    end

    -- the other door to the same protection. something like the tau cannon's overcharge sets health
    -- to zero directly instead of dealing damage, so it never passes the damage gate above; a death
    -- call with the guard still armed is turned into the revive. only a spent guard falls through to
    -- the base's own death handling
    function ENT:OnKilled( dmg )
        if self.EliteGuard then
            self:EliteRevive()
            return
        end

        BaseClass.OnKilled( self, dmg )
    end

    -- the tau cannon's overcharge does not deal damage: at full charge it calls SetHealth( 0 ) on
    -- whatever the trace hit, so there is no damage object for the gate above to see and no
    -- OnKilled for the override above to catch. what is left is a bot at zero health that the base
    -- would quietly delete a second later. two things answer it: this hook holds off that cleanup
    -- before the zero lands, and the poll turns the zero back into a revive
    hook.Add( "glee_taucannon_overchargehit", "zambie_elite_tau_save", function( ent )
        if not IsValid( ent ) then return end
        if ent:GetClass() ~= "terminator_nextbot_zambieatomicelite" then return end
        if not ent.EliteGuard and not ( ent.EliteImmuneUntil and CurTime() < ent.EliteImmuneUntil ) then return end

        -- the 'immortal torso' cleanup in the base calls SafeRemoveEntity a second after a hit lands
        -- on a bot with no health left, and it checks Term_DyingUntil rather than health on the way
        -- back in. a guard that is about to save the bot has to own that clock too
        ent.Term_DyingUntil = CurTime() + 2
    end )

    -- declared ahead of the poll that calls it: a local defined after a closure is a global inside
    -- it, and the tick would look it up before it was ever assigned
    local updateAura

    -- one shared poll for every elite rather than a timer per bot: a new one is picked up the
    -- moment it spawns and nothing is left behind when one dies. the same tick carries the stage,
    -- the death-protection climb and shield upkeep, so there is one scan of the class per quarter
    -- second, not four
    timer.Create( "zambie_elite_salvo_poll", SALVO_POLL, 0, function()
        for _, self in ipairs( ents.FindByClass( "terminator_nextbot_zambieatomicelite" ) ) do
            -- a bot left at zero health with the guard still armed is a refused death that never
            -- produced a damage event - the tau overcharge is the one that does it. spend the guard
            -- here so the same zero cannot be refused twice, and hold the base's cleanup off while
            -- the revive lands
            if IsValid( self ) and self:Health() <= 0 and not self.term_Dead then
                local guarding = self.EliteGuard
                local immune = self.EliteImmuneUntil and CurTime() < self.EliteImmuneUntil

                if guarding or immune then
                    self.Term_DyingUntil = CurTime() + 2

                    if guarding then
                        self:EliteRevive()
                    else
                        -- mid-burst: the guard is already spent, so just put the bar back
                        self:SetHealth( REVIVE_HEALTH )
                    end
                end
            end

            if IsValid( self ) and self:Health() > 0 then
                updateStage( self )
                updateReviveHeal( self )
                updateAura( self )
                syncSkin( self )
                trySalvo( self )
            end
        end
    end )

    -- the personal radiation is a field like the one a fireball leaves behind - the shared system
    -- owns the half second cadence, the damage type and the suit drain - with its position moved onto
    -- the bot every tick so it walks with him. one field per elite, kept while the bot is in stage two
    -- or three, stopped the moment it drops back into stage one. the shell is the client block's,
    -- because a follower field dispatches no shell of its own
    updateAura = function( self )
        local field = self.AtomicAura

        if self:GetNWInt( "AtomicStage", 1 ) < 2 then
            if field then
                field:Stop()
                self.AtomicAura = nil
            end
            return
        end

        if field and field.expire - CurTime() > 30 then return end

        local spawn = ( terminator_Extras and terminator_Extras.zamb_RadiationField ) or zamb_RadiationField
        if not spawn then return end

        self.AtomicAura = spawn( self:WorldSpaceCenter(), AURA_RADIUS, AURA_DPS * 0.5, AURA_LIFETIME, self, self )
    end

    -- the field belongs to the bot, not to the world: stop it when the bot goes, or it would keep
    -- cooking wherever the corpse dropped
    hook.Add( "EntityRemoved", "zambie_elite_aura", function( ent )
        local field = ent.AtomicAura
        if field then
            field:Stop()
            ent.AtomicAura = nil
        end
    end )

    -- the shields are a damage gate rather than a hook into the base's own damage chain. the terminator
    -- base splits bullets off into ScaleNPCDamage and everything else into OnTakeDamage, and a true
    -- returned from the ScaleNPCDamage path is ignored by the engine, so a bullet could zero the
    -- damage object and still not be stopped. EntityTakeDamage is consulted for every source that
    -- reaches the entity and its true return is honoured, so a pellet, an AR2 orb and a crossbow bolt
    -- all land here whichever path they took. bullets are cancelled earlier by the fire-bullets hook
    -- below, so what reaches this gate is everything that is not a hitscan shot
        hook.Add( "EntityTakeDamage", "zambie_elite_shields", function( ent, dmg )
            if not IsValid( ent ) then return end
            if ent:GetClass() ~= "terminator_nextbot_zambieatomicelite" then return end

            -- the window the revive buys: a burst that already zeroed the bar once must not be allowed
            -- to land a second time on the fresh one
            if ent.EliteImmuneUntil and CurTime() < ent.EliteImmuneUntil then return true end

            -- a hit that would empty the bar is refused once, whatever fired it. this is the only place
            -- a death is cancelled, and the guard is re-armed only by climbing back into stage one
            if ent.EliteGuard and dmg:GetDamage() >= ent:Health() then
                ent:EliteRevive()
                return true
            end

            local list = ent.AtomicShields
            if not list then return end

            if bit.band( dmg:GetDamageType(), PROJECTILE_TYPES ) == 0 then return end

            -- the elite's own ordnance does not come out of its own shields. the fireball's blast is
            -- credited to the bot as attacker, so a rocket landing beside it would otherwise eat a layer
            local attacker = dmg:GetAttacker()
            if attacker == ent then return end

            -- a hit that started inside the outermost bubble is past every shell already: the shooter is
            -- standing in the pit with the bot, so the bullet, the rocket and the blast all land on the
            -- body. without this the gate would bill a layer and cancel the damage, which made the elite
            -- untouchable at point blank
            local origin = IsValid( attacker ) and attacker:WorldSpaceCenter() or dmg:GetDamagePosition()
            if ent:InsideShell( origin ) then return end

            local left = ent:SpendShields( 1 )
            if left <= 0 then return true end
        end )

    -- hitscan has no entity in flight, so a shell cannot collide with a bullet the way an orb collides
    -- with it. what it can do is sit in the bullet's path: every hitscan shot in the game passes through
    -- EntityFireBullets before it is traced, so a shot whose ray crosses a live layer is spent on that
    -- layer and the bullet is cancelled where it met the bubble, with a spark on the surface. the shot
    -- never reaches the bot, the layer breaks when its charges run out, and nothing is added to the
    -- world that a player or a prop could bump into
    local function shellHit( self, src, dir, length )
        local list = self.AtomicShields
        if not list then return nil end
        if self:GetNWInt( "AtomicStage", 1 ) < 2 then return nil end

        local center = self:WorldSpaceCenter()

        for tier = SHIELD_COUNT, 1, -1 do
            local s = list[ tier ]
            if IsValid( s ) and s:GetCharges() > 0 then
                local radius = s:GetRadius()

                -- a shot fired from inside the bubble is not an incoming shot
                if src:DistToSqr( center ) > radius * radius then
                    local tClosest = ( center - src ):Dot( dir )

                    if tClosest >= 0 and tClosest <= length then
                        local off = ( center - ( src + dir * tClosest ) ):Length()

                        if off <= radius then
                            local tHit = tClosest - math.sqrt( radius * radius - off * off )

                            if tHit >= 0 and tHit <= length then
                                return s, src + dir * tHit
                            end
                        end
                    end
                end
            end
        end

        return nil
    end

    hook.Add( "EntityFireBullets", "zambie_elite_shield_bullets", function( shooter, data )
        if not istable( data ) or not data.Src or not data.Dir then return end

        local dir = data.Dir
        if isvector( dir ) then dir = dir:GetNormalized() else return end

        local length = data.Distance or 56756

        for _, self in ipairs( ents.FindByClass( "terminator_nextbot_zambieatomicelite" ) ) do
            local shell, at = shellHit( self, data.Src, dir, length )

            if shell then
                -- every pellet is its own hit, so a shotgun blast or a tau burst costs one charge per
                -- pellet instead of one charge for the whole volley
                local shots = math.max( math.floor( data.Num or 1 ), 1 )
                self:SpendShields( shots )

                local fx = EffectData()
                fx:SetOrigin( at )
                fx:SetNormal( -dir )
                fx:SetScale( 1 )
                util.Effect( "ManhackSparks", fx, true, true )

                data.Damage = 0
                data.Force = 0
                data.Tracer = 0
                return true
            end
        end
    end )
end

-- the elite wears a private copy of the body model: same mesh and skeleton as zombie_classic, plus
-- one extra hitbox ( bone 26, ValveBiped.Bip01_R_Clavicle, hitgroup 1 = head ) sized to the shoulder
-- crab drawn in the CLIENT block above. the model is forked so no other zambie picks up the extra box
local ELITE_MODEL = "models/atomicelite/zombie_classic.mdl"
ENT.Models = { ELITE_MODEL }

if SERVER then
    function ENT:AdditionalInitialize()
        BaseClass.AdditionalInitialize( self )

        -- armed from the spawn: the first hit that would empty the bar is refused
        self.EliteGuard = true
        self:SetNWBool( "AtomicGuardSpent", false )

        -- this runs after the atomic chain, so the convar model does not win. the base and atomic
        -- passes set the bodygroup, the concrete submaterial and the tint before us, so re-apply them
        -- on the new model
        self:SetModel( ELITE_MODEL )
        self:SetBodygroup( 1, 1 )
        self:SetSubMaterial( 0, self.BodyMaterial )
        self:SetColor( self.TintColor )
    end
end
