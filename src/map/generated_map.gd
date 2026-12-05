class_name GeneratedMap
extends RefCounted
## A generated map plus how many candidates it took to get a valid one.

var map: SeaMap = null
## 1 means the first candidate (derived from the original seed) was valid.
var attempts: int = 0
