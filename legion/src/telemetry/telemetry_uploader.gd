class_name TelemetryUploader
extends CloudClient
## Sends outbox items to Firestore, one document per commit, at most one request at a time.
## Driven by tick() (about once a second from the Telemetry node); never waits or loops, so it
## cannot stall gameplay. Documents are created with currentDocument.exists = false and a
## server REQUEST_TIME transform for `received_at`, so a resend can never overwrite anything.
##
## Response handling:
##   200            accepted -> ack (item deleted)
##   409            already exists (lost acknowledgement) -> ack as duplicate
##   401            ID token expired -> refresh once, resend; then backoff
##   403            refused: GET the document as its owner; present -> duplicate, else quarantine
##   400, other 4xx permanent -> quarantine with a redacted diagnostic, never retried
##   0 (offline / timeout), 408, 429, 5xx -> backoff (CloudClient), for the whole uploader

var outbox: TelemetryOutbox
var header: Dictionary = {}          # fields stamped on every document except uid/received_at
var idle_poll_s: float = 60.0
var last_status: int = -1


func _init(p_outbox: TelemetryOutbox, p_auth: TelemetryAuth, p_transport, p_base_url: String) -> void:
	super(p_transport, p_auth, p_base_url)
	outbox = p_outbox
	stats = {"accepted": 0, "duplicate": 0, "quarantined": 0, "transient": 0, "auth_retry": 0, "requests": 0}


## Starts at most one upload step if one is due. Cheap when idle.
func tick() -> void:
	if busy or not enabled or now_ms.call() < next_try_ms:
		return
	var item := outbox.next_ready()
	if item.is_empty():
		next_try_ms = now_ms.call() + int(idle_poll_s * 1000.0)
		return
	busy = true
	auth.ensure_token(func(kind: String): _after_token(String(item["id"]), kind, 0))


## Upload as soon as possible (new item queued, connectivity back, developer flush).
func poke() -> void:
	if failures == 0:
		next_try_ms = 0


## Developer tool: clears the backoff so the next tick tries at once.
func reset_backoff() -> void:
	failures = 0
	next_try_ms = 0


func _after_token(id: String, kind: String, auth_retries: int) -> void:
	if kind != TelemetryAuth.OK_:
		_backoff(kind == TelemetryAuth.PERMANENT)
		return
	if not outbox.has(id) or not enabled:
		busy = false
		return
	var item := outbox.get_item(id)
	stats["requests"] += 1
	_send_commit(commit_write(item, auth.uid), func(res: Dictionary): _on_commit(id, res, auth_retries))


## The write that creates `item`'s document, owned by `uid`.
func commit_write(item: Dictionary, uid: String) -> Dictionary:
	var fields := {}
	var src: Dictionary = header.duplicate()
	src.merge(item["fields"], true)
	for k in src:
		var v = src[k]
		if v is int or (v is float and float(v) == floorf(float(v))):
			fields[k] = {"integerValue": str(int(v))}
		else:
			fields[k] = {"stringValue": String(v)}
	fields["uid"] = {"stringValue": uid}
	fields["body"] = {"stringValue": String(item.get("body", "{}"))}
	return document_write(_path(uid, String(item["id"])), fields, "received_at", {"exists": false})


static func _path(uid: String, id: String) -> String:
	return "users/%s/submissions/%s" % [uid, id]


func _on_commit(id: String, res: Dictionary, auth_retries: int) -> void:
	last_status = int(res.get("status", 0))
	if is_transient(res):
		outbox.note_attempt(id)
		_backoff(false)
		return
	match last_status:
		200:
			_done(id, "accepted")
		409:
			_done(id, "duplicate")
		401:
			auth.invalidate()
			if auth_retries < 1:
				stats["auth_retry"] += 1
				auth.ensure_token(func(kind: String): _after_token(id, kind, auth_retries + 1))
			else:
				_backoff(false)
		403:
			_check_existing(id, res)
		_:
			_quarantine(id, res)


## A refusal may be a resend of a document that already exists: ask for it as its owner.
func _check_existing(id: String, refusal: Dictionary) -> void:
	stats["requests"] += 1
	transport.send({"method": "GET", "url": "%s/%s" % [base_url, _path(auth.uid, id)], "timeout_s": timeout_s,
		"headers": PackedStringArray(["Authorization: Bearer " + auth.id_token()])}, func(res: Dictionary):
			if not res.get("network_ok", false) or int(res["status"]) == 429 or int(res["status"]) >= 500:
				_backoff(false)
			elif int(res["status"]) == 200:
				_done(id, "duplicate")
			elif int(res["status"]) == 401:
				_token_expired()
			else:
				_quarantine(id, refusal))


func _done(id: String, how: String) -> void:
	outbox.ack(id)
	stats[how] += 1
	failures = 0
	busy = false
	next_try_ms = 0


func _quarantine(id: String, res: Dictionary) -> void:
	var msg := "HTTP %d" % int(res.get("status", 0))
	var d = JSON.parse_string(String(res.get("body", "")))
	if d is Dictionary and d.get("error") is Dictionary:
		msg += " %s: %s" % [String(d["error"].get("status", "")), String(d["error"].get("message", ""))]
	outbox.quarantine(id, msg)
	stats["quarantined"] += 1
	busy = false
	next_try_ms = 0
