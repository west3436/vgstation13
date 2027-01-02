// Station bots keep working: they let go of targets they are done with or can't reach, and don't search for a path all the time.

/datum/unit_test/bots
	abstract_type = /datum/unit_test/bots

// Closes off the tile the bot is on, so that every path search is short and finds nothing.
/datum/unit_test/bots/proc/box_in(obj/machinery/bot/bot)
	for(var/direction in cardinal)
		allocate(/obj/structure/closet, get_step(bot, direction))

// Has the bot search again as soon as it may, until it has searched as often as it will for one target.
/datum/unit_test/bots/proc/exhaust_searches(obj/machinery/bot/bot)
	for(var/i in 1 to 10)
		if(!bot.target)
			return
		bot.next_path_search = 0
		bot.process_path()

/obj/machinery/bot/secbot/unit_test
	var/searches = 0
	var/patrol_searches = 0

/obj/machinery/bot/secbot/unit_test/calc_path(target, turf/avoid)
	searches++
	return ..()

/obj/machinery/bot/secbot/unit_test/calc_patrol_path(target, turf/avoid)
	patrol_searches++
	return ..()

// Someone else may have cuffed the target while the securitron was at it.
/datum/unit_test/bots/secbot_target_already_cuffed/start()
	var/obj/machinery/bot/secbot/bot = allocate(/obj/machinery/bot/secbot, get_test_centre())
	var/mob/living/carbon/human/perp = allocate(/mob/living/carbon/human, get_step(bot, EAST))
	perp.handcuffed = new /obj/item/weapon/handcuffs(perp)
	bot.cuffing = 1
	bot.finish_cuffing(perp)
	TEST_ASSERT(bot.can_path(), "A securitron can't move after its target was handcuffed by someone else.")

/datum/unit_test/bots/cleanbot_releases_tile/start()
	var/turf/tile = get_test_centre()
	var/obj/machinery/bot/cleanbot/first = allocate(/obj/machinery/bot/cleanbot, tile)
	var/obj/machinery/bot/cleanbot/second = allocate(/obj/machinery/bot/cleanbot, tile)
	var/obj/effect/decal/cleanable/dirt = allocate(/obj/effect/decal/cleanable/ash, tile)
	first.target_selection()
	TEST_ASSERT_EQUAL(first.target, tile, "A cleanbot did not go for a dirty tile.")
	second.target_selection()
	TEST_ASSERT_NULL(second.target, "A cleanbot went for a tile that another one is about to clean.")

	// With the dirt already gone, cleaning the tile takes no time.
	qdel(dirt)
	first.at_path_target()
	allocate(/obj/effect/decal/cleanable/ash, tile)
	second.target_selection()
	TEST_ASSERT_EQUAL(second.target, tile, "A tile that was cleaned once is never cleaned again.")

	qdel(second)
	first.target_selection()
	TEST_ASSERT_EQUAL(first.target, tile, "A tile stays claimed by a cleanbot that was destroyed.")

// An emagged cleanbot remembers its own gibs this way.
/datum/unit_test/bots/old_target_never_forgotten/start()
	var/obj/machinery/bot/cleanbot/bot = allocate(/obj/machinery/bot/cleanbot)
	bot.add_oldtarget(bot.loc, -1)
	bot.add_oldtarget("forgotten", 1)
	bot.decay_oldtargets()
	TEST_ASSERT(bot.loc in bot.old_targets, "A bot forgot a target that it should never forget.")
	TEST_ASSERT(!("forgotten" in bot.old_targets), "A bot did not forget an old target in time.")

/datum/unit_test/bots/medbot_injection/start()
	var/obj/machinery/bot/medbot/bot = allocate(/obj/machinery/bot/medbot, get_test_centre())
	var/mob/living/carbon/human/patient = allocate(/mob/living/carbon/human, get_step(bot, EAST))
	for(var/times in 1 to 2)
		bot.target = patient
		bot.reagent_id = BICARIDINE
		bot.inject_patient()
	TEST_ASSERT_EQUAL(patient.reagents.get_reagent_amount(BICARIDINE), bot.injection_amount, "A medibot did not stick to one dose of medicine.")

	bot.emagged = 2
	for(var/times in 1 to 2)
		bot.target = patient
		bot.reagent_id = TOXIN
		bot.inject_patient()
	TEST_ASSERT_EQUAL(patient.reagents.get_reagent_amount(TOXIN), 2 * bot.injection_amount, "An emagged medibot did not inject toxin each time.")

// A fast medibot, such as an emagged one, can end up on its patient's tile.
/datum/unit_test/bots/medbot_on_patient_tile/start()
	var/obj/machinery/bot/medbot/bot = allocate(/obj/machinery/bot/medbot, get_test_centre())
	var/mob/living/carbon/human/patient = allocate(/mob/living/carbon/human, bot.loc)
	bot.target = patient
	bot.process_path()
	TEST_ASSERT_EQUAL(bot.target, patient, "A medibot lost its patient by getting onto their tile.")

/datum/unit_test/bots/failed_search_waits/start()
	var/obj/machinery/bot/secbot/unit_test/bot = allocate(/obj/machinery/bot/secbot/unit_test, get_test_centre())
	box_in(bot)
	bot.target = get_test_turf(0, 0)
	for(var/i in 1 to 5)
		bot.process_path()
	TEST_ASSERT_EQUAL(bot.searches, 1, "A bot kept searching for a path to a target it can't reach.")

	bot.target = null
	bot.patrol_target = get_test_turf(0, 0)
	for(var/i in 1 to 5)
		bot.awaiting_beacon = 0
		bot.find_patrol_path()
	TEST_ASSERT_EQUAL(bot.patrol_searches, 1, "A bot kept searching for a path to a patrol beacon it can't reach.")

	// There is no path to the tile it is on either, but it should go straight on to the next beacon.
	bot.next_patrol_search = 0
	bot.patrol_target = bot.loc
	bot.awaiting_beacon = 0
	bot.find_patrol_path()
	TEST_ASSERT_EQUAL(bot.next_patrol_search, 0, "A bot waits before it leaves the patrol beacon it reached.")

/datum/unit_test/bots/unreachable_target_given_up/start()
	var/turf/tile = get_test_centre()
	var/obj/machinery/bot/cleanbot/cleanbot = allocate(/obj/machinery/bot/cleanbot, tile)
	box_in(cleanbot)
	var/turf/dirty = get_test_turf(0, 0)
	cleanbot.target = dirty
	cleanbot.claim_tile(dirty)
	exhaust_searches(cleanbot)
	TEST_ASSERT_NULL(cleanbot.target, "A cleanbot did not give up on a tile it can't reach.")
	TEST_ASSERT_NULL(dirty.targetted_by, "A tile stays claimed by a cleanbot that gave up on it.")
	TEST_ASSERT(dirty in cleanbot.old_targets, "A cleanbot would go straight back to a tile it gave up on.")

	cleanbot.summoned = TRUE
	cleanbot.target = dirty
	exhaust_searches(cleanbot)
	TEST_ASSERT(!cleanbot.summoned, "A bot did not give up on a summon it can't follow.")

	var/mob/living/carbon/human/perp = allocate(/mob/living/carbon/human, dirty)
	var/obj/machinery/bot/ed209/ed209 = allocate(/obj/machinery/bot/ed209, tile)
	ed209.target = perp
	exhaust_searches(ed209)
	TEST_ASSERT_EQUAL(ed209.target, perp, "An ED-209 dropped a target that it can still shoot at.")
	ed209.target = dirty
	exhaust_searches(ed209)
	TEST_ASSERT_NULL(ed209.target, "An ED-209 did not give up on a tile it can't reach.")

// The wait after a failed search is for that target only.
/datum/unit_test/bots/new_target_searched_at_once/start()
	var/obj/machinery/bot/secbot/unit_test/bot = allocate(/obj/machinery/bot/secbot/unit_test, get_test_centre())
	box_in(bot)
	bot.target = allocate(/mob/living/carbon/human, get_test_turf(0, 0))
	exhaust_searches(bot)
	TEST_ASSERT_NULL(bot.target, "A securitron did not give up on someone it can't reach.")
	bot.searches = 0
	bot.target = allocate(/mob/living/carbon/human, get_test_turf(0, 0))
	bot.process_path()
	TEST_ASSERT_EQUAL(bot.searches, 1, "A bot that gave up on a target waits before it goes for the next one.")

	bot.target = null
	bot.find_target()
	bot.target = allocate(/mob/living/carbon/human, get_test_turf(0, 0))
	bot.process_path()
	TEST_ASSERT_EQUAL(bot.searches, 2, "A bot that lost a target it can't reach waits before it goes for the next one.")

/datum/unit_test/bots/cleanbot_keeps_tile_while_cleaning/start()
	var/turf/tile = get_test_centre()
	var/obj/machinery/bot/cleanbot/bot = allocate(/obj/machinery/bot/cleanbot, tile)
	allocate(/obj/effect/decal/cleanable/ash, get_step(tile, EAST))
	bot.claim_tile(tile)
	bot.cleaning = 1
	bot.process_bot()
	TEST_ASSERT_EQUAL(tile.targetted_by, bot, "A cleanbot let go of the tile that it is still cleaning.")
	TEST_ASSERT_NULL(bot.target, "A cleanbot went for another tile while it was still cleaning one.")

/datum/unit_test/bots/farmbot_skips_unreachable_tray/start()
	var/obj/machinery/bot/farmbot/bot = allocate(/obj/machinery/bot/farmbot, get_test_centre())
	box_in(bot)
	bot.setting_refill = FALSE
	bot.setting_water = FALSE
	bot.setting_fertilize = FALSE
	var/obj/machinery/portable_atmospherics/hydroponics/tray = allocate(/obj/machinery/portable_atmospherics/hydroponics, get_test_turf(2, 2))
	tray.add_weedlevel(WEEDLEVEL_MAX)
	bot.target_selection()
	TEST_ASSERT_EQUAL(bot.target, tray, "A farmbot did not go for a tray full of weeds.")
	exhaust_searches(bot)
	bot.target_selection()
	TEST_ASSERT_NULL(bot.target, "A farmbot went straight back to a tray it can't reach.")
	tray.forceMove(get_step(bot, EAST))
	bot.target_selection()
	TEST_ASSERT_EQUAL(bot.target, tray, "A farmbot ignores a tray that is next to it.")

	bot.target = null
	qdel(tray)
	bot.decay_oldtargets()
	TEST_ASSERT_EQUAL(length(bot.old_targets), 0, "A bot remembers a target that was deleted.")

/datum/unit_test/bots/bloodbot_skips_unreachable_target/start()
	var/obj/machinery/bot/bloodbot/bot = allocate(/obj/machinery/bot/bloodbot, get_test_centre())
	box_in(bot)
	bot.emagged = 1
	var/mob/living/carbon/human/victim = allocate(/mob/living/carbon/human, get_test_turf(2, 2))
	bot.target_selection()
	TEST_ASSERT_EQUAL(bot.target, victim, "An emagged bloodbot did not go for someone with blood.")
	exhaust_searches(bot)
	bot.target_selection()
	TEST_ASSERT_NULL(bot.target, "An emagged bloodbot went straight back to someone it can't reach.")
	for(var/i in 1 to 20)
		bot.decay_oldtargets()
	bot.target_selection()
	TEST_ASSERT_EQUAL(bot.target, victim, "An emagged bloodbot never went back to someone it gave up on.")
