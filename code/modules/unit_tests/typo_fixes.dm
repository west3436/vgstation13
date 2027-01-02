/// Behaviour broken by typos the compiler accepts, like "!x == y" and a spawn() with nothing indented under it.
/// tools/ci/check_typos.py keeps the typos themselves out.
/datum/unit_test/typo_fixes
	abstract_type = /datum/unit_test/typo_fixes

/datum/unit_test/typo_fixes/strict_reagent_type/start()
	var/obj/item/weapon/reagent_containers/glass/beaker/beaker = allocate(/obj/item/weapon/reagent_containers/glass/beaker)
	beaker.reagents.add_reagent(ROYALJELLY, 10)
	TEST_ASSERT(beaker.reagents.has_reagent_type(/datum/reagent/honey), "Royal jelly doesn't count as honey.")
	TEST_ASSERT(!beaker.reagents.has_reagent_type(/datum/reagent/honey, strict = TRUE), "Royal jelly counts as honey in a strict check.")
	TEST_ASSERT(beaker.reagents.has_reagent_type(/datum/reagent/honey/royal_jelly, strict = TRUE), "Royal jelly doesn't count as itself in a strict check.")

/datum/unit_test/typo_fixes/incubator_focus/start()
	var/obj/machinery/disease2/incubator/incubator = allocate(/obj/machinery/disease2/incubator)
	incubator.can_focus = TRUE
	incubator.effect_focus = 2
	var/obj/item/weapon/virusdish/dish = allocate(/obj/item/weapon/virusdish, incubator)
	dish.reagents.add_reagent(MUTAGEN, 1)
	dish.reagents.add_reagent(CREATINE, 1)
	var/datum/disease2/disease/disease = allocate(/datum/disease2/disease)
	for(var/stage in 1 to disease.max_stage)
		var/datum/disease2/effect/effect = new(disease)
		effect.stage = stage
		effect.multiplier = 2
		effect.max_multiplier = 5
		disease.effects += effect
	disease.incubate(dish)
	for(var/datum/disease2/effect/effect in disease.effects)
		if(effect.stage == incubator.effect_focus)
			TEST_ASSERT(effect.multiplier > 2, "The effect the incubator focuses on didn't get stronger.")
		else
			TEST_ASSERT_EQUAL(effect.multiplier, 2, "The effect of stage [effect.stage] changed while the incubator focuses on stage [incubator.effect_focus].")

/datum/unit_test/typo_fixes/unwelded_field_generator/start()
	var/obj/machinery/field_generator/generator = allocate(/obj/machinery/field_generator)
	generator.anchored = TRUE
	generator.active = 1
	generator.start_fields()
	TEST_ASSERT_EQUAL(generator.active, 0, "A field generator that isn't welded down started its fields.")

/datum/unit_test/typo_fixes/flat_floodlight/start()
	var/obj/machinery/floodlight/floodlight = allocate(/obj/machinery/floodlight)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	floodlight.cell.charge = floodlight.powercost - 1
	floodlight.attack_hand(user)
	TEST_ASSERT(!floodlight.on, "A floodlight without enough charge turned on.")
	floodlight.cell.charge = floodlight.cell.maxcharge
	floodlight.attack_hand(user)
	TEST_ASSERT(floodlight.on, "A charged floodlight didn't turn on.")

/// A power cut sets NOPOWER and nothing else, and its end clears that.
/datum/unit_test/typo_fixes/power_cut_flags/start()
	for(var/machine_type in list(/obj/machinery/flasher, /obj/machinery/sparker))
		var/obj/machinery/machine = allocate(machine_type)
		var/area/area = get_area(machine)
		var/area/unpowered = allocate(/area) // No APC
		unpowered.requires_power = TRUE
		unpowered.power_equip = FALSE
		machine.stat = 0
		var/turf/T = get_turf(machine)
		T.set_area(unpowered)
		machine.power_change()
		TEST_ASSERT_EQUAL(machine.stat, NOPOWER, "Wrong flags on \the [machine] without power.")
		T.set_area(area)
		machine.power_change()
		TEST_ASSERT_EQUAL(machine.stat, 0, "Wrong flags on \the [machine] once the power is back.")

/// A node cable connects the devices on its turf that are secured.
/datum/unit_test/typo_fixes/cable_connects_devices/start()
	var/turf/T = get_test_turf(4, 4)
	var/obj/machinery/shieldwallgen/secured = allocate(/obj/machinery/shieldwallgen, T)
	secured.anchored = TRUE
	var/obj/machinery/shieldwallgen/loose = allocate(/obj/machinery/shieldwallgen, T)
	var/obj/structure/cable/cable = allocate(/obj/structure/cable, T)
	cable.d1 = 0
	cable.d2 = NORTH
	cable.mergeConnectedNetworksOnTurf()
	TEST_ASSERT(cable.powernet, "The cable has no powernet, so this test proves nothing.")
	TEST_ASSERT_EQUAL(secured.power_connection.powernet, cable.powernet, "A cable laid under a secured device didn't connect it.")
	TEST_ASSERT(!loose.power_connection.powernet, "A cable laid under a loose device connected it.")

/// A closing airlock smashes a full window in its way, but no window on the edge of the tile.
/datum/unit_test/typo_fixes/airlock_smashes_window/start()
	var/turf/T = get_test_turf(4, 4)
	var/obj/machinery/door/airlock/airlock = allocate(/obj/machinery/door/airlock, T)
	var/obj/structure/window/edge = allocate(/obj/structure/window/reinforced, T)
	var/obj/structure/window/barricade/full/barricade = allocate(/obj/structure/window/barricade/full, T)
	var/obj/structure/window/full/window = allocate(/obj/structure/window/full, T)
	airlock.jammed = TRUE // So that the rest of close(), which sleeps, doesn't run
	airlock.close(TRUE)
	TEST_ASSERT(window.gcDestroyed, "An airlock closed on a full window without smashing it.")
	TEST_ASSERT(!edge.gcDestroyed, "An airlock smashed a window on the edge of its tile.")
	TEST_ASSERT(!barricade.gcDestroyed, "An airlock smashed a barricade, which keeps it from closing.")

/datum/unit_test/typo_fixes/shake/start()
	// Both shifts are random and can be 0, so shake a few
	var/list/shaken = list()
	for(var/i in 1 to 30)
		var/obj/item/weapon/pen/pen = allocate(/obj/item/weapon/pen)
		pen.pixel_x = 0
		pen.pixel_y = 0
		pen.shake(3, 3)
		if(pen.pixel_x)
			shaken["sideways"] = TRUE
		if(pen.pixel_y)
			shaken["up and down"] = TRUE
	for(var/direction in list("sideways", "up and down"))
		TEST_ASSERT(shaken[direction], "Something that shakes [direction] is put back at once, so nobody sees it.")

/datum/unit_test/typo_fixes/plasma_walls/start()
	var/turf/T = get_test_turf(4, 4)
	T.ChangeTurf(/turf/simulated/wall/mineral/plasma)
	T.ignite(1000)
	TEST_ASSERT(istype(T, /turf/simulated/floor), "A plasma wall didn't burn down.")
	TEST_ASSERT(locate(/obj/structure/girder) in T, "A plasma wall left no girder when it burned down.")
	T.ChangeTurf(/turf/simulated/wall/r_wall/mineral/plasma)
	T.ignite(1000)
	TEST_ASSERT_EQUAL(T.type, /turf/simulated/wall/r_wall/nocover, "A reinforced plasma wall was still there after setting off the walls around it.")

/// A slime person's limb melts when it comes off, so a borer inside has to be let out first.
/datum/unit_test/typo_fixes/borer_in_slime_limb/start()
	var/mob/living/carbon/human/slime/host = allocate(/mob/living/carbon/human/slime)
	var/mob/living/simple_animal/borer/borer = allocate(/mob/living/simple_animal/borer)
	TEST_ASSERT(borer.perform_infestation(host, LIMB_LEFT_ARM), "The borer couldn't infest the slime person's arm.")
	var/datum/organ/external/arm = host.get_organ(LIMB_LEFT_ARM)
	arm.droplimb(1)
	TEST_ASSERT(!borer.gcDestroyed, "The borer melted with the limb it was in.")
	TEST_ASSERT(isturf(borer.loc), "The borer wasn't let out of the limb.")
	TEST_ASSERT_NULL(borer.host, "The borer is still attached to the slime person.")

/// A prosthetic that comes off a slime person can't hold a borer, and is destroyed like their other limbs.
/datum/unit_test/typo_fixes/slime_prosthetics/start()
	for(var/procname in list("robotize", "peggify"))
		var/mob/living/carbon/human/slime/host = allocate(/mob/living/carbon/human/slime)
		var/datum/organ/external/arm = host.get_organ(LIMB_LEFT_ARM)
		call(arm, procname)()
		var/obj/item/dropped = arm.droplimb(1)
		TEST_ASSERT(dropped, "A slime person's arm after [procname]() dropped nothing.")
		TEST_ASSERT(dropped.gcDestroyed, "\The [dropped] was left behind when it came off a slime person.")
