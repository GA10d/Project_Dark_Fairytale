# Enemy Design in Intent-Telegraphing / Deterministic Tactics Games (excluding Into the Breach)

Scope: Tactical Breach Wizards (TBW, 2024), Slay the Spire (StS), Wildfrost, Mewgenics (released Feb 2026), Invisible Inc., Hoplite. Fae Tactics, Dicey Dungeons, Monster Train and Duelyst were not covered by any source I could retrieve. They are listed under Gaps.
Source quality: several sources are fan wikis or guide sites; they are flagged inline. Fandom wiki pages (slay-the-spire.fandom, tactical-breach-wizards.fandom) returned HTTP 402 and could not be read directly. TBW enemy facts below come from secondary summaries of that wiki.

---

## Q1. How each game communicates enemy intent, and how much is revealed vs hidden

### Takeaway
There is a spectrum. **Full current-turn intent plus free in-turn undo** (TBW) sits at one end. Next to it is **per-enemy intent icons with exact numbers but a hidden, weighted-random next move** (StS). Then come **countdown timers that are fully visible and manipulable** (Wildfrost) and **learnable patrol and alarm patterns with no action preview** (Invisible Inc.). Mewgenics is closer to classic tactics: turn order, tooltips and some telegraphed attacks, but no ITB-style full preview. Every game reveals the *current* threat and keeps *future* turns at least partly hidden.

### Cited Findings
**Tactical Breach Wizards**
- Enemies use laser sights to show which unit they will shoot this turn — [Barreldrill review, via search summary](https://www.barreldrill.com/tactical-breach-wizards-review/)
- Hovering the End Turn button highlights the order in which enemies will act — [TheGamer beginner tips](https://www.thegamer.com/tactical-breach-wizards-best-beginner-tips/)
- Aim lines are yellow and stop at barriers above waist height. Enemies "can't shoot what they can't see", and the block works both ways — [TheGamer](https://www.thegamer.com/tactical-breach-wizards-best-beginner-tips/)
- There is a "foresight phase". Tracking enemies don't change target once it ends — [TheGamer](https://www.thegamer.com/tactical-breach-wizards-best-beginner-tips/)
- A reviewer describes the turn structure as three phases: action, foresee, enemy turn — [PC Gamer review, via search snippet](https://www.pcgamer.com/games/strategy/tactical-breach-wizards-review)
- Players see each enemy's intent during their turn but do not know what enemies will do the *following* turn — [Overbaked Studio, quoting Turn Based Lovers](https://overbaked.studio/blog/games-like-into-the-breach/)
- Undo: any action can be undone until the player ends the turn, and the game warns before an accidental End Turn — [Shacknews review, via search snippet](https://shacknews.com/article/141015/tactical-breach-wizards-review-score)
- Francis said of the rewind: "This rewinding stuff, it obviously makes the game a bit easier." It was kept as a real feature to encourage experimentation — [PC Gamer preview, via search snippet](https://pcgamer.com/gunpoint-heat-signature-dev-teases-xcom-like-battlemage-strategy-game)
- Design evolution: Francis's early blog said enemy actions would be **fully hidden** until their turn ("all of the surprise will happen on their turn"). The shipped game shows intent, so this changed during development — [pentadact.com, Tom Francis blog, via search snippet](https://www.pentadact.com/?p=9042)
- Francis on information: not understanding how something works "feels really bad" (his critique of XCOM). On ITB's UI: "You can't draw enough onscreen to show everything about how [a move] will work out." He had thought free exploration (undo) would remove the need for telegraph UI, but still needed a preview system — [Game Developer](https://www.gamedeveloper.com/design/tactical-breach-wizards-shows-how-strategy-games-can-tickle-the-funny-bone)
- Origin: Francis wrote a document listing XCOM 2's problems. One fix was flat, simple combat spaces to improve clarity — [PC Gamer interview, via search snippet](https://www.pcgamer.com/tactical-breach-wizards-interview)

**Slay the Spire**
- An icon above each enemy shows its next action: attack (with damage number), block/defend (shield), mixed attack-and-defend (sword plus shield), buff, debuff, and so on — [lilys.ai talk summary, via search snippet](https://lilys.ai/notes/1046045); [LessWrong review](https://www.lesswrong.com/posts/MEimkSwwuRgiPaZaY/review-slay-the-spire)
- The co-founders said revealing enemy intent is what finally made the game come together. The system emerged over hundreds of hours of playtesting with an early audience — [Game Developer, Road to the IGF](https://www.gamedeveloper.com/disciplines/road-to-the-igf-mega-crit-games-i-slay-the-spire-i-) (secondary summary)
- PC Gamer's "Best Design 2019" citation credits the game's transparency about information and enemy intents — [PC Gamer](https://pcgamer.com/best-design-2019-slay-the-spire)
- Hidden: the *next-next* move is chosen by weighted probability with anti-repeat rules (see Q4), so only one turn of intent is revealed — [StS wiki.gg, Gremlin Nob](https://slaythespire.wiki.gg/wiki/Gremlin_Nob)

**Wildfrost**
- Every enemy, companion and leader has a numeric Counter that shows how many turns remain until it triggers. Each turn, counters tick down by 1, **enemies counting down first**. At 0 the card attacks or uses its abilities, then resets to its max — [Wildfrost Wiki, Counter](https://wildfrostwiki.com/Counter)
- Designers: a "dynamic counter system, where each action counts as a turn"; player and enemy attack on a turn timer. It was refined first as a physical card game — [MCV/Develop, When We Made Wildfrost](https://mcvuk.com/business-news/when-we-made-wildfrost/)
- Reviewer: "you'll always know what's coming next, and you'll always have time to prepare a counter to it" — [Prima Games review, via search snippet](https://primagames.com/gaming/wildfrost-review-cold-and-calculating)
- Hidden or extra-timer layer: some cards act by **Reaction** (triggered by events) and bypass the Counter. A Reaction trigger does not reset the Counter — [Wildfrost Wiki](https://wildfrostwiki.com/Counter)

**Invisible Inc.**
- There is no Vek-style preview. Guards are readable through patterns instead: a patrolling guard walks between the same two points, and an investigating guard's destination is shown as a "?" once you watch it — [Overbaked Studio](https://overbaked.studio/blog/games-like-into-the-breach/)
- The alarm rises at the end of each turn, on guard kills and when bodies are found. Twenty alarm sub-levels made it unclear when the next level would bite, so Klei added tooltips that warn what the next level does. At alarm level 3 another patrol enters — [Game Developer, Alarm systems deep dive (James Lantz), via search summary](https://gamedeveloper.com/design/game-design-deep-dive-alarm-systems-in-klei-s-i-invisible-inc-i-)
- Dev intent (forum): the timer is not meant to punish mistakes but to stop players waiting, making time a resource — [Klei forums, via search summary](https://forums.kleientertainment.com/forums/topic/44385-ai-and-game-mechanics-too-simple/)

**Mewgenics**
- Turn order is shown at the top right of the battle screen. Players are advised to use it to pick targets — [Fandomwire tips, via search summary](https://fandomwire.com/best-mewgenics-tips-tricks-for-beginners/)
- The fan wiki gives no dedicated intent-telegraph system. It tells players to read enemy tooltips on turn 1 for behaviour — [mewgenicswiki.org (third-party; reliability uncertain)](https://mewgenicswiki.org/articles/enemy-compendium-elite-buffs-guide)
- A reviewer mentions "each newly telegraphed attack" creating tension, so at least some attacks are telegraphed. The mechanism is not described — [Superjump review, via search snippet](https://www.superjumpmagazine.com/claw-and-order-mewgenics-review/)
- Telegraphed delayed attacks exist on bosses, e.g. Radical Rat "tosses bombs that explode at the end of the round" — [Mewgenics wiki.gg, Boss](https://mewgenics.wiki.gg/wiki/Boss)

**Hoplite**
- Archers and wizards shoot along any straight hex line (6 directions), so the threat zone is implicit in the geometry. Killing a front enemy can open a wizard's line behind it — [Pocket Gamer tips, via search summary](https://www.pocketgamer.com/hoplite/top-9-hoplite-tips-to-help-you-stay-alive-in-the-demonic-depths/)

### Inferences
- TBW shows that **"show current intent + allow undo within the turn"** is a coherent package that is more forgiving than ITB. Our project has **no undo**, so it needs ITB/StS-level clarity: exact targets, damage numbers and action order, all visible before End Turn. Hover-End-Turn-to-see-order is a cheap, proven UI pattern to copy.
- The TBW design history (hidden actions in the plan, visible intent at ship) is evidence that hidden enemy actions do not work in a precise tactics puzzle.
- Wildfrost-style countdowns are a good second telegraph layer for slow, big threats (e.g. a horror charging for 3 turns). They show *when* a threat lands, not only *what* it is.
- Invisible Inc. shows that a global escalation timer (alarm) can create pressure without hiding individual enemy intent. It is useful for "horror" encounters where a looming threat grows each turn. Each threshold must be explained in advance, which was Klei's tooltip fix.

### Gaps
- No direct developer statement found on exactly how TBW's laser sight and "foresee" phase are implemented, or whether Zan's Foresee is separate from base enemy intent. The sources conflict on whether a seer character is required for the preview.
- No primary Mega Crit GDC talk text retrieved. The IGF and lilys.ai summaries are secondary.
- Mewgenics' telegraph UI (whether it shows enemy target tiles before the player acts) is not confirmed by any source retrieved.

---

## Q2. Recurring enemy role archetypes and named examples

### Takeaway
Across these games the same roles recur, and each is defined by one readable rule. Examples: "shoots first unit crossing its line" (TBW Marksman), "gains Strength when you play Skills" (StS Gremlin Nob), "explodes on death or fire" (Mewgenics Boomer). Elites are mostly a base enemy plus one modifier (Mewgenics has 33 elite buffs).

### Cited Findings
**Tactical Breach Wizards** (enemy behaviours from a guide site and fan-wiki summaries)
- **Tracker**: follows a wizard. If it still has line of sight at the end of the player's turn, it shoots — [TBW Fandom wiki Enemies, via search summary](https://tactical-breach-wizards.fandom.com/wiki/Enemies)
- **Marksman / Sniper (overwatch type)**: instantly shoots the first person to cross its line of fire *during the player's turn*. Snipers "prevent you from moving" — [TBW Fandom wiki, via search summary](https://tactical-breach-wizards.fandom.com/wiki/Enemies); [TheGamer](https://www.thegamer.com/tactical-breach-wizards-best-beginner-tips/)
- **Gunmen** can kill you this turn even if you take cover or reposition. **Heavy gunners** and **mana mortars** threaten non-lethal damage; mortars take 2 shots to kill outside custom difficulty. **Grenadiers** and **Warlocks** make large-area attacks you can ignore while you keep moving. **Melee fighters** close distance to threaten next turn — [TheGamer](https://www.thegamer.com/tactical-breach-wizards-best-beginner-tips/)
- **Neutralisers, Shepherds, Speedsters** attack or debuff on their turn (high priority). **Chapel Shepherds** attack *in response to allies being hit* (a reactive protector) — [TheGamer](https://www.thegamer.com/tactical-breach-wizards-best-beginner-tips/)
- **Turrets and grenades** (non-human entities) typically act first. Magically sped-up enemies act after them — [TheGamer](https://www.thegamer.com/tactical-breach-wizards-best-beginner-tips/)
- Heavy gunners often stand near stun barrels or exposed electronics, so the level is set up for environmental counterplay — [TheGamer](https://www.thegamer.com/tactical-breach-wizards-best-beginner-tips/)

**Slay the Spire**
- **Elite "punisher"**: Gremlin Nob, 82–86 HP (85–90 at A8). Bellow (gain 2 Enrage; 3 at A18) always on turn 1. Enrage gives +X Strength each time the player plays a Skill. Then Skull Bash (6 dmg + 2 Vulnerable; 8 at A3+) 33%, or Bull Rush (14 dmg; 16 at A3+) 67%, never Bull Rush 3 times in a row — [StS wiki.gg](https://slaythespire.wiki.gg/wiki/Gremlin_Nob)
- **Charge-up boss**: Hexaghost opens with Activate then Divider. Each subsequent attack lights a flame; at 6 flames it uses Inferno and resets. Fandom lists the cycle Sear, Tackle, Sear, Inflame, Tackle, Sear, Inferno — [Fandom, via search summary](https://slay-the-spire.fandom.com/wiki/File:Hexaghust.png)

**Mewgenics** (all from the third-party mewgenicswiki.org unless noted; reliability uncertain)
- More than 430 enemies across all zones. Tiers are Regular, Champion, Elite and Boss — [mewgenicswiki.org](https://mewgenicswiki.org/articles/enemy-compendium-elite-buffs-guide)
- **Summoner / splitter**: Mangy spawns Maggots when damaged. Amoeba splits on death and regenerates. Dino Nest spawns Raptor Kittens continuously until destroyed. Infested elite spawns a Fly Swarm on death — [mewgenicswiki.org](https://mewgenicswiki.org/articles/enemy-compendium-elite-buffs-guide)
- **Bomber**: Boomers explode on death *or when hit by fire damage* — [mewgenicswiki.org](https://mewgenicswiki.org/articles/enemy-compendium-elite-buffs-guide)
- **Burrower / disruptor**: Death Worms burrow and resurface under cats. Man in the Moon applies a persistent Charm that lasts until the charmed cat takes damage — [mewgenicswiki.org](https://mewgenicswiki.org/articles/enemy-compendium-elite-buffs-guide)
- **Enrager / scaling**: Peashy may attack allies and enrages on a kill. Tumorhead has enrage. Gorger gains strength by eating enemies — [mewgenicswiki.org](https://mewgenicswiki.org/articles/enemy-compendium-elite-buffs-guide)
- **DoT applier**: Scorpion Cat and Rattlesnek inflict Poison — [mewgenicswiki.org](https://mewgenicswiki.org/articles/enemy-compendium-elite-buffs-guide)
- **Terrain maker**: Glass Spitter creates glass tiles that inflict Bleed on movement — [mewgenicswiki.org](https://mewgenicswiki.org/articles/enemy-compendium-elite-buffs-guide)
- **Champion rule**: double HP, Shield and Holy Shield (except very low-HP enemies), +1 damage and +1 movement when the base value is above 0, and a bonus action each round. Summons also spawn as champions — [mewgenicswiki.org](https://mewgenicswiki.org/articles/enemy-compendium-elite-buffs-guide)
- **Elite = champion + 1 of 33 Elite Buffs** (summons inherit the buff). Examples:
  - Twin: spawns a duplicate.
  - Protected: Holy Shield regenerates each turn.
  - Undying: revives at 50% HP with Zombie status.
  - Mirror: reflects projectiles; takes 2 damage itself.
  - Reactive: fires projectiles when damaged.
  - Static: 1 electric damage to adjacent tiles when acting.
  - Flaming / Creepy: immune to fire / Creep and leave hazard tiles.
  - Plow: 3 Trample and moves toward damage sources.
  - Absorbant: drains 1 unused mana from all units at turn end.
  - Resonant: heals and gains +1 all stats when any enemy casts.
  - Shielded: shield 4 (Ch1) to 16 (Ch4), regenerating each turn.
  - Tough: 1 Brace (2 on bosses), −1 damage per hit; bypassed by big single hits or true damage.
  - Spiky: Thorns.
  - Bouncy: knocks back melee attackers.

  [mewgenicswiki.org](https://mewgenicswiki.org/articles/enemy-compendium-elite-buffs-guide)
- AI targeting: enemies generally target low-HP cats in range. AoE enemies position to hit several cats — [mewgenicswiki.org](https://mewgenicswiki.org/articles/enemy-compendium-elite-buffs-guide)

**Hoplite**
- Footmen (melee chasers: backing away forces them to approach). Archers and wizards (line-ranged, the priority threats). Demolitionists (throw bombs) — [Pocket Gamer, via search summary](https://www.pocketgamer.com/hoplite/top-9-hoplite-tips-to-help-you-stay-alive-in-the-demonic-depths/)

### Inferences
- Archetype mapping suggestions for our 8x8 game:
  - Bruiser: Hoplite Footman, TBW melee.
  - Line ranged: Hoplite Archer, TBW Gunman.
  - Overwatch / zone denial: TBW Marksman/Sniper.
  - Reactive protector: TBW Chapel Shepherd.
  - Bomber that chains with fire: Mewgenics Boomer.
  - Spawner with a killable source: Dino Nest.
  - Splitter: Amoeba.
  - Terrain-painter: Glass Spitter, Flaming elite.
  - Global debuffer / aura: Depressing elite.
  - Punisher of a player habit: Gremlin Nob.
- The Mewgenics elite-buff list is a ready-made template for making "Elite = base monster + 1 modifier" content cheaply. Several modifiers are explicitly elemental-terrain (Flaming, Creepy, Static, Sticky), which suits our elemental reaction system.
- The Boomer rule (explodes on death OR on fire damage) is the same "fire meets poison pool explodes" style of interaction the user approved for our elemental grid. Enemies can be built as *walking terrain reactions*.

### Gaps
- No HP or damage numbers retrieved for TBW enemies. The fandom wiki was paywalled (402) to the fetcher.
- Hoplite demolitionist bomb timing and exact enemy HP were not retrieved.
- No source covering Fae Tactics, Dicey Dungeons, Monster Train or Duelyst enemy archetypes.

---

## Q3. Tactical Breach Wizards specifics: overwatch, defenestration, rewind, enemy introduction

### Takeaway
TBW enemy design rests on **line-of-sight lines that both sides can read and exploit**. Overwatch enemies fire on anything entering their zone, so the player pushes enemies into each other's overwatch. Enemies stand next to windows and hazards to invite environmental kills. Within-turn rewind lets the levels be dense, handcrafted puzzles with optional objectives.

### Cited Findings
- Enemies on overwatch fire as soon as *anything* enters their threatened area, so you can push allies in front of them. Enemies confused into attacking each other usually target the nearest unit — [TheGamer](https://www.thegamer.com/tactical-breach-wizards-best-beginner-tips/)
- The player also has overwatch. Zan's overwatch shot can be fed by blasting an enemy into it. The Necromedic can deliberately blow up an ally and revive them, an example of "interlocking" abilities — [Game Developer](https://www.gamedeveloper.com/design/tactical-breach-wizards-shows-how-strategy-games-can-tickle-the-funny-bone)
- Zan's Predictive Shot locks Zan in place until it triggers and prevents his Supportive Fire. It is best used at end of turn or when you can push someone into it — [TheGamer](https://www.thegamer.com/tactical-breach-wizards-best-beginner-tips/)
- Action order matters: Transference can block 2 instances of damage if the first redirected attack knocks out a second attacker — [TheGamer](https://www.thegamer.com/tactical-breach-wizards-best-beginner-tips/)
- Combat leans on knockback and crossfire combos and is compared to ITB. Throwing enemies out of windows (defenestration) is a signature kill — [PC Gamer, via search snippet](https://www.pcgamer.com/uk/defenestrate-druid-mafiosos-as-a-tacticool-witch-in-tactical-breach-wizards/)
- Levels are handcrafted, not procedural. Optional goals (e.g. win within 2 turns) add challenge. The store page frames it as "more forgiving" than ITB with a higher ceiling on actions per turn — [Overbaked Studio](https://overbaked.studio/blog/games-like-into-the-breach/)
- Francis on emergence: "we do like having enough rules that things can surprise you while still making sense" — [Game Developer](https://www.gamedeveloper.com/design/tactical-breach-wizards-shows-how-strategy-games-can-tickle-the-funny-bone)
- Reviewer view: the design is strong enough that rewind has little effect on actual difficulty; it mainly helps learning — [Shacknews, via search snippet](https://shacknews.com/article/141015/tactical-breach-wizards-review-score)
- Factions named in press include Traffic Warlocks and the Druid mafia — [PC Gamer](https://pcgamer.com/traffic-warlocks-and-the-druid-mafia-are-just-a-few-of-my-problems-in-tactical-breach-wizards)

### Inferences
- **Enemy overwatch that triggers on *any* unit, enemies included,** turns a defensive enemy into a tool for the player. That directly fits our push-is-a-special-effect rule. The cost is low: one rule, one visible zone.
- Placing enemies next to hazards (TBW heavy gunners beside stun barrels, near windows) is level design that "offers" a kill. On an 8x8 board, edge tiles, pits or element pools can play the window's role.
- Because our design has no undo, TBW's density of interlocking reactions should be tuned *down*, or previews made more complete. TBW relies on rewind to let players discover chains safely.

### Gaps
- No source found describing the order in which TBW introduces enemy types per chapter, or TBW enemy HP values.
- No developer statement found on why enemy overwatch triggers on allies (design intent vs incidental).

---

## Q4. Mewgenics specifics: tile and elemental interaction, statuses, bosses

### Takeaway
Mewgenics is a large-roster game (430+ enemies) with heavy tile and status interplay and scripted multi-phase bosses. It is less deterministic than ITB: dodge and crit chance exist, and some bosses use dice. Glaiel calls boss design the hardest part of turn-based combat.

### Cited Findings
- Tiles:
  - Caves: Web tiles immobilise units until they break free with a basic attack.
  - Sewers: Water tiles reduce movement.
  - Ice Age: Ice tiles cause slipping; Freeze skips a turn and drops by 1 stack per turn.

  [mewgenicswiki.org (third-party)](https://mewgenicswiki.org/articles/enemy-compendium-elite-buffs-guide)
- Freezing grass turns it into ice shards that damage anything walking over the tile — [TV Tropes, via search snippet](https://tvtropes.org/pmwiki/pmwiki.php/VideoGame/Mewgenics)
- Tile effects can be hovered for an explanation — [Mobalytics guide, via search snippet](https://mobalytics.gg/gamebase/profile/mobalytics/guides/mewgenics-tips-and-tricks-beginner-guide)
- Status timing:
  - Poison: per-stack damage at the end of the afflicted unit's turn.
  - Bleed: per-stack damage at end of round; does not decay.
  - Burn: damage at the start of the unit's turn, then −1.

  [mewgenicswiki.org (third-party)](https://mewgenicswiki.org/articles/enemy-compendium-elite-buffs-guide)
- Damage-over-time effects (Bleed, Poison, Burn) bypass Dodge — [Switchblade Gaming tier list, via search snippet; claims verification against "Early Access April 2026", which conflicts with Glaiel's interview saying it launched without Early Access, so treat the site as unreliable](https://www.switchbladegaming.com/indie-games/mewgenics/enemy-tier-list/); [Rogueliker interview title](https://rogueliker.com/mewgenics-interview/)
- Anti-stall: at turn 10, Exhaustion starts dealing escalating unblockable damage each turn, and combat regeneration is disabled — [mewgenicswiki.org (third-party)](https://mewgenicswiki.org/articles/enemy-compendium-elite-buffs-guide)
- Bosses — [Mewgenics wiki.gg, Boss](https://mewgenics.wiki.gg/wiki/Boss):
  - Radical Rat: bombs explode at end of round.
  - Queen Hippo: uppercuts adjacent units at the start of its turn; melee deals Chain Knockback.
  - Gambit: 6 special moves tied to a dice roll, with higher rolls more dangerous.
  - Each starting chapter (Alley, Desert, Lab) has 2 random bosses; other chapters have 1.
  - Some bosses are unlocked by repeat clears.
  - Elite bosses get a buff but not doubled HP or a bonus turn — [mewgenicswiki.org](https://mewgenicswiki.org/articles/enemy-compendium-elite-buffs-guide)
- The Coven performs a different action each turn in a set order, i.e. a fixed learnable cycle — [Mewgenics wiki.gg, The Coven, via search summary](https://mewgenics.wiki.gg/wiki/The_Coven)
- Spewer transforms between Creep, Tar and Lava forms based on which pills it consumes — [mewgenicswiki.org, Spewer, via search snippet](https://mewgenicswiki.org/wiki/enemies/spewer)
- Glaiel: boss design is the hardest part; "The threshold for a 'good enough' action fight is a lot lower than the threshold for a 'good enough' turn-based fight." The team learned how to make good bosses late and reworked many earlier ones — [Rogueliker interview](https://rogueliker.com/mewgenics-interview/)

### Inferences
- Spewer's elemental form-swap (its form depends on what it consumes) and the Flaming/Creepy elites (immune to an element and leaving that element's tiles behind) are directly reusable patterns for an elemental-terrain game. A boss whose element changes, and whose terrain trail changes with it, makes the board state the boss's telegraph.
- Mewgenics' turn-10 Exhaustion is a global anti-turtling timer, comparable to Invisible Inc.'s alarm.
- Glaiel's lesson (bosses reworked late) suggests budgeting boss iteration time explicitly. Turn-based bosses are judged harshly.

### Gaps
- No official or developer source on Mewgenics enemy telegraph UI, AI rules, or the exact element-reaction matrix (e.g. whether fire plus poison explodes).
- mewgenicswiki.org's provenance is unknown (possibly an auto-generated fan site). Its numbers should be verified in-game.
- Mechanics for most named bosses (Dybbuk, Spinnerette, The Mother, etc.) were not retrieved.

---

## Q5. Slay the Spire and Wildfrost: intent patterns, counters, boss readability

### Takeaway
StS enemies use **fixed openers + weighted-random moves + anti-repeat rules**, with some bosses on **fixed cycles** (Hexaghost) or **HP-threshold triggers** (Time Eater's Haste). Wildfrost uses **deterministic visible countdowns** that the player can delay (Snow) or accelerate. Both make the *next* threat certain while varying the long run.

### Cited Findings
- Gremlin Nob:
  - Fixed opener (Bellow), then weighted random (33/67), then an anti-repeat cap (Bull Rush ≤2 in a row).
  - At Ascension 18 the pattern becomes a fixed cycle: Bellow, Skull Bash, then repeating Skull Bash / Bull Rush / Bull Rush.
  - Higher difficulty can *reduce* randomness, not only add numbers.

  [StS wiki.gg](https://slaythespire.wiki.gg/wiki/Gremlin_Nob)
- Time Eater (Act 3 boss):
  - 456 HP (480 at A9).
  - Reverberate 7×3 (45%), Head Slam 26 dmg + 1 Draw Reduction (35%), Ripple 20 Block + 1 Vulnerable + 1 Weak (20%).
  - No Reverberate 3 times in a row; no Head Slam or Ripple twice in a row.
  - Haste (cleanse all debuffs, heal to 50%) is used once when it drops below half HP.
  - Time Warp: after the player plays a certain number of cards, the player's turn ends and Time Eater gains Strength.

  [StS wiki.gg, Time Eater](https://slaythespire.wiki.gg/wiki/Time_Eater)
- Hexaghost: a charge-meter boss. Flames accumulate visibly toward a known big attack (Inferno at 6 flames) — [Fandom, via search summary](https://slay-the-spire.fandom.com/wiki/File:Hexaghust.png)
- Third-party design advice (not Mega Crit): each enemy pattern should allow more than one reasonable response, and new players should be tested on whether they can predict the next action — [Seeles blog, via search snippet](https://www.seeles.ai/resources/blogs/how-to-add-an-encounter-system-with-visible-enemy-intentions-to-your-roguelike-deckbuilder-with-ai)
- Wildfrost counters:
  - Enemies count down before allies.
  - Snow freezes a counter, and wears off only after a countdown passes while Snowed.
  - Changing max Counter shifts the current Counter by the same amount (minimum 1).
  - Forced triggers (Sun Rod) fire immediately and then reset; e.g. Foxee at Counter 2, hit by Sun Rod, attacks, resets to 3, then ticks to 2.
  - Simultaneous zeros resolve in normal turn order.

  [Wildfrost Wiki](https://wildfrostwiki.com/Counter)
- Wildfrost design priorities were "simplicity and consistency": base rules all card interactions follow, and consistent terminology (e.g. defining what counts as a "hit"). Adding an enemy is mostly writing its text box. The devs admitted early difficulty was too steep — [MCV/Develop](https://mcvuk.com/business-news/when-we-made-wildfrost/)

### Inferences
- For a no-undo grid game, the StS lesson is: **reveal 1 turn exactly; allow controlled variety beyond that via anti-repeat-constrained randomness or fixed cycles.** The A18 Nob shows that deterministic cycles are the "expert" version, which suits a game marketed as deterministic.
- Wildfrost's Counter maps well to monster *skills* in our design (the user wants 1 passive + 1 basic + 2 skills per monster, with the skill resource undecided). A visible cooldown or charge counter per skill would be a natural resource that is also an intent telegraph. Elemental control (freeze adds +1 to the counter, like Snow) then becomes counterplay.
- Hexaghost and Time Eater show the two classic boss "clocks": a visible charge meter toward a known nuke, and a reactive punisher of a player behaviour (card count) with an HP-threshold one-shot event.

### Gaps
- The exact Time Warp card count and Strength gain were not stated on the fetched page (commonly cited as 12 cards, unverified here).
- No Wildfrost-specific boss pattern data retrieved (e.g. Frost Guardian / final boss).

---

## Q6. Making enemies predictable yet threatening, and avoiding unfairness

### Takeaway
Common principles: show the current turn's threat exactly; make every rule consistent and explainable (Wildfrost, Francis); give each enemy one readable defining rule; create pressure through clocks rather than hidden information (alarm, Exhaustion, counters); let threats be turned against enemies (overwatch, confusion, push into hazards).

### Cited Findings
- Francis: not understanding how something works "feels really bad". He also notes you can't draw everything on screen, so rules must be simple enough to infer — [Game Developer](https://www.gamedeveloper.com/design/tactical-breach-wizards-shows-how-strategy-games-can-tickle-the-funny-bone)
- Flat, simple combat spaces were chosen for clarity (an XCOM 2 critique) — [PC Gamer interview, via search snippet](https://www.pcgamer.com/tactical-breach-wizards-interview)
- Wildfrost: simplicity, consistency, and fixed base rules for all interactions. A skip-turn button was rejected as UI clutter — [MCV/Develop](https://mcvuk.com/business-news/when-we-made-wildfrost/)
- Invisible Inc.: the 20 alarm sub-levels were unclear, so tooltips warn about the next level's effect. The alarm exists to stop waiting, not to punish — [Game Developer deep dive, via search summary](https://gamedeveloper.com/design/game-design-deep-dive-alarm-systems-in-klei-s-i-invisible-inc-i-); [Klei forums](https://forums.kleientertainment.com/forums/topic/44385-ai-and-game-mechanics-too-simple/)
- TheGamer's TBW threat triage shows players naturally sort enemies into "will kill me this turn", "non-lethal", "ignorable if I keep moving" and "next-turn threat". Readable enemy *types* enable this triage — [TheGamer](https://www.thegamer.com/tactical-breach-wizards-best-beginner-tips/)
- Mewgenics' Tough elite (−1 damage per hit) explicitly lists its counters (big single hits, % damage, true damage). Every defensive modifier has a known answer — [mewgenicswiki.org](https://mewgenicswiki.org/articles/enemy-compendium-elite-buffs-guide)

### Inferences
- With no undo, unfairness risk comes mainly from (a) chain reactions the player didn't foresee and (b) action-order ambiguity. The fixes are TBW's hover-End-Turn order display and an ITB-style resolution preview of element reactions on tiles.
- Enemy triage categories (lethal now / chip / zone-denial / next-turn) could be shown as intent icon colours.

### Gaps
- No developer postmortem retrieved that discusses specific fairness complaints and fixes for enemies, other than the Invisible Inc. alarm UI.

---

## Q7. Boss design patterns and pacing of new enemy types

### Takeaway
Boss patterns found:
- Charge meter to a nuke (Hexaghost).
- HP-threshold event (Time Eater Haste).
- Behaviour punisher (Time Eater card count, Gremlin Nob Skills).
- Delayed area bombs (Radical Rat).
- Proximity auto-attack (Queen Hippo).
- Fixed action cycle (The Coven).
- Form or element swap (Spewer).
- Dice-tiered moves (Gambit, which is not deterministic).

For pacing: chapters have themed enemy pools with zone-specific tile hazards (Mewgenics), and difficulty is layered via Champion/Elite modifiers on familiar enemies rather than only new enemy types.

### Cited Findings
- Mewgenics zones bundle enemies with signature terrain. Act 1 has Caves/webs and Sewers/water. Act 3 has Ice Age (freeze/ice) and Jurassic (Dino Nest) — [mewgenicswiki.org](https://mewgenicswiki.org/articles/enemy-compendium-elite-buffs-guide)
- Champions appear on hard-path nodes. Elites appear on Hard-difficulty bosses and later-stage hard paths — [mewgenicswiki.org](https://mewgenicswiki.org/articles/enemy-compendium-elite-buffs-guide)
- Mewgenics boss mechanics (Radical Rat, Queen Hippo, Gambit), random 2-boss pools, and unlock-gated bosses — [Mewgenics wiki.gg](https://mewgenics.wiki.gg/wiki/Boss)
- StS boss mechanics: Hexaghost, Time Eater, Gremlin Nob — [StS wiki.gg Time Eater](https://slaythespire.wiki.gg/wiki/Time_Eater); [StS wiki.gg Gremlin Nob](https://slaythespire.wiki.gg/wiki/Gremlin_Nob)
- Glaiel reworked earlier bosses once the team learned what worked — [Rogueliker](https://rogueliker.com/mewgenics-interview/)
- TBW uses handcrafted levels with optional objectives rather than procedural pacing — [Overbaked Studio](https://overbaked.studio/blog/games-like-into-the-breach/)

### Inferences
- For a small-team demo: introduce each archetype alone first, then combine. Make difficulty come from Champion/Elite modifiers on known monsters, which is cheaper than new art. Give each boss one visible clock plus one punish rule.
- Horror-themed enemies could map to the Invisible Inc. / Exhaustion "escalating global threat" pattern. Monster-type enemies could use StS/Wildfrost per-unit intents. This contrast could help differentiate the two factions.

### Gaps
- No source retrieved on TBW's chapter-by-chapter enemy introduction order, or on StS's act-by-act intro rules (e.g. "easy pool" first-3-fights rule; unverified here).
- Fae Tactics, Dicey Dungeons, Monster Train and Duelyst were not researched due to the tool-call budget.
