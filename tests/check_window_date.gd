extends "res://tests/test_harness.gd"
## Task 003 branches in the real scene, using task 004's visible actions.


func _capture(label: String) -> void:
	await _capture_to("demo004_window_", label)


func _record(label: String) -> void:
	_record_case(label, "branch")


func _arrive_from_west() -> void:
	for target in [Vector2(390, 250), Vector2(800, 250), Vector2(800, 390), Vector2(1145, 390)]:
		await _to(target)
	_release()
	await _frames(60)


func _run() -> void:
	capture = DisplayServer.get_name() != "headless" and "--capture" in OS.get_cmdline_user_args()
	demo = load("res://scenes/main.tscn").instantiate()
	root.add_child(demo)
	await _frames(3)
	await _reset()
	# Bypass uses a normal accessible route, without entering the invitation zone.
	for target in [Vector2(140, 230), Vector2(800, 230), Vector2(800, 390), Vector2(1145, 390)]:
		await _to(target)
	_release()
	await _frames(60)
	_check(demo.round_state == "success" and demo.window_date.state == "unseen" and demo.window_date.invitation_count == 0 and not demo.window_date.accepted, "route without invitation still completes and is not a refusal")
	_record("not_encountered")

	await _reset()
	await _to(Vector2(390, 390))
	_release()
	_check(demo.window_date.state == "invited" and demo.window_date.invitation_count == 1, "A invites once when both naturally approach the window")
	await _capture("invitation")
	await _click(demo.hud.phone_button, false)
	demo._choose_a(0)
	_check(demo.window_date.state == "invited" and not demo.hud.date_panel.visible, "phone blocks a stale A choice")
	await _frames(120)
	_check(demo.story.c_sent and demo.phone.mode == "floating", "C message arrives during a pending A invitation without pausing")
	await _click(demo.phone._option_buttons[0], false)
	await _click(demo.hud.phone_button, false)
	await _click(demo.hud.date_buttons[0], false)
	_check(demo.window_date.state == "watching" and demo.window_date.response == -1 and demo.window_date.progress < 0.1, "one acceptance click neither answers the second question nor completes accompaniment")
	await _capture("bookmark_choice")
	await _click(demo.hud.date_buttons[1], false)
	_check(demo.window_date.response == 1, "A bookmark reply works by " + ("button callback" if DisplayServer.get_name() == "headless" else "real mouse event"))
	await _click(demo.hud.hand_button, false)
	await _frames(70)
	var retained: float = demo.window_date.progress
	await _to(Vector2(399, 390))
	await _to(Vector2(390, 390))
	_check(not demo.holding and demo.window_date.state == "watching" and demo.window_date.progress >= retained, "normal release and small repositioning do not punish or reset companionship")
	await _to(Vector2(390, 381))
	await _frames(50)
	retained = demo.window_date.progress
	await _frames(40)
	_check(demo.window_date.progress >= minf(4, retained + 0.6), "ordinary turn with A on the left still counts as being together at the window")
	await _click(demo.hud.phone_button, false)
	await _click(demo.phone._full_button, false)
	var b_start: Vector2 = demo.observer.position
	var time_start: float = demo.elapsed
	await _frames(190)
	_check(demo.window_date.state == "completed" and demo.window_date.response == 1 and demo.elapsed > time_start + 3 and demo.b_active and demo.observer.position != b_start and demo.story.c_reply == 0, "both real actors complete four seconds while full phone, C and B keep running")
	await _click(demo.hud.phone_button, false)
	await _capture("completed")
	# Isolated sight placement verifies the window does not grant immunity.
	demo.observer.position = Vector2(350, 390)
	await _frames(3)
	_check(demo.player_seen and demo.a_seen and demo.story.seen_nearby and demo.suspicion.value > 0, "watching the window does not suppress actual B sight rays")
	await _arrive_from_west()
	_check(demo.round_state == "success" and demo.story.date_summary.contains("金色") and demo.story.a_reactions.back().contains("一起看的金色"), "arrival remembers real completion and the selected bookmark")
	await _capture("completed_summary")
	_record("completed_gold")

	await _reset()
	await _to(Vector2(390, 390))
	await _click(demo.hud.date_buttons[1], false)
	await _arrive_from_west()
	_check(demo.round_state == "success" and demo.window_date.state == "declined" and demo.story.date_summary.contains("婉拒") and demo.story.a_reactions.back().contains("下次"), "declining stays optional and receives its own arrival response")
	_record("declined")

	await _reset()
	await _to(Vector2(390, 390))
	await _click(demo.hud.date_buttons[0], false)
	await _click(demo.hud.date_buttons[0], false)
	await _frames(45)
	await _to(Vector2(265, 390))
	await _frames(60)
	_check(demo.window_date.state == "left" and demo.window_date.response == 0, "accepted then walked away is distinct from completing or declining")
	await _to(Vector2(390, 390))
	_check(demo.window_date.invitation_count == 1 and demo.window_date.state == "left", "returning cannot repeat the invitation or erase the interruption")
	# Existing hurt from B's wording must remain in the same history.
	demo.story._react_a("只是碰巧遇到的同学？我们明明约好了，你这么说我会不舒服。", demo.elapsed)
	await _arrive_from_west()
	_check(demo.round_state == "success" and demo.story.summary(demo.elapsed).contains("答应后先离开") and demo.story.summary(demo.elapsed).contains("不舒服") and demo.story.a_reactions.back().contains("却先走了"), "arrival keeps interrupted companionship and earlier hurt in the result")
	await _capture("left_summary")
	_record("accepted_then_left")

	await _reset()
	await _to(Vector2(390, 390))
	await _arrive_from_west()
	_check(demo.round_state == "success" and demo.window_date.state == "ignored" and not demo.window_date.accepted and demo.story.date_summary.contains("没有得到回应"), "unanswered invitation is remembered without blocking the date")
	_record("ignored")

	# Overlapping B face-to-face conversation has explicit priority over A.
	await _reset()
	await _to(Vector2(390, 390))
	await _frames(230)
	demo.observer.position = Vector2(350, 390)
	await _frames(2)
	await _click(demo.hud.secondary_action_button, false)
	demo._choose_a(0)
	_check(demo.story.b_phase == "face" and demo.window_date.state == "invited" and not demo.hud.date_panel.visible and demo.hud.primary_action_button.disabled, "B face-to-face priority hides A's choices and blocks a stale A callback")
	await _capture("b_priority")
	await _click(demo.hud.choice_buttons[1], false)
	await _click(demo.hud.date_buttons[0], false)
	_check(demo.window_date.state == "watching" and demo.window_date.response == -1, "deferred A choice remains available after B conversation")
	# Stopping a round while accepted but incomplete must not fabricate completion.
	demo.elapsed = demo.ROUND_SECONDS - 0.04
	await _frames(5)
	_check(demo.round_state == "timeout" and demo.window_date.state == "unfinished" and demo.story.summary(demo.elapsed).contains("尚未完成"), "timeout reports accepted but unfinished accompaniment accurately")
	await _click(demo.hud.overlay_button, false)
	_check(demo.window_date.state == "unseen" and demo.window_date.invitation_count == 0 and demo.window_date.response == -1 and demo.window_date.progress == 0 and not demo.window_date.accepted and demo.story.date_summary.contains("没有遇到") and not demo.hud.date_panel.visible, "retry clears invitation, choice, progress, outcome and UI")
	var file := FileAccess.open("res://artifacts/demo004_window_regression_results.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"failures": failures, "branches": records}, "\t"))
	_release()
	demo.queue_free()
	await process_frame
	print("DEMO003_RUNTIME " + ("PASS" if failures.is_empty() else "FAIL"))
	quit(0 if failures.is_empty() else 1)
