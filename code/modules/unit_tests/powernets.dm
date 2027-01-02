// Rebuilding a powernet must find every cable and machine on it exactly once, however often they are reached.
/datum/unit_test/powernet_rebuild
	var/datum/zLevel/level
	var/old_z_above
	var/old_z_below

/datum/unit_test/powernet_rebuild/Destroy()
	if(level)
		level.z_above = old_z_above
		level.z_below = old_z_below
		level = null
	..()

/datum/unit_test/powernet_rebuild/proc/lay_cable(var/dx, var/dy, var/d1, var/d2)
	var/obj/structure/cable/C = allocate(/obj/structure/cable, get_test_turf(dx, dy))
	C.d1 = d1
	C.d2 = d2
	return C

/datum/unit_test/powernet_rebuild/proc/check_net(var/datum/powernet/PN, var/list/cables, var/list/nodes, var/list/components, var/when)
	if(!PN)
		TEST_FAIL("There is no powernet [when].")
		return
	check_members(PN, PN.cables, cables, "cables", when)
	check_members(PN, PN.nodes, nodes, "machines", when)
	check_members(PN, PN.components, components, "power connections", when)

/datum/unit_test/powernet_rebuild/proc/check_members(var/datum/powernet/PN, var/list/found, var/list/expected, var/what, var/when)
	// The same length with every expected member in it, so nothing is missing, extra or listed twice
	if(found.len != expected.len)
		TEST_FAIL("The powernet has [found.len] [what] instead of [expected.len] [when].")
	for(var/i in 1 to expected.len)
		var/obj/structure/cable/member = expected[i]
		if(!(member in found))
			TEST_FAIL("Number [i] of the [what] is missing from the powernet [when].")
		if(member.powernet != PN)
			TEST_FAIL("Number [i] of the [what] doesn't point to the powernet [when].")

/datum/unit_test/powernet_rebuild/start()
	// Link the level to itself, so that a cable going up meets one that comes from below on the same turf
	level = map.zLevels[run_loc_bottom_left.z]
	old_z_above = level.z_above
	old_z_below = level.z_below
	level.z_above = run_loc_bottom_left.z
	level.z_below = run_loc_bottom_left.z

	// A loop, whose cables are all reached from two sides
	var/obj/structure/cable/corner = lay_cable(1, 1, NORTH, EAST)
	var/list/loop = list(corner, lay_cable(2, 1, NORTH, WEST), lay_cable(1, 2, SOUTH, EAST), lay_cable(2, 2, SOUTH, WEST))
	var/obj/structure/cable/link = lay_cable(2, 2, SOUTH, EAST)
	// Three knots on one turf, which all reach the machines on it
	var/list/branch = list(lay_cable(3, 2, 0, WEST), lay_cable(3, 2, 0, EAST), lay_cable(3, 2, 0, NORTHEAST))
	branch += lay_cable(4, 2, 0, WEST)
	// Diagonals, corner to corner and across the sides of the turf between them
	branch += list(lay_cable(4, 3, 0, SOUTHWEST), lay_cable(4, 3, 0, NORTHEAST), lay_cable(4, 4, 0, SOUTHEAST))
	// Up to the next level
	branch += list(lay_cable(4, 4, 0, UP), lay_cable(4, 4, DOWN, EAST), lay_cable(5, 4, 0, WEST))
	var/obj/structure/cable/separate = lay_cable(7, 7, 0, NORTH)

	var/list/machines = list(
		allocate(/obj/machinery/power, get_test_turf(3, 2)),
		allocate(/obj/machinery/power, get_test_turf(3, 2)),
		allocate(/obj/machinery/power, get_test_turf(5, 4)))
	var/list/connections = list(allocate(/datum/power_connection, allocate(/obj/structure/closet/crate, get_test_turf(3, 2))))
	var/obj/machinery/power/loose = allocate(/obj/machinery/power, get_test_turf(3, 2))
	loose.anchored = FALSE
	var/obj/machinery/power/knotless = allocate(/obj/machinery/power, get_test_turf(1, 1))
	var/obj/machinery/power/elsewhere = allocate(/obj/machinery/power, get_test_turf(7, 7))

	corner.rebuild_from()
	check_net(corner.powernet, loop + link + branch, machines, connections, "after it was first built")
	TEST_ASSERT_NULL(loose.powernet, "An unanchored machine was connected to the powernet.")
	TEST_ASSERT_NULL(knotless.powernet, "A machine on a turf without a knot was connected to the powernet.")

	separate.rebuild_from()
	check_net(separate.powernet, list(separate), list(elsewhere), list(), "on a knot that touches nothing")

	// Cut the network in two
	corner.powernet.avail = 1000
	qdel(link)
	var/obj/structure/cable/knot = branch[1]
	check_net(corner.get_powernet(), loop, list(), list(), "after the loop was cut off")
	check_net(knot.get_powernet(), branch, machines, connections, "after the branch was cut off")
	TEST_ASSERT_EQUAL(corner.avail(), 1000, "The loop lost its power when the cable was cut.")
	TEST_ASSERT_EQUAL(knot.avail(), 1000, "The branch lost its power when the cable was cut.")

	// Smooth a knot into a cable that passes the turf's centre, as laying cable on it does. The cable going up from that
	// centre and everything past it must leave the powernet they are still on for one of their own.
	var/obj/structure/cable/smoothed = branch[7]
	var/obj/structure/cable/split_off = branch[8]
	smoothed.d1 = NORTH
	smoothed.denode()
	check_net(smoothed.powernet, branch.Copy(1, 8), machines.Copy(1, 3), connections, "after one of its knots was smoothed")
	check_net(split_off.powernet, branch.Copy(8), machines.Copy(3), list(), "after it was split off by smoothing a knot")
	TEST_ASSERT_EQUAL(smoothed.avail(), 1000, "The branch lost its power when one of its knots was smoothed.")
