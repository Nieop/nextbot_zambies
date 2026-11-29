-- Mend your ways, before it is too late!
local set = {
    name = "zambies_glee_thelaststand",
}

if SERVER then
    local setSv = {
        prettyName = "THE LAST STAND",
        description = "The motivation of a living soul, backed into a corner... Cannot be understated.",
        waveInterval = "zambies_glee*0.5",
        difficultyPerMin = "zambies_glee*1.5", -- difficulty per minute
        startingBudget = "zambies_glee",
        spawnCountPerDifficulty = "zambies_glee",
        startingSpawnCount = "zambies_glee_thehorde",
        maxSpawnCount = "zambies_glee_thehorde",
        maxSpawnDist = "zambies_glee",
        hordeSpawn = true,
        roundStartSound = "hl2/sound/music/hl1_song20.mp3",
        roundEndSound = "hl2/sound/music/hl1_song14.mp3",
        chanceToBeVotable = 1,
        importedMiserySpawns = {
            { name = "zambies_glee" },
        },
    }
    table.Merge( set, setSv )

end

function set:Activate()
    local setHelpers = GAMEMODE.setHelpers
    setHelpers.makeHardcore( self )

    if CLIENT then return end

    setHelpers.setBaseRole( self, "rebel" )
    setHelpers.addRoleVariant( self, "medic" )
    setHelpers.addRoleVariant( self, "engineer" )
    setHelpers.addRoleVariant( self, "shieldbearer" )
    setHelpers.addRoleVariant( self, "reporter" )
    setHelpers.addRoleVariant( self, "juggernaut" )

end

table.insert( GLEE_SPAWNSETS, set )
