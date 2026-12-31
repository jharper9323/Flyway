class_name PerchPoint
extends Node3D

## A spot the bird can snap to when the player presses E nearby.
##
## The node's origin sits on the perch surface; BirdPlayer places its own body
## origin one collider radius above this point. Perch points are created by
## WoodBuffaloVista and registered in the "perch_points" group.

## Short name shown in the "[E] Perch: ..." prompt.
@export var display_name: String = "Perch"
## How close the bird must be for the prompt and the E snap, in metres.
@export var prompt_radius: float = 18.0
## Extra stamina regeneration multiplier while resting on this perch.
@export var stamina_regen_multiplier: float = 2.6
