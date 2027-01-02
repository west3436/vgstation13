//Projectile hits used to redraw the whole mob. These check that the cheaper updates still show the damage.
/datum/unit_test/projectile_damage_icons
	abstract_type = /datum/unit_test/projectile_damage_icons

/mob/living/carbon/human/body_redraw_counter
	var/body_redraws = 0

/mob/living/carbon/human/body_redraw_counter/update_body(update_icons = TRUE)
	body_redraws++
	return ..()

//How many limbs the human's damage overlay shows wounds on
/datum/unit_test/projectile_damage_icons/proc/wounds_drawn(mob/living/carbon/human/H)
	var/mutable_appearance/damage_overlay = H.overlays_standing[DAMAGE_LAYER]
	return damage_overlay ? damage_overlay.overlays.len : 0

/datum/unit_test/projectile_damage_icons/human_hit/start()
	for(var/zone in list(LIMB_CHEST, LIMB_HEAD, LIMB_LEFT_ARM))
		var/mob/living/carbon/human/body_redraw_counter/victim = allocate(/mob/living/carbon/human/body_redraw_counter)
		TEST_ASSERT_EQUAL(wounds_drawn(victim), 0, "The victim was drawn with wounds before the hit.")
		victim.body_redraws = 0
		var/obj/item/projectile/bullet/shot = allocate(/obj/item/projectile/bullet)
		shot.damage = 10
		victim.bullet_act(shot, zone)
		TEST_ASSERT(victim.getBruteLoss() > 0, "The shot to the [zone] did no damage.")
		TEST_ASSERT_EQUAL(wounds_drawn(victim), 1, "The shot to the [zone] isn't drawn as one wound.")
		TEST_ASSERT_EQUAL(victim.body_redraws, 0, "The shot to the [zone] redrew the whole body.")

/datum/unit_test/projectile_damage_icons/every_limb/start()
	var/mob/living/carbon/human/victim = allocate(/mob/living/carbon/human)
	var/wounded_limbs = 0
	for(var/datum/organ/external/limb in victim.organs)
		victim.apply_damage(5, BRUTE, limb.name)
		wounded_limbs++
		TEST_ASSERT_EQUAL(wounds_drawn(victim), wounded_limbs, "The wound on the [limb.display_name] isn't drawn.")

//Damage that a limb can't take goes to the next one
/datum/unit_test/projectile_damage_icons/spread_damage/start()
	var/mob/living/carbon/human/victim = allocate(/mob/living/carbon/human)
	var/datum/organ/external/chest = victim.get_organ(LIMB_CHEST)
	chest.createwound(BRUISE, chest.max_damage * config.organ_health_multiplier)
	chest.update_damages()
	victim.UpdateDamageIcon()
	TEST_ASSERT_EQUAL(wounds_drawn(victim), 1, "The ruined chest isn't drawn as one wound.")
	var/old_limbs_can_break = config.limbs_can_break
	config.limbs_can_break = TRUE //Otherwise the chest takes any amount of damage
	victim.apply_damage(5, BRUTE, LIMB_CHEST)
	config.limbs_can_break = old_limbs_can_break
	TEST_ASSERT_EQUAL(wounds_drawn(victim), 2, "The wound on the limb that took the chest's damage isn't drawn.")

//Robotic limbs, because an organic one redraws the wounds itself when it next checks its healing
/datum/unit_test/projectile_damage_icons/severed_limb/start()
	var/mob/living/carbon/human/victim = allocate(/mob/living/carbon/human)
	var/datum/organ/external/hand = victim.get_organ(LIMB_LEFT_HAND)
	hand.robotize()
	victim.apply_damage(10, BRUTE, LIMB_LEFT_HAND)
	TEST_ASSERT_EQUAL(wounds_drawn(victim), 1, "The wounded hand isn't drawn as one wound.")
	hand.droplimb(1)
	TEST_ASSERT_EQUAL(wounds_drawn(victim), 0, "The severed hand's wound is still drawn on the victim.")

//A syndicate flare usually sets its victim on fire
/datum/unit_test/projectile_damage_icons/flare_fire/start()
	var/mob/living/carbon/human/victim = allocate(/mob/living/carbon/human)
	var/obj/item/projectile/flare/shot = allocate(/obj/item/projectile/flare)
	shot.shot_from = allocate(/obj/item/weapon/gun/projectile/flare/syndicate)
	for(var/i in 1 to 50)
		victim.apply_damage(0.1, BURN, LIMB_CHEST, used_weapon = shot)
		if(victim.on_fire)
			break
	TEST_ASSERT(victim.on_fire, "50 flares didn't set the victim on fire.")
	TEST_ASSERT_NOTNULL(victim.overlays_standing[FIRE_LAYER], "The flare's fire isn't drawn on the victim.")
	TEST_ASSERT_EQUAL(victim.luminosity, 4, "The flare inside the victim doesn't make them glow.")

/datum/unit_test/projectile_damage_icons/alien_husk/start()
	var/mob/living/carbon/alien/humanoid/drone/victim = allocate(/mob/living/carbon/alien/humanoid/drone)
	victim.death()
	TEST_ASSERT_EQUAL(victim.icon_state, "aliend_dead", "The dead alien isn't drawn as dead.")
	victim.apply_damage(130, BURN)
	TEST_ASSERT_EQUAL(victim.icon_state, "aliend_husked", "The burnt alien corpse isn't drawn as a husk.")

//Most mobs collapse before they die, so they are already lying down
/datum/unit_test/projectile_damage_icons/complex_death/start()
	var/mob/living/carbon/complex/martian/victim = allocate(/mob/living/carbon/complex/martian)
	victim.Paralyse(10)
	victim.update_canmove()
	TEST_ASSERT_EQUAL(victim.icon_state, victim.icon_state_lying, "The unconscious martian isn't drawn lying down.")
	victim.adjustBruteLoss(victim.maxHealth * 2)
	victim.handle_regular_status_updates()
	TEST_ASSERT(victim.isDead(), "The martian survived.")
	TEST_ASSERT_EQUAL(victim.icon_state, victim.icon_state_dead, "The martian that died lying down isn't drawn as dead.")
