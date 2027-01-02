// Whispering (/mob/living/whisper()), by the Whisper verb and by say's ":w" prefix, and how far speech carries.
// Everything is said next to an item that keeps what it heard.

/obj/item/unit_test_whisper_ear
	name = "ear"
	flags = HEAR
	var/list/heard = list()
	var/list/heard_languages = list()

/obj/item/unit_test_whisper_ear/Hear(datum/speech/speech, rendered_speech = "")
	heard += speech.message
	heard_languages += speech.language

/// Changes its holder's speech in a way that shows how often it did
/obj/item/unit_test_speech_effect
	name = "speech effect"

/obj/item/unit_test_speech_effect/affect_speech(datum/speech/speech, mob/living/L)
	speech.message += "~"

/// Keeps how far its speech would carry instead of sending it
/mob/living/unit_test_range_speaker
	var/sent_range

/mob/living/unit_test_range_speaker/send_speech(datum/speech/speech, message_range = 7, bubble_type)
	sent_range = message_range

/datum/unit_test/whispers
	abstract_type = /datum/unit_test/whispers
	var/mob/living/carbon/human/speaker
	var/obj/item/unit_test_whisper_ear/ear
	/// One the speaker knows but doesn't speak by default
	var/datum/language/known
	/// One the speaker doesn't know
	var/datum/language/unknown

/datum/unit_test/whispers/proc/set_up()
	speaker = EASY_ALLOCATE()
	ear = allocate(/obj/item/unit_test_whisper_ear, get_test_turf(1, 0))
	for(var/language_name in all_languages)
		var/datum/language/L = all_languages[language_name]
		if((L.flags & (RESTRICTED|NONORAL)) || speaker.can_speak_lang(L))
			continue
		if(!known)
			known = L
		else
			unknown = L
			break
	TEST_ASSERT(known && unknown, "not enough languages to test with")
	speaker.add_language(known.name)

/// Checks that the last thing heard was this, in this language, then forgets it
/datum/unit_test/whispers/proc/check_heard(what, message, datum/language/language)
	TEST_ASSERT_EQUAL(ear.heard.len, 1, "[what] was heard the wrong number of times.")
	TEST_ASSERT_EQUAL(ear.heard[1], message, "[what] was heard wrong.")
	TEST_ASSERT_EQUAL(ear.heard_languages[1], language, "[what] was heard in the wrong language.")
	ear.heard.Cut()
	ear.heard_languages.Cut()

/// Puts the speaker in the state in which a whisper is their last words
/datum/unit_test/whispers/proc/make_critical()
	speaker.health = -50
	speaker.stat = UNCONSCIOUS
	TEST_ASSERT(speaker.InCritical(), "the speaker is not in critical condition")

// A whisper is spoken in the language picked by its prefix, and nobody hears the prefix.
/datum/unit_test/whispers/language_prefix/start()
	set_up()
	var/datum/language/default = speaker.get_default_language()
	TEST_ASSERT(default != known, "the speaker already speaks [known.name] by default")

	speaker.say(":w:[known.key]hello there")
	check_heard("a whisper through say", "hello there", known)
	speaker.say(":w :[known.key]hello there")
	check_heard("a whisper through say with a space before its language", "hello there", known)
	speaker.whisper_verb(":[known.key] hello there")
	check_heard("a whisper by the verb", "hello there", known)

	speaker.say(":w:[unknown.key]hello there")
	check_heard("a whisper through say in a language the speaker doesn't know", "hello there", default)
	speaker.whisper_verb(":[unknown.key]hello there")
	check_heard("a whisper by the verb in a language the speaker doesn't know", "hello there", default)

	speaker.say(":whello there")
	check_heard("a whisper through say without a language", "hello there", default)
	speaker.whisper_verb("hello there")
	check_heard("a whisper by the verb without a language", "hello there", default)

// Whatever changes the speaker's speech changes a whisper once.
/datum/unit_test/whispers/effects_apply_once/start()
	set_up()
	speaker.put_in_hands(allocate(/obj/item/unit_test_speech_effect))
	var/datum/language/default = speaker.get_default_language()

	speaker.say("hello there")
	check_heard("speech", "Hello there~", default)
	speaker.say(":whello there")
	check_heard("a whisper through say", "hello there~", default)
	speaker.whisper_verb("hello there")
	check_heard("a whisper by the verb", "hello there~", default)

// Last words keep the language, take the speaker's speech effects once, and kill.
/datum/unit_test/whispers/last_words/start()
	set_up()
	speaker.put_in_hands(allocate(/obj/item/unit_test_speech_effect))
	make_critical()

	speaker.say(":w:[known.key]hello")
	TEST_ASSERT_EQUAL(ear.heard.len, 1, "Last words were heard the wrong number of times.")
	// Each word has a chance to be lost to an ellipsis
	TEST_ASSERT(ear.heard[1] == "hello~..." || ear.heard[1] == "...", "last words were heard as \"[ear.heard[1]]\"")
	TEST_ASSERT_EQUAL(ear.heard_languages[1], known, "Last words were heard in the wrong language.")
	TEST_ASSERT(speaker.isDead(), "the speaker survived their last words")

// A muzzle works on whispers too, however they are made.
/datum/unit_test/whispers/muzzles/start()
	set_up()
	var/obj/item/muzzle = allocate(/obj/item/weapon/reagent_containers/glass/rag)
	speaker.equip_to_slot(muzzle, slot_wear_mask)
	TEST_ASSERT_EQUAL(speaker.is_muzzled(), MUZZLE_SOFT, "The rag does not muffle the speaker.")
	speaker.say(":whello")
	speaker.whisper_verb("hello")
	TEST_ASSERT_EQUAL(ear.heard.len, 2, "Muffled whispers were heard the wrong number of times.")
	for(var/message in ear.heard)
		TEST_ASSERT(!findtext(message, "hello"), "a whisper through a rag was heard clearly: \"[message]\"")
	ear.heard.Cut()

	speaker.drop_from_inventory(muzzle)
	speaker.equip_to_slot(allocate(/obj/item/clothing/mask/muzzle), slot_wear_mask)
	TEST_ASSERT_EQUAL(speaker.is_muzzled(), MUZZLE_HARD, "The muzzle does not silence the speaker.")
	speaker.say(":whello")
	speaker.whisper_verb("hello")
	TEST_ASSERT_EQUAL(ear.heard.len, 0, "A muzzled whisper was heard.")

// A message ending in "!" carries one tile further.
/datum/unit_test/whispers/shouting_carries_further/start()
	var/mob/living/unit_test_range_speaker/shouter = allocate(/mob/living/unit_test_range_speaker)
	shouter.say("hello there")
	TEST_ASSERT_EQUAL(shouter.sent_range, SPEECH_RANGE, "Plain speech carries the wrong distance.")
	shouter.say("hello! there")
	TEST_ASSERT_EQUAL(shouter.sent_range, SPEECH_RANGE, "Speech with a \"!\" in the middle carries the wrong distance.")
	shouter.say("hello there!")
	TEST_ASSERT_EQUAL(shouter.sent_range, SPEECH_RANGE + 1, "Shouting carries the wrong distance.")
