extends SceneTree
## Open loop. Replay the same recorded 10 Hz crystal output on each body.
## BADDLE_FRAMES must point to the park frames.json from scripts.guided_motion.
const DT := 1./60.
const SETTLE := 20  # Let the identical starting pose relax for two seconds.

func _initialize():
	run.call_deferred()

func run():
	var frames = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("BADDLE_FRAMES")))
	var rows := {"baseline":[],"released":[],"wake":[]}
	if frames is Array:
		for frame in frames:
			if frame.full and rows.has(frame.phase):
				rows[frame.phase].append(frame.own)
	for active in [false,true]:
		for phase in rows:
			var room := preload("res://room.gd").new()
			root.add_child(room)
			room.set_process(false)
			room.set_physics_process(false)
			room.life.start("park")
			room.record_history = true
			if rows[phase].is_empty() or not rows[phase].all(room.valid_row) or not room.start_servo(
					{"effort":true,"loads":1,"muscles":active}):
				push_error("Check BADDLE_FRAMES and park drive history")
				quit(1)
				return
			var body := room.robot
			var dist := 0.
			var effort := 0.
			var source := 0.
			var arm_sum := 0.
			var wrist := 0.
			var ticks := 0
			var start := body.base.position
			for step in rows[phase].size()+SETTLE:
				if step>=SETTLE:
					body.intent = rows[phase][step-SETTLE]
				for sub in room.STEPS:
					await physics_frame
					var before := body.base.position
					var q := body.equilibrium()
					if step==SETTLE and sub==0:
						start = before
					var speeds := body.regulate(DT)
					for i in speeds.size():
						room.motors[body.ports[i]] = speeds[i]
					body.begin_tick()
					body.move(room.motors,DT)
					if step<SETTLE:
						continue
					ticks += 1
					var after := body.equilibrium()
					dist += body.base.position.distance_to(before)
					for i in speeds.size():
						effort += pow(body.delivered[i],2.)
						source += pow(body.intent[i],2.)
						if i>=4:
							arm_sum += pow(after[i]-body.rest[i],2.)
							if i%4!=3:
								wrist += pow((after[i]-q[i])*body.arms[0].span[i%4],2.)
			var count: int = body.ports.size()
			print(JSON.stringify({"active":active,"phase":phase,"ticks":ticks,
				"force_rms":sqrt(effort/(count*ticks)),"signal_rms":sqrt(source/(count*ticks)),
				"arm_rms":sqrt(arm_sum/((count-4)*ticks)),"wrist_m_s":sqrt(wrist/(2*ticks))/DT,
				"distance":dist,"displacement":start.distance_to(body.base.position)}))
			room.queue_free()
			await process_frame
	quit()
