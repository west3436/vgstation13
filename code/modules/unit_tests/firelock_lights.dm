// A closed firelock redraws its hot and cold lights when the temperature beside it changes, and only then.
/datum/unit_test/firelock_lights
	var/door_type = /obj/machinery/door/firedoor

/datum/unit_test/firelock_lights/border
	door_type = /obj/machinery/door/firedoor/border_only

/datum/unit_test/firelock_lights/start()
	var/turf/centre = get_test_centre()
	var/obj/machinery/door/firedoor/door = allocate(door_type, centre, SOUTH)
	door.setDensity(TRUE)
	process_at(door, T20C) // The first reading after it is made

	TEST_ASSERT(!process_at(door, T20C), "The firelock redrew itself at room temperature, though nothing changed")
	TEST_ASSERT_EQUAL(door.overlays.len, 0, "The firelock should show no lights at room temperature")

	TEST_ASSERT(process_at(door, T0C + 200), "The firelock didn't redraw itself when it got hot")
	TEST_ASSERT(door.overlays.len, "The firelock should show its lights when it is hot")
	TEST_ASSERT(!process_at(door, T0C + 200), "The firelock redrew itself while it stayed hot")

	TEST_ASSERT(process_at(door, T0C - 50), "The firelock didn't redraw itself when it went from hot to cold")
	TEST_ASSERT(door.overlays.len, "The firelock should show its lights when it is cold")

	TEST_ASSERT(process_at(door, T20C), "The firelock didn't redraw itself when it was back at room temperature")
	TEST_ASSERT_EQUAL(door.overlays.len, 0, "The firelock should turn its lights off at room temperature")

// Gives the test area this temperature, and returns TRUE if door redrew itself when it next processed.
/datum/unit_test/firelock_lights/proc/process_at(var/obj/machinery/door/firedoor/door, var/temperature)
	for(var/turf/simulated/T in block(run_loc_bottom_left, run_loc_top_right))
		var/datum/gas_mixture/air = T.return_air()
		air.temperature = temperature
		air.update_values()
	door.icon_state = "not redrawn" // update_icon() sets it again
	door.process()
	return door.icon_state != "not redrawn"
