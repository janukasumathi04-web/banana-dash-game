# Banana Zombie Dash — visual redesign

The updated art direction is a colourful runner set in a moonlit jungle ruin. Deep teal and forest green shape the environment, banana yellow highlights the hero and calls to action, and warm orange accents mark rewards and hazards. The tone is spooky-playful rather than frightening.

## Godot changes

- `assets/backgrounds/jungle_night.svg` supplies the illustrated jungle, moon, temple, jungle foliage, fireflies, mushrooms and ground path.
- `scripts/sprites.gd` redraws the banana runner with a red bandana, explorer strap, sneakers, expressive eyes and a running pose. Zombies use varied skin/clothing palettes, ragged clothes, reaching arms and glowing eyes.
- `scripts/game_view.gd` places the scenery behind the existing runner physics and updates the gameplay HUD.
- `scripts/brand_art.gd` animates the runner, zombies and banana token on the authentication panel.
- `scripts/main.gd` applies the jungle artwork to login/registration and refreshes the lobby hero panel.
- `scripts/ui.gd` centralises the forest/banana colour palette.

The gameplay, puzzle flow, session handling, authentication and leaderboard logic are intended to remain unchanged apart from the larger character collision silhouettes.

## Validation

The updated source should be imported and play-tested in Godot 4.7.2 Standard before merging to `main`. A Godot editor is not available in this automation environment, so this branch is not marked as runtime-tested.
