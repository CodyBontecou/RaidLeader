-- ==========================================================================
-- RaidLeader Data Pack: Gruul's Lair
-- ==========================================================================
-- This file is completely decoupled from the addon engine.
-- It populates the global RaidLeader_Data table with encounter definitions
-- conforming to the RaidLeader data schema (see README.md).
--
-- Ability data and strategy sourced from Wowhead TBC Classic guides:
--   https://www.wowhead.com/tbc/guide/high-king-maulgar-gruuls-lair-strategy-burning-crusade-classic
--   https://www.wowhead.com/tbc/guide/gruul-dragonkiller-gruuls-lair-strategy-burning-crusade-classic
-- ==========================================================================

RaidLeader_Data = RaidLeader_Data or {}

RaidLeader_Data["GruulsLair"] = {
    name = "Gruul's Lair",
    order = 1,

    bosses = {
        -- ==================================================================
        -- BOSS 1: High King Maulgar (Council Fight)
        -- ==================================================================
        {
            id = "highking_maulgar",
            name = "High King Maulgar",

            -- Wowhead recommended kill order:
            -- Blindeye first (heals all ogres), Olm second (Death Coil chaos),
            -- Krosh third (ranged DPS handle him, melee skip due to Blast Wave),
            -- Kiggler fourth, Maulgar last.
            killOrder = {
                "Blindeye the Seer",
                "Olm the Summoner",
                "Krosh Firehand",
                "Kiggler the Crazed",
                "Maulgar",
            },

            assignments = {
                tanks = {
                    -- HIGH KING MAULGAR: Warrior MT + OT
                    -- MT positions against a wall (prevents Mighty Blow knockback
                    -- and keeps Arcing Smash aimed at the wall). OT ready to taunt
                    -- after Phase 2 Charges.
                    {
                        target   = "Maulgar",
                        role     = "TANK",
                        count    = 2,
                        labels   = { "MT", "OT" },
                        notes    = "MT positions with back against a wall, boss facing wall. Prevents Mighty Blow knockback and keeps Arcing Smash (frontal cone) away from raid. OT ready to Taunt after Phase 2 Charges. Save defensive CDs for Phase 2 (Flurry).",
                    },
                    -- KROSH FIREHAND: Mage tank
                    -- Spellsteal Spell Shield every 30s. Stay at max range.
                    -- Spell Shield reduces magic damage taken by 75%.
                    {
                        target   = "Krosh Firehand",
                        role     = "TANK",
                        class    = "MAGE",
                        count    = 1,
                        labels   = { "Mage Tank" },
                        notes    = "Mage tank — must Spellsteal Spell Shield (75% magic damage reduction, 30s duration) every cooldown. Stay at max range to avoid Blast Wave (15yd AoE fire). Greater Fireball hits highest threat. DO NOT let anyone dispel the stolen shield.",
                    },
                    -- BLINDEYE THE SEER: Offtank (warrior/paladin/druid)
                    -- Pop threat CDs on pull so DPS can burn fast.
                    {
                        target   = "Blindeye the Seer",
                        role     = "TANK",
                        count    = 1,
                        labels   = { "Tank" },
                        notes    = "Any plate tank. Pop threat cooldowns on pull — Blindeye must die first and DPS will go hard. Interrupt his Heal casts. When he shields (Greater PW:Shield), he becomes uninterruptible — DPS must break the shield, then use a blanket silence to stop Prayer of Mending (10s cast, heals to full).",
                    },
                    -- OLM THE SUMMONER: Warlock tank
                    -- Warlock uses Enslave Demon on the Wild Fel Stalker to taunt
                    -- Olm and self-cleanse Dark Decay stacks.
                    {
                        target   = "Olm the Summoner",
                        role     = "TANK",
                        class    = "WARLOCK",
                        count    = 1,
                        labels   = { "Lock Tank" },
                        notes    = "Warlock tank — use Enslave Demon (Subjugate Demon) on Wild Fel Stalker when summoned. Enslaved pet abilities: Wild Bite (high-threat attack to hold Olm) and Determination (removes Dark Decay stacks from the pet). Death Coil fears random nearby players. Alt: Banish/Fear the Felhunter if no enslave.",
                    },
                    -- KIGGLER THE CRAZED: Moonkin Druid tank (immune to Polymorph)
                    -- Alt: two ranged (hunters/mages) trading aggro when polymorphed.
                    {
                        target   = "Kiggler the Crazed",
                        role     = "TANK",
                        class    = "DRUID",
                        count    = 1,
                        labels   = { "Boomkin Tank" },
                        notes    = "Moonkin Druid preferred — immune to Greater Polymorph while in Moonkin Form. Kiggler casts Arcane Shock (interrupts casting for 5s on highest threat), Arcane Explosion (knockback + threat wipe), Lightning Bolt, and Greater Polymorph (undispellable, targets highest threat). Alt: two Hunters or Mages trading aggro (Polymorph forces 2nd-on-threat to tank).",
                    },
                },

                healers = {
                    {
                        assignedTo = "Maulgar tanks",
                        count      = 2,
                        notes      = "Both Maulgar tanks take heavy damage, especially in Phase 2 (Flurry). Paladin preferred for consistent single-target throughput. Pre-HoT before Phase 2 transition.",
                    },
                    {
                        assignedTo = "Mage tank (Krosh)",
                        count      = 1,
                        notes      = "Keep mage topped at all times. If Spell Shield falls off or is dispelled, Greater Fireball will likely one-shot. Coordinate with mage on Spellsteal timing.",
                    },
                    {
                        assignedTo = "Blindeye tank",
                        count      = 1,
                        notes      = "Moderate tank damage. Blindeye is killed first so this healer transitions to raid heal quickly.",
                    },
                    {
                        assignedTo = "Olm/Kiggler tanks",
                        count      = 1,
                        notes      = "Split attention between Warlock on Olm and Boomkin on Kiggler. Olm's Death Coil can hit the healer — stay at range.",
                    },
                    {
                        assignedTo = "Raid healing",
                        count      = "remaining",
                        notes      = "AoE healing for Whirlwind splash, Death Coil incidentals, and Phase 2 Charge/Whirlwind combos. Consider early Bloodlust/Heroism to burn Blindeye fast.",
                    },
                },

                interrupts = {
                    -- Blindeye: break PW:Shield then blanket silence Prayer of Mending.
                    -- Also interrupt Heal and Prayer of Healing.
                    {
                        target  = "Blindeye the Seer",
                        ability = "Prayer of Mending / Heal / Prayer of Healing",
                        class   = "any",
                        count   = 3,
                        notes   = "PRIORITY 1. Blindeye shields himself (Greater PW:Shield) making him uninterruptible — DPS must break the shield ASAP. Then use blanket silences to stop Prayer of Mending (10s cast, full heal). Also interrupt Heal (small self-heal) and Prayer of Healing (AoE heals all ogres). Blanket silences: Warrior Intercept, Priest Silence, Hunter Silencing Shot/Intimidation, Improved Shield Bash, Improved Kick, Improved Counterspell.",
                    },
                    {
                        target  = "Kiggler the Crazed",
                        ability = "Lightning Bolt",
                        class   = "any",
                        count   = 2,
                        notes   = "Interrupt Lightning Bolt to reduce damage on the Moonkin tank. Kiggler also casts Arcane Shock (auto-interrupts the tank's casts) — cannot be interrupted, just be aware.",
                    },
                },
            },

            mechanics = {
                -- Council Phase
                {
                    role    = "ALL",
                    message = "COUNCIL PHASE: 5 bosses up simultaneously. This is the hardest part — once each tank has their target and DPS focuses correctly, the fight is straightforward.",
                },
                {
                    role    = "ALL",
                    message = "KILL ORDER: Blindeye > Olm > Krosh > Kiggler > Maulgar (last). Melee go Blindeye then Olm then Kiggler (skip Krosh — Blast Wave). Ranged go Blindeye then Krosh then Kiggler.",
                },
                {
                    role    = "ALL",
                    message = "BLINDEYE: When he casts Greater PW:Shield, he CANNOT be interrupted. Break the shield with DPS, then immediately blanket silence to stop Prayer of Mending (10s cast, full heal). Also interrupt Heal and Prayer of Healing (AoE heals all ogres).",
                },
                {
                    role    = "ALL",
                    message = "KROSH: DO NOT dispel the Mage tank's stolen Spell Shield — it is the mage's only survival mechanic (75% magic damage reduction).",
                },
                {
                    role    = "ALL",
                    message = "OLM: Death Coil fears a random nearby player for 3s + deals shadow damage. Warlock uses Enslaved Felhunter to tank Olm. Alt: Banish/Fear summoned Felhunters.",
                },
                {
                    role    = "ALL",
                    message = "KIGGLER: Greater Polymorph targets highest threat and is NOT dispellable. Moonkin Druid is immune. If no Boomkin, two ranged trade aggro (poly forces 2nd on threat to tank).",
                },
                {
                    role    = "ALL",
                    message = "KIGGLER: Arcane Explosion knocks back nearby players and WIPES THREAT. Ranged tanks/kiters must be prepared to rebuild aggro.",
                },
                {
                    role    = "ALL",
                    message = "Hunters use Misdirection to help non-traditional tanks (Mage, Warlock, Boomkin) establish initial threat on pull.",
                },
                -- Maulgar Phase 1
                {
                    role    = "MDPS",
                    message = "MELEE: Move OUT when Maulgar casts Whirlwind (AoE damage around him, slows his movement). Return when it ends.",
                },
                {
                    role    = "TANK",
                    message = "MAULGAR MT: Position with your back against a wall, boss facing the wall. Prevents Mighty Blow knockback and aims Arcing Smash (frontal cone cleave) into the wall.",
                },
                {
                    role    = "ALL",
                    message = "Do NOT stand in front of Maulgar — Arcing Smash is a frontal cone cleave.",
                },
                -- Maulgar Phase 2 (50% HP)
                {
                    role    = "ALL",
                    message = "PHASE 2 (50% HP): Maulgar gains Flurry — permanently increased damage and attack speed for the rest of the fight. Tanks use defensive CDs, DPS use offensive CDs to burn fast.",
                },
                {
                    role    = "ALL",
                    message = "PHASE 2: Maulgar gains Charge (random target, stun + physical damage) and Intimidating Roar (stun target + fear nearby). After a Charge, tanks must IMMEDIATELY Taunt and drag boss out of the raid — Whirlwind + Charge combo can wipe melee.",
                },
                {
                    role    = "MDPS",
                    message = "ROGUES: Can use Evasion to stay on boss during Whirlwind, but it can still kill you. Be careful.",
                },
            },

            raidWarnings = {
                "KILL ORDER: Blindeye > Olm > Krosh > Kiggler > Maulgar (last)",
                "Mage tank on Krosh — DO NOT dispel Spell Shield!",
                "Break Blindeye's PW:Shield then SILENCE Prayer of Mending!",
                "Melee OUT during Maulgar Whirlwind — DO NOT stand in front (Arcing Smash)",
                "Phase 2 at 50%: Flurry + Charge + Intimidating Roar — save CDs!",
                "Tanks: Taunt Maulgar IMMEDIATELY after Phase 2 Charges",
            },
        },

        -- ==================================================================
        -- BOSS 2: Gruul the Dragonkiller
        -- ==================================================================
        {
            id = "gruul",
            name = "Gruul the Dragonkiller",
            killOrder = { "Gruul the Dragonkiller" },

            assignments = {
                tanks = {
                    -- MT holds primary threat. OT must be #2 on threat to soak
                    -- Hurtful Strike (hits 2nd highest threat in melee range).
                    -- Melee DPS must NOT pass OT on threat or they get one-shot.
                    {
                        target   = "Gruul",
                        role     = "TANK",
                        count    = 2,
                        labels   = { "MT", "OT" },
                        notes    = "MT holds #1 threat. OT MUST be #2 on threat in melee range — Hurtful Strike (12350-13650 damage) hits the second-highest threat player in melee range. If any melee DPS passes the OT on threat, they will be one-shot. Give tanks ample time to build threat before DPS starts. Both tanks spread apart to avoid Shattering each other.",
                    },
                },

                healers = {
                    {
                        assignedTo = "Main tank",
                        count      = 2,
                        notes      = "Gruul's Growth increases his damage by 15% every 30s (stacks to 30). Tank damage escalates dramatically. Pre-HoT before Reverberation (4s raid-wide silence). Save mana — fight lasts 5-10 minutes.",
                    },
                    {
                        assignedTo = "Offtank (Hurtful Strike)",
                        count      = 1,
                        notes      = "Hurtful Strike hits 12350-13650. Keep OT near full at all times. OT also takes Shatter damage. Pre-HoT before Reverberation silence.",
                    },
                    {
                        assignedTo = "Raid healing",
                        count      = "remaining",
                        notes      = "Entire raid takes heavy damage throughout. Burst heal after every Shatter. Keep everyone topped before Reverberation (4s silence — you CANNOT heal). Use mana pots early and often. Druids save Innervate for healers later in the fight.",
                    },
                },

                interrupts = {},
            },

            mechanics = {
                -- Core mechanic sequence: Ground Slam → Gronn Lord's Grasp → Stoned → Shatter
                {
                    role    = "ALL",
                    message = "CORE MECHANIC: Ground Slam knocks everyone back and applies Gronn Lord's Grasp (20% movement slow per stack, stacks to 5). After 5 stacks → Stoned (stunned). Then Gruul casts Shatter — deals massive Physical damage amplified by proximity within 18 YARDS.",
                },
                {
                    role    = "ALL",
                    message = "AFTER GROUND SLAM: You have a few seconds before you're fully slowed and Stoned. IMMEDIATELY spread to at least 18 yards from ALL other players. You will be gradually slowed to a stop — position yourself BEFORE you can't move.",
                },
                {
                    role    = "ALL",
                    message = "SHATTER: Damage is based on proximity to other Stoned players within 18 yards. The further apart you are, the less damage. Being clumped = raid wipe.",
                },
                {
                    role    = "ALL",
                    message = "MOVEMENT DEBUFF REMOVAL: Rogues can Cloak of Shadows, Druids can Shapeshift, Paladins can Divine Shield to remove Gronn Lord's Grasp slow. WARNING: This does NOT prevent Shatter damage — you must still be spread.",
                },
                {
                    role    = "ALL",
                    message = "CAVE IN: Falling rocks animation on the ground — deals Physical damage for 5 seconds in the area. Move out immediately. Can happen near melee — may force temporary DPS downtime.",
                },
                {
                    role    = "ALL",
                    message = "REVERBERATION: 4-second raid-wide SILENCE. Healers cannot cast during this. Pre-HoT/Shield tanks before it goes out. Very dangerous if raid is low HP when it hits.",
                },
                {
                    role    = "ALL",
                    message = "GROWTH: Gruul buffs himself every 30s — +15% damage, +10% size, stacks to 30. This is a soft enrage. At 16-20 stacks he begins one-shotting Hurtful Strike targets and will overwhelm tank healing. DPS MUST use offensive CDs early and often.",
                },
                {
                    role    = "MDPS",
                    message = "MELEE: Stay at maximum melee range, spread in a circle around boss. DO NOT pass the Hurtful Strike OT on threat or you WILL be one-shot. Use offensive CDs early — fight lasts 5+ min so you can get two rounds.",
                },
                {
                    role    = "RDPS",
                    message = "RANGED: Spread around the room edges at max range. You CAN pass OT on threat safely (Hurtful Strike only hits melee range), BUT if Ground Slam knocks you toward the boss, you could die.",
                },
                {
                    role    = "TANK",
                    message = "TANKS: Give ample time to build threat before DPS starts. Both tanks stay spread apart. After Shatter, collapse back to boss immediately. Save defensive CDs for high Growth stacks and for when healers are silenced by Reverberation.",
                },
                {
                    role    = "HEAL",
                    message = "HEALERS: This is a 5-10 minute fight — mana conservation is critical. Use mana potions early and often. Pre-HoT tanks before every Reverberation (4s silence). Burst heal raid after every Shatter. Druids save Innervate for healers in later phases. Damage escalates with every Growth stack.",
                },
            },

            raidWarnings = {
                "SPREAD 18+ YARDS after Ground Slam — Shatter kills clumped players!",
                "OT must be #2 THREAT in melee — Hurtful Strike one-shots DPS!",
                "Melee: do NOT pass OT on threat!",
                "REVERBERATION: 4s silence — pre-HoT tanks!",
                "Move out of Cave In immediately!",
                "DPS RACE: Growth stacks = soft enrage. Use CDs early and often!",
            },
        },
    },

    -- ======================================================================
    -- TRASH MOBS
    -- ======================================================================
    trash = {
        {
            name = "Gronn-Priest",
            mechanics = {
                {
                    role    = "ALL",
                    message = "GRONN-PRIEST: Interrupt Heal immediately — assign 2 interrupters per priest. Heals for ~50% HP if it goes off.",
                },
                {
                    role    = "TANK",
                    message = "GRONN-PRIEST: Face away from raid — has a frontal cleave ability.",
                },
                {
                    role    = "HEAL",
                    message = "GRONN-PRIEST: Moderate tank damage. Watch for Psychic Scream — stay at range or have Fear Ward ready.",
                },
            },
        },
        {
            name = "Lair Brute",
            mechanics = {
                {
                    role    = "TANK",
                    message = "LAIR BRUTE: Single tank each brute. Charge stuns on pull — be ready. Mortal Strike debuff reduces healing by 50%.",
                },
                {
                    role    = "MDPS",
                    message = "LAIR BRUTE: Cleave hits nearby players — do not stand in front. Melee from behind only.",
                },
                {
                    role    = "HEAL",
                    message = "LAIR BRUTE: Mortal Strike reduces healing on the tank by 50%. Compensate with extra throughput. Watch for Charge stun on pull.",
                },
            },
        },
        {
            name = "Wild Fel Stalker",
            mechanics = {
                {
                    role    = "ALL",
                    message = "WILD FEL STALKER: Can be Banished or Enslaved by a Warlock. Enslaved pet provides Wild Bite (damage + high threat) and Determination (self-cleanse). If tanked, they deal shadow damage — kill quickly.",
                },
                {
                    role    = "TANK",
                    message = "WILD FEL STALKER: If not banished/enslaved, tank and burn. Shadow damage aura — magic resistance helps.",
                },
            },
        },
        {
            name = "Gronn-Worshipper",
            mechanics = {
                {
                    role    = "ALL",
                    message = "GRONN-WORSHIPPER: Packs of 3-4. AoE carefully — they hit hard. Kill one at a time if undergeared.",
                },
                {
                    role    = "TANK",
                    message = "GRONN-WORSHIPPER: Can be AoE tanked but they hit moderately hard. Use cooldowns on large pulls.",
                },
            },
        },
        {
            name = "Ogre Mage (Pre-Maulgar Trash)",
            mechanics = {
                {
                    role    = "ALL",
                    message = "OGRE MAGE: Casts Blast Wave (AoE fire) and Fireball. Interrupt Fireball. Melee spread to avoid chained Blast Wave damage.",
                },
                {
                    role    = "TANK",
                    message = "OGRE MAGE: Caster mob — line-of-sight pull to group up. Pull to the side of the hallway.",
                },
            },
        },
        {
            name = "Chamber Pre-Gruul Trash",
            mechanics = {
                {
                    role    = "ALL",
                    message = "PRE-GRUUL TRASH: Large ogre packs in Gruul's chamber. CC what you can (Sheep, Trap, Banish). Follow skull/X kill order.",
                },
                {
                    role    = "TANK",
                    message = "PRE-GRUUL TRASH: Pull carefully — packs can chain-aggro. LoS pull around corners to group casters.",
                },
                {
                    role    = "HEAL",
                    message = "PRE-GRUUL TRASH: Multiple mobs hitting the tank — spike damage on pull. Be ready with fast heals.",
                },
            },
        },
    },
}
