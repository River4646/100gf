extends SceneTree
## 独立规则回归检查；运行真实怀疑模块，不加载主场景或替代其实现。

const SuspicionRules = preload("res://scripts/suspicion.gd")

var failures: int = 0
var checks: int = 0


func _initialize() -> void:
	var holding = SuspicionRules.new()
	var nearby = SuspicionRules.new()
	var solo = SuspicionRules.new()
	holding.advance(1.0, true, true, true, true)
	nearby.advance(1.0, true, true, true, false)
	solo.advance(1.0, true, false, false, false)
	_check(holding.value > nearby.value and nearby.value > solo.value,
		"equal exposure: holding > nearby > solo")
	_check(nearby.value > 0.0,
		"releasing hands does not hide a nearby companion")

	var only_companion = SuspicionRules.new()
	only_companion.advance(10.0, false, true, true, true)
	_check(is_zero_approx(only_companion.value),
		"seeing only A does not create suspicion")

	var evidence = SuspicionRules.new()
	for tick in range(120):
		evidence.advance(1.0 / 60.0, true, true, true, true)
	_check(evidence.stage == "开始注意", "brief exposure enters notice stage")
	for tick in range(60):
		evidence.advance(1.0 / 60.0, true, true, true, true)
	_check(evidence.stage == "怀疑", "continued exposure enters suspicion stage")
	var before_cover: float = evidence.value
	evidence.advance(30.0, false, false, false, false)
	_check(evidence.value > 0.0 and evidence.value <= before_cover
		and evidence.stage == "怀疑",
		"cover stops accumulation and retains formed suspicion")

	evidence.advance(20.0, true, true, true, true)
	_check(evidence.stage == "危机", "sustained exposure reaches crisis")
	evidence.reset()
	_check(is_zero_approx(evidence.value) and is_zero_approx(evidence.retained_floor)
		and evidence.stage == "尚未注意",
		"reset clears exposure, retained evidence, and stage")
	evidence.advance(30.0, false, false, false, false)
	_check(is_zero_approx(evidence.value), "old retained evidence does not return after reset")

	var with_c = SuspicionRules.new()
	with_c.companion_name = "C"
	with_c.advance(1.0, true, true, true, true)
	_check("C" in with_c.reason and "A" not in with_c.reason,
		"parameterized companion name updates suspicion reason directly")

	print("CHECK_SUSPICION checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check(condition: bool, description: String) -> void:
	checks += 1
	if condition:
		print("PASS: " + description)
	else:
		failures += 1
		push_error("FAIL: " + description)
