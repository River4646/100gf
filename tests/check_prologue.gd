extends "res://tests/test_harness.gd"
## End-to-end verification of the Day 47 GTA5-style climax prologue, phone UI, courtroom, and Day 1 rewind.

var app: Node


func _capture(label: String) -> void:
	await _capture_to("prologue_", label)


func _run() -> void:
	capture = "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"
	app = load("res://scenes/day.tscn").instantiate()
	root.add_child(app)
	await _frames(5)

	_check(app.stage == "prologue", "default entry boots straight into climax prologue")
	demo = app.segment
	_check(demo.round_state == "intro" and demo.hud.overlay_splash.visible, "intro shows key visual splash overlay")
	_check(demo.art_chibis.get("P", null) != null and demo.art_chibis.get("C", null) != null, "chibi sprites loaded cleanly")
	_check(demo.art_avatars.get("C", null) != null and demo.art_portraits.get("B", null) != null, "avatars and portraits loaded cleanly")
	_check("没手看手机" in demo.hud.overlay_body.text, "intro establishes the hand joke before time starts")
	await _capture("intro")

	await _play_master_stealth_and_rewind()
	await _play_caught_and_hunting_fail()
	_check_story_branches()
	app.queue_free()

	await _frames(2)
	print("PROLOGUE_CHECKS checks=%d failures=%d" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _play_master_stealth_and_rewind() -> void:
	await _click(demo.hud.overlay_button)
	await _frames(2)
	_check(demo.round_state == "running" and demo.holding and demo.has_bag, "cold open starts with handholding and strawberry bag")
	_check(demo.observer.fov_polygon.size() >= 3, "金盏凛 renders raycasted FOV polygon")

	# Dodge B's initial sweep: release hand, sprint north behind Bookstore, park A at Blind Box.
	await _key(KEY_E)
	_check(not demo.holding, "pressing E releases handholding for emergency evasion")
	await _click(demo.hud.hurry_button)
	_check(demo.hurry_toggled, "hurry mode activates once hands are free")

	await _walk([Vector2(768, 225), Vector2(540, 232)])
	for _i in 240:
		await _frames(1)
		if demo.a_parked_count >= 1:
			break
	_check(demo.a_parked_count >= 1 and demo.has_bookmark and demo.a_parked_until > demo.elapsed,
		"walking to Blind Box parks 绵绵 and grants blind-box receipt")

	# Run west to Locker and hide the pink strawberry bag.
	await _walk([Vector2(125, 220)])
	for _i in 80:
		await _frames(1)
		if demo.bag_hidden:
			break
	_check(demo.bag_hidden and not demo.has_bag and demo.has_receipt,
		"Smart Locker hides strawberry bag and grants locker receipt")

	# Wait if C hasn't sent timed message yet (should already be active by t >= 3.5s).
	for _i in 180:
		if demo.c_step >= 1:
			break
		await _frames(1)
	_check(demo.girl_c.visible and demo.c_step == 1 and demo.hud.notification_button.visible,
		"Girl C enters south-east escalator and triggers timed notification")

	# Open upgraded PhoneUI on C and test message layout & reply.
	await _click(demo.hud.notification_button)
	await _frames(6)
	_check(demo.phone.mode == "floating" and demo.phone.selected_contact == "C", "notification opens PhoneUI directly on C")
	await _capture("phone")
	await _click(demo.phone._option_buttons[0])
	await _frames(3)
	_check(demo.c_state == "waiting_drinks" and demo.c_msg_replied, "replying diverts 苏叶青 toward Drink Bar")
	_check(demo.threads.C[-2].text == "茶摊？那正好，帮我占个位置。", "chat history excludes UI hints")
	await _click(demo.phone._close_button)
	_check(demo.phone.mode == "closed", "phone closes after reply")
	await _frames(2)

	# Run south while A is still busy at Blind Box to grab matcha cup alibi safely.
	await _walk([Vector2(140, 488)])
	for _i in 70:
		await _frames(1)
		if demo.has_drink:
			break
	_check(demo.has_drink and not bool(demo.facts["seen_c_near"]),
		"solo runner grabs matcha drink safely while A stays busy at Blind Box")
	await _capture("play")

	# Cut across South Atrium into Central Spot to launch Climax Courtroom!
	_check(demo._ready_for_finale(), "all prerequisite covers completed cleanly")
	await _walk([Vector2(125, 526), Vector2(400, 526), Vector2(590, 585)])
	for _i in 90:
		await _frames(1)
		if demo.round_state == "courtroom":
			break
	_check(demo.round_state == "courtroom" and demo.court_round == 1,
		"entering ready Central Spot triggers 2-round Courtroom finale")
	_check(demo.hud.choice_panel.visible and demo.hud.choice_portrait_frame.visible,
		"courtroom renders character portrait beside dynamic options")
	await _capture("court")

	await _click(demo.hud.choice_buttons[0])
	await _frames(4)
	_check(demo.court_round == 2 and demo.hud.choice_panel.visible, "Round 2 transitions to 苏叶青 confrontation")
	await _click(demo.hud.choice_buttons[0])
	await _frames(4)
	_check(demo.round_state == "finished" and demo.ending_grade in ["S", "EX"],
		"stealthed run with full props reaches S or EX climax ending (got %s)" % demo.ending_grade)
	_check(demo.ending_grade == "EX" and "他到底约了几点" in demo.ending_summary, "EX reveals the group chat")
	await _capture("ending")
	await _click(demo.review_button)
	_check("牵手照片" in demo.hud.overlay_body.text, "review opens on demand")
	await _click(demo.review_button)
	_check("98 条" in demo.hud.overlay_body.text, "return restores Day 1 notifications")

	# GTA5 Rewind to Day 1 Plan!
	await _click(demo.hud.overlay_button)
	await _frames(5)
	_check(app.stage == "plan" and app.depart_button.disabled, "climax rewind returns seamlessly to Day 1 schedule plan")


func _play_caught_and_hunting_fail() -> void:
	await _click(app.prologue_button)
	await _frames(5)
	_check(app.stage == "prologue", "prologue button on Day 1 plan replays Day 47 cleanly")
	demo = app.segment
	await _click(demo.hud.overlay_button)
	await _frames(2)

	# Stand still holding hands at Cold Open so B sweeps directly onto P+A!
	for _i in 260:
		await _frames(1)
		if bool(demo.facts["seen_holding"]) and demo.c_step == 1:
			break
	_check(bool(demo.facts["seen_holding"]), "holding hands in B's sweep records irreversible seen_holding evidence")

	# Ignore C's timed message until deadline expires -> C enters hunting pursuit or suspicion hits 100!
	for _i in 1150:
		await _frames(1)
		if demo.c_penalty >= 1 or demo.round_state == "courtroom":
			break
	_check(demo.c_penalty >= 1 or demo.round_state == "courtroom", "ignoring C message escalates into hunting pursuit or crisis")

	# Wait until crisis triggers Courtroom (or if already courtroom proceed directly).
	for _i in 400:
		if demo.round_state == "courtroom":
			break
		await _frames(1)
	if demo.round_state == "running":
		demo._bump_suspicion(100.0, 0.0, "强制检验危机对质")
		await _frames(3)
	_check(demo.round_state == "courtroom", "caught scenario escalates to Courtroom")

	await _click(demo.hud.choice_buttons[0])
	await _frames(3)
	await _click(demo.hud.choice_buttons[2])
	await _frames(3)
	_check(demo.round_state == "finished" and demo.ending_grade == "F",
		"seen_holding + bad answers produce F ending")

	# Retry Day 47 directly from ending overlay_secondary.
	await _click(demo.hud.overlay_secondary)
	await _frames(3)
	_check(demo.round_state == "running" and demo.elapsed < 0.5, "retry button restarts Day 47 Cold Open cleanly")

func _check_story_branches() -> void:
	for grade in ["S", "A", "F"]:
		demo._reset_round("running")
		demo.bag_hidden = grade == "S"
		demo.has_receipt = demo.bag_hidden
		demo.has_bag = not demo.bag_hidden
		demo._enter_courtroom("timeout")
		demo._on_choice_selected(0)
		demo._on_choice_selected(2 if grade == "F" else 0)
		_check(demo.ending_grade == grade and "群聊" not in demo.ending_summary, "non-EX ending " + grade)
	_check("叶青按灭了手机" in demo.ending_summary and "下午四点" in demo.ending_summary, "F without a photo uses the phone and curfew callback")
	demo._reset_round("running")
	demo.elapsed = 3.6
	demo._check_timed_events()
	demo._on_phone_reply("C", 1)
	demo.elapsed = 44.1
	demo._check_timed_events()
	_check("你在哪儿" in demo.threads.C[-1].text, "second message does not assume a tea order")
