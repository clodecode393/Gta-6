class_name NetGroups
extends RefCounted
## Groups on the server: making, finding, joining by the three kinds of access, invitations, roles. Every command checks
## the rights of whoever sends it; the version check happens here too, so no button in the game can get around it.

var s: NetServer

func _init(server: NetServer) -> void:
	s = server

static func new_group() -> Dictionary:
	return {"id": "", "name": "", "desc": "", "avatar": {"n": 0, "a": "25d9ff", "b": "20304a"}, "by": "", "owner": "", "created": 0, "upd": 0, "access": "open",
		"code": "", "max": 8, "region": "any", "mode": "free", "ver": {}, "opts": {"invite": true, "join": true, "build": true, "pvp": false, "biz": true},
		"members": {}, "banned": [], "invites": [], "log": [], "played": 0}

func commands() -> Dictionary:
	return {"g_create": _create, "g_list": _list, "g_mine": _mine, "g_get": _get_one, "g_edit": _edit, "g_code": _code, "g_by_code": _by_code, "g_fav": _fav,
		"g_leave": _leave, "g_close": _close, "g_role": _role, "g_owner": _owner, "g_kick": _kick, "g_ban": _ban, "g_invite": _invite, "g_invites": _invites,
		"g_reply": _reply, "g_uninvite": _uninvite, "g_enter": _enter, "g_exit": _exit, "g_worlds": _worlds, "g_restore": _restore, "g_save": _save,
		"p_put": _progress_put, "p_get": _progress_get}

func grp(id: String) -> Dictionary:
	return s.store.rec("groups", id)

func save(id: String) -> void:
	grp(id)["upd"] = NetStore.now()
	s.store.touch("groups", id)

func role(g: Dictionary, uid: String) -> String:
	return String((g["members"] as Dictionary).get(uid, {}).get("role", ""))

func may(g: Dictionary, uid: String, what: String) -> bool:
	return NetProto.may(role(g, uid), what)

func inside(gid: String) -> int:
	return (s.sessions[gid] as NetSession).players.size() if s.sessions.has(gid) else 0

func invited(g: Dictionary, uid: String) -> Dictionary:
	for q: Dictionary in g["invites"]:
		if String(q["to"]) == uid and int(q["until"]) > NetStore.now():
			return q
	return {}

func card(g: Dictionary, viewer: String) -> Dictionary:
	var d := {}
	for k: String in ["id", "name", "desc", "avatar", "by", "owner", "created", "upd", "access", "max", "region", "mode", "ver", "opts", "played"]:
		d[k] = g[k]
	d["by_name"] = s.acc(String(g["by"])).get("name", "—")
	d["owner_name"] = s.acc(String(g["owner"])).get("name", "—")
	d["in"] = inside(String(g["id"]))
	d["members"] = (g["members"] as Dictionary).size()
	d["role"] = role(g, viewer)
	d["fav"] = g["id"] in (s.acc(viewer)["fav"] as Array)
	d["invited"] = not invited(g, viewer).is_empty()
	return d

func full(g: Dictionary, viewer: String) -> Dictionary:
	var d := card(g, viewer)
	d["people"] = []
	for uid: String in g["members"]:
		var m: Dictionary = g["members"][uid]
		var c := s.card(uid, viewer)
		c["role"] = m["role"]
		c["joined"] = m["t"]
		c["secs"] = m.get("secs", 0)
		var ses: NetSession = s.sessions.get(g["id"])
		c["inside"] = ses != null and ses.players.has(uid)
		c["lost"] = c["inside"] and (ses.players[uid] as Dictionary)["conn"] == null
		c["here"] = NetStore.now() - int(ses.players[uid]["t0"]) if c["inside"] else 0
		d["people"].append(c)
	(d["people"] as Array).sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return NetProto.ROLES.find(x["role"]) > NetProto.ROLES.find(y["role"]))
	if may(g, viewer, "code"):
		d["code"] = g["code"]
	if may(g, viewer, "invite") or bool(g["opts"]["invite"]):
		d["invites"] = (g["invites"] as Array).filter(func(q: Dictionary) -> bool: return int(q["until"]) > NetStore.now()).map(func(q: Dictionary) -> Dictionary:
			return {"to": q["to"], "to_name": s.acc(String(q["to"])).get("name", "—"), "by_name": s.acc(String(q["by"])).get("name", "—"), "until": q["until"]})
	if may(g, viewer, "ban"):
		d["banned"] = (g["banned"] as Array).map(func(u: String) -> Dictionary: return s.card(u, viewer))
	return d

func _new_code() -> String:
	const L := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
	var out := ""
	for i in 8:
		out += L[s._crypto.generate_random_bytes(1)[0] % 32]
	return out

func _fill(g: Dictionary, a: Dictionary) -> String:
	if a.has("name"):
		var n := NetFilter.line(a["name"], 32)
		if n.length() < 3:
			return "empty"
		g["name"] = n
	if a.has("desc"):
		g["desc"] = NetFilter.line(a["desc"], 200)
	if a.get("avatar") is Dictionary:
		g["avatar"] = NetServer.clean_avatar(a["avatar"])
	if a.has("max"):
		g["max"] = clampi(int(a["max"]), 2, int(s.limits["inside"]))
	for q: Array in [["region", NetProto.REGIONS], ["mode", NetProto.MODES]]:
		if a.has(q[0]) and str(a[q[0]]) in (q[1] as Array):
			g[q[0]] = str(a[q[0]])
	if a.get("opts") is Dictionary:
		for k: String in g["opts"]:
			if a["opts"].get(k) is bool:
				g["opts"][k] = a["opts"][k]
	if a.has("access") and str(a["access"]) in NetProto.ACCESS:
		g["access"] = str(a["access"])
		if g["access"] == "code" and String(g["code"]) == "":
			g["code"] = _new_code()
	return ""

func _create(c: NetServer.Conn, a: Dictionary) -> Dictionary:
	var mine := 0
	for q: Dictionary in (s.store.tables["groups"] as Dictionary).values():
		mine += 1 if String(q["owner"]) == c.uid else 0
	if c.ver.size() < 4:
		return NetServer.err("version", {"why": "game", "mine": "?", "theirs": NetProto.version()})
	if mine >= int(s.limits["groups"]):
		return NetServer.err("many_groups")
	if not s.allow("create", c.uid, 10, 3600):
		return NetServer.err("slow")
	var g := new_group()
	if str(a.get("mode", "")) == "battle":
		g["opts"]["pvp"] = true
	var e := _fill(g, a)
	if e != "" or String(g["name"]) == "":
		return NetServer.err("empty")
	g["id"] = s._new_id("groups", "G-")
	g["by"] = c.uid
	g["owner"] = c.uid
	g["created"] = NetStore.now()
	g["upd"] = NetStore.now()
	g["ver"] = c.ver.duplicate()
	g["members"][c.uid] = {"role": "owner", "t": NetStore.now(), "secs": 0}
	s.store.put("groups", String(g["id"]), g)
	s.store.put("worlds", String(g["id"]), NetSession.new_world())
	s.stat(c.uid, "made", 1)
	s.store.flush()
	s._tell_friends(c.uid, "friend_group", {"g": g["id"], "gname": g["name"]})
	return {"g": full(g, c.uid)}

func _list(c: NetServer.Conn, a: Dictionary) -> Dictionary:
	var q := str(a.get("q", "")).to_lower().strip_edges()
	var own := str(a.get("owner", "")).to_lower().strip_edges()
	var out := []
	for g: Dictionary in (s.store.tables["groups"] as Dictionary).values():
		var known := role(g, c.uid) != "" or not invited(g, c.uid).is_empty()
		if String(g["access"]) == "invite" and not known:
			continue
		if c.uid in (g["banned"] as Array):
			continue
		if q != "" and not String(g["name"]).to_lower().contains(q) and not String(g["id"]).to_lower() == q:
			continue
		if own != "" and not String(s.acc(String(g["owner"])).get("name", "")).to_lower().contains(own):
			continue
		var bad := false
		for k: String in ["access", "region", "mode"]:
			bad = bad or (str(a.get(k, "")) != "" and str(a[k]) != str(g[k]))
		if bad or (bool(a.get("same", false)) and NetProto.differs(c.ver, g["ver"]) != "") or (bool(a.get("fav", false)) and not g["id"] in (s.acc(c.uid)["fav"] as Array)):
			continue
		var n := inside(String(g["id"]))
		if n < int(a.get("min", 0)) or (bool(a.get("free", false)) and n >= int(g["max"])):
			continue
		out.append(card(g, c.uid))
	var by := str(a.get("sort", "popular"))
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		match by:
			"new": return int(x["created"]) > int(y["created"])
			"most": return int(x["in"]) > int(y["in"]) if x["in"] != y["in"] else int(x["members"]) > int(y["members"])
			"least": return int(x["in"]) < int(y["in"]) if x["in"] != y["in"] else int(x["members"]) < int(y["members"])
			"upd": return int(x["upd"]) > int(y["upd"])
		return int(x["played"]) + int(x["in"]) * 100000 > int(y["played"]) + int(y["in"]) * 100000)
	return {"list": out.slice(int(a.get("from", 0)), int(a.get("from", 0)) + 30), "n": out.size()}

func _mine(c: NetServer.Conn, _a: Dictionary) -> Dictionary:
	var out := []
	for g: Dictionary in (s.store.tables["groups"] as Dictionary).values():
		if role(g, c.uid) != "":
			out.append(card(g, c.uid))
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(x["upd"]) > int(y["upd"]))
	return {"list": out}

func _get_one(c: NetServer.Conn, a: Dictionary) -> Dictionary:
	var g := grp(str(a.get("g", "")))
	if g.is_empty():
		return NetServer.err("no_group")
	if role(g, c.uid) == "":
		if String(g["access"]) == "invite" and invited(g, c.uid).is_empty():
			return NetServer.err("no_group")
		return {"g": card(g, c.uid)}      # (who is a member is shown to members)
	return {"g": full(g, c.uid)}

## the group and the right to do it: [group, error]
func _with(c: NetServer.Conn, a: Dictionary, what: String) -> Array:
	var g := grp(str(a.get("g", "")))
	if g.is_empty():
		return [{}, NetServer.err("no_group")]
	return [g, {}] if may(g, c.uid, what) else [g, NetServer.err("rights")]

func _edit(c: NetServer.Conn, a: Dictionary) -> Dictionary:
	var w := _with(c, a, "edit")
	if not w[1].is_empty():
		return w[1]
	var g: Dictionary = w[0]
	if a.has("access") and str(a["access"]) != String(g["access"]) and not may(g, c.uid, "access"):
		return NetServer.err("rights")
	var e := _fill(g, a)
	if e != "":
		return NetServer.err(e)
	save(String(g["id"]))
	_tell(g, "g_changed", {"g": g["id"], "name": g["name"], "by": s.acc(c.uid)["name"]}, c.uid)
	if s.sessions.has(g["id"]):
		(s.sessions[g["id"]] as NetSession).opts_changed()
	return {"g": full(g, c.uid)}

func _tell(g: Dictionary, e: String, d: Dictionary, except := "") -> void:
	for uid: String in g["members"]:
		if uid != except:
			s.push(uid, e, d)

func _code(c: NetServer.Conn, a: Dictionary) -> Dictionary:
	var w := _with(c, a, "code")
	if not w[1].is_empty():
		return w[1]
	w[0]["code"] = _new_code()
	save(String(w[0]["id"]))
	return {"g": full(w[0], c.uid)}

## finds the group of a code. Wrong codes are counted for the player and for the address they come from
func _by_code(c: NetServer.Conn, a: Dictionary) -> Dictionary:
	var code := NetServer._bare(str(a.get("code", "")))
	var tries := int(s.limits["code_tries"])
	var secs := int(s.limits["code_wait"])
	if not s.allow("code", c.uid, tries, secs, false) or not s.allow("code_ip", c.ip, tries * 6, secs, false):
		return NetServer.err("code_wait", {"wait": secs})
	if code.length() >= 6:
		for g: Dictionary in (s.store.tables["groups"] as Dictionary).values():
			if String(g["access"]) == "code" and String(g["code"]) == code:
				if c.uid in (g["banned"] as Array):
					return NetServer.err("banned")
				return {"g": card(g, c.uid), "code": code}
	s.allow("code", c.uid, 9999, secs)
	s.allow("code_ip", c.ip, 9999, secs)
	return NetServer.err("code", {"left": maxi(0, tries - (s._hits["code:" + c.uid] as Array).size())})

func _fav(c: NetServer.Conn, a: Dictionary) -> Dictionary:
	var l: Array = s.acc(c.uid)["fav"]
	var id := str(a.get("g", ""))
	l.erase(id)
	if bool(a.get("on", true)) and s.store.has("groups", id):
		l.append(id)
	s.save_acc(c.uid)
	return {"fav": l}

func _leave(c: NetServer.Conn, a: Dictionary) -> Dictionary:
	var g := grp(str(a.get("g", "")))
	if g.is_empty() or role(g, c.uid) == "":
		return NetServer.err("not_in")
	if role(g, c.uid) == "owner":
		return NetServer.err("owner_leave")
	if s.sessions.has(g["id"]):
		(s.sessions[g["id"]] as NetSession).leave(c.uid)
	(g["members"] as Dictionary).erase(c.uid)
	save(String(g["id"]))
	return {}

func _close(c: NetServer.Conn, a: Dictionary) -> Dictionary:
	var w := _with(c, a, "close")
	if not w[1].is_empty():
		return w[1]
	var g: Dictionary = w[0]
	var id := String(g["id"])
	_tell(g, "g_closed", {"g": id, "name": g["name"]}, c.uid)
	if s.sessions.has(id):
		var ses: NetSession = s.sessions[id]
		for uid: String in ses.players.keys():
			ses.throw_out(uid, "closed")
		ses.save()
		s.sessions.erase(id)
	s.store.flush()
	s.store.drop("groups", id)       # (into the trash folder of the server)
	s.store.drop("worlds", id)
	return {}

func _role(c: NetServer.Conn, a: Dictionary) -> Dictionary:
	var w := _with(c, a, "roles")
	if not w[1].is_empty():
		return w[1]
	var g: Dictionary = w[0]
	var uid := str(a.get("id", ""))
	var to := str(a.get("role", ""))
	var mine := NetProto.ROLES.find(role(g, c.uid))
	# only people below oneself, and only to a rank below one's own
	if role(g, uid) == "" or not to in NetProto.ROLES or NetProto.ROLES.find(role(g, uid)) >= mine or NetProto.ROLES.find(to) >= mine:
		return NetServer.err("rights")
	g["members"][uid]["role"] = to
	save(String(g["id"]))
	_tell(g, "g_role", {"g": g["id"], "name": g["name"], "id": uid, "who": s.acc(uid)["name"], "role": to})
	return {"g": full(g, c.uid)}

func _owner(c: NetServer.Conn, a: Dictionary) -> Dictionary:
	var w := _with(c, a, "owner")
	if not w[1].is_empty():
		return w[1]
	var g: Dictionary = w[0]
	var uid := str(a.get("id", ""))
	if role(g, uid) == "" or uid == c.uid:
		return NetServer.err("no_player")
	g["members"][c.uid]["role"] = "admin"
	g["members"][uid]["role"] = "owner"
	g["owner"] = uid
	save(String(g["id"]))
	_tell(g, "g_role", {"g": g["id"], "name": g["name"], "id": uid, "who": s.acc(uid)["name"], "role": "owner"})
	return {"g": full(g, c.uid)}

func _kick(c: NetServer.Conn, a: Dictionary) -> Dictionary:
	var ban := bool(a.get("ban", false))
	var w := _with(c, a, "ban" if ban else "kick")
	if not w[1].is_empty():
		return w[1]
	var g: Dictionary = w[0]
	var uid := str(a.get("id", ""))
	if uid == c.uid or NetProto.ROLES.find(role(g, uid)) >= NetProto.ROLES.find(role(g, c.uid)):
		return NetServer.err("rights")
	if s.sessions.has(g["id"]):
		(s.sessions[g["id"]] as NetSession).throw_out(uid, "kicked")
	(g["members"] as Dictionary).erase(uid)
	if ban and not uid in (g["banned"] as Array) and s.store.has("accounts", uid):
		(g["banned"] as Array).append(uid)
		g["invites"] = (g["invites"] as Array).filter(func(q: Dictionary) -> bool: return String(q["to"]) != uid)
	save(String(g["id"]))
	s.note(uid, "g_kicked", {"g": g["id"], "name": g["name"]})
	return {"g": full(g, c.uid)}

func _ban(c: NetServer.Conn, a: Dictionary) -> Dictionary:
	if bool(a.get("on", true)):
		a["ban"] = true
		return _kick(c, a)
	var w := _with(c, a, "ban")
	if not w[1].is_empty():
		return w[1]
	(w[0]["banned"] as Array).erase(str(a.get("id", "")))
	save(String(w[0]["id"]))
	return {"g": full(w[0], c.uid)}

# ------------------------------------------------------------------ invitations
func _invite(c: NetServer.Conn, a: Dictionary) -> Dictionary:
	var g := grp(str(a.get("g", "")))
	if g.is_empty():
		return NetServer.err("no_group")
	var member := role(g, c.uid)
	if not may(g, c.uid, "invite") and not (member in ["member", "mod"] and bool(g["opts"]["invite"]) and String(g["access"]) != "invite"):
		return NetServer.err("rights")
	var uid := str(a.get("id", ""))
	var he := s.acc(uid)
	if he.is_empty():
		return NetServer.err("no_player")
	if c.uid in (he["blocked"] as Array) or uid in (s.acc(c.uid)["blocked"] as Array):
		return NetServer.err("blocked")
	var who := String(he["priv"]["invites"])
	if who == "none" or (who == "friends" and not c.uid in (he["friends"] as Array)):
		return NetServer.err("no_invites")
	if uid in (g["banned"] as Array):
		return NetServer.err("banned")
	if inside(String(g["id"])) >= int(g["max"]):
		return NetServer.err("full")
	if not invited(g, uid).is_empty() and not s.allow("invite_same", c.uid + uid + String(g["id"]), 1, 60):
		return NetServer.err("invited")
	if not s.allow("invite", c.uid, int(s.limits["invites_hour"]), 3600):
		return NetServer.err("slow")
	s.allow("invite_same", c.uid + uid + String(g["id"]), 1, 60)
	var until := NetStore.now() + clampi(int(a.get("mins", 1440)), 5, 10080) * 60
	g["invites"] = (g["invites"] as Array).filter(func(q: Dictionary) -> bool: return String(q["to"]) != uid and int(q["until"]) > NetStore.now())
	(g["invites"] as Array).append({"to": uid, "by": c.uid, "t": NetStore.now(), "until": until})
	he["invites"] = (he["invites"] as Array).filter(func(q: Dictionary) -> bool: return String(q["g"]) != String(g["id"]))
	(he["invites"] as Array).push_front({"g": g["id"], "gname": g["name"], "from": c.uid, "t": NetStore.now(), "until": until, "state": "new"})
	he["invites"] = (he["invites"] as Array).slice(0, 60)
	(s.acc(c.uid)["invited"] as Array).push_front({"g": g["id"], "gname": g["name"], "to": uid, "t": NetStore.now(), "state": "new"})
	s.acc(c.uid)["invited"] = (s.acc(c.uid)["invited"] as Array).slice(0, 60)
	save(String(g["id"]))
	s.save_acc(uid)
	s.save_acc(c.uid)
	s.push(uid, "invite", _invite_card(he["invites"][0], uid))
	return {"g": full(g, c.uid) if member != "" else {}}

func _invite_card(q: Dictionary, viewer: String) -> Dictionary:
	var d := q.duplicate()
	var g := grp(String(q["g"]))
	d["who"] = s.card(String(q["from"]), viewer)
	d["card"] = card(g, viewer) if not g.is_empty() else {}
	if String(d["state"]) == "new":
		if g.is_empty():
			d["state"] = "closed"
		elif int(q["until"]) <= NetStore.now() or invited(g, viewer).is_empty():
			d["state"] = "old"
	return d

func _invites(c: NetServer.Conn, _a: Dictionary) -> Dictionary:
	var me := s.acc(c.uid)
	return {"in": (me["invites"] as Array).map(func(q: Dictionary) -> Dictionary: return _invite_card(q, c.uid)),
		"out": (me["invited"] as Array).map(func(q: Dictionary) -> Dictionary:
			var d := q.duplicate()
			d["who"] = s.card(String(q["to"]), c.uid)
			return d)}

func _mark(uid: String, from: String, gid: String, state: String) -> void:
	for q: Dictionary in s.acc(uid)["invites"]:
		if String(q["g"]) == gid and String(q["state"]) == "new":
			q["state"] = state
	for q2: Dictionary in s.acc(from).get("invited", []):
		if String(q2["g"]) == gid and String(q2["to"]) == uid and String(q2["state"]) == "new":
			q2["state"] = state
	s.save_acc(uid)
	if s.store.has("accounts", from):
		s.save_acc(from)

func _reply(c: NetServer.Conn, a: Dictionary) -> Dictionary:
	var gid := str(a.get("g", ""))
	var g := grp(gid)
	if g.is_empty():
		_mark(c.uid, "", gid, "closed")
		return NetServer.err("no_group")
	var q := invited(g, c.uid)
	if q.is_empty():
		return NetServer.err("invite_old")
	if bool(a.get("yes", false)):
		return {"g": card(g, c.uid)}        # (used up when the player really comes in, see _enter)
	(g["invites"] as Array).erase(q)
	_mark(c.uid, String(q["by"]), gid, "no")
	save(gid)
	s.push(String(q["by"]), "invite_no", {"who": s.card(c.uid, String(q["by"])), "gname": g["name"]})
	return {}

func _uninvite(c: NetServer.Conn, a: Dictionary) -> Dictionary:
	var w := _with(c, a, "invite")
	if not w[1].is_empty():
		return w[1]
	w[0]["invites"] = (w[0]["invites"] as Array).filter(func(q: Dictionary) -> bool: return String(q["to"]) != str(a.get("id", "")))
	save(String(w[0]["id"]))
	return {"g": full(w[0], c.uid)}

# ------------------------------------------------------------------ into the shared world
func _enter(c: NetServer.Conn, a: Dictionary) -> Dictionary:
	var g := grp(str(a.get("g", "")))
	if g.is_empty():
		return NetServer.err("no_group")
	var gid := String(g["id"])
	var r := role(g, c.uid)
	if c.uid in (g["banned"] as Array):
		return NetServer.err("banned")
	# the version first: what the game said about itself when it connected, not what this request claims
	var ses: NetSession = s.sessions.get(gid)
	var diff := NetProto.differs(c.ver, g["ver"])
	if diff != "" and c.ver.size() == 4 and r == "owner" and (ses == null or ses.players.is_empty()):
		g["ver"] = c.ver.duplicate()        # (the owner has a new version and nobody is inside: the group moves on with them)
		diff = ""
		save(gid)
		_tell(g, "g_version", {"g": gid, "name": g["name"], "ver": g["ver"]["game"]}, c.uid)
	if diff != "":
		return NetServer.err("version", {"why": diff, "mine": c.ver.get("game", "?"), "theirs": g["ver"].get("game", "?")})
	var inv := invited(g, c.uid)
	if r == "":
		if not bool(g["opts"]["join"]) and inv.is_empty():
			return NetServer.err("closed_join")
		if String(g["access"]) == "invite" and inv.is_empty():
			return NetServer.err("need_invite")
		if String(g["access"]) == "code" and inv.is_empty():
			if str(a.get("code", "")) == "":
				return NetServer.err("need_code")
			var q := _by_code(c, a)
			if q.has("err"):
				return q
			if String(q["g"]["id"]) != gid:
				return NetServer.err("code")
	if ses == null:
		ses = NetSession.new(s, gid)
		s.sessions[gid] = ses
	if not ses.players.has(c.uid) and ses.players.size() >= int(g["max"]):
		if ses.players.is_empty():
			s.sessions.erase(gid)
		return NetServer.err("full")
	if r == "":
		g["members"][c.uid] = {"role": "member", "t": NetStore.now(), "secs": 0}
		_tell(g, "g_joined", {"g": gid, "name": g["name"], "who": s.acc(c.uid)["name"]}, c.uid)
	if not inv.is_empty():
		(g["invites"] as Array).erase(inv)
		_mark(c.uid, String(inv["by"]), gid, "yes")
	var old := s.in_session(c.uid)
	if old != null and old != ses:
		old.leave(c.uid)
	save(gid)
	var d := ses.enter(c, bool(a.get("again", false)))
	d["g"] = full(g, c.uid)
	d["progress"] = not s.store.get_blob(gid, c.uid).is_empty()
	return d

func _exit(c: NetServer.Conn, _a: Dictionary) -> Dictionary:
	if c.sess != null:
		c.sess.leave(c.uid)
	return {}

func _worlds(c: NetServer.Conn, a: Dictionary) -> Dictionary:
	var w := _with(c, a, "world")
	if not w[1].is_empty():
		return w[1]
	return {"list": NetSession.saves(s, String(w[0]["id"]))}

func _save(c: NetServer.Conn, a: Dictionary) -> Dictionary:
	var w := _with(c, a, "world")
	if not w[1].is_empty():
		return w[1]
	if not s.allow("wsave", c.uid, 10, 600):
		return NetServer.err("slow")
	var gid := String(w[0]["id"])
	if s.sessions.has(gid):
		(s.sessions[gid] as NetSession).save()
	NetSession.keep(s, gid, NetFilter.line(a.get("name", ""), 24))
	return {"list": NetSession.saves(s, gid)}

## the owner starts the world anew (what = "new") or from one of its saves; what there was is saved before that
func _restore(c: NetServer.Conn, a: Dictionary) -> Dictionary:
	var w := _with(c, a, "restore")
	if not w[1].is_empty():
		return w[1]
	var gid := String(w[0]["id"])
	if s.sessions.has(gid):
		(s.sessions[gid] as NetSession).save()
	var d := NetSession.new_world() if str(a.get("what", "")) == "new" else NetSession.load_save(s, gid, str(a.get("what", "")))
	if d.is_empty():
		return NetServer.err("bad")
	NetSession.keep(s, gid, "до замены")
	s.store.put("worlds", gid, d)
	if s.sessions.has(gid):
		(s.sessions[gid] as NetSession).reload()
	return {"list": NetSession.saves(s, gid)}

# ------------------------------------------------------------------ a player's own progress in this group
func _progress_put(c: NetServer.Conn, a: Dictionary) -> Dictionary:
	var gid := str(a.get("g", ""))
	if not s.store.has("groups", gid) or role(grp(gid), c.uid) == "":
		return NetServer.err("not_in")
	var b := Marshalls.base64_to_raw(str(a.get("data", "")))
	if b.size() < 20 or b.size() > 1000000 or not s.allow("progress", c.uid, 30, 600):
		return NetServer.err("bad")
	return {} if s.store.put_blob(gid, c.uid, b) else NetServer.err("busy")

func _progress_get(c: NetServer.Conn, a: Dictionary) -> Dictionary:
	var gid := str(a.get("g", ""))
	return {"data": Marshalls.raw_to_base64(s.store.get_blob(gid, c.uid))} if s.store.has("groups", gid) else NetServer.err("no_group")
