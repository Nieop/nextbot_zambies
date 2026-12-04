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

if CLIENT then
    language.Add( "terminator_nextbot_zambieatomicelite", ENT.PrintName )

    local CRAB_MODEL = "models/headcrabclassic.mdl"
    local CRAB_BONE  = "ValveBiped.Bip01_R_Clavicle"

    -- the crab rides the right shoulder and is drawn every frame. it is not in the extras list,
    -- because that bakes one pose into the angle; here the facing is set from the entity each frame.
    local CRAB_SCALE = 1.375  -- absolute, not multiplied by the zombie's model scale
    local CRAB_RIGHT = 6      -- units toward the zombie's own right, out onto the deltoid
    local CRAB_UP    = -3     -- units up, to sit on top of the shoulder
    local CRAB_FWD   = 3      -- units forward of the shoulder
    local CRAB_YAW   = 0      -- 0 faces where the zombie faces; +90 turns it to face the worn crab
    local CRAB_ROLL  = 30     -- bank about the crab's own facing axis; flip the sign to bank left
    local CRAB_PITCH = 20     -- nose down about the crab's own right axis; negative tips it up

    local live = {}

    local function updateCrab( ent )
        local csm = ent.ZambieShoulderCrab
        if not IsValid( csm ) then return false end

        local bone = ent.ZambieShoulderCrabBone
        if not bone then
            bone = ent:LookupBone( CRAB_BONE )
            if not bone then return false end
            ent.ZambieShoulderCrabBone = bone
        end
        local bpos, bang = ent:GetBonePosition( bone )
        if not bpos then return false end

        -- captured once, in the clavicle's own frame: where the crab sits and how it points. from
        -- then on that same bone-frame transform is replayed every frame, so the crab turns and
        -- slides with the shoulder animation instead of staying locked to the entity's yaw
        if not ent.ZambieCrabLocalPos then
            local entAng = ent:GetAngles()
            local worldAng = Angle( CRAB_PITCH, entAng.y + CRAB_YAW, CRAB_ROLL )
            local worldPos = bpos + entAng:Right() * CRAB_RIGHT + entAng:Up() * CRAB_UP + entAng:Forward() * CRAB_FWD

            local localPos, localAng = WorldToLocal( worldPos, worldAng, bpos, bang )
            ent.ZambieCrabLocalPos = localPos
            ent.ZambieCrabLocalAng = localAng
        end

        local pos, ang = LocalToWorld( ent.ZambieCrabLocalPos, ent.ZambieCrabLocalAng, bpos, bang )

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
                -- never drop a live entity on a failed frame: bones and the model are not
                -- always ready the instant the entity appears, and a one-off miss used to
                -- remove it from the list for good
                updateCrab( ent )
            end
        end
    end )

    hook.Add( "EntityRemoved", "zambie_elite_shouldercrab", function( ent )
        if IsValid( ent.ZambieShoulderCrab ) then ent.ZambieShoulderCrab:Remove() end
        ent.ZambieShoulderCrab = nil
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
    return
end

-- no landing stomp for the elite: the mecha chain's OnLandOnGround calls CreateShockwave at 350+
-- units of fall height, and the atomic ( and so the elite ) inherits that handler unchanged. the
-- arrival should be quiet rather than cratering the street; the death blast and hot zone are separate
-- and stay. CreateShockwave is only ever called from that landing handler ( see mecha/shared.lua )
if SERVER then
    function ENT:CreateShockwave() end
end
