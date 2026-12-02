extends GdUnitTestSuite
## Run 25 lead (the Run 24 critic: "every room shows its name twice at once", the top bar + the centre card): in BEGIN's chain the top bar's
## name waits while the room card is on screen; it comes back after the card. TRIALS (no card) is unchanged.

var _layer: Node = null


func after_test() -> void:
	Trials.active = false
	Trials.chain = false
	Chain.active = false
	if is_instance_valid(_layer):
		_layer.queue_free()
	ChainRoomCard.current = null


func test_the_bar_waits_while_the_card_shows_the_name() -> void:
	Trials.active = true
	Trials.chain = true
	Chain.active = true
	var root: Node = Node.new()
	get_tree().root.add_child(root)
	_layer = root
	var c: ChainRoomCard = ChainRoomCard.show_on(root, "THE YARD")
	await get_tree().physics_frame
	assert_bool(ChainRoomCard.up()).is_true()
	assert_str(Trials.hint_text("THE YARD", 1, 5, false)).override_failure_message("the name is on the card: the bar waits").is_equal("")
	assert_str(Trials.hint_text("THE YARD", 5, 5, true)).contains("THE WAY ON IS OPEN")
	c.f = c.total_f() + 1
	assert_bool(ChainRoomCard.up()).is_false()
	assert_str(Trials.hint_text("THE YARD", 1, 5, false)).is_equal("THE YARD")
