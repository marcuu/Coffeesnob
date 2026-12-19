// Greater Manchester candidates (December 2026 expansion).

import { bcsUk2026, explicit, inferred, review, venue, type CityData } from "./helpers";

const PH = "Publication date not visible; placeholder date.";
const MCR_WIRE = "https://manchesterwire.co.uk/guide/the-best-manchester-coffee-shops-siop-idle-hands/";

export const MANCHESTER: CityData = {
  venues: [
    venue({ slug: "siop-shop-manchester", name: "Siop Shop", address_line1: "53 Tib Street", city: "Manchester", postcode: "M4 1LS", roasters: ["Dark Woods"], brew_methods: ["espresso", "filter"], notes: "Welsh-inspired Northern Quarter café from the Blawd doughnut bakers; Dark Woods plus guests." }),
    venue({ slug: "idle-hands-manchester", name: "Idle Hands", address_line1: "Ground Floor, 35 Dale Street", city: "Manchester", postcode: "M1 2HF", roasters: [], brew_methods: ["espresso", "pour_over"], notes: "Northern Quarter café known for rotating guest coffees and sweet pies; began as a pop-up near Piccadilly." }),
    venue({ slug: "ancoats-coffee-co", name: "Ancoats Coffee Co", address_line1: "Unit 9, Royal Mills, 17 Redhill Street", city: "Manchester", postcode: "M4 5BA", roasters: ["Ancoats Coffee Co"], brew_methods: ["espresso", "filter"], notes: "Roastery café in a converted Ancoats mill; one 2026 guide marks it temporarily closed." }),
    venue({ slug: "ezra-gil-hilton-street", name: "Ezra & Gil", address_line1: "20 Hilton Street", city: "Manchester", postcode: "M1 1FR", roasters: ["Union"], brew_methods: ["espresso", "pour_over"], notes: "Large Northern Quarter brunch café; a second branch is on Peter Street." }),
    venue({ slug: "trove-levenshulme", name: "Trove", address_line1: "1032 Stockport Road", city: "Manchester", postcode: "M19 3WX", roasters: ["Has Bean"], brew_methods: ["espresso"], notes: "Levenshulme bakery-café; a sister site is in Ancoats." }),
    venue({ slug: "just-between-friends-tib-street", name: "Just Between Friends", address_line1: "56 Tib Street", city: "Manchester", postcode: "M4 1LG", roasters: [], brew_methods: ["espresso", "filter"], notes: "Multi-roaster Northern Quarter café." }),
    venue({ slug: "grindsmith-deansgate", name: "Grindsmith Deansgate", address_line1: "231-233 Deansgate", city: "Manchester", postcode: "M3 4EN", roasters: [], brew_methods: ["espresso", "filter"], notes: "Larger Grindsmith café that grew from a crowd-funded pod." }),
    venue({ slug: "foundation-lever-street", name: "Foundation Coffee House", address_line1: "Sevendale House, Lever Street", city: "Manchester", postcode: "M1 1JB", roasters: [], brew_methods: ["espresso", "filter"], notes: "Very large Northern Quarter coffee house." }),
    venue({ slug: "federal-nicholas-croft", name: "Federal Cafe & Bar", address_line1: "9 Nicholas Croft", city: "Manchester", postcode: "M4 1EY", roasters: [], brew_methods: ["espresso"], notes: "Antipodean-style Northern Quarter café, busy at brunch." }),
  ],
  candidates: [
    bcsUk2026("siop-shop-manchester", "Siop Shop (Manchester)", "Manchester's entry on the 2026 national top-44 list."),

    // ── Siop Shop ───────────────────────────────────────────────────────────
    review({
      key: "mf-siop-shop", sourceId: "manchesters-finest", venueSlug: "siop-shop-manchester", venueLabel: "Siop Shop, Northern Quarter",
      url: "https://www.manchestersfinest.com/places/siop-shop/", publishedOn: "2024-01-01",
      observed: "Listing: a compact Welsh-inspired café known for serious coffee and light sourdough doughnuts.",
      summary: "Compact, Welsh-accented café where the coffee is serious and the sourdough doughnuts are the draw.",
      rating: inferred(7.5, "'Serious coffee' in a positive listing."), coffee5: 4, vibe5: 4, evidence: { corroboration: 2 }, notes: PH,
    }),
    review({
      key: "mw-siop-shop", sourceId: "manchester-wire", venueSlug: "siop-shop-manchester", venueLabel: "Siop Shop, Northern Quarter",
      url: MCR_WIRE, publishedOn: "2024-01-01",
      observed: "Guide 'The best Manchester coffee shops: Siop, Idle Hands…' describes Siop's coffee as punchy.",
      summary: "Leads this best-of-Manchester coffee guide; punchy coffee.",
      rating: inferred(8, "Headline pick in a best-of guide."), coffee5: 4, vibe5: 4, evidence: { specificity: "low", corroboration: 2 }, notes: PH,
    }),
    review({
      key: "bcs-siop-shop-2018", sourceId: "brians-coffee-spot", venueSlug: "siop-shop-manchester", venueLabel: "Siop Shop, Northern Quarter",
      url: "https://www.brian-coffee-spot.com/2018/11/22/siop-shop", publishedOn: "2018-11-22",
      observed: "Post: roaster listed as Dark Woods + guests (espresso + filter); the business began as Blawd, wholesale bakers of 'extremely highly-regarded' doughnuts; he had a simple flat white.",
      summary: "Dark Woods on espresso and filter with guest options, from the team behind the Blawd doughnuts. A straightforward, well-made flat white.",
      rating: inferred(7.5, "Featured positively; the blog writes up places it recommends."), coffee5: 4, vibe5: 4,
      evidence: { specificity: "high", roasterCheck: "match", corroboration: 2 },
    }),

    // ── Idle Hands ──────────────────────────────────────────────────────────
    review({
      key: "bcs-idle-hands-2018", sourceId: "brians-coffee-spot", venueSlug: "idle-hands-manchester", venueLabel: "Idle Hands, Dale Street",
      url: "https://www.brian-coffee-spot.com/2018/11/05/idle-hands-dale-street/", publishedOn: "2018-11-05",
      observed: "Post: the fourth incarnation and first permanent home; a single-origin V60 was excellent, 'a really well-rounded, well-balanced coffee with plenty of body'.",
      summary: "First permanent home after years of pop-ups. An excellent single-origin V60: rounded, balanced and full-bodied.",
      rating: inferred(8.5, "'Excellent' V60 with tasting detail."), coffee5: 5, vibe5: 4, evidence: { specificity: "high", corroboration: 3 },
    }),
    review({
      key: "mf-idle-hands", sourceId: "manchesters-finest", venueSlug: "idle-hands-manchester", venueLabel: "Idle Hands, Dale Street",
      url: "https://www.manchestersfinest.com/places/idle-hands/", publishedOn: "2024-01-01",
      observed: "Listing: the coffee is excellent, the food spectacular, and the general vibe worth a return in itself.",
      summary: "Excellent coffee, spectacular food, and a vibe worth coming back for on its own.",
      rating: inferred(8.5, "'Excellent' coffee."), coffee5: 5, vibe5: 5, evidence: { corroboration: 3 }, notes: PH,
    }),
    review({
      key: "ct-idle-hands", sourceId: "creative-tourist", venueSlug: "idle-hands-manchester", venueLabel: "Idle Hands, Dale Street",
      url: "https://www.creativetourist.com/venue/idle-hands", publishedOn: "2023-01-01",
      observed: "Listing: still fantastic, 'bigger and better than ever before'; daily freshly baked sweet pies and cakes.",
      summary: "Still fantastic after the move, bigger and better than before, with sweet pies baked daily.",
      rating: inferred(8, "'Fantastic'."), coffee5: 4, vibe5: 5, evidence: { corroboration: 3 }, notes: PH,
    }),
    review({
      key: "mw-idle-hands", sourceId: "manchester-wire", venueSlug: "idle-hands-manchester", venueLabel: "Idle Hands, Dale Street",
      url: MCR_WIRE, publishedOn: "2024-01-01",
      observed: "Guide 'The best Manchester coffee shops: Siop, Idle Hands…' names Idle Hands in its headline.",
      summary: "Named in the headline of this best-of-Manchester coffee guide.",
      rating: inferred(8, "Headline pick in a best-of guide."), coffee5: 5, vibe5: 4, evidence: { specificity: "low", corroboration: 3 }, notes: PH,
    }),

    // ── Ancoats Coffee Co ───────────────────────────────────────────────────
    review({
      key: "conf-ancoats-coffee", sourceId: "confidentials", venueSlug: "ancoats-coffee-co", venueLabel: "Ancoats Coffee Co, Royal Mills",
      url: "https://confidentials.com/manchester/review-ancoats-coffee-company", publishedOn: "2016-01-01",
      observed: "Review scored 16/20; praises the Sedgewick Mill courtyard that hosts its terrace.",
      summary: "Scored 16 out of 20. The mill courtyard terrace is a highlight.",
      rating: explicit("16/20", 8), coffee5: 4, vibe5: 4, evidence: { corroboration: 2 }, notes: PH,
    }),
    review({
      key: "bcg-ancoats-coffee", sourceId: "best-coffee-guide", venueSlug: "ancoats-coffee-co", venueLabel: "Ancoats Coffee Co, Royal Mills",
      url: "https://www.bestcoffee.guide/pages/cafe-ancoats-coffee-co-gb-4310", publishedOn: "2023-01-01",
      observed: "Editor's note: a beautiful converted warehouse; small but interesting food offering suited to a lunchtime stop; beans roasted in house.",
      summary: "House-roasted coffee in a beautiful converted warehouse, with a small, interesting lunch menu.",
      rating: inferred(7.5, "Guide listing, positive."), coffee5: 4, vibe5: 5, evidence: { roasterCheck: "match", corroboration: 2 }, notes: PH,
    }),
    review({
      key: "tom-ancoats-coffee", sourceId: "taste-of-manchester", venueSlug: "ancoats-coffee-co", venueLabel: "Ancoats Coffee Co, Royal Mills",
      url: "https://tasteofmanchester.com/venue/ancoats-coffee-co", publishedOn: "2016-01-01",
      observed: "Venue page praises the setting and the coffee.",
      summary: "Good coffee in a fine mill setting.",
      rating: inferred(7, "Brief positive note."), coffee5: 4, vibe5: 4, evidence: { specificity: "low", corroboration: 2 }, notes: PH,
    }),

    // ── Ezra & Gil ──────────────────────────────────────────────────────────
    review({
      key: "to-ezra-gil", sourceId: "time-out", venueSlug: "ezra-gil-hilton-street", venueLabel: "Ezra & Gil, Hilton Street",
      url: "https://www.timeout.com/manchester/restaurants/ezra-gil", publishedOn: "2017-01-01",
      observed: "4/5 stars. One of the Northern Quarter's newer cafés; praises the coffee and the large, airy space with plenty of seating; coffee served without pretension.",
      summary: "Good coffee, served without fuss, in a big airy room with plenty of seats.",
      rating: explicit("4/5", 8), coffee5: 4, vibe5: 5, evidence: { corroboration: 1 }, notes: PH,
    }),
    review({
      key: "bcg-ezra-gil", sourceId: "best-coffee-guide", venueSlug: "ezra-gil-hilton-street", venueLabel: "Ezra & Gil, Hilton Street",
      url: "https://bestcoffee.guide/pages/cafe-ezra-and-gil-gb-4312", publishedOn: "2023-01-01",
      observed: "Listing: Union coffee, with pour-over and French press filters.",
      summary: "Union on espresso, plus pour-over and French press options.",
      rating: inferred(7, "Guide listing; no tasting detail."), coffee5: 4, vibe5: 4,
      evidence: { roasterCheck: "match", corroboration: 1, specificity: "low" }, notes: PH,
    }),

    // ── Trove ───────────────────────────────────────────────────────────────
    review({
      key: "to-trove", sourceId: "time-out", venueSlug: "trove-levenshulme", venueLabel: "Trove, Levenshulme",
      url: "https://www.timeout.com/manchester/restaurants-and-cafes/trove", publishedOn: "2016-01-01",
      observed: "Listing: uses Has Bean coffee and stocks Manchester roaster Passion Fruit; 'coffee isn't an afterthought'. Named in Time Out's best Manchester coffee shops list as the café-bakery that changed the city's coffee game.",
      summary: "A bakery where the coffee is no afterthought: Has Bean on the machine and local Passion Fruit beans on the shelf.",
      rating: inferred(7.5, "Positive; best-of list inclusion."), coffee5: 4, vibe5: 4,
      evidence: { roasterCheck: "match", corroboration: 1 }, notes: PH,
    }),
    review({
      key: "mf-trove", sourceId: "manchesters-finest", venueSlug: "trove-levenshulme", venueLabel: "Trove, Levenshulme",
      url: "https://manchestersfinest.com/eating-and-drinking/cafes/trove-cafe-bakery-levenshulme", publishedOn: "2018-01-01",
      observed: "Feature praises the coffee's balance: quality over quantity.",
      summary: "Well-balanced coffee; quality over quantity.",
      rating: inferred(7.5, "Positive on the coffee."), coffee5: 4, vibe5: 4, evidence: { corroboration: 1 }, notes: PH,
    }),
    review({
      key: "tom-trove-2013", sourceId: "taste-of-manchester", venueSlug: "trove-levenshulme", venueLabel: "Trove, Levenshulme",
      url: "https://tasteofmanchester.com/reviews/trove-a-levenshulme-treasure/", publishedOn: "2013-01-01",
      observed: "Review titled 'Trove - A Levenshulme Treasure'; found the coffee dense and dark.",
      summary: "A local treasure for its baking; the coffee was dense and dark at the time.",
      rating: inferred(6.5, "Warm on the venue, lukewarm on the coffee."), coffee5: 3, vibe5: 4, evidence: { corroboration: 1 }, notes: PH,
    }),

    // ── Existing seed venue ─────────────────────────────────────────────────
    review({
      key: "to-north-tea-power-flat-white", sourceId: "time-out", venueSlug: "north-tea-power-mcr", venueLabel: "North Tea Power, Northern Quarter",
      url: "https://www.timeout.com/manchester/blog/the-best-flat-whites-in-manchester", publishedOn: "2015-01-01",
      observed: "Time Out blog 'The best flat whites in Manchester' includes North Tea Power in the Northern Quarter.",
      summary: "Picked as one of Manchester's best flat whites.",
      rating: inferred(8, "Best-flat-white list inclusion."), coffee5: 5, vibe5: 4, evidence: { specificity: "low", corroboration: 1 }, notes: PH,
    }),
    bcsUk2026("just-between-friends-tib-street", "Just Between Friends (Manchester)", "Named on the 2026 national list; reported as the North West's entry.", { url: "https://secretmanchester.com/just-between-friends-manchester-best-coffee-shops-uk-2026/" }),
    review({
      key: "bcs-just-between-friends-2018", sourceId: "brians-coffee-spot", venueSlug: "just-between-friends-tib-street", venueLabel: "Just Between Friends, Tib Street",
      url: "https://www.brian-coffee-spot.com/2018/11/03/just-between-friends-coffee", publishedOn: "2018-11-03",
      observed: "Post on the Tib Street multi-roaster café.",
      summary: "Friendly multi-roaster café in the Northern Quarter.",
      rating: inferred(7.5, "Featured positively; the blog writes up places it recommends."), coffee5: 4, vibe5: 4, evidence: { corroboration: 1 },
    }),
    review({
      key: "mf-just-between-friends", sourceId: "manchesters-finest", venueSlug: "just-between-friends-tib-street", venueLabel: "Just Between Friends, Northern Quarter",
      url: "https://www.manchestersfinest.com/places/just-between-friends/", publishedOn: "2024-01-01",
      observed: "Guide entry: excellent coffee offerings, with oat and soya alternatives.",
      summary: "Excellent coffee, with good plant-milk options.",
      rating: inferred(8, "Guide describes the coffee as excellent."), coffee5: 4, vibe5: 4, evidence: { corroboration: 1 }, notes: PH,
    }),
    review({
      key: "ect-just-between-friends", sourceId: "european-coffee-trip", venueSlug: "just-between-friends-tib-street", venueLabel: "Just Between Friends, Manchester",
      url: "https://europeancoffeetrip.com/cafe/justbetweenfriends-manchester/", publishedOn: "2022-01-01",
      observed: "Guide listing among recommended specialty cafés.",
      summary: "Listed among recommended specialty cafés in Manchester.",
      rating: inferred(8, "Included in a curated specialty guide."), coffee5: 4, vibe5: 4, evidence: { specificity: "low", corroboration: 2 }, notes: PH,
    }),
    review({
      key: "bcs-grindsmith-deansgate-2015", sourceId: "brians-coffee-spot", venueSlug: "grindsmith-deansgate", venueLabel: "Grindsmith, Deansgate",
      url: "https://www.brian-coffee-spot.com/2015/11/09/grindsmith-deansgate", publishedOn: "2015-11-09",
      observed: "Post on Grindsmith's Deansgate café, the follow-on from its Greengate pod, whose coffee the blog said outdid many larger places for range and quality.",
      summary: "The bigger Deansgate follow-up to a pod praised for range and quality of coffee.",
      rating: inferred(7.5, "Featured positively; the blog writes up places it recommends."), coffee5: 4, vibe5: 4, evidence: { corroboration: 1 },
    }),
    review({
      key: "mancunion-grindsmith-2015", sourceId: "the-mancunion", venueSlug: "grindsmith-deansgate", venueLabel: "Grindsmith, Manchester",
      url: "https://mancunion.com/2015/10/28/the-coffee-column-grindsmith/", publishedOn: "2015-10-28",
      observed: "Coffee column: full marks for the coffee on taste and originality; cups are small. Branch not confirmed in the excerpt.",
      summary: "Full marks for taste and originality, though the cups are small.",
      rating: inferred(8.5, "Top marks on the column's coffee criteria."), coffee5: 5, vibe5: 3, evidence: { venueMatch: "branch_unverified", corroboration: 1 },
    }),
    review({
      key: "bcs-foundation-2017", sourceId: "brians-coffee-spot", venueSlug: "foundation-lever-street", venueLabel: "Foundation Coffee House, Lever Street",
      url: "https://www.brian-coffee-spot.com/2017/11/02/foundation-coffee-house/", publishedOn: "2017-11-02",
      observed: "Post: possibly the largest coffee shop the blogger has visited, on the ground floor of Sevendale House.",
      summary: "Possibly the biggest specialty coffee house around, with plenty of room to settle in.",
      rating: inferred(7.5, "Featured positively; the blog writes up places it recommends."), coffee5: 4, vibe5: 4, evidence: { corroboration: 1 },
    }),
    review({
      key: "ect-federal", sourceId: "european-coffee-trip", venueSlug: "federal-nicholas-croft", venueLabel: "Federal, Manchester",
      url: "https://europeancoffeetrip.com/?p=18825", publishedOn: "2019-01-01",
      observed: "Guide listing for Federal among recommended Manchester specialty cafés.",
      summary: "Listed among recommended specialty cafés in Manchester.",
      rating: inferred(8, "Included in a curated specialty guide."), coffee5: 4, vibe5: 4, evidence: { specificity: "low" }, notes: PH,
    }),
    review({
      key: "to-brunch-idle-hands", sourceId: "time-out", venueSlug: "idle-hands-manchester", venueLabel: "Idle Hands, Manchester",
      url: "https://www.timeout.com/manchester/restaurants/best-breakfasts-and-brunches-in-manchester", publishedOn: "2024-01-01",
      observed: "Best breakfasts and brunches guide: Idle Hands picked as a standout for flat whites; affordable and friendly.",
      summary: "Singled out for its flat whites: affordable and friendly.",
      rating: inferred(8, "Included in a curated best-of list for its coffee."), coffee5: 4, vibe5: 4, evidence: { corroboration: 3 }, notes: PH,
    }),
    review({
      key: "ect-idle-hands-manchester", sourceId: "european-coffee-trip", venueSlug: "idle-hands-manchester", venueLabel: "Idle Hands, Manchester",
      url: "https://europeancoffeetrip.com/cafe/idlehands-manchester/", publishedOn: "2022-01-01",
      observed: "Guide listing for Idle Hands, Manchester among recommended specialty cafés.",
      summary: "Listed among recommended specialty cafés in the city guide.",
      rating: inferred(8, "Included in a curated specialty guide."), coffee5: 4, vibe5: 4, evidence: { specificity: "low", corroboration: 2 }, notes: PH,
    }),
    review({
      key: "mw-grapefruit", sourceId: "manchester-wire", venueSlug: "grapefruit-sale", venueLabel: "Grapefruit, Sale",
      url: "https://manchesterwire.co.uk/a-fruitful-find-grapefruit-cafe-sale-bakery/", publishedOn: "2021-01-01",
      observed: "Review headlined 'A fruitful find': specialty coffees from roasters worldwide, inventive bakes; takeaway hatch quick and convenient at the time.",
      summary: "A fruitful find: rotating specialty coffee and inventive bakes by the canal.",
      rating: inferred(7.5, "Positive review."), coffee5: 4, vibe5: 4, evidence: { specificity: "low", corroboration: 2 }, notes: PH,
    }),
  ],
};
