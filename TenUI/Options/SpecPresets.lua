local _, ns = ...

-- Quick Setup presets per specialization ID, read from Cooldown Manager layouts.
-- Trinkets, racials and items are left out on purpose (TenUI has its own Trinkets row).
-- Quick Setup adds only the spells the character knows, so talent choices filter each list.
-- hidePrimary: the spec's primary bar is Mana that it never spends; Quick Setup offers to hide it.
ns.SpecPresets = {
    -- Death Knight
    [250] = { -- Blood
        essential = { 195182, 206930, 50842, 43265, 439843, 1263569, 1263824, 49028 }, -- Marrowrend, Heart Strike, Blood Boil, Death and Decay, Reaper's Mark, Abomination Limb, Consumption, Dancing Rune Weapon
        defensive = { 55233, 48792, 48707, 49039, 48743, 51052 }, -- Vampiric Blood, Icebound Fortitude, Anti-Magic Shell, Lichborne, Death Pact, Anti-Magic Zone
        utility = { 48265, 56222, 49576, 108199, 195292, 212552, 203173, 77606, 61999 }, -- Death's Advance, Dark Command, Death Grip, Gorefiend's Grasp, Death's Caress, Wraith Walk, Death Chain, Dark Simulacrum, Raise Ally
        buffs = { 195181, 81256, 55233, 48792, 48707, 49039, 48265, 114556 }, -- Bone Shield, Dancing Rune Weapon, Vampiric Blood, Icebound Fortitude, Anti-Magic Shell, Lichborne, Death's Advance, Purgatory
    },
    [251] = { -- Frost
        essential = { 49020, 207230, 49143, 194913, 49184, 47568, 51271, 439843, 1249658, 279302 }, -- Obliterate, Frostscythe, Frost Strike, Glacial Advance, Howling Blast, Empower Rune Weapon, Pillar of Frost, Reaper's Mark, Breath of Sindragosa, Frostwyrm's Fury
        defensive = { 48707, 48792, 51052, 48743, 49039 }, -- Anti-Magic Shell, Icebound Fortitude, Anti-Magic Zone, Death Pact, Lichborne
        utility = { 49576, 48265, 212552, 61999 }, -- Death Grip, Death's Advance, Wraith Walk, Raise Ally
        buffs = { 59057, 51128, 377098, 1249658, 51271, 48265, 48792, 48707 }, -- Rime, Killing Machine, Bonegrinder, Breath of Sindragosa, Pillar of Frost, Death's Advance, Icebound Fortitude, Anti-Magic Shell
    },
    [252] = { -- Unholy
        essential = { 85948, 55090, 343294, 1247378, 43265, 1233448, 42650 }, -- Festering Strike, Scourge Strike, Soul Reaper, Putrefy, Death and Decay, Dark Transformation, Army of the Dead
        defensive = { 48743, 48792, 51052, 49039, 48707 }, -- Death Pact, Icebound Fortitude, Anti-Magic Zone, Lichborne, Anti-Magic Shell
        utility = { 49576, 48265, 212552, 210128, 46584, 47481, 61999 }, -- Death Grip, Death's Advance, Wraith Walk, Zombify, Raise Dead, Gnaw, Raise Ally
        buffs = { 49530, 1233448, 455397, 48707, 48792 }, -- Sudden Doom, Dark Transformation, Festering Scythe, Anti-Magic Shell, Icebound Fortitude
    },

    -- Demon Hunter
    [577] = { -- Havoc
        essential = { 162794, 188499, 258920, 198013, 258860, 370965, 191427, 232893 }, -- Chaos Strike, Blade Dance, Immolation Aura, Eye Beam, Essence Break, The Hunt, Metamorphosis, Felblade
        defensive = { 198589, 196718 }, -- Blur, Darkness
        utility = { 195072, 198793, 204157, 278326, 206803, 205604, 217832, 185245 }, -- Fel Rush, Vengeful Retreat, Throw Glaive, Consume Magic, Rain from Above, Reverse Magic, Imprison, Torment
        buffs = { 258920, 388108, 206476, 258860, 198589 }, -- Immolation Aura, Initiative, Exergy, Essence Break, Blur
    },
    [581] = { -- Vengeance
        essential = { 263642, 258920, 247454, 228477, 204596, 232893, 203720, 390163, 207407, 212084 }, -- Fracture, Immolation Aura, Spirit Bomb, Soul Cleave, Sigil of Flame, Felblade, Demon Spikes, Sigil of Spite, Soul Carver, Fel Devastation
        defensive = { 204021, 187827, 196718 }, -- Fiery Brand, Metamorphosis, Darkness
        utility = { 204157, 189110, 198793, 185245, 206803, 205630, 217832, 278326 }, -- Throw Glaive, Infernal Strike, Vengeful Retreat, Torment, Rain from Above, Illidan's Grasp, Imprison, Consume Magic
        buffs = { 203720, 258920, 204021, 187827 }, -- Demon Spikes, Immolation Aura, Fiery Brand, Metamorphosis
    },
    [1480] = { -- Devourer
        essential = { 1226019, 1241937, 473728, 1217605, 1246167, 1245412 }, -- Reap, Soul Immolation, Void Ray, Void Metamorphosis, The Hunt, Voidblade
        defensive = { 198589, 196718 }, -- Blur, Darkness
        utility = { 1234796, 204157, 217832, 278326 }, -- Shift, Throw Glaive, Imprison, Consume Magic
        buffs = { 1238488, 1227619, 1241937, 198589 }, -- Moment of Craving, Shattered Souls, Soul Immolation, Blur
    },

    -- Druid
    [102] = { -- Balance
        hidePrimary = true,
        essential = { 194223, 391528, 1261867, 8921, 93402, 190984, 194153, 78674, 191034, 274281, 202770, 205636, 88747 }, -- Celestial Alignment (Incarnation), Convoke the Spirits, Heart of the Wild, Moonfire, Sunfire, Wrath, Starfire, Starsurge, Starfall, New Moon, Fury of Elune, Force of Nature, Wild Mushroom
        defensive = { 22812, 22842 }, -- Barkskin, Frenzied Regeneration
        utility = { 102401, 106898, 29166, 209749, 1850, 2782, 2908, 20484 }, -- Wild Charge, Stampeding Roar, Innervate, Faerie Swarm, Dash, Remove Corruption, Soothe, Rebirth
        buffs = { 8921, 93402, 202345, 450356, 1261867, 377842, 22842 }, -- Moonfire, Sunfire, Starlord, Touch the Cosmos, Heart of the Wild, Ursine Vigor, Frenzied Regeneration
    },
    [103] = { -- Feral
        essential = { 22568, 1244258, 285381, 5217, 106951, 391528, 1261867 }, -- Ferocious Bite, Chomp, Primal Wrath, Tiger's Fury, Berserk (Incarnation), Convoke the Spirits, Heart of the Wild
        defensive = { 22812, 61336, 22842 }, -- Barkskin, Survival Instincts, Frenzied Regeneration
        utility = { 22570, 5215, 6795, 33786, 2637, 102401, 106898, 29166, 1850, 2782, 2908 }, -- Maim, Prowl, Growl, Cyclone, Hibernate, Wild Charge, Stampeding Roar, Innervate, Dash, Remove Corruption, Soothe
        buffs = { 16864, 405189, 5217, 106951, 22812, 61336, 1261867, 377842, 22842 }, -- Omen of Clarity, Overflowing Power, Tiger's Fury, Berserk, Barkskin, Survival Instincts, Heart of the Wild, Ursine Vigor, Frenzied Regeneration
    },
    [104] = { -- Guardian
        essential = { 33917, 77758, 8921, 6807, 204066, 1253799, 50334, 391528, 155835, 1261867 }, -- Mangle, Thrash, Moonfire, Maul, Lunar Beam, Sundering Roar, Berserk (Incarnation), Convoke the Spirits, Bristling Fur, Heart of the Wild
        defensive = { 22842, 22812, 61336 }, -- Frenzied Regeneration, Barkskin, Survival Instincts
        utility = { 6795, 102401, 106898, 1850, 202226, 201664, 354654, 202246, 329042, 29166, 2908, 2782 }, -- Growl, Wild Charge, Stampeding Roar, Dash, Entangling Claws, Demoralizing Roar, Grove Protection, Overrun, Emerald Slumber, Innervate, Soothe, Remove Corruption
        buffs = { 203964, 204066, 117679, 61336, 22812, 22842, 1261867 }, -- Galactic Guardian, Lunar Beam, Incarnation, Survival Instincts, Barkskin, Frenzied Regeneration, Heart of the Wild
    },
    [105] = { -- Restoration
        essential = { 18562, 48438, 132158, 391528, 33891, 740 }, -- Swiftmend, Wild Growth, Nature's Swiftness, Convoke the Spirits, Incarnation: Tree of Life, Tranquility
        defensive = { 102342, 22812, 22842 }, -- Ironbark, Barkskin, Frenzied Regeneration
        utility = { 88423, 29166, 1850, 106898, 102401, 99, 5211, 132469, 102359, 102793 }, -- Nature's Cure, Innervate, Dash, Stampeding Roar, Wild Charge, Incapacitating Roar, Mighty Bash, Typhoon, Mass Entanglement, Ursol's Vortex
        buffs = { 1227806, 16864, 158478, 22812, 22842 }, -- Lifebloom, Omen of Clarity, Soul of the Forest, Barkskin, Frenzied Regeneration
    },

    -- Evoker
    [1467] = { -- Devastation
        hidePrimary = true,
        essential = { 361469, 357208, 359073, 357210, 370553, 375087 }, -- Living Flame, Fire Breath, Eternity Surge, Deep Breath, Tip the Scales, Dragonrage
        defensive = { 363916, 374227 }, -- Obsidian Scales, Zephyr
        utility = { 358267, 374251, 406732, 374968, 358385, 372048, 370665, 383005, 378441, 390386, 355913, 365585, 360995, 364342 }, -- Hover, Cauterizing Flame, Spatial Paradox, Time Spiral, Landslide, Oppressing Roar, Rescue, Chrono Loop, Time Stop, Fury of the Aspects, Emerald Blossom, Expunge, Verdant Embrace, Blessing of the Bronze
        buffs = { 369299, 358267, 363916, 375087 }, -- Essence Burst, Hover, Obsidian Scales, Dragonrage
    },
    [1468] = { -- Preservation
        essential = { 366155, 373861, 355936, 360995, 357208, 370553, 370537, 359816, 363534 }, -- Reversion, Temporal Anomaly, Dream Breath, Verdant Embrace, Fire Breath, Tip the Scales, Stasis, Dream Flight, Rewind
        defensive = { 363916, 357170, 374227 }, -- Obsidian Scales, Time Dilation, Zephyr
        utility = { 360823, 374251, 374968, 406732, 370665, 358267, 357210, 368970, 357214, 358385, 372048 }, -- Naturalize, Cauterizing Flame, Time Spiral, Spatial Paradox, Rescue, Hover, Deep Breath, Tail Swipe, Wing Buffet, Landslide, Oppressing Roar
        buffs = { 369939, 369299, 363916, 358267 }, -- Leaping Flames, Essence Burst, Obsidian Scales, Hover
    },
    [1473] = { -- Augmentation
        hidePrimary = true,
        essential = { 395160, 409311, 395152, 396286, 357208, 370553, 403631 }, -- Eruption, Prescience, Ebon Might, Upheaval, Fire Breath, Tip the Scales, Breath of Eons
        defensive = { 363916, 374227 }, -- Obsidian Scales, Zephyr
        utility = { 358267, 374251, 406732, 374968, 372048, 370665, 360995, 378441, 383005, 360827, 355913, 365585, 408233, 358385, 390386 }, -- Hover, Cauterizing Flame, Spatial Paradox, Time Spiral, Oppressing Roar, Rescue, Verdant Embrace, Time Stop, Chrono Loop, Blistering Scales, Emerald Blossom, Expunge, Bestow Weyrnstone, Landslide, Fury of the Aspects
        buffs = {},
    },

    -- Hunter
    [253] = { -- Beast Mastery
        essential = { 193455, 217200, 34026, 466930, 1264359, 19574 }, -- Cobra Shot, Barbed Shot, Kill Command, Black Arrow, Wild Thrash, Bestial Wrath
        defensive = { 109304, 264735, 186265, 53480 }, -- Exhilaration, Survival of the Fittest, Aspect of the Turtle, Roar of Sacrifice
        utility = { 781, 186257, 5384, 34477, 199483, 19801, 187650, 187698, 356719, 195645, 136 }, -- Disengage, Aspect of the Cheetah, Feign Death, Misdirection, Camouflage, Tranquilizing Shot, Freezing Trap, Tar Trap, Chimaeral Sting, Wing Clip, Mend Pet
        buffs = { 264735, 186265 }, -- Survival of the Fittest, Aspect of the Turtle
    },
    [254] = { -- Marksmanship
        essential = { 19434, 257044, 53351, 212431, 260243, 288613 }, -- Aimed Shot, Rapid Fire, Kill Shot, Explosive Shot, Volley, Trueshot
        defensive = { 109304, 264735, 186265, 53480 }, -- Exhilaration, Survival of the Fittest, Aspect of the Turtle, Roar of Sacrifice
        utility = { 781, 186257, 5384, 34477, 19801, 466904, 356719, 199483, 187650, 195645, 187698 }, -- Disengage, Aspect of the Cheetah, Feign Death, Misdirection, Tranquilizing Shot, Harrier's Cry, Chimaeral Sting, Camouflage, Freezing Trap, Wing Clip, Tar Trap
        buffs = { 1219616, 260240, 257621, 264735 }, -- Spotter's Mark, Precise Shots, Trick Shots, Survival of the Fittest
    },
    [255] = { -- Survival
        essential = { 259489, 259495, 1261193, 1250646 }, -- Kill Command, Wildfire Bomb, Boomstick, Takedown
        defensive = { 109304, 264735, 186265, 53480 }, -- Exhilaration, Survival of the Fittest, Aspect of the Turtle, Roar of Sacrifice
        utility = { 186289, 190925, 781, 186257, 34477, 19801, 356719, 5384, 212640, 212638, 187650, 187698, 199483 }, -- Aspect of the Eagle, Harpoon, Disengage, Aspect of the Cheetah, Misdirection, Tranquilizing Shot, Chimaeral Sting, Feign Death, Mending Bandage, Tracker's Net, Freezing Trap, Tar Trap, Camouflage
        buffs = { 186289, 264735, 186265 }, -- Aspect of the Eagle, Survival of the Fittest, Aspect of the Turtle
    },

    -- Mage
    [62] = { -- Arcane
        essential = { 153626, 205025, 321507, 365350, 12051 }, -- Arcane Orb, Presence of Mind, Touch of the Magi, Arcane Surge, Evocation
        defensive = { 235450, 342245, 45438, 55342 }, -- Prismatic Barrier, Alter Time, Ice Block, Mirror Image
        utility = { 32375, 66, 414664, 80353, 475, 122, 120, 352278, 353128, 113724, 383121 }, -- Mass Dispel, Invisibility, Mass Invisibility, Time Warp, Remove Curse, Frost Nova, Cone of Cold, Ice Wall, Arcanosphere, Ring of Frost, Mass Polymorph
        buffs = { 79684, 384452, 55342, 342245, 45438 }, -- Clearcasting, Arcane Salvo, Mirror Image, Alter Time, Ice Block
    },
    [63] = { -- Fire
        hidePrimary = true,
        essential = { 108853, 2948, 153561, 190319 }, -- Fire Blast, Scorch, Meteor, Combustion
        defensive = { 235313, 342245, 45438, 55342 }, -- Blazing Barrier, Alter Time, Ice Block, Mirror Image
        utility = { 32375, 66, 414664, 80353, 475, 120, 122, 383121, 113724, 198100, 352278, 203286 }, -- Mass Dispel, Invisibility, Mass Invisibility, Time Warp, Remove Curse, Cone of Cold, Frost Nova, Mass Polymorph, Ring of Frost, Kleptomania, Ice Wall, Greater Pyroblast
        buffs = { 269650, 383810, 342245, 55342, 45438, 66, 457735 }, -- Pyroclasm, Fevered Incantation, Alter Time, Mirror Image, Ice Block, Invisibility, Heat Shimmer
    },
    [64] = { -- Frost
        hidePrimary = true,
        essential = { 116, 44614, 190356, 84714, 205021 }, -- Frostbolt, Flurry, Blizzard, Frozen Orb, Ray of Frost
        defensive = { 11426, 342245, 45438, 55342 }, -- Ice Barrier, Alter Time, Ice Block, Mirror Image
        utility = { 32375, 66, 414664, 80353, 475, 122, 120, 113724, 383121, 352278, 390612, 389794 }, -- Mass Dispel, Invisibility, Mass Invisibility, Time Warp, Remove Curse, Frost Nova, Cone of Cold, Ring of Frost, Mass Polymorph, Ice Wall, Frost Bomb, Snowdrift
        buffs = { 342245, 55342, 45438 }, -- Alter Time, Mirror Image, Ice Block
    },

    -- Monk
    [268] = { -- Brewmaster
        essential = { 121253, 205523, 115181, 322101, 123986, 325153, 119582, 1241059, 322507, 115399, 322109, 132578 }, -- Keg Smash, Blackout Kick, Breath of Fire, Expel Harm, Chi Burst, Exploding Keg, Purifying Brew, Celestial Infusion, Celestial Brew, Black Ox Brew, Touch of Death, Invoke Niuzao
        defensive = { 115203 }, -- Fortifying Brew
        utility = { 109132, 116841, 218164, 115546, 119996, 354540, 202335, 202162 }, -- Roll, Tiger's Lust, Detox, Provoke, Transcendence: Transfer, Nimble Brew, Double Barrel, Avert Harm
        buffs = { 1241059, 196736, 132578, 120954, 119582 }, -- Celestial Infusion, Blackout Combo, Invoke Niuzao, Fortifying Brew, Purifying Brew
    },
    [269] = { -- Windwalker
        essential = { 100784, 107428, 113656, 152175, 392983, 1249625, 123904, 322109, 443028 }, -- Blackout Kick, Rising Sun Kick, Fists of Fury, Whirling Dragon Punch, Strike of the Windlord, Zenith, Invoke Xuen, Touch of Death, Celestial Conduit
        defensive = { 122470, 115203 }, -- Touch of Karma, Fortifying Brew
        utility = { 109132, 101545, 116841, 218164, 115546, 119996, 233759 }, -- Roll, Flying Serpent Kick, Tiger's Lust, Detox, Provoke, Transcendence: Transfer, Grapple Weapon
        buffs = { 325202, 122470, 115203 }, -- Dance of Chi-Ji, Touch of Karma, Fortifying Brew
    },
    [270] = { -- Mistweaver
        essential = { 115151, 100784, 107428, 116680, 322118, 325197, 443028, 115310, 388615, 115294, 322109 }, -- Renewing Mist, Blackout Kick, Rising Sun Kick, Thunder Focus Tea, Invoke Yu'lon, Invoke Chi-Ji, Celestial Conduit, Revival, Restoral, Mana Tea, Touch of Death
        defensive = { 116849, 115203 }, -- Life Cocoon, Fortifying Brew
        utility = { 218164, 116841, 109132, 119381, 116844, 198898, 119996, 115078 }, -- Detox, Tiger's Lust, Roll, Leg Sweep, Ring of Peace, Song of Chi-Ji, Transcendence: Transfer, Paralysis
        buffs = { 438439, 116680, 115203, 388812, 325197 }, -- Dance of Chi-Ji, Thunder Focus Tea, Fortifying Brew, Vivacious Vivification, Invoke Chi-Ji
    },

    -- Paladin
    [65] = { -- Holy
        essential = { 20473, 20271, 53563, 375576, 114165, 31884 }, -- Holy Shock, Judgment, Beacon of Light, Divine Toll, Holy Prism, Avenging Wrath
        defensive = { 403876, 642, 633, 31821, 6940, 1022 }, -- Divine Protection, Divine Shield, Lay on Hands, Aura Mastery, Blessing of Sacrifice, Blessing of Protection
        utility = { 4987, 1044, 190784, 853, 115750, 10326 }, -- Cleanse, Blessing of Freedom, Divine Steed, Hammer of Justice, Blinding Light, Turn Evil
        buffs = { 53576, 223817, 403876, 642, 1022, 190784 }, -- Infusion of Light, Divine Purpose, Divine Protection, Divine Shield, Blessing of Protection, Divine Steed
    },
    [66] = { -- Protection
        hidePrimary = true,
        essential = { 31935, 53600, 20271, 432459, 375576, 31884 }, -- Avenger's Shield, Shield of the Righteous, Judgment, Holy Bulwark, Divine Toll, Avenging Wrath
        defensive = { 31850, 86659, 642, 633, 6940, 1022 }, -- Ardent Defender, Guardian of Ancient Kings, Divine Shield, Lay on Hands, Blessing of Sacrifice, Blessing of Protection
        utility = { 190784, 1044, 62124, 213644, 215652 }, -- Divine Steed, Blessing of Freedom, Hand of Reckoning, Cleanse Toxins, Shield of Virtue
        buffs = { 223817, 53600, 26573, 321136, 642, 31850, 190784 }, -- Divine Purpose, Shield of the Righteous, Consecration, Shining Light, Divine Shield, Ardent Defender, Divine Steed
    },
    [70] = { -- Retribution
        hidePrimary = true,
        essential = { 184575, 404542, 20271, 255937, 375576, 343527, 31884 }, -- Blade of Justice, Crusading Strikes, Judgment, Wake of Ashes, Divine Toll, Execution Sentence, Avenging Wrath
        defensive = { 633, 403876, 642, 6940, 1022, 204018 }, -- Lay on Hands, Divine Protection, Divine Shield, Blessing of Sacrifice, Blessing of Protection, Blessing of Spellwarding
        utility = { 190784, 1044, 213644, 10326, 210256, 391054 }, -- Divine Steed, Blessing of Freedom, Cleanse Toxins, Turn Evil, Blessing of Sanctuary, Intercession
        buffs = { 223817, 1306162, 403876, 642, 190784 }, -- Divine Purpose, Divine Arbiter, Divine Protection, Divine Shield, Divine Steed
    },

    -- Priest
    [256] = { -- Discipline
        essential = { 17, 47540, 8092, 194509, 32379, 472433, 421453, 10060, 375901 }, -- Power Word: Shield, Penance, Mind Blast, Power Word: Radiance, Shadow Word: Death, Evangelism, Ultimate Penitence, Power Infusion, Mindgames
        defensive = { 62618, 19236, 586, 33206 }, -- Power Word: Barrier, Desperate Prayer, Fade, Pain Suppression
        utility = { 527, 32375, 121536, 73325, 8122, 453 }, -- Purify, Mass Dispel, Angelic Feather, Leap of Faith, Psychic Scream, Mind Soothe
        buffs = { 589, 109186, 453783, 390972, 193063, 45243 }, -- Shadow Word: Pain, Surge of Light, Manifested Power, Twist of Fate, Protective Light, Focused Will
    },
    [257] = { -- Holy
        essential = { 33076, 2050, 34861, 32379, 289666, 120517, 200183, 64843, 10060 }, -- Prayer of Mending, Holy Word: Serenity, Holy Word: Sanctify, Shadow Word: Death, Greater Heal, Halo, Apotheosis, Divine Hymn, Power Infusion
        defensive = { 19236, 586, 47788 }, -- Desperate Prayer, Fade, Guardian Spirit
        utility = { 527, 32375, 121536, 88625, 8122, 453, 205364 }, -- Purify, Mass Dispel, Angelic Feather, Holy Word: Chastise, Psychic Scream, Mind Soothe, Dominate Mind
        buffs = { 109186, 390972, 200183, 19236 }, -- Surge of Light, Twist of Fate, Apotheosis, Desperate Prayer
    },
    [258] = { -- Shadow
        hidePrimary = true,
        essential = { 8092, 15407, 335467, 32379, 1227280, 263165, 120644, 375901, 228260, 10060 }, -- Mind Blast, Mind Flay, Shadow Word: Madness, Shadow Word: Death, Tentacle Slam, Void Torrent, Halo, Mindgames, Voidform, Power Infusion
        defensive = { 15286, 19236, 47585, 586, 17 }, -- Vampiric Embrace, Desperate Prayer, Dispersion, Fade, Power Word: Shield
        utility = { 32375, 211522, 73325, 453, 213634 }, -- Mass Dispel, Psyfiend, Leap of Faith, Mind Soothe, Purify Disease
        buffs = { 589, 34914, 335467 }, -- Shadow Word: Pain, Vampiric Touch, Shadow Word: Madness
    },

    -- Rogue
    [259] = { -- Assassination
        essential = { 703, 385627, 360194, 5938, 381623 }, -- Garrote, Kingsbane, Deathmark, Shiv, Thistle Tea
        defensive = { 185311, 1966, 31224, 5277 }, -- Crimson Vial, Feint, Cloak of Shadows, Evasion
        utility = { 1856, 36554, 2983, 57934, 269513, 1725, 114018, 1833 }, -- Vanish, Shadowstep, Sprint, Tricks of the Trade, Death from Above, Distract, Shroud of Concealment, Cheap Shot
        buffs = { 703, 1943, 421975, 385627, 1966, 31224 }, -- Garrote, Rupture, Caustic Spatter, Kingsbane, Feint, Cloak of Shadows
    },
    [260] = { -- Outlaw
        essential = { 13877, 315341, 271877, 51690, 13750, 1214909, 381989 }, -- Blade Flurry, Between the Eyes, Blade Rush, Killing Spree, Adrenaline Rush, Roll the Bones, Keep It Rolling
        defensive = { 185311, 1966, 5277, 31224 }, -- Crimson Vial, Feint, Evasion, Cloak of Shadows
        utility = { 1277933, 1856, 195457, 2983, 57934, 1776, 207777, 269513, 212182, 114018, 1833, 1725, 5938 }, -- Preparation, Vanish, Grappling Hook, Sprint, Tricks of the Trade, Gouge, Dismantle, Death from Above, Smoke Bomb, Shroud of Concealment, Cheap Shot, Distract, Shiv
        buffs = { 279876, 1214909, 31224, 1966 }, -- Opportunity, Roll the Bones, Cloak of Shadows, Feint
    },
    [261] = { -- Subtlety
        essential = { 185313, 280719, 426591, 121471, 381623 }, -- Shadow Dance, Secret Technique, Goremaw's Bite, Shadow Blades, Thistle Tea
        defensive = { 1966, 31224, 185311, 5277 }, -- Feint, Cloak of Shadows, Crimson Vial, Evasion
        utility = { 1856, 57934, 36554, 2983, 114018, 1725, 1833 }, -- Vanish, Tricks of the Trade, Shadowstep, Sprint, Shroud of Concealment, Distract, Cheap Shot
        buffs = { 196912, 375888, 343160, 385722, 1966, 5277, 31224 }, -- Shadow Techniques, Shadowy Insight, Premeditation, Silent Storm, Feint, Evasion, Cloak of Shadows
    },

    -- Shaman
    [262] = { -- Elemental
        hidePrimary = true,
        essential = { 51505, 117014, 132158, 191634, 114050 }, -- Lava Burst, Elemental Blast, Nature's Swiftness, Stormkeeper, Ascendance
        defensive = { 108271 }, -- Astral Shift
        utility = { 79206, 192063, 58875, 192077, 198103, 2484, 5394, 383013, 8143, 51886, 378773 }, -- Spiritwalker's Grace, Gust of Wind, Spirit Walk, Wind Rush Totem, Earth Elemental, Earthbind Totem, Healing Stream Totem, Poison Cleansing Totem, Tremor Totem, Cleanse Spirit, Greater Purge
        buffs = { 191634, 108271, 198103, 355630 }, -- Stormkeeper, Astral Shift, Earth Elemental, Windveil
    },
    [263] = { -- Enhancement
        hidePrimary = true,
        essential = { 17364, 60103, 187874, 117014, 197214, 444995, 384352 }, -- Stormstrike, Lava Lash, Crash Lightning, Elemental Blast, Sundering, Surging Totem, Doom Winds
        defensive = { 108271 }, -- Astral Shift
        utility = { 196884, 192063, 58875, 198103, 192077, 2484, 5394, 383013, 8143, 378773, 51886 }, -- Feral Lunge, Gust of Wind, Spirit Walk, Earth Elemental, Wind Rush Totem, Earthbind Totem, Healing Stream Totem, Poison Cleansing Totem, Tremor Totem, Greater Purge, Cleanse Spirit
        buffs = { 108271, 198103, 355630, 260878 }, -- Astral Shift, Earth Elemental, Windveil, Spirit Wolf
    },
    [264] = { -- Restoration
        essential = { 61295, 5394, 73685, 73920, 132158, 108280, 114052, 51505, 470411 }, -- Riptide, Healing Stream Totem, Unleash Life, Healing Rain, Nature's Swiftness, Healing Tide Totem, Ascendance, Lava Burst, Flame Shock
        defensive = { 98008, 108271 }, -- Spirit Link Totem, Astral Shift
        utility = { 77130, 198103, 383013, 8143, 192077, 79206, 58875, 192063 }, -- Purify Spirit, Earth Elemental, Poison Cleansing Totem, Tremor Totem, Wind Rush Totem, Spiritwalker's Grace, Spirit Walk, Gust of Wind
        buffs = { 51564, 73685, 5394, 108280, 73920, 98008, 79206, 108271 }, -- Tidal Waves, Unleash Life, Healing Stream Totem, Healing Tide Totem, Healing Rain, Spirit Link Totem, Spiritwalker's Grace, Astral Shift
    },

    -- Warlock
    [265] = { -- Affliction
        hidePrimary = true,
        essential = { 172, 980, 48181, 1259790, 1257052, 442726, 205180, 386951 }, -- Corruption, Agony, Haunt, Unstable Affliction, Dark Harvest, Malevolence, Summon Darkglare, Soul Swap
        defensive = { 104773, 108416 }, -- Unending Resolve, Dark Pact
        utility = { 48020, 20707, 6789, 1271748, 333889, 111771, 29893, 353753, 212295, 353294, 410598 }, -- Demonic Circle: Teleport, Soulstone, Mortal Coil, Blight of Weakness, Fel Domination, Demonic Gateway, Create Soulwell, Bonds of Fel, Nether Ward, Shadow Rift, Soul Rip
        buffs = { 1260269, 264571, 104773, 333889 }, -- Shard Instability, Nightfall, Unending Resolve, Fel Domination
    },
    [266] = { -- Demonology
        hidePrimary = true,
        essential = { 686, 105174, 104316, 196277, 264130, 265187, 1276672, 1276452, 1276467 }, -- Shadow Bolt, Hand of Gul'dan, Call Dreadstalkers, Implosion, Power Siphon, Summon Demonic Tyrant, Summon Doomguard, Grimoire: Imp Lord, Grimoire: Fel Ravager
        defensive = { 104773, 108416 }, -- Unending Resolve, Dark Pact
        utility = { 48020, 6789, 333889, 1271748, 1271802, 212295, 353753, 410598, 212459, 29893, 20707, 111771 }, -- Demonic Circle: Teleport, Mortal Coil, Fel Domination, Blight of Weakness, Blight of Tongues, Nether Ward, Bonds of Fel, Soul Rip, Call Fel Lord, Create Soulwell, Soulstone, Demonic Gateway
        buffs = { 264173, 104316, 104773, 333889, 265187 }, -- Demonic Core, Call Dreadstalkers, Unending Resolve, Fel Domination, Summon Demonic Tyrant
    },
    [267] = { -- Destruction
        hidePrimary = true,
        essential = { 157736, 17962, 17877, 196447, 152108, 80240, 6353, 442726, 1122 }, -- Immolate, Conflagrate, Shadowburn, Channel Demonfire, Cataclysm, Havoc, Soul Fire, Malevolence, Summon Infernal
        defensive = { 104773, 108416 }, -- Unending Resolve, Dark Pact
        utility = { 48020, 6789, 333889, 1271802, 212295, 353294, 410598, 353753, 29893, 20707, 111771 }, -- Demonic Circle: Teleport, Mortal Coil, Fel Domination, Blight of Tongues, Nether Ward, Shadow Rift, Soul Rip, Bonds of Fel, Create Soulwell, Soulstone, Demonic Gateway
        buffs = { 117828, 80240, 333889 }, -- Backdraft, Havoc, Fel Domination
    },

    -- Warrior
    [71] = { -- Arms
        essential = { 12294, 7384, 772, 845, 6343, 1464, 163201, 260708, 436358, 167105, 376079, 228920, 227847, 107574 }, -- Mortal Strike, Overpower, Rend, Cleave, Thunder Clap, Slam, Execute, Sweeping Strikes, Demolish, Colossus Smash, Champion's Spear, Ravager, Bladestorm, Avatar
        defensive = { 118038, 23920, 1277297, 97462 }, -- Die by the Sword, Spell Reflection, Ignore Pain, Rallying Cry
        utility = { 100, 6544, 384110, 355, 3411, 1244088, 236077, 236273, 64382, 18499 }, -- Charge, Heroic Leap, Wrecking Throw, Taunt, Intervene, Interpose, Disarm, Duel, Shattering Throw, Berserker Rage
        buffs = { 772, 167105, 227847, 118038, 23920, 386208 }, -- Rend, Colossus Smash, Bladestorm, Die by the Sword, Spell Reflection, Defensive Stance
    },
    [72] = { -- Fury
        essential = { 184367, 23881, 85288, 6343, 5308, 227847, 385059, 376079, 107574, 1719 }, -- Rampage, Bloodthirst, Raging Blow, Thunder Clap, Execute, Bladestorm, Odyn's Fury, Champion's Spear, Avatar, Recklessness
        defensive = { 184364, 23920, 97462 }, -- Enraged Regeneration, Spell Reflection, Rallying Cry
        utility = { 100, 6544, 18499, 3411, 1244088, 355, 236077, 199261, 64382, 384110 }, -- Charge, Heroic Leap, Berserker Rage, Intervene, Interpose, Taunt, Disarm, Death Wish, Shattering Throw, Wrecking Throw
        buffs = { 12950, 1719, 227847, 184364, 23920 }, -- Improved Whirlwind, Recklessness, Bladestorm, Enraged Regeneration, Spell Reflection
    },
    [73] = { -- Protection
        essential = { 23922, 6343, 6572, 5308, 2565, 107574, 228920, 376079, 436358, 385952 }, -- Shield Slam, Thunder Clap, Revenge, Execute, Shield Block, Avatar, Ravager, Champion's Spear, Demolish, Shield Charge
        defensive = { 871, 23920, 97462, 1160 }, -- Shield Wall, Spell Reflection, Rallying Cry, Demoralizing Shout
        utility = { 384110, 64382, 100, 6544, 236077, 213871, 355, 3411 }, -- Wrecking Throw, Shattering Throw, Charge, Heroic Leap, Disarm, Bodyguard, Taunt, Intervene
        buffs = { 386477, 107574, 1160, 871, 23920 }, -- Violent Outburst, Avatar, Demoralizing Shout, Shield Wall, Spell Reflection
    },
}
