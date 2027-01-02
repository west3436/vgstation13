// Windows only resend ui_data() on their own when they ask for it with set_autoupdate(TRUE). The others have to be told
// when something changes, so these tests check that they are.

// A headless test has no client to send a window to, so these count what would be sent instead.
/datum/tgui/unit_test
	/// process() only notes forced updates, for objects whose tgui_interact() needs a client
	var/spy = TRUE
	var/forced_updates = 0
	var/partial_updates = 0
	var/full_updates = 0
	/// The with_data argument of every payload built
	var/list/payloads = list()

/datum/tgui/unit_test/New(mob/user, datum/src_object)
	..(user, src_object, "UnitTest", "Unit test")
	window = new /datum/tgui_window/unit_test()
	initialized = TRUE
	SStgui.all_uis += src
	LAZYADD(src_object.open_uis, src)

/datum/tgui/unit_test/Destroy()
	SStgui.all_uis -= src
	src_object?.open_uis -= src
	QDEL_NULL(window)
	return ..()

/datum/tgui/unit_test/process(seconds_per_tick, force = FALSE)
	if(!spy)
		return ..()
	if(force)
		forced_updates++

/datum/tgui/unit_test/send_update()
	partial_updates++
	return ..()

/datum/tgui/unit_test/send_full_update()
	full_updates++
	return ..()

/datum/tgui/unit_test/get_payload(custom_data, with_data, with_static_data)
	payloads += !!with_data
	return list()

/datum/tgui_window/unit_test/New()
	return

/// A src_object whose window status a test can set
/datum/tgui_autoupdate_host
	var/window_status = UI_INTERACTIVE

/datum/tgui_autoupdate_host/ui_status(mob/user, datum/ui_state/state)
	return window_status

/datum/tgui_autoupdate_host/tgui_interact(mob/user, datum/tgui/ui)
	SStgui.try_update_ui(user, src, ui)

/datum/unit_test/tgui_autoupdate
	abstract_type = /datum/unit_test/tgui_autoupdate

/datum/unit_test/tgui_autoupdate/Destroy()
	usr = null
	return ..()

/datum/unit_test/tgui_autoupdate/proc/open_window(datum/src_object)
	return allocate(/datum/tgui/unit_test, allocate(/mob/living/carbon/human), src_object)

/// A window that didn't opt in only sends data when it is told to
/datum/unit_test/tgui_autoupdate/opt_in/start()
	var/datum/tgui/unit_test/ui = open_window(allocate(/datum/tgui_autoupdate_host))
	ui.spy = FALSE
	ui.process(1)
	TEST_ASSERT_EQUAL(ui.partial_updates, 0, "a window that didn't opt in was updated by the subsystem")
	SStgui.update_uis(ui.src_object)
	TEST_ASSERT_EQUAL(ui.partial_updates, 1, "update_uis() didn't update the window")
	ui.set_autoupdate(TRUE)
	ui.process(1)
	TEST_ASSERT_EQUAL(ui.partial_updates, 2, "a window that opted in wasn't updated by the subsystem")

/// A disabled window gets no data, so it has to catch up when it can be used again
/datum/unit_test/tgui_autoupdate/catches_up_when_enabled/start()
	var/datum/tgui_autoupdate_host/host = allocate(/datum/tgui_autoupdate_host)
	var/datum/tgui/unit_test/ui = open_window(host)
	ui.spy = FALSE
	host.window_status = UI_DISABLED
	ui.process(1)
	TEST_ASSERT_EQUAL(ui.payloads.len, 1, "the window wasn't told that it is disabled")
	TEST_ASSERT_EQUAL(ui.payloads[1], FALSE, "a disabled window was sent data")
	ui.process(1)
	TEST_ASSERT_EQUAL(ui.payloads.len, 1, "a disabled window was sent something although nothing changed")
	host.window_status = UI_INTERACTIVE
	ui.process(1)
	TEST_ASSERT_EQUAL(ui.payloads.len, 2, "the window wasn't told that it is enabled again")
	TEST_ASSERT_EQUAL(ui.payloads[2], TRUE, "the window came back without the data it missed")

/// Something can change between opening a window and it being ready for updates
/datum/unit_test/tgui_autoupdate/catches_up_when_ready/start()
	for(var/message in list("ready", "ping/reply"))
		var/datum/tgui_autoupdate_host/host = allocate(/datum/tgui_autoupdate_host)
		var/datum/tgui/unit_test/ui = open_window(host)
		ui.spy = FALSE
		ui.initialized = FALSE
		ui.initialization_deadline = world.time + 100
		ui.on_message(message, list(), list())
		TEST_ASSERT_EQUAL(ui.full_updates, 0, "[message]: a window that missed nothing was sent everything again")

		ui.initialized = FALSE
		SStgui.update_uis(host)
		ui.on_message(message, list(), list())
		TEST_ASSERT_EQUAL(ui.full_updates, 1, "[message]: a window didn't get the update it missed while loading")

		ui.initialized = FALSE
		host.update_static_data_for_all_viewers()
		ui.full_updates = 0
		ui.on_message(message, list(), list())
		TEST_ASSERT_EQUAL(ui.full_updates, 1, "[message]: a window didn't get the static data it missed while loading")

/// Every set_autoupdate() call while a test is listening, by interface
var/global/list/unit_test_autoupdates

/datum/tgui/set_autoupdate(autoupdate)
	..()
	if(unit_test_autoupdates)
		unit_test_autoupdates[interface] = autoupdate

/// These show things that change without a click in the window, such as a pressure, a timer or someone else's order
/datum/unit_test/tgui_autoupdate/live_windows/Destroy()
	unit_test_autoupdates = null
	return ..()

/datum/unit_test/tgui_autoupdate/live_windows/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/list/windows = list(
		"AntiqueSynth" = allocate(/obj/machinery/power/antiquesynth),
		"Canister" = allocate(/obj/machinery/portable_atmospherics/canister),
		"PortablePump" = allocate(/obj/machinery/portable_atmospherics/pump),
		"PortableScrubber" = allocate(/obj/machinery/portable_atmospherics/scrubber),
		"Vaporizer" = allocate(/obj/machinery/vaporizer),
		"SupplyConsole" = allocate(/obj/machinery/computer/supplycomp),
		"OrderConsole" = allocate(/obj/machinery/computer/ordercomp),
		"RoboticsControlConsole" = allocate(/obj/machinery/computer/robotics),
		"MechaControlConsole" = allocate(/obj/machinery/computer/mecha),
		"Scp294" = allocate(/obj/machinery/chem_dispenser/scp_294),
		"Fabricator" = allocate(/obj/machinery/r_n_d/fabricator/mech),
		"MechanicFab" = allocate(/obj/machinery/r_n_d/fabricator/mechanic_fab),
		"StateLaws" = allocate(/mob/living/silicon/ai, run_loc_bottom_left, null, null, TRUE),
		"GhostRoles" = ghost_roles,
	)
	var/obj/machinery/computer/supplycomp/supply = windows["SupplyConsole"]
	supply.current_acct = list()
	var/obj/machinery/computer/ordercomp/order = windows["OrderConsole"]
	order.current_acct = list()
	unit_test_autoupdates = list()
	for(var/interface in windows)
		var/datum/src_object = windows[interface]
		if(istype(src_object, /obj/machinery))
			var/obj/machinery/machine = src_object
			machine.stat = 0
			machine.anchored = TRUE
			machine.req_access = list()
		src_object.tgui_interact(user)
		TEST_ASSERT_EQUAL(unit_test_autoupdates[interface], TRUE, "[interface] shows live data but didn't turn on auto-updating")

/// The cost and time of every design used to be worked out again on every update
/datum/unit_test/tgui_autoupdate/fabricator_designs/start()
	for(var/fab_type in list(/obj/machinery/r_n_d/fabricator/mech, /obj/machinery/r_n_d/fabricator/mechanic_fab/autolathe))
		var/obj/machinery/r_n_d/fabricator/fab = allocate(fab_type)
		var/datum/tgui/unit_test/ui = open_window(fab)
		TEST_ASSERT(!("parts" in fab.ui_data(ui.user)), "[fab_type] sends its designs with every update")
		var/list/static_data = fab.ui_static_data(ui.user)
		TEST_ASSERT(length(static_data["parts"]), "[fab_type] never sends its designs")
		fab.update_coeff()
		TEST_ASSERT_EQUAL(ui.full_updates, 1, "[fab_type] didn't send the new costs after an upgrade")

/datum/unit_test/tgui_autoupdate/blueprint_designs/start()
	var/obj/machinery/r_n_d/fabricator/mechanic_fab/fab = allocate(/obj/machinery/r_n_d/fabricator/mechanic_fab)
	var/datum/tgui/unit_test/ui = open_window(fab)
	var/datum/design/mechanic_design/design = allocate(/datum/design/mechanic_design)
	design.name = "test widget"
	design.build_path = /obj/item/weapon/paper
	design.materials = list(MAT_IRON = 120)

	TEST_ASSERT(fab.AddMechanicDesign(design), "the design wasn't loaded")
	TEST_ASSERT_EQUAL(ui.full_updates, 1, "loading a blueprint didn't send the design list")
	fab.AddMechanicDesign(design)
	TEST_ASSERT_EQUAL(ui.full_updates, 1, "a design that was already loaded sent the design list")

	ui.status = UI_INTERACTIVE
	COOLDOWN_START(ui, refresh_cooldown, 1 SECONDS)
	parity_act(fab, "remove_design", list("remove_design" = "1Generic"), ui)
	TEST_ASSERT_EQUAL(length(fab.part_sets["Generic"]), 0, "the design wasn't removed")
	TEST_ASSERT_EQUAL(ui.full_updates, 2, "removing a design didn't send the design list")
	TEST_ASSERT(COOLDOWN_FINISHED(ui, refresh_cooldown), "removing a design soon after another change showed the loading screen")
	parity_act(fab, "remove_design", list("remove_design" = "1Generic"), ui)
	TEST_ASSERT_EQUAL(ui.full_updates, 2, "removing a design that isn't there sent the design list")

/// A song can be 15 KB long, so its window only gets it when something in it changed
/datum/unit_test/tgui_autoupdate/song/start()
	var/obj/structure/piano/piano = allocate(/obj/structure/piano)
	var/datum/song/song = piano.song
	var/datum/tgui/unit_test/ui = open_window(song)
	song.lines = list("C4")
	song.tempo = world.tick_lag
	song.repeat = 1
	song.playing = TRUE
	song.playsong(ui.user)
	TEST_ASSERT_EQUAL(song.playing, FALSE, "the song didn't end")
	TEST_ASSERT_EQUAL(ui.forced_updates + ui.partial_updates, 2, "a song with one repeat should update the window after each time it is played")

/// The ID console used to build the crew manifest again on every update
/datum/unit_test/tgui_autoupdate/manifest/start()
	var/obj/machinery/computer/card/console = allocate(/obj/machinery/computer/card)
	console.stat = 0
	var/datum/tgui/unit_test/ui = open_window(console)
	TEST_ASSERT(!("manifest" in console.ui_data(ui.user)), "the ID console sends the manifest with every update")

	var/mob/living/carbon/human/crew = allocate(/mob/living/carbon/human)
	crew.mind = new /datum/mind("unit_test_manifest") // Not allocate()d: minds must never be deleted
	crew.mind.assigned_role = "Chef"
	crew.fully_replace_character_name(null, "Manny Fest")
	data_core.manifest_inject(crew)
	check_manifest(ui, "Manny Fest", TRUE, "a new arrival")

	data_core.manifest_modify("Manny Fest", "Soup Taster")
	check_manifest(ui, "Soup Taster", TRUE, "a new assignment")
	data_core.manifest_modify("Manny Fest", "Soup Taster")
	TEST_ASSERT_EQUAL(ui.full_updates, 0, "an ID that kept its assignment sent the manifest again")

	crew.fully_replace_character_name("Manny Fest", "Ros Ter")
	check_manifest(ui, "Ros Ter", TRUE, "a new name")

	var/obj/machinery/computer/secure_data/records = allocate(/obj/machinery/computer/secure_data)
	records.stat = 0
	records.authenticated = "Tester"
	records.rank = "Captain"
	records.active1 = data_core.find_general_record_by_name("Ros Ter")
	usr = ui.user
	usr.forceMove(get_turf(records))
	records.Topic("", list("src" = "\ref[records]", "choice" = "Change Rank", "rank" = "Mime"))
	check_manifest(ui, "Mime", TRUE, "a rank changed at a security records console")
	records.Topic("", list("src" = "\ref[records]", "choice" = "Delete Record (ALL) Execute"))
	check_manifest(ui, "Ros Ter", FALSE, "a deleted record")

/datum/unit_test/tgui_autoupdate/manifest/Destroy()
	for(var/list/records in list(data_core.general, data_core.medical, data_core.security, data_core.locked))
		for(var/datum/data/record/R in records)
			if(R.fields["name"] in list("Manny Fest", "Ros Ter"))
				records -= R
				qdel(R)
	return ..()

/datum/unit_test/tgui_autoupdate/manifest/proc/check_manifest(datum/tgui/unit_test/ui, text, listed, change)
	if(ui.full_updates != 1)
		TEST_FAIL("[change] sent the manifest [ui.full_updates] times instead of once")
	ui.full_updates = 0
	var/list/static_data = ui.src_object.ui_static_data(ui.user)
	if(!!findtext(static_data["manifest"], text) != listed)
		TEST_FAIL("the manifest [listed ? "doesn't show" : "still shows"] [text] after [change]")

/// Cards can leave the ID console without a click in its window
/datum/unit_test/tgui_autoupdate/id_console_cards/start()
	var/obj/machinery/computer/card/console = allocate(/obj/machinery/computer/card)
	console.stat = 0
	var/datum/tgui/unit_test/ui = open_window(console)
	console.modify = parity_id(list())
	usr = ui.user
	console.eject_id()
	TEST_ASSERT(!console.modify, "the verb didn't eject the card")
	TEST_ASSERT_EQUAL(ui.forced_updates, 1, "ejecting a card with the verb didn't update the window")

	console.modify = parity_id(list())
	console.kick_act(ui.user)
	TEST_ASSERT_EQUAL(ui.forced_updates, 2, "a kick, which can eject a card, didn't update the window")
