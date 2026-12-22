class_name Lanes
extends Node
## One desk: everything on the glass lives in a lane. Lanes never overlap; a full lane shrinks its things, then tucks the
## least important away. The centre holds one message at a time and never covers the aim point. Things that follow
## the world (speech bubbles) ask `place()` for a spot that avoids all of it. Design: design/gdd/ui-style.md

const M := 24.0            ## margin to the screen edge
const GAP := 14.0
const SIDE_W := 440.0      ## width of the corner columns
const CHAT_W := 430.0
const AIM := 90.0          ## half-size of the box round the aim point that stays clear
const MIN_SCALE := 0.55
const WAIT := 2.4          ## seconds a message waits for the centre before it is dropped

## Lane -> [align (0 left, 1 centre, 2 right), grows up]
const LANES := {&"tl": [0, false], &"tr": [2, false], &"edge": [2, false], &"chat": [0, true], &"centre": [1, false], &"desk": [1, true]}

static var current: Lanes

var screen := Vector2(1920.0, 1080.0)
var moon := false          ## out of the building: only things marked for the moon stay
var still := false         ## reduced motion: no gliding
var _slots: Array[Slot] = []
var _solids: Array[Control] = []
var _blocks: Array[Rect2] = []
var _floaters := {}
var _frame := -1
var _seq := 0
var _order_seq := 0
var _dirty := true
var _gliding := false
var _prev_screen := Vector2.ZERO
var _prev_moon := false
var _prev_solids: Array[Rect2] = []
var _prev_slot_vis: Array[bool] = []
var _prev_slot_sizes: Array[Vector2] = []
var _prev_slot_mins: Array[Vector2] = []
var _prev_slot_pivots: Array[Vector2] = []
var _prev_slot_rots: Array[float] = []
var _prev_slot_prios: Array[int] = []
var _solids_buf: Array[Rect2] = []
var _by := {}


class Slot:
	var c: Control
	var holder: Control
	var lane: StringName
	var prio := 5
	var moon := false
	var modal := false
	var order := 0
	var left := 0.0          ## centre only: seconds it still has on the glass
	var wait := WAIT
	var seq := 0
	var live := false
	var on_show: Callable
	var shown := false
	var was := false
	var rect := Rect2()
	var at := Vector2.ZERO
	var scale := 1.0


## The lanes of this game, made once.
static func ensure(parent: Node) -> Lanes:
	if current == null or not is_instance_valid(current) or current.is_queued_for_deletion():
		current = Lanes.new()
		parent.add_child(current)
	return current


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


## Put `c` in a lane. Its holder lives in `parent`. `opt`: moon (stays on the moon), modal (centred, hides the rest), on_show.
func add(c: Control, lane: StringName, parent: Node, prio := 5, opt := {}) -> Control:
	var s := Slot.new()
	s.holder = Control.new()
	s.holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.holder.name = "Lane_" + String(lane)
	parent.add_child(s.holder)
	if c.get_parent() != null:
		c.get_parent().remove_child(c)
	s.holder.add_child(c)
	c.position = Vector2.ZERO
	if not opt.get("clicks", false):
		_ghost(c)
	s.c = c
	s.lane = lane
	s.prio = prio
	s.moon = opt.get("moon", false)
	s.modal = opt.get("modal", false)
	s.on_show = opt.get("on_show", Callable())
	_order_seq += 1
	s.order = _order_seq
	if lane == &"centre":
		c.visible = false
	_slots.append(s)
	_dirty = true
	return s.holder


## A thing that is not in a lane but takes room (a window, the memo, a form). Lanes keep out of its way.
func solid(c: Control) -> void:
	_solids.append(c)
	_dirty = true


func drop(c: Control) -> void:
	for i in range(_slots.size() - 1, -1, -1):
		if _slots[i].c == c:
			_slots[i].holder.queue_free()
			_slots.remove_at(i)
			_dirty = true


## Show a centre item for `seconds`. It waits its turn; a more important one goes first.
func announce(c: Control, seconds: float, prio := -1) -> void:
	var s := _slot(c)
	if s == null:
		return
	if prio >= 0:
		s.prio = prio
	if not s.live or s.left <= 0.0:
		_seq += 1
		s.seq = _seq
		s.wait = WAIT
	s.left = seconds


func cancel(c: Control) -> void:
	var s := _slot(c)
	if s != null:
		s.left = 0.0
		s.live = false
		c.visible = false


func is_live(c: Control) -> bool:
	var s := _slot(c)
	return s != null and s.live


func _slot(c: Control) -> Slot:
	for s in _slots:
		if s.c == c:
			return s
	return null


static func _ghost(n: Node) -> void:
	if n is Control and not n is BaseButton:
		(n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in n.get_children():
		_ghost(k)


# ---------------------------------------------------------------- every frame

func _process(delta: float) -> void:
	screen = get_viewport().get_visible_rect().size
	_tick(delta)
	if not _needs_layout():
		if _gliding:
			_apply(false, delta)
		return
	layout(Vector2.ZERO, false, delta)


func _needs_layout() -> bool:
	if _dirty or screen != _prev_screen or moon != _prev_moon:
		return true
	var n := _slots.size()
	if n != _prev_slot_vis.size():
		return true
	for i in n:
		var s := _slots[i]
		var w := _wants(s)
		if w != _prev_slot_vis[i] or s.prio != _prev_slot_prios[i]:
			return true
		if w:
			var c := s.c
			if c.size != _prev_slot_sizes[i] or c.get_combined_minimum_size() != _prev_slot_mins[i] or c.pivot_offset != _prev_slot_pivots[i] or float(c.get_meta(&"rest_rot", c.rotation)) != _prev_slot_rots[i]:
				return true
	_fill_live_solids(_solids_buf)
	if _solids_buf.size() != _prev_solids.size():
		return true
	for i in _solids_buf.size():
		if _solids_buf[i] != _prev_solids[i]:
			return true
	return false


func _save_layout_state(live_solids: Array[Rect2]) -> void:
	_dirty = false
	_prev_screen = screen
	_prev_moon = moon
	_prev_solids.assign(live_solids)
	var n := _slots.size()
	_prev_slot_vis.resize(n)
	_prev_slot_sizes.resize(n)
	_prev_slot_mins.resize(n)
	_prev_slot_pivots.resize(n)
	_prev_slot_rots.resize(n)
	_prev_slot_prios.resize(n)
	for i in n:
		var s := _slots[i]
		var c := s.c
		_prev_slot_vis[i] = _wants(s)
		_prev_slot_sizes[i] = c.size
		_prev_slot_mins[i] = c.get_combined_minimum_size()
		_prev_slot_pivots[i] = c.pivot_offset
		_prev_slot_rots[i] = float(c.get_meta(&"rest_rot", c.rotation))
		_prev_slot_prios[i] = s.prio


## Decide who is live in the centre and run their clocks.
func _tick(delta: float) -> void:
	var best: Slot = null
	for s in _slots:
		if s.lane != &"centre" or s.left <= 0.0:
			if s.lane == &"centre" and s.live:
				s.live = false
				s.c.visible = false
			continue
		if best == null or s.prio > best.prio or (s.prio == best.prio and s.seq > best.seq):
			best = s
	for s in _slots:
		if s.lane != &"centre" or s.left <= 0.0:
			continue
		if s == best:
			s.left -= delta
			if not s.live:
				s.live = true
				s.c.visible = true
				if s.on_show.is_valid():
					s.on_show.call()
		else:
			s.wait -= delta
			if s.live:
				s.live = false
				s.c.visible = false
			if s.wait <= 0.0:
				s.left = 0.0


## Work out where everything goes. `snap` skips the glide (tests). A size of zero keeps the screen as it is.
func layout(size := Vector2.ZERO, snap := true, delta := 0.0) -> void:
	if size != Vector2.ZERO:
		screen = size
	var modal := false
	for s in _slots:
		s.shown = false
		if s.modal and _wants(s):
			modal = true
	if _by.is_empty():
		for k: StringName in LANES:
			_by[k] = []
	else:
		for k: StringName in LANES:
			(_by[k] as Array).clear()
	for s in _slots:
		if _wants(s) and (not modal or s.modal):
			if s.modal:
				_centre_modal(s)
			else:
				(_by[s.lane] as Array).append(s)
	_fill_live_solids(_solids_buf)
	var tl := _stack(_by[&"tl"], Rect2(M, M, SIDE_W, (screen.y - 2.0 * M) * 0.42), &"tl")
	var tr_rect := Rect2(screen.x - M - SIDE_W, M, SIDE_W, (screen.y - 2.0 * M) * 0.58)
	var trb := _stack(_by[&"tr"], tr_rect, &"tr")
	var edge_top := trb.end.y + GAP if trb.size.y > 0.0 else M
	_stack(_by[&"edge"], Rect2(screen.x - M - SIDE_W, edge_top, SIDE_W, screen.y - M - edge_top), &"edge")
	var chat_top := tl.end.y + GAP if tl.size.y > 0.0 else M
	_stack(_by[&"chat"], Rect2(M, chat_top, CHAT_W, screen.y - M - chat_top), &"chat")
	var mid_x := M + SIDE_W + GAP
	var mid_w := screen.x - 2.0 * mid_x
	var up := Rect2(mid_x, M, mid_w, screen.y / 2.0 - AIM - M)
	var down := Rect2(mid_x, screen.y / 2.0 + AIM, mid_w, screen.y / 2.0 - AIM - M)
	for sol in _solids_buf:
		if sol.position.x < up.end.x and sol.end.x > up.position.x:
			if sol.position.y < up.end.y:
				up.size.y = maxf(0.0, sol.position.y - GAP - up.position.y)
			if sol.end.y > down.position.y and sol.position.y < down.end.y:
				var d := sol.end.y + GAP - down.position.y
				down.position.y += d
				down.size.y = maxf(0.0, down.size.y - d)
	_stack(_by[&"centre"], up, &"centre")
	_stack(_by[&"desk"], down, &"desk")
	for s in _slots:       # whatever still sits under a window goes away
		if s.shown and not s.modal:
			for sol in _solids_buf:
				if sol.grow(6.0).intersects(s.rect):
					s.shown = false
	_blocks.clear()
	for s in _slots:
		if s.shown:
			_blocks.append(s.rect)
	_blocks.append_array(_solids_buf)
	_save_layout_state(_solids_buf)
	_apply(snap, delta)


func _wants(s: Slot) -> bool:
	if not s.c.visible:
		return false
	return s.moon or not moon


func _fill_live_solids(out: Array[Rect2]) -> void:
	out.clear()
	for c in _solids:
		if is_instance_valid(c) and c.is_visible_in_tree() and c.modulate.a > 0.1:
			out.append(Rect2(c.global_position, c.size))


func _live_solids() -> Array[Rect2]:
	var out: Array[Rect2] = []
	_fill_live_solids(out)
	return out


## Stack `items` in `rect`. Everything scales down together; if that is not enough the least important is tucked.
func _stack(items: Array, rect: Rect2, lane: StringName) -> Rect2:
	var used := Rect2(rect.position, Vector2.ZERO)
	if items.is_empty():
		return used
	var shown: Array = items
	var extents: Array[Rect2] = []
	extents.resize(shown.size())
	for i in shown.size():
		var s: Slot = shown[i]
		var c := s.c
		var m := c.get_combined_minimum_size()
		if c.size != m:
			c.reset_size()
		extents[i] = _extent(c)
	var scale := 1.0
	while not shown.is_empty():
		var total := GAP * (shown.size() - 1)
		var widest := 1.0
		for i in shown.size():
			var bb := extents[i]
			total += bb.size.y
			widest = maxf(widest, bb.size.x)
		scale = minf(1.0, minf(rect.size.y / maxf(total, 1.0), rect.size.x / widest))
		if scale >= MIN_SCALE or shown.size() == 1 and scale >= 0.4:
			break
		var weakest_i := 0
		var weakest: Slot = shown[0]
		for i in range(1, shown.size()):
			var s: Slot = shown[i]
			if s.prio < weakest.prio or (s.prio == weakest.prio and s.order > weakest.order):
				weakest = s
				weakest_i = i
		shown.remove_at(weakest_i)
		extents.remove_at(weakest_i)
	if shown.is_empty() or rect.size.y <= 0.0:
		return used
	var heights := 0.0
	for i in shown.size():
		heights += extents[i].size.y * scale
	heights += GAP * scale * (shown.size() - 1)
	var align: int = LANES[lane][0]
	var grows_up: bool = LANES[lane][1]
	var y := rect.position.y
	if lane == &"centre":
		y += (rect.size.y - heights) / 2.0
	elif grows_up:
		y = rect.end.y - heights
	var first := true
	for i in shown.size():
		var s: Slot = shown[i]
		var bb := extents[i]
		var sz := bb.size * scale
		var x := rect.position.x
		if align == 1:
			x += (rect.size.x - sz.x) / 2.0
		elif align == 2:
			x = rect.end.x - sz.x
		s.rect = Rect2(Vector2(x, y), sz)
		s.scale = scale
		s.at = s.rect.position - bb.position * scale
		s.shown = true
		y += sz.y + GAP * scale
		used = s.rect if first else used.merge(s.rect)
		first = false
	return used


func _centre_modal(s: Slot) -> void:
	var c := s.c
	if c.size != c.get_combined_minimum_size():
		c.reset_size()
	var bb := _extent(c)
	var k := minf(1.0, minf((screen.x - 2.0 * M) / bb.size.x, (screen.y - 2.0 * M) / bb.size.y))
	s.scale = k
	s.rect = Rect2((screen - bb.size * k) / 2.0, bb.size * k)
	s.at = s.rect.position - bb.position * k
	s.shown = true


## The box a control fills at rest, turned about its pivot. Tweened scale and position are left out on purpose.
static func _extent(c: Control) -> Rect2:
	var sz := c.size
	var piv := c.pivot_offset
	var rot := Transform2D(float(c.get_meta(&"rest_rot", c.rotation)), Vector2.ZERO)
	var out := Rect2(piv + rot * (Vector2.ZERO - piv), Vector2.ZERO)
	for p: Vector2 in [Vector2(sz.x, 0.0), sz, Vector2(0.0, sz.y)]:
		out = out.expand(piv + rot * (p - piv))
	return out


func _apply(snap: bool, delta: float) -> void:
	_gliding = false
	for s in _slots:
		if s.holder.visible != s.shown:
			s.holder.visible = s.shown
		if not s.shown:
			s.was = false
			continue
		var target_scale := Vector2.ONE * s.scale
		if s.holder.scale != target_scale:
			s.holder.scale = target_scale
		if snap or still or not s.was:
			s.holder.position = s.at
		else:
			var next := s.holder.position.lerp(s.at, 1.0 - exp(-16.0 * delta))
			if next.distance_squared_to(s.at) < 0.01:
				s.holder.position = s.at
			else:
				s.holder.position = next
				_gliding = true
		s.was = true


## What the test and the floaters look at: name -> rect of everything on the glass right now.
func rects() -> Dictionary:
	var out := {}
	for s in _slots:
		if s.shown:
			out["%s:%s" % [s.lane, s.c.name]] = s.rect
	var i := 0
	for r in _live_solids():
		out["solid:%d" % i] = r
		i += 1
	return out


## Where a thing that follows the world may sit: in the screen, out of the lanes, the windows, the aim point and each other.
func place(id: Variant, want: Rect2) -> Rect2:
	var f := Engine.get_process_frames()
	if f != _frame:
		_frame = f
		_floaters.clear()
	var safe := Rect2(Vector2(M, M), screen - Vector2(M, M) * 2.0)
	var max_pos := (safe.end - want.size).max(safe.position)
	var clamped := Rect2(want.position.clamp(safe.position, max_pos), want.size)
	var grown: Array[Rect2] = []
	for b in _blocks:
		grown.append(b.grow(8.0))
	grown.append(Rect2(screen / 2.0 - Vector2.ONE * AIM, Vector2.ONE * AIM * 2.0).grow(8.0))
	for k: Variant in _floaters:
		if k != id:
			grown.append((_floaters[k] as Rect2).grow(8.0))
	var blocked := false
	for g in grown:
		if clamped.intersects(g):
			blocked = true
			break
	if not blocked:
		_floaters[id] = clamped
		return clamped
	var pad := GAP - 8.0
	var xs: Array[float] = [clamped.position.x]
	var ys: Array[float] = [clamped.position.y]
	var x_set := {clamped.position.x: true}
	var y_set := {clamped.position.y: true}
	for g in grown:
		for cx: float in [g.position.x - pad - want.size.x, g.end.x + pad]:
			var tx := clampf(cx, safe.position.x, max_pos.x)
			if not x_set.has(tx):
				x_set[tx] = true
				xs.append(tx)
		for cy: float in [g.position.y - pad - want.size.y, g.end.y + pad]:
			var ty := clampf(cy, safe.position.y, max_pos.y)
			if not y_set.has(ty):
				y_set[ty] = true
				ys.append(ty)
	var best := clamped
	var best_score := INF
	for tx in xs:
		for ty in ys:
			var pos := Vector2(tx, ty)
			var dist := pos.distance_to(want.position)
			if dist >= best_score:
				continue
			var t := Rect2(pos, want.size)
			var hit := 0.0
			var pruned := false
			for g in grown:
				var o := t.intersection(g)
				hit += o.size.x * o.size.y
				if hit * 1000.0 + dist >= best_score:
					pruned = true
					break
			if not pruned:
				var score := hit * 1000.0 + dist
				if score < best_score:
					best_score = score
					best = t
		if best_score < 2.0:
			break
	_floaters[id] = best
	return best
