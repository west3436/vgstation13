// Buttons and links that did nothing, or did something other than what they say.

/datum/unit_test/broken_buttons
	abstract_type = /datum/unit_test/broken_buttons

/datum/unit_test/broken_buttons/proc/press(datum/target, list/href_list)
	usr = allocate(/mob/living/carbon/human)
	target.Topic("", href_list)
	usr = null

/datum/unit_test/broken_buttons/brig_timer/start()
	var/obj/machinery/door_timer/timer = allocate(/obj/machinery/door_timer)
	var/obj/structure/closet/secure_closet/brig/locker = allocate(/obj/structure/closet/secure_closet/brig)
	timer.targets = list(locker)
	timer.stat = 0
	timer.req_access = list()
	timer.timeleft = 60
	press(timer, list("timing" = "1"))
	TEST_ASSERT(timer.timing && locker.locked, "Starting the timer did not lock the cell")
	press(timer, list("tp" = "60"))
	TEST_ASSERT(timer.timing && locker.locked, "Adding time unlocked the cell")
	press(timer, list("timing" = "0"))
	TEST_ASSERT(!timer.timing, "The timer did not stop")
	TEST_ASSERT(!locker.locked, "Stopping the timer did not unlock the cell")
	TEST_ASSERT_EQUAL(timer.timeleft, 0, "Stopping the timer did not reset it")
	locker.locked = TRUE
	press(timer, list("tp" = "60"))
	TEST_ASSERT(locker.locked, "Setting the time of a stopped timer unlocked the cell")

// A windoor ignores open() and close() while it's still moving.
/datum/unit_test/broken_buttons/brig_timer_quick_presses/start()
	var/obj/machinery/door_timer/timer = allocate(/obj/machinery/door_timer)
	var/obj/machinery/door/window/brigdoor/door = allocate(/obj/machinery/door/window/brigdoor)
	timer.targets = list(door)
	timer.stat = 0
	timer.req_access = list()
	timer.timeleft = 600
	door.open()
	sleep(2 * door.animation_delay)
	press(timer, list("timing" = "1"))
	sleep(2)
	press(timer, list("timing" = "0"))
	sleep(3 * door.animation_delay)
	TEST_ASSERT(!door.density, "Stopping the timer while the door was closing left it shut")
	press(timer, list("timing" = "1"))
	sleep(2 * door.animation_delay)
	press(timer, list("timing" = "0"))
	sleep(2)
	timer.timeleft = 600
	press(timer, list("timing" = "1"))
	sleep(3 * door.animation_delay)
	TEST_ASSERT(timer.timing && door.density, "Restarting the timer while the door was opening left it open")

/datum/unit_test/broken_buttons/gender_hair/start()
	var/datum/preferences/prefs = allocate(/datum/preferences)
	prefs.init_datums()
	var/datum/preference_setting/species = prefs.get_pref_datum(/datum/preference_setting/string/species)
	var/datum/preference_setting/gender = prefs.get_pref_datum(/datum/preference_setting/enum/gender)
	var/datum/preference_setting/h_style = prefs.get_pref_datum(/datum/preference_setting/string/h_style)
	var/datum/preference_setting/f_style = prefs.get_pref_datum(/datum/preference_setting/string/f_style)
	for(var/name in list("Human", "Vox"))
		species.setting = name
		var/list/hair_found = list()
		for(var/i in 1 to 20)
			gender.choose_setting(null)
			hair_found |= h_style.setting
			if(!(h_style.setting in valid_sprite_accessories(hair_styles_list, gender.setting, name)))
				TEST_FAIL("Changing the gender of a [name] picked the hair style [h_style.setting]")
			if(!(f_style.setting in valid_sprite_accessories(facial_hair_styles_list, gender.setting, name)))
				TEST_FAIL("Changing the gender of a [name] picked the facial hair style [isnull(f_style.setting) ? "null" : f_style.setting]")
		TEST_ASSERT(hair_found.len > 1, "Changing the gender of a [name] always picked the hair style [h_style.setting]")
	TEST_ASSERT_EQUAL(random_facial_hair_style(MALE, "No such species"), "Shaved", "A species without facial hair styles was not shaved")

// The prompt returns null when someone presses Cancel.
/datum/unit_test/broken_buttons/radio_cancel/start()
	var/obj/item/device/radio/radio = allocate(/obj/item/device/radio)
	radio.set_frequency(1459)
	radio.tune(null, null)
	TEST_ASSERT_EQUAL(radio.frequency, 1459, "Cancelling the prompt changed the frequency")
	press(radio, list("freq" = "2"))
	TEST_ASSERT_EQUAL(radio.frequency, 1461, "The + button did not change the frequency")

/datum/unit_test/broken_buttons/lathe_sheets/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	// A machine that recycles, and one that doesn't
	for(var/type in list(/obj/machinery/r_n_d/fabricator/mechanic_fab/autolathe, /obj/machinery/r_n_d/fabricator/mechanic_fab/autolathe/medal_printer))
		var/obj/machinery/r_n_d/fabricator/lathe = allocate(type)
		lathe.stat = 0
		// One isn't on the machine's list of materials, the other is no material's sheet
		for(var/sheet_type in list(/obj/item/stack/sheet/mineral/uranium, /obj/item/stack/sheet/plasteel))
			var/obj/item/stack/sheet/refused = allocate(sheet_type, null, 5)
			user.put_in_hands(refused)
			lathe.AltClick(user)
			TEST_ASSERT(!refused.gcDestroyed && refused.amount == 5, "\The [lathe] took [refused] when alt-clicked")
			TEST_ASSERT_EQUAL(lathe.TotalMaterials(), 0, "\The [lathe] gained materials from [refused]")
			qdel(refused)

	var/obj/machinery/r_n_d/fabricator/mechanic_fab/autolathe/autolathe = allocate(/obj/machinery/r_n_d/fabricator/mechanic_fab/autolathe)
	autolathe.stat = 0
	var/obj/item/stack/sheet/metal/metal = allocate(/obj/item/stack/sheet/metal, null, 50)
	user.put_in_hands(metal)
	autolathe.max_material_storage = 10 * metal.perunit
	autolathe.AltClick(user)
	TEST_ASSERT_EQUAL(metal.amount, 40, "Alt-clicking did not add as many sheets as fit")
	TEST_ASSERT_EQUAL(autolathe.materials.getAmount(MAT_IRON), 10 * CC_PER_SHEET_METAL, "Alt-clicking added the wrong amount of iron")
	qdel(metal)

/datum/unit_test/broken_buttons/lathe_reinforced_glass/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	for(var/alt_click in list(FALSE, TRUE))
		var/obj/machinery/r_n_d/fabricator/mechanic_fab/autolathe/autolathe = allocate(/obj/machinery/r_n_d/fabricator/mechanic_fab/autolathe)
		autolathe.stat = 0
		var/obj/item/stack/sheet/glass/rglass/glass = allocate(/obj/item/stack/sheet/glass/rglass, null, 2)
		user.put_in_hands(glass)
		if(alt_click)
			autolathe.AltClick(user)
		else
			autolathe.attackby(glass, user)
		TEST_ASSERT(glass.gcDestroyed, "The autolathe did not recycle reinforced glass")
		TEST_ASSERT_EQUAL(autolathe.materials.getAmount(MAT_IRON), CC_PER_SHEET_METAL, "Two sheets of reinforced glass gave the wrong amount of iron")
		TEST_ASSERT_EQUAL(autolathe.materials.getAmount(MAT_GLASS), 2 * CC_PER_SHEET_GLASS, "Two sheets of reinforced glass gave the wrong amount of glass")

/datum/unit_test/broken_buttons/records/start()
	var/datum/data/record/record = allocate(/datum/data/record)
	record.fields = list("rank" = "Clown", "real_rank" = "Clown", "p_stat" = "Active")
	data_core.general += record
	var/obj/machinery/computer/secure_data/security = allocate(/obj/machinery/computer/secure_data)
	security.stat = 0
	security.active1 = record
	security.authenticated = "Test"
	security.rank = "Captain"
	press(security, list("choice" = "Change Rank", "rank" = "Mime"))
	var/obj/machinery/computer/med_data/medical = allocate(/obj/machinery/computer/med_data)
	medical.stat = 0
	medical.active1 = record
	medical.authenticated = "Test"
	press(medical, list("temp" = "1", "p_stat" = "unconscious"))
	data_core.general -= record
	TEST_ASSERT_EQUAL(record.fields["rank"], "Mime", "Change Rank did not change the rank")
	TEST_ASSERT_EQUAL(record.fields["real_rank"], "Mime", "Change Rank did not change the real rank")
	TEST_ASSERT_EQUAL(record.fields["p_stat"], "*Unconscious*", "Choosing Unconscious did not change the physical status")

// Blindness is an sdisability and nearsightedness a disability, and both flags are 1.
/datum/unit_test/broken_buttons/eye_scans/start()
	var/mob/living/carbon/human/patient = allocate(/mob/living/carbon/human)
	var/mob/living/simple_animal/borer/borer = allocate(/mob/living/simple_animal/borer)
	borer.host = patient
	for(var/blind in list(FALSE, TRUE))
		for(var/nearsighted in list(FALSE, TRUE))
			patient.sdisabilities = blind ? BLIND : 0
			patient.disabilities = nearsighted ? NEARSIGHTED : 0
			var/list/scans = list(
				"body scanner" = format_occupant_data(get_occupant_data(patient)),
				"borer's analysis" = borer.format_host_data(borer.get_host_data()),
			)
			for(var/scan in scans)
				if(!!findtext(scans[scan], "Cataracts") != blind)
					TEST_FAIL("The [scan] was wrong about cataracts (blind: [blind], nearsighted: [nearsighted])")
				if(!!findtext(scans[scan], "Retinal misalignment") != nearsighted)
					TEST_FAIL("The [scan] was wrong about nearsightedness (blind: [blind], nearsighted: [nearsighted])")
	borer.host = null
