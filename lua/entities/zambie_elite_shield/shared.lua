AddCSLuaFile()

-- a single layer of the atomic elite's shielding. it is an entity rather than a number on the bot so
-- that each layer carries its own charges, its own catch sweep and its own rebuild clock. a layer
-- exists only while it is holding: when its charges run out the elite removes it and builds a fresh
-- one ten seconds later, so a broken layer leaves nothing in the world to draw or to hit
--
-- engine health on this entity is a charge counter, not hit points: one incoming hit costs one
-- charge. that way a pistol round and a rocket cost the same, and nothing is shrugged off because
-- its damage number is small
--
-- the shell is deliberately not solid. a solid box centred on a walking bot is a box the bot's own
-- traces start inside, and every MASK_SOLID check in the terminator base would report a hit at
-- fraction zero - movement, stomps and spawn checks would all think they were standing in a wall.
-- what it does instead is catch things in flight: anything that enters the shell from outside is
-- stopped there and costs this layer a charge

ENT.Type = "anim"
ENT.Base = "base_anim"
ENT.PrintName = "Elite Shield Layer"
ENT.Category = "Nextbot Zambies"
ENT.Spawnable = false
ENT.AdminOnly = true
ENT.RenderGroup = RENDERGROUP_TRANSLUCENT

-- fallback only. the elite sets the real ceiling per tier when it builds the layer: the outermost
-- shell holds 50 charges, and each step inward holds fifty more
local SHIELD_CHARGES = 50
local FOLLOW_INTERVAL = 0.05
local CATCH_INTERVAL = 0.03

-- what counts as something to stop. these are the flight classes that carry damage into the bot:
-- the AR2 orb, crossbow bolts, every grenade variant, the rocket and the combine ball. matched by
-- substring because the variants differ between HL2 and whatever weapon pack the server is running
local CATCH_CLASSES = { "grenade", "bolt", "orb", "missile", "rocket", "ball", "projectile", "rpg" }

-- the elite's own ordnance never counts: the shoulder crab's fireballs spawn inside the shell and
-- would be eaten the tick they appear, and the span of blast they leave behind is credited to the
-- elite, so its owner tells them apart from anything thrown at the bot. matched before the catch
-- list because "zambie_rad_fireball" contains the "ball" that is there for the combine ball
local IGNORE_CLASSES = { "fireball", "zambie_rad" }

local function catchable( ent, elite, radius )
    -- players, npcs and dropped weapons live on the floor around the bot all the time; none of them
    -- are incoming fire, and a "ball" or "rpg" substring would happily eat them
    if ent:IsPlayer() or ent:IsNPC() or ent:IsWeapon() then return false end

    local class = ent:GetClass()

    for _, key in ipairs( IGNORE_CLASSES ) do
        if class:find( key, 1, true ) then return false end
    end

    if ent.GetOwner and IsValid( elite ) then
        local owner = ent:GetOwner()
        if IsValid( owner ) then
            -- the elite's own ordnance is never incoming
            if owner == elite then return false end

            -- fired from inside the bubble: whatever the shooter is standing in is already behind
            -- the shell, so the projectile is not incoming either. without this a rocket launched
            -- at point blank would be eaten by the layer it spawned inside of
            if radius and owner:WorldSpaceCenter():DistToSqr( elite:WorldSpaceCenter() ) < radius * radius then
                return false
            end
        end
    end

    for _, key in ipairs( CATCH_CLASSES ) do
        if class:find( key, 1, true ) then return true end
    end
    return false
end

function ENT:SetupDataTables()
    self:NetworkVar( "Entity", 0, "Elite" )   -- the bot this layer belongs to
    self:NetworkVar( "Int", 0, "Tier" )       -- 1 innermost to the outermost layer
    self:NetworkVar( "Int", 1, "Radius" )     -- draw radius, also the shell order
    self:NetworkVar( "Int", 2, "MaxHP" )      -- the elite's charge ceiling for this tier; 0 = unset
    self:NetworkVar( "Int", 3, "Charges" )    -- how many hits this layer can still eat
end

-- CBaseEntity has no SetMaxHealth ( that lives on NPCs ), so the ceiling lives in a networked int
-- instead. set by the elite before Spawn, so both realms read the same number - the client divides
-- by it when it works out how worn a shell looks
function ENT:GetMaxCharges()
    local max = self:GetMaxHP()
    if not max or max <= 0 then return SHIELD_CHARGES end
    return max
end

-- a layer only stops anything while the elite's own stage has the emitters switched on. stage one
-- disables the shells without touching their charges
function ENT:IsHolding()
    local elite = self:GetElite()
    if not IsValid( elite ) then return false end

    return elite:GetNWInt( "AtomicStage", 1 ) >= 2
end

-- only the widest layer that currently exists catches anything: the ones inside it are behind it,
-- and letting every shell grab the same bolt would eat it once per layer
function ENT:IsFront()
    local elite = self:GetElite()
    if not IsValid( elite ) then return false end

    local list = elite.AtomicShields
    if not list then return false end

    local best, bestRadius = nil, -1
    for _, s in pairs( list ) do
        if IsValid( s ) then
            local radius = s:GetRadius()
            if radius > bestRadius then best, bestRadius = s, radius end
        end
    end

    return best == self
end

function ENT:Initialize()
    self:SetModel( "models/hunter/plates/plate.mdl" )
    self:SetSolid( SOLID_NONE )
    self:SetMoveType( MOVETYPE_NONE )
    self:SetCollisionGroup( COLLISION_GROUP_IN_VEHICLE )
    self:SetNoDraw( true )
    -- networked, so the client draws the wear on the same number the server is spending
    self:SetCharges( self:GetMaxCharges() )
    self.CatchAt = 0
    self:NextThink( CurTime() )
end

-- anything that comes in from outside the shell is spent on this layer instead of flying on. the
-- projectile itself is taken out of the air at the surface, so a grenade lands on the bubble rather
-- than at the bot's feet
function ENT:Catch( ent, center, radius )
    local elite = self:GetElite()
    if IsValid( elite ) then
        -- one caught projectile is one hit, same as a bullet: the shell does not care what it ate
        elite:SpendShields( 1 )
        elite:EmitSound( "physics/glass/glass_impact_bullet1.wav", 80, 110 )
    end

    local dir = ( ent:GetPos() - center )
    if dir:LengthSqr() < 1 then dir = Vector( 0, 0, 1 ) end
    local at = center + dir:GetNormalized() * radius

    local fx = EffectData()
    fx:SetOrigin( at )
    fx:SetScale( 1 )
    util.Effect( "cball_explode", fx, true, true )

    ent:Remove()
end

function ENT:Think()
    -- the shell follows the bot and sweeps for incoming fire on the server only. the client has
    -- nothing to do here, and calling Remove on a server-owned entity from the client is exactly
    -- the "Trying to remove server entity" spam
    if not SERVER then return end

    local elite = self:GetElite()
    if not IsValid( elite ) or elite:Health() <= 0 then
        self:Remove()
        return
    end

    -- kept at the body's centre: the shells are concentric, and the bot's hull moves under them
    local center = elite:WorldSpaceCenter()
    self:SetPos( center )

    local now = CurTime()

    -- the shell only sweeps for incoming fire while it is holding, and only the outer one sweeps at all
    if self:IsHolding() and now >= ( self.CatchAt or 0 ) then
        self.CatchAt = now + CATCH_INTERVAL

        if self:IsFront() then
            local radius = self:GetRadius()
            for _, ent in ipairs( ents.FindInSphere( center, radius ) ) do
                if ent ~= self and IsValid( ent ) and catchable( ent, elite, radius ) then
                    self:Catch( ent, center, radius )
                    if not IsValid( self ) then return end
                    if self:GetCharges() <= 0 then break end
                end
            end
        end
    end

    self:NextThink( CurTime() + FOLLOW_INTERVAL )
    return true
end

-- nothing should ever be applying damage to the shell directly - it is not solid and it is not in
-- the damage chain - but if a blast or a stray trace does land here, it costs one charge like any
-- other hit
function ENT:OnTakeDamage( dmg )
    local elite = self:GetElite()
    if IsValid( elite ) then
        -- the elite's own radiation field and its fireballs are not attacks on its shell. the aura
        -- reaches past the outermost layer by design, so without this it would bill a charge every
        -- half second and eat the stack it is meant to protect
        if dmg:GetAttacker() == elite then return true end

        elite:SpendShields( 1 )
    end
    return true
end
