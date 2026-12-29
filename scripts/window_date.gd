extends RefCounted
## 本轮一次可选的橱窗陪伴；坐标和遮挡由主场景提供，不改变人物或世界时间。

const INVITE_ZONE: Rect2 = Rect2(330, 315, 96, 180)
const WATCH_ZONE: Rect2 = Rect2(370, 330, 48, 132)
const WATCH_SECONDS: float = 4.0
const WATCH_MARGIN: float = 20.0
const LEAVE_MARGIN: float = 65.0
const INVITE_LEAVE_MARGIN: float = 40.0
const TOGETHER_DISTANCE: float = 100.0
const LEAVE_DISTANCE: float = 155.0
const LEAVE_GRACE_SECONDS: float = 0.8

var state: String = "unseen"
var accepted: bool = false
var response: int = -1
var progress: float = 0.0
var invitation_count: int = 0
var invited_at: float = -1.0
var accepted_at: float = -1.0
var responded_at: float = -1.0
var revision: int = 0

var _lines: Array[String] = []
var _outside_seconds: float = 0.0
var _together: bool = false
var _finished: bool = false


func reset() -> void:
	state = "unseen"
	accepted = false
	response = -1
	progress = 0.0
	invitation_count = 0
	invited_at = -1.0
	accepted_at = -1.0
	responded_at = -1.0
	_lines.clear()
	_outside_seconds = 0.0
	_together = false
	_finished = false
	revision += 1


func advance(delta: float, now: float, player_position: Vector2, a_position: Vector2, clear_between: bool, can_invite: bool) -> void:
	if _finished:
		return
	var step: float = maxf(delta, 0.0)
	if state == "unseen":
		if can_invite and INVITE_ZONE.has_point(player_position) and INVITE_ZONE.has_point(a_position):
			state = "invited"
			invitation_count += 1
			invited_at = now
			_line("看，书店橱窗里的书签好漂亮。陪我看一会儿？")
		return
	if state == "invited":
		var nearby: Rect2 = INVITE_ZONE.grow(INVITE_LEAVE_MARGIN)
		var outside_invitation: bool = not nearby.has_point(player_position) or not nearby.has_point(a_position)
		_outside_seconds = _outside_seconds + step if outside_invitation else 0.0
		if _outside_seconds >= LEAVE_GRACE_SECONDS:
			state = "ignored"
			_line("你没回答就走了呀……那先走吧。")
		return
	if state != "watching":
		return
	var gap: float = player_position.distance_to(a_position)
	var approach_zone: Rect2 = WATCH_ZONE.grow(LEAVE_MARGIN)
	var truly_left: bool = not approach_zone.has_point(player_position) or not approach_zone.has_point(a_position) or gap > LEAVE_DISTANCE
	_outside_seconds = _outside_seconds + step if truly_left else 0.0
	if _outside_seconds >= LEAVE_GRACE_SECONDS:
		state = "left"
		_together = false
		_line("刚才不是说陪我看一会儿吗？……好，先走吧。")
		return
	var watch_area: Rect2 = WATCH_ZONE.grow(WATCH_MARGIN)
	var together_now: bool = watch_area.has_point(player_position) and watch_area.has_point(a_position) and gap <= TOGETHER_DISTANCE and clear_between
	if together_now != _together:
		_together = together_now
		revision += 1
	if _together:
		var previous: float = progress
		progress = minf(WATCH_SECONDS, progress + step)
		if progress != previous:
			revision += 1
	_try_complete()


func choose(index: int, now: float) -> void:
	if _finished or index < 0 or index > 1:
		return
	if state == "invited":
		_outside_seconds = 0.0
		if index == 0:
			accepted = true
			accepted_at = now
			state = "watching"
			_line("好呀，就在这边。星空蓝和暖金色，你更喜欢哪一个？")
		else:
			state = "declined"
			_line("好，那先去咖啡店。下次有空再慢慢看吧。")
	elif state == "watching" and response == -1:
		response = index
		responded_at = now
		if response == 0:
			_line("星空蓝很安静呢，像把夜色夹进书里。我也喜欢。")
		else:
			_line("金色像把阳光夹进书里。听你这么说，我也有点心动。")
		_try_complete()


func drain_lines() -> Array[String]:
	var result: Array[String] = []
	result.assign(_lines)
	_lines.clear()
	return result


func prompt_text() -> String:
	if _finished:
		return ""
	if state == "invited":
		return "A：那边的书签好漂亮，陪我看一会儿？"
	if state == "watching" and response == -1:
		return "A：深蓝的像星空，金色的像阳光。你更喜欢哪一个？"
	return ""


func options() -> Array[String]:
	if _finished:
		return []
	if state == "invited":
		return ["好，陪你看一会儿。", "我们先去咖啡店吧。"]
	if state == "watching" and response == -1:
		return ["深蓝星空书签。", "金色书签。"]
	return []


func status_text() -> String:
	match state:
		"invited":
			return "A 想和你一起看看书店橱窗"
		"watching":
			if progress >= WATCH_SECONDS and response == -1:
				return "已经一起看了一会儿 · A 还在等你说喜欢哪枚书签"
			if _together:
				return "一起看橱窗  %.1f / %.0f 秒" % [progress, WATCH_SECONDS]
			return "靠近橱窗，等 A 一起看看 · 已陪看 %.1f / %.0f 秒" % [progress, WATCH_SECONDS]
		"completed":
			return "一起看过橱窗 · 聊到了" + _bookmark_name()
		"declined":
			return "已和 A 说好先去咖啡店"
		"ignored":
			return "没有回应 A 的橱窗邀请"
		"left":
			return "答应后先离开了橱窗 · 陪看 %.1f 秒" % progress
		"unfinished":
			return "橱窗陪伴尚未完成 · 陪看 %.1f 秒" % progress
		_:
			return ""


func finish(_arrived: bool) -> void:
	if _finished:
		return
	if state == "watching":
		_try_complete()
		if state != "completed":
			state = "unfinished"
	elif state == "invited":
		state = "ignored"
	_finished = true
	revision += 1


func summary() -> String:
	match state:
		"unseen":
			return "橱窗：没有遇到这次邀请，未参与。"
		"invited":
			return "橱窗：A 提出邀请，尚未回应。"
		"declined":
			return "橱窗：明确婉拒，和 A 说好先去咖啡店。"
		"ignored":
			return "橱窗：A 提出邀请后没有得到回应。"
		"left":
			return "橱窗：答应后先离开，累计陪看 %.1f 秒；%s。" % [progress, _response_summary()]
		"watching", "unfinished":
			return "橱窗：已答应，但陪伴与交流尚未完成，累计陪看 %.1f 秒；%s。" % [progress, _response_summary()]
		"completed":
			return "橱窗：两人一起陪看了 %.0f 秒，聊到了%s，A 记得这段陪伴。" % [WATCH_SECONDS, _bookmark_name()]
	return ""


func closing_line(arrived: bool) -> String:
	if arrived:
		match state:
			"completed":
				return "到啦。刚才一起看的%s，我还记着呢。" % _bookmark_name()
			"declined":
				return "咖啡店到了，橱窗就留到下次有空再看吧。"
			"ignored", "invited":
				return "到了，先坐吧。刚才问你看橱窗，还没听到你的回答呢。"
			"left":
				return "到店了。可刚才说好一起看橱窗，你却先走了。"
			"watching", "unfinished":
				return "到啦。刚才的橱窗还没一起看完，有点可惜。"
			_:
				return "到啦，我们先点杯咖啡吧。"
	match state:
		"completed":
			return "咖啡店没赶上。刚才一起看%s的那一会儿，我也记着。" % _bookmark_name()
		"declined":
			return "说好先去咖啡店，还是没赶上。下次别这么匆忙了。"
		"ignored", "invited":
			return "时间到了，咖啡也没喝上。刚才的邀请，你也没回我。"
		"left":
			return "咖啡店没赶上，橱窗也没看完。答应我的时候，认真一点好吗？"
		"watching", "unfinished":
			return "时间到了。刚才的橱窗还没一起看完呢。"
		_:
			return "时间到了，还没一起到咖啡店。下次早点走吧。"


func _try_complete() -> void:
	if state == "watching" and progress >= WATCH_SECONDS and response != -1:
		state = "completed"
		_line("看够啦。" + _bookmark_name() + "我记住了，走吧，去喝咖啡。")


func _bookmark_name() -> String:
	return "深蓝星空书签" if response == 0 else "金色书签"


func _response_summary() -> String:
	if response == -1:
		return "尚未回应书签选择"
	return "选择了" + _bookmark_name()


func _line(text: String) -> void:
	_lines.append(text)
	revision += 1
