extends Node
## A very small client for a local Ollama server. One request at a time. Ollama answers with one JSON object per line,
## so a download can report its progress while it runs.

signal line(data: Dictionary)
signal done(error: String)

const HOST := "127.0.0.1"
const PORT := 11434
## Seconds without a byte before giving up (a model loading into the GPU is silent for a while).
const TIMEOUT := 180.0

var port := PORT
var _http: HTTPClient
var _method := 0
var _path := ""
var _body := ""
var _sent := false
var _buffer := PackedByteArray()
var _idle := 0.0


func busy() -> bool:
	return _http != null


func send(path: String, body = null) -> void:
	cancel()
	_method = HTTPClient.METHOD_GET if body == null else HTTPClient.METHOD_POST
	_path = path
	_body = "" if body == null else JSON.stringify(body)
	_sent = false
	_buffer = PackedByteArray()
	_idle = 0.0
	_http = HTTPClient.new()
	if _http.connect_to_host(HOST, port) != OK:
		_finish("Cannot connect to Ollama.")


func cancel() -> void:
	if _http != null:
		_http.close()
		_http = null


func _process(delta: float) -> void:
	if _http == null:
		return
	_idle += delta
	if _idle > TIMEOUT:
		_finish("Ollama did not answer in time.")
		return
	_http.poll()
	match _http.get_status():
		HTTPClient.STATUS_RESOLVING, HTTPClient.STATUS_CONNECTING, HTTPClient.STATUS_REQUESTING:
			pass
		HTTPClient.STATUS_CONNECTED:
			if not _sent:
				_sent = true
				_http.request(_method, _path, ["Content-Type: application/json"], _body)
			else:
				_end()
		HTTPClient.STATUS_BODY:
			var chunk := _http.read_response_body_chunk()
			while not chunk.is_empty():
				_idle = 0.0
				_buffer.append_array(chunk)
				_emit_lines(false)
				# the last chunk ends the body: reading again would be an error
				if _http == null or _http.get_status() != HTTPClient.STATUS_BODY:
					return
				chunk = _http.read_response_body_chunk()
		_:
			if _sent and _http.has_response():
				_end()
			else:
				_finish("Cannot reach Ollama. Is it installed and running?")


func _emit_lines(all: bool) -> void:
	while true:
		var at := _buffer.find(10)
		if at < 0:
			if not all or _buffer.is_empty():
				return
			at = _buffer.size()
		var text := _buffer.slice(0, at).get_string_from_utf8()
		_buffer = _buffer.slice(at + 1)
		var data = JSON.parse_string(text) if text.strip_edges() != "" else null
		if data is Dictionary:
			if data.has("error"):
				_finish(str(data.error))
				return
			line.emit(data)
			if _http == null:
				return


func _end() -> void:
	var code := _http.get_response_code()
	_emit_lines(true)
	if _http != null:
		_finish("" if code < 400 else "Ollama answered with error %d." % code)


func _finish(error: String) -> void:
	cancel()
	done.emit(error)
