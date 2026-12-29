extends RefCounted
## 当前进程内的简短情境教学；只读主场景提供的事实，不代替任何操作。

var enabled: bool = true
var seen: Dictionary = {}
var current_key: String = ""


func begin_round(allow_hints: bool = true) -> void:
	enabled = allow_hints
	current_key = ""


func skip() -> void:
	enabled = false
	current_key = ""


func restart() -> void:
	enabled = true
	seen.clear()
	current_key = ""


func update(facts: Dictionary) -> Dictionary:
	current_key = ""
	_record_actions(facts)
	var phase: String = str(facts.get("phase", "intro"))
	if not enabled or phase in ["intro", "success", "timeout"]:
		return _empty()
	if phase == "practice":
		if not bool(facts.get("practice_moved", false)):
			if _new("practice_move"):
				return _show("practice_move", "用 WASD 或方向键移动，A 会与你同行。这里不计时，准备好再开始。")
		elif _new("practice_start"):
			return _show("practice_start", "走得不错。点击「开始约会」回到出发点，开始正式计时。")
		return _empty()
	if phase != "running":
		return _empty()
	var phone_open: bool = str(facts.get("phone_mode", "closed")) != "closed"
	var contact: String = str(facts.get("selected_contact", ""))
	var b_phase: String = str(facts.get("b_phase", "none"))
	var c_pending: bool = bool(facts.get("c_sent", false)) and int(facts.get("c_reply", -1)) == -1
	var c_late: bool = bool(facts.get("c_late", false))
	var c_remaining: float = float(facts.get("c_remaining", 0.0))
	var window_state: String = str(facts.get("window_state", "unseen"))
	var window_response: int = int(facts.get("window_response", -1))

	if b_phase == "face" and _new("b_face"):
		if phone_open:
			return _show("b_face", "B 正在等你解释。先收起手机，再点说辞；也能继续移动离开现场。")
		if not bool(facts.get("b_panel_visible", true)):
			return _show("b_face", "点击底部「继续和 B 交谈」打开说辞，也可以继续移动离开现场。")
		return _show("b_face", "B 正在当面质问。点击一句说辞，或选择离开；交涉时计时和世界仍在继续。")

	if c_pending and not c_late and c_remaining > 0.0 and c_remaining <= 5.0 and _new("c_urgent"):
		var seconds: int = ceili(c_remaining)
		if phone_open and contact == "C":
			return _show("c_urgent", "C 的回复只剩 %d 秒，在手机里点一条回复；读消息不会暂停计时。" % seconds)
		if phone_open:
			return _show("c_urgent", "C 的回复只剩 %d 秒。点击 C 联系人，再选一条回复；时间仍在走。" % seconds)
		return _show("c_urgent", "C 的回复只剩 %d 秒。点击她的新消息提示，选一条回复；时间仍在走。" % seconds)

	if b_phase == "phone" and _new("b_phone"):
		if phone_open and contact == "B":
			return _show("b_phone", "在手机里点一句解释。B 先前看到的事情仍会影响结果。")
		if phone_open:
			return _show("b_phone", "B 发来追问。点击 B 联系人，再选一句解释；手机不会暂停场景。")
		return _show("b_phone", "B 发来追问。点击她的新消息提示，选择解释；离开并没有清掉她的目击。")

	if c_pending:
		if c_late and _new("c_late"):
			if phone_open and contact == "C":
				return _show("c_late", "C 的消息已逾期，仍可在手机里补回；错过消息不会单独结束约会。")
			return _show("c_late", "C 的消息已逾期，仍能在她的聊天里补回；错过消息不会单独结束约会。")
		if not c_late:
			if phone_open and contact == "C" and _new("c_reply"):
				return _show("c_reply", "在手机里点一条回复。剩余时间显示在消息旁，读消息和选择都不会暂停。")
			if _new("c_open"):
				if phone_open:
					return _show("c_open", "C 发来消息。点击手机里的 C 联系人查看；计时和人物仍会继续。")
				return _show("c_open", "C 发来消息。点击右上通知查看，再选一句回复；手机打开时仍会计时。")
			if _new("c_reply"):
				return _show("c_reply", "回到 C 的聊天，点击一条回复。正式约会不会因为处理消息而暂停。")

	if window_state == "invited" and _new("a_invite"):
		if phone_open:
			return _show("a_invite", "A 想和你看看橱窗。点击底部「回应 A」切回现场，再选择回应。")
		if not bool(facts.get("a_panel_visible", true)):
			return _show("a_invite", "点击底部「回应 A」打开她的现场选项；愿意或先去咖啡店都由你决定。")
		return _show("a_invite", "A 邀你看看书店橱窗。点击一个回应，愿意或先去咖啡店都由你决定。")
	if window_state == "watching":
		if window_response == -1 and _new("a_choice"):
			if phone_open:
				return _show("a_choice", "A 在等你选书签。点击底部「回应 A」切回现场，再点喜欢的那一枚。")
			if not bool(facts.get("a_panel_visible", true)):
				return _show("a_choice", "点击底部「回应 A」打开书签选项，再点自己喜欢的那一枚。")
			return _show("a_choice", "A 问你喜欢哪枚书签。点击自己的选择，再陪她一起看看橱窗。")
		if _new("a_watch"):
			if bool(facts.get("window_together", false)):
				return _show("a_watch", "两个人都到橱窗旁了。陪她看一小会儿，进度会随实际停留增加。")
			return _show("a_watch", "往书店橱窗的标记处靠近，等 A 也到位。两人一起看时，陪伴进度才会增加。")

	var suspicion: float = float(facts.get("suspicion", 0.0))
	var floor_value: float = float(facts.get("retained_floor", 0.0))
	if suspicion >= 15.0 or floor_value > 0.0:
		var player_visible: bool = bool(facts.get("player_seen", false))
		var a_visible: bool = bool(facts.get("a_seen", false))
		if player_visible:
			if a_visible and bool(facts.get("near_pair", false)):
				if bool(facts.get("holding", false)) and _new("b_handholding"):
					return _show("b_handholding", "B 正看见你们牵手，疑心增加得更快。留意她的位置，墙体能挡住目击。")
				if not bool(facts.get("holding", false)) and _new("b_nearby"):
					return _show("b_nearby", "B 看见你们近处同行。松手后一起走也会引起注意，留意遮挡和疑心变化。")
			elif _new("b_solo"):
				return _show("b_solo", "B 看见你，持续被看见会引起注意。留意她的位置和遮挡，别只看手机。")
		elif floor_value > 0.0 and _new("b_hidden_evidence"):
			return _show("b_hidden_evidence", "B 现在看不见你，新的目击已停止；先前形成的疑心仍会保留。")
		elif floor_value <= 0.0 and _new("b_hidden"):
			if a_visible:
				return _show("b_hidden", "B 现在只看见 A，没有新增对你的目击；已有的短暂注意会逐渐消退。")
			return _show("b_hidden", "B 现在看不见你，暂时没有新增目击；短暂注意会逐渐消退。")

	if _new("goal"):
		return _show("goal", "陪 A 一起走进东侧绿色咖啡店。用移动键带路，其他动作都能点击。")
	return _empty()


func _record_actions(facts: Dictionary) -> void:
	var phase: String = str(facts.get("phase", "intro"))
	if bool(facts.get("practice_moved", false)):
		seen["practice_move"] = true
	if phase == "running":
		seen["practice_start"] = true
	elif phase == "success":
		seen["goal"] = true
	if bool(facts.get("c_sent", false)):
		if str(facts.get("phone_mode", "closed")) != "closed" and str(facts.get("selected_contact", "")) == "C":
			seen["c_open"] = true
		if int(facts.get("c_reply", -1)) >= 0:
			for key in ["c_open", "c_reply", "c_urgent", "c_late"]:
				seen[key] = true
	var window_state: String = str(facts.get("window_state", "unseen"))
	if window_state in ["watching", "completed", "declined", "left", "unfinished"]:
		seen["a_invite"] = true
	if int(facts.get("window_response", -1)) >= 0:
		seen["a_choice"] = true
	if window_state == "completed":
		seen["a_watch"] = true
	var b_phase: String = str(facts.get("b_phase", "none"))
	if b_phase in ["await_message", "phone", "resolved"]:
		seen["b_face"] = true
	if b_phase == "resolved":
		seen["b_phone"] = true


func _new(key: String) -> bool:
	return not bool(seen.get(key, false))


func _show(key: String, text: String) -> Dictionary:
	current_key = key
	return {"key": key, "text": text}


func _empty() -> Dictionary:
	return {"key": "", "text": ""}
