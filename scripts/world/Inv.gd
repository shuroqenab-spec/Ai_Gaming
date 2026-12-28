class_name Inv
extends RefCounted
## Pure slot-array logic (no nodes, no networking) shared by server and client and unit-testable.
## A slot is Vector3i(item_id, count, durability). item_id 0 / count 0 = empty.
## Layout of a player inventory: slots 0-8 = hotbar, 9-35 = main inventory.

const EMPTY := Vector3i.ZERO
const SIZE := 36
const HOTBAR := 9


static func is_empty(s: Vector3i) -> bool:
	return s.x == 0 or s.y <= 0


static func make(id: int, n: int) -> Vector3i:
	return Vector3i(id, n, Constants.tool_dur(id))


static func new_slots(n: int) -> Array:
	var a := []
	a.resize(n)
	a.fill(EMPTY)
	return a


static func count(slots: Array, id: int) -> int:
	var t := 0
	for s in slots:
		if s.x == id and s.y > 0:
			t += s.y
	return t


static func add(slots: Array, id: int, n: int, dur := -1, from := 0, to := -1) -> int:
	## Adds n of an item; returns how many did NOT fit.
	if to < 0:
		to = slots.size()
	if dur < 0:
		dur = Constants.tool_dur(id)
	var ms := Constants.max_stack(id)
	if ms > 1:
		for i in range(from, to):
			var s: Vector3i = slots[i]
			if s.x == id and s.y < ms:
				var m := mini(n, ms - s.y)
				slots[i] = Vector3i(id, s.y + m, s.z)
				n -= m
				if n <= 0:
					return 0
	for i in range(from, to):
		if is_empty(slots[i]):
			var m2 := mini(n, ms)
			slots[i] = Vector3i(id, m2, dur)
			n -= m2
			if n <= 0:
				return 0
	return n


static func can_add(slots: Array, id: int, n: int) -> bool:
	return add(slots.duplicate(), id, n) == 0


static func take(slots: Array, id: int, n: int) -> bool:
	## Removes n items spread over slots (fails without changes if not enough).
	if count(slots, id) < n:
		return false
	for i in range(slots.size() - 1, -1, -1):          # empty from the back so the hotbar stays stocked
		var s: Vector3i = slots[i]
		if s.x == id and s.y > 0:
			var m := mini(n, s.y)
			slots[i] = Vector3i(id, s.y - m, s.z) if s.y - m > 0 else EMPTY
			n -= m
			if n <= 0:
				break
	return true


static func can_stack(a: Vector3i, b: Vector3i) -> bool:
	return a.x == b.x and Constants.max_stack(a.x) > 1


static func click(slots: Array, idx: int, cursor: Vector3i, button: int, accepts := Callable(), take_only := false) -> Vector3i:
	## Minecraft-style cursor click. button 1 = left, 2 = right. Mutates slots, returns the new cursor.
	var s: Vector3i = slots[idx]
	var cur_empty := is_empty(cursor)
	var s_empty := is_empty(s)
	if cur_empty:
		if s_empty:
			return cursor
		if button == 1:
			slots[idx] = EMPTY
			return s
		var take_n := (s.y + 1) / 2
		slots[idx] = Vector3i(s.x, s.y - take_n, s.z) if s.y - take_n > 0 else EMPTY
		return Vector3i(s.x, take_n, s.z)
	# cursor holds something
	if take_only:
		if not s_empty and can_stack(cursor, s) and cursor.x == s.x and cursor.y + s.y <= Constants.max_stack(s.x):
			slots[idx] = EMPTY
			return Vector3i(cursor.x, cursor.y + s.y, cursor.z)
		return cursor
	if accepts.is_valid() and not accepts.call(cursor.x):
		return cursor
	if s_empty:
		if button == 1:
			slots[idx] = cursor
			return EMPTY
		slots[idx] = Vector3i(cursor.x, 1, cursor.z)
		return Vector3i(cursor.x, cursor.y - 1, cursor.z) if cursor.y > 1 else EMPTY
	if can_stack(cursor, s):
		var space := Constants.max_stack(s.x) - s.y
		var m := space if button == 1 else mini(1, space)
		m = mini(m, cursor.y)
		if m > 0:
			slots[idx] = Vector3i(s.x, s.y + m, s.z)
			return Vector3i(cursor.x, cursor.y - m, cursor.z) if cursor.y - m > 0 else EMPTY
		return cursor
	slots[idx] = cursor                                  # swap
	return s
