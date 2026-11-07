class_name BananaApi
extends Node

signal finished(ok: bool, tex: Texture2D, solution: int)

const API_URL := "https://marcconrad.com/uob/banana/api.php?out=json&base64=no"

var _solution := -1
var _done := false


func fetch() -> void:
	var http := HTTPRequest.new()
	http.timeout = 5.0
	add_child(http)
	http.request_completed.connect(_on_meta)
	if http.request(API_URL) != OK:
		_finish(false, null)


func _on_meta(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_finish(false, null)
		return
	var d: Variant = JSON.parse_string(body.get_string_from_utf8())
	if typeof(d) != TYPE_DICTIONARY or not d.has("question") or not d.has("solution"):
		_finish(false, null)
		return
	_solution = int(d["solution"])
	var q := str(d["question"])
	if q.begins_with("http"):
		var img_http := HTTPRequest.new()
		img_http.timeout = 5.0
		add_child(img_http)
		img_http.request_completed.connect(_on_image)
		if img_http.request(q) != OK:
			_finish(false, null)
	else:
		_make_texture(Marshalls.base64_to_raw(q))


func _on_image(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_finish(false, null)
		return
	_make_texture(body)


func _make_texture(bytes: PackedByteArray) -> void:
	var img := Image.new()
	var err := img.load_png_from_buffer(bytes)
	if err != OK:
		err = img.load_jpg_from_buffer(bytes)
	if err != OK:
		err = img.load_webp_from_buffer(bytes)
	if err != OK or _solution < 0:
		_finish(false, null)
		return
	_finish(true, ImageTexture.create_from_image(img))


func _finish(ok: bool, tex: Texture2D) -> void:
	if _done:
		return
	_done = true
	finished.emit(ok, tex, _solution)
