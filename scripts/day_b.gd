extends "res://scripts/day_outing.gd"
## Segment B: address prior A/C sightings, choose central or quiet photo site, handle optional C bag return.

const CENTRAL_PHOTO := Rect2(995, 478, 144, 92)
const QUIET_PHOTO := Rect2(602, 177, 173, 100)
const RETURN_ENTRY := Vector2(1165, 594)
const RETURN_DELAY := 3.5
const RETURN_SPEED := 64.0
const ENCOUNTER_RANGE := 102.0
const GREETING_SECONDS := 3.0

var _return_path := PackedVector2Array()
var _return_step := 0
var _return_phase := "none"
var _return_wait_until := 0.0
var _last_encounter_contact := 0.0
var _greeting_until := 0.0


func _setup_outing() -> void:
	round_limit = 65.0
	companion_label = "B"
	configure_actor(player, "P", Color("72c8f1"), Vector2(900, 385))
	configure_actor(companion, "B", UIKit.ACCENT_AMBER, Vector2(900, 421))
	configure_actor(observer, "C", Color("99d4bb"), RETURN_ENTRY, false)
	holding = false
	var needs_question: bool = day.has_b_history()
	day.b = {
		"question": needs_question,
		"answer": "none", "response": "", "contradiction": false,
		"policy": "none" if needs_question else "any",
		"site": "", "photo": false, "departed": false, "ending": "", "elapsed": 0.0,
		"c_return": false, "c_retrieved": false, "c_encounter": false, "c_response": "",
	}
	_return_phase = "waiting" if day.bag.state == "pending" else "none"
	day.post("B", "今天也想留张合照。到了现场，再一起挑个取景的地方。")


func _step_outing(delta: float) -> void:
	_move_companion()
	_advance_return(delta)
	if _c_in_conversation_range():
		_last_encounter_contact = elapsed
		if not day.b.c_encounter:
			day.b.c_encounter = true
			_greeting_until = elapsed + GREETING_SECONDS
			close_choices()
			_notify("C 回来拿文件袋，刚好碰见你和 B。")
			day.post("C", "【现场】咦，你们也还在？我回来找文件袋。", false, elapsed)
	elif _encounter_pending() and elapsed - _last_encounter_contact > 1.2:
		if choice_id == "encounter":
			close_choices()
		_finish_encounter("walked_away")


func _refresh_outing() -> void:
	hud.stage_label.text = _stage_summary()
	hud.status_label.text = "中央展台更近 · 侧廊更安静"
	hud.sub_status_label.text = "C 正在折返取文件袋" if day.b.c_return and observer.visible else ""
	set_extra_action("结束约会…", "leave")
	var fallback_reason := str(day.b.response)
	if _encounter_pending():
		hud.objective_label.text = "C 折返回来时遇见了你和 B"
		guidance = "可以停下来回应 C，也可以继续走开。B 看得到眼前的碰面。"
		set_action("回应 C", "encounter", _c_in_conversation_range())
		hud.reason_label.text = _status_or_notice("C 走近并认出了你。")
		return
	if day.b.question and day.b.policy == "none":
		hud.objective_label.text = "先和 B 说说她看到的事"
		guidance = "想拍合照，可以现在说清楚。也可以结束约会，把问题留到以后。"
		set_action("先和 B 说清楚" if day.b.answer == "none" else "再和 B 说说", "evidence")
		hud.reason_label.text = _status_or_notice(fallback_reason)
		return
	if day.b.site == "":
		hud.objective_label.text = "和 B 选一个合照地点"
		guidance = "B 想在安静的地方拍。选侧廊，或先离开。" if _photo_policy() == "quiet" else "点选取景点。展台更近，书店北边的侧廊更安静。"
		set_action("选择取景点", "site")
		hud.reason_label.text = _status_or_notice(fallback_reason)
		return
	var quiet: bool = day.b.site == "quiet"
	var place := "侧廊" if quiet else "中央展台"
	var site := QUIET_PHOTO if quiet else CENTRAL_PHOTO
	hud.objective_label.text = "和 B 一起走到%s，拍一张合照" % place
	guidance = "沿书店东侧往北，转进标出的侧廊。两人到位再点击合照。" if quiet else "前往标出的中央展台。两人到位再点击合照。"
	if _at_site(site, true):
		guidance = "两个人都到了。点击「拍合照」留下今天的照片。"
		set_action("拍合照", "photo")
	elif _at_site(site):
		set_action("等 B 到取景点", "photo", false)
	else:
		set_action("换个取景点", "site")
	if day.b.c_return and observer.visible:
		fallback_reason = "C 在找文件袋。若想清静，侧廊能绕开她。"
	hud.reason_label.text = _status_or_notice(fallback_reason)


func _stage_summary() -> String:
	if _encounter_pending():
		return "B · 现场碰见 C"
	if day.b.question and day.b.policy == "none":
		return "B · 待说明当天经过"
	if day.b.site == "quiet":
		return "B · 今日留影（侧廊）"
	if day.b.site == "central":
		return "B · 今日留影（展台）"
	return "B · 今日留影"


func _draw_outing() -> void:
	var central_selected: bool = day.b.site == "central"
	var quiet_selected: bool = day.b.site == "quiet"
	var central_sub := "等待两人到位" if central_selected else "近 · 来往的人多"
	if _photo_policy() == "quiet":
		central_sub = "B 想在安静处拍"
	_draw_site(CENTRAL_PHOTO, "中央展台", central_sub, Color("f2c77f") if central_selected else Color("9baec7"))
	_draw_site(QUIET_PHOTO, "侧廊取景点", "等待两人到位" if quiet_selected else "稍远 · 安静", Color("b0d9ae") if quiet_selected else Color("9baec7"))
	if observer.visible:
		_map_text(observer.position + Vector2(-39, -23), "找文件袋", 15, Color("99d4bb"))


func _debug_observers() -> Array:
	if not observer.visible:
		return []
	return [{
		"actor": observer,
		"route": Array(_return_path),
		"radius": ENCOUNTER_RANGE,
		"targets": [[player.position, _c_in_conversation_range()], [companion.position, _c_in_conversation_range()]],
	}]


func _outing_action(id: String) -> void:
	match id:
		"evidence":
			if day.b.question and day.b.policy == "none" and not _encounter_pending():
				show_choices(id, "B · 先说清楚", _question_text(), [_explanation_text(), "今天的排班撞了，我该早点告诉你。", "等离开这里再说吧。"], UIKit.ACCENT_AMBER)
		"site":
			if _photo_policy() == "quiet":
				show_choices(id, "B · 选个取景点", "中央展台来往的人多。B 想去书店北边的侧廊。", ["去安静的侧廊。"], UIKit.ACCENT_MINT)
			elif _photo_policy() == "any":
				show_choices(id, "B · 选个取景点", "中央展台就在前面，侧廊远一点，但清静些。", ["去中央展台。", "去安静的侧廊。"], UIKit.ACCENT_MINT)
		"photo":
			_take_photo()
		"encounter":
			if _encounter_pending() and _c_in_conversation_range():
				show_choices(id, "C · 回来找文件袋", "C：咦，你们也还在？我回来拿落下的文件袋。\nB：你们认识？", ["打声招呼，说明刚才约在商场见面。", "先不多聊，和 B 继续走。"], Color("99d4bb"))
		"leave":
			show_choices(id, "B · 准备离开", "现在结束约会？还没说清的事会留到回执里。", ["今天先到这里。", "继续待一会儿。"], UIKit.ACCENT_AMBER)


func _outing_choice(id: String, index: int) -> void:
	match id:
		"evidence":
			_answer_question(index)
		"site":
			if _photo_policy() != "none":
				day.b.site = "central" if _photo_policy() == "any" and index == 0 else "quiet"
				day.post("B", "那就去中央展台吧，到了等我一下。" if day.b.site == "central" else "侧廊安静些，到了等我一起拍。", false, elapsed)
		"encounter":
			if _encounter_pending() and _c_in_conversation_range():
				_finish_encounter("greeted" if index == 0 else "deferred")
		"leave":
			if index == 0:
				if _encounter_pending():
					_finish_encounter("walked_away")
				_end_outing("left")


func _outing_phone_status() -> Dictionary:
	var b_status := "先说清楚再决定合照地点" if day.b.question and day.b.policy == "none" else ("等待前往取景点合照" if not day.b.site.is_empty() else "准备选择合照地点")
	var c_status := "已道别离开" if day.bag.state != "pending" else ("折返找文件袋中" if day.b.c_return else "文件袋仍在现场")
	return {
		"A": "今天逛完书店",
		"B": b_status,
		"C": c_status,
	}


func _outing_timeout() -> void:
	if _encounter_pending():
		_finish_encounter("walked_away")
	_end_outing("timeout")


func _take_photo() -> void:
	if _encounter_pending() or day.b.site == "" or _photo_policy() == "none":
		return
	if day.b.site == "central" and _photo_policy() != "any":
		return
	var site := QUIET_PHOTO if day.b.site == "quiet" else CENTRAL_PHOTO
	if not _at_site(site, true):
		return
	day.b.photo = true
	_end_outing("photo")


func _end_outing(ending: String) -> void:
	day.b.ending = ending
	day.b.departed = true
	day.b.elapsed = elapsed
	observer.velocity = Vector2.ZERO
	var title: String
	var closing: String
	match ending:
		"photo":
			title = "合照拍好了"
			closing = "B：拍好了。侧廊的光不错，这张我想留着。今天就先走吧。" if day.b.site == "quiet" else "B：拍好了，今天的商场也被留进照片里了。走吧。"
		"timeout":
			title = "到了离场时间"
			closing = "B：该走了。今天没来得及拍，有些事下次再说吧。"
		_:
			title = "和 B 道别"
			closing = "B：好，那今天先到这里。刚才的事我还记着。" if day.b.question or day.b.c_encounter else "B：好，今天先到这里。下次再挑个时间拍吧。"
	day.post("B", closing.trim_prefix("B："), false, elapsed)
	finish_outing(title, closing)


func _a_sighting() -> int:
	return int(day.a.get("a_sighting", 0))


func _c_sighting() -> int:
	return int(day.c.get("sighting", 0))


func _question_text() -> String:
	var observations := PackedStringArray()
	if _a_sighting() > 0:
		observations.append(_observed_line("书店", "A", _a_sighting()))
	if _c_sighting() > 0:
		observations.append(_observed_line("取杯", "C", _c_sighting()))
	var explanations := PackedStringArray()
	var a_reply := int(day.a.get("b_reply", -1))
	var c_reply := int(day.c.get("b_reply", -1))
	if a_reply >= 0:
		explanations.append("A 是同学" if a_reply == 0 else "陪 A 是工作")
	if c_reply >= 0:
		explanations.append("C 是同学" if c_reply == 0 else "陪 C 是工作")
	var earlier := "你说过%s。" % "、".join(explanations) if not explanations.is_empty() else ""
	return "B：%s。\n%s今天怎么安排的？" % ["；".join(observations), earlier]


func _observed_line(when: String, who: String, level: int) -> String:
	match level:
		3: return "%s那边我看见你和 %s 牵手" % [when, who]
		2: return "%s那边我看见你和 %s 并肩" % [when, who]
		_: return "%s那边我只看见你" % when


func _explanation_text() -> String:
	var a_reply := int(day.a.get("b_reply", -1))
	var c_reply := int(day.c.get("b_reply", -1))
	if a_reply >= 0 and c_reply >= 0:
		return "我还是刚才的说法。"
	match a_reply if a_reply >= 0 else c_reply:
		0: return "跟之前一样，只是偶遇同学。"
		1: return "刚才确实是在陪约好的客户。"
		_: return "只是碰巧在商场遇见。"


func _answer_question(index: int) -> void:
	if not day.b.question or day.b.policy != "none" or _encounter_pending():
		return
	var strong_evidence := _a_sighting() >= 3 or _c_sighting() >= 3 or (_a_sighting() >= 2 and _c_sighting() >= 2)
	var response: String
	var outgoing: String
	match index:
		0:
			day.b.answer = "explain"
			outgoing = _explanation_text()
			var a_reply := int(day.a.get("b_reply", -1))
			var c_reply := int(day.c.get("b_reply", -1))
			var work_explains_a := a_reply == 1 and _a_sighting() == 3 and _c_sighting() < 2
			var work_explains_c := c_reply == 1 and _c_sighting() == 3 and _a_sighting() < 2
			if work_explains_a or work_explains_c:
				day.b.policy = "quiet"
				response = "工作的事我听到了，和 %s 牵手的事我也记着。去安静的地方拍吧。" % ("A" if work_explains_a else "C")
			elif strong_evidence:
				day.b.contradiction = true
				response = "这句话和我刚才看到的对不上。我想先说清楚，再拍照。"
			else:
				day.b.policy = "any"
				response = "我听到了。今天先一起拍张照吧。"
		1:
			day.b.answer = "honest"
			outgoing = "今天的排班撞了，我该早点告诉你。"
			day.b.policy = "quiet" if strong_evidence else "any"
			response = "谢谢你现在告诉我。合照还是想拍，去侧廊吧。" if strong_evidence else "早点说我就明白了。现在一起选地方拍吧。"
		_:
			day.b.answer = "later"
			outgoing = "等离开这里再说吧。"
			response = "那就先不拍。你想走的话，我和你一起离开。"
	day.b.response = response
	day.post("B", "【现场】" + outgoing, true, elapsed)
	day.post("B", "【现场】" + response, false, elapsed)
	_notify("B：" + response)


func _photo_policy() -> String:
	if day.b.policy == "any" and day.b.c_response in ["deferred", "walked_away"]:
		return "quiet"
	return str(day.b.policy)


func _encounter_pending() -> bool:
	return day.b.c_encounter and day.b.c_response == ""


func _c_in_conversation_range() -> bool:
	return observer.visible and observer.position.distance_to(player.position) <= ENCOUNTER_RANGE \
		and observer.position.distance_to(companion.position) <= ENCOUNTER_RANGE \
		and _line_clear(observer.position, player.position) and _line_clear(observer.position, companion.position)


func _finish_encounter(result: String) -> void:
	day.b.c_response = result
	if result == "greeted":
		day.post("C", "【现场】刚才我们也约在商场见面。", true, elapsed)
		day.post("C", "【现场】我拿完文件袋就走，先不打扰你们。", false, elapsed)
		_notify("C 打完招呼便继续找文件袋。")
	else:
		day.post("B", "【现场】刚刚和 C 的话没说完。我们去清静一点的地方吧。", false, elapsed)
		_notify("B 想离开人来人往的展台，去侧廊。")
		if day.b.site == "central":
			day.b.site = ""


func _advance_return(delta: float) -> void:
	if _return_phase == "waiting" and elapsed >= RETURN_DELAY:
		_start_return()
	if _encounter_pending() and elapsed < _greeting_until and _c_in_conversation_range():
		observer.velocity = Vector2.ZERO
		return
	if _return_phase == "collecting" and elapsed >= _return_wait_until:
		day.b.c_retrieved = true
		_return_path.reverse()
		_return_path.append(RETURN_ENTRY)
		_return_step = 1
		_return_phase = "leaving"
	if _return_phase not in ["walking", "leaving"]:
		return
	var offset: Vector2 = _return_path[_return_step] - observer.position
	if offset.length() <= 4.0:
		_return_step += 1
		if _return_step >= _return_path.size():
			observer.velocity = Vector2.ZERO
			if _return_phase == "walking":
				_return_phase = "collecting"
				_return_wait_until = elapsed + 1.35
			else:
				observer.hide()
				_return_phase = "done"
			return
		offset = _return_path[_return_step] - observer.position
	observer.facing = offset.normalized()
	observer.velocity = observer.facing * minf(RETURN_SPEED, offset.length() / delta)
	observer.move_and_slide()
	observer.queue_redraw()


func _start_return() -> void:
	var bag_position: Vector2 = day.bag.position
	if not FIELD.has_point(bag_position):
		_return_phase = "none"
		return
	_return_path.clear()
	if not _corridor_clear(RETURN_ENTRY, bag_position):
		_return_path = grid.get_point_path(_nearest_cell(RETURN_ENTRY), _nearest_cell(bag_position))
		if _return_path.is_empty():
			_return_phase = "none"
			return
	_return_path.append(bag_position)
	_return_step = 0
	_return_phase = "walking"
	day.b.c_return = true
	observer.show()
	observer.queue_redraw()
	day.post("C", "我想起文件袋落在商场了，回来拿一下就走。", false, elapsed)
