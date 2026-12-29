extends SceneTree
## Task 002 story-model checks. Calls the production model; no scene or rule substitute.

const Story = preload("res://scripts/scenario_story.gd")

var checks: int = 0
var failures: Array[String] = []


func _initialize() -> void:
	_check_c_schedule_and_deadline()
	_check_c_choices()
	_check_finished_deadline()
	_check_b_evidence_and_followup()
	_check_b_later_exposure()
	_check_reset()
	print("STORY_CHECKS checks=%d failures=%d" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _new_story():
	var story = Story.new()
	story.reset()
	return story


func _check(ok: bool, description: String) -> void:
	checks += 1
	print(("PASS: " if ok else "FAIL: ") + description)
	if not ok:
		failures.append(description)
		push_error(description)


func _check_c_schedule_and_deadline() -> void:
	var story = _new_story()
	story.advance(5.999)
	_check(not story.c_sent and story.phone_data(5.999).threads.C.is_empty(), "C is absent before six seconds")
	story.advance(6.0)
	var data: Dictionary = story.phone_data(6.0)
	_check(story.c_sent and is_equal_approx(story.c_deadline, 18.0)
		and data.threads.C.size() == 1 and data.threads.C[0].kind == "timed"
		and data.options.C.size() == 3 and data.unread.C == 1,
		"six-second dispatch creates one timed message, unread notice, and three choices")
	_check("12 秒" in data.status.C and "6 秒" in story.phone_data(12.1).status.C,
		"C countdown changes with current scene time")
	story.mark_read("C")
	_check(story.phone_data(6.0).unread.C == 0 and story.phone_data(6.0).threads.C.size() == 1,
		"reading clears unread without deleting the message")
	story.advance(17.999)
	_check(not story.c_late and story.phone_data(17.999).threads.C.size() == 1,
		"unanswered message remains timely before the deadline without repeated dispatch")
	story.advance(18.0)
	var overdue_count: int = story.phone_data(18.0).threads.C.size()
	_check(story.c_late and "已逾期" in story.phone_data(18.0).status.C
		and story.phone_data(18.0).options.C.size() == 3,
		"exact deadline becomes overdue and keeps reply choices")
	story.advance(30.0)
	_check(story.phone_data(30.0).threads.C.size() == overdue_count,
		"deadline feedback is not dispatched every frame")
	story.choose_c(1, 30.0)
	_check(story.c_late and story.c_reply == 1 and "逾期补回" in story.phone_data(30.0).status.C
		and "准时回复" not in story.summary(30.0),
		"late reply remains explicitly overdue rather than timely")
	var exact = _new_story()
	exact.advance(6.0)
	exact.choose_c(0, 18.0)
	_check(exact.c_late and "逾期补回" in exact.summary(18.0),
		"clicking a reply exactly at the deadline is late even without an advance at eighteen")


func _check_c_choices() -> void:
	var outcomes: Array[String] = []
	for index in range(3):
		var story = _new_story()
		story.advance(6.0)
		story.choose_c(index, 10.0)
		outcomes.append(story.c_result)
		_check(story.c_reply == index and not story.c_late
			and "准时回复" in story.phone_data(10.0).status.C
			and story.phone_data(10.0).options.C.is_empty(),
			"C choice %d records a timely outcome and consumes the choice" % index)
		var message_count: int = story.phone_data(10.0).threads.C.size()
		story.choose_c((index + 1) % 3, 11.0)
		_check(story.c_reply == index and story.phone_data(11.0).threads.C.size() == message_count,
			"C choice %d cannot be replaced by a second click" % index)
	_check(outcomes[0] != outcomes[1] and outcomes[1] != outcomes[2] and outcomes[0] != outcomes[2]
		and "通话" in outcomes[0] and "认真回复" in outcomes[1] and "今天没空" in outcomes[2],
		"C options produce distinct call, later-reply, and reschedule commitments")


func _check_finished_deadline() -> void:
	var story = _new_story()
	story.advance(6.0)
	story.finish(true, 10.0)
	var message_count: int = story.phone_data(10.0).threads.C.size()
	story.advance(100.0)
	story.choose_c(0, 100.0)
	_check(story.c_reply == -1 and not story.c_late
		and "未处理／尚未到期" in story.summary(100.0)
		and "剩余 8 秒" in story.phone_data(100.0).status.C
		and story.phone_data(100.0).threads.C.size() == message_count,
		"finish at ten seconds preserves an unanswered not-yet-due C result after later wall time")
	_check("一起到店" in story.summary(10.0), "arrival remains an A success alongside unprocessed C")
	var early = _new_story()
	early.finish(true, 3.0)
	early.advance(100.0)
	_check(not early.c_sent and "尚未收到" in early.summary(100.0),
		"finish before C dispatch does not fabricate a later message")


func _check_b_evidence_and_followup() -> void:
	var unobserved = _new_story()
	unobserved.record_sighting(false, true, true, true, 1.0)
	unobserved.record_sighting(true, false, true, true, 2.0)
	unobserved.record_sighting(true, true, false, true, 3.0)
	_check(not unobserved.seen_nearby and not unobserved.seen_handholding,
		"one visible person or a distant pair cannot create joint intimate evidence")
	var no_hand = _new_story()
	no_hand.record_sighting(true, true, true, false, 8.0)
	no_hand.begin_question(9.0)
	var plausible: Dictionary = no_hand.choose_b(0, "face", 10.0)
	_check(no_hand.b_phase == "resolved" and "暂时搪塞" in no_hand.b_feedback
		and float(plausible.get("floor", 0.0)) > 0.0,
		"classmate explanation without handholding evidence temporarily works but leaves doubt")
	var witnessed = _new_story()
	witnessed.record_sighting(true, true, true, true, 8.0)
	witnessed.record_sighting(true, true, true, false, 9.0)
	witnessed.record_sighting(false, false, false, false, 10.0)
	_check(witnessed.seen_handholding and witnessed.seen_nearby,
		"releasing hands and taking cover do not erase historical joint sightings")
	_check(witnessed.begin_question(10.0) and "牵手" in witnessed.b_feedback,
		"B question refers to historical handholding despite current cover")
	var departure: Dictionary = witnessed.choose_b(2, "face", 11.0)
	_check(departure.is_empty() and witnessed.b_phase == "await_message"
		and witnessed.seen_handholding and witnessed.followup_count == 0,
		"leaving switches channel without resetting evidence or returning a suspicion reduction")
	var before_followup: int = witnessed.phone_data(11.0).threads.B.size()
	witnessed.advance(12.999)
	_check(witnessed.b_phase == "await_message" and witnessed.followup_count == 0,
		"B does not send followup before two seconds")
	witnessed.advance(13.0)
	_check(witnessed.b_phase == "phone" and witnessed.followup_count == 1
		and witnessed.phone_data(13.0).threads.B.size() == before_followup + 1
		and witnessed.phone_data(13.0).options.B.size() == 2,
		"two-second followup arrives once with two phone explanations")
	witnessed.advance(45.0)
	_check(witnessed.followup_count == 1 and witnessed.phone_data(45.0).threads.B.size() == before_followup + 1
		and "无回复时限" in witnessed.phone_data(45.0).status.B,
		"ordinary B followup neither repeats nor acquires C's deadline")
	var contradicted: Dictionary = witnessed.choose_b(0, "phone", 46.0)
	_check("矛盾" in witnessed.b_feedback and "牵手" in witnessed.b_result
		and float(contradicted.get("suspicion", 0.0)) > float(plausible.get("suspicion", 0.0))
		and float(contradicted.get("floor", 0.0)) > float(plausible.get("floor", 0.0)),
		"same classmate explanation is contradicted by historical handholding and retains greater doubt")
	_check(not witnessed.begin_question(47.0) and witnessed.question_count == 1,
		"resolved explanation cannot reopen the full question event")
	var truthful = _new_story()
	truthful.record_sighting(true, true, true, true, 8.0)
	truthful.begin_question(9.0)
	var calmer: Dictionary = truthful.choose_b(1, "face", 10.0)
	_check(truthful.seen_handholding and "暂时缓和" in truthful.b_feedback
		and float(calmer.get("suspicion", 100.0)) < float(contradicted.get("suspicion", 0.0))
		and float(calmer.get("floor", 0.0)) > 0.0 and truthful.a_reactions.size() >= 2,
		"work explanation calms B without erasing handholding and produces A's reaction")


func _check_b_later_exposure() -> void:
	var story = _new_story()
	story.record_sighting(true, true, true, false, 8.0)
	story.begin_question(9.0)
	story.choose_b(0, "face", 10.0)
	var before: int = story.phone_data(10.0).threads.B.size()
	story.record_sighting(true, true, true, true, 10.5)
	_check(story.b_risk_worsened and story.seen_handholding and story.b_phase == "resolved"
		and story.phone_data(10.5).threads.B.size() == before + 1,
		"new intimate evidence after resolution produces one ordinary worsening message")
	for tick in range(60):
		story.record_sighting(true, true, true, true, 11.0 + tick)
	_check(story.phone_data(71.0).threads.B.size() == before + 1 and story.question_count == 1
		and not story.begin_question(71.0),
		"ongoing sighting cannot spam worsening messages or full questions")
	var repeated = _new_story()
	repeated.record_sighting(true, true, true, true, 8.0)
	repeated.begin_question(9.0)
	repeated.choose_b(1, "face", 10.0)
	repeated.record_sighting(true, true, true, false, 11.0)
	_check(not repeated.b_risk_worsened, "same evidence has a short post-explanation grace period")
	repeated.record_sighting(true, true, true, false, 12.0)
	_check(repeated.b_risk_worsened and repeated.b_phase == "resolved"
		and "近处同行" in repeated.b_feedback,
		"continued nearby sighting can worsen risk once without inventing current handholding")


func _check_reset() -> void:
	var story = _new_story()
	story.record_sighting(true, true, true, true, 8.0)
	story.begin_question(9.0)
	story.leave_question(10.0)
	story.advance(12.0)
	story.choose_b(1, "phone", 13.0)
	story.record_sighting(true, true, true, true, 15.0)
	story.advance(20.0)
	story.choose_c(2, 20.0)
	story.note_phone_busy(21.0)
	var reactions: int = story.a_reactions.size()
	story.note_phone_busy(22.0)
	_check(story.a_reactions.size() == reactions, "phone-busy reaction occurs only once per round")
	story.finish(false, 75.0)
	_check("没有一起到店" in story.summary(75.0) and "逾期补回" in story.summary(75.0),
		"timeout and late-reply results coexist in A/B/C summary")
	story.reset()
	var data: Dictionary = story.phone_data(0.0)
	_check(story.b_phase == "none" and story.b_feedback.is_empty() and story.question_count == 0
		and story.followup_count == 0 and story.b_reply == -1 and story.b_channel.is_empty()
		and not story.seen_player and not story.seen_nearby and not story.seen_handholding
		and not story.b_risk_worsened and story.a_reactions.is_empty(),
		"reset clears B interaction, history, consequences, and A reaction flags")
	_check(not story.c_sent and story.c_reply == -1 and not story.c_late
		and is_equal_approx(story.c_deadline, 18.0) and story.c_result.is_empty()
		and data.threads.A.size() == 1 and data.threads.B.is_empty() and data.threads.C.is_empty()
		and data.unread.A == 1 and data.unread.B == 0 and data.unread.C == 0,
		"reset restores C deadline and a clean inbox with only A's new departure message")
	story.advance(6.0)
	story.note_phone_busy(7.0)
	_check(story.c_sent and story.a_reactions.size() == 1,
		"reset unfreezes the new round and permits its first phone reaction")
