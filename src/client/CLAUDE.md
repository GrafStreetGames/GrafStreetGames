# src/client: what the player sees and hears

- Read simulation attributes; never change gameplay from here. If deleting this folder would change who wins a fight, the code is in the wrong place.
- Effects must be able to undo themselves: a predicted action may be rolled back.
- Pick prompts and layouts from `UserInputService.PreferredInput`, not `TouchEnabled`.
- New audio uses `AudioPlayer`, `AudioEmitter` and `Wire`, not `Sound`.
- Animate joints through `AnimationConstraint`, not `Motor6D`: R15 avatars no longer use it.
- Check UI at phone, tablet and desktop sizes (`rbx-device-simulator-lua` skill).
