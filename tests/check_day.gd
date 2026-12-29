extends "res://tests/test_harness.gd"
## Two complete schedules via the default shell and physical movement.

var app: Node


func _capture(label: String) -> void:
	await _capture_to("demo005_", label)


func _run() -> void:
	capture = "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"
	app = load("res://scenes/day.tscn").instantiate()
	root.add_child(app)
	await _frames(4)
	_check(app.stage == "prologue" and app.segment.round_state == "intro", "default entry opens in GTA5 climax prologue intro")
	await _click(app.segment.hud.overlay_secondary)
	await _frames(4)
	_check(app.stage == "plan" and app.depart_button.disabled, "skipping prologue lands cleanly on untimed two-card plan")
	await _capture("plan")
	await _play_tight()
	if app.stage == "receipt":
		await _click(app.replay_button)
	_check(app.stage == "plan" and app.day == null and app.selected_schedule.is_empty(), "replay clears the entire record and requires a new schedule")
	if app.stage == "plan":
		await _play_staggered()
	if app.stage == "receipt":
		await _click(app.replay_button)
	if app.stage == "plan":
		await _click(app.single_button)
		_check(app.stage == "single" and app.day == null and app.segment.day_context == null, "original single outing is available without a day record")
		if app.stage == "single":
			demo = app.segment
			await _click(demo.hud.help_button)
			await _click(demo.hud.menu_buttons.schedule)
			await _click(demo.hud.menu_buttons.confirm)
			_check(app.stage == "plan", "original single outing returns to the schedule screen")
	_release()
	print("DAY_CHECKS checks=%d failures=%d" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _play_tight() -> void:
	if not await _start_schedule("tight"):
		return
	await _to(Vector2(390, 390))
	_release()
	await _click(demo.hud.date_buttons[0])
	if not await _until_elapsed(6.18):
		return
	await _click(demo.hud.notification_button)
	await _click(demo.phone._option_buttons[0])
	await _click(demo.hud.primary_action_button)
	await _click(demo.hud.date_buttons[1])
	await _frames(250)
	await _arrive()
	_check(demo.round_state == "success" and app.day.a.arrived and app.day.a.window_state == "completed"
		and app.day.a.c_reply == 0 and not app.day.a.c_late and app.day.bookmark == "pending", "tight A: arrival, completed gold bookmark and timely C confirmation carry forward")
	if not await _continue_to("c"):
		return
	_check(app.day.c.round_limit == 70 and app.day.c.confirmed and not app.day.c.met, "tight C: 70-second window and confirmed northern meeting")
	await _capture("c_meeting")
	await _click(demo.hud.secondary_action_button)
	await _walk([Vector2(1120, 315)])
	await _click(demo.hud.primary_action_button)
	_check(demo.hud.choice_panel.visible and not demo.hud.choice_buttons[2].visible
		and demo.hud.choice_panel.size.y < 220.0, "2-choice dialog sizes tightly without a spare 3rd-slot gap")
	await _click(demo.hud.choice_buttons[0])
	await _click(demo.hud.hand_button)
	await _walk([Vector2(1030, 594)])
	await _click(demo.hud.secondary_action_button)
	_check(app.day.bookmark == "returned", "A bookmark requires two separate physical site clicks")
	await _walk([Vector2(800, 557), Vector2(407, 557)])
	await _deal_with_c_question()
	await _frames(40)
	await _click(demo.hud.primary_action_button)
	await _click(demo.hud.choice_buttons[1])
	_check(app.day.c.cups and app.day.c.travel == "together" and app.day.c.sighting >= 2 and app.day.bag.state == "pending",
		"tight C: two real actors collect drinks, actual patrol sees them, and C leaves her bag at the counter")
	await _capture("c_drinks")
	await _click(demo.hud.primary_action_button)
	await _walk([Vector2(800, 550), Vector2(1153, 589)])
	await _deal_with_c_question()
	await _frames(40)
	await _click(demo.hud.primary_action_button)
	_check(app.day.c.delivered and app.day.c.escorted, "tight C: drinks handed over and both reach the exit before deadline")
	if not await _continue_to("b"):
		return
	_check(app.day.b.question, "B questions actual earlier observations")
	await _walk([Vector2(1065, 540)])
	await _frames(120)
	_check(app.day.b.c_return and app.day.b.c_encounter, "unhandled bag creates an actual walk-up encounter with both actors")
	_check("文件袋" in demo.hud.reason_label.text, "B segment shows walk-up encounter notice in reason_label")
	if app.day.b.c_encounter and app.day.b.c_response == "":
		await _click(demo.hud.primary_action_button)
		_check(demo.hud.choice_body.get_rect().end.y <= demo.hud.choice_buttons[0].position.y,
			"dynamic choice panel keeps body text clear of choice buttons")
		await _capture("b_encounter")
		await _click(demo.hud.choice_buttons[0])
		_check("文件袋" in demo.hud.reason_label.text, "B segment displays encounter completion notice")
	await _click(demo.hud.primary_action_button)
	await _capture("b_question")
	await _click(demo.hud.choice_buttons[0])
	_check(app.day.b.contradiction and app.day.b.policy == "none", "earlier handholding prevents a generic explanation from unlocking a photo")
	await _click(demo.hud.primary_action_button)
	await _click(demo.hud.choice_buttons[1])
	_check(app.day.b.policy == "quiet", "acknowledging the overlap unlocks only the quiet photo after strong evidence")
	await _take_quiet_photo()
	if app.stage == "receipt":
		_check(app.day.a.a_sighting >= 2 and app.day.c.sighting >= 2 and "书签" in app.receipt_body.text and "碰面" in app.receipt_body.text,
			"receipt distinguishes real A and C evidence and the optional outcomes")
		await _capture("receipt")
		await _click(app.followup_buttons[0])
		_check(app.answered and not app.followup_feedback.text.is_empty(), "one clickable last reply produces a relationship reaction")


func _play_staggered() -> void:
	if not await _start_schedule("staggered"):
		return
	await _walk([Vector2(92, 200)])
	if not await _until_elapsed(18.3, 1300):
		return
	await _click(demo.hud.notification_button)
	await _click(demo.phone._option_buttons[0])
	await _frames(3500)
	_check(demo.round_state == "timeout" and not app.day.a.arrived and app.day.a.c_reply == 0 and app.day.a.c_late
		and app.day.bookmark == "none", "staggered A: late reply and timeout continue without an invented bookmark")
	if not await _continue_to("c"):
		return
	_check(app.day.c.round_limit == 48 and not app.day.c.confirmed and not demo.companion.visible, "staggered C: shorter window and confirmation recovery required")
	await _click(demo.hud.notification_button)
	_check("会合" in demo.phone._status.text, "C segment phone shows live contact status instead of generic fallback")
	await _click(demo.phone._option_buttons[0])
	await _walk([Vector2(1120, 500)])
	await _click(demo.hud.primary_action_button)
	await _click(demo.hud.choice_buttons[1])
	_check(app.day.c.met and app.day.c.confirmed and app.day.c.travel == "solo", "late confirmation moves the meeting and supports a solo collection")
	await _click(demo.hud.hurry_button)
	await _walk([Vector2(800, 550), Vector2(407, 550)])
	await _click(demo.hud.primary_action_button)
	await _click(demo.hud.choice_buttons[0])
	await _walk([Vector2(800, 550), Vector2(1120, 500)])
	await _click(demo.hud.secondary_action_button)
	await _click(demo.hud.primary_action_button)
	await _walk([Vector2(1153, 589)])
	await _frames(40)
	await _click(demo.hud.primary_action_button)
	_check(app.day.c.escorted and app.day.c.sighting < 2 and app.day.bag.state == "returned",
		"staggered C: southern route allows real solo pickup, delivery and escort without a pair sighting; bag was returned")
	if not await _continue_to("b"):
		return
	if app.day.b.question:
		await _click(demo.hud.primary_action_button)
		await _click(demo.hud.choice_buttons[1])
	await _take_quiet_photo()
	if app.stage == "receipt":
		_check(not app.day.b.c_return and not app.day.b.c_encounter and not app.day.a.arrived and app.day.b.photo
			and "逾期" in app.receipt_body.text, "processed bag creates no return and a partial day still reaches a specific receipt")


func _start_schedule(key: String) -> bool:
	await _click(app.schedule_buttons[key])
	_check(app.stage == "plan" and app.day == null, "selection leaves the clock stopped: " + key)
	await _click(app.depart_button)
	if app.stage != "a":
		_check(false, "daily A scene mounted")
		return false
	demo = app.segment
	await _click(demo.hud.overlay_secondary)
	return demo.round_state == "running"


func _continue_to(next: String) -> bool:
	await _click(demo.hud.overlay_button)
	_check(app.stage == next, "continue advances to " + next)
	if app.stage != next:
		return false
	if next != "receipt":
		demo = app.segment
	return true


func _deal_with_c_question() -> void:
	if app.day.c.encounter == "open":
		await _click(demo.hud.secondary_action_button)
		await _click(demo.hud.choice_buttons[0])


func _take_quiet_photo() -> void:
	await _click(demo.hud.primary_action_button)
	await _click(demo.hud.choice_buttons[0 if app.day.b.policy == "quiet" else 1])
	await _walk([Vector2(800, 235), Vector2(685, 225)])
	await _frames(40)
	await _click(demo.hud.primary_action_button)
	_check(app.day.b.photo and app.day.b.site == "quiet", "photo requires both actors reaching the selected quiet site")
	await _continue_to("receipt")
