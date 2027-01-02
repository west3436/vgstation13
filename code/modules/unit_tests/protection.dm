// What worn clothing protects against: fire, weapons, projectiles, bites and explosions.

/datum/unit_test/protection
	abstract_type = /datum/unit_test/protection

// An armored vest that only has the given armor.
/datum/unit_test/protection/proc/make_vest(list/vest_armor)
	var/obj/item/clothing/suit/armor/vest/vest = EASY_ALLOCATE()
	vest.armor = list(melee = 0, bullet = 0, laser = 0, energy = 0, bomb = 0, bio = 0, rad = 0)
	for(var/armor_type in vest_armor)
		vest.armor[armor_type] = vest_armor[armor_type]
	return vest

/datum/unit_test/protection/proc/aim(mob/living/carbon/human/attacker, zone)
	attacker.zone_sel = allocate(/obj/abstract/screen/zone_sel)
	attacker.zone_sel.selecting = zone

///////////////////////////////////////////////
// Fire
///////////////////////////////////////////////

/datum/unit_test/protection/fire
	abstract_type = /datum/unit_test/protection/fire

/datum/unit_test/protection/fire/proc/burn(mob/living/carbon/human/victim)
	return

// Heat-proof clothing keeps the body parts that it covers from burning, and no others.
/datum/unit_test/protection/fire/start()
	var/list/worn_by_case = list(
		"nothing" = list(),
		"a firefighter helmet" = list(slot_head),
		"a firesuit" = list(slot_wear_suit),
		"a firefighter helmet and a firesuit" = list(slot_head, slot_wear_suit),
	)
	for(var/worn in worn_by_case)
		var/list/slots = worn_by_case[worn]
		var/mob/living/carbon/human/victim = EASY_ALLOCATE()
		var/list/covered = list()
		if(slot_head in slots)
			var/obj/item/clothing/head/hardhat/red/helmet = EASY_ALLOCATE()
			victim.equip_to_slot(helmet, slot_head)
			covered += LIMB_HEAD
		if(slot_wear_suit in slots)
			var/obj/item/clothing/suit/fire/suit = EASY_ALLOCATE()
			victim.equip_to_slot(suit, slot_wear_suit)
			covered += list(LIMB_CHEST, LIMB_GROIN, LIMB_LEFT_LEG, LIMB_RIGHT_LEG, LIMB_LEFT_ARM, LIMB_RIGHT_ARM)
		burn(victim)
		for(var/zone in list(LIMB_HEAD, LIMB_CHEST, LIMB_GROIN, LIMB_LEFT_LEG, LIMB_RIGHT_LEG, LIMB_LEFT_ARM, LIMB_RIGHT_ARM))
			var/datum/organ/external/organ = victim.get_organ(zone)
			if((zone in covered) && organ.burn_dam)
				TEST_FAIL("Someone wearing [worn] burned their covered [organ.display_name].")
			if(!(zone in covered) && !organ.burn_dam)
				TEST_FAIL("Someone wearing [worn] did not burn their bare [organ.display_name].")

// Standing in a fire.
/datum/unit_test/protection/fire/in_a_fire/burn(mob/living/carbon/human/victim)
	victim.FireBurn(0, FLAME_TEMPERATURE_PLASTIC, ONE_ATMOSPHERE)

// Being on fire.
/datum/unit_test/protection/fire/on_fire/burn(mob/living/carbon/human/victim)
	victim.ignite()
	victim.handle_fire()

// Every level of heat damage is reached above its temperature, and not yet at exactly that temperature.
/datum/unit_test/protection/heat_damage_levels/start()
	var/mob/living/carbon/human/human = EASY_ALLOCATE()
	var/mob/living/carbon/monkey/monkey = EASY_ALLOCATE()
	check_levels(human, human.species)
	check_levels(monkey, all_species[monkey.greaterform])
	// Being on fire heats a body to exactly 100 degrees, where these species have their third level
	for(var/species_name in list("Diona", "Mushroom", "Slime"))
		human.species = all_species[species_name]
		TEST_ASSERT_EQUAL(human.get_body_temperature_damage(T0C + 100), HEAT_DAMAGE_LEVEL_2, "Heat damage to a burning [species_name].")

// The proc has the same name on humans and monkeys, but not on a common parent.
/datum/unit_test/protection/heat_damage_levels/proc/check_levels(mob/living/carbon/victim, datum/species/species)
	TEST_ASSERT_EQUAL(victim:get_body_temperature_damage(species.heat_level_1), 0, "Damage to [victim.type] at heat level 1.")
	TEST_ASSERT_EQUAL(victim:get_body_temperature_damage(species.heat_level_1 + 1), HEAT_DAMAGE_LEVEL_1, "Damage to [victim.type] above heat level 1.")
	TEST_ASSERT_EQUAL(victim:get_body_temperature_damage(species.heat_level_2), HEAT_DAMAGE_LEVEL_1, "Damage to [victim.type] at heat level 2.")
	TEST_ASSERT_EQUAL(victim:get_body_temperature_damage(species.heat_level_2 + 1), HEAT_DAMAGE_LEVEL_2, "Damage to [victim.type] above heat level 2.")
	TEST_ASSERT_EQUAL(victim:get_body_temperature_damage(species.heat_level_3), HEAT_DAMAGE_LEVEL_2, "Damage to [victim.type] at heat level 3.")
	TEST_ASSERT_EQUAL(victim:get_body_temperature_damage(species.heat_level_3 + 1), HEAT_DAMAGE_LEVEL_3, "Damage to [victim.type] above heat level 3.")

///////////////////////////////////////////////
// Armor
///////////////////////////////////////////////

// Armor shortens what a projectile does besides damage.
/datum/unit_test/protection/projectile_effects/start()
	var/mob/living/carbon/human/bare = EASY_ALLOCATE()
	var/mob/living/carbon/human/armored = EASY_ALLOCATE()
	armored.equip_to_slot(make_vest(list("energy" = 50)), slot_wear_suit)
	for(var/mob/living/carbon/human/victim in list(bare, armored))
		var/obj/item/projectile/energy/bolt/bolt = EASY_ALLOCATE()
		victim.bullet_act(bolt, LIMB_CHEST)
	TEST_ASSERT_EQUAL(bare.stunned, 10, "Stun from a bolt without armor.")
	TEST_ASSERT_EQUAL(bare.stuttering, 10, "Stutter from a bolt without armor.")
	TEST_ASSERT_EQUAL(armored.stunned, 5, "Stun from a bolt with 50% armor.")
	TEST_ASSERT_EQUAL(armored.knockdown, 5, "Knockdown from a bolt with 50% armor.")
	TEST_ASSERT_EQUAL(armored.stuttering, 5, "Stutter from a bolt with 50% armor.")

// Armor weakens a bite by its percentage, like other melee hits.
/datum/unit_test/protection/bites/start()
	// Without teeth, a bite always does 1 damage.
	TEST_ASSERT_EQUAL(bite_damage(0), 1, "A toothless bite through no armor.")
	TEST_ASSERT_EQUAL(bite_damage(50), 0.5, "A toothless bite through 50% armor.")
	TEST_ASSERT_EQUAL(bite_damage(100), 0, "A toothless bite through 100% armor.")
	TEST_ASSERT(bite_damage(0, TRUE) >= 1, "A bite did no damage to someone without armor.")
	TEST_ASSERT(bite_damage(50, TRUE) > 0, "A bite did no damage through 50% armor.")
	TEST_ASSERT_EQUAL(bite_damage(100, TRUE), 0, "A bite through 100% armor.")

/datum/unit_test/protection/bites/proc/bite_damage(melee_armor, teeth = FALSE)
	var/mob/living/carbon/human/biter = EASY_ALLOCATE()
	var/mob/living/carbon/human/victim = EASY_ALLOCATE()
	var/obj/item/clothing/suit/vest = make_vest(list("melee" = melee_armor))
	vest.body_parts_covered = FULL_BODY // A bite can land on a body part that wasn't aimed at
	victim.equip_to_slot(vest, slot_wear_suit)
	if(!teeth)
		var/datum/butchering_product/teeth/biter_teeth = locate() in biter.butchering_drops
		biter_teeth.amount = 0
	aim(biter, LIMB_CHEST)
	victim.bite_act(biter)
	return victim.getBruteLoss()

// A light explosion can knock out anyone who doesn't wear full bomb armor.
/datum/unit_test/protection/light_explosion/start()
	TEST_ASSERT(is_knocked_out(0), "30 light explosions never knocked out someone without bomb armor.")
	TEST_ASSERT(!is_knocked_out(100), "A light explosion knocked out someone with 100% bomb armor.")

/datum/unit_test/protection/light_explosion/proc/is_knocked_out(bomb_armor)
	var/mob/living/carbon/human/victim = EASY_ALLOCATE()
	victim.status_flags |= GODMODE // Stops the damage, not the knockout
	var/obj/item/clothing/suit/vest = make_vest(list("bomb" = bomb_armor))
	vest.body_parts_covered = FULL_BODY
	victim.equip_to_slot(vest, slot_wear_suit)
	for(var/i in 1 to 30)
		victim.ex_act(BLOB_ACT_WEAK)
		if(victim.paralysis)
			return TRUE
	return FALSE

// The plate in a plate carrier absorbs part of a melee hit.
/datum/unit_test/protection/plate_absorbs_melee/start()
	var/mob/living/carbon/human/victim = EASY_ALLOCATE()
	var/obj/item/clothing/suit/armor/plate_carrier/carrier = EASY_ALLOCATE()
	carrier.P = new /obj/item/weapon/armor_plate/bullet_resistant(carrier)
	victim.equip_to_slot(carrier, slot_wear_suit)
	aim(victim, LIMB_CHEST)
	var/obj/item/weapon/storage/toolbox/toolbox = EASY_ALLOCATE()
	toolbox.force = 10
	victim.attacked_by(toolbox, victim) // Hitting yourself never misses
	// 25 absorb against 10 force lets 10/25 of the hit through. Then comes the percentage armor.
	var/expected = 10 * (10 / 25) * (100 - victim.getarmor(LIMB_CHEST, "melee")) / 100
	var/damage = victim.getBruteLoss()
	if(abs(damage - expected) > 0.01)
		TEST_FAIL("A hit with 10 force did [damage] damage through an armor plate, expected [expected].")

// An armor plate has negative absorb against energy. That doesn't stop energy projectiles.
/datum/unit_test/protection/plate_lets_energy_through/start()
	var/mob/living/carbon/human/victim = EASY_ALLOCATE()
	var/obj/item/clothing/suit/armor/plate_carrier/carrier = EASY_ALLOCATE()
	carrier.P = new /obj/item/weapon/armor_plate(carrier)
	victim.equip_to_slot(carrier, slot_wear_suit)
	var/obj/item/projectile/energy/buster/shot = EASY_ALLOCATE()
	victim.bullet_act(shot, LIMB_CHEST)
	TEST_ASSERT(victim.getFireLoss() > 0, "An energy projectile did no damage through an armor plate.")

// Only the body part that was hit counts for absorbing a hit.
/datum/unit_test/protection/absorb_uses_hit_body_part/start()
	var/mob/living/carbon/human/victim = EASY_ALLOCATE()
	var/obj/item/clothing/suit/armor/vest/vest = make_vest()
	vest.armor_absorb = list(melee = 25, bullet = 0, laser = 0, energy = 0, bomb = 0, bio = 0, rad = 0)
	victim.equip_to_slot(vest, slot_wear_suit)
	for(var/i in 1 to 100)
		TEST_ASSERT_EQUAL(victim.getarmorabsorb(LIMB_CHEST, "melee"), 25, "Absorb of a covered chest.")
		TEST_ASSERT_EQUAL(victim.getarmorabsorb(LIMB_HEAD, "melee"), 0, "Absorb of a bare head.")

// A monkey's percentage armor isn't counted a second time as absorb.
/datum/unit_test/protection/monkey_armor_counts_once/start()
	var/mob/living/carbon/monkey/monkey = EASY_ALLOCATE()
	var/obj/item/clothing/head/helmet/helmet = EASY_ALLOCATE()
	monkey.hat = helmet
	helmet.forceMove(monkey)
	TEST_ASSERT(monkey.getarmor(LIMB_HEAD, "melee") > 10, "A helmet does not protect a monkey.")
	TEST_ASSERT_EQUAL(monkey.run_armor_absorb(LIMB_HEAD, "melee", 10), 10, "A hit of 10 on a monkey's helmet, which absorbs nothing.")
