extends "res://tests/test_harness.gd"
## Task 004 integration: movement actions plus visible buttons; no legacy option keys.


func _capture(label: String) -> void:
	await _capture_to("demo004_", label)


func _record(label: String) -> void:
	_record_case(label, "case")


func _finish_report() -> void:
	_release()
	var headless := DisplayServer.get_name() == "headless"
	var report := {"input": "headless button callbacks only" if headless else "rendered mouse", "checks": checks, "failures": failures, "cases": records}
	var suffix := "_headless" if headless else ""
	var file := FileAccess.open("res://artifacts/demo004_results" + suffix + ".json", FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	demo.queue_free()
	await process_frame
	print("CONTROLS_CHECKS checks=%d failures=%d" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _run() -> void:
	capture = "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"
	print("CONTROLS_INPUT " + ("real mouse events; rendered hit testing" if DisplayServer.get_name() != "headless" else "headless visible/enabled button callbacks; mouse hit testing requires rendered run"))
	demo = load("res://scenes/main.tscn").instantiate()
	root.add_child(demo)
	await _frames(4)
	_check(demo.round_state == "intro" and demo.hud.overlay.visible and demo.hud.overlay_body.text.length() < 150,
		"intro gives a short goal with visible practice and skip actions")
	await _capture("intro")
	await _click(demo.hud.overlay_button)
	await _frames(750)
	_check(demo.round_state == "practice" and demo.elapsed == 0 and not demo.b_active and not demo.story.c_sent,
		"practice stays safe and untimed beyond the normal B and C trigger times")
	await _click(demo.hud.hand_button)
	await _click(demo.hud.hurry_button)
	_check(not demo.holding and demo.hurry_toggled, "clicking release and hurry needs no dedicated key")
	await _click(demo.hud.hand_button)
	_check(demo.holding and not demo.hurry_toggled, "clicking hold stops hurry")
	await _to(Vector2(205, 390))
	_release()
	_check(demo.practice_moved and demo.guide.current_key == "practice_start" and demo.elapsed == 0,
		"real movement completes the movement lesson but does not automatically start the date")
	await _capture("practice")
	await _click(demo.hud.notification_button)
	_check(demo.round_state == "running" and demo.elapsed > 0 and demo.guide.enabled
		and demo.ROUND_SECONDS == 75.0 and demo.Story.C_SEND_SECONDS == 6.0
		and demo.story.c_deadline == 18.0 and demo.B_APPEAR_SECONDS == 8.0,
		"click starts the formal timer with the existing 75/6/18/8-second rules")
	if demo.round_state != "running":
		await _finish_report()
		return

	# Default route: positions are never reassigned in this arrival rehearsal.
	await _to(Vector2(390, 390))
	_release()
	_check(demo.window_date.state == "invited" and demo.hud.date_panel.visible, "naturally approaching A's invitation exposes clickable replies")
	await _click(_collapse_button(demo.hud.date_panel))
	await _click(demo.hud.primary_action_button)
	_check(demo.hud.date_panel.visible and demo.window_date.state == "invited", "A's collapsed invitation can be reopened without accepting it")
	await _click(demo.hud.date_buttons[0])
	_check(demo.window_date.state == "watching" and demo.window_date.response == -1 and demo.window_date.progress < 0.3,
		"one click accepts A without also answering her next question")
	if not await _until_elapsed(6.15):
		await _finish_report()
		return
	await _click(demo.hud.notification_button)
	_check(demo.phone.mode == "floating" and demo.phone.selected_contact == "C" and demo.guide.current_key == "c_reply",
		"C notification opens her actual conversation and teaches reply rather than reopening or closing the phone")
	await _click(demo.phone._contact_buttons.A)
	_check(demo.phone.selected_contact == "A" and demo.story.c_reply == -1, "clicking a contact changes the conversation without replying")
	await _click(demo.phone._contact_buttons.C)
	await _capture("phone_floating")
	await _click(demo.phone._full_button)
	var time_start: float = demo.elapsed
	var p_start: Vector2 = demo.player.position
	var a_start: Vector2 = demo.companion.position
	var b_start: Vector2 = demo.observer.position
	Input.action_press("move_up")
	await _frames(108)
	_release()
	await _frames(36)
	_check(demo.phone.mode == "full" and demo.elapsed > time_start + 2.0
		and demo.player.position.distance_to(p_start) > 45 and demo.companion.position.distance_to(a_start) > 45
		and demo.b_active and demo.observer.position.distance_to(b_start) > 2,
		"full phone preserves movement, A following, B patrol, and live time")
	await _capture("phone_full")
	Input.action_press("move_down")
	await _click(demo.phone._full_button)
	await _frames(101)
	_release()
	_check(demo.phone.mode == "floating" and demo.player.position.y > 370, "clicking phone mode does not steal held movement input")
	await _click(demo.phone._option_buttons[0])
	_check(demo.story.c_reply == 0 and not demo.story.c_late and demo.window_date.response == -1,
		"click replies to C on time without answering A")
	await _click(demo.hud.help_button)
	await _click(demo.hud.menu_buttons.review_guide)
	_check(demo.guide.enabled and demo.guide.current_key not in ["c_open", "c_reply", "c_urgent", "c_late"],
		"help replays current guidance without reteaching an already completed C reply")
	await _click(demo.hud.primary_action_button)
	await _capture("a_choice")
	await _click(demo.hud.date_buttons[1])
	await _frames(245)
	_check(demo.window_date.state == "completed" and demo.window_date.response == 1 and demo.window_date.progress >= 4.0,
		"movement and clicks complete A's selected bookmark with real accompaniment")
	await _arrive()
	_check(demo.round_state == "success" and demo.story.c_reply == 0 and not demo.story.c_late
		and demo.window_date.state == "completed" and "金色" in demo.story.summary(demo.elapsed)
		and "B：" in demo.story.summary(demo.elapsed) and "C：" in demo.story.summary(demo.elapsed),
		"default movement-and-click arrival keeps the actual mixed A/B/C results")
	_record("default_mouse_actions_arrival")
	await _capture("summary")
	await _click(demo.hud.overlay_button)
	_check(demo.round_state == "running" and demo.elapsed < 0.2 and not demo.guide.enabled
		and demo.window_date.state == "unseen" and demo.window_date.response == -1
		and not demo.story.c_sent and demo.story.c_reply == -1 and demo.story.b_phase == "none"
		and not demo.story.seen_handholding and demo.suspicion.value == 0 and demo.phone.mode == "closed",
		"result replay resets the world and messages without forcing practice or repeated teaching")

	await _key(KEY_ESCAPE)
	_check(demo.hud.menu_panel.visible and not demo.quit_requested, "idle Escape opens a returnable menu and never exits")
	var before_restart: float = demo.elapsed
	await _click(demo.hud.menu_buttons.restart)
	_check(demo.menu_mode == "confirm_restart" and demo.elapsed >= before_restart, "restart first asks for confirmation without resetting time")
	await _click(demo.hud.menu_buttons.confirm)
	_check(demo.round_state == "running" and demo.elapsed < 0.2 and not demo.guide.enabled, "confirmed restart begins a clean date")
	await _click(demo.hud.help_button)
	await _click(demo.hud.menu_buttons.exit)
	_check(demo.menu_mode == "confirm_exit" and not demo.quit_requested, "first exit click is only a confirmation")
	await _key(KEY_ESCAPE)
	_check(not demo.hud.menu_panel.visible and not demo.quit_requested and demo.round_state == "running", "Escape cancels exit without closing the game")

	# Isolated encounter placement: only B is placed near the real moving pair.
	if not await _until_elapsed(6.15):
		await _finish_report()
		return
	await _click(demo.hud.notification_button)
	await _click(demo.phone._option_buttons[2])
	await _click(demo.phone._close_button)
	if not await _until_elapsed(8.1):
		await _finish_report()
		return
	demo.observer.position = demo.player.position + Vector2(70, 0)
	await _frames(5)
	await _click(demo.hud.secondary_action_button)
	_check(demo.story.b_phase == "face" and demo.hud.choice_panel.visible and demo.hud.choice_buttons.size() == 3
		and demo.story.b_reply == -1 and demo.story.seen_handholding,
		"visible talk action opens B's three choices using actual historical sighting without an automatic answer")
	await _click(_collapse_button(demo.hud.choice_panel))
	await _click(demo.hud.secondary_action_button)
	_check(demo.hud.choice_panel.visible and demo.story.question_count == 1, "B's collapsed panel reopens without generating another question")
	await _capture("b_face")
	var suspicion_before: float = demo.suspicion.value
	await _click(demo.hud.choice_buttons[2])
	_check(demo.story.b_phase == "await_message" and demo.story.seen_handholding and demo.suspicion.value >= suspicion_before,
		"clicking leave preserves evidence and does not erase suspicion")
	await _frames(130)
	await _click(demo.hud.notification_button)
	_check(demo.phone.selected_contact == "B" and demo.phone.mode == "floating" and demo.story.followup_count == 1,
		"B's single followup notification directly opens her conversation")
	await _click(demo.phone._option_buttons[0])
	_check(demo.story.b_phase == "resolved" and demo.story.question_count == 1
		and demo.story.seen_handholding and demo.suspicion.retained_floor == 70.0
		and "矛盾" in demo.story.b_feedback,
		"clicked phone explanation still respects historical handholding")
	await _capture("b_phone")
	await _click(demo.phone._close_button)
	_record("directed_b_placement_and_mouse_choices")
	await _arrive()
	_check(demo.round_state == "success", "the interaction remains escapable and the date can still arrive")
	await _click(demo.hud.overlay_secondary)
	_check(demo.round_state == "practice" and demo.elapsed == 0 and demo.guide.enabled,
		"result offers an explicit way to repeat the untimed practice")
	await _click(demo.hud.guide_dismiss_button)
	_check(demo.round_state == "running" and not demo.guide.enabled and demo.elapsed < 0.2,
		"practice can be skipped directly into the formal date")
	demo.reset_round(false)
	await _click(demo.hud.overlay_secondary)
	_check(demo.round_state == "running" and not demo.guide.enabled and demo.elapsed < 0.2,
		"intro skip starts a clean date with visible actions and no tutorial")
	await _finish_report()
