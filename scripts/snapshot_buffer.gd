class_name SnapshotBuffer
extends RefCounted
## Turns uneven network updates into smooth motion.
##
## Updates are stored with the sender's own clock. We play them back slightly
## in the past, so there is nearly always one update on each side to blend.

## How far in the past to play back, in seconds. Covers three lost updates at
## 30 per second plus about 50 ms of uneven delay.
var delay := 0.15
## How long to keep guessing forward when updates stop.
var max_guess := 0.25

## Tests turn this off to prove they notice when motion is not smoothed.
static var smoothing := true

var _times: Array[float] = []
var _states: Array = []
var _offsets: Array[Vector2] = []  # x = arrival time, y = arrival - sent
var _offset := INF
var _sampled_at := 0.0


func clear() -> void:
	_times.clear()
	_states.clear()
	_offsets.clear()
	_offset = INF


func is_empty() -> bool:
	return _times.is_empty()


func push(sent_at: float, state: Variant, arrived_at: float) -> void:
	_offsets.append(Vector2(arrived_at, arrived_at - sent_at))
	while _offsets[0].x < arrived_at - 5.0:
		_offsets.pop_front()
	# Late updates still go in the right place; duplicates are ignored.
	var index := _times.size()
	while index > 0 and _times[index - 1] > sent_at:
		index -= 1
	if index > 0 and is_equal_approx(_times[index - 1], sent_at):
		return
	_times.insert(index, sent_at)
	_states.insert(index, state)
	while _times.size() > 60:
		_times.pop_front()
		_states.pop_front()


## Returns {a, b, weight, guess}. Blend a to b by weight, then move forward by
## guess seconds. Guess is negative before the first update.
func sample(time: float) -> Dictionary:
	if _times.is_empty():
		return {}
	if not smoothing:
		return {"a": _states[-1], "b": _states[-1], "weight": 0.0, "guess": 0.0}
	# The quickest recent delivery is the best estimate of the clock difference.
	var best := INF
	for entry in _offsets:
		best = minf(best, entry.y)
	# Drift towards it instead of jumping, or everyone would skip each time the
	# estimate improves.
	if _offset == INF or absf(best - _offset) > 0.5:
		_offset = best
	else:
		_offset = move_toward(_offset, best, 0.04 * (time - _sampled_at))
	_sampled_at = time
	var target := time - _offset - delay
	var last := _times.size() - 1
	if target >= _times[last]:
		var before := maxi(last - 1, 0)
		return {"a": _states[last], "b": _states[last], "weight": 0.0,
			"guess": minf(target - _times[last], max_guess),
			"before": _states[before], "span": _times[last] - _times[before]}
	if target <= _times[0]:
		# Only just started hearing from them. Work backwards from the first update,
		# rather than freezing until playback reaches it.
		return {"a": _states[0], "b": _states[0], "weight": 0.0,
			"guess": maxf(target - _times[0], -0.5)}
	var i := last
	while _times[i - 1] > target:
		i -= 1
	var weight := (target - _times[i - 1]) / (_times[i] - _times[i - 1])
	return {"a": _states[i - 1], "b": _states[i], "weight": weight, "guess": 0.0}
