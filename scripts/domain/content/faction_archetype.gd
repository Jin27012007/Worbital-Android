class_name FactionArchetype
extends ContentDefinition

@export var doctrine_id: StringName = &"doctrine.balanced"
@export var personality_profile_id: StringName = &"personality.neutral"
@export var display_color: Color = Color.WHITE


func expected_namespace() -> String:
	return "faction"
