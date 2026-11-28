# Tester kit: the Galata round

Status: Designed (2026-11-28, proof sprint part 3). The owner runs the round; nothing here is built into the game.

## Goal and pass bar
The pass bar was set before testing (PRD section 9). Ten people play the Galata Bridge in the browser on their own phone: **5 shore anglers** (people who fish the Galata Bridge or another Istanbul pier or breakwater) and **5 non-anglers**.

The round **passes** when both of these hold:
- at least **4 of 5 anglers** call the fight and line logic believable (question 1 is 4 or 5);
- at least **6 of 10 testers** say they would play again tomorrow (question 5 is "yes").

**Stop date (the owner chooses it before the round starts):** ____________. The owner also writes down before the round what happens if it fails. For example: rework the fight and run one more round, or stop the project.

## What is not collected
- No names, phone numbers, emails or photos of people. A tester is a number (A1 to A5 for anglers, N1 to N5 for non-anglers).
- The game itself sends nothing (no counters, owner decision 2026-11-15).
- The sheet below is the only record.
- Ask each tester before starting whether they are fine with their answers being noted anonymously.

## Setup (for the owner)
- Link: https://nextlevelcorp.github.io/mera/, the release build. Do not use the /debug/ build with testers.
- Phone: the tester's own phone, held sideways. Note the model and the browser, which tell us the frame rate on real phones.
- A new tester must start with an empty game. On a phone that played before, use a private (incognito) tab.
- The owner watches and does not help, explain or point. If a tester is stuck for 60 seconds, note "stuck: where", then help them past that one step.
- Time: about 15 minutes per tester.

## Tasks (read aloud, one at a time)
1. "Open the link and catch a fish." Note the time to the first cast and the time to the first fish landed (or "none in 5 min").
2. "Keep fishing for 5 more minutes, as you would on the bridge." Note what they try: rig, retrieve, where they cast.
3. Anglers only: "Change something about your tackle and fish again." Note whether they find the tackle box and what they change.

## Watch for (tick or note)
- Hesitates on the title, or does not know which key to press.
- Does not understand the aim gauge or the cast (hold, then release).
- Misses the first take, or does not know what "Strike" means.
- Lets the line break in the fight, or does not use the drag.
- Says aloud something is wrong ("a horse mackerel does not pull like that"). Write it down word for word.
- Frame rate drops, stutters, heat, battery complaints.

## Questions afterwards (Turkish wording, as read to the tester)
1. **(Anglers)** Balığın çekişi ve misinanın davranışı ne kadar gerçekçiydi? 1 (hiç değil) – 5 (tıpkı gerçeği). Neden?
2. **(Anglers)** Balıklar, boyları, mevsim ve saat Galata'da gördüğünle uyuşuyor mu? Yanlış olan ne?
3. Ekranda neden ısırdığını veya kaçtığını anlayabildin mi? 1–5.
4. En sinir bozucu an neydi?
5. Yarın yine oynar mısın? Evet / hayır. Neden?
6. Telefona tek seferlik 149 TL ödemeden (reklamsız, başka bir şey satılmayan) indirir miydin? Evet / belki / hayır. Hangi fiyatta "evet" derdin?
7. Bir tane eksik bir şey ekleyebilsek ne olurdu?

## Recording sheet (one row per tester)

| Tester | Phone, browser | First cast (s) | First fish (s or "none") | Stuck at | Q1 | Q2 wrong items | Q3 | Q4 | Q5 | Q6 (price) | Q7 | Verbatim remarks |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| A1 | | | | | | | | | | | | |
| A2 | | | | | | | | | | | | |
| A3 | | | | | | | | | | | | |
| A4 | | | | | | | | | | | | |
| A5 | | | | | | | | | | | | |
| N1 | | | | | — | — | | | | | | |
| N2 | | | | | — | — | | | | | | |
| N3 | | | | | — | — | | | | | | |
| N4 | | | | | — | — | | | | | | |
| N5 | | | | | — | — | | | | | | |

## After the round
The owner sends the filled sheet. It goes into `docs/research.md` as a "Tester round 1" section with the counts. The PRD's evidence status is updated, and the pass or fail is recorded in `docs/project_status.md` before any new content work starts.
