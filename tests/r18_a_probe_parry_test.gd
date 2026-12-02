extends GdUnitTestSuite
## Run 18 lane A probe: on which press ticks does a parry catch the Gilded Snatch (driven hero, 3 distances)? Prints a table.

func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func test_probe() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	FinaleRoom.skip_beats = true
	FinaleRoom.start_checkpoint = 1
	for dist: float in [140.0, 200.0, 250.0]:
		var ok: Array[int] = []
		for press: int in range(36, 54, 2):
			GameState.reset()
			var room: FinaleRoom = (load("res://rooms/finale/finale.tscn") as PackedScene).instantiate() as FinaleRoom
			room.name = "World"
			get_tree().root.add_child(room)
			await _wait(3)
			var d: DesireFinale = room.desire
			var h: Hero = room.hero
			h.global_position.x = 560.0
			for i: int in 200:
				await _wait(1)
				if d.state == &"tall":
					break
			d.tall.gap = 9999
			d.tall.blink_in_f = 9999
			d._fx = h.global_position.x + dist
			d._snap()
			await _wait(30)
			var hp0: int = h.hp
			var p0: int = h.combat.parries
			d.tall._start(&"snatch")
			var contact: int = -1
			for t: int in 70:
				await _wait(1)
				if d.tall.t == press:
					Input.action_press(&"parry")
				elif d.tall.t == press + 2:
					Input.action_release(&"parry")
				if contact < 0 and d.tall.strike_touched:
					contact = d.tall.t
			Input.action_release(&"parry")
			if h.combat.parries > p0:
				ok.append(press)
			print("[r18a probe] dist %d press %d: parried %s, hp %d->%d, contact on %d" % [int(dist), press, str(h.combat.parries > p0), hp0, h.hp, contact])
			room.get_parent().remove_child(room)
			room.queue_free()
		print("[r18a probe] dist %d: parry works on press ticks %s" % [int(dist), str(ok)])
	FinaleRoom.skip_beats = false
	HeroHud.enabled = true
	F2Tunables.end_test()
