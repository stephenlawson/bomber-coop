# Issues and roadmap

## Most likely to sink the project

1. **Boredom.** Most real crew jobs are waiting. Every role needs something worthwhile to do in every phase.
2. **Not enough players.** Getting 10 friends online never happens. Design for 4, and make AI crew good enough for 2.
3. **Multiplayer added late.** It cannot be bolted on. Build it in from day one.
4. **Too much scope.** One plane, one map, one mission, until that is truly fun.
5. **A direct rival.** See [competition](competition.md). The game needs its own identity.

## Gameplay questions

- **Someone dies 10 minutes in.** Watching for 20 minutes is awful. Suggestion: players get wounded, crewmates can treat them, and a lost player takes over an AI crew member. *Built so far: they can be saved for about a minute. After that they watch the others, or the plane from outside. Taking over an AI crew member instead is still open.*
- **The pilot dies.** Anyone can take the controls, badly. This could be the best moment in the game.
- **Someone disconnects.** AI takes the seat at once, and they can rejoin it.
- **The host disconnects.** The mission ends in version one. Save progress so the crew can restart.
- **Swapping seats.** Allow it, but walking there takes time and leaves a gun empty.
- **Everyone uses Discord.** Then in-game voice effects such as a damaged intercom do nothing. Make split information the core mechanic, since that works on any voice chat.
- **No microphone.** Needs quick callouts: "fighter, two o'clock high".
- **Learning.** Each role needs its own short solo tutorial.
- **Difficulty.** Must scale with the number of human players.
- **Replay value.** Vary weather, routes, faults and attacks. A 10-mission tour with the same plane and crew gives people a reason to return.
- **Strangers.** One bad pilot ruins it for all. Start with friends only.
- **Motion sickness.** Small windows and a banking plane are a bad mix. The settings have the field of view and how much the view shakes.
- **Accessibility.** Subtitles for callouts, color-blind safe gauges, remappable keys.

## Subject matter

- Bombing killed huge numbers of civilians. Choose military and industrial targets, and set a respectful tone.
- The high mission is about the most civilian target of all. It names no city, gives no points, and its report says what the bomb did. Think about it again before showing the game to a wider public.
- Nazi symbols are legally restricted in some countries, Germany in particular. Use the plain Balkenkreuz cross and skip swastikas.
- Real aircraft maker names and logos can be trademarked. Avoid them in the title and marketing, and look into it properly before promoting the game widely.
- "Bomber Crew" is already a game. Search any name before committing.

## Costs

| Item | Cost |
|---|---|
| Godot, Blender, add-ons, free assets | $0 |
| GitHub repo with 10 GiB of large-file storage | $0 |
| Sharing builds through GitHub Releases | $0 |
| Player hosting | $0 |
| Steam release (not planned) | $100 once per game |

## Roadmap

Each step has a test. If it fails, fix it or rethink before moving on.

**Step 0. Play the rival.** One evening of The Brave Few with friends. Take notes.

**Step 1. Prove the tech.** A box plane. Two players join, one flies, one walks around inside, over a long distance, with fake lag.
*Pass: no jitter, falling or stutter after 30 km.*

**Built, and passing its automatic tests (28 December 2026).** Three copies of the game on one PC flew over 40 km each with 100 to 140 ms of delay and 5% of messages lost. Still to do: a real flight with friends over the internet.

**Step 2. Prove the fun.** Art can improve alongside, but this does not wait for it. Pilot, navigator and bombardier only. No enemies. Find a target in cloud and hit it, using split information.
*Pass: it is tense, people are really talking to each other, and they ask for another go.*

**First mission built (28 December 2026), not yet played by a real crew.** Take off, find an engine works 21 miles away, bomb it, fly home, land, read the report. Only the navigator sees the plane's position, and only the bombardier can steer from the sight. Test pilots without a human finish it in about 17 minutes. Left out on purpose: wind and flaps. The target is in clear air under the clouds, so finding it is still easier than this step asks for.

**Step 3. Add danger.** Guns, simple fighters, flak, damage with a location, engineer role.
*Pass: a 30-minute mission where nobody was bored for more than a minute or two.*

**Partly built (28 December 2026), ahead of step 2.** Guns, Zeros that attack in waves, flak over the target, damage to engines, wings, tail and fuel tanks that adds up, and an engineer who slows it down. A plane can now be lost to it. Crew can be wounded, treated by each other, pass out and die. Everyone has a pistol, which can also hit their own crew and plane. Fires break out on board, and somebody has to leave their post to put them out. Engines can burn too, until the engineer uses one of three extinguishers. Missing: losing the bomber (two engines always survive). How hard the fights and the flak are was tuned with bots only, so expect to change it after playing with people.

**Step 4. Fill the seats.** AI crew, seat swapping, rejoining.
*Pass: two people can finish a mission.*

**Built (29 December 2026), not yet played by people.** An AI crew fills every seat without a player, treats wounds, takes over empty posts and hands over any seat. It can fly the whole mission by itself. Swapping from the crew list is instant, wherever you are, which is kinder than the walk suggested above. Rejoining works like joining: the friend picks any seat again.

**Step 5. Make it look good.** Real interior, realistic materials and lighting, sound, weather.

**Step 6. Tour mode, tutorials, wider testing.** Then put a public build on the Releases page.

Step 2 matters most. If finding and bombing a target is not fun with grey boxes, better graphics will not save it.

## Decisions still open

1. Where do missions take place? The B-29 flew against Japan, so the ground, targets and enemy fighters should change to match.
2. Should the game itself be open source, and under which license?

**Decided:**

- The repo is public, and anyone can download the game from its Releases page. Not for sale, and Steam is not a goal.
- The host picks a B-29 or a B-17. Both fly the same mission.
- Serious tone.
- Grounded, realistic look, roughly PS3 to PS4 era. Polish comes late.

## Sources

- [Steam Direct fee](https://partner.steamgames.com/doc/gettingstarted/appfee)
- [GitHub large-file storage limits](https://docs.github.com/en/billing/concepts/product-billing/git-lfs)
