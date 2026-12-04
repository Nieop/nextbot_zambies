-- the radiation field's shell ( see lua/autorun/server/zambie_radiation.lua )
-- one instance per field, dispatched when the field is created and living for the field's whole
-- lifetime, so nothing re-inits mid-field and there is nothing to flash or double up
--
-- drawn from PostDrawTranslucentRenderables: that hook is 3D for certain and it is the same one the
-- atomic's mine glow uses. every vertex needs mesh.AdvanceVertex or it is never pushed into the mesh
-- and the shell draws nothing, while sprites in the same hook still work
--
-- the blue itself is baked into atomic/rad_dome ( see workspace make_rad_dome.py )

local DOME = Material( "atomic/rad_dome" )

-- tessellation is a render cost, not a look: every vertex is pushed from Lua through four mesh calls
-- per frame, so 20x40 ( 4800 verts, 19k calls ) per shell was the lag once several fields existed.
-- a soft translucent shell only needs a clean silhouette, and 10x24 reads the same at 1440 verts
local RINGS = 10
local SEGS = 24
local FADE_IN = 2 -- the shell rises over its first two seconds
local FADE_OUT = 2 -- and sinks over its last two

-- opaqueness tracks the field's damage: 30 damage per tick is the dense end, 60% once both sides of
-- the shell blend, falling linearly to nothing at 0. the 60% ceiling is baked into rad_dome's alpha
-- ( 0.37 per side ); this ratio scales it through the vertex alpha, because a mesh cannot take
-- render.SetBlend
local MAX_DAMAGE = 30

if DOME:IsError() then
    MsgN( "[rad] atomic/rad_dome is missing, radiation shells will not draw" )
end

local live = {}

-- rings run from the zenith down, so the geometry starts with the part you can actually see. v runs
-- 0 at the nadir to 1 at the zenith: bright where it meets the ground
local function buildSphere( pos, radius )
    local positions, us, vs = {}, {}, {}

    local pi = math.pi
    local top = pi * 0.5

    for i = 0, RINGS - 1 do
        local e0 = top - ( i / RINGS ) * pi
        local e1 = top - ( ( i + 1 ) / RINGS ) * pi

        local r0, z0 = math.cos( e0 ) * radius, math.sin( e0 ) * radius
        local r1, z1 = math.cos( e1 ) * radius, math.sin( e1 ) * radius

        local v0 = ( e0 + top ) / pi
        local v1 = ( e1 + top ) / pi

        for j = 0, SEGS - 1 do
            local t0 = ( j / SEGS ) * pi * 2
            local t1 = ( ( j + 1 ) / SEGS ) * pi * 2

            local c0, s0 = math.cos( t0 ), math.sin( t0 )
            local c1, s1 = math.cos( t1 ), math.sin( t1 )

            local u0, u1 = j / SEGS, ( j + 1 ) / SEGS

            local a = Vector( pos.x + c0 * r0, pos.y + s0 * r0, pos.z + z0 )
            local b = Vector( pos.x + c1 * r0, pos.y + s1 * r0, pos.z + z0 )
            local c = Vector( pos.x + c1 * r1, pos.y + s1 * r1, pos.z + z1 )
            local d = Vector( pos.x + c0 * r1, pos.y + s0 * r1, pos.z + z1 )

            -- two triangles per quad, a-b-c and a-c-d
            positions[#positions + 1] = a; us[#us + 1] = u0; vs[#vs + 1] = v0
            positions[#positions + 1] = b; us[#us + 1] = u1; vs[#vs + 1] = v0
            positions[#positions + 1] = c; us[#us + 1] = u1; vs[#vs + 1] = v1

            positions[#positions + 1] = a; us[#us + 1] = u0; vs[#vs + 1] = v0
            positions[#positions + 1] = c; us[#us + 1] = u1; vs[#vs + 1] = v1
            positions[#positions + 1] = d; us[#us + 1] = u0; vs[#vs + 1] = v1
        end
    end

    return positions, us, vs
end

local function drawShell( shell )
    local now = CurTime()
    local remaining = shell.expire - now
    if remaining <= 0 then return end

    -- both windows shrink on short fields, so a 4 second zone still reaches full density in the middle
    local inWindow = math.max( math.min( FADE_IN, shell.life * 0.5 ), 0.05 )
    local outWindow = math.max( math.min( FADE_OUT, shell.life * 0.5 ), 0.05 )

    local rising = math.Clamp( ( now - shell.born ) / inWindow, 0, 1 )
    local sinking = math.Clamp( remaining / outWindow, 0, 1 )
    local fade = math.min( rising, sinking )

    local alpha = 255 * shell.alpha * fade
    if alpha <= 0 then return end

    render.SetMaterial( DOME )
    mesh.Begin( MATERIAL_TRIANGLES, #shell.positions / 3 )

    for i = 1, #shell.positions do
        mesh.Position( shell.positions[i] )
        mesh.TexCoord( 0, shell.us[i], shell.vs[i] )
        mesh.Color( 255, 255, 255, alpha )
        mesh.AdvanceVertex()
    end

    mesh.End()
end

hook.Add( "PostDrawTranslucentRenderables", "terminator_radiation_shells", function( drawingDepth, drawingSkybox )
    if drawingDepth or drawingSkybox then return end
    if #live == 0 then return end

    local now = CurTime()

    for i = #live, 1, -1 do
        if live[i].expire <= now then table.remove( live, i ) end
    end

    -- off-screen fields cost the same as on-screen ones to push, and blending a dome through a wall
    -- costs the same as one you can see, so skip anything that is neither around you nor in view
    local eye = EyePos()
    local pad = 200

    for _, shell in ipairs( live ) do
        local distSqr = eye:DistToSqr( shell.pos )
        local reach = shell.radius + pad

        if distSqr < reach * reach then
            drawShell( shell )
        else
            -- test the point of the shell nearest the eye: a dome whose centre is past the edge of
            -- the screen can still be filling a corner of it, and popping would be worse than a draw
            local nearPoint = shell.pos + ( eye - shell.pos ):GetNormalized() * shell.radius
            local scr = nearPoint:ToScreen()
            if scr and scr.visible then drawShell( shell ) end
        end
    end
end )

function EFFECT:Init( data )
    local pos = data:GetOrigin()
    if not pos then return end

    local radius = data:GetRadius()
    if not radius or radius < 1 then radius = 250 end

    -- the server packs the field's remaining lifetime into EffectData's scale, its damage into
    -- magnitude
    local life = data:GetScale()
    if not life or life < 1 then life = 30 end

    local damage = data:GetMagnitude() or 0
    local alpha = math.Clamp( damage / MAX_DAMAGE, 0, 1 )

    self.start = CurTime()
    self.life = life

    local positions, us, vs = buildSphere( pos, radius )

    live[#live + 1] = {
        pos = pos,
        radius = radius,
        positions = positions,
        us = us,
        vs = vs,
        alpha = alpha,
        life = life,
        born = self.start,
        expire = self.start + life,
    }
end

function EFFECT:Think()
    return ( CurTime() - self.start ) < self.life
end

function EFFECT:Render()
end
