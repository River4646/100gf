extends "res://scripts/day_outing.gd"
## Segment C: meetup confirmation/recovery, drink collection, A bookmark & C bag side errands, B patrol.

const Suspicion = preload("res://scripts/suspicion.gd")

const MEETING := Rect2(1080, 249, 150, 104)
const LATE_MEETING := Rect2(1070, 458, 152, 80)
const DRINKS := Rect2(376, 505, 129, 103)
const C_EXIT := Rect2(1102, 543, 126, 92)
const BOOKMARK_SHELF := Rect2(1085, 354, 130, 90)
const BOOKMARK_DROP := Rect2(957, 565, 145, 72)
const TIGHT_ROUTE := [Vector2(810, 255), Vector2(402, 255), Vector2(402, 526), Vector2(802, 526), Vector2(802, 255)]
const STAGGERED_ROUTE := [Vector2(730, 229), Vector2(400, 229), Vector2(345, 274), Vector2(345, 216)]
const B_SPEED := 58.0
const B_EXPLANATIONS := ["我只是碰巧碰到同学。", "我在工作，约好来取饮料。"]
const FLAVORS := ["柚子气泡", "桂花乌龙"]
const C_COLOR := Color("a6dbc9")
const BOOKMARK_COLOR := Color("e9bdce")

var suspicion: Suspicion = Suspicion.new()
var patrol_index := 1
var player_seen := false
var companion_seen := false
var near_pair := false

var meeting_area: Rect2
var patrol_route: Array
var b_left_at := -1.0
var followup_posted := false
var earlier_question := false


func _setup_outing() -> void:
	var tight: bool = day.schedule == "tight"
	var timely: bool = day.c_confirmed_early()
	day.c = {
		"met": false, "confirmed": timely, "confirmation": "timely" if timely else "unconfirmed",
		"travel": "", "cups": false, "flavor": "", "delivered": false, "escorted": false,
		"timed_out": false, "sighting": 0, "b_reply": -1, "encounter": "none", "b_result": "",
		"elapsed": 0.0, "round_limit": 70.0 if tight else 48.0,
	}
	round_limit = day.c.round_limit
	companion_label = "C"
	meeting_area = MEETING if timely else LATE_MEETING
	configure_actor(player, "P", Color("72c8f1"), Vector2(1130, 397))
	configure_actor(companion, "C", C_COLOR, meeting_area.get_center(), timely)
	patrol_route = TIGHT_ROUTE if tight else STAGGERED_ROUTE
	patrol_index = 1
	configure_actor(observer, "B", UIKit.ACCENT_AMBER, patrol_route[0], true)

	hud.set_suspicion_visible(true)
	suspicion.companion_name = "C"
	suspicion.reset()
	suspicion.retained_floor = float(day.a.get("b_floor", 0.0))
	suspicion.value = suspicion.retained_floor
	suspicion._update_stage()

	earlier_question = str(day.a.get("b_phase", "none")) in ["face", "await_message", "phone"]
	if earlier_question:
		day.post("B", "刚才的话还没说完。等一会儿见面，我们再聊。")
	if day.bookmark == "pending":
		day.post("A", "我把选好的书签落在咖啡店取物架了。你若顺路，能替我送到南侧取物处吗？")
	if timely:
		day.post("C", "下课啦。刚才说定了，我在咖啡店北边等你。")
	else:
		day.post("C", "刚才没把会合地点说定。我换到咖啡店南边了，你能来就回我一句。")


func _step_outing(delta: float) -> void:
	if _walking_with_c():
		_move_companion()
	if day.c.encounter == "open":
		observer.velocity = Vector2.ZERO
		var gap := player.position.distance_to(observer.position)
		if gap > 220.0 or (gap > 115.0 and not _line_clear(player.position, observer.position)):
			_leave_b()
	else:
		patrol_index = _move_patrol(observer, patrol_route, patrol_index, B_SPEED)
	player_seen = _can_see(observer, player.position)
	companion_seen = companion.visible and _can_see(observer, companion.position)
	near_pair = _walking_with_c() and player.position.distance_to(companion.position) <= PAIR_DISTANCE
	suspicion.advance(delta, player_seen, companion_seen, near_pair, holding)
	if player_seen:
		var level := 1
		if companion_seen and near_pair:
			level = 3 if holding else 2
		day.c.sighting = maxi(int(day.c.sighting), level)
	if suspicion.value >= Suspicion.CRISIS_THRESHOLD and day.c.encounter == "none":
		_open_b_question()
	if day.c.encounter == "left" and not followup_posted and elapsed >= b_left_at + 2.0:
		followup_posted = true
		day.post("B", _b_question() + " 刚才没说完，看到消息后可以回我。", false, elapsed)


func _refresh_outing() -> void:
	hud.stage_label.text = "B · %s %.0f / 100" % [suspicion.stage, suspicion.value]
	hud.bar.value = suspicion.value
	var risk: String = suspicion.reason
	if earlier_question and day.c.encounter == "none" and day.c.sighting == 0:
		risk = "B 记得前段未说完的事，约好稍后见面再聊。"
	hud.reason_label.text = _status_or_notice(risk)
	hud.sub_status_label.text = "紧接 · B 会经过南侧近路" if day.schedule == "tight" else "错峰 · 南侧近路较安全"
	hud.status_label.text = _status_text()
	can_link = _walking_with_c()
	if not day.c.confirmed:
		preferred_contact = "C"
		hud.objective_label.text = "先确认与 C 在咖啡店南边会合"
		guidance = "点击 C 的消息确认新地点，再到地图上的南侧会合点。"
		set_action("确认与 C 会合", "confirm_c")
	elif not day.c.met:
		preferred_contact = "C"
		hud.objective_label.text = "走到标出的会合点，和 C 打招呼"
		guidance = "到会合点靠近 C 后，点击「与 C 会合」。"
		set_action("与 C 会合", "meet_c", _at_site(meeting_area) and _near_c())
	elif day.c.travel.is_empty():
		hud.objective_label.text = "和 C 商量怎么去拿饮料"
		guidance = "一起走可以聊天，也可以请她在这里等，自己去取杯。"
		set_action("决定怎么取饮料", "travel_c", _near_c())
	elif not day.c.cups:
		hud.objective_label.text = "去书店西南边的饮品台取两杯"
		var together: bool = day.c.travel == "together"
		set_action("在饮品台取杯", "collect_drinks", _at_site(DRINKS, together))
		if together and day.schedule == "tight":
			guidance = "两人都要到饮品台。南侧近路有 B，书店北侧能绕行。"
		elif together:
			guidance = "带 C 走到饮品台。南侧近路较安全，留意剩余时间。"
		else:
			guidance = "C 在会合点等你。自己取杯后，记得回去把饮料交给她。"
	elif not day.c.delivered:
		hud.objective_label.text = "把饮料交给 C，再一起去出口"
		guidance = "靠近 C 后点击交杯，接下来一起走进东南出口。"
		set_action("把饮料交给 C", "deliver_c", _near_c())
	else:
		hud.objective_label.text = "陪 C 到东南出口道别"
		guidance = "两个人都走进东南出口，再点击道别。"
		set_action("和 C 道别", "escort_c", _at_site(C_EXIT, true))
	if day.c.encounter == "open":
		guidance = "B 想问刚才看到的事。可以回应，也可以继续走开。"
		set_extra_action("回应 B", "talk_b")
	elif day.bag.state == "pending" and _near_c() and _at_bag():
		set_extra_action("提醒 C 拿文件袋", "return_bag")
	elif day.bookmark == "pending" and _at_site(BOOKMARK_SHELF):
		set_extra_action("从取物架拿书签", "take_bookmark")
	elif day.bookmark == "carrying" and _at_site(BOOKMARK_DROP):
		set_extra_action("把书签放到取物处", "return_bookmark")
	elif day.c.encounter == "none" and player_seen and player.position.distance_to(observer.position) <= 105.0:
		set_extra_action("和 B 说话", "talk_b")


func _draw_outing() -> void:
	if not day.c.delivered:
		_draw_site(meeting_area, "C · 会合点", "已确认" if day.c.confirmed else "先回消息", C_COLOR)
	_draw_site(DRINKS, "饮品台", "两杯外带" if not day.c.cups else "已取杯", Color("e0b67d"))
	_draw_site(C_EXIT, "东南出口", "两人一起到", C_COLOR)
	if day.bookmark == "pending":
		_draw_site(BOOKMARK_SHELF, "咖啡店取物架", "A 的书签", BOOKMARK_COLOR)
	elif day.bookmark == "carrying":
		_draw_site(BOOKMARK_DROP, "南侧取物处", "放下 A 的书签", BOOKMARK_COLOR)
	if day.bag.state == "pending":
		var spot: Vector2 = day.bag.position
		draw_rect(Rect2(spot + Vector2(-5, 13), Vector2(13, 9)), Color("d3cb8f"))
		_map_text(spot + Vector2(10, 28), "文件袋", 14, Color("d3cb8f"))
	if observer.visible:
		var status_color := Color("f18c81") if suspicion.retained_floor > 0.0 else UIKit.ACCENT_AMBER
		_map_text(observer.position + Vector2(-38, -25), suspicion.stage, 17, status_color)


func _debug_observers() -> Array:
	return [{
		"actor": observer,
		"route": patrol_route,
		"radius": SIGHT_RADIUS,
		"targets": [[player.position, player_seen], [companion.position, companion_seen]],
	}]


func _outing_action(id: String) -> void:
	match id:
		"confirm_c":
			if not day.c.confirmed:
				open_outing_phone("C")
		"meet_c":
			if day.c.confirmed and not day.c.met and _at_site(meeting_area) and _near_c():
				day.c.met = true
				day.post("C", "你到啦！我想喝杯外带，也替你选一杯。我们怎么去拿？", false, elapsed)
				_offer_travel()
		"travel_c":
			if day.c.met and day.c.travel.is_empty() and _near_c():
				_offer_travel()
		"collect_drinks":
			if not day.c.cups and not day.c.travel.is_empty() and _at_site(DRINKS, day.c.travel == "together"):
				show_choices("c_flavor", "选一杯给 C", "C 替你选了冰红茶。你想给她带哪杯？", FLAVORS, C_COLOR)
		"deliver_c":
			if day.c.cups and not day.c.delivered and _near_c():
				day.c.delivered = true
				var line := "谢谢，杯子还冰着。再陪我走到东南出口吧。"
				day.post("C", line, false, elapsed)
				_notify("C：" + line)
		"escort_c":
			if day.c.delivered and _at_site(C_EXIT, true):
				day.c.escorted = true
				_finish_c(false)
		"take_bookmark":
			if day.bookmark == "pending" and _at_site(BOOKMARK_SHELF):
				day.bookmark = "carrying"
				_notify("拿到 A 的书签。请送到南侧取物处。")
		"return_bookmark":
			if day.bookmark == "carrying" and _at_site(BOOKMARK_DROP):
				day.bookmark = "returned"
				day.post("A", "拿到了。谢谢你专门跑这一趟，今天一起挑书签的事我会记住。", false, elapsed)
				_notify("A 的书签已放到南侧取物处。")
		"return_bag":
			if day.bag.state == "pending" and _near_c() and _at_bag():
				day.bag.state = "returned"
				day.post("C", "差点忘了文件袋。你提醒得刚好，谢谢！", false, elapsed)
				_notify("C 已拿回文件袋。")
		"talk_b":
			if day.c.encounter == "open" or (day.c.encounter == "none" and _can_see(observer, player.position) and player.position.distance_to(observer.position) <= 105.0):
				_open_b_question()


func _outing_choice(id: String, index: int) -> void:
	match id:
		"c_travel":
			if not day.c.met or not day.c.travel.is_empty() or not _near_c() or index not in [0, 1]:
				return
			day.c.travel = "together" if index == 0 else "solo"
			if index == 1:
				_place_bag()
				day.post("C", "我在这儿等你。文件袋也先放在这里，拿完饮料记得回来。", false, elapsed)
			else:
				day.post("C", "好，一起过去。想牵手的话，就走近一点。", false, elapsed)
		"c_flavor":
			if day.c.cups or day.c.travel.is_empty() or index not in [0, 1] or not _at_site(DRINKS, day.c.travel == "together"):
				return
			day.c.cups = true
			day.c.flavor = FLAVORS[index]
			var line := "柚子的酸味刚好能醒醒神。" if index == 0 else "刚下课就闻到桂花香，真好。"
			day.post("C", "我给你选了%s。" % day.c.flavor, true, elapsed)
			if day.c.travel == "together":
				_place_bag()
				day.post("C", line + " 我把文件袋放在台边了，待会儿别忘了。", false, elapsed)
				_notify("C：" + line + " 文件袋暂放台边。")
			else:
				day.post("C", line + " 我在会合点等你。", false, elapsed)
		"b_encounter":
			if day.c.encounter == "open":
				if index == 2:
					_leave_b()
				elif index in [0, 1]:
					_answer_b(index)


func _outing_phone_options() -> Dictionary:
	return {
		"C": [] if day.c.confirmed else ["我会到咖啡店南边和你会合。"],
		"A": ["今天赶时间，书签先留在取物架吧。"] if day.bookmark == "pending" else [],
		"B": B_EXPLANATIONS if followup_posted and day.c.encounter == "left" else [],
	}


func _outing_phone_status() -> Dictionary:
	var a_status := "无待办消息"
	if day.bookmark == "pending":
		a_status = "书签落在取物架，可顺路取送或发消息说明"
	elif day.bookmark == "carrying":
		a_status = "书签在手，送到南侧取物处"
	elif day.bookmark == "returned":
		a_status = "书签已送到南侧取物处"
	elif day.bookmark == "declined":
		a_status = "已告诉 A 今天顾不上取书签"
	var b_status := "暂无新追问"
	if day.c.encounter == "open":
		b_status = "正在当面询问，可收起手机选择回应"
	elif day.c.encounter == "left":
		b_status = "待回复追问（普通消息，无回复时限）" if followup_posted else "已离开现场，等待 B 发来消息"
	elif day.c.encounter == "answered":
		b_status = str(day.c.b_result)
	return {
		"A": a_status,
		"B": b_status,
		"C": _status_text() + " · 对话不暂停时间",
	}


func _outing_reply(contact: String, index: int) -> void:
	if contact == "C" and index == 0 and not day.c.confirmed:
		day.c.confirmed = true
		day.c.confirmation = "late" if day.a.c_late else "followup"
		companion.show()
		day.post("C", "我会到咖啡店南边和你会合。", true, elapsed)
		day.post("C", "好，我就在南侧会合点。见面再说吧。", false, elapsed)
		_notify("已确认南侧会合点。到场后和 C 打招呼。")
	elif contact == "A" and index == 0 and day.bookmark == "pending":
		day.bookmark = "declined"
		day.post("A", "今天赶时间，书签先留在取物架吧。", true, elapsed)
		day.post("A", "知道啦。那我改天自己去取，谢谢你先告诉我。", false, elapsed)
	elif contact == "B" and index in [0, 1] and followup_posted and day.c.encounter == "left":
		_answer_b(index)


func _outing_timeout() -> void:
	_finish_c(true)


func _walking_with_c() -> bool:
	return day.c.met and (day.c.travel == "together" or day.c.delivered)


func _near_c() -> bool:
	return companion.visible and player.position.distance_to(companion.position) <= 92.0 and _line_clear(player.position, companion.position)


func _at_bag() -> bool:
	var spot: Vector2 = day.bag.position
	return player.position.distance_to(spot) <= 56.0 and _line_clear(player.position, spot)


func _place_bag() -> void:
	day.bag.state = "pending"
	day.bag.position = companion.position


func _offer_travel() -> void:
	show_choices("c_travel", "怎么去取饮料？", "C 想和你一起去，也可以留在这里等你回来。", ["一起去拿。", "请你在这里等，我去拿。"], C_COLOR)


func _b_question() -> String:
	match int(day.c.sighting):
		3: return "我刚看见你和 C 牵手。你今天到底约了谁？"
		2: return "我看见你和 C 一直走在一起。你们约好了？"
		_: return "刚看见你也在商场。你是来取饮料的？"


func _open_b_question() -> void:
	if day.c.encounter == "none":
		day.c.encounter = "open"
		day.post("B", _b_question(), false, elapsed)
	show_choices("b_encounter", "B · 路上碰面", _b_question(), B_EXPLANATIONS + ["先走，稍后用手机回。"], UIKit.ACCENT_AMBER)


func _leave_b() -> void:
	day.c.encounter = "left"
	b_left_at = elapsed
	if choice_id == "b_encounter":
		close_choices()
	_notify("先离开了。B 记得实际目击，稍后会发消息。")


func _answer_b(index: int) -> void:
	day.c.encounter = "answered"
	day.c.b_reply = index
	var reaction := "好，我听到了。等会儿见。"
	if index == 0 and day.c.sighting == 3:
		reaction = "我刚看见你和 C 牵手，偶遇的说法对不上。等会儿再说。"
	elif day.c.sighting >= 2:
		reaction = "我听到了。你和 C 刚才一起走的事，我也记得。"
	day.c.b_result = reaction
	day.post("B", B_EXPLANATIONS[index], true, elapsed)
	day.post("B", reaction, false, elapsed)
	_notify("B：" + reaction)


func _status_text() -> String:
	if day.c.delivered:
		return "饮料已交给 C · 接下来一起去出口"
	if day.c.cups:
		return "两杯在手 · C 的是%s" % day.c.flavor
	if day.c.travel == "solo":
		return "C 在会合点等候 · 取杯后回来"
	if day.c.travel == "together":
		return "与 C 一起去饮品台"
	return "会合已确认" if day.c.confirmed else "会合待确认"


func _finish_c(timed_out: bool) -> void:
	day.c.timed_out = timed_out
	day.c.elapsed = elapsed
	var line: String
	if day.c.escorted:
		line = "谢谢你陪我走到出口。两杯饮料都拿到了，下次也记得提前跟我说。"
	elif not day.c.met:
		line = "我要去下一站了。今天没见上，下次请把时间和地点先说清楚。"
	elif day.c.delivered:
		line = "饮料我收到了。时间到了，我先去下一站，今天没能一起走到出口。"
	elif day.c.cups:
		line = "你取到饮料了，可是我没等到你交给我。时间到了，我得先走。"
	else:
		line = "今天见上面了，可惜没来得及拿饮料。我得先去下一站。"
	day.post("C", line, false, elapsed)
	finish_outing("和 C 道别" if day.c.escorted else "C 得先出发了", line)
