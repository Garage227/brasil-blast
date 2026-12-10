extends RefCounted
## Background builds for the opening (Daniel 2026-12-10: "We dont really need a loading screen
## before the opening cinematic"). Preloaded by path (no class_name: the .bat launch has no editor
## class scan).
##
## Districts: one worker thread builds the queued districts in order, detached from the tree
## (District.build_detached), while the opening plays. A worker's RenderingServer calls wait for the
## main thread's frame, so a district takes ~10-12 s of wall time there against ~2 s on the main
## thread, but the main thread keeps its 16 ms frames. Never block the main thread on the worker:
## it would deadlock. Await idle() instead.
##
## Main-thread jobs: work that has to run on the main thread (car paint templates, the held run)
## waits in a queue; the opening runs it in its still frames (freeze + card), where a stall shows
## nothing, with a time budget.

static var _lock := Mutex.new()
static var _queue: Array = []        ## [key, district_id] still to build
static var _done := {}               ## key -> District (built, not yet taken)
static var _task := -1
static var _busy_key := ""
static var _jobs: Array = []         ## [callable, estimated seconds, ready callable or null]


## Queue districts: [[key, district_id], ...]. Starts the worker if it is idle.
static func districts(list: Array) -> void:
	_lock.lock()
	for it in list:
		if not _done.has(it[0]) and it[0] != _busy_key and not _queue.any(func(q): return q[0] == it[0]):
			_queue.append(it)
	var start := _task < 0 and not _queue.is_empty()
	if start:
		District.abort_detached = false
		_task = WorkerThreadPool.add_task(_work, false, "BgBuild districts")
	_lock.unlock()


static func _work() -> void:
	while true:
		_lock.lock()
		if _queue.is_empty() or District.abort_detached:
			_queue.clear()
			_busy_key = ""
			_lock.unlock()
			return
		var it: Array = _queue.pop_front()
		_busy_key = it[0]
		_lock.unlock()
		var d := District.new()
		d.name = "District"
		d.district_id = it[1]
		d.build_detached()
		_lock.lock()
		_busy_key = ""
		if d._prebuilt:
			_done[it[0]] = d
		else:
			d.free()
		_lock.unlock()


## The worker has finished (or never started). Reaps the task.
static func is_idle() -> bool:
	if _task < 0:
		return true
	if not WorkerThreadPool.is_task_completed(_task):
		return false
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	return true


static func pending(key: String) -> bool:
	_lock.lock()
	var p := _busy_key == key or _queue.any(func(q): return q[0] == key)
	_lock.unlock()
	return p and not is_idle()


static func has(key: String) -> bool:
	_lock.lock()
	var h := _done.has(key)
	_lock.unlock()
	return h


## The built district for key (yours to add to the tree), or null.
static func take(key: String) -> District:
	_lock.lock()
	var d: District = _done.get(key)
	_done.erase(key)
	_lock.unlock()
	return d


## Waits (frames, never blocking) until the worker is done.
static func idle(tree: SceneTree) -> void:
	while not is_idle():
		await tree.process_frame


## Stops the worker after its current phase and throws away what it built (a skipped opening).
static func cancel() -> void:
	_lock.lock()
	_queue.clear()
	if _task >= 0:
		District.abort_detached = true
	for k in _done:
		(_done[k] as Node).queue_free()
	_done.clear()
	_jobs.clear()
	_lock.unlock()


## Queue a main-thread job. `ready` (optional) says when it can run.
static func job(fn: Callable, est_s: float, ready: Variant = null) -> void:
	_jobs.append([fn, est_s, ready])


static func jobs_left() -> int:
	return _jobs.size()


## Runs queued main-thread jobs while each fits before `until_ms` (Time.get_ticks_msec clock).
## A job whose ready() is false is skipped this time. Returns how many ran.
static func run_jobs(until_ms: int) -> int:
	var ran := 0
	var i := 0
	while i < _jobs.size():
		var j: Array = _jobs[i]
		if j[2] is Callable and not (j[2] as Callable).call():
			i += 1
			continue
		if Time.get_ticks_msec() + int(float(j[1]) * 1000.0) > until_ms:
			i += 1
			continue
		_jobs.remove_at(i)
		(j[0] as Callable).call()
		ran += 1
	return ran


## Everything left, now (the opening is over, or was skipped).
static func flush_jobs() -> void:
	while not _jobs.is_empty():
		var j: Array = _jobs.pop_front()
		(j[0] as Callable).call()
