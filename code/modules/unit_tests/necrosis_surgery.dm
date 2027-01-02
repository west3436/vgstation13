/datum/unit_test/necrosis_surgery
	abstract_type = /datum/unit_test/necrosis_surgery

/// A patient whose left arm is dead, and cut open far enough for the medicine to be applied.
/datum/unit_test/necrosis_surgery/proc/make_patient()
	var/mob/living/carbon/human/patient = allocate(/mob/living/carbon/human)
	var/datum/organ/external/arm = patient.get_organ(LIMB_LEFT_ARM)
	arm.status |= ORGAN_DEAD
	arm.open = 3
	return patient

/datum/unit_test/necrosis_surgery/proc/make_container(container_type, list/contents, dose, reagtemp = T0C+20)
	var/obj/item/weapon/reagent_containers/container = allocate(container_type)
	container.reagents.clear_reagents()
	for(var/id in contents)
		container.reagents.add_reagent(id, contents[id], reagtemp = reagtemp)
	container.amount_per_transfer_from_this = dose
	container.update_icon()
	return container

/datum/unit_test/necrosis_surgery/proc/is_dead(mob/living/carbon/human/patient)
	var/datum/organ/external/arm = patient.get_organ(LIMB_LEFT_ARM)
	return !!(arm.status & ORGAN_DEAD)

/// Runs one outcome of the step with each kind of container, and checks what it did to the limb, the patient and the container.
/datum/unit_test/necrosis_surgery/proc/check_outcome(succeeds)
	// Each is container type, contents, dose.
	var/list/cases = list(
		"a full dropper" = list(/obj/item/weapon/reagent_containers/dropper, list(PERIDAXON = 5), 5),
		"a dropper set to less than it holds" = list(/obj/item/weapon/reagent_containers/dropper, list(PERIDAXON = 5), 2),
		"a mixed dropper" = list(/obj/item/weapon/reagent_containers/dropper, list(PERIDAXON = 2, WATER = 2), 5),
		"a bottle with one dose" = list(/obj/item/weapon/reagent_containers/glass/bottle, list(PERIDAXON = 10), 10),
		"a bottle with three doses" = list(/obj/item/weapon/reagent_containers/glass/bottle, list(PERIDAXON = 30), 10),
		"a mixed beaker with one dose" = list(/obj/item/weapon/reagent_containers/glass/beaker, list(PERIDAXON = 5, WATER = 5), 10),
		"a mixed beaker with two doses" = list(/obj/item/weapon/reagent_containers/glass/beaker, list(PERIDAXON = 10, WATER = 10), 10),
		"a container without peridaxon" = list(/obj/item/weapon/reagent_containers/glass/beaker, list(WATER = 20), 10),
		"an empty dropper" = list(/obj/item/weapon/reagent_containers/dropper, list(), 5),
		"an empty bottle" = list(/obj/item/weapon/reagent_containers/glass/bottle, list(), 10),
		)
	var/datum/surgery_step/treat_necrosis/step = allocate(/datum/surgery_step/treat_necrosis)
	for(var/name in cases)
		var/list/case = cases[name]
		var/list/contents = case[2]
		var/mob/living/carbon/human/patient = make_patient()
		var/mob/living/carbon/human/surgeon = allocate(/mob/living/carbon/human)
		var/obj/item/weapon/reagent_containers/container = make_container(case[1], contents, case[3])
		var/total = container.reagents.total_volume
		var/applied = min(total, case[3])

		if(succeeds)
			step.end_step(surgeon, patient, LIMB_LEFT_ARM, container)
		else
			step.fail_step(surgeon, patient, LIMB_LEFT_ARM, container)

		var/should_cure = succeeds && contents[PERIDAXON]
		TEST_ASSERT_EQUAL(is_dead(patient), !should_cure, "[name] left the limb in the wrong state")
		TEST_ASSERT_EQUAL(container.reagents.total_volume, total - applied, "[name] has the wrong amount left")
		for(var/id in contents)
			TEST_ASSERT_EQUAL(patient.reagents.get_reagent_amount(id), applied * contents[id] / total, "[name] gave the patient the wrong amount of [id]")
		if(istype(container, /obj/item/weapon/reagent_containers/dropper))
			TEST_ASSERT_EQUAL(container.icon_state, "dropper[container.reagents.total_volume ? 1 : 0]", "[name] has the wrong sprite")

/datum/unit_test/necrosis_surgery/success/start()
	check_outcome(TRUE)

/datum/unit_test/necrosis_surgery/failure/start()
	check_outcome(FALSE)

/// The dose must react with the patient even when it is all the container held. A scalding one hurts.
/datum/unit_test/necrosis_surgery/last_dose_reacts/start()
	var/datum/surgery_step/treat_necrosis/step = allocate(/datum/surgery_step/treat_necrosis)
	for(var/succeeds in list(TRUE, FALSE))
		var/mob/living/carbon/human/patient = make_patient()
		var/mob/living/carbon/human/surgeon = allocate(/mob/living/carbon/human)
		var/obj/item/weapon/reagent_containers/dropper = make_container(/obj/item/weapon/reagent_containers/dropper, list(PERIDAXON = 5), 5, T0C + 200)
		var/pain_before = patient.halloss
		if(succeeds)
			step.end_step(surgeon, patient, LIMB_LEFT_ARM, dropper)
		else
			step.fail_step(surgeon, patient, LIMB_LEFT_ARM, dropper)
		TEST_ASSERT(patient.halloss > pain_before, "a scalding dose did not hurt the patient when the step [succeeds ? "succeeded" : "failed"]")

/// Clicking the patient with a container must start the step, but only when the limb is ready for it.
/datum/unit_test/necrosis_surgery/click/start()
	allocate(/obj/machinery/optable)
	var/mob/living/carbon/human/patient = make_patient()
	patient.Paralyse(100)
	patient.lying = TRUE
	var/mob/living/carbon/human/surgeon = allocate(/mob/living/carbon/human)
	surgeon.zone_sel = allocate(/obj/abstract/screen/zone_sel)
	surgeon.zone_sel.selecting = LIMB_LEFT_ARM
	surgeon.a_intent = I_HELP
	var/datum/organ/external/arm = patient.get_organ(LIMB_LEFT_ARM)

	var/obj/item/weapon/reagent_containers/dropper = make_container(/obj/item/weapon/reagent_containers/dropper, list(PERIDAXON = 5), 5)
	surgeon.put_in_active_hand(dropper)
	arm.open = 2
	TEST_ASSERT(!dropper.preattack(patient, surgeon, TRUE), "the step started before the dead tissue was cut away")
	arm.open = 3
	TEST_ASSERT(!dropper.preattack(patient, surgeon, FALSE), "the step started from a distance")
	surgeon.a_intent = I_HURT
	TEST_ASSERT(!dropper.preattack(patient, surgeon, TRUE), "the step started on harm intent")
	surgeon.a_intent = I_HELP
	surgeon.zone_sel.selecting = LIMB_RIGHT_ARM
	TEST_ASSERT(!dropper.preattack(patient, surgeon, TRUE), "the step started on a healthy limb")
	surgeon.zone_sel.selecting = LIMB_LEFT_ARM

	var/obj/item/weapon/reagent_containers/glass/bottle/closed = make_container(/obj/item/weapon/reagent_containers/glass/bottle, list(PERIDAXON = 10), 10)
	closed.flags &= ~OPENCONTAINER
	TEST_ASSERT(!closed.preattack(patient, surgeon, TRUE), "the step started with a closed bottle")
	TEST_ASSERT_EQUAL(dropper.reagents.total_volume, 5, "a refused step used up medicine")

	// The dropper never fails the step. With a duration this short, do_mob() doesn't wait.
	var/datum/surgery_step/treat_necrosis/step = locate() in surgery_steps
	var/old_duration = step.duration
	step.duration = 1
	var/handled = dropper.preattack(patient, surgeon, TRUE)
	step.duration = old_duration
	TEST_ASSERT(handled, "clicking the patient with a dropper did not start the step")
	TEST_ASSERT(!is_dead(patient), "clicking the patient with a dropper did not cure the limb")
	TEST_ASSERT(dropper.reagents.is_empty(), "the dropper was not used up")
