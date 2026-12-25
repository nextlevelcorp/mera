# Legal review of the free web release (2026-12-25)

Asked for by the owner before the first public page. A working review by an AI assistant, **not legal advice**: it says what was read, what was changed and what a lawyer has to answer. The review method of the plugin the owner named compares a contract with a house playbook; there is no playbook yet, so the platforms' terms are weighed against Mera's own plan (free, no ads, no accounts, no player data).

Scope: a free, unfinished build on GitHub Pages and itch.io, later CrazyGames. Selling, the supporter pack and live play are in `open_items.md` and are not part of this.

## In short

Nothing found forbids a free preview on itch.io. CrazyGames is another matter: its developer terms put a risk without an upper limit on the owner, so a lawyer reads them before anybody accepts. Three things were put right in the game and its texts, and four stay open: itch.io's own terms still have to be read in full by the owner, the name has to be searched in the official registers, the new Turkish law on digital games needs a lawyer's word, and the notices need the name of who is responsible.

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

GitHub's and CrazyGames' pages were read in full on 2026-12-25. itch.io turns automatic readers away, so that part rests on search extracts, some of them old. **The owner reads the terms before accepting them.**

| Platform | What was found | What it means for Mera |
| --- | --- | --- |
| GitHub Pages | Meant as a showcase for personal and organizational projects; soft limit of 100 GB a month; not allowed for running an online business or a shop, though a donation button is | Fine for a preview: about 2,700 first visits a month. Do not sell from it. itch.io takes the load off |
| itch.io | A form asks whether the project holds results of generative AI, also when edited by hand | Answer yes, as in `founder/launch/itch.md`. A false answer is the likeliest way to lose the page |
| itch.io | The publisher is over 18 or has a parent's consent, owns or may use everything uploaded, keeps the rights and gives itch.io a non-exclusive licence that ends soon after the game is taken down. A player who has downloaded it may keep it | Nothing here stands against Mera's plan. Look for the clause on damages to third parties when reading |
| itch.io | Hosts the game inside its own page and counts views and plays | Its privacy policy covers its page, not ours. Our description says what the game itself keeps |
| CrazyGames | See the next section | Not now. itch.io first |

### CrazyGames' developer terms, clause by clause

Developer Portal Terms and Conditions of 18 August 2025, with Maxflow BV, Belgium. Accepted by a click at registration.

| Clause | What it says | Weight for Mera |
| --- | --- | --- |
| 7.4, 7.7 | The developer pays all damages and lawyers' costs of any claim, anywhere in the world, that the game infringes somebody's rights. There is no upper limit. CrazyGames' own liability is at most what it paid in the last twelve months (7.5), which is nothing for a game without ads | **High.** For a private person this is the clause that matters. Ask the lawyer whether to sign as a person at all |
| 7.1 f, g | The developer warrants that they own all rights in the game or have acquired what is needed, and that it is original work by the developer or by people who assigned it | **High.** Mera's code is written with an AI assistant, and some models, textures and sounds are other people's under CC0 or CC BY. Whether this can be warranted as written is a question for the lawyer |
| 9.1, 5.3, and the documentation | There are no ads in the first ("basic") launch. CrazyGames alone decides on the full launch, the developer may not hold it back without reason, and a full launch needs their SDK. No page read says that ads inside the game are compulsory then; without them the developer is not paid. Whether they show ads of their own around the game is not said | Medium. The SDK is a new dependency and a script from their servers. Ask them in writing whether a game without ads may have a full launch, as the title promises "no ads" |
| 4.6 a | Every update reaches CrazyGames no later than anybody else | Medium. Each merge goes live on GitHub Pages at once, so every one would have to go there too |
| 10.2 b and the gameplay requirements | No promotion of other sites, and no link that leads to a playable web version | Medium. The catch card and "Challenge a friend" carry our page's address; a build for CrazyGames has to leave them out |
| 9.1, 9.2 | One year from the full launch, then renewed each year unless ended in writing a month before. With the SDK inside, they may keep the game up for one more year | Medium. Put the date in a calendar |
| 3.1, 5.5 | Not exclusive. Two months of exclusivity against other browser portals is a choice, for half as much pay again | Low. Do not choose it; it would close itch.io |
| 3.4 | They may use the game in their marketing without asking | Low |
| 3.8 | No software under terms that would bind them, such as the GPL | Fine: Godot is under the MIT licence |
| Documentation | PEGI 12; good English; readable at 800 x 450; 50 MB in all without the SDK | The size does not fit: Mera is 72 MB |
| 11.6, 11.7 | Belgian law, courts of Antwerp | Usual, but far away |

**Recommendation:** do not submit until the lawyer has answered questions 11 and 12 of `open_items.md` and CrazyGames has said whether a game without ads may have a full launch.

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
4. CrazyGames: should a private person accept a duty to pay without an upper limit (7.4), and can code written with an AI assistant, with CC0 and CC BY material, be warranted as clause 7.1 f and g asks?
5. Who is the controller while the game processes nothing itself? The full notices stay drafts until that name, an address and an e-mail are there.

## What only the owner can do

- Read and accept the terms of itch.io and CrazyGames; open the accounts.
- Give the name, address and e-mail for `privacy_notice.md` and `kvkk_aydinlatma_metni.md`, and have a lawyer read them.
- Decide whether the repository stays public. It has no licence file, so nobody may reuse the code or the art, but anybody can read the business notes in `founder/` and these drafts. A private repository needs a paid GitHub plan to keep the page.
- Search the name at TÜRKPATENT and EUIPO, or have it searched.

## Sources

- Law no. 7578, articles 21 to 23 and 27: https://www.resmigazete.gov.tr/eskiler/2026/05/20260501-1.htm (read 2026-12-25). Commentary: https://www.erdem-erdem.av.tr/bilgi-bankasi/5651-sayili-kanun-kapsaminda-oyun-sirketlerine-getirilen-yeni-yukumlulukler and https://www.mondaq.com/turkey/gaming/1802102/turkey-digital-game-regulation (search extracts).
- Pictures of works in public places, by country: https://meta.wikimedia.org/wiki/EU_policy/Studies/FoP2/ , https://epthinktank.eu/2016/07/21/freedom-of-panorama/ and https://legalblogs.wolterskluwer.com/copyright-blog/freedom-of-panorama-what-copyright-for-public-art-and-architectural-works/ (search extracts; they disagree on Spain and France, which is one more reason to leave the statue out).
- GitHub Pages (read 2026-12-25): https://docs.github.com/en/pages/getting-started-with-github-pages/github-pages-limits and https://docs.github.com/en/site-policy/github-terms/github-terms-for-additional-products-and-features
- CrazyGames (read 2026-12-25): https://files.crazygames.com/documents/developer_terms_20250818.pdf , https://docs.crazygames.com/requirements/intro/ , https://docs.crazygames.com/requirements/technical/ , https://docs.crazygames.com/requirements/gameplay/ , https://docs.crazygames.com/requirements/ads/ and https://docs.crazygames.com/faq/
- itch.io (search extracts only): https://itch.io/docs/legal/terms , https://itch.io/docs/creators/html5 and https://itch.io/docs/creators/quality-guidelines#ai-disclosure
- Trade marks: web aggregators only, not a register.
