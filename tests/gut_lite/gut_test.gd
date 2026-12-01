class_name GutTest
extends RefCounted
## Sottoinsieme minimo e compatibile dell'API di GUT (Godot Unit Test).
## I test in res://tests/ sono scritti per GUT: se installi il vero GUT
## (addons/gut, dall'Asset Library), CANCELLA la cartella tests/gut_lite
## e lancia i test dal pannello GUT.
## Senza GUT si lanciano da riga di comando con:
##   godot --headless --path . -s res://tests/gut_lite/run_tests.gd

var _failures: Array[String] = []
var _asserts := 0


func before_each() -> void:
	pass


func after_each() -> void:
	pass


func _fail(msg: String, text: String) -> void:
	_failures.append(msg + ("  [" + text + "]" if text != "" else ""))


func assert_true(v: bool, text := "") -> void:
	_asserts += 1
	if not v:
		_fail("atteso true", text)


func assert_false(v: bool, text := "") -> void:
	_asserts += 1
	if v:
		_fail("atteso false", text)


func assert_eq(got: Variant, expected: Variant, text := "") -> void:
	_asserts += 1
	if got != expected:
		_fail("atteso %s, ottenuto %s" % [str(expected), str(got)], text)


func assert_ne(got: Variant, not_expected: Variant, text := "") -> void:
	_asserts += 1
	if got == not_expected:
		_fail("non doveva essere %s" % str(not_expected), text)


func assert_almost_eq(got: float, expected: float, tol: float, text := "") -> void:
	_asserts += 1
	if absf(got - expected) > tol:
		_fail("atteso %f +/- %f, ottenuto %f" % [expected, tol, got], text)


func assert_gt(got: float, than: float, text := "") -> void:
	_asserts += 1
	if not (got > than):
		_fail("atteso > %f, ottenuto %f" % [than, got], text)


func assert_lt(got: float, than: float, text := "") -> void:
	_asserts += 1
	if not (got < than):
		_fail("atteso < %f, ottenuto %f" % [than, got], text)


func assert_between(got: float, lo: float, hi: float, text := "") -> void:
	_asserts += 1
	if got < lo or got > hi:
		_fail("atteso tra %f e %f, ottenuto %f" % [lo, hi, got], text)
