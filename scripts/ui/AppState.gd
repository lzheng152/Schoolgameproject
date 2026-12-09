extends Node

## Shared application state bridging TitleScreen and Main scenes.

var active_session: RefCounted = null
var pending_seed_text: String = ""
