extends "res://tests/test_harness.gd"
## Core scene regression through movement and visible button callbacks.


func _capture(label: String) -> void:
	await _capture_to("demo004_core_", label)


func _record(label: String) -> void:
	_record_case(label, "branch")


func _run() -> void:
	capture = "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"
	demo = load("res://scenes/main.tscn").instantiate()
	root.add_child(demo)
	await _frames(3)
	await _capture("intro")
	await _click(demo.hud.overlay_secondary, false)
	await _frames(345)
	_check(not demo.story.c_sent, "C is not sent before the scheduled moment")
	await _frames(45)
	_check(demo.story.c_sent and demo.story.phone_data(demo.elapsed).unread.C == 1, "C arrives before normal arrival with unread notification")
	await _click(demo.hud.notification_button, false)
	await _frames(5)
	_check(demo.phone.mode == "floating" and demo.story.phone_data(demo.elapsed).unread.C == 0, "opening C reads the same shared phone record")
	_check(demo.phone._panel.get_global_rect().end.y <= 661 and demo.phone._option_buttons[2].get_global_rect().end.y <= 661, "floating reply buttons fit inside the visible phone")
	await _capture("floating")
	var before: float = demo.elapsed
	var start: Vector2 = demo.player.position
	var a_start: Vector2 = demo.companion.position
	Input.action_press("move_right")
	await _frames(120)
	_release()
	_check(demo.elapsed > before + 1.9 and demo.player.position.x > start.x + 100 and demo.companion.position != a_start and demo.b_active and demo.observer.position != demo.B_ROUTE[0], "floating phone keeps timer, movement, A and B running")
	await _key(KEY_1)
	await _key(KEY_R)
	_check(demo.holding and demo.story.c_reply == -1 and demo.elapsed > before, "removed keys cannot answer a message or restart")
	await _click(demo.phone._full_button, false)
	before = demo.elapsed
	Input.action_press("move_up")
	await _frames(90)
	_release()
	_check(demo.phone.mode == "full" and demo.elapsed > before + 1.4 and demo.player.position.y < start.y - 60, "full phone keeps movement and world time running")
	await _capture("full")
	await _click(demo.phone._option_buttons[0], false)
	_check(demo.story.c_reply == 0 and not demo.story.c_late, "visible option chooses timely C reply in full mode")
	var shared_count: int = demo.story.phone_data(demo.elapsed).threads.C.size()
	await _click(demo.phone._full_button, false)
	_check(demo.phone.mode == "floating" and demo.story.phone_data(demo.elapsed).threads.C.size() == shared_count, "mode switch preserves shared chat and reply")
	await _click(demo.phone._close_button, false)
	_record("timely_reply")

	await _reset()
	await _frames(1140)
	_check(demo.story.c_late and demo.round_state == "running", "C expiry is explicit and does not end the date")
	await _click(demo.hud.notification_button, false)
	await _click(demo.phone._option_buttons[1], false)
	_check(demo.story.c_reply == 1 and demo.story.c_late and demo.story.summary(demo.elapsed).contains("逾期补回"), "late reply keeps its missed-deadline consequence")
	await _capture("late_reply")
	_record("late_reply")

	# Isolated finish setup: verify exact reporting when a deadline is still open.
	await _reset()
	await _frames(420)
	demo.player.position = Vector2(1120, 390)
	demo.companion.position = Vector2(1120, 426)
	await _frames(3)
	_check(demo.round_state == "success" and demo.story.summary(demo.elapsed).contains("未处理／尚未到期"), "arrival before deadline reports unhandled, not overdue")
	await _capture("early_summary")

	# Proactive contact without intimate evidence uses the same conversation.
	await _reset()
	await _frames(480)
	demo.holding = false
	demo.player.position = Vector2(400, 230)
	demo.companion.position = Vector2(140, 390)
	demo.observer.position = Vector2(470, 230)
	await _frames(2)
	await _click(demo.hud.secondary_action_button, false)
	var b_start: Vector2 = demo.observer.position
	before = demo.elapsed
	await _frames(90)
	_check(demo.story.b_phase == "face" and demo.elapsed > before + 1.4 and demo.observer.position.distance_to(b_start) < 1, "proactive talk stops B locally while world time continues")
	await _click(demo.hud.choice_buttons[0], false)
	_check(demo.story.b_phase == "resolved" and not demo.story.seen_handholding and demo.story.b_result.contains("搪塞"), "classmate explanation can work without handholding evidence")
	_record("no_intimate_evidence")
	await _reset()
	await _frames(480)
	demo.player.position = Vector2(400, 230)
	demo.companion.position = Vector2(400, 266)
	demo.observer.position = Vector2(470, 230)
	await _frames(2)
	await _click(demo.hud.secondary_action_button, false)
	Input.action_press("move_left")
	await _frames(260)
	_release()
	await _frames(125)
	_check(demo.story.b_phase == "phone" and demo.story.followup_count == 1 and demo.story.seen_handholding, "physically walking away switches to phone follow-up without teleport or evidence loss")

	# Crisis from real sight rays; old immediate-failure behavior must be gone.
	await _reset()
	await _frames(480)
	demo.player.position = Vector2(400, 230)
	demo.companion.position = Vector2(400, 266)
	demo.observer.position = Vector2(550, 230)
	demo.patrol_index = 1
	await _frames(400)
	_check(demo.round_state == "running" and demo.story.b_phase == "face" and demo.story.seen_handholding, "witnessed crisis opens one recoverable conversation")
	await _capture("question")
	await _click(demo.hud.choice_buttons[2], false)
	var preserved: float = demo.suspicion.value
	await _click(demo.hud.hand_button, false)
	await _frames(125)
	_check(demo.story.b_phase == "phone" and demo.story.followup_count == 1 and demo.story.seen_handholding and preserved > 0, "leaving sends one phone follow-up without erasing historical evidence")
	await _click(demo.hud.secondary_action_button, false)
	_check(demo.phone.selected_contact == "B", "B's follow-up action opens her contact even when C has an urgent notification")
	await _capture("b_followup")
	await _click(demo.phone._option_buttons[0], false)
	await _frames(3)
	_check(demo.story.b_phase == "resolved" and demo.story.b_result.contains("否定") and demo.suspicion.retained_floor >= 70, "temporary release cannot make classmate claim succeed against past handholding")
	await _click(demo.phone._close_button, false)
	await _frames(150)
	_check(demo.story.question_count == 1 and demo.story.followup_count == 1, "continued exposure never reopens the full question chain")
	await _capture("contradiction")
	_record("historical_evidence")
	for target in [Vector2(800, 230), Vector2(800, 390), Vector2(1145, 390)]:
		await _to(target)
	_release()
	await _frames(90)
	_check(demo.round_state == "success" and demo.story.summary(demo.elapsed).contains("否定") and demo.story.c_late, "arrival can coexist with contradicted explanation and missed C message")
	await _capture("mixed_summary")
	_record("mixed_arrival")

	await _click(demo.hud.overlay_button, false)
	_check(demo.story.b_phase == "none" and not demo.story.seen_handholding and not demo.story.c_sent and demo.story.c_reply == -1 and not demo.story.c_late and demo.story.followup_count == 0 and demo.phone.mode == "closed" and demo.phone.selected_contact == "C" and demo.story.phone_data(demo.elapsed).threads.B.is_empty(), "retry clears phone, deadlines, evidence, dialogue and unread state")
	await _frames(600)
	await _click(demo.hud.phone_button, false)
	await _click(demo.hud.help_button, false)
	await _click(demo.hud.menu_buttons.restart, false)
	await _click(demo.hud.menu_buttons.confirm, false)
	_check(demo.elapsed < 0.1 and demo.phone.mode == "closed" and not demo.story.c_sent, "menu deliberately restarts after opening the phone")
	if not capture:
		await _frames(4510)
		_check(demo.round_state == "timeout" and demo.story.summary(demo.elapsed).contains("约定时间耗尽") and demo.story.c_late, "new scene timeout keeps independent A B C outcomes")
		await _reset()

	# Integrated free-movement rehearsal with a live timely reply, no route rebalance.
	for target in [Vector2(390, 390), Vector2(390, 250)]:
		await _to(target)
	await _click(demo.hud.notification_button, false)
	await _click(demo.phone._option_buttons[2], false)
	for target in [Vector2(800, 250), Vector2(800, 390), Vector2(1145, 390)]:
		await _to(target)
	_release()
	await _frames(90)
	_check(demo.round_state == "success" and demo.story.c_reply == 2 and not demo.story.c_late, "normal date route integrates a timely third reply without waiting at destination")
	await _capture("normal_summary")
	_record("normal_date")
	var file := FileAccess.open("res://artifacts/demo004_core_results.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"failures": failures, "branches": records}, "\t"))
	_release()
	demo.queue_free()
	await process_frame
	print("DEMO002_RUNTIME " + ("PASS" if failures.is_empty() else "FAIL"))
	quit(0 if failures.is_empty() else 1)
