extends Node
## CrashGuard (launch review Phase 0, 2026-12-18; Quickdrive teardown lesson): keeps a run
## record on disk while the game runs, so a crash or a hard kill is noticed on the next start.
##
##   run record   user://crashguard/state.json: running flag, start time, last heartbeat (every
##                2 s), scene, job, fps, frame count. A clean quit clears the running flag.
##   next start   a record still marked running = the last session died. A report goes to
##                user://relatorios/crash_<time>.txt (the record plus the tail of the previous
##                Godot log), and the main menu shows one line about it (pending_notice()).
##   watchdog     a thread checks the main loop's heartbeat; no frame for FREEZE_S seconds writes
##                user://relatorios/freeze_<time>.txt once per stall (job, scene, last fps).
##   safe start   two crashes in a row before the first menu frame (STARTUP_S) switch an exported
##                build to the Compatibility renderer by writing override.cfg next to the .exe.
##                Deleting that file (or Options later) undoes it. Editor runs never do this.
##
## Context: other code calls CrashGuard.context("job", id) etc.; the keys land in every report.

const DIR := "user://crashguard"
const STATE := "user://crashguard/state.json"
const REPORTS := "user://relatorios"
const BEAT_S := 2.0
const FREEZE_S := 10.0          ## a long load hitch is a few seconds; ten is a freeze
const FREEZE_BUSY_S := 60.0     ## ...unless the game said it is building a level (busy())
const STARTUP_S := 20.0         ## a crash this soon after start counts toward the safe start

var _ctx := {}
var _state := {}
var _beat_t := 0.0
var _frames := 0
var _start_ms := 0
var _last_frame_ms := 0         ## written on the main thread, read by the watchdog
var _frozen := false
var _quit := false
var _thread: Thread
var _notice := ""               ## one line for the main menu after a crash
var last_report := ""           ## path of the report written this start, "" = none
var crashed_last_time := false
var _busy := ""                 ## set by busy() before a long build on the main thread; cleared next frame


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(REPORTS))
	_start_ms = Time.get_ticks_msec()
	_last_frame_ms = _start_ms
	var prev: Variant = _read(STATE)
	var streak := 0
	if prev is Dictionary and prev.get("running", false):
		crashed_last_time = true
		streak = int(prev.get("startup_streak", 0)) + (1 if float(prev.get("uptime_s", 0.0)) < STARTUP_S else 0)
		last_report = _write_report("crash", prev, _previous_log_tail(200))
		_notice = "O jogo fechou sem aviso da última vez. Relatório salvo em %s." % ProjectSettings.globalize_path(last_report)
		if streak >= 2 and _safe_renderer():
			_notice += " Na próxima abertura ele usa o modo de vídeo seguro (apague override.cfg ao lado do .exe para voltar)."
			streak = 0
	_state = {"running": true, "started": Time.get_datetime_string_from_system(), "version": ProjectSettings.get_setting("application/config/version", ""),
		"renderer": RenderingServer.get_current_rendering_method(), "startup_streak": streak}
	_save_state()
	if not OS.has_feature("web"):
		_thread = Thread.new()
		_thread.start(_watch)


## Any key/value the reports should carry (job, scene, district, camera, ...).
func context(key: String, value: Variant) -> void:
	_ctx[key] = value


## Say so before a long blocking build (a job's level): the watchdog waits FREEZE_BUSY_S.
func busy(reason: String) -> void:
	_busy = reason
	_last_frame_ms = Time.get_ticks_msec()


## The main menu's one-liner after a crash ("" = nothing to say). Reading it clears it.
func pending_notice() -> String:
	var n := _notice
	_notice = ""
	return n


func _process(delta: float) -> void:
	_frames += 1
	_last_frame_ms = Time.get_ticks_msec()
	_frozen = false
	_busy = ""
	_beat_t -= delta
	if _beat_t <= 0.0:
		_beat_t = BEAT_S
		_save_state()


func _save_state() -> void:
	_state["last_beat"] = Time.get_datetime_string_from_system()
	_state["uptime_s"] = (Time.get_ticks_msec() - _start_ms) / 1000.0
	_state["frames"] = _frames
	_state["fps"] = Engine.get_frames_per_second()
	var cs := get_tree().current_scene if is_inside_tree() else null
	_state["scene"] = cs.scene_file_path if cs else ""
	_state["context"] = _ctx.duplicate()
	if _state.get("uptime_s", 0.0) >= STARTUP_S:
		_state["startup_streak"] = 0
	var f := FileAccess.open(STATE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_state))
		f.close()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		_clean_exit()


func _exit_tree() -> void:
	_clean_exit()


func _clean_exit() -> void:
	if _quit:
		return
	_quit = true
	if _thread and _thread.is_started():
		_thread.wait_to_finish()
	_state["running"] = false
	_state["startup_streak"] = 0
	_save_state()


## Watchdog thread: one check a second. Writes a freeze report once per stall.
func _watch() -> void:
	while not _quit:
		OS.delay_msec(1000)
		if _quit:
			break
		var stalled := (Time.get_ticks_msec() - _last_frame_ms) / 1000.0
		if stalled >= (FREEZE_BUSY_S if _busy != "" else FREEZE_S) and not _frozen:
			_frozen = true
			var rec := _state.duplicate(true)
			rec["stalled_s"] = stalled
			rec["busy"] = _busy
			_write_report("freeze", rec, "")


func _write_report(kind: String, rec: Dictionary, log_tail: String) -> String:
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var path := "%s/%s_%s.txt" % [REPORTS, kind, stamp]
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_line("Brasil Blast — relatório de %s" % ("travamento" if kind == "freeze" else "fechamento inesperado"))
	f.store_line("gerado: %s" % Time.get_datetime_string_from_system())
	f.store_line("sistema: %s %s · %s · %s" % [OS.get_name(), OS.get_version(), OS.get_processor_name(), RenderingServer.get_video_adapter_name()])
	f.store_line("")
	f.store_line(JSON.stringify(rec, "  "))
	if log_tail != "":
		f.store_line("")
		f.store_line("--- fim do log anterior ---")
		f.store_string(log_tail)
	f.close()
	print("CrashGuard: %s report %s" % [kind, ProjectSettings.globalize_path(path)])
	return path


## Godot rotates user://logs/godot.log on start, so the dead session's log is the newest
## godot<date>.log. Its last lines usually hold the backtrace.
func _previous_log_tail(lines: int) -> String:
	var dir := DirAccess.open("user://logs")
	if dir == null:
		return ""
	var best := ""
	for fn in dir.get_files():
		if fn.begins_with("godot") and fn.ends_with(".log") and fn != "godot.log" and fn > best:
			best = fn
	if best == "":
		return ""
	var txt := FileAccess.get_file_as_string("user://logs/" + best)
	var ls := txt.split("\n")
	return "\n".join(ls.slice(maxi(0, ls.size() - lines)))


## Exported builds only: override.cfg next to the executable switches the renderer.
func _safe_renderer() -> bool:
	if OS.has_feature("editor") or not OS.has_feature("template"):
		return false
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		return false
	var path := OS.get_executable_path().get_base_dir().path_join("override.cfg")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string("; Written by CrashGuard after two crashes at start. Delete this file to go back.\n[rendering]\nrenderer/rendering_method=\"gl_compatibility\"\nrenderer/rendering_method.mobile=\"gl_compatibility\"\n")
	f.close()
	return true


func _read(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(path))
