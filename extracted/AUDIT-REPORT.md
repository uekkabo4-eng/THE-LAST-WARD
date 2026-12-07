# Audit report — THE LAST WARD

## Automated checks completed
- ZIP integrity checked after packaging.
- Required Godot project, scene, script, texture, and audio files exist.
- Every `res://` path referenced by the GDScript files resolves to a file.
- WAV files are valid PCM mono, 16-bit, 22050 Hz streams with non-zero samples.
- Project main scene path points to `res://scenes/main.tscn`.
- Landscape Android orientation configured.
- Player controller is explicitly typed with its custom class so calls to flashlight, sprint, and control-lock methods are type-correct.

## Changes in this revision
- Added original procedural wall, floor, and aged-metal textures.
- Improved hospital corridor dressing, props, signs, and lighting.
- Added flashlight and sprint buttons for touch devices; retained left-side move and right-side look gestures.
- Added camera movement bob and timed footsteps.
- Added original ambience, footsteps, monster growl, door, evidence, and victory sounds.
- Improved chase start position and monster chase speed balance.
- Added door opening behavior, victory/defeat overlay, and retry button.
- Changed rendering to GL Compatibility for broader Android device support.
- Added a guarded GitHub Actions extraction workflow.

## Not verified
Godot executable was not available in the build environment. Therefore no actual Godot import/editor parse, gameplay runtime, Android export, APK install, or device test was performed. This package is an improved playable-project candidate, not a verified final release.
