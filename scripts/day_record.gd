extends RefCounted
## Facts owned by one playthrough. Scene timers and positions live in their own scenes.

var schedule := "tight"
var a: Dictionary = {}
var c: Dictionary = {}
var b: Dictionary = {}
var bookmark := "none"
var bag := {"state": "none", "position": Vector2.ZERO}
var threads := {"A": [], "B": [], "C": []}
var unread := {"A": 0, "B": 0, "C": 0}
var _time_offset := 0.0


func import_phone(data: Dictionary) -> void:
	threads = data.threads.duplicate(true)
	unread = data.unread.duplicate()


func begin_next_segment(seconds: float) -> void:
	_time_offset += seconds


func post(contact: String, text: String, outgoing: bool = false, at: float = 0.0) -> void:
	threads[contact].append({"text": text, "outgoing": outgoing, "at": _time_offset + at})
	if not outgoing:
		unread[contact] += 1


func mark_read(contact: String) -> void:
	if unread.has(contact):
		unread[contact] = 0


func total_unread() -> int:
	return int(unread.get("A", 0)) + int(unread.get("B", 0)) + int(unread.get("C", 0))


func c_confirmed_early() -> bool:
	return int(a.get("c_reply", -1)) == 0 and not bool(a.get("c_late", false))


func has_b_history() -> bool:
	return int(a.get("a_sighting", 0)) > 0 or int(c.get("sighting", 0)) > 0


func phone_data(options: Dictionary, status: Dictionary = {}) -> Dictionary:
	return {
		"threads": threads.duplicate(true),
		"unread": unread.duplicate(),
		"options": options,
		"status": status,
	}


func sighting_text(level: int, person: String) -> String:
	match level:
		3: return "看见你与 %s 牵手" % person
		2: return "看见你与 %s 并肩同行" % person
		1: return "只留下你单独出现的目击"
	return "没有目击"


func receipt() -> String:
	var a_lines := "A · " + ("一起到咖啡店" if a.arrived else "约定时间内未能一起到店") + "\n" + str(a.window_summary)
	var bookmark_text: String = {
		"pending": "落在咖啡店的书签未处理。",
		"carrying": "取到了书签，还没交到取物处。",
		"returned": "亲自取回书签并交到取物处。",
		"declined": "已告诉 A 今天顾不上取书签。",
	}.get(bookmark, "")
	if not bookmark_text.is_empty():
		a_lines += "\n" + bookmark_text
	var confirmation := "A 段准时确认" if c_confirmed_early() else ("C 段已补确认" if c.confirmed else "未确认会合")
	if a.c_reply == 0 and a.c_late:
		confirmation = "A 段逾期回复，" + confirmation
	elif a.c_reply == 1:
		confirmation = "A 段说稍后确认，" + confirmation
	elif a.c_reply == 2:
		confirmation = "A 段当时无法确认，" + confirmation
	var c_lines := "C · " + confirmation + "；" + ("已会合" if c.met else "未会合")
	if c.cups:
		c_lines += "；已取两杯（%s，%s）" % ["一起去取" if c.travel == "together" else "独自去取", c.flavor]
	else:
		c_lines += "；未取杯"
	c_lines += "；已交付" if c.delivered else "；未交付"
	c_lines += "；一起到出口。" if c.escorted else "；未完成送别。"
	if bag.state == "returned":
		c_lines += "\n文件袋已交还。"
	elif bag.state == "pending":
		c_lines += "\n文件袋曾留在现场。"
		if b.get("c_return", false):
			c_lines += "C 折返取物，" + ("确实与你和 B 碰面。" if b.c_encounter else "没有与你和 B 碰面。")
			if b.get("c_retrieved", false):
				c_lines += "她已拿回文件袋。"
			if b.c_response == "greeted":
				c_lines += "你们打了招呼。"
			elif b.c_response in ["deferred", "walked_away"]:
				c_lines += "你把现场的话留到以后。"
	var b_lines := "B · %s。\nA 段：%s。C 段：%s。" % [
		("已在" + ("中央展台" if b.site == "central" else "安静侧廊") + "合照") if b.photo else "没有合照便结束了约会",
		sighting_text(a.a_sighting, "A"), sighting_text(c.sighting, "C")]
	if a.b_reply >= 0:
		b_lines += "\nA 段对 B 的说辞：" + ("偶遇同学。" if a.b_reply == 0 else "工作陪同。")
	elif a.b_phase in ["face", "await_message", "phone"]:
		b_lines += "\nA 段交涉结束时尚未给出解释。"
	if int(c.get("b_reply", -1)) >= 0:
		b_lines += "\nC 段对 B 的说辞：" + ("偶遇同学。" if c.b_reply == 0 else "工作陪同。")
	elif str(c.get("encounter", "none")) in ["open", "left"]:
		b_lines += "\nC 段交涉结束时尚未给出解释。"
	if not str(b.response).is_empty():
		b_lines += "\n" + str(b.response)
	var schedule_line := "排班 · 紧接，C 段 %d 秒，B 曾走饮品台附近的近路。" if schedule == "tight" else "排班 · 错峰，C 段 %d 秒，B 的路线错开了饮品台近路。"
	return (schedule_line % int(c.round_limit)) + "\n\n" + a_lines + "\n\n" + c_lines + "\n\n" + b_lines


func followup() -> Dictionary:
	if b.question and (b.answer == "none" or b.answer == "later" or not b.photo):
		return {
			"contact": "B",
			"message": "今天有些话还没说完。你愿意改天把安排和我讲清楚吗？",
			"replies": ["愿意，我会把今天的事说清楚。", "我想先想一想。"],
			"feedback": ["好，我会记得你愿意再谈。", "好，等你想清楚再找我。"],
		}
	if not c.escorted:
		return {
			"contact": "C",
			"message": "今天没有一起走到出口。下次安排变了，可以早点告诉我吗？",
			"replies": ["好，下次我会提前告诉你。", "今天谢谢你等我。"],
			"feedback": ["好，那我下次就等你的确认。", "嗯，听你这样说，我好受一点。"],
		}
	if bookmark != "none":
		var message: String = {
			"returned": "看到取物处的书签了。原来你还记得我挑的那一枚。",
			"declined": "收到你说今天顾不上了。我下次去咖啡店时拿。",
			"carrying": "书签还在你那里吧？下次见面时带给我就好。",
			"pending": "今天的书签还留在店里。下次我们再一起去看看吧。",
		}.get(bookmark, "下次我们再一起逛书店吧。")
		return {
			"contact": "A",
			"message": message,
			"replies": ["我记得你喜欢的书签。", "下次我们再一起逛。"],
			"feedback": ["那我下次还想听听你挑哪一枚。", "好，下次我们慢慢逛。"],
		}
	return {
		"contact": "C",
		"message": "饮料很好喝。谢谢你今天陪我走到出口。",
		"replies": ["今天和你一起很开心。", "下次换我挑一家。"],
		"feedback": ["我也很开心，路上注意安全。", "好，下次我来试你挑的口味。"],
	}
