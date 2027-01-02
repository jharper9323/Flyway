class_name FieldGuideEntry
extends Resource

## One row in the Wood Buffalo Field Guide.
##
## An entry is either a Landmark or a Wildlife sighting. Undiscovered entries are
## kept private: the guide shows only their `hint` until the shared discovery
## state in GameState names them. The resource is plain data, so entries can be
## authored as .tres files and loaded by scenes/ui/field_guide.gd without any
## logic living in the data.

## Stable key used for save data, lookup and focus ordering. Also used as the
## fallback discovery key; display names are matched too so existing GameState
## landmarks unlock entries without a migration.
@export var id: StringName

## Display name shown on a discovered card.
@export var title: String

## "Landmark" or "Wildlife". Drives the two-tab filter and the counter.
@export var category: String

## Short italic-style subtitle shown only after discovery.
@export var subtitle: String

## Crisp 2-3 sentence field note shown only after discovery.
@export var description: String

## Shown verbatim while the entry is still locked; never reveal the title or
## subtitle to an undiscovered player.
@export var hint: String

## Optional icon. When null the guide draws a small neutral placeholder so the
## card layout stays identical for every entry.
@export var icon: Texture2D


func is_landmark() -> bool:
	return category == "Landmark"


func is_wildlife() -> bool:
	return category == "Wildlife"