/datum/unit_test/mob_deletion
	abstract_type = /datum/unit_test/mob_deletion

/// A transmogrified mob holds its original and is held by it, so each used to delete the other until the stack limit.
/datum/unit_test/mob_deletion/transmogrified/start()
	for(var/delete_original in list(FALSE, TRUE))
		var/mob/original = allocate(/mob/living/carbon/human)
		var/mob/new_form = original.transmogrify(/mob/living/simple_animal/corgi)
		var/obj/container = new_form.transmogged_from
		qdel(delete_original ? original : new_form)
		TEST_ASSERT(new_form.gcDestroyed, "the new form was left behind")
		TEST_ASSERT(original.gcDestroyed, "the original was left behind")
		TEST_ASSERT(container.gcDestroyed, "the original's container was left behind")

/// An astral projection has to end when its body is nowhere, like when it is on another z-level.
/datum/unit_test/mob_deletion/projection_without_body/start()
	var/mob/living/simple_animal/astral_projection/projection = allocate(/mob/living/simple_animal/astral_projection)
	projection.anchor = allocate(/mob/living/carbon/human)
	projection.anchor.forceMove(null)
	projection.Life()
	sleep(world.tick_lag) // death() spawns the rest
	TEST_ASSERT(projection.projection_destroyed, "the projection went on without its body")

/// The upgrades of a robot module are types, which can't be deleted.
/datum/unit_test/mob_deletion/upgraded_robot/start()
	var/mob/living/silicon/robot/robot = allocate(/mob/living/silicon/robot)
	robot.pick_module(ENGINEERING_MODULE)
	robot.install_upgrade(robot, /obj/item/borg/upgrade/vtec)
	TEST_ASSERT(robot.module.upgrades.len, "the upgrade was not installed")
	qdel(robot)

/// A mob's weakref is shared by everything that points to it, so a deleted mob must leave those of its last attackers alone.
/datum/unit_test/mob_deletion/shared_weakrefs/start()
	var/mob/living/simple_animal/hostile/carp/pet = allocate(/mob/living/simple_animal/hostile/carp)
	var/mob/living/carbon/human/owner = allocate(/mob/living/carbon/human)
	TEST_ASSERT(pet.CanAttack(owner), "an untamed carp can't attack a human, so this test proves nothing")
	pet.friends += makeweakref(owner)
	TEST_ASSERT(!pet.CanAttack(owner), "a tamed carp can attack its owner")
	for(var/name in list("last_thrown_by", "last_bumped_by", "lastassailant"))
		var/mob/victim = allocate(/mob/living/carbon/human)
		victim.vars[name] = makeweakref(owner)
		qdel(victim)
		TEST_ASSERT_NULL(victim.vars[name], "a deleted mob's [name]")
		TEST_ASSERT(!pet.CanAttack(owner), "a tamed carp forgot its owner when a mob with them as [name] was deleted")

/datum/unit_test/mob_deletion/hud_users/start()
	var/list/user_lists = list("medical" = med_hud_users, "security" = sec_hud_users, "diagnostic" = diagnostic_hud_users, "wage" = wage_hud_users)
	var/mob/user = allocate(/mob/living/carbon/human)
	for(var/name in user_lists)
		user_lists[name] += user
	qdel(user)
	for(var/name in user_lists)
		TEST_ASSERT(!(user in user_lists[name]), "a deleted mob is still a user of the [name] HUD")
