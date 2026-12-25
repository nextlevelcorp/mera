# Open items: decision brief (2026-12-19)

The three items that wait on the owner: who sells the supporter pack and for how much, what the live mode needs, and the legal questions both raise. The figures come from search-engine summaries of the vendors' official pages on 2026-12-19; the pages themselves (paddle.com, creem.io, polar.sh, stripe.com, developers.cloudflare.com) cannot be reached from the build session. Check each figure on the vendor's page before signing up.

## 1. Who sells the supporter pack (merchant of record)
A merchant of record (MoR) is the legal seller to the player: it takes the payment, charges and pays VAT and KDV in every country, issues invoices and handles refunds and chargebacks. That is what lets one person sell worldwide without a tax registration in each country. The table assumes the seller is based in Türkiye.

| Option | Can a seller in Türkiye use it? | Fee | Notes |
| --- | --- | --- | --- |
| Lemon Squeezy | No | n/a | Closed to new sellers on 16 November 2026 and stops processing payments on 31 March 2027 (Lemon Squeezy's "2026 update", as reported by techstartups.com and checkoutpage.com). It was the first option in `architecture.md` 7.2; drop it. |
| Stripe Managed Payments | Probably not | 3.5% on top of Stripe's processing fee (reported) | Lemon Squeezy's successor. Needs a business in one of about 37 supported locations; Paddle's comparison lists Türkiye as unsupported. Confirm on Stripe's eligibility page. |
| Paddle | Likely yes | 5% + 50¢ per transaction (Paddle's pricing page) | Paddle's Türkiye page names Turkish app companies selling through it (HubX, AppNation, Codeway). Products under $10 may need custom pricing: ask Paddle. Approval checks the website, terms, privacy and refund pages. |
| Creem | Likely yes | Not verified; payouts to a Turkish bank cost 7 EUR/USD or 1%, whichever is higher | Creem's FAQ lists Türkiye among local bank payout countries; some countries are marked as restricted, so confirm. |

**Recommendation: apply to Paddle first, Creem if Paddle declines or asks too much for a small price.** Either way the account, the acceptance of its terms and the tax details are the owner's; Claude cannot open them.

## 2. How the unlock code reaches the buyer
The game checks a code offline against a public key it ships (`architecture.md` 7.2); the private key that signs codes must never be in the repository or the build. Someone has to sign a code for each purchase, and neither Paddle nor Creem signs our codes. So the pack also needs a small server: a Cloudflare Worker (the same free account as the live mode) receives the merchant's "payment completed" webhook, checks its signature, signs a code with the private key kept as a Cloudflare secret, and shows it on the page the buyer returns to. Nothing about the buyer is stored beyond the order number.

## 3. The price
**Recommendation: one tier, $4.99 (the merchant shows local prices).** At Paddle's 5% + 50¢, a $2.99 pack loses 22% to fees, $4.99 loses 15%, $9.99 loses 10%. $4.99 keeps the "price of a coffee" idea from 7.2 and stays an easy yes for a look-only pack. This is a judgement, not a market finding.

## 4. What the live mode costs
On Cloudflare's Workers Free plan (per the summary of the official pricing pages): 100,000 Worker requests a day, 100,000 Durable Object requests a day, incoming WebSocket messages counted at 20 to 1, outgoing messages free, 5 GB of storage. Over a limit, requests fail until 00:00 UTC; the free plan never sends a bill. A 20-minute visit is about one connection and 40 messages (joining, standing, a few phrases, landed fish), so roughly 3 Durable Object requests: tens of thousands of visits a day fit in the free plan. The paid plan is the next step only if that is ever reached.

## 5. Questions for the lawyer
1. **Who is the controller**, the owner as a person or a company? The notices need a name, an address and an e-mail.
2. **GDPR reach.** The game is offered to EU players (Spanish and Portuguese, homes in Portugal), so the GDPR applies to whatever personal data the game processes about them (Art. 3(2)). Is an EU representative needed (Art. 27), or does the occasional, low-risk exception apply? Today the game processes no personal data itself.
3. **KVKK transfers abroad (Art. 9, as amended by Law 7499, in force 1 June 2024).** Cloudflare (live mode, code delivery) and the merchant are abroad. Cloudflare's data processing addendum uses the EU standard contractual clauses, not the KVKK standard contract, which must be signed with the recipient and notified to the Authority within five business days of signing. Which basis fits: the KVKK standard contract, an occasional-transfer exception, or a design that sends no personal data? Note that an IP address reaches any server the game connects to.
4. **The merchant as seller.** When the player gives payment details straight to the merchant, is that a transfer by us at all? Does the merchant's checkout provide the Turkish pre-contract information and distance contract, and the EU consent and acknowledgement for digital content (Directive 2011/83/EU Art. 16(m))?
5. **VERBİS.** Is registration needed, or does the Board's exemption for small controllers apply?
6. **Children.** The game suits children. For the live mode, which minimum age (GDPR Art. 8 sets 13 to 16 by country), and how is it applied without asking for a birth date?
7. **Browser storage.** The save in the browser is strictly necessary for the game, so no consent banner: confirm.
8. **Law no. 7578 (Türkiye, digital games, in force 1 November 2026).** Does the owner's own page, which serves one free game, make the owner a "game platform"? If yes, what is owed before the rating regulation is out? (`web_release_review.md`)
9. **Age rating.** Is one needed for a free browser game, and which?
10. **The name.** "Mera" next to "Moka Mera" (EU trade mark no. 018142691, classes 9 and 41): is a search enough before a free preview, or should the name be filed first?
11. **CrazyGames, the duty to pay.** Its terms (7.4, 7.7) make the developer pay for any claim of infringement in the world, with no upper limit. Should a private person accept that, or only a company, or nobody? (`web_release_review.md`)
12. **CrazyGames, ownership.** Can the warranties of clause 7.1 f and g be given for code written with an AI coding assistant and for CC0 and CC BY material?

## 6. The owner's steps, in order
1. Decide who the controller is; give an address and an e-mail for privacy requests.
2. A lawyer reads `kvkk_aydinlatma_metni.md`, `privacy_notice.md` and `supporter_pack_terms.md` and answers section 5.
3. Apply to Paddle (or Creem); set the price; keep the API keys out of chat and out of the repository (they go into Cloudflare secrets).
4. Open a free Cloudflare account.
5. Then Claude writes, each as a draft pull request until approved: the link to the full notice (a short page of facts is in Credits since 2026-12-25), the unlock code check and the Worker that signs codes, the live mode's Worker and client.
