extends RefCounted
## B 的目击积累。可见性与距离由场景提供，本模块只维护怀疑状态。

const NOTICE_THRESHOLD: float = 15.0
const SUSPICION_THRESHOLD: float = 45.0
const CRISIS_THRESHOLD: float = 100.0
const SOLO_RATE: float = 4.5
const NEARBY_RATE: float = 12.0
const HOLDING_RATE: float = 18.0
const DECAY_RATE: float = 8.0
const RETAINED_SUSPICION: float = 40.0

var companion_name: String = "A"
var value: float = 0.0
var retained_floor: float = 0.0
var reason: String = "尚未目击主角"
var stage: String = "尚未注意"


func reset() -> void:
	value = 0.0
	retained_floor = 0.0
	reason = "尚未目击主角"
	stage = "尚未注意"


func advance(delta: float, player_visible: bool, companion_visible: bool, nearby: bool, holding: bool) -> void:
	var step: float = maxf(delta, 0.0)
	if player_visible:
		var rate: float = SOLO_RATE
		if companion_visible and nearby:
			if holding:
				rate = HOLDING_RATE
				reason = "B 看见你与 %s 牵手，怀疑快速增加" % companion_name
			else:
				rate = NEARBY_RATE
				reason = "B 看见你与 %s 近处同行，松手仍会增加怀疑" % companion_name
		else:
			reason = "B 看见你，暂未看出同行关系；持续目击仍会增加注意"
		value = minf(value + rate * step, CRISIS_THRESHOLD)
		if value >= SUSPICION_THRESHOLD:
			retained_floor = maxf(retained_floor, RETAINED_SUSPICION)
	else:
		value = maxf(retained_floor, value - DECAY_RATE * step)
		if companion_visible:
			reason = "B 只看见 %s，无法确认与你同行；不新增目击" % companion_name
		else:
			reason = "B 未看见你：停止新增目击，短暂注意逐渐消退"
		if retained_floor > 0.0:
			reason += "；已形成的怀疑至少保留 %.0f" % retained_floor
	_update_stage()


func _update_stage() -> void:
	if value >= CRISIS_THRESHOLD:
		stage = "危机"
	elif value >= SUSPICION_THRESHOLD or retained_floor > 0.0:
		stage = "怀疑"
	elif value >= NOTICE_THRESHOLD:
		stage = "开始注意"
	else:
		stage = "尚未注意"
