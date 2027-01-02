// world.timeofday goes back to 0 at midnight GMT, so a timer that compares it with a time from before midnight waits
// almost a day. These timers use world.time. A time of world.time has to count as just now for them, which it doesn't
// if either side of the comparison is world.timeofday.
/datum/unit_test/midnight_timers
	abstract_type = /datum/unit_test/midnight_timers

// The garbage collector leaves what was just queued, and takes what has waited long enough.
/datum/unit_test/midnight_timers/garbage/start()
	var/list/saved_queue = SSgarbage.queue
	SSgarbage.queue = list()
	var/datum/fresh = new
	SSgarbage.addTrash(fresh)
	var/queued_at = SSgarbage.queue["\ref[fresh]"]
	SSgarbage.fire()
	var/left_fresh = SSgarbage.queue.len
	SSgarbage.queue["\ref[fresh]"] = world.time - 1 MINUTES
	SSgarbage.fire()
	var/left_old = SSgarbage.queue.len
	SSgarbage.queue = saved_queue
	TEST_ASSERT_EQUAL(queued_at, world.time, "The garbage collector didn't queue a datum at world.time.")
	TEST_ASSERT_EQUAL(left_fresh, 1, "The garbage collector didn't wait for a datum that was just queued.")
	TEST_ASSERT_EQUAL(left_old, 0, "The garbage collector left a datum queued a minute ago.")

/datum/unit_test/midnight_timers/random_events/start()
	var/list/saved_players = player_list
	var/saved_event = scheduledEvent
	player_list = list(allocate(/mob/living/carbon/human))
	var/datum/gamemode/dynamic/mode = ticker.mode
	var/list/saved_living
	if(istype(mode))
		saved_living = mode.living_players
		mode.living_players = player_list
	scheduledEvent = null
	checkEvent()
	var/delay = scheduledEvent - world.time
	scheduledEvent = world.time + 1 MINUTES
	var/not_due = scheduledEvent
	checkEvent()
	var/after_waiting = scheduledEvent
	player_list = saved_players
	scheduledEvent = saved_event
	if(istype(mode))
		mode.living_players = saved_living
	TEST_ASSERT(delay > 0 && delay <= 2 * eventTimeUpper MINUTES, "The next random event was scheduled [delay / 600] minutes from now.")
	TEST_ASSERT_EQUAL(after_waiting, not_due, "A random event ran a minute before it was due.")

/datum/unit_test/midnight_timers/news/start()
	setup_news()
	var/saved_news = scheduledNews
	scheduledNews = null
	checkNews()
	var/delay = scheduledNews - world.time
	scheduledNews = world.time + 1 MINUTES
	var/not_due = scheduledNews
	checkNews()
	var/after_waiting = scheduledNews
	scheduledNews = saved_news
	TEST_ASSERT(delay > 0 && delay <= (eventTimeUpper + 1) MINUTES, "The next news was scheduled [delay / 600] minutes from now.")
	TEST_ASSERT_EQUAL(after_waiting, not_due, "News was posted a minute before it was due.")

/datum/unit_test/midnight_timers/supermatter/start()
	var/obj/machinery/power/supermatter/shard/shard = allocate(/obj/machinery/power/supermatter/shard)
	shard.damage = shard.warning_point + 10
	var/just_now = world.time
	shard.lastwarning = just_now
	shard.process()
	TEST_ASSERT_EQUAL(shard.lastwarning, just_now, "A damaged supermatter shard repeated its warning at once.")
	shard.damage = shard.warning_point + 10
	shard.lastwarning = world.time - 1 MINUTES
	shard.process()
	TEST_ASSERT(shard.lastwarning > world.time - 1 MINUTES && shard.lastwarning <= world.time, "A damaged supermatter shard gave no warning for a minute.")

/datum/unit_test/midnight_timers/fire_alarm/start()
	var/obj/machinery/firealarm/alarm = allocate(/obj/machinery/firealarm)
	alarm.stat = 0
	alarm.timing = TRUE
	alarm.time = 60
	alarm.last_process = world.time - 2 SECONDS
	alarm.process()
	TEST_ASSERT(abs(alarm.time - 58) < 0.1, "A fire alarm timer went from 60 to [alarm.time] seconds in 2 seconds.")

/datum/unit_test/midnight_timers/recharge_station/start()
	var/obj/machinery/recharge_station/station = allocate(/obj/machinery/recharge_station)
	var/mob/living/silicon/robot/robot = allocate(/mob/living/silicon/robot)
	var/obj/item/weapon/cell/cell = allocate(/obj/item/weapon/cell/high)
	robot.forceMove(station)
	cell.forceMove(station)
	station.stat = 0
	station.occupant = robot
	station.upgrade_holder += cell
	station.upgrading = cell
	station.upgrade_finished = world.time + 1 MINUTES
	station.process_upgrade()
	TEST_ASSERT_EQUAL(station.upgrading, cell, "A cell upgrade finished a minute early.")
	station.upgrade_finished = world.time
	station.process_upgrade()
	TEST_ASSERT_EQUAL(robot.get_cell(), cell, "A cell upgrade didn't finish when it was due.")

/datum/unit_test/midnight_timers/supply_shuttle/start()
	var/obj/machinery/computer/supplycomp/console = allocate(/obj/machinery/computer/supplycomp)
	var/obj/machinery/status_display/display = allocate(/obj/machinery/status_display)
	var/saved_moving = SSsupply_shuttle.moving
	var/saved_eta = SSsupply_shuttle.eta_time
	SSsupply_shuttle.moving = 1
	SSsupply_shuttle.eta_time = world.time + 2 MINUTES
	var/on_console = console.get_supply_shuttle_timer()
	var/on_display = display.get_supply_shuttle_timer()
	SSsupply_shuttle.moving = saved_moving
	SSsupply_shuttle.eta_time = saved_eta
	TEST_ASSERT_EQUAL(on_console, "02:00", "The supply console shows the wrong time for a shuttle 2 minutes away.")
	TEST_ASSERT_EQUAL(on_display, "02:00", "A status display shows the wrong time for a shuttle 2 minutes away.")

/datum/unit_test/midnight_timers/specops_shuttle/start()
	var/obj/machinery/computer/specops_shuttle/console = allocate(/obj/machinery/computer/specops_shuttle)
	console.specops_shuttle_timereset = world.time + 1 MINUTES
	TEST_ASSERT(!specops_can_move(), "The special operations shuttle can move before its return delay is over.")
	console.specops_shuttle_timereset = world.time - 1
	TEST_ASSERT(specops_can_move(), "The special operations shuttle can't move after its return delay is over.")

/datum/unit_test/midnight_timers/pipe_painter/start()
	var/obj/machinery/atmospherics/pipe/simple/pipe = allocate(/obj/machinery/atmospherics/pipe/simple)
	var/obj/item/device/rcd/rpd/painter = allocate(/obj/item/device/rcd/rpd)
	var/datum/rcd_schematic/paint_pipes/schematic = new(painter)
	schematic.mass_colour = TRUE
	schematic.colouring_delay = 5 SECONDS
	schematic.last_colouration = world.time
	var/message = schematic.attack(pipe)
	qdel(schematic)
	TEST_ASSERT(findtext(message, "please wait 5 more seconds"), "The pipe painter with 5 seconds to wait said: [message]")

// Proximity sensors tell fast movement from slow by this.
/datum/unit_test/midnight_timers/move_speed/start()
	var/obj/item/mover = allocate(/obj/item, get_test_centre())
	mover.l_move_time = world.time - 2 SECONDS
	step(mover, NORTH)
	TEST_ASSERT(abs(mover.move_speed - 2 SECONDS) < 0.1, "An item that moved after 2 seconds has a move_speed of [mover.move_speed].")
