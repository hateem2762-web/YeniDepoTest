# Welcome to the Advanced-Movement-System-Godot V1

The Project is made using [Godot](https://github.com/godotengine/godot) 4

you can get Godot 4.3 Stable here : https://godotengine.org/

### Watch this video for preview :

[![Watch the video](https://img.youtube.com/vi/TiIriuw9s9U/hqdefault.jpg)](https://youtu.be/TiIriuw9s9U)

# This project is a template for creating advanced Third/First Person movement in [GODOT](https://github.com/godotengine/godot)
You may use it in any other camera type like RTS, but you will need to tweak it yourself.

## (adding to existing project)
1- copy the files to your Godot project 

2- Add the following Input Maps to your project

```
[input]

forward
back
left
right
jump
sprint
aim
crouch
interaction
switch_camera_view
ragdoll
flashlight
EnableSDFGI
exit
fire
pause
```

3- autoload the "Global.gd" GDscript, you can find it in "res://addons/AMSG/Global.gd"


# Importing characters and animations from mixamo to Godot 4
https://youtu.be/59vKbXKuaNI

# Animation Retargeting in Godot 4 tutroial :
https://godotengine.org/article/animation-retargeting-in-godot-4-0 .

# For how to fix the armature wrong bones orientation and create a control rig for mixamo character in blender to animate the character :
https://youtu.be/zfaskQ2BK1s .

# Guide for combining animations from mixamo
https://youtu.be/3NrsSdEUSWI .

# Guide for importing animations from blender (If you don't have a ready game rig (Control Rig only)
https://youtu.be/qwz9aPdVoFg .

# if you don't know what does this (game rig,control rig) mean, then this will help 
https://youtube.com/playlist?list=PLdcL5aF8ZcJvCyqWeCBYVGKbQgrQngen3) .


## How to Move (Key Bindings) :

(W,A,S,D) Move In The Four Directions

(Shift) Run

(Shift) Sprint (Press Shift Again before the character returns to walking (0.4 second))

(C) Long Press : Switch First/Third Person View

(C) One Press : Switch Camera Angle (Right Shoulder,Left Shoulder,Head(Center) )

(P) Pause : Toggles a lock on player movement, and shows a message on-screen

(Space) Jump

(CTRL) Crouch/UnCrouch



(F) Interaction

(L) Flashlight

(G) To toggle High graphics : SDFGI (Global illumination),SSIL, SSAO,SSR,Glow

---

# Zombi İstilası / Zombie Survival Mode

The main scene (`MovementTestMap.tscn`) is now a playable zombie survival wave shooter built on the AMSG movement system. Launch the project in Godot 4.7 and you are dropped straight into the arena (no test menu).

## What was added (`ZombieGame/`)
- **Zombies (`Zombie.tscn`, `Zombie.gd`)**: shamblers, runners and brutes with procedural shambling animation, sight/whisker obstacle sensing, gunshot hearing, melee claw attacks, stagger reactions and separate **head / body hitboxes**.
- **Realistic gunplay (`WeaponComponent.gd`)**: hitscan ballistics with spread, damage falloff, per-weapon headshot multipliers, tracers, muzzle flashes, ejected brass casings, bullet impacts, blood spray + blood splatter marks, and recoil. Gunshots attract nearby zombies.
- **Three weapons**: `[1]` M9 Pistol, `[2]` M870 Shotgun (8 pellets), `[3]` M4 Carbine (full auto).
- **Ragdoll deaths (`ZombieCorpse.tscn`)**: killed zombies collapse into rigid-body parts with ballistic impulse (headshots snap the head back).
- **Waves & HUD (`ZombieDirector.gd`, `ZombieHUD.tscn`)**: escalating waves, intermissions, health/ammo/wave/kill display, dynamic crosshair, hitmarkers, damage vignette, game over screen.
- **Procedural audio (`SoundLib.gd`)** and **effects (`ZombieFX.gd`)** autoloads: synthesized gunshots, reload clicks, flesh/headshot impacts, zombie growls and horror ambience — no external assets needed.

## Zombie mode controls
| Key | Action |
| --- | --- |
| `W A S D` | Move |
| `Shift` | Run / Sprint |
| `Mouse` | Look |
| `Left Click` | Fire |
| `Right Click` | Aim down sights |
| `R` | Reload |
| `1 / 2 / 3` | Switch weapon (Pistol / Shotgun / Rifle) |
| `F` | Interact (light switch) |
| `L` | Flashlight |
| `C` | Camera angle / first-third person |
| `F1 / F2` | Toggle 3D / 2D debug draw |
| `R` (on death) | Restart |

## Mobil idarəetmə / Mobile touch controls
Mobile cihazlarda (və ya toxunma ekranlı kompüterdə) `MobileControls` avtoload-u avtomatik aktivləşir: sol tərəfdə virtual joystick, sağ tərəfdə baxış sahəsi, aşağıda `ATƏŞ`, `NİŞAN`, `DOLDUR`, `1/2/3` silah düymələri, yuxarıda isə `QAÇ`, `İŞIQ`, `KAM`, `DAYAN` düymələri görünür. Öləndə mobil düymələr gizlənir və "YENİDƏN BAŞLA" düyməsi toxunma ilə basıla bilir. Kompüterdə sınaq üçün `mobile_controls.gd`-də `force_show = true` edin (`addons/AMSG/UI/MobileControls/README.md`-yə baxın).
