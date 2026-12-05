class_name MapValidation
extends RefCounted
## Result of MapValidator.validate: every problem found, in check order.

var problems: Array[String] = []
## Per home dock (slot order): mean sea distance to its nearest loot sites.
## INF when a dock reaches no loot site; empty if fairness could not be
## computed (no loot sites, or no docks).
var fairness_means: Array[float] = []


var valid: bool:
	get:
		return problems.is_empty()
