AddCSLuaFile()

SWEP.Base = "weapon_term_zombieclaws"

SWEP.PrintName = "Zombie Claws"
SWEP.Spawnable = false
SWEP.Author = "StrawWagen"
SWEP.Purpose = "Innate weapon that the zombie will use"

-- flat 35: the fists system multiplies this roll by the owner's FistDamageMul,
-- the elite's is 1, so a hit on a player is 35 every time
SWEP.DamageMin = 35
SWEP.DamageMax = 35

local className = "weapon_term_zombieclaws_elite"
if CLIENT then
    language.Add( className, SWEP.PrintName )

end
