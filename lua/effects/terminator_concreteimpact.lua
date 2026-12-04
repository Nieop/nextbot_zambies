-- a bullet burying itself in the atomic's concrete shell.
-- what hl2 shows when you put a round into a concrete wall: a short grey dust puff that hangs at the
-- hole, plus a handful of cement chips thrown back off the surface that fall and land on the ground.
-- the chips are the same fleck materials the engine's own concrete impact uses, so they match the
-- wall hits in every other map

local CHUNK_MATERIALS = {
    "effects/fleck_cement1",
    "effects/fleck_cement2",
}

local DUST = Color( 198, 194, 184 )
local CHIP = Color( 200, 196, 186 )

function EFFECT:Init( data )
    local pos = data:GetOrigin()
    if not pos then return end

    local normal = data:GetNormal()
    if not normal or normal:IsZero() then
        normal = Vector( 0, 0, 1 )
    else
        normal = normal:GetNormalized()
    end

    -- true: do this client-side for the local player too, the caller already filtered
    local emitter = ParticleEmitter( pos, false )
    if not emitter then return end

    -- the puff: brief, small, drifts up and out of the hole
    for _ = 1, math.random( 2, 4 ) do
        local puff = emitter:Add( "particle/particle_smokegrenade", pos + VectorRand() * 3 )
        if puff then
            puff:SetVelocity( normal * math.Rand( 15, 55 ) + VectorRand() * 20 )
            puff:SetDieTime( math.Rand( 0.5, 0.9 ) )
            puff:SetStartAlpha( math.Rand( 90, 150 ) )
            puff:SetEndAlpha( 0 )
            puff:SetStartSize( math.Rand( 3, 5 ) )
            puff:SetEndSize( math.Rand( 12, 20 ) )
            puff:SetRoll( math.Rand( 0, 360 ) )
            puff:SetRollDelta( math.Rand( -1, 1 ) )
            puff:SetColor( DUST.r, DUST.g, DUST.b )
            puff:SetGravity( Vector( 0, 0, 20 ) )
            puff:SetAirResistance( 120 )
            puff:SetCollide( false )
            puff:SetLighting( false )
        end
    end

    -- the chips: thrown back along the shot, fall under full gravity, land and fade after they hit
    for _ = 1, math.random( 5, 9 ) do
        local chip = emitter:Add( CHUNK_MATERIALS[ math.random( #CHUNK_MATERIALS ) ], pos + VectorRand() * 3 )
        if chip then
            local vel = normal * math.Rand( 50, 190 ) + VectorRand() * 55
            vel.z = vel.z + math.Rand( 30, 100 )

            chip:SetVelocity( vel )
            chip:SetDieTime( math.Rand( 0.9, 1.8 ) )
            chip:SetStartAlpha( 255 )
            chip:SetEndAlpha( 255 )
            chip:SetStartSize( math.Rand( 1, 2.2 ) )
            chip:SetEndSize( math.Rand( 0.8, 1.6 ) )
            chip:SetRoll( math.Rand( 0, 360 ) )
            chip:SetRollDelta( math.Rand( -200, 200 ) )
            chip:SetColor( CHIP.r, CHIP.g, CHIP.b )
            chip:SetGravity( Vector( 0, 0, -600 ) )
            chip:SetAirResistance( 15 )
            chip:SetCollide( true )
            chip:SetBounce( 0.2 )
            chip:SetCollideCallback( function( particle, _hitPos, _hitNormal )
                particle:SetDieTime( math.Rand( 0.4, 1 ) )
            end )
            chip:SetLighting( true )
        end
    end

    emitter:Finish()
end

function EFFECT:Think()
    return false
end

function EFFECT:Render()
end
