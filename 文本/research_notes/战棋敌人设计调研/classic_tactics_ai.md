# Enemy roles and enemy AI in classic and modern turn-based tactics games (XCOM, Fire Emblem, Darkest Dungeon, Gears Tactics, Mario + Rabbids, Divinity OS2, Banner Saga, FFT)

Scope note: 16 tool calls. Strongest primary-ish data came from (1) the FE7 ROM-hacking AI documentation (FEUniverse), which gives an actual target-scoring formula, (2) the official Gears Tactics enemy dev blog, (3) PC Gamer's DOS2 making-of. XCOM AI internals are documented mainly in modding wikis that I could not fetch (Reddit/mirror blocked), so XCOM numbers below are flagged as snippet-level. I found no reliable sources for Banner Saga or Final Fantasy Tactics AI in this pass; see Gaps.

## 1. Enemy role taxonomies: which archetypes exist and what mechanic defines each

### Takeaway
Across these games an enemy role is defined by one mechanic that punishes one specific player habit (Gears Tactics states this explicitly): grunts flank, chargers/bombers punish clustering or ignoring them, snipers punish moving, artillery punishes clustering and hiding behind cover, buffers/healers create a "kill me first" priority, and controllers disable or reposition the player's units. Variants are created by adding one new ability plus more HP per area rather than by inventing new roles.

### Cited Findings
**Gears Tactics (official dev blog; explicit role-per-habit design)**
- Drone = core grunt: Hammerburst at any range, "looks for chances to flank." — [Gears of War dev blog: Enemies](https://www.gearsofwar.com/dev-blog-enemies/)
- Grenadier = tougher Drone that pushes with a Gnasher shotgun; strong close-range opportunity (reaction) attack; taking damage enrages it (harder to kill) but removes that reaction attack. — [Gears dev blog](https://www.gearsofwar.com/dev-blog-enemies/)
- Sniper = long-range Drone; its laser sight locks a unit and fires on any action that unit takes, massive damage, sometimes an instant down. Counter = interrupt with Disabling Shot or grenades. — [Gears dev blog](https://www.gearsofwar.com/dev-blog-enemies/); Prima: a red laser from the Sniper marks the pinned soldier; moving that Gear makes the Sniper fire instantly — [Prima Games Locust guide](https://primagames.com/gaming/gears-tactics-locust-horde-enemy-units-guide)
- Wretch = small, fast pack melee; hits knock units out of cover (exposing them to other enemies); short-range opportunity attack. — [Gears dev blog](https://www.gearsofwar.com/dev-blog-enemies/)
- Kantus = support priest: stays back and "toughens" nearby units for three turns; designers say remove it early. — [Gears dev blog](https://www.gearsofwar.com/dev-blog-enemies/)
- Ticker = suicide bomber: explodes near units for massive area damage; if a shot fails to kill it, it immediately moves toward you, and this can repeat several times in one turn. Kicking it stops its advance. — [Gears dev blog](https://www.gearsofwar.com/dev-blog-enemies/); [Prima](https://primagames.com/gaming/gears-tactics-locust-horde-enemy-units-guide)
- Boomer = artillery/tank: slow, high HP, Boomshot hits over cover for huge damage, explosions reduce your movement for several turns; designed to punish clustering. — [Gears dev blog](https://www.gearsofwar.com/dev-blog-enemies/)
- Theron = elite backline: Torque Bow, long-range lob shots (moderate damage) or direct shots on exposed units (heavy damage). — [Gears dev blog](https://www.gearsofwar.com/dev-blog-enemies/)
- Disciples = death-trigger enemy ("a little worse" than exploding on death); be careful where/when you kill them. Zealots = "one of the deadliest close-range threats." — [Gears dev blog](https://www.gearsofwar.com/dev-blog-enemies/)
- Design intent stated: more enemies per turn than typical squad tactics; encounters combine enemy types; several units punish specific habits: leaving cover (Wretches), staying in close range (Grenadiers, Zealots), clustering (Boomers). — [Gears dev blog](https://www.gearsofwar.com/dev-blog-enemies/)
- Emergence holes = spawner terrain (not a unit): enemies pour out until it is closed with a grenade; a Proximity Mine placed on an unopened hole closes it and kills the emerging enemies. — [PC Gamer tips](https://www.pcgamer.com/gears-tactics-tips); [Prima](https://primagames.com/gaming/gears-tactics-locust-horde-enemy-units-guide)
- Design director Tyler Bielman: "Constraints in a certain degree, in a certain context, absolutely create challenge." — [Vice preview interview](https://www.vice.com/en/article/gears-tactics-preview-interview)

**Mario + Rabbids Kingdom Battle**
- Ziggy = most common grunt: takes cover, attempts to flank, single-shot blaster. — [GameSpot enemy tips](https://Gamespot.com/gallery/mario-rabbids-kingdom-battle-tips-how-to-defeat-ea/2900-1431/) (via search snippet)
- Smasher = heavy melee bruiser, "strongest regular enemy" outside bosses; Garden Smasher base: 150 HP, melee 60 damage, movement 4 cells (2 when exiting pipes); 5 variants, one per world. — [Super Mario Wiki: Smasher](https://www.mariowiki.com/Smasher)
- Scaling rule: when you reach a new world, previously introduced enemy types gain unique abilities, more HP, and new special attacks (e.g., World 3 Smasher gains Vamp — heals itself while damaging). — [Super Mario Wiki: Smasher](https://www.mariowiki.com/Smasher); [GameSpot](https://Gamespot.com/gallery/mario-rabbids-kingdom-battle-tips-how-to-defeat-ea/2900-1431/)

**Darkest Dungeon**
- "Mark" mechanic defines a marker/finisher pairing: enemies like Fungal Artillery (Mark Prey) and Large Carrion Eater (Weaken Prey) apply marks; others (e.g., Webber's Bite: +100% damage to marked heroes) hit marked heroes harder, and "many will prioritize attacking them," though "the exact mechanics of AI targeting are somewhat opaque." — [Darkest Dungeon wiki (Fandom): Mark](https://darkestdungeon.fandom.com/wiki/Mark)
- Rank (position 1–4) defines roles: skills have launch ranks and target ranks (e.g., a skill entry "launch 32, target 123"), so backline enemies can only hit certain ranks and some skills pull/push heroes out of rank. — search snippets from [Nexus mods docs](https://www.nexusmods.com/darkestdungeon/mods/540?tab=docs) and [Wikiwand: Darkest Dungeon](https://wikiwand.com/en/Darkest_Dungeon) (format not fully explained in source)
- Community strategy note: DD "favours quickly killing priority targets in order to deny enemy actions." — [Darkest Dungeon wiki: Mark](https://darkestdungeon.fandom.com/wiki/Mark)

**XCOM / XCOM 2**
- Enemies spawn in "pods" at set points; revealing a pod activates it and the pod moves into cover; triggering several pods can leave the player outnumbered 2–3 to 1. — [Game Developer: A Deep Dive Into XCOM and XCOM 2](https://www.gamedeveloper.com/design/a-deep-dive-into-xcom-and-xcom-2)
- Named controller example: a Sectoid can mind-control a squad member from across the map while in full cover. Elite example: the Chosen grow stronger over the campaign; one Chosen type is immune to overwatch. Bosses are introduced to vary missions once enemy types become repetitive. — [Game Developer deep dive](https://www.gamedeveloper.com/design/a-deep-dive-into-xcom-and-xcom-2)
- Pods are "usually groupings of 3." — [Game Developer: Overwatching – an analysis of XCOM EU](https://www.gamedeveloper.com/design/overwatching-an-analysis-of-x-com-enemy-unknown) (via search snippet)

**Fire Emblem (GBA, FE7 data)** — roles are defined by AI flags as much as by class:
- Healer role: AI1 0x0E heals allies at or below 50% HP; staff use has priority over steal over attack. Thief role: AI1 0x10 opens chests/steals then escapes; AI2 0x05 = thief movement; AI2 0x04 = brigand (village-destroying) AI. Wall-breaker AI2 0x1B. — [FEUniverse: FE7 Official AI Documentation Thread](https://feuniverse.us/t/fe7-the-official-ai-documentation-thread/348)

### Inferences
- A workable role list for an 8x8 telegraphed game, each defined by ONE readable mechanic: Grunt (melee/adjacent hit), Charger (straight-line rush, ITB-style), Artillery (lobbed, ignores blockers, AoE), Sniper/Line (long straight shot), Bomber (suicide AoE, punishes clustering), Buffer/Healer (kill-priority), Controller (push/pull/status), Spawner (terrain object like Gears emergence holes, closeable by blocking), Death-trigger (punishes careless kill location, like Gears Disciples).
- Mario+Rabbids' "same enemy, +1 ability +HP per world" is a cheap way for a small team to extend a roster.
- Gears' Ticker ("moves toward you immediately if not killed") and Sniper ("fires if you act") are reactive mechanics that work against an "announce intent, then act" model only if the trigger condition itself is telegraphed.

### Gaps
- No sources fetched for Banner Saga (e.g., armor/strength split, enemy types) or Final Fantasy Tactics enemy roles.
- XCOM named enemy kits (Muton, Viper pull, Stun Lancer, Codex cloning, Gatekeeper, Andromedon, Sectopod, ADVENT Officer mark) are well known but were not covered by fetched sources; not cited here.
- Mario + Rabbids Supporto/Hunter/Buckaroo/Peek-a-Boo behaviors were not retrieved.

## 2. AI targeting and movement logic (decision rules, scoring), and what makes AI exploitable vs threatening

### Takeaway
The best-documented system, GBA Fire Emblem, is a simple additive score per (weapon, target) option: big bonus for a kill, expected damage, low remaining target HP, no counterattack, plus penalties for counter-damage and danger, with deterministic tie-breakers. Movement is a separate, coarse flag (charge / stay / wait until you enter range / move randomly / flee). XCOM 2 also uses behavior trees with per-tile scoring (cover, flank, exposure). Most AI weaknesses come from "always attack if anything is in range" and "single-target greed."

### Cited Findings
**Fire Emblem 7 (ROM documentation; primary data source for formulas)**
- Decision order: recovery/item checks first, then primary AI (AI1, usually attack/staff/steal), then secondary AI (AI2, usually movement); if both fail the unit does nothing. — [FEUniverse FE7 AI thread](https://feuniverse.us/t/fe7-the-official-ai-documentation-thread/348)
- AI1 action chance: 0x00 = acts 100%; 0x01/0x02 = 80%/50% chance to act else end turn; 0x03–0x05 = same but without moving. 0x0C acts only if target within Movement/2. — [FEUniverse](https://feuniverse.us/t/fe7-the-official-ai-documentation-thread/348)
- AI2 movement: 0x00 move toward opponents (charge); 0x03 do nothing (stationary); 0x06 wait, then switch to charge when a foe enters an expanded range (testing: a zone of the enemy's move×2); 0x09 random move; 0x0C escape; 0x1C move as close as possible when blocked (typical for isolated archers/mages); 0x1F/0x20 wait one turn then switch behavior. — [FEUniverse](https://feuniverse.us/t/fe7-the-official-ai-documentation-thread/348)
- Common presets: 00/00 = aggressive; 00/03 = attack-in-range (doesn't move unless it can attack); 03/03 = stand still. — [FEUniverse](https://feuniverse.us/t/fe7-the-official-ai-documentation-thread/348)
- Target scoring ("TP"), computed for every weapon × target: [0] damage: a lethal hit = 50, else (hit% × damage)/100 capped at 40; [1] 20 − defender's remaining HP (min 0), i.e., prefer low-HP targets; [2] nearby allies bonus up to 10 (3/2/1 for allies at 1/2/3 tiles); [4] + current turn number; [5] +10 if the defender cannot counter, else penalty (defender hit × damage)/100 capped at 40; [6] threat penalty from enemies who could hit this tile, capped at 20; [7] penalty 20 − own remaining HP (wounded AI is more cautious). Weighted by a per-unit TP modification table; most FE6/7/8 enemies use setting 0x00 or 0x08. Ties → lower-inventory weapon, then unit later in deployment list. — [FEUniverse](https://feuniverse.us/t/fe7-the-official-ai-documentation-thread/348)
- Retreat ("recovery mode") thresholds (enter/exit): below 50%/at 100%; below 30%/≥80%; below 10%/≥50%; below 80%/100%; or never. In recovery mode units use vulneraries, seek healers or forts, staying out of player range. — [FEUniverse](https://feuniverse.us/t/fe7-the-official-ai-documentation-thread/348)
- Fan analysis of FE Awakening (author states it is speculation): if any target can be killed, attack it; else attack the target receiving the most expected damage, with expected damage ≈ (Mt + 3·Mt·Crit) × Hit. Flaws: with only one target in range, AI attacks even for 0 damage and a lethal counter; it chooses a near-dead target with low hit chance over guaranteed damage on a healthy one. Awakening has two AI modes: "defensive" (attack if in range) and "blitz" (advance aggressively). — [jchuong: Fire Emblem AI analysis](https://jchuong.github.io/fire-emblem-ai-analysis)
- Fire Emblem Heroes: enemies prioritize the unit they can deal the most damage to (which is why they go for healers over wounded front-liners). — [Altema FEH enemy AI priority](https://altema.jp/fe-heroes/tekiai) (via snippet). A community reverse-engineering doc describes a phased evaluation of position, targeting and unit order, with tile priority as final tiebreaker. — [Verve FEH AI docs](https://vervefeh.github.io/FEH-AI/intro.html) (via snippet)
- Three Houses: enemy targeting re-evaluates during the enemy phase as player units take damage; players see enemies hit someone other than whom they appeared to threaten. — [r/FireEmblemThreeHouses discussion](https://lr.eu.psf.lt/r/FireEmblemThreeHouses/comments/ogr7ei/fire_emblem_three_houses_question_and_discussion/kzqnlle/?context=3) (via snippet). FE Engage lets players view enemy targeting on the map. — [Prima Games](https://primagames.com/tips/how-to-see-enemy-targeting-in-fire-emblem-engage) (title-level only)

**XCOM 2 (modding community; lower confidence)**
- Combat behavior is governed by decision/behavior trees; most enemies use abilities on cooldown whenever possible; the tree sets "a very binary list of priorities." Movement destinations are chosen via a "movement profile" that weights tile attributes. One forum post cites tile weights of +1500 for moving into a target area vs −1000 for an exposed position (context unclear; may be mod-specific). — search snippets from [Nexus forums: R&D AI improvements](https://forums.nexusmods.com/topic/989749-rd-ai-improvements/page/14) and the r/xcom2mods "Comprehensive Guide to the AI.ini" (fetch failed)
- Pods patrol or hold near a point, "stick together and activate together"; a modded Yellow Alert system moves pods toward XCOM's last known position. — search snippets ([Steam workshop discussion](https://steamcommunity.com/workshop/filedetails/discussion/793861140/282992646973104300); [Yellow Alert mod](https://catalogue.smods.ru/archives/48937))

**Darkest Dungeon**
- Marked heroes are favored by many enemies; exact targeting weights are not documented by the wiki. A sister-game wiki (Black Reliquary, a DD mod) mentions skills with "extra chance to target marked" stacking on a baseline marked-target weight — implying weighted random target selection. — [DD wiki: Mark](https://darkestdungeon.fandom.com/wiki/Mark); [Black Reliquary wiki](https://blackreliquary.wiki.gg/wiki/Enemy) (different game; treat as indicative only)
- Quirks can raise a "Random Enemy Target" chance, implying target selection has a random component. — search snippet (source unclear)

**Divinity: Original Sin 2**
- DOS1 enemies were scripted; DOS2's AI "constantly makes calculations to determine the best way to murder the player" (senior combat designer Edouard Imbert). — [PC Gamer: The making of DOS2](https://www.pcgamer.com/the-making-of-divinity-original-sin-2)

### Inferences
- For an ITB-like game, the FE7 score is a ready template. A minimal version: score = 50 if the attack kills, else damage dealt; +10 if the target is the protagonist/objective; −X if the attack would hit an ally; tie-break by a fixed, visible order (e.g., nearest, then lowest HP, then board order). Determinism matters more than smartness because intents are shown before resolution.
- Coarse movement flags (charge / hold / wake-when-in-range / flee at HP%) are cheap to implement and legible; FE's "wake when you enter move×2" is the equivalent of a pod activation radius.
- Classic exploit patterns to avoid or deliberately keep as player tools: "attacks anything in range even if suicidal" (baiting with a tank), single-target greed for kills (baiting with a low-HP decoy), and AI that ignores hazards.

### Gaps
- Could not fetch the XCOM 2 AI.ini guide (Reddit blocked), so XCOM 2 target scoring weights (hit chance, flank bonus, kill bonus) remain unverified.
- No developer-sourced description of Darkest Dungeon's actual targeting weights.
- No source on FFT AI (its well-known quirks, e.g., targeting or self-buff loops, are not cited here).

## 3. Readable vs smart AI; "cheating" vs fair; difficulty changing behaviour vs stats

### Takeaway
Most of these games scale difficulty with stats and enemy counts rather than smarter decisions, and several hide player-favoring fudges. The most praised "smart" AI (DOS2) is valued because it exploits systems the player can also use, so it teaches mechanics. Player resentment centers on unwarned events (ambush spawns), not on the AI being clever.

### Cited Findings
- DOS2 AI "will always know what will happen when it throws a fireball at an oil barrel… the AI started teaching players new mechanics." — [PC Gamer: making of DOS2](https://www.pcgamer.com/the-making-of-divinity-original-sin-2)
- DOS2 team felt DOS1 combat "tipped the balance too far towards chaos" and tuned turns-to-break-armor/stun/kill. — [RPG Codex summary of Gamasutra interview](https://rpgcodex.net/article.php?id=10833)
- XCOM EU: switching difficulty mid-mission from Classic to Impossible immediately gives enemies the higher HP and aim bonuses, but no new pods spawn; e.g., Mechtoids have +4 HP and +10 Aim compared with Easy. — [UFOpaedia: Difficulty (EU2012)](https://new.ufopaedia.org/Difficulty_(EU2012)) (via snippet)
- XCOM EU/EW and XCOM 2 contain hidden player-favoring modifiers ("aim assist"); a fan analysis says XCOM 2 steers inactive pods away from you while you are fighting at least 4 enemies, and aim-assisted shots cap at 95%. — [Giant Bomb blog: XCOM 2 Is (Un)Fair](https://www.giantbomb.com/profile/mirado/blog/xcom-2-is-un-fair/112632/) (snippet only; page returned 403; unverified)
- FE Awakening Lunatic gives enemies extra stats and more units (difficulty = stats + count, not smarter targeting). — [jchuong FE AI analysis](https://jchuong.github.io/fire-emblem-ai-analysis)
- GBA FE uses AI flags with random chance to act (80%/50% presets), i.e., deliberate non-optimal behaviour authored per unit. — [FEUniverse FE7 AI thread](https://feuniverse.us/t/fe7-the-official-ai-documentation-thread/348)

### Inferences
- With announced intents and no undo, "fairness" = (1) every enemy action is visible before the player commits, (2) the AI never uses information the player lacks, (3) difficulty adds HP/units/abilities rather than hidden dice.
- DOS2's lesson applies directly to an elemental-terrain game: let enemy AI use the same element/terrain combos (e.g., ignite poison pools) so the AI demonstrates combos to the player.

### Gaps
- No primary Firaxis statement (GDC talk) on AI design philosophy was retrieved. No source on Gears Tactics or Mario + Rabbids difficulty implementation.

## 4. Numbers: enemy HP vs damage, enemies per encounter, reinforcement pacing

### Takeaway
Concrete numbers retrieved are sparse: XCOM pods are typically 3 enemies and multi-pod activations create 2–3:1 odds; Mario + Rabbids' Smasher has 150 HP / 60 melee damage / 4 move; FE target scoring caps damage at 40 and gives a flat 50 to kills. Reinforcement complaints in FE are about spawns that act immediately with no warning or location cue.

### Cited Findings
- XCOM pods ≈ 3 enemies; triggering several pods can produce 2–3 to 1 odds. Partial cover −25% hit chance; full cover −50%; hunker down −50%. — [Game Developer: Overwatching](https://www.gamedeveloper.com/design/overwatching-an-analysis-of-x-com-enemy-unknown) (snippet); [Game Developer deep dive](https://www.gamedeveloper.com/design/a-deep-dive-into-xcom-and-xcom-2)
- Mario + Rabbids Garden Smasher: 150 HP, 60 melee damage, 4 movement. — [Super Mario Wiki](https://www.mariowiki.com/Smasher)
- Gears Tactics aims for more enemies per turn than typical squad tactics; emergence holes spawn continuously until closed. — [Gears dev blog](https://www.gearsofwar.com/dev-blog-enemies/); [PC Gamer](https://www.pcgamer.com/gears-tactics-tips)
- FE reinforcement complaints: TV Tropes lists reinforcements that spawn at the end of Player Phase (and so act immediately) and are hard to predict as a "scrappy mechanic." — [TV Tropes: Scrappy Mechanic / Fire Emblem](https://www.tvtropes.org/pmwiki/pmwiki.php/ScrappyMechanic/FireEmblem)
- r/fireemblem consensus: ambush spawns are acceptable when warned or from a telegraphed location away from the player; bad when unwarned and/or spawning too close. Awakening warns in all but two main maps, but a warning without timing/location/unit type helps little. Three Houses Ch.5 (Conand Tower) Maddening ambush spawns are a frequently cited bad example. — [r/fireemblem thread on Awakening same-turn reinforcements](https://lr.eu.psf.lt/r/fireemblem/comments/14k1fwr/for_those_who_take_issue_with_awakenings_sameturn/jprdtsk/?context=3); [r/fireemblem 2019 thread](https://redlib.hbubli.cc/r/fireemblem/comments/cclgz4/general_question_thread/f0vq2d8)

### Inferences
- For an 8x8 ITB-like board, reinforcement rules should copy the good-practice consensus: show the spawn tile one turn ahead, allow blocking it (Gears emergence-hole / ITB-style), and never let a fresh spawn act in the turn it appears.
- FE7's scoring caps (kill = 50 > max damage 40) encode "a kill always beats chip damage" — a useful default rule.

### Gaps
- XCOM 2 reinforcement flare (one-turn warning) and exact pod-size/enemy-count per mission were not confirmed by a fetched source (widely known but not cited here).
- No systematic data on player-unit HP vs enemy damage ratios for any of the games.

## 5. Enemy interaction with environment/terrain; enemies that create terrain

### Takeaway
Terrain-aware enemy behaviour ranges from passive (FE units benefit from terrain defense; AI seeks forts to heal) to fully systemic (DOS2 AI computes surface combos like fireball + oil barrel). Several enemies alter terrain or cover: Gears Wretches knock units out of cover, Boomers' blasts slow movement for turns, emergence holes are spawner terrain, FE has wall-breaking AI.

### Cited Findings
- DOS2 AI knows the outcome of environmental combos (fireball on oil barrel) and uses them; this teaches players mechanics. — [PC Gamer: making of DOS2](https://www.pcgamer.com/the-making-of-divinity-original-sin-2)
- FE: terrain raises avoid and defense; AI holding strong terrain forces costly attacks. FE7 retreating AI seeks forts/healers out of player range; AI2 0x1B breaks walls. — [jchuong](https://jchuong.github.io/fire-emblem-ai-analysis); [FEUniverse](https://feuniverse.us/t/fe7-the-official-ai-documentation-thread/348)
- Gears: Wretch melee knocks units out of cover; Boomer explosions reduce movement for several turns; Boomshot hits over cover; emergence holes spawn enemies until closed and can be pre-mined. — [Gears dev blog](https://www.gearsofwar.com/dev-blog-enemies/); [Prima](https://primagames.com/gaming/gears-tactics-locust-horde-enemy-units-guide)
- XCOM: revealed pods immediately move into cover ("scamper"); advanced enemies get bonus defense on top of cover. — [Game Developer deep dive](https://www.gamedeveloper.com/design/a-deep-dive-into-xcom-and-xcom-2)

### Inferences
- In an elemental-surface game, enemy intents that create or ignite terrain (e.g., an enemy that leaves a poison pool, or one that fires flame into an existing pool to trigger an explosion) make good "controller/artillery" kits and also double as tutorials, per the DOS2 finding.
- AI scoring should include a hazard term (avoid ending on harmful terrain) unless the enemy is intentionally "dumb" (a readable exploit).

### Gaps
- No detailed source on XCOM destructible cover/explosive-barrel AI usage, or DOS2 AI's surface-avoidance rules.

## 6. Boss design patterns in tactics games

### Takeaway
Retrieved evidence is thin. Patterns observed: bosses vary missions after regular enemies become familiar (XCOM 2), elites that grow over a campaign and remove a player option (XCOM 2 Chosen immune to overwatch), and boss + marker combos that focus fire on marked targets (DD Swine Prince with Wilbur). FE bosses commonly use stationary AI (AI2 0x03 / 03-03 preset).

### Cited Findings
- XCOM 2 introduces boss enemies to vary missions; Chosen are recurring elites that grow stronger procedurally; one Chosen type is immune to overwatch. — [Game Developer deep dive](https://www.gamedeveloper.com/design/a-deep-dive-into-xcom-and-xcom-2)
- Darkest Dungeon Swine Prince: Wilbur marks heroes and the Swine Prince focuses marked heroes. — [GameSkinny DD boss guide](https://www.gameskinny.com/tips/darkest-dungeon-boss-guide/) (via snippet)
- Gears Tactics has "huge genetically engineered bosses" covered in a separate boss blog (not retrieved). — [Gears dev blog](https://www.gearsofwar.com/dev-blog-enemies/)
- FE7 stand-still preset 03/03 never moves; attack-in-range 00/03 only attacks things it can reach without moving to chase. — [FEUniverse](https://feuniverse.us/t/fe7-the-official-ai-documentation-thread/348)

### Inferences
- A telegraph-first boss is best built as a "boss + support unit" pair (marker/buffer), or a boss whose turn is a fixed, visible multi-tile pattern, rather than a stat-inflated grunt.
- XCOM's Chosen example shows a boss can be defined by removing one player tool (e.g., immune to push) — a readable, cheap differentiator.

### Gaps
- No sources fetched on FFT, Banner Saga, Mario + Rabbids, or Gears Tactics boss mechanics (multi-phase, multi-tile, summoning). The Gears "Bosses" dev blog and Mario + Rabbids boss pages would be the next sources.
