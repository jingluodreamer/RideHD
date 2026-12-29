extends RefCounted
## The simulation runs in a windowless child process. Frames
## arrive independently of Godot rendering. Only the most recent one is kept.

const HEADER := 24
const BIKE := 40
const OBJECT := 12
const TILE := 40
const MENU_HEADER := 52
const SCANCODES := {
	KEY_ENTER:40, KEY_ESCAPE:41, KEY_BACKSPACE:42, KEY_TAB:43, KEY_SPACE:44,
	KEY_MINUS:45, KEY_EQUAL:46, KEY_BRACKETLEFT:47, KEY_BRACKETRIGHT:48,
	KEY_BACKSLASH:49, KEY_SEMICOLON:51, KEY_APOSTROPHE:52, KEY_QUOTELEFT:53,
	KEY_COMMA:54, KEY_PERIOD:55, KEY_SLASH:56, KEY_CAPSLOCK:57, KEY_PRINT:70,
	KEY_SCROLLLOCK:71, KEY_PAUSE:72, KEY_INSERT:73, KEY_HOME:74, KEY_PAGEUP:75,
	KEY_DELETE:76, KEY_END:77, KEY_PAGEDOWN:78, KEY_RIGHT:79, KEY_LEFT:80,
	KEY_DOWN:81, KEY_UP:82, KEY_NUMLOCK:83, KEY_KP_DIVIDE:84, KEY_KP_MULTIPLY:85,
	KEY_KP_SUBTRACT:86, KEY_KP_ADD:87, KEY_KP_ENTER:88, KEY_KP_0:98,
	KEY_KP_PERIOD:99, KEY_CTRL:224, KEY_SHIFT:225, KEY_ALT:226, KEY_META:227,
}
var pid := -1
var _pipe: FileAccess
var _errors: FileAccess
var _reader := Thread.new()
var _lock := Mutex.new()
var _latest := PackedByteArray()
var _pressed := {}
var _done := false
var _closing := false
var diagnostic := ""
var received := 0

static func local_data() -> String:
	var folder := OS.get_executable_path().get_base_dir()
	var selected := OS.get_environment("RR95_DATA")
	if not selected.is_empty():
		return selected
	return folder if OS.has_feature("windows") else folder.get_base_dir().path_join("Resources")

func start(data: String, arguments: PackedStringArray = []) -> String:
	var windows := OS.has_feature("windows")
	var folder := OS.get_executable_path().get_base_dir()
	var executable := folder.path_join("RideClassic.exe" if windows else "rr95")
	if OS.has_feature("editor"):
		executable = OS.get_environment("RR95_CORE")
		if executable.is_empty():
			var binary := "build/x64/release/bin/rr95.exe" if windows else "build-hd/game/bin/rr95"
			executable = ProjectSettings.globalize_path("res://../"+binary).simplify_path()
	if not FileAccess.file_exists(executable):
		return "未找到比赛程序\n" + executable
	if not FileAccess.file_exists(data.path_join("DATA/GLOBAL.RSC")):
		return "未找到赛道数据\n" + data
	# When data lives elsewhere, the classic default is beside the executable.
	# Keep saves outside the signed app and outside read-only install folders.
	var profile := OS.get_user_data_dir().get_base_dir()
	if windows:
		profile = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS).path_join("rr95-fork")
	if not arguments.is_empty() and OS.get_environment("XDG_DATA_HOME").is_absolute_path():
		profile = OS.get_environment("XDG_DATA_HOME").path_join("rr95-fork")
	if not profile.is_absolute_path() or DirAccess.make_dir_recursive_absolute(profile)!=OK:
		return "无法创建存档目录\n"+profile
	var args := PackedStringArray(["--godot-pipe", "--data-dir", data,
		"--settings", profile.path_join("rr95.ini"), "--windowed", "--window-size", "1280x960"])
	args.append_array(arguments)
	var child := OS.execute_with_pipe(executable, args, true)
	if child.is_empty():
		return "无法启动比赛程序\n" + executable
	pid = child.pid
	_pipe = child.stdio
	_errors = child.stderr
	_reader.start(_read_frames)
	return ""

func _read_bytes(count: int) -> PackedByteArray:
	var result := _pipe.get_buffer(count)
	while not result.is_empty() and result.size() < count:
		var chunk := _pipe.get_buffer(count - result.size())
		if chunk.is_empty():
			break
		result.append_array(chunk)
	return result

func _read_frames() -> void:
	while true:
		var prefix := _read_bytes(4)
		if prefix.size() != 4:
			break
		var count := prefix.decode_u32(0)
		if count < 12 or count > 67108876:
			break
		var packet := _read_bytes(count)
		if packet.size() != count:
			break
		_lock.lock()
		_latest = packet
		received += 1
		_lock.unlock()
	_lock.lock()
	_done = true
	_lock.unlock()

func take() -> PackedByteArray:
	if _errors:
		var count := _errors.get_length()
		if count > 0:
			var message := _errors.get_buffer(count).get_string_from_utf8()
			diagnostic = (diagnostic + message).right(4096)
			if OS.get_environment("RR95_TRACE") == "1":
				print(message.strip_edges())
	_lock.lock()
	var packet := _latest
	_latest = PackedByteArray()
	_lock.unlock()
	return packet

func finished() -> bool:
	_lock.lock()
	var value := _done
	_lock.unlock()
	return value

func send(code: int, a := 0, b := 0, c := 0) -> void:
	if not _pipe or _closing or finished():
		return
	var data := PackedByteArray()
	data.resize(8)
	data.encode_u16(0, code)
	data.encode_u16(2, a)
	data.encode_u16(4, b)
	data.encode_u16(6, c)
	_pipe.store_buffer(data)

func key(e: InputEventKey, racing: bool) -> void:
	var k := int(e.physical_keycode if e.physical_keycode else e.keycode)
	var scan := int(SCANCODES.get(k, 0))
	if k >= KEY_A and k <= KEY_Z:
		scan = k - KEY_A + 4
	elif k >= KEY_0 and k <= KEY_9:
		scan = 30 + (k - KEY_1 + 10) % 10
	elif k >= KEY_F1 and k <= KEY_F12:
		scan = k - KEY_F1 + 58
	elif k >= KEY_KP_1 and k <= KEY_KP_9:
		scan = k - KEY_KP_1 + 89
	if not scan:
		return
	if e.pressed:
		if e.echo and racing:
			return
		_pressed[k] = scan
	else:
		scan = _pressed.get(k, scan)
		_pressed.erase(k)
	send(1, scan, int(e.pressed), int(e.echo))

func focus(active: bool) -> void:
	if not active:
		for scan in _pressed.values():
			send(1, scan, 0)
		_pressed.clear()
	send(4, int(active))

func request_close() -> void:
	send(0)
	_closing = true

func stop() -> void:
	if pid < 0:
		return
	if not _closing:
		request_close()
	if not finished() and OS.is_process_running(pid):
		OS.kill(pid)
	if _reader.is_started():
		_reader.wait_to_finish()
	_pipe = null
	_errors = null
	pid = -1
