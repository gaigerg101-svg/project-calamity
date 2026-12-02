# MIT License. Adapted from Maaack's Godot-Menus-Template (https://github.com/Maaack/Godot-Menus-Template),
# addons/maaacks_menus_template/base/nodes/config/player_config.gd at commit 8f80355 (v1.7.2).
# Copyright (c) 2022-present Marek Belski.
# Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated
# documentation files (the "Software"), to deal in the Software without restriction, including without limitation the
# rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit
# persons to whom the Software is furnished to do so, subject to the following conditions: The above copyright notice
# and this permission notice shall be included in all copies or substantial portions of the Software.
# THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE
# WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR
# COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR
# OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
#
# Changes for Calamity Demo 3 (Day 01): static types everywhere; one store per file (the player settings
# user://settings.cfg and the playtest values user://playtest.cfg stay apart) instead of one static file;
# `persist` = false keeps the store in memory only (tests and tapes never read or write GG's saved values).
class_name ConfigStore
extends RefCounted
## Interface for a single configuration file through [ConfigFile].

var path: String = ""
var persist: bool = true
var config_file: ConfigFile = null


func _init(p: String = "", save_to_disk: bool = true) -> void:
	path = p
	persist = save_to_disk


func _save_config_file() -> void:
	if not persist or path == "":
		return
	var save_error: int = config_file.save(path)
	if save_error:
		push_error("save config file failed with error %d" % save_error)


func load_config_file() -> void:
	if config_file != null:
		return
	config_file = ConfigFile.new()
	if not persist or path == "":
		return
	var load_error: int = config_file.load(path)
	if load_error:
		config_file = ConfigFile.new()  # a missing or broken file starts empty (written on the first change)


func set_config(section: String, key: String, value: Variant) -> void:
	load_config_file()
	config_file.set_value(section, key, value)
	_save_config_file()


func get_config(section: String, key: String, default: Variant = null) -> Variant:
	load_config_file()
	return config_file.get_value(section, key, default)


func has_section(section: String) -> bool:
	load_config_file()
	return config_file.has_section(section)


func has_section_key(section: String, key: String) -> bool:
	load_config_file()
	return config_file.has_section_key(section, key)


func erase_section(section: String) -> void:
	if has_section(section):
		config_file.erase_section(section)
		_save_config_file()


func erase_section_key(section: String, key: String) -> void:
	if has_section_key(section, key):
		config_file.erase_section_key(section, key)
		_save_config_file()


func get_section_keys(section: String) -> PackedStringArray:
	load_config_file()
	if config_file.has_section(section):
		return config_file.get_section_keys(section)
	return PackedStringArray()
