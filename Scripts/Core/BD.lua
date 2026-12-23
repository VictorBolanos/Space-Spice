-- BD.lua - All the game's data and balance: weapons, systems, ships, stars, events and texts.
-- Times in seconds, positions in canvas pixels (192x64, the three big screens).
-- Rule: no other file has numbers of balance or logic that depends on a name.

local BD = {}

BD.VERSION = 4              -- of the saved data: another number discards the saved trips

---------------------------------------------------------------------------
-- COLOURS. Color() only works with the engine running: InitColors() is called in the first update.

BD.C = {}

function BD:InitColors()
    local C = self.C
    C.white = color.white
    C.black = color.black
    C.clear = color.clear
    C.on = Color(0, 255, 255)           -- working
    C.off = Color(255, 210, 0)          -- switched off, available
    C.broken = Color(255, 0, 0)         -- damaged
    C.good = Color(80, 255, 90)
    C.dim = Color(120, 120, 130)
    C.dark = Color(22, 24, 30)
    C.panel = Color(58, 60, 68)
    C.hull = Color(255, 40, 40)
    C.shield = Color(90, 200, 255)
    C.orange = Color(255, 130, 20)
    C.plasma = Color(120, 255, 160)
    C.rust = Color(214, 140, 70)
    C.nightRed = Color(70, 0, 0)        -- health missing in a load strip
    C.jade = Color(60, 230, 190)
    C.violet = Color(190, 130, 255)
    C.burnt = Color(125, 35, 35)        -- icon of a broken part, not repaired yet
end

---------------------------------------------------------------------------
-- COMBAT RULES

BD.COMBAT = {
    WEAPON_HEALTH = 5,          -- like the 5 leds of its load strip
    SYSTEM_HEALTH = 4,          -- like the 4 leds of the system strip
    REPAIR = 0.45,              -- health per second a damaged part recovers
    REACTOR_REPAIR = 0.16,
    START_AMMO = 2,             -- ammo of each weapon when a fight begins
    PART_DAMAGE = 2,            -- a hit on a part takes damage x this from it
    BREAK_HULL = 2,             -- hull an enemy loses each time one of its parts breaks
    ENEMY_REPAIR = 0.7,         -- x REPAIR for the enemies
    BOSS_PARTS = 1.8,           -- x health of the parts of a boss, so that breaking its guns is not everything
    BOSS_REPAIR = 1.1,          -- x REPAIR for the bosses
    BURN = 1.5,                 -- s between two hull points lost to the fire
    AUTO_FIRE = 0.35,           -- s between volleys while Z is held
    MIN_HIT = 0.1, MAX_HIT = 0.97,
    MAX_EVASION = 0.6,          -- of the ship, its system and its upgrades together
    INTRO = 1.6,                -- the enemies arrive; nobody loads yet
    OUTRO = 2.2,                -- from the last explosion to the results
    LOW_HULL = 0.32,            -- below this fraction, alarm
    HULL_MAX = 50,              -- the board has 25 leds of hull; from 26 on they change colour
    WEAPON_SLOTS = 3,           -- Q W E
    ENERGY_MAX = 8,             -- the board has 8 leds of energy
}

-- How hard the trip is: x hull of the enemies, x their load time, x points
BD.DIFFICULTIES = {
    {name = "Easy", info = "weak and slow pirates", hull = 0.65, load = 1.8, points = 0.6},
    {name = "Normal", info = "a fair fight", hull = 1, load = 1, points = 1},
    {name = "Hard", info = "tough and quick, more points", hull = 1.1, load = 0.9, points = 1.6},
}

-- What the crew learns. Each level costs as many tech points as its number.
--   step: what a level adds. unit: "%" of the value, or whole points.
BD.UPGRADES = {
    {key = "repair", name = "Repair crew", step = 0.25, unit = "%", info = "repairs"},
    {key = "loading", name = "Autoloader", step = 0.08, unit = "%", info = "loading"},
    {key = "accuracy", name = "Gunnery", step = 0.03, unit = "%", info = "accuracy"},
    {key = "evasion", name = "Thrusters", step = 0.03, unit = "%", info = "evasion"},
    {key = "hull", name = "Plating", step = 4, unit = "", info = "hull"},
}
BD.UPGRADE_MAX = 5

---------------------------------------------------------------------------
-- WEAPONS
-- No weapon that can be bought uses more than 2 of energy: three of them and a system of 2 are the 8 leds of
-- the reactor. The best ones cost more credits, not more energy.
-- energy, ammoMax, load (s per ammo), damage, accuracy, price, icon (cell), shot (look), flight (s)
-- Optional:
--   shots: projectiles per ammo.        pierce: ignores shields.     partBonus: x damage to parts.
--   homing: ignores the evasion.        leech: hull the shooter gets back with each hit.
--   burn: hull points the fire takes later, one by one.
--   shieldDamage: layers it takes from a shield.   jam: part of the load (0-1) the target's weapons lose.
--   stun: s in which the target does not load.   weaken: s in which the target takes 1 more from each hit.
--   splash: damage to the other enemies.   windup: s of warning before an enemy fires it.
--   enemyOnly: not sold nor found.

BD.WEAPONS = {
    ["Turbo Bullet"] = {energy = 1, ammoMax = 5, load = 2.4, damage = 1, accuracy = 0.85, price = 80, icon = 0,
        shot = "bullet", flight = 0.45, info = "Cheap and quick. Shields stop it."},
    ["Neutron Beam"] = {energy = 2, ammoMax = 4, load = 4.0, damage = 1, accuracy = 0.92, price = 130, icon = 1,
        shot = "neutron", flight = 0.6, pierce = true, partBonus = 2.5, info = "Ignores shields. Breaks parts at once."},
    ["Laser Punch"] = {energy = 2, ammoMax = 3, load = 4.0, damage = 2, accuracy = 0.92, price = 160, icon = 2,
        shot = "laser", flight = 0.12, info = "Instant and precise."},
    ["Slow Launcher"] = {energy = 2, ammoMax = 2, load = 6.2, damage = 5, accuracy = 0.78, price = 290, icon = 3,
        shot = "rocket", flight = 1.0, info = "One rocket, one big hole."},
    ["Debris Launcher"] = {energy = 2, ammoMax = 3, load = 4.4, damage = 1, accuracy = 0.76, price = 140, icon = 4,
        shot = "debris", flight = 0.6, shots = 3, info = "Throws 3 pieces of junk at a time."},
    ["Shock Coil"] = {energy = 1, ammoMax = 3, load = 4.2, damage = 1, accuracy = 0.90, price = 90, icon = 5,
        shot = "shock", flight = 0.2, shieldDamage = 3, jam = 0.5, info = "Kills shields. Delays the enemy guns."},
    ["Twin Seekers"] = {energy = 2, ammoMax = 3, load = 4.2, damage = 1, accuracy = 0.94, price = 150, icon = 6,
        shot = "seeker", flight = 0.9, shots = 2, homing = true, info = "2 missiles nobody can dodge."},
    ["Blood Siphon"] = {energy = 2, ammoMax = 2, load = 5.0, damage = 2, accuracy = 0.88, price = 180, icon = 7,
        shot = "siphon", flight = 0.25, leech = 1, info = "Each hit gives you 1 hull point."},
    ["Magma Mortar"] = {energy = 2, ammoMax = 2, load = 6.2, damage = 2, accuracy = 0.80, price = 270, icon = 8,
        shot = "magma", flight = 1.0, burn = 4, info = "The fire burns 4 more hull points."},
    ["Rail Needle"] = {energy = 2, ammoMax = 2, load = 5.0, damage = 3, accuracy = 0.94, price = 320, icon = 9,
        shot = "rail", flight = 0.1, pierce = true, info = "Goes through any shield."},
    ["Gatling Storm"] = {energy = 2, ammoMax = 3, load = 5.0, damage = 1, accuracy = 0.55, price = 170, icon = 10,
        shot = "bullet", flight = 0.4, shots = 5, info = "A burst of 5 bullets. Some will hit."},
    ["Ion Lance"] = {energy = 2, ammoMax = 3, load = 5.0, damage = 1, accuracy = 0.90, price = 150, icon = 11,
        shot = "ion", flight = 0.15, stun = 3, shieldDamage = 2, info = "Freezes the enemy guns for 3 s."},
    ["Cluster Bomb"] = {energy = 2, ammoMax = 2, load = 6.4, damage = 3, accuracy = 0.82, price = 280, icon = 12,
        shot = "cluster", flight = 0.9, splash = 2, info = "And 2 damage to all the other enemies."},
    ["Acid Sprayer"] = {energy = 1, ammoMax = 3, load = 5.0, damage = 1, accuracy = 0.90, price = 120, icon = 13,
        shot = "acid", flight = 0.5, weaken = 6, info = "For 6 s, each hit on it does 1 more."},
    ["Plasma Fork"] = {energy = 2, ammoMax = 3, load = 5.4, damage = 2, accuracy = 0.84, price = 330, icon = 14,
        shot = "plasma", flight = 0.35, shots = 2, info = "Two heavy bolts at a time."},
    ["Sun Lance"] = {energy = 3, ammoMax = 1, load = 9.0, damage = 6, accuracy = 0.95, price = 0, icon = 14,
        shot = "sun", flight = 0.3, windup = 3, enemyOnly = true, info = "The gun of a dreadnought."},
}

-- SYSTEMS (one working per ship; more in the hold). Fields, all optional:
--   shield: layers it keeps; charge: s per layer.   evasion, accuracy: added to those of the ship.
--   repair: x repair of parts.   hullRepair: s per hull point in combat.   credits: x reward.
--   loading: x load time of the weapons.   intercept: s between two shots it stops in the air.
--   drone: a gun that fires alone every `every` s; the rest of its fields, like a weapon.
--   cloak: every `every` s, `time` s in which nothing hits the ship.   armor: damage it takes from each heavy hit.
--   recycle: chance (0-1) of firing without spending ammo.   jammer: every `every` s, all enemy guns lose `jam`.
BD.SYSTEMS = {
    ["Shield Generator"] = {energy = 2, price = 150, icon = 0, shield = 2, charge = 5.5,
        info = "2 layers. Each one stops 1 damage."},
    ["Big Nozzle"] = {energy = 2, price = 120, icon = 1, evasion = 0.28,
        info = "+28% evasion while it is on."},
    ["Repair Arm"] = {energy = 2, price = 140, icon = 2, repair = 2.5, hullRepair = 8,
        info = "Parts repair faster and the hull too."},
    ["Credit Magnet"] = {energy = 1, price = 100, icon = 3, credits = 1.6,
        info = "+60% credits if it is on at the end."},
    ["Overclocker"] = {energy = 3, price = 200, icon = 4, loading = 0.72,
        info = "All your weapons load 28% faster."},
    ["Flak Drone"] = {energy = 2, price = 150, icon = 5, intercept = 5.5,
        info = "Stops a shot in the air every 5.5 s."},
    ["Targeting Array"] = {energy = 1, price = 110, icon = 6, accuracy = 0.15,
        info = "+15% accuracy for all your guns."},
    ["Attack Drone"] = {energy = 3, price = 200, icon = 7,
        drone = {every = 4, damage = 1, accuracy = 0.85, shot = "bullet", flight = 0.4},
        info = "Fires alone at your target every 4 s."},
    ["Cloak Field"] = {energy = 3, price = 210, icon = 8, cloak = {every = 11, time = 5},
        info = "Hides you 5 of each 11 s."},
    ["Nano Plating"] = {energy = 1, price = 130, icon = 9, armor = 1,
        info = "Big hits do 1 less damage."},
    ["Ammo Recycler"] = {energy = 2, price = 160, icon = 10, recycle = 0.3,
        info = "30% of your shots cost no ammo."},
    ["Signal Jammer"] = {energy = 2, price = 170, icon = 11, jammer = {every = 7, jam = 0.35},
        info = "Delays all the enemy guns every 7 s."},
    ["Citadel Shield"] = {energy = 3, price = 0, icon = 0, shield = 4, charge = 3.5, enemyOnly = true,
        info = "The wall of a fortress."},
}

---------------------------------------------------------------------------
-- PLAYER SHIPS. index: cell in UISides and number of its cabin and map device.
-- readout: x, y and width of the target text on the dashboard. info: 26 characters at most.

BD.PLAYER_SHIPS = {"Blue Marbel", "Vine Sanguine", "Avil Predator", "Copper Titan", "Jade Phantom",
    "Cobalt Lancer", "Onyx Warden"}

BD.SHIPS = {
    ["Blue Marbel"] = {index = 1, hull = 30, energy = 6, evasion = 0.16, repair = 1, system = "Shield Generator",
        weapons = {"Turbo Bullet", "Turbo Bullet", "Ion Lance"}, readout = {57, 53, 78},
        info = "Three guns and a shield"},
    ["Vine Sanguine"] = {index = 2, hull = 30, energy = 6, evasion = 0.16, repair = 2, system = "Repair Arm",
        weapons = {"Laser Punch", "Turbo Bullet"}, readout = {59, 50, 74},
        info = "It heals and hits hard"},
    ["Avil Predator"] = {index = 3, hull = 28, energy = 6, evasion = 0.24, repair = 1, system = "Big Nozzle",
        weapons = {"Debris Launcher", "Turbo Bullet"}, readout = {57, 55, 78},
        info = "Hard to hit, throws junk"},
    ["Copper Titan"] = {index = 4, hull = 25, energy = 6, evasion = 0.08, repair = 1, system = "Flak Drone",
        weapons = {"Magma Mortar", "Turbo Bullet"}, readout = {57, 54, 78},
        info = "Slow tank, burns holes"},
    ["Jade Phantom"] = {index = 5, hull = 18, energy = 6, evasion = 0.22, repair = 1, system = "Overclocker",
        weapons = {"Twin Seekers", "Shock Coil"}, readout = {57, 54, 78},
        info = "Thin hull, homing missiles"},
    ["Cobalt Lancer"] = {index = 6, hull = 30, energy = 6, evasion = 0.26, repair = 1, system = "Targeting Array",
        weapons = {"Rail Needle", "Turbo Bullet", "Shock Coil"}, readout = {57, 54, 78},
        info = "Sniper, shields are air"},
    ["Onyx Warden"] = {index = 7, hull = 24, energy = 6, evasion = 0.10, repair = 1, system = "Attack Drone",
        weapons = {"Gatling Storm", "Acid Sprayer"}, readout = {57, 54, 78},
        info = "Acid, bullets and a drone"},
}

---------------------------------------------------------------------------
-- ENEMIES. sheet: Assets key; w,h: size. weapons = {name, x, y} (muzzle inside the sprite).
-- core = {x, y}. loadFactor: x load time (more = slower).
-- behaviour: hold = ammo it saves before firing; aim = weight of each part of the player.
-- Of the final bosses: rage = below this part of its hull, x load time. summon = ships it launches: every, max.

BD.BEHAVIOURS = {
    pirate = {hold = 1, aim = {hull = 7, weapon = 2, system = 1, reactor = 0}},
    saboteur = {hold = 1, aim = {hull = 3, weapon = 4, system = 2, reactor = 2}},
    volley = {hold = 2, aim = {hull = 6, weapon = 2, system = 1, reactor = 1}},
}

BD.ENEMIES = {
    ["Rust Raider"] = {sheet = "frontRR", w = 32, h = 32, hull = 11, evasion = 0.10, loadFactor = 1.0,
        behaviour = "pirate", core = {16, 14}, weapons = {{"Turbo Bullet", 16, 26}}, credits = 35, points = 60},
    ["Garbax Col"] = {sheet = "frontGC", w = 32, h = 32, hull = 16, evasion = 0.10, loadFactor = 0.85,
        behaviour = "pirate", core = {16, 13}, weapons = {{"Turbo Bullet", 16, 27}}, credits = 50, points = 100},
    ["Poison Slave"] = {sheet = "frontPS", w = 32, h = 32, hull = 20, evasion = 0.12, loadFactor = 0.75,
        behaviour = "saboteur", core = {16, 16}, weapons = {{"Neutron Beam", 4, 20}}, credits = 65, points = 180},
    ["Ember Siege"] = {sheet = "frontES", w = 32, h = 32, hull = 24, evasion = 0.05, loadFactor = 0.85,
        behaviour = "pirate", core = {16, 12}, weapons = {{"Magma Mortar", 16, 25}}, credits = 75, points = 200},
    ["Slate Warden"] = {sheet = "frontSW", w = 32, h = 32, hull = 17, evasion = 0.05, loadFactor = 0.85,
        behaviour = "pirate", core = {16, 15}, weapons = {{"Laser Punch", 16, 27}},
        system = {"Shield Generator", 16, 4}, credits = 70, points = 190},
    ["Cobalt Dart"] = {sheet = "frontCD", w = 32, h = 32, hull = 14, evasion = 0.28, loadFactor = 0.85,
        behaviour = "pirate", core = {16, 12}, weapons = {{"Rail Needle", 16, 26}}, credits = 65, points = 170},
    ["Brass Volley"] = {sheet = "frontBV", w = 32, h = 32, hull = 21, evasion = 0.08, loadFactor = 1.0,
        behaviour = "volley", core = {16, 11}, weapons = {{"Gatling Storm", 16, 25}}, credits = 75, points = 200},
    ["Ion Frigate"] = {sheet = "frontIF", w = 32, h = 32, hull = 20, evasion = 0.10, loadFactor = 0.9,
        behaviour = "saboteur", core = {16, 17}, weapons = {{"Ion Lance", 5, 25}, {"Turbo Bullet", 27, 25}},
        credits = 80, points = 210},
    ["Acid Tanker"] = {sheet = "frontAT", w = 32, h = 32, hull = 26, evasion = 0.02, loadFactor = 0.95,
        behaviour = "pirate", core = {16, 14}, weapons = {{"Acid Sprayer", 6, 26}, {"Debris Launcher", 26, 26}},
        credits = 85, points = 220},

    -- Chiefs: the ships the player did not choose
    ["Blue Marbel"] = {sheet = "frontBM", w = 96, h = 34, hull = 36, evasion = 0.10, loadFactor = 0.85, boss = true,
        behaviour = "volley", core = {47, 15}, weapons = {{"Turbo Bullet", 11, 26}, {"Laser Punch", 84, 26}},
        system = {"Shield Generator", 66, 12}, credits = 160, points = 1000},
    ["Vine Sanguine"] = {sheet = "frontVS", w = 96, h = 34, hull = 34, evasion = 0.10, loadFactor = 0.85, boss = true,
        behaviour = "volley", core = {47, 13}, weapons = {{"Laser Punch", 21, 22}, {"Turbo Bullet", 74, 22}},
        system = {"Repair Arm", 66, 7}, credits = 160, points = 1000},
    ["Avil Predator"] = {sheet = "frontAP", w = 96, h = 34, hull = 35, evasion = 0.10, loadFactor = 1.1, boss = true,
        behaviour = "volley", core = {47, 16}, weapons = {{"Debris Launcher", 17, 28}, {"Turbo Bullet", 78, 28}},
        system = {"Big Nozzle", 66, 24}, credits = 160, points = 1000},
    ["Copper Titan"] = {sheet = "frontCT", w = 96, h = 34, hull = 41, evasion = 0.05, loadFactor = 0.95, boss = true,
        behaviour = "volley", core = {47, 14}, weapons = {{"Magma Mortar", 17, 28}, {"Turbo Bullet", 78, 28}},
        system = {"Flak Drone", 66, 8}, credits = 160, points = 1000},
    ["Jade Phantom"] = {sheet = "frontJP", w = 96, h = 34, hull = 32, evasion = 0.16, loadFactor = 0.95, boss = true,
        behaviour = "volley", core = {47, 14}, weapons = {{"Twin Seekers", 17, 26}, {"Shock Coil", 78, 26}},
        system = {"Overclocker", 66, 10}, credits = 160, points = 1000},
    ["Cobalt Lancer"] = {sheet = "frontCL", w = 96, h = 34, hull = 36, evasion = 0.12, loadFactor = 0.85, boss = true,
        behaviour = "volley", core = {47, 13}, weapons = {{"Rail Needle", 47, 30}, {"Turbo Bullet", 14, 25}},
        system = {"Targeting Array", 80, 14}, credits = 160, points = 1000},
    ["Onyx Warden"] = {sheet = "frontOW", w = 96, h = 34, hull = 38, evasion = 0.08, loadFactor = 1.05, boss = true,
        behaviour = "volley", core = {47, 14}, weapons = {{"Gatling Storm", 16, 27}, {"Acid Sprayer", 79, 27}},
        system = {"Attack Drone", 66, 8}, credits = 160, points = 1000},

    -- Final bosses, one at the end of each sector, in a different order in each trip.
    -- Iron Citadel: a wall of shields; break its generator or bring something that goes through.
    ["Iron Citadel"] = {sheet = "frontIC", w = 128, h = 38, hull = 36, evasion = 0, loadFactor = 1.25, boss = true, final = true,
        behaviour = "volley", core = {64, 19}, weapons = {{"Slow Launcher", 14, 31}, {"Gatling Storm", 64, 33}, {"Slow Launcher", 113, 31}},
        system = {"Citadel Shield", 64, 5}, rage = {below = 0.4, load = 0.7}, credits = 300, points = 2500,
        info = "Its shield has 4 layers and comes back at once."},
    -- Void Carrier: launches fighters without end while it lives.
    ["Void Carrier"] = {sheet = "frontVC", w = 96, h = 38, hull = 46, evasion = 0.05, loadFactor = 1.1, boss = true, final = true,
        behaviour = "volley", core = {47, 12}, weapons = {{"Twin Seekers", 34, 31}, {"Neutron Beam", 61, 31}},
        system = {"Signal Jammer", 47, 2}, rage = {below = 0.4, load = 0.7},
        summon = {name = "Rust Raider", every = 14, max = 2}, credits = 300, points = 2500,
        info = "It launches fighters. They fall with it."},
    -- Solar Dreadnought: one enormous gun that warns before it fires.
    ["Solar Dreadnought"] = {sheet = "frontSD", w = 128, h = 38, hull = 48, evasion = 0.03, loadFactor = 1.05, boss = true, final = true,
        behaviour = "volley", core = {64, 11}, weapons = {{"Laser Punch", 18, 30}, {"Sun Lance", 64, 30}, {"Laser Punch", 109, 30}},
        system = {"Repair Arm", 92, 10}, rage = {below = 0.4, load = 0.7}, credits = 300, points = 2500,
        info = "Break the big gun before it fires."},
}

BD.FINAL_BOSSES = {"Iron Citadel", "Void Carrier", "Solar Dreadnought"}

---------------------------------------------------------------------------
-- STARS: the trip, in order. Three sectors of three stars; the last one of each sector has a final boss
-- (final = true) and the others a chief, one of BD.PLAYER_SHIPS. Run chooses them.
-- hull, load: x hull and x load time of its enemies. icon: cell in starMiniIcons.
-- Each star has 4 columns of planets (the board has 4 leds): one is chosen in each column.
-- planet: kind (what it is), name, mini (cell in planetMiniIcons), art (cell in planets), y (on the map),
--   threat 0-3, fights = one of these lists of enemies, at random ("boss" = the star's boss),
--   events = one of these EVENTS, at random, before the fight. trader = true: a shop comes after it.

BD.SECTOR = 3               -- stars in each sector

BD.STARS = {
    {
        name = "Rust Belt", icon = 1, hull = 1.15, load = 0.88,
        intro = "RUST BELT\nYou find a desolated planet and tons of debris: a spaceship cemetery.\nPirates hunt here. You must escape!",
        outro = "The gate opens. Eight stars more until home.",
        columns = {
            {{kind = "port", name = "Old Port", mini = 6, art = 4, y = 32, threat = 0}},
            {{kind = "fight", name = "Bloodmoon", mini = 1, art = 0, y = 19, threat = 2, trader = true,
                fights = {{"Garbax Col"}}},
             {kind = "signal", name = "Scrapyard", mini = 4, art = 3, y = 32, threat = 1, trader = true,
                events = {"scrapyard", "convoy"}, fights = {{"Rust Raider"}, {"Garbax Col"}}},
             {kind = "signal", name = "Ice Relay", mini = 5, art = 9, y = 45, threat = 1, trader = true,
                events = {"relay", "stowaway"}, fights = {{"Rust Raider"}}}},
            {{kind = "fight", name = "Toxica", mini = 2, art = 2, y = 19, threat = 3, trader = true,
                fights = {{"Poison Slave", "Rust Raider"}, {"Garbax Col", "Garbax Col"}}},
             {kind = "signal", name = "Mecha-9", mini = 6, art = 1, y = 32, threat = 2, trader = true,
                events = {"distress", "factory"}, fights = {{"Poison Slave"}, {"Rust Raider", "Rust Raider"}}},
             {kind = "fight", name = "Emberfall", mini = 3, art = 7, y = 45, threat = 2, trader = true,
                fights = {{"Ember Siege"}, {"Garbax Col", "Rust Raider"}}}},
            {{kind = "boss", name = "Jump Gate", mini = 1, art = 6, y = 32, threat = 3, fights = {{"boss"}}}},
        },
    }, {
        name = "Frost Reach", icon = 1, hull = 1.2, load = 0.88,
        intro = "FROST REACH\nIce, silence and a military beacon nobody switches off.\nThe chief of this star sells the wrecks it makes.",
        outro = "The beacon goes dark at last. The next gate is yours.",
        columns = {
            {{kind = "port", name = "Cold Dock", mini = 5, art = 11, y = 32, threat = 0}},
            {{kind = "fight", name = "White Eye", mini = 5, art = 9, y = 24, threat = 2, trader = true,
                fights = {{"Slate Warden"}, {"Cobalt Dart"}}},
             {kind = "signal", name = "Beacon", mini = 6, art = 4, y = 40, threat = 1,
                events = {"relay", "hermit"}, fights = {{"Garbax Col"}, {"Rust Raider", "Rust Raider"}}}},
            {{kind = "signal", name = "Deep Blue", mini = 5, art = 10, y = 19, threat = 2, trader = true,
                events = {"storm", "derelict"}, fights = {{"Poison Slave"}, {"Garbax Col", "Rust Raider"}}},
             {kind = "fight", name = "Glacier", mini = 7, art = 13, y = 32, threat = 3, trader = true,
                fights = {{"Slate Warden", "Rust Raider"}, {"Cobalt Dart", "Garbax Col"}}},
             {kind = "signal", name = "Colony 3", mini = 2, art = 8, y = 45, threat = 2, trader = true,
                events = {"distress", "customs"}, fights = {{"Garbax Col", "Garbax Col"}, {"Ember Siege"}}}},
            {{kind = "boss", name = "Ice Gate", mini = 5, art = 11, y = 32, threat = 3, fights = {{"boss"}}}},
        },
    }, {
        name = "Toxin Drift", icon = 1, hull = 1.25, load = 0.88, final = true,
        intro = "TOXIN DRIFT\nThe clouds eat the paint off your hull.\nSomething huge guards the way out of the sector.",
        outro = "The first giant falls. You leave the Outer Sector behind.",
        columns = {
            {{kind = "port", name = "Fume Port", mini = 2, art = 2, y = 32, threat = 0}},
            {{kind = "signal", name = "Dead Sea", mini = 7, art = 8, y = 19, threat = 1,
                events = {"stowaway", "monument"}, fights = {{"Garbax Col"}, {"Poison Slave"}}},
             {kind = "fight", name = "Verdigris", mini = 2, art = 2, y = 32, threat = 2, trader = true,
                fights = {{"Poison Slave", "Rust Raider"}, {"Brass Volley"}}},
             {kind = "signal", name = "Smelter", mini = 1, art = 6, y = 45, threat = 2, trader = true,
                events = {"factory", "convoy"}, fights = {{"Ember Siege"}, {"Garbax Col", "Garbax Col"}}}},
            {{kind = "fight", name = "Caustic", mini = 3, art = 7, y = 24, threat = 3, trader = true,
                fights = {{"Acid Tanker", "Rust Raider"}, {"Rust Raider", "Rust Raider", "Rust Raider"}}},
             {kind = "signal", name = "Wreck 88", mini = 6, art = 3, y = 40, threat = 2, trader = true,
                events = {"derelict", "scrapyard"}, fights = {{"Slate Warden"}, {"Poison Slave", "Garbax Col"}}}},
            {{kind = "boss", name = "The Wall", mini = 4, art = 12, y = 32, threat = 3, fights = {{"boss"}}}},
        },
    }, {
        name = "Ember Forge", icon = 3, hull = 1.35, load = 0.87,
        intro = "EMBER FORGE\nWhole planets melted to build a fleet.\nThe forges still work, and they need metal like yours.",
        outro = "The forge goes cold. Its chief will not need the fleet.",
        columns = {
            {{kind = "port", name = "Slag Dock", mini = 1, art = 6, y = 32, threat = 0}},
            {{kind = "fight", name = "Anvil", mini = 1, art = 5, y = 24, threat = 3, trader = true,
                fights = {{"Ember Siege", "Rust Raider"}, {"Brass Volley", "Rust Raider"}}},
             {kind = "signal", name = "Foundry", mini = 6, art = 1, y = 40, threat = 2,
                events = {"factory", "derelict"}, fights = {{"Ember Siege"}, {"Brass Volley"}}}},
            {{kind = "signal", name = "Lava Pit", mini = 1, art = 6, y = 19, threat = 2, trader = true,
                events = {"storm", "distress"}, fights = {{"Slate Warden", "Garbax Col"}}},
             {kind = "fight", name = "Red Giant", mini = 1, art = 5, y = 32, threat = 3, trader = true,
                fights = {{"Ember Siege", "Ember Siege"}, {"Acid Tanker", "Garbax Col"}}},
             {kind = "signal", name = "Dice Moon", mini = 3, art = 7, y = 45, threat = 2, trader = true,
                events = {"casino", "customs"}, fights = {{"Cobalt Dart", "Garbax Col"}, {"Ion Frigate"}}}},
            {{kind = "boss", name = "Fire Gate", mini = 1, art = 0, y = 32, threat = 3, fights = {{"boss"}}}},
        },
    }, {
        name = "Silent Veil", icon = 3, hull = 1.45, load = 0.86,
        intro = "SILENT VEIL\nThe radio is full of voices, and nobody is here.\nYour instruments say that you are being followed.",
        outro = "Now the voices say your name. Better to jump.",
        columns = {
            {{kind = "port", name = "Whisper", mini = 4, art = 13, y = 32, threat = 0}},
            {{kind = "signal", name = "Echo", mini = 5, art = 10, y = 19, threat = 2, trader = true,
                events = {"hermit", "relay"}, fights = {{"Cobalt Dart", "Rust Raider"}, {"Ion Frigate"}}},
             {kind = "fight", name = "Ambush", mini = 6, art = 4, y = 32, threat = 3, trader = true,
                fights = {{"Cobalt Dart", "Cobalt Dart"}, {"Ion Frigate", "Rust Raider"}}},
             {kind = "signal", name = "Memorial", mini = 4, art = 12, y = 45, threat = 2,
                events = {"monument", "stowaway"}, fights = {{"Slate Warden", "Rust Raider"}}}},
            {{kind = "fight", name = "Blackout", mini = 6, art = 1, y = 24, threat = 3, trader = true,
                fights = {{"Ion Frigate", "Slate Warden"}, {"Poison Slave", "Poison Slave"}}},
             {kind = "signal", name = "Lost Ship", mini = 6, art = 3, y = 40, threat = 3, trader = true,
                events = {"derelict", "distress"}, fights = {{"Garbax Col", "Garbax Col", "Rust Raider"}, {"Acid Tanker"}}}},
            {{kind = "boss", name = "Dark Gate", mini = 4, art = 13, y = 32, threat = 3, fights = {{"boss"}}}},
        },
    }, {
        name = "Iron Harbor", icon = 3, hull = 1.5, load = 0.84, final = true,
        intro = "IRON HARBOR\nThe docks of the pirate navy. You fly low, between cranes the size of moons.\nThe exit is blocked.",
        outro = "The second giant burns over the harbor. One sector left.",
        columns = {
            {{kind = "port", name = "Dry Dock", mini = 6, art = 1, y = 32, threat = 0}},
            {{kind = "fight", name = "Patrol", mini = 6, art = 4, y = 24, threat = 3, trader = true,
                fights = {{"Slate Warden", "Garbax Col"}, {"Brass Volley", "Garbax Col"}}},
             {kind = "signal", name = "Customs", mini = 3, art = 7, y = 40, threat = 2, trader = true,
                events = {"customs", "convoy"}, fights = {{"Slate Warden"}, {"Rust Raider", "Rust Raider", "Rust Raider"}}}},
            {{kind = "fight", name = "Shipyard", mini = 6, art = 1, y = 19, threat = 3, trader = true,
                fights = {{"Brass Volley", "Brass Volley"}, {"Slate Warden", "Slate Warden"}}},
             {kind = "signal", name = "Armory", mini = 1, art = 0, y = 32, threat = 3, trader = true,
                events = {"derelict", "factory"}, fights = {{"Ember Siege", "Cobalt Dart"}, {"Ion Frigate", "Garbax Col"}}},
             {kind = "signal", name = "Tavern", mini = 7, art = 8, y = 45, threat = 2, trader = true,
                events = {"casino", "hermit"}, fights = {{"Poison Slave", "Garbax Col"}, {"Acid Tanker"}}}},
            {{kind = "boss", name = "The Chain", mini = 6, art = 3, y = 32, threat = 3, fights = {{"boss"}}}},
        },
    }, {
        name = "Violet Rift", icon = 2, hull = 1.6, load = 0.83,
        intro = "VIOLET RIFT\nSpace is torn here and the light comes out purple.\nThe best pirates train in it. Say hello.",
        outro = "The rift closes behind you. There is no way back.",
        columns = {
            {{kind = "port", name = "Rift Port", mini = 4, art = 12, y = 32, threat = 0}},
            {{kind = "fight", name = "Fracture", mini = 4, art = 3, y = 19, threat = 3, trader = true,
                fights = {{"Ion Frigate", "Cobalt Dart"}, {"Acid Tanker", "Garbax Col"}}},
             {kind = "signal", name = "Amethyst", mini = 4, art = 13, y = 32, threat = 2, trader = true,
                events = {"storm", "monument"}, fights = {{"Brass Volley", "Rust Raider"}, {"Ember Siege", "Garbax Col"}}},
             {kind = "signal", name = "Outpost", mini = 2, art = 8, y = 45, threat = 2,
                events = {"hermit", "relay"}, fights = {{"Slate Warden", "Rust Raider"}}}},
            {{kind = "fight", name = "Maelstrom", mini = 5, art = 10, y = 24, threat = 3, trader = true,
                fights = {{"Cobalt Dart", "Cobalt Dart", "Rust Raider"}, {"Ion Frigate", "Ember Siege"}}},
             {kind = "signal", name = "Mirror", mini = 5, art = 11, y = 40, threat = 3, trader = true,
                events = {"casino", "derelict"}, fights = {{"Slate Warden", "Poison Slave"}, {"Brass Volley", "Garbax Col"}}}},
            {{kind = "boss", name = "Rift Gate", mini = 4, art = 12, y = 32, threat = 3, fights = {{"boss"}}}},
        },
    }, {
        name = "Broken Crown", icon = 2, hull = 1.7, load = 0.81,
        intro = "BROKEN CROWN\nHere was the capital. Now its ring of towers floats in pieces.\nThe last chief calls itself king.",
        outro = "The king is dead. The last gate opens by itself.",
        columns = {
            {{kind = "port", name = "Old Gate", mini = 3, art = 7, y = 32, threat = 0}},
            {{kind = "signal", name = "Ruins", mini = 6, art = 3, y = 24, threat = 3, trader = true,
                events = {"monument", "scrapyard"}, fights = {{"Acid Tanker", "Rust Raider"}, {"Slate Warden", "Cobalt Dart"}}},
             {kind = "fight", name = "Royal Way", mini = 3, art = 5, y = 40, threat = 3, trader = true,
                fights = {{"Brass Volley", "Slate Warden"}, {"Ember Siege", "Ion Frigate"}}}},
            {{kind = "fight", name = "Garrison", mini = 1, art = 0, y = 19, threat = 3, trader = true,
                fights = {{"Slate Warden", "Slate Warden", "Rust Raider"}, {"Acid Tanker", "Brass Volley"}}},
             {kind = "signal", name = "Vault", mini = 3, art = 7, y = 32, threat = 3, trader = true,
                events = {"derelict", "customs"}, fights = {{"Ion Frigate", "Slate Warden"}, {"Ember Siege", "Poison Slave"}}},
             {kind = "signal", name = "Refuge", mini = 7, art = 8, y = 45, threat = 2, trader = true,
                events = {"distress", "stowaway"}, fights = {{"Garbax Col", "Garbax Col", "Garbax Col"}, {"Brass Volley", "Rust Raider"}}}},
            {{kind = "boss", name = "Throne", mini = 3, art = 5, y = 32, threat = 3, fights = {{"boss"}}}},
        },
    }, {
        name = "Last Light", icon = 2, hull = 1.85, load = 0.78, final = true,
        intro = "LAST LIGHT\nBehind this star is home. Everything the pirates have left is in front of it.\nNo more gates. Win.",
        outro = "The last giant breaks in two, and behind it there is a small blue light. Home.",
        columns = {
            {{kind = "port", name = "Last Dock", mini = 5, art = 8, y = 32, threat = 0}},
            {{kind = "fight", name = "Vanguard", mini = 1, art = 5, y = 19, threat = 3, trader = true,
                fights = {{"Brass Volley", "Ion Frigate"}, {"Cobalt Dart", "Ember Siege"}}},
             {kind = "signal", name = "Requiem", mini = 6, art = 4, y = 32, threat = 3, trader = true,
                events = {"monument", "hermit"}, fights = {{"Slate Warden", "Slate Warden"}, {"Acid Tanker", "Cobalt Dart"}}},
             {kind = "signal", name = "Last Bet", mini = 3, art = 7, y = 45, threat = 2, trader = true,
                events = {"casino", "storm"}, fights = {{"Poison Slave", "Brass Volley"}}}},
            {{kind = "fight", name = "Blockade", mini = 6, art = 1, y = 24, threat = 3, trader = true,
                fights = {{"Slate Warden", "Ion Frigate", "Rust Raider"}, {"Brass Volley", "Ember Siege", "Rust Raider"}}},
             {kind = "signal", name = "Dawn", mini = 3, art = 6, y = 40, threat = 3, trader = true,
                events = {"distress", "derelict"}, fights = {{"Acid Tanker", "Slate Warden"}, {"Cobalt Dart", "Cobalt Dart", "Garbax Col"}}}},
            {{kind = "boss", name = "Home Gate", mini = 5, art = 8, y = 32, threat = 3, fights = {{"boss"}}}},
        },
    },
}

-- EVENTS. options: text, and outcomes with weight. effect: hull, credits, energy (reactor points),
-- noFight, extra (enemy that joins), ammo (extra ammo at the start of the fight), tech (points),
-- item ("weapon" or "system": one at random, to the hold).
BD.EVENTS = {
    scrapyard = {
        text = "A field of wrecks. Some still have cargo inside, and something moves between them.",
        options = {
            {text = "Search the wrecks", outcomes = {
                {weight = 5, text = "Good cargo! But you wake up its owner.", credits = 60},
                {weight = 3, text = "A wreck explodes next to you. There is cargo in the rest.", credits = 50, hull = -2},
                {weight = 2, text = "Weapons still loaded. Yours now.", credits = 20, ammo = 2},
            }},
            {text = "Go around in silence", outcomes = {
                {weight = 6, text = "Nobody saw you. You cross in peace.", noFight = true},
                {weight = 4, text = "A pirate was waiting on the way out."},
            }},
        },
    },
    convoy = {
        text = "An old freighter is stuck in the debris. Its captain waves a light at you.",
        options = {
            {text = "Tow it out", outcomes = {
                {weight = 6, text = "The captain pays well. The noise brings a pirate.", credits = 70},
                {weight = 4, text = "It has spare parts, and nobody heard you.", hull = 4, credits = 20, noFight = true},
            }},
            {text = "Take its cargo", outcomes = {
                {weight = 5, text = "Easy money. Its escort does not agree.", credits = 90, extra = "Rust Raider"},
                {weight = 5, text = "It was empty. And its escort is here."},
            }},
        },
    },
    relay = {
        text = "A frozen radio station. It still has power, and a pirate badge on the door.",
        options = {
            {text = "Take its battery", outcomes = {
                {weight = 5, text = "It fits in your reactor! The alarm goes off.", energy = 1},
                {weight = 5, text = "The battery is dead. The alarm is not.", credits = 25},
            }},
            {text = "Send a false order", outcomes = {
                {weight = 6, text = "The patrol leaves. They even forget a crate.", credits = 25, noFight = true},
                {weight = 4, text = "Wrong password. They come to ask you.", ammo = 1},
            }},
        },
    },
    stowaway = {
        text = "Something knocks inside your hull. Tap, tap, tap. It is not the engine.",
        options = {
            {text = "Open the hatch", outcomes = {
                {weight = 6, text = "A lost mechanic. She repairs what she can and gets off.", hull = 5},
                {weight = 4, text = "Space rats! They ate the wires.", hull = -2},
            }},
            {text = "Turn the heat up", outcomes = {
                {weight = 5, text = "Silence. It left a bag of coins behind.", credits = 35},
                {weight = 5, text = "The smoke gives you away.", extra = "Rust Raider"},
            }},
        },
    },
    distress = {
        text = "\"Help... reactor down...\" The signal comes from the dark side of the machine world.",
        options = {
            {text = "Answer the call", outcomes = {
                {weight = 6, text = "It was true. The crew fixes your hull, and warns you: pirates come.", hull = 6},
                {weight = 4, text = "It was a trap! They have company.", extra = "Rust Raider", credits = 40},
            }},
            {text = "Shoot first", outcomes = {
                {weight = 1, text = "The pirates come out of hiding. You are ready.", ammo = 1},
            }},
        },
    },
    factory = {
        text = "The machines of this world still work. They build parts for a war that ended.",
        options = {
            {text = "Ask for an upgrade", outcomes = {
                {weight = 5, text = "They plug a new cell in your reactor. Pirates saw the light.", energy = 1},
                {weight = 5, text = "They take you for a spare part.", hull = -3, credits = 50},
            }},
            {text = "Ask for ammo", outcomes = {
                {weight = 1, text = "They fill your racks. You will need them.", ammo = 2},
            }},
        },
    },
    derelict = {
        text = "A dead warship drifts in silence. Its cargo bay is still closed.",
        options = {
            {text = "Cut the bay open", outcomes = {
                {weight = 6, text = "A gun, in its box. Somebody heard the noise.", item = "weapon"},
                {weight = 4, text = "It was mined! You only save some scrap.", hull = -4, credits = 40},
            }},
            {text = "Take its computer", outcomes = {
                {weight = 5, text = "Your crew learns from it all night.", tech = 1},
                {weight = 5, text = "It sends an old alarm.", credits = 25},
            }},
        },
    },
    hermit = {
        text = "An old engineer lives alone on this moon, and wants to talk to somebody.",
        options = {
            {text = "Listen to the lesson", outcomes = {
                {weight = 7, text = "It is long, and it is good.", tech = 1},
                {weight = 3, text = "It was just a way to keep you here.", extra = "Rust Raider", tech = 1},
            }},
            {text = "Ask for a repair", outcomes = {
                {weight = 1, text = "Old hands, good work.", hull = 5},
            }},
        },
    },
    customs = {
        text = "A customs ship of a nation that no longer exists orders you to stop.",
        options = {
            {text = "Pay the toll", outcomes = {
                {weight = 7, text = "They stamp a paper and let you go.", credits = -45, noFight = true},
                {weight = 3, text = "They take the money and call their friends.", credits = -30},
            }},
            {text = "Break the seal", outcomes = {
                {weight = 5, text = "You keep what they had seized.", item = "system"},
                {weight = 5, text = "They fire first.", hull = -3, credits = 60},
            }},
        },
    },
    storm = {
        text = "An ion storm covers the planet. Something shines inside.",
        options = {
            {text = "Fly into the storm", outcomes = {
                {weight = 5, text = "It was a probe, with its system still working.", item = "system"},
                {weight = 5, text = "Lightning. A lot of it.", hull = -4, credits = 50},
            }},
            {text = "Charge the guns with it", outcomes = {
                {weight = 1, text = "The coils sing. The pirates hear them.", ammo = 2},
            }},
        },
    },
    casino = {
        text = "A floating casino. The house always wins, says the sign.",
        options = {
            {text = "Bet 60 credits", outcomes = {
                {weight = 5, text = "You win! Somebody is a bad loser.", credits = 90},
                {weight = 5, text = "The house wins. The sign was right.", credits = -60},
            }},
            {text = "Look for work", outcomes = {
                {weight = 6, text = "You throw out a pirate. The pirate waits outside.", credits = 45},
                {weight = 4, text = "A quiet night, and a free dinner.", credits = 15, hull = 2, noFight = true},
            }},
        },
    },
    monument = {
        text = "A monument to the crews of the last war. Names, thousands of names.",
        options = {
            {text = "Stop and read", outcomes = {
                {weight = 6, text = "Your crew works better after that.", tech = 1},
                {weight = 4, text = "One of the names is yours. You do not stay.", noFight = true},
            }},
            {text = "Take the metal", outcomes = {
                {weight = 6, text = "It pays well. The guards of the place come.", credits = 80, extra = "Rust Raider"},
                {weight = 4, text = "Under the plate there was a gun.", item = "weapon", extra = "Rust Raider"},
            }},
        },
    },
}

---------------------------------------------------------------------------
-- RUN AND SHOP

BD.RUN = {
    CREDITS = 130, CREDITS_MAX = 9999,
    TIME_BONUS = 60, TIME_POINTS = 5,       -- a fight under 60 s gives 5 points per second left
    HULL_POINTS = 20,                       -- per hull point at the end of the trip
    CREDIT_POINTS = 1,
    CARGO = 8,                              -- places in the hold
    TECH_FIGHT = 1, TECH_BOSS = 2,          -- tech points of each fight
    JUMP_REPAIR = 6,                        -- hull points repaired in the jump to the next star
}

BD.SHOP = {
    REPAIR = 5, REPAIR_PRICE = 20,
    ENERGY_PRICE = 90, ENERGY_STEP = 60,    -- each extra reactor point costs more
    WEAPONS = 4, SYSTEMS = 2,               -- how many of each are for sale
    CHEAP = 100,                            -- the first weapon never costs more than this
    SELL = 0.5,                             -- part of the price a trader pays
}

---------------------------------------------------------------------------
-- SOUND: name = {sample, volume}. Music by situation.

BD.MUSIC = {calm = {"theme.mp3", 45}, battle = {"gameTheme.mp3", 45}}

BD.SFX = {
    move = {"SfxMove.wav", 35}, ok = {"SfxOk.wav", 45}, denied = {"SfxDenied.wav", 45},
    powerOn = {"SfxPowerOn.wav", 45}, powerOff = {"SfxPowerOff.wav", 45}, ready = {"SfxReady.wav", 35},
    bullet = {"SfxShot.wav", 50}, neutron = {"SfxNeutron.wav", 50}, laser = {"SfxLaser.wav", 50},
    rocket = {"SfxRocket.wav", 55}, debris = {"SfxDebris.wav", 50}, shock = {"SfxShock.wav", 50},
    seeker = {"SfxSeeker.wav", 45}, siphon = {"SfxSiphon.wav", 50}, magma = {"SfxMagma.wav", 55},
    rail = {"SfxRail.wav", 55}, ion = {"SfxIon.wav", 50}, cluster = {"SfxCluster.wav", 55},
    acid = {"SfxAcid.wav", 45}, plasma = {"SfxPlasma.wav", 50}, sun = {"SfxSun.wav", 70},
    charge = {"SfxCharge.wav", 60}, jam = {"SfxJam.wav", 45}, cloak = {"SfxCloak.wav", 45},
    burn = {"SfxBurn.wav", 40}, flak = {"SfxFlak.wav", 50},
    hit = {"explosionHit.mp3", 60}, hurt = {"laserHit.mp3", 70}, destroyed = {"destroyed.mp3", 80},
    shield = {"SfxShield.wav", 45}, miss = {"SfxMiss.wav", 30}, broken = {"SfxBroken.wav", 60},
    repaired = {"SfxRepaired.wav", 45}, alarm = {"SfxAlarm.wav", 40}, coin = {"SfxCoin.wav", 45},
    win = {"winner.mp3", 70}, intro = {"intro.mp3", 70},
}

BD.HINTS = {
    power = "A S D: turn weapons on",
    noEnergy = "No energy: turn one off",
    wait = "Loading ammo...",
    fire = "Q W E: fire. Hold Z: all",
    aim = "Arrows: change target",
    system = "G: turn your system on",
}

return BD
