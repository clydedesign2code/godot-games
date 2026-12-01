extends Node2D
var count := 0
var pushes := 0
func check(ok: bool, what: String) -> void:
    if not ok:
        push_error("FAIL " + what)
        get_tree().quit(1)
    assert(ok, what)
    count += 1
    print("  ok ", what)
func _ready() -> void: call_deferred("run")
func frames(n: int) -> void:
    for i in range(n): await get_tree().physics_frame
func run() -> void:
    var p := PartyPawn.new()
    p.slot = 4
    add_child(p)
    p.reset_at(Vector2(40,80), 0)
    var q := PartyPawn.new()
    q.slot = 3
    add_child(q)
    q.reset_at(Vector2(50,80), 1)
    check(p.hp == 3 and q.hp == 10, "team health")
    p.invulnerable = 0
    check(p.hurt(1,Vector2(30,80)), "hit accepted")
    check(not p.hurt(1,Vector2(30,80)), "hit grace")
    p.invulnerable = 0
    p.hurt(2,Vector2(30,80))
    check(p.is_ghost and p.ghost_left == 10, "death becomes immediately playable spirit")
    check(p.collision_layer == 0 and p.collision_mask == 2, "ghost collision mask")
    var prop := PartyProp.new()
    prop.kind = "coffin"
    prop.position = p.position
    add_child(prop)
    check(prop.begin_possession(p), "possession acquired")
    check(p.possessed == prop and prop.possessor == p, "ownership bilateral")
    q.become_ghost()
    check(not prop.begin_possession(q), "exclusive ownership")
    var before := p.position
    p.tick(1.0/60.0, Vector2.RIGHT)
    check(p.facing == Vector2.RIGHT and p.position == before, "possession aims without moving")
    prop.shoved.connect(func(_prop, _dir): pushes += 1)
    check(prop.start_shove(Vector2.LEFT), "starts winding")
    prop.tick(0.2)
    check(pushes == 0 and prop.possessor == p, "telegraph before push")
    prop.tick(0.3)
    check(pushes == 1 and prop.possessor == null and p.possessed == null, "push releases ownership")
    check(prop.last_shover == p and prop.cooldown > 0, "attribution and cooldown")
    check(not prop.begin_possession(q), "global cooldown blocks immediate re-possession")
    prop.push_velocity = Vector2.ZERO
    prop.cooldown = 0
    q.position = prop.position
    check(prop.begin_possession(q), "next owner after cooldown")
    prop.tick(4.1)
    check(prop.possessor == null and q.possessed == null, "possession expires")
    prop.cooldown = 0
    p.position = prop.position
    prop.begin_possession(p)
    p.reset_at(Vector2(90,90), 0)
    check(prop.possessor == null and p.possessed == null, "respawn releases ownership")
    prop.carrier = p
    check(p.carried_prop == prop and prop in p.get_collision_exceptions() and p in prop.get_collision_exceptions(), "carry bookkeeping and bilateral collision exclusion")
    p.become_ghost()
    check(prop.carrier == null and p.carried_prop == null and not prop in p.get_collision_exceptions() and not p in prop.get_collision_exceptions(), "death drops held item and removes both exclusions")
    prop.cooldown = 0
    p.position = prop.position
    prop.begin_possession(p)
    prop.delivered = true
    check(prop.possessor == null and p.possessed == null and prop.collision_layer == 0, "delivery clears ownership/collision")
    check(not prop.begin_possession(p), "delivered prop cannot be stolen")
    prop.delivered = false
    prop.cooldown = 0
    prop.position = Vector2(90,80)
    p.position = prop.position
    check(prop.begin_possession(p), "acquire before owner removal")
    p.queue_free()
    await frames(2)
    check(prop.possessor == null, "owner removal releases prop")
    var wall := StaticBody2D.new()
    wall.collision_layer = 2
    wall.collision_mask = 0
    wall.position = Vector2(130,80)
    var wall_shape := CollisionShape2D.new()
    var box := RectangleShape2D.new()
    box.size = Vector2(4,40)
    wall_shape.shape = box
    wall.add_child(wall_shape)
    add_child(wall)
    await frames(2)
    prop.cooldown = 0
    q.position = prop.position
    prop.begin_possession(q)
    prop.start_shove(Vector2.RIGHT)
    for i in range(70):
        prop.tick(1.0/60.0)
        await frames(1)
    check(prop.position.x < 128 and prop.position.x > 100, "shove moves but cannot tunnel through wall")
    check(pushes == 2, "one shove event per completed windup")
    q.queue_free();prop.queue_free();wall.queue_free()
    await frames(2)
    print("PASS couch-town party-entities (",count," checks)")
    get_tree().quit()
