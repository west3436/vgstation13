/datum/unit_test/flash_eyes
	abstract_type = /datum/unit_test/flash_eyes

// Makes a human whose eyes give this much protection. Thermal vision gives -2, which a flash always hurts.
/datum/unit_test/flash_eyes/proc/allocate_human(var/eyeprot)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	var/datum/organ/internal/eyes/eyes = H.internal_organs_by_name["eyes"]
	eyes.eyeprot = eyeprot
	TEST_ASSERT_EQUAL(H.eyecheck(), eyeprot, "the test human has the wrong eye protection")
	return H

/// A flash hurts unprotected eyes, unless it is only visual. Eye protection stops it.
/datum/unit_test/flash_eyes/damage/start()
	var/mob/living/carbon/human/H = allocate_human(-2)
	var/datum/organ/internal/eyes/eyes = H.internal_organs_by_name["eyes"]

	TEST_ASSERT(H.flash_eyes(visual = 1), "a visual flash did not report that it was seen")
	TEST_ASSERT_EQUAL(eyes.damage, 0, "a visual flash damaged the eyes")

	TEST_ASSERT(H.flash_eyes(), "a flash did not report that it was seen")
	TEST_ASSERT(eyes.damage >= 12 && eyes.damage <= 16, "a flash did [eyes.damage] damage to very sensitive eyes instead of 12 to 16")
	TEST_ASSERT(H.eye_blind > 0, "a flash did not blind badly hurt eyes for a moment")

	var/mob/living/carbon/human/protected = allocate_human(1)
	eyes = protected.internal_organs_by_name["eyes"]
	TEST_ASSERT(!protected.flash_eyes(), "a flash got through eye protection")
	TEST_ASSERT_NULL(protected.screens["flash"], "someone with eye protection was shown the flash")
	TEST_ASSERT_EQUAL(eyes.damage, 0, "a flash damaged protected eyes")

/// Nearsighted people see flashes and blind people don't.
/datum/unit_test/flash_eyes/disabilities/start()
	var/mob/living/carbon/human/nearsighted = allocate_human(0)
	nearsighted.disabilities |= NEARSIGHTED
	nearsighted.flash_eyes(visual = 1)
	TEST_ASSERT_NOTNULL(nearsighted.screens["flash"], "a nearsighted human was not shown the flash")

	var/mob/living/carbon/human/blind = allocate_human(-2)
	var/datum/organ/internal/eyes/eyes = blind.internal_organs_by_name["eyes"]
	blind.sdisabilities |= BLIND
	TEST_ASSERT(!blind.flash_eyes(), "a flash reported that a blind human saw it")
	TEST_ASSERT_NULL(blind.screens["flash"], "a blind human was shown the flash")
	TEST_ASSERT_EQUAL(eyes.damage, 0, "a flash damaged a blind human's eyes")

/// Flashing badly damaged eyes can blind for good, not only make nearsighted.
/datum/unit_test/flash_eyes/blinding/start()
	var/mob/living/carbon/human/H = allocate_human(-2)
	var/datum/organ/internal/eyes/eyes = H.internal_organs_by_name["eyes"]
	// Each flash has at least a 20% chance to blind
	for(var/i in 1 to 300)
		eyes.damage = 50
		H.flash_eyes()
		if(H.sdisabilities & BLIND)
			return
	TEST_FAIL("300 flashes to badly damaged eyes never blinded")
