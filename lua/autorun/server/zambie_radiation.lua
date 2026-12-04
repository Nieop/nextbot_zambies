-- persisting radiation AOE ---------------------------------------------------------------
-- one shared system so any zambie can drop a hot zone: the atomic, an atomic elite, a one-off
-- bomber, anything. the field is pure server logic; the shell is one dispatched effect per field
-- ( lua/effects/terminator_radiationpulse.lua ), so there is no entity, no networking code and
-- nothing to clean up but the table entry
--
--   terminator_Extras.zamb_RadiationField( pos, radius, damage, lifetime, owner, follow )
--
--     pos       vector, or an entity meaning "at its feet" ( the entity also becomes the owner )
--     radius    number, units
--     damage    number, dealt to everything valid inside every half second ( not a total ). players
--               also lose the same amount of suit energy, every tick
--     lifetime  number, seconds the field persists ( clamped to a 4 second minimum )
--     owner     optional entity: never damaged by its own field, and gets the kill credit
--     follow    optional entity: the field moves onto its centre every tick, for a hazard that
--               walks with a bot rather than sitting where it was dropped. a follower field draws no
--               shell of its own - the one-off shell is built around the point it was dispatched at
--               and would be left behind on the first step - so whatever follows must draw its own
--
-- returns a handle you can :Stop() to end it early

terminator_Extras = terminator_Extras or {}

local TICK = 0.5
local MIN_LIFETIME = 4 -- a field never runs shorter than this
local TIMER_NAME = "zamb_radiation_fields"

local fields = {}

-- the shell is dispatched once per field and lives as long as the field does, so there is no
-- per-tick re-init to flash or double up
local function spawnVisual( field )
    local visual = EffectData()
    visual:SetOrigin( field.pos )
    visual:SetRadius( field.radius )
    visual:SetScale( field.lifetime )
    visual:SetMagnitude( field.damage ) -- drives the shell's opaqueness on the client
    util.Effect( "terminator_radiationpulse", visual )
end

-- the suit bar is the same number the gamemode calls Suit Energy ( hunters_glee drains and fills it
-- through SetArmor ). radiation carries no hitgroup, so the engine never spends armor on it -- that
-- scaling lives in ScalePlayerDamage and only applies to bullets -- which would leave the suit at
-- full charge while the player cooks
local function sapEnergy( ent, amount )
    -- Armor() is the getter; there is no GetArmor, on players or on the nextbots that fake a player
    -- surface ( they stub Armor, SetArmor and GetMaxArmor, the same trio a player has )
    if not ent.Armor then return end

    local armor = ent:Armor()
    if not armor or armor <= 0 then return end

    ent:SetArmor( math.max( armor - amount, 0 ) )
end

local function applyDamage( field )
    local pos = field.pos
    local owner = field.owner
    local attacker = IsValid( owner ) and owner or game.GetWorld()

    for _, ent in ipairs( ents.FindInSphere( pos, field.radius ) ) do
        local hurtable = IsValid( ent ) and ent ~= owner and not ent:IsWorld()
        if hurtable then
            hurtable = not ent.Health or ent:Health() > 0
        end

        if hurtable then
            local dmg = DamageInfo()
            dmg:SetDamage( field.damage )
            dmg:SetDamageType( DMG_RADIATION )
            dmg:SetAttacker( attacker )
            dmg:SetInflictor( attacker )
            dmg:SetDamagePosition( ent:WorldSpaceCenter() )
            ent:TakeDamageInfo( dmg )
            sapEnergy( ent, field.damage )
        end
    end
end

local function tickFields()
    local now = CurTime()

    for _, field in ipairs( fields ) do
        if field.expire > now then
            -- a follower field lives on its entity, not on where it was created
            if IsValid( field.follow ) then
                field.pos = field.follow:WorldSpaceCenter()
            end

            applyDamage( field )
        end
    end

    for i = #fields, 1, -1 do
        if fields[i].expire <= now then table.remove( fields, i ) end
    end

    if #fields == 0 then timer.Remove( TIMER_NAME ) end
end

-- global as well as the table entry: the base addon can rebuild terminator_Extras at any point, and
-- a wiped table would otherwise take the field with it without a word
function zamb_RadiationField( pos, radius, damage, lifetime, owner, follow )
    if IsValid( pos ) and pos.GetPos then
        owner = owner or pos
        pos = pos:GetPos()
    end

    if IsValid( follow ) then
        pos = follow:WorldSpaceCenter()
    end

    if not isvector( pos ) then return end

    radius = math.Clamp( tonumber( radius ) or 300, 16, 4000 )
    damage = math.max( tonumber( damage ) or 0, 0 )
    lifetime = math.max( tonumber( lifetime ) or MIN_LIFETIME, MIN_LIFETIME )

    local field = {
        pos = pos,
        radius = radius,
        damage = damage,
        lifetime = lifetime,
        expire = CurTime() + lifetime,
        owner = owner,
        follow = IsValid( follow ) and follow or nil,
    }

    field.Stop = function( self ) self.expire = 0 end

    fields[#fields + 1] = field

    if not timer.Exists( TIMER_NAME ) then
        timer.Create( TIMER_NAME, TICK, 0, tickFields )
    end

    -- the zone is there the instant it is called, not half a second later
    if not field.follow then spawnVisual( field ) end
    applyDamage( field )

    return field
end

terminator_Extras = terminator_Extras or {}
terminator_Extras.zamb_RadiationField = zamb_RadiationField
