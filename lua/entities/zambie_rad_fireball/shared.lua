AddCSLuaFile()

-- the atomic elite's shoulder-crab fireball: a ball of radiation thrown along a straight line.
-- it carries no model and no asset of its own: the flame is the engine's own env_fire_trail, the
-- same one the wizard jerma's fireball uses, and the blue glow around it is the elite's chest sprite
ENT.Type = "anim"
ENT.Base = "base_anim"
ENT.PrintName = "Radioactive Fireball"
ENT.Category = "Nextbot Zambies"
ENT.Spawnable = false
ENT.AdminOnly = true

local SPEED = 3000
local LIFETIME = 6          -- never let a stray one fly forever
local BLAST_RADIUS = 300    -- rpg rocket blast
local BLAST_DAMAGE = 15
local FIELD_RADIUS = 150
local FIELD_DAMAGE = 10
local FIELD_LIFETIME = 30
local GLOW_SPRITE = "atomic/mine_glow"

if SERVER then
    -- ShootDir has to be set by the shooter before Spawn: this is a straight line, not a rocket
    function ENT:Initialize()
        -- an anim entity with no model draws the engine's red ERROR model, so give it a real tiny
        -- one and render it away. it is never seen: the visual is all client particles
        self:SetModel( "models/hunter/plates/plate.mdl" )
        self:SetRenderMode( RENDERMODE_NONE or 10 )
        self:DrawShadow( false )

        self:SetSolid( SOLID_NONE )
        self:SetMoveType( MOVETYPE_NONE )

        self.DieAt = CurTime() + LIFETIME
        if not self.ShootDir then self:Remove() end

        -- the trail is the wizard jerma's fireball, verbatim: an env_fire_trail parented to the
        -- projectile, which draws the engine's fire sprite along whatever path the parent takes.
        -- no per-frame Lua, no particle budget of our own, and it looks exactly like his
        local trail = ents.Create( "env_fire_trail" )
        if IsValid( trail ) then
            trail:SetPos( self:GetPos() )
            trail:SetParent( self )
            trail:Spawn()
            self:DeleteOnRemove( trail )
        end
    end

    function ENT:Detonate( pos )
        local owner = self:GetOwner()
        local attacker = IsValid( owner ) and owner or self

        -- the landing is a rocket hit, not a puff of radiation: HL2's own explosion effect plus the
        -- blast damage, credited to the elite so kills read as his. the radiation is what is left
        -- behind rather than what hits you on impact
        local ed = EffectData()
        ed:SetOrigin( pos )
        ed:SetNormal( Vector( 0, 0, 1 ) )
        ed:SetScale( 1 )
        util.Effect( "Explosion", ed, true, true )
        EmitSound( "ambient/explosions/explode_4.wav", pos, 100, 100 )

        util.BlastDamage( attacker, attacker, pos, BLAST_RADIUS, BLAST_DAMAGE )

        local field = ( terminator_Extras and terminator_Extras.zamb_RadiationField ) or zamb_RadiationField
        if field then
            field( pos, FIELD_RADIUS, FIELD_DAMAGE, FIELD_LIFETIME, attacker )
        end

        self:Remove()
    end

    function ENT:Think()
        if CurTime() > self.DieAt then self:Remove() return end

        local startPos = self:GetPos()
        local step = self.ShootDir * SPEED * math.min( FrameTime(), 0.05 )

        local filter = { self }
        local owner = self:GetOwner()
        if IsValid( owner ) then filter[2] = owner end

        local tr = util.TraceLine( {
            start = startPos,
            endpos = startPos + step,
            mask = MASK_SHOT,
            filter = filter,
        } )

        if tr.Hit then
            self:Detonate( tr.HitPos )
            return
        end

        self:SetPos( startPos + step )
        -- scripted entities schedule with NextThink, not SetNextThink ( that one is CBaseEntity )
        self:NextThink( CurTime() )
        return true
    end
end

if CLIENT then
    local BLUE = Material( GLOW_SPRITE )

    local HALO = 66
    local CORE = 18

    -- the flame itself is the server's env_fire_trail, so the only thing drawn here is the radiation
    -- glow that marks it as the elite's rather than a plain fireball
    hook.Add( "PostDrawTranslucentRenderables", "zambie_rad_fireball_glow", function( drawingDepth, drawingSkybox )
        if drawingDepth or drawingSkybox then return end

        local list = ents.FindByClass( "zambie_rad_fireball" )
        if #list == 0 then return end

        render.SetMaterial( BLUE )

        for _, ent in ipairs( list ) do
            local pos = ent:GetPos()

            render.DrawSprite( pos, HALO, HALO, Color( 70, 130, 235, 145 ) )
            render.DrawSprite( pos, CORE, CORE, Color( 175, 220, 255, 220 ) )

            local dlight = DynamicLight( ent:EntIndex() )
            if dlight then
                dlight.pos = pos
                dlight.r = 80
                dlight.g = 140
                dlight.b = 255
                dlight.brightness = 2
                dlight.Decay = 220
                dlight.Size = 240
                dlight.DieTime = CurTime() + 0.1
            end
        end
    end )
end
