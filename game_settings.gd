extends Node


var is_cranked_mode: bool = false
var best_score: int = 0
var best_clear_time: float = -1.0    # longest endless: most seconds at sermon 11
var best_escape_time: float = -1.0   # fastest escape: whole run, lower is better
