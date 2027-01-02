// Wind between zones, and what it does to the things in them. See /connection_edge/proc/flow().

/datum/unit_test/airflow
	abstract_type = /datum/unit_test/airflow
	var/list/zone/zones = list()
	var/connection_edge/edge
	var/old_airflow_push

/datum/unit_test/airflow/New()
	..()
	old_airflow_push = zas_settings.Get(/datum/ZAS_Setting/airflow_push)
	zas_settings.Set(/datum/ZAS_Setting/airflow_push, TRUE)

/datum/unit_test/airflow/Destroy()
	zas_settings.Set(/datum/ZAS_Setting/airflow_push, old_airflow_push)
	edge?.erase()
	edge = null
	for(var/zone/Z in zones)
		Z.c_invalidate()
	zones = null
	return ..()

/datum/unit_test/airflow/proc/make_air(var/pressure, var/datum/gas_mixture/air = new)
	air.volume = CELL_VOLUME
	air.temperature = T20C
	air[GAS_NITROGEN] = pressure * air.volume / (R_IDEAL_GAS_EQUATION * air.temperature)
	air.update_values()
	return air

// A zone of its own that spans columns first to last of the test area. The turfs don't know about it, so the real air is left alone.
/datum/unit_test/airflow/proc/make_zone(var/first, var/last, var/pressure)
	var/zone/wind_test/Z = new
	zones += Z
	for(var/turf/T in block(get_test_turf(first, 0), get_test_turf(last, 8)))
		Z.contents += T
	make_air(pressure, Z.air)
	return Z

// Joins two zones, or a zone and outside air, at the middle of the test area.
/datum/unit_test/airflow/proc/join(var/zone/A, var/B)
	edge?.erase()
	if(istype(B, /zone))
		edge = new /connection_edge/zone(A, B)
	else
		var/connection_edge/unsimulated/outside = new(A, null)
		outside.air = B
		edge = outside
	edge.coefficient = 1
	edge.connecting_turfs += get_test_centre()

// Someone the wind can knock over and move right away. The cooldowns would protect them if the tests ran just after the server started.
/datum/unit_test/airflow/proc/make_human(var/dx, var/dy)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, get_test_turf(dx, dy))
	H.last_airflow_stun = -INFINITY
	H.last_airflow = -INFINITY
	return H

/zone/wind_test
	var/times_listed = 0

/zone/wind_test/movables()
	times_listed++
	return ..()

// Remembers how it was pushed instead of flying off
/obj/item/wind_test
	w_class = W_CLASS_MEDIUM
	var/push = 0
	var/turf/opening
	var/wind = 0

/obj/item/wind_test/GotoAirflowDest(n)
	push = n
	opening = airflow_dest

/obj/item/wind_test/wind_act(differential, connecting_turfs)
	wind = differential

// Wind pulls things on its high-pressure side to the opening, and pushes things on the other side away from it just as hard
/datum/unit_test/airflow/between_zones/start()
	for(var/west_pressure in list(300, 0))
		var/obj/item/wind_test/west = allocate(/obj/item/wind_test, get_test_turf(2, 4))
		var/obj/item/wind_test/east = allocate(/obj/item/wind_test, get_test_turf(6, 4))
		var/mob/living/carbon/human/west_human = make_human(2, 2)
		var/mob/living/carbon/human/east_human = make_human(6, 2)
		join(make_zone(0, 3, west_pressure), make_zone(4, 8, 300 - west_pressure))
		edge.tick()

		var/obj/item/wind_test/high = west_pressure ? west : east
		var/obj/item/wind_test/low = west_pressure ? east : west
		TEST_ASSERT(high.push > 0, "An item on the high-pressure side wasn't pulled to the opening.")
		TEST_ASSERT(low.push < 0, "An item on the low-pressure side wasn't pushed away from the opening.")
		TEST_ASSERT_EQUAL(low.push, -high.push, "The two sides weren't pushed equally hard.")
		TEST_ASSERT_EQUAL(low.opening, get_test_centre(), "An item was pushed away from something other than the opening.")
		for(var/mob/living/carbon/human/H in list(west_human, east_human))
			var/side = (H == west_human) == (west_pressure > 0) ? "high" : "low"
			TEST_ASSERT(H.knockdown > 0, "Someone on the [side]-pressure side wasn't knocked over.")
			TEST_ASSERT(H.airflow_speed > 0, "Someone on the [side]-pressure side wasn't moved.")

// Things the same distance from the opening fly off equally fast, whichever side they're on
/datum/unit_test/airflow/speeds/start()
	var/obj/item/weapon/extinguisher/west = allocate(/obj/item/weapon/extinguisher, get_test_turf(2, 4))
	var/obj/item/weapon/extinguisher/east = allocate(/obj/item/weapon/extinguisher, get_test_turf(6, 4))
	join(make_zone(0, 3, 300), make_zone(4, 8, 0))
	for(var/obj/item/I in list(west, east))
		I.last_airflow = -INFINITY
	edge.flow(edge.A, 40)
	var/connection_edge/zone/between = edge
	edge.flow(between.B, -40)
	TEST_ASSERT(west.airflow_speed > 1, "An item on the high-pressure side wasn't moved.")
	TEST_ASSERT_EQUAL(east.airflow_speed, west.airflow_speed, "Items on the two sides didn't fly equally fast.")

// Air rushes out to space and pulls things along, but air that rushes in from outside pushes them away
/datum/unit_test/airflow/outside/start()
	var/obj/item/wind_test/item = allocate(/obj/item/wind_test, get_test_turf(2, 4))
	join(make_zone(0, 3, 300), make_air(0))
	edge.tick()
	TEST_ASSERT(item.push > 0, "An item wasn't pulled to an opening that air rushes out of.")
	TEST_ASSERT(item.wind > 0, "The wind out of an opening blew the wrong way.")

	join(make_zone(0, 3, 0), make_air(300))
	edge.tick()
	TEST_ASSERT(item.push < 0, "An item wasn't pushed away from an opening that air rushes in from.")
	TEST_ASSERT(item.wind < 0, "The wind in from an opening blew the wrong way.")

// A difference too small to move something on one side doesn't move it on the other either
/datum/unit_test/airflow/thresholds/start()
	var/obj/item/wind_test/item = allocate(/obj/item/wind_test, get_test_turf(2, 4))
	var/mob/living/carbon/human/H = make_human(2, 2)
	join(make_zone(0, 3, 0), make_air(100))
	var/pressure = zas_settings.Get(/datum/ZAS_Setting/airflow_light_pressure)
	for(var/way in list(1, -1))
		item.push = 0
		edge.flow(edge.A, (pressure - 1) * way)
		TEST_ASSERT_EQUAL(item.push, 0, "An item was moved by too little wind.")
		edge.flow(edge.A, pressure * way)
		TEST_ASSERT_EQUAL(item.push, pressure * way / 10, "An item wasn't moved by just enough wind.")
	TEST_ASSERT_EQUAL(H.knockdown, 0, "Someone was knocked over by too little wind.")
	TEST_ASSERT_EQUAL(H.airflow_speed, 0, "Someone was moved by too little wind.")

// With airflow_push off nothing moves, and no time is spent on listing what could
/datum/unit_test/airflow/push_off/start()
	zas_settings.Set(/datum/ZAS_Setting/airflow_push, FALSE)
	var/obj/item/wind_test/item = allocate(/obj/item/wind_test, get_test_turf(2, 4))
	var/zone/wind_test/west = make_zone(0, 3, 300)
	var/zone/wind_test/east = make_zone(4, 8, 0)
	join(west, east)
	edge.tick()
	join(west, make_air(0))
	edge.tick()
	TEST_ASSERT_EQUAL(item.push, 0, "An item was moved with airflow_push off.")
	TEST_ASSERT_EQUAL(west.times_listed + east.times_listed, 0, "The contents of a zone were listed with airflow_push off.")

/obj/item/weapon/grown/dandelion/wind_test
	var/turf/sown

/obj/item/weapon/grown/dandelion/wind_test/sow_trays(turf/T)
	sown = T

// Seeds land where the wind carries them, not upwind
/datum/unit_test/airflow/seeds/start()
	var/obj/item/weapon/grown/dandelion/wind_test/dandelion = allocate(/obj/item/weapon/grown/dandelion/wind_test, get_test_turf(6, 4))
	dandelion.seeds_left = 10
	dandelion.wind_act(100, list(get_test_centre()))
	TEST_ASSERT_EQUAL(dandelion.sown, get_test_turf(5, 4), "Seeds on the high-pressure side didn't blow towards the opening.")
	dandelion.wind_act(-100, list(get_test_centre()))
	TEST_ASSERT_EQUAL(dandelion.sown, get_test_turf(7, 4), "Seeds on the low-pressure side didn't blow away from the opening.")
