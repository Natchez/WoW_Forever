# Forever Execute (v0.1.0)

A button for your execute spell that lights up when the target is low enough to finish off. Type `/fexec` in game.

| Class | Spell | Lights up at |
|---|---|---|
| Priest | Shadow Word: Death | 20% target health or less (the Early Demise talent adds crit there) |
| Warrior | Execute | 20% or less |
| Paladin | Hammer of Wrath | 20% or less |

## What changed in 0.1.0 (first release)
- New addon. Untested in game at release. If something is off, run `/fexec debug` and say what it prints.

## Install
1. Exit WoW.
2. Put the `ForeverExecute` folder in your `Interface\AddOns\` folder, so you end up with `AddOns\ForeverExecute\ForeverExecute.toc`.
3. Log in on a character that knows one of the spells above.

## Using it
- The icon shows up when you target an enemy. It shows the spell's cooldown, and under it the target's health bar has a gold mark at 20%.
- At or below the mark, with the spell ready, the icon glows, the spell's name shows above it, the bar turns red and a raid-warning sound plays once for that target.
- **Click the icon** to cast the spell.
- In combat, with no target, the icon fades instead of hiding (Blizzard doesn't let addons hide a spell button in combat).

If Forever hides the target's exact health in combat, the bar still fills. It turns red past the mark, and the glow follows, when the game offers the colour tools for it. Execute and Hammer of Wrath can always tell, because the game only allows them in range. `/fexec debug` says which of these your client has.

## Commands
- `/fexec move` then drag the icon; `/fexec lock` when done
- `/fexec scale 1.3` size (0.5 to 2.5), `/fexec reset` back to the middle
- `/fexec sound` sound on or off
- `/fexec debug` the spell it found, whether health is readable, and any errors
