# Legal review of the free web release (2026-12-25)

Asked for by the owner before the first public page. A working review by an AI assistant, **not legal advice**: it says what was read, what was changed and what a lawyer has to answer. The review method of the plugin the owner named compares a contract with a house playbook; there is no playbook yet, so the platforms' terms are weighed against Mera's own plan (free, no ads, no accounts, no player data).

Scope: a free, unfinished build on GitHub Pages and itch.io, later CrazyGames. Selling, the supporter pack and live play are in `open_items.md` and are not part of this.

## In short

Nothing found forbids a free preview on itch.io. Three things were put right in the game and its texts, and four stay open: the platforms' own terms still have to be read in full, the name has to be searched in the official registers, the new Turkish law on digital games needs a lawyer's word, and the notices need the name of who is responsible.

## What was put right

| Finding | Why it matters | Done |
| --- | --- | --- |
| Puerto Banús's street drew Dalí's "Rhinoceros dressed in lace". Dalí died in 1989, so his works are protected for decades yet | Spain lets anyone picture a work that stands in the street; France only narrowly, Italy and Greece hardly at all (secondary sources, see below), and the game is offered in all of them | The statue is out of the game, with a test |
| The launch texts said "real legal sizes" | Greece's are from unofficial guides, and a player could rely on them at the water | The texts say "each country's rules (for Greece, unofficial guides)" and tell anglers to check the current local rules, as the game's guide does |
| The game had no words of its own on privacy | It is the first thing a portal, a parent or an authority looks for | Credits → Privacy says, in four languages, what is kept and where, who sees the IP address and how to erase it. It names no controller, so it does not replace the notice below |

## What was checked and stands

- **Licences.** Everything shipped is the project's own, CC0 or CC BY. The CC BY pieces (the crickets, the fish's flapping, the species list) are named in Credits with author, source, licence and changes; the engine's and its libraries' licences are there in full. Sources and licences are in `docs/reference_docs.md`. No CC BY-SA or non-commercial material was found in the build.
- **Brands.** No tackle maker, drink or tobacco brand appears in any string or data file.
- **Real people.** The people on the shores have made-up names and generic models.
- **Real places.** The other landmarks drawn are old (towers, castles, mosques, churches, lighthouses) or generic. The youngest recognisable one is the Cathedral of St Andrew in Patras, finished in the 1970s; it is a small pixel drawing of an outline. Low risk; ask the lawyer in passing.
- **Player data.** The game asks for nothing and sends nothing: no network call, no cookie, no identifier (checked in the code on 2026-12-25). `docs/tester_kit.md` keeps testers as numbers.
- **"Free", "no ads", "19 real shores", "46 kinds".** True today and compared with the data by tests or by hand. "Realistic" is an opinion a player can judge; no text claims official data or an endorsement.
- **Gambling and purchases.** No money, no loot boxes, no paid chance. Coins are earned and cannot be bought.

## The platforms

Their pages could not be opened from the build session, so this rests on search extracts. **The owner reads the terms before accepting them**, and the table is what to look for.

| Platform | What was found | What it means for Mera |
| --- | --- | --- |
| GitHub Pages | Soft limit of 100 GB a month; not meant for running an online business | Fine for a preview: about 2,700 first visits a month. Do not sell from it. itch.io takes the load off |
| itch.io | A form asks whether the project holds results of generative AI, also when edited by hand | Answer yes, as in `founder/launch/itch.md`. A false answer is the likeliest way to lose the page |
| itch.io | Hosts the game inside its own page and counts views and plays | Its privacy policy covers its page, not ours. Our description says what the game itself keeps |
| CrazyGames | A developer agreement with a review; ads are theirs, 50 MB in all without their SDK | Read three clauses before signing: exclusivity and its length, whether they may show ads around or inside the game ("no ads" is one of our promises), and who may change or keep the build after a removal |

## Türkiye's law on digital games

Law no. 7578 (Official Gazette of 1 May 2026, no. 33240, read in the original) puts games into Law no. 5651:

- A **game platform** is whoever offers the software and infrastructure through which games are shown, sold, downloaded or played over the internet. From 1 November 2026 it may not offer an unrated game, except by treating it as rated for the highest age.
- A foreign platform with more than 100,000 visits a day from Türkiye needs a representative there. Fines after a notice start at 1 million TL, and the last step is throttling.
- The rules for rating are left to a regulation. No source found on 2026-12-25 says that it is out.

The duties are the platform's, so on itch.io or CrazyGames they are not the owner's. Two consequences remain. An unrated Mera may be shown in Türkiye as an 18+ game, or not at all. And the owner's own page serves one game to the public, which by the wording might make the owner a platform.

## Questions for the lawyer

These are added to section 5 of `open_items.md`:

1. Does a person who serves only their own free game from their own page count as a "game platform" under Law no. 5651 as amended by Law no. 7578? If yes, what is owed today, before the regulation is out?
2. Is an age rating needed for a free browser game, and which one should be sought (IARC's is free, but reached through the stores)?
3. The name: a search of web sources found no game called "Mera", but "Moka Mera" (EU trade mark no. 018142691, classes 9 and 41, educational games) is near. Is a search in TÜRKPATENT and EUIPO enough before a free preview, or should the name be filed first?
4. Who is the controller while the game processes nothing itself? The full notices stay drafts until that name, an address and an e-mail are there.

## What only the owner can do

- Read and accept the terms of itch.io and CrazyGames; open the accounts.
- Give the name, address and e-mail for `privacy_notice.md` and `kvkk_aydinlatma_metni.md`, and have a lawyer read them.
- Decide whether the repository stays public. It has no licence file, so nobody may reuse the code or the art, but anybody can read the business notes in `founder/` and these drafts. A private repository needs a paid GitHub plan to keep the page.
- Search the name at TÜRKPATENT and EUIPO, or have it searched.

## Sources

- Law no. 7578, articles 21 to 23 and 27: https://www.resmigazete.gov.tr/eskiler/2026/05/20260501-1.htm (read 2026-12-25). Commentary: https://www.erdem-erdem.av.tr/bilgi-bankasi/5651-sayili-kanun-kapsaminda-oyun-sirketlerine-getirilen-yeni-yukumlulukler and https://www.mondaq.com/turkey/gaming/1802102/turkey-digital-game-regulation (search extracts).
- Pictures of works in public places, by country: https://meta.wikimedia.org/wiki/EU_policy/Studies/FoP2/ , https://epthinktank.eu/2016/07/21/freedom-of-panorama/ and https://legalblogs.wolterskluwer.com/copyright-blog/freedom-of-panorama-what-copyright-for-public-art-and-architectural-works/ (search extracts; they disagree on Spain and France, which is one more reason to leave the statue out).
- GitHub Pages limits: https://docs.github.com/en/pages/getting-started-with-github-pages/github-pages-limits . itch.io: https://itch.io/docs/creators/html5 and https://itch.io/docs/creators/quality-guidelines#ai-disclosure . CrazyGames: https://docs.crazygames.com/requirements/technical/ (search extracts).
- Trade marks: web aggregators only, not a register.
