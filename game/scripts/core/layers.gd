class_name Layers
extends RefCounted
## Physics layer bits and shared helpers.
const WORLD := 1
const VEHICLE := 2
const PLAYER := 4
const PED := 8
const PROP := 16
const DEBRIS := 32
const TRIGGER := 64
const SOLID := WORLD | VEHICLE | PROP
