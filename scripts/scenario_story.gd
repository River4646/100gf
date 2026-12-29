extends RefCounted
## 单轮场景的消息与交涉事实；地图、视线、移动和怀疑数值仍由主场景负责。

const C_SEND_SECONDS: float = 6.0
const C_DEADLINE_SECONDS: float = 18.0
const B_FOLLOWUP_DELAY: float = 2.0
const B_REPLIES: Array[String] = ["她只是我碰巧遇到的同学。", "我在工作，今天约好陪这位客户去咖啡店。"]
const C_REPLIES: Array[String] = ["下课后我们通话，我记着。", "我这会儿在忙，稍后会认真回复你。", "今天没空陪你，改天我再约你。"]
const DAY_C_REPLIES: Array[String] = ["好，下课后在商场会合。我会来。", "我这会儿有事，稍后再确认。", "我现在没法确认，到了再联系。"]

var day_mode: bool = false
var revision: int = 0
var b_phase: String = "none"
var b_feedback: String = ""
var c_sent: bool = false
var c_deadline: float = C_DEADLINE_SECONDS
var c_reply: int = -1
var c_late: bool = false
var seen_nearby: bool = false
var seen_handholding: bool = false
var seen_player: bool = false
var a_reactions: Array[String] = []
var question_count: int = 0
var followup_count: int = 0
var b_reply: int = -1
var b_channel: String = ""
var b_result: String = "未发生交涉。"
var c_result: String = ""
var a_result: String = "正在前往咖啡店。"
var date_summary: String = ""
var date_closing: String = ""
var b_risk_worsened: bool = false

var _threads: Dictionary = {"A": [], "B": [], "C": []}
var _unread: Dictionary = {"A": 0, "B": 0, "C": 0}
var _left_at: float = -1.0
var _resolved_evidence: int = 0
var _resolved_at: float = -1.0
var _phone_busy_noted: bool = false
var _finished: bool = false
var _finished_at: float = 0.0


func reset() -> void:
	b_phase = "none"
	b_feedback = ""
	c_sent = false
	c_deadline = C_DEADLINE_SECONDS
	c_reply = -1
	c_late = false
	seen_nearby = false
	seen_handholding = false
	seen_player = false
	a_reactions.clear()
	question_count = 0
	followup_count = 0
	b_reply = -1
	b_channel = ""
	b_result = "未发生交涉。"
	c_result = ""
	a_result = "正在前往咖啡店。"
	date_summary = ""
	date_closing = ""
	b_risk_worsened = false
	_threads = {"A": [], "B": [], "C": []}
	_unread = {"A": 0, "B": 0, "C": 0}
	_left_at = -1.0
	_resolved_evidence = 0
	_resolved_at = -1.0
	_phone_busy_noted = false
	_finished = false
	_finished_at = 0.0
	# revision 是界面失效标记，跨重试递增，避免相同计数让界面漏刷。
	revision += 1
	_message("A", "东侧那家咖啡店，你说好陪我去的。一起走吧！", false, 0.0)


func advance(now: float) -> void:
	if _finished:
		return
	if not c_sent and now >= C_SEND_SECONDS:
		c_sent = true
		var invitation := "我马上要进教室了，能先回我一下吗？下课后想和你通个电话。"
		if day_mode:
			invitation = "我马上要上课了。下课后在商场碰面，一起取两杯饮料好吗？上课前回我一句。"
		_message("C", invitation, false, C_SEND_SECONDS, "timed")
	if c_sent and c_reply == -1 and not c_late and now >= c_deadline:
		c_late = true
		_message("C", "刚才一直在等你。我先去上课了，看到后还是回我一下吧。", false, c_deadline)
	if b_phase == "await_message" and now >= _left_at + B_FOLLOWUP_DELAY:
		b_phase = "phone"
		followup_count += 1
		b_feedback = _phone_question()
		_message("B", b_feedback, false, _left_at + B_FOLLOWUP_DELAY)


func record_sighting(player_visible: bool, a_visible: bool, nearby: bool, holding: bool, now: float) -> void:
	if _finished:
		return
	var changed: bool = false
	if player_visible and not seen_player:
		seen_player = true
		changed = true
	# 不能从“只看到 A”或跨墙的距离推断双人关系；输入来自主场景真实射线。
	if player_visible and a_visible and nearby:
		if not seen_nearby:
			seen_nearby = true
			changed = true
		if holding and not seen_handholding:
			seen_handholding = true
			changed = true
	if changed:
		revision += 1
	var live_pair: bool = player_visible and a_visible and nearby
	var new_evidence: bool = _evidence_level() > _resolved_evidence
	var repeated_exposure: bool = live_pair and now - _resolved_at >= 2.0
	if b_phase == "resolved" and not b_risk_worsened and (new_evidence or repeated_exposure):
		b_risk_worsened = true
		if holding and live_pair:
			b_feedback = "解释之后，B 又看见你们牵手，新的目击让她更不相信刚才的说法。"
			_message("B", "你刚解释完，我又看见你们牵手了。这件事还没说清楚。", false, now)
		else:
			b_feedback = "解释之后，B 又看见你与 A 近处同行，她保留了新的疑心。"
			_message("B", "你们后来一直走在一起，我会记得今天的情况。", false, now)
		b_result += " 解释后继续出现双人亲密目击，风险再次升高。"


func begin_question(now: float) -> bool:
	if _finished or question_count > 0 or b_phase != "none":
		return false
	question_count = 1
	b_phase = "face"
	if seen_handholding:
		b_feedback = "B：我刚才看见你们牵手了。她是谁？别告诉我只是偶遇。"
	elif seen_nearby:
		b_feedback = "B：我看见你和她一直走在一起。今天是来陪她的吗？"
	else:
		b_feedback = "B：这么巧，你也在商场？这位是……今天是来做什么的？"
	b_result = "已发起当面质问，尚未解释。"
	_message("B", "【当面】" + b_feedback.trim_prefix("B："), false, now, "normal", false)
	_react_a("你们认识？我们还要一起去咖啡店呢。", now)
	return true


func leave_question(now: float) -> void:
	if _finished or b_phase != "face":
		return
	b_phase = "await_message"
	_left_at = now
	b_feedback = "你离开了现场。B 的目击与怀疑保留，她会通过手机追问。"
	b_result = "离开现场，尚未解释。"
	_message("B", "【当面】我先走了，稍后再说。", true, now)


func choose_b(index: int, channel: String, now: float) -> Dictionary:
	if _finished or (channel != "face" and channel != "phone") or b_phase != channel:
		return {}
	if channel == "face" and index == 2:
		leave_question(now)
		return {}
	if index < 0 or index >= B_REPLIES.size():
		return {}
	var prefix: String = "【当面】" if channel == "face" else ""
	var result: Dictionary
	var reply_text: String
	b_reply = index
	b_channel = channel
	_message("B", prefix + B_REPLIES[index], true, now)
	if index == 0:
		if seen_handholding:
			b_feedback = "说辞矛盾：B 记得你们牵过手，不能把她说成只是偶遇的同学。"
			b_result = "解释被历史牵手证据否定，B 仍有强烈疑心。"
			reply_text = "我亲眼看见你们牵手了。只是偶遇的同学？这和你说的对不上。"
			result = {"suspicion": 88.0, "floor": 70.0}
		else:
			b_feedback = "暂时搪塞：B 没看见牵手，接受这次解释，但会记得今天的情况。"
			b_result = "没有历史牵手证据，暂时用同学说辞搪塞；疑心未清空。"
			reply_text = "同学吗……这次先听你的，今天的情况我还记着。"
			result = {"suspicion": 35.0, "floor": 25.0}
		if channel == "face":
			_react_a("只是碰巧遇到的同学？我们明明约好了，你这么说我会不舒服。", now)
	else:
		b_feedback = "暂时缓和：说明约好的工作陪伴，B 停止追问，但保留疑心与目击事实。"
		b_result = "已说明在工作陪约好的客户，B 暂时缓和但没有完全相信。"
		if seen_handholding:
			reply_text = "工作我听到了，但牵手这件事我也记着。今天先不追问，之后再说清楚。"
			result = {"suspicion": 50.0, "floor": 40.0}
		else:
			reply_text = "原来是约好的工作。我先不耽误你，但今天的情况我还会记着。"
			result = {"suspicion": 40.0, "floor": 30.0}
		if channel == "face":
			_react_a("约好陪我没错，但当着我只说‘客户’，听着还是有点生分。", now)
		else:
			_react_a("解释完了吗？我还在等你一起走。", now)
	b_phase = "resolved"
	_resolved_evidence = _evidence_level()
	_resolved_at = now
	_message("B", prefix + reply_text, false, now, "normal", channel == "phone")
	return result


func choose_c(index: int, now: float) -> void:
	if _finished or not c_sent or c_reply != -1 or index < 0 or index >= C_REPLIES.size():
		return
	# 先处理期限，以免恰好到期这一帧的按钮点击被记为准时。
	advance(now)
	c_reply = index
	c_late = c_late or now >= c_deadline
	_message("C", (DAY_C_REPLIES if day_mode else C_REPLIES)[index], true, now)
	if day_mode:
		_reply_to_day_confirmation(index, now)
		return
	var answer: String
	match index:
		0:
			c_result = "承诺下课后通话（承诺待履行）。"
			answer = "那我下课再找你，别忘了我们说好的通话。"
		1:
			c_result = "说明正在忙，承诺稍后认真回复（承诺待履行）。"
			answer = "好，我等你忙完。稍后记得好好回我哦。"
		_:
			c_result = "明确今天没空、改天再约；C 有些失落，但不再继续等今天的陪伴。"
			answer = "好吧，今天我就不等了。改天你来约我。"
	if c_late:
		answer = "刚才的回复时限已经过了，我等过你了。" + answer
	_message("C", answer, false, now)


func _reply_to_day_confirmation(index: int, now: float) -> void:
	var answer: String
	if index == 0 and not c_late:
		c_result = "已确认下课后会合。"
		answer = "说好了。下课我把会合点发给你，到时见。"
	elif index == 0:
		c_result = "已迟回，仍须重新确认会合点。"
		answer = "刚才没等到你的消息，我会先去备用会合点。到商场再跟我确认一下。"
	else:
		c_result = "已回消息，尚未确认会合。"
		answer = "好，那会合暂时不算定了。到了商场记得再确认。"
	_message("C", answer, false, now)


func mark_read(contact: String) -> void:
	if _unread.has(contact) and int(_unread[contact]) > 0:
		_unread[contact] = 0
		revision += 1


func note_phone_busy(now: float) -> void:
	if _finished or _phone_busy_noted:
		return
	_phone_busy_noted = true
	_react_a("我在你旁边呢。消息看完，也看看路、陪我走吧。", now)


func set_date_context(summary_text: String, closing_text: String = "") -> void:
	if _finished:
		return
	date_summary = summary_text
	date_closing = closing_text


func finish(arrived: bool, now: float) -> void:
	if _finished:
		return
	advance(now)
	_finished = true
	_finished_at = now
	if arrived:
		a_result = "两人一起到店，完成本次约会。"
		_react_a(date_closing if not date_closing.is_empty() else "终于一起到啦。先坐下，今天剩下的时间也分我一点。", now)
	else:
		a_result = "约定时间耗尽，两人没有一起到店。"
		_react_a(date_closing if not date_closing.is_empty() else "时间到了，我们还没一起走到店里。下次别把约好的事忘了。", now)
	if day_mode:
		_react_a("我该走啦。下次来，也留点时间给我们慢慢逛吧。" if arrived else "我先走了。下次见面时，给我们多留一点时间吧。", now)


func summary(now: float) -> String:
	var at: float = _finished_at if _finished else now
	var a_line: String = "A：" + a_result
	if not date_summary.is_empty():
		a_line += "\n" + date_summary
	if not a_reactions.is_empty():
		a_line += "\n现场反应：" + " / ".join(a_reactions)
	var b_line: String = "B：" + _b_summary() + "\n历史目击：" + _evidence_summary()
	var c_line: String = "C：" + _c_summary(at)
	return a_line + "\n\n" + b_line + "\n\n" + c_line


func phone_data(now: float) -> Dictionary:
	var at: float = _finished_at if _finished else now
	var b_options: Array[String] = []
	var c_options: Array[String] = []
	if not _finished:
		if b_phase == "phone":
			b_options.assign(B_REPLIES)
		if c_sent and c_reply == -1:
			c_options.assign(DAY_C_REPLIES if day_mode else C_REPLIES)
	return {
		"threads": _threads.duplicate(true),
		"unread": _unread.duplicate(),
		"status": {"A": a_result, "B": _b_status(), "C": _c_status(at)},
		"options": {"A": [], "B": b_options, "C": c_options}
	}


func _message(contact: String, text: String, outgoing: bool, at: float, kind: String = "normal", notify: bool = true) -> void:
	_threads[contact].append({"text": text, "outgoing": outgoing, "at": at, "kind": kind})
	if not outgoing and notify:
		_unread[contact] = int(_unread[contact]) + 1
	revision += 1


func _react_a(text: String, now: float) -> void:
	a_reactions.append(text)
	_message("A", text, false, now)


func _phone_question() -> String:
	if seen_handholding:
		return "你刚才先走了，但我看到你们牵手这件事不会消失。现在可以解释她是谁了吗？"
	if seen_nearby:
		return "你刚才没说清楚就走了。一直和你走在一起的人，到底是谁？看到后回我。"
	return "刚才还没聊完你就走了。今天来商场是做什么？看到后解释一下吧。"


func _evidence_level() -> int:
	if seen_handholding:
		return 2
	return 1 if seen_nearby else 0


func _evidence_summary() -> String:
	if seen_handholding:
		return "曾同时看见主角与 A 近处同行、牵手。"
	if seen_nearby:
		return "曾同时看见主角与 A 近处同行，没有牵手目击。"
	if seen_player:
		return "曾看见主角，没有记录双人同行或牵手证据。"
	return "未目击主角，没有记录双人同行或牵手证据。"


func _b_summary() -> String:
	match b_phase:
		"face":
			return "当面质问尚未处理，解释未完成。"
		"await_message":
			return "离开现场，手机追问尚未送达；解释未完成，怀疑仍保留。"
		"phone":
			return "离开后已收到手机追问，仍未解释；怀疑仍保留。"
		_:
			return b_result


func _b_status() -> String:
	match b_phase:
		"face":
			return "正在当面交涉：收起手机后点击说辞，或继续移动离开；时间不暂停"
		"await_message":
			return "已离开，等待 B 的追问；怀疑保留"
		"phone":
			return "待回复：离开后的追问（普通消息，无回复时限）"
		"resolved":
			return b_feedback
		_:
			if seen_handholding:
				return "已被目击牵手，尚未交涉"
			if seen_nearby:
				return "已被目击近处同行，尚未交涉"
			return "已被 B 目击，尚未交涉" if seen_player else "暂无新消息"


func _c_status(now: float) -> String:
	if not c_sent:
		return "尚无消息"
	if c_reply != -1:
		return ("逾期补回 · " if c_late else "准时回复 · ") + c_result
	if _finished:
		if c_late or now >= c_deadline:
			return "本轮已结束 · 逾期未回复"
		return "未处理／尚未到期 · 结束时剩余 %d 秒" % ceili(maxf(0.0, c_deadline - now))
	if c_late or now >= c_deadline:
		return "已逾期 · 仍可补回，约会继续"
	return "限时消息 · 剩余 %d 秒" % ceili(maxf(0.0, c_deadline - now))


func _c_summary(now: float) -> String:
	if not c_sent:
		return "尚未收到本轮限时消息。"
	if c_reply != -1:
		return ("逾期补回；曾错过回复时限。" if c_late else "准时回复。") + c_result
	if c_late or now >= c_deadline:
		return "已逾期且未回复，C 等过你的消息。"
	return "未处理／尚未到期，结束时仍余 %d 秒。" % ceili(maxf(0.0, c_deadline - now))
