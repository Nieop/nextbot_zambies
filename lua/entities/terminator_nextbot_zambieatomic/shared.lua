AddCSLuaFile()

ENT.Base = "terminator_nextbot_zambiemecha"
DEFINE_BASECLASS( ENT.Base )
ENT.PrintName = "Zombie Atomic"
ENT.Spawnable = false
ENT.Author = "regunkyle"
list.Set( "NPC", "terminator_nextbot_zambieatomic", {
    Name = "Zombie Atomic",
    Class = "terminator_nextbot_zambieatomic",
    Category = "Nextbot Zambies",
} )

-- gait is tuned down off the mecha's charge: a normal zombie's walk, a shorter stride and mecha-grade
-- acceleration, so it keeps up without lunging
ENT.WalkSpeed = 50
ENT.MoveSpeed = 200
ENT.RunSpeed = 300
ENT.AccelerationSpeed = 750

-- the mecha scales its health with the lobby ( +50 a head ). the atomic is a flat 500 no matter how
-- many people are in it
ENT.ExtraSpawnHealthPerPlayer = 0

-- the mecha is a metal skeleton: DoMetallicDamage flattens every bullet between MedCal ( 4 ) and
-- HighCal ( 80 ) to exactly 1 damage, which is your ar2 shots. a plain zombie has this off, so we're
-- not metal either
ENT.DoMetallicDamage = false

-- and no mech blood on top of it: the mecha sets BLOOD_COLOR_MECH, which the engine renders as sparks
-- on every bullet hit. concrete neither sparks nor bleeds, so DONT_BLEED and our own hit effects
-- below throw dust instead
ENT.Term_BloodColor = DONT_BLEED or -1

-- half the footstep noise of the mecha ( its walking steps sit at 80 and running at 88 ) and half the
-- camera rumble that comes with each step, so it still lands heavy up close without carrying across
-- the map
ENT.Term_FootstepSoundWalking = {
    {
        path = "NPC_dog.FootstepLeft",
        lvl = 40,
        pitch = 75,
    },
    {
        path = "NPC_dog.FootstepRight",
        lvl = 40,
        pitch = 75,
    },
}
ENT.Term_FootstepSound = {
    {
        path = "NPC_dog.RunFootstepLeft",
        lvl = 44,
        pitch = 80,
        chan = CHAN_BODY,
    },
    {
        path = "NPC_dog.RunFootstepRight",
        lvl = 44,
        pitch = 85,
        chan = CHAN_BODY,
    },
}
ENT.Term_FootstepShake = {
    amplitude = 2.5,
    frequency = 20,
    duration = 0.25,
    radius = 800,
}

-- a copy of the zombie mecha with its tint stripped
-- the mecha paints itself dark steel in AdditionalInitialize, so undo that here
ENT.TintColor = Color( 255, 255, 255 )

-- body texture: road over the entire body, tiled at 2x in materials/atomic/road_fine so the grain
-- reads finer on a model this size instead of one huge stretched tile
ENT.BodyMaterial = "atomic/road_fine"

-- body texture of the mine, its lamp repainted from green to ice blue ( materials/atomic/combine_mine_blue )
local ATOMIC_MINE_MATERIAL = "atomic/combine_mine_blue"

-- the hopper mine's state light isn't part of its model: it's a camera-facing sprite sitting just
-- off the lens, light blue while the mine is live. drawn from the render hook below
local MINE_GLOW_PULSE = 5 -- radians a second, so a whole crowd of atomics beats in step

-- A combine hopper mine clamped onto the chest, its legs hooked around the torso.
-- The term base's extras system bone-parents this to the spine, so it rides every torso animation
-- ( it hides for a first-person viewer and carries onto the death ragdoll ).
-- pos/ang are in that bone's own space, which is turned vs the ent: +x runs up the spine,
-- +y out through the chest and +z out the ent's left side.
local ATOMIC_MINE = {
    model = "models/props_combine/combine_mine01.mdl",
    bone = "ValveBiped.Bip01_Spine1",
    pos = Vector( 1, 6, 0 ),   -- 1 up the spine, 6 out: the back plate seats against the chest
    ang = Angle( 180, 0, -90 ),-- spins the disc from facing the ent's left to facing forwards
    scale = 0.45,              -- ~27 units across, same as the chest, so the back cover nests
                               -- into the torso instead of floating off the back of it
    initialize = function( ent, prop )
        prop:SetSubMaterial( 0, ATOMIC_MINE_MATERIAL )
    end,
}
ENT.MyExtraModels = { ATOMIC_MINE }

-- the mecha stops dead every 4s ( ACT_HL2MP_IDLE_COWER ) and takes only 25% damage while stopped
-- the atomic marches non-stop, so kill the mecha's Think that sets that disabled flag ( and the
-- two callbacks that act on it ) -- without Think the flag stays nil and nothing else needs changing
-- OnDamaged goes too: its 25% shrink is gated on that same dead flag, and the rest of it is a
-- fall-damage block a plain zombie doesn't have. the zombie's own OnDamaged ( pain sounds, torso
-- handling ) still runs from the base class, which is the defence we want
-- OnKilled is left enabled, but the atomic overrides SelfDestruct ( below ) so the death goes off
-- like an rpg rocket instead of the mecha's orange shockwave
ENT.MyBlockedClassTasks = {
    ["terminator_nextbot_zambiemecha"] = { "Think", "DisableBehaviour", "BlockClawSwipe", "OnDamaged" },
}

if CLIENT then
    language.Add( "terminator_nextbot_zambieatomic", ENT.PrintName )

    local GLOW_MATERIAL = Material( "atomic/mine_glow" )
    local GLOW_HALO = 15  -- world units across, the mine itself is ~21
    local GLOW_CORE = 6
    -- the offset is in the spine bone's own space: +x runs up the spine, +y straight out through the
    -- chest. 6 gets the mine's centre, ~6.5 more reaches the lamp plate, and anything past that floats
    -- the light clear of the hopper. a plain number rather than a convar: a saved client convar value
    -- outranks a changed default
    local GLOW_OUT = 13.5
    -- the extras system scales the mine prop and its attachment offset by the entity's model scale, so
    -- the elite's mine sits 2.25x further off the spine than the plain atomic's. the light has to ride
    -- the same factor or it ends up inside the mine's body. 1.2 is the plain atomic's scale, where the
    -- numbers above were tuned, so that class reads exactly as before
    local REFERENCE_SCALE = 1.2

    local function glowScale( ent )
        local scale = ent:GetModelScale() or 1
        if scale <= 0 then return 1 end

        return scale / REFERENCE_SCALE
    end

    -- the mine is a bone-followed clientside prop, so its entity position is meaningless (it sits at
    -- 0,0,0 and the engine moves it at draw time). the bone it rides is the one thing both sides agree
    -- on, so the light is placed by the same maths the extras system uses to place the mine itself:
    -- bone matrix translation + angles, offset rotated by those angles
    local function lensPosition( ent )
        local boneId = ent:LookupBone( ATOMIC_MINE.bone )
        if not boneId then return end

        local matrix = ent:GetBoneMatrix( boneId )
        if not matrix then return end

        local offset = Vector( 1, GLOW_OUT, 0 ) * glowScale( ent )

        -- 4th arg is the parent angle, which is what rotates the offset with the bone. getting that
        -- wrong leaves the light pointing one fixed way in the world whatever the bot is doing
        local pos = LocalToWorld( offset, angle_zero, matrix:GetTranslation(), matrix:GetAngles() )

        -- some bone matrices come back in entity space, which drops the bot's own yaw. a chest point is
        -- never hundreds of units from its owner, so a huge distance means entity space, push it out
        if pos:DistToSqr( ent:GetPos() ) > 512 * 512 then
            pos = ent:LocalToWorld( pos )
        end

        return pos
    end

    -- the hopper's lamp runs on a steady beat while the bot is intact. once the elite's death
    -- protection has been spent, the same lamp is running on fumes: it surges, stutters and cuts out
    -- rather than holding that beat, until the guard re-arms. only the elite ever sets the flag, so a
    -- plain atomic's light is unchanged
    local function guardFlicker( ent )
        if not ent:GetNWBool( "AtomicGuardSpent" ) then return 1 end

        local t = CurTime()
        local surge = 0.5 + 0.5 * math.sin( t * 7.3 )
        local beat = 0.5 + 0.5 * math.sin( t * 2.1 + 1.7 )
        local cut = math.sin( t * 11.9 + 0.4 ) > 0.86 and 0.06 or 1

        return ( 0.16 + 0.84 * surge * beat ) * cut
    end

    hook.Add( "PostDrawTranslucentRenderables", "terminator_atomic_mineglow", function( drawingDepth, drawingSkybox )
        if drawingDepth or drawingSkybox then return end

        local glow = 0.35 + 0.65 * ( 0.5 + 0.5 * math.sin( CurTime() * MINE_GLOW_PULSE ) )
        render.SetMaterial( GLOW_MATERIAL )

        -- both classes: the elite is the same atomic wearing the same chest mine, so it needs the same
        -- light. a list rather than a class prefix test, so a further variant is a visible one-line
        -- change instead of a silent miss
        for _, class in ipairs( { "terminator_nextbot_zambieatomic", "terminator_nextbot_zambieatomicelite" } ) do
            for _, ent in ipairs( ents.FindByClass( class ) ) do
                -- the mine rides onto the death ragdoll, so the light has to go the moment the bot does
                if ent:Health() > 0 then
                    local pos = lensPosition( ent )
                    if pos then
                        local size = glowScale( ent )
                        local g = glow * guardFlicker( ent )
                        render.DrawSprite( pos, GLOW_HALO * size, GLOW_HALO * size, Color( 80 * g, 150 * g, 235 * g ) )
                        render.DrawSprite( pos, GLOW_CORE * size, GLOW_CORE * size, Color( 215 * g, 245 * g, 255 * g ) )
                    end
                end
            end
        end
    end )
    return
end

function ENT:AdditionalInitialize()
    BaseClass.AdditionalInitialize( self )

    self:SetSubMaterial( 0, self.BodyMaterial )
    self:SetColor( self.TintColor )

    -- the mecha sets its own fall numbers ( 400 high, 0.05 a unit, and OnDamaged eats anything under
    -- 50 ). these are the plain zombie's, set after the base ran so they stick
    self.TakesFallDamage = true
    self.HeightToStartTakingDamage = 200
    self.FallDamagePerHeight = 0.15
    self.DeathDropHeight = 1000

    -- last word on it, after the zombies' green and the mecha's sparks have both run
    self:SetBloodColor( DONT_BLEED or -1 )
end

-- the mecha's death blast is a slow orange shockwave. the atomic goes up like an rpg rocket: one hard
-- blast, rocket damage in a rocket-sized radius, a dust cloud hanging behind the flash and the shake
-- to match. same numbers as the hl2 rocket so it reads as the same weapon
local RPG_BLAST_RADIUS = 300
local RPG_BLAST_DAMAGE = 180

function ENT:SelfDestruct()
    local pos = self:WorldSpaceCenter()

    -- two layers, one carrying the crack and one the low thump
    sound.Play( "ambient/explosions/explode_" .. math.random( 1, 9 ) .. ".wav", pos, 100, 55 )
    sound.Play( "ambient/explosions/explode_" .. math.random( 1, 9 ) .. ".wav", pos, 100, 40 )

    local explode = EffectData()
    explode:SetOrigin( pos )
    explode:SetMagnitude( 20 )
    explode:SetScale( 7 )
    explode:SetRadius( RPG_BLAST_RADIUS )
    util.Effect( "Explosion", explode )

    local dust = EffectData()
    dust:SetOrigin( pos )
    dust:SetScale( 6 )
    dust:SetMagnitude( 3 )
    util.Effect( "cball_explode", dust )

    util.ScreenShake( pos, 25, 10, 1.2, 900 )

    -- the corpse leaves a hot zone behind: 500 units across, 5 damage every half second, half a
    -- minute of it. shared AOE system, see lua/autorun/server/zambie_radiation.lua
    local spawnField = ( terminator_Extras and terminator_Extras.zamb_RadiationField ) or zamb_RadiationField
    if spawnField then
        spawnField( pos, 500, 5, 30, self )
    else
        MsgN( "[atomic] radiation field system is not loaded" )
    end

    -- hand-rolled blast rather than util.BlastDamage: that one hits us as well, and we're already
    -- mid-death in here, which trips the base's "tried to die twice" guard
    for _, ent in ipairs( ents.FindInSphere( pos, RPG_BLAST_RADIUS ) ) do
        local hittable = IsValid( ent ) and ent ~= self and ( not ent.Health or ent:Health() > 0 )

        if hittable then
            local entPos = ent:WorldSpaceCenter()
            local frac = 1 - entPos:Distance( pos ) / RPG_BLAST_RADIUS

            if frac > 0 then
                local blast = DamageInfo()
                blast:SetDamage( RPG_BLAST_DAMAGE * frac )
                blast:SetDamageType( DMG_BLAST )
                blast:SetAttacker( self )
                blast:SetInflictor( self )
                blast:SetDamagePosition( pos )
                blast:SetDamageForce( ( entPos - pos ):GetNormalized() * RPG_BLAST_DAMAGE * frac * 8 + Vector( 0, 0, 100 ) )
                ent:TakeDamageInfo( blast )
            end
        end
    end
end

-- concrete hit effects ----------------------------------------------------------------
-- the term base bloods us sparks because the mecha is BLOOD_COLOR_MECH; with that off we have to
-- supply the hit feedback ourselves, so a bullet landing on the atomic throws dust and cement chips
-- ( from lua/effects/terminator_concreteimpact.lua ) and plays whatever sample the engine has bound
-- to the concrete surfaceprop ( looked up once, not hardcoded, so it stays right if the game's
-- surfaceprop table ever changes )
local concreteSound
local nextConcreteHit = 0

local function getConcreteImpactSound()
    if concreteSound == nil then
        concreteSound = "physics/body/body_medium_impact_hard1.wav"

        if util.GetSurfaceIndex and util.GetSurfaceData then
            local index = util.GetSurfaceIndex( "concrete" )
            local data = index and util.GetSurfaceData( index )
            local bullet = data and data.bulletImpactSound
            local hard = data and data.impactHardSound
            if bullet and bullet ~= "" then
                concreteSound = bullet
            elseif hard and hard ~= "" then
                concreteSound = hard
            end
        end
    end

    return concreteSound
end

function ENT:PostTookBulletDamage( dmg, _hitGroup )
    local pos = dmg:GetDamagePosition()
    if not pos or pos:IsZero() then pos = self:WorldSpaceCenter() end

    self:EmitSound( getConcreteImpactSound(), 72, math.random( 95, 105 ), 1, CHAN_AUTO )

    -- an ar2 at full auto would otherwise stack a particle burst on every single round
    if CurTime() < nextConcreteHit then return end
    nextConcreteHit = CurTime() + 0.06

    -- the direction the chips should come off: straight back down the shot
    local normal
    local attacker = dmg:GetAttacker()
    if IsValid( attacker ) and attacker.GetShootPos then
        normal = pos - attacker:GetShootPos()
    end
    if not normal then
        local force = dmg:GetDamageForce()
        normal = Vector( -force.x, -force.y, -force.z )
    end
    if normal:IsZero() then normal = VectorRand() end
    normal:Normalize()

    local impact = EffectData()
    impact:SetOrigin( pos )
    impact:SetNormal( normal )
    util.Effect( "terminator_concreteimpact", impact )
end
