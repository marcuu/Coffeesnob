// Edinburgh and Glasgow candidates (December 2026 expansion).

import { explicit, inferred, review, venue, type CityData } from "./helpers";

const PH = "Publication date not visible; placeholder date.";

export const SCOTLAND: CityData = {
  venues: [
    venue({ slug: "fortitude-york-place", name: "Fortitude Coffee", address_line1: "3C York Place", city: "Edinburgh", postcode: "EH1 3EB", roasters: ["Fortitude"], brew_methods: ["espresso", "filter"], notes: "Up a short flight of steps on York Place; branches in Stockbridge and Newington." }),
    venue({ slug: "lowdown-george-street", name: "Lowdown Coffee", address_line1: "40 George Street", city: "Edinburgh", postcode: "EH2 2LE", roasters: [], brew_methods: ["espresso", "filter"], notes: "Basement café reached via a narrow courtyard off George Street." }),
    venue({ slug: "artisan-roast-broughton", name: "Artisan Roast", address_line1: "57 Broughton Street", city: "Edinburgh", postcode: "EH1 3RJ", roasters: ["Artisan Roast"], brew_methods: ["espresso", "filter"], notes: "One of Edinburgh's first speciality roaster-cafés." }),
    venue({ slug: "laboratorio-espresso-glasgow", name: "Laboratorio Espresso", address_line1: "93 West Nile Street", city: "Glasgow", postcode: "G1 2SH", roasters: [], brew_methods: ["espresso", "filter"], notes: "City-centre espresso bar on West Nile Street." }),
    venue({ slug: "kember-jones-glasgow", name: "Kember & Jones", address_line1: "134 Byres Road", city: "Glasgow", postcode: "G12 8TD", roasters: ["Kember & Jones"], brew_methods: ["espresso"], notes: "West End café-bakery with its own espresso blend." }),
    venue({ slug: "papercup-glasgow", name: "Papercup Coffee Company", address_line1: "603 Great Western Road", city: "Glasgow", postcode: "G12 8HX", roasters: ["Papercup"], brew_methods: ["espresso", "filter"], notes: "West End roaster-café; the roastery is nearby on Belmont Lane." }),
    venue({ slug: "cottonrake-bakery-glasgow", name: "Cottonrake Bakery", address_line1: "497 Great Western Road", city: "Glasgow", postcode: "G12 8HL", roasters: [], brew_methods: ["espresso"], notes: "Small West End bakery-café, mostly takeaway." }),
    venue({ slug: "milkman-cockburn-street", name: "The Milkman", address_line1: "7 Cockburn Street", city: "Edinburgh", postcode: "EH1 1BP", roasters: [], brew_methods: ["espresso", "filter"], notes: "Old Town café with rotating Scottish roasters." }),
    venue({ slug: "cairngorm-melville-place", name: "Cairngorm Coffee Melville Place", address_line1: "1 Melville Place", city: "Edinburgh", postcode: "EH3 7PR", roasters: ["Cairngorm"], brew_methods: ["espresso", "filter"], notes: "Bright West End corner café of the Cairngorm roaster." }),
  ],
  candidates: [
    // ── Fortitude ───────────────────────────────────────────────────────────
    review({
      key: "bcs-fortitude-york-place", sourceId: "brians-coffee-spot", venueSlug: "fortitude-york-place", venueLabel: "Fortitude Coffee, York Place",
      url: "https://www.brian-coffee-spot.com/2014/05/01/fortitude", publishedOn: "2014-05-01",
      observed: "Coffee Spot write-up of the York Place café; the blog later named it runner-up for its 2019 Best Flat White Award.",
      summary: "Long-standing favourite of the blog, and runner-up for its 2019 Best Flat White award.",
      rating: inferred(8.5, "Award runner-up."), coffee5: 5, vibe5: 4, evidence: { corroboration: 1 },
    }),
    review({
      key: "er-fortitude-newington", sourceId: "edinburgh-reporter", venueSlug: "fortitude-york-place", venueLabel: "Fortitude Coffee (Newington branch)",
      url: "https://theedinburghreporter.co.uk/2023/01/capital-coffee-fortitude-newington", publishedOn: "2023-01-01",
      observed: "Capital Coffee column on the Newington branch: one of the leading lights of Edinburgh's speciality scene for almost a decade.",
      summary: "Review of the Newington branch, not York Place.",
      rating: inferred(8.5, "Strong praise, but for another branch."), coffee5: 5, vibe5: 4,
      evidence: { venueMatch: "mismatch" },
    }),

    // ── Lowdown ─────────────────────────────────────────────────────────────
    review({
      key: "er-lowdown-2024", sourceId: "edinburgh-reporter", venueSlug: "lowdown-george-street", venueLabel: "Lowdown Coffee, George Street",
      url: "https://theedinburghreporter.co.uk/2024/10/lowdown-coffee-consistently-excellent", publishedOn: "2024-10-01",
      observed: "Headline: 'Lowdown Coffee – consistently excellent'; regularly mentioned as one of Edinburgh's best specialty coffee places.",
      summary: "Consistently excellent, and regularly counted among Edinburgh's best specialty coffee shops.",
      rating: inferred(8.5, "'Consistently excellent'."), coffee5: 5, vibe5: 4,
      evidence: { provenance: "verbatim_caption", corroboration: 3 },
    }),
    review({
      key: "er-lowdown-2016", sourceId: "edinburgh-reporter", venueSlug: "lowdown-george-street", venueLabel: "Lowdown Coffee, George Street",
      url: "https://theedinburghreporter.co.uk/2016/07/the-edinburgh-reporter-recommends-cafe-lowdown/", publishedOn: "2016-07-01",
      observed: "Headline: 'The Edinburgh Reporter recommends… Cafe Lowdown'.",
      summary: "A recommended stop from soon after opening.",
      rating: inferred(7.5, "Recommendation headline."), coffee5: 4, vibe5: 4,
      evidence: { provenance: "verbatim_caption", specificity: "low", corroboration: 3 },
    }),
    review({
      key: "bcs-lowdown-2018", sourceId: "brians-coffee-spot", venueSlug: "lowdown-george-street", venueLabel: "Lowdown Coffee, George Street",
      url: "https://www.brian-coffee-spot.com/2018/12/13/lowdown-coffee", publishedOn: "2018-12-13",
      observed: "Post: basement café reached via a long, thin basement courtyard with outdoor seating.",
      summary: "A basement hideaway off George Street, reached through a narrow courtyard with a few outdoor seats.",
      rating: inferred(7.5, "Featured positively; the blog writes up places it recommends."), coffee5: 4, vibe5: 4,
      evidence: { corroboration: 3 },
    }),
    review({
      key: "list-lowdown-new-town", sourceId: "the-list", venueSlug: "lowdown-george-street", venueLabel: "Lowdown Coffee, George Street",
      url: "https://list.co.uk/news/best-cafes-in-the-new-town-7998", publishedOn: "2022-01-01",
      observed: "'Best cafés in the New Town' round-up lists Lowdown Coffee at 40 George Street.",
      summary: "One of the best cafés in Edinburgh's New Town.",
      rating: inferred(8, "Best-of-area inclusion."), coffee5: 4, vibe5: 4, evidence: { specificity: "low", corroboration: 3 }, notes: PH,
    }),

    // ── Artisan Roast ───────────────────────────────────────────────────────
    review({
      key: "er-artisan-roast-2025", sourceId: "edinburgh-reporter", venueSlug: "artisan-roast-broughton", venueLabel: "Artisan Roast, Broughton Street",
      url: "https://theedinburghreporter.co.uk/2025/05/capital-coffee-artisan-roasts-distinct-flavour/", publishedOn: "2025-05-01",
      observed: "Capital Coffee column: one of the pioneers of specialty coffee in Edinburgh; the Broughton Street branch an 'eccentric little place' that keeps the character of the city's cafés alive; rates the Bruntsfield branch above Broughton Street for coffee.",
      summary: "An eccentric little pioneer that keeps old-Edinburgh café character alive, though the writer preferred the coffee at the Bruntsfield branch.",
      rating: inferred(7, "Warm on character, reserved on this branch's coffee."), coffee5: 3, vibe5: 5,
      evidence: { specificity: "high", corroboration: 2 },
    }),
    review({
      key: "spurtle-artisan-roast", sourceId: "broughton-spurtle", venueSlug: "artisan-roast-broughton", venueLabel: "Artisan Roast, Broughton Street",
      url: "https://broughtonspurtle.org.uk/news/vibes-tribes-and-broughton-street-brew", publishedOn: "2020-01-01",
      observed: "Feature 'Vibes, tribes and Broughton Street brew': a warmer, old-fashioned-pub vibe than the minimalist competition; coffee quality consistent; espresso pricing high.",
      summary: "Warmer and more pub-like than the minimalist competition, with consistent coffee at a high price.",
      rating: inferred(7.5, "Consistent coffee, pricey."), coffee5: 4, vibe5: 5, evidence: { corroboration: 2 }, notes: PH,
    }),
    review({
      key: "skinny-artisan-roast-2009", sourceId: "the-skinny", venueSlug: "artisan-roast-broughton", venueLabel: "Artisan Roast, Broughton Street",
      url: "https://www.theskinny.co.uk/festivals/edinburgh-fringe/fest-magazine/artisan-roast", publishedOn: "2009-08-01",
      observed: "Fest magazine review (2009): praises the coffee and staff; notes prices can top £2 a cup.",
      summary: "Excellent coffee and staff, at prices that could top £2 a cup in 2009.",
      rating: inferred(8, "Positive review."), coffee5: 5, vibe5: 4, evidence: { corroboration: 2 },
    }),

    // ── Kember & Jones ──────────────────────────────────────────────────────
    review({
      key: "to-kember-jones", sourceId: "time-out", venueSlug: "kember-jones-glasgow", venueLabel: "Kember & Jones, Byres Road",
      url: "https://www.timeout.com/glasgow/restaurants-and-cafes/kember-and-jones", publishedOn: "2016-01-01",
      observed: "4/5 stars. High-end café and bakery: platters of meat and cheese, cakes and home-roasted coffee; prices steep on pretty much everything, 'but you get what you pay for'.",
      summary: "A high-end café-bakery with its own roast. Expensive across the board, but worth it.",
      rating: explicit("4/5", 8), coffee5: 4, vibe5: 4, evidence: { roasterCheck: "match", corroboration: 1 }, notes: PH,
    }),
    review({
      key: "sqm-kember-jones", sourceId: "squaremeal", venueSlug: "kember-jones-glasgow", venueLabel: "Kember & Jones, Byres Road",
      url: "https://www.squaremeal.co.uk/restaurants/kember-jones_1217", publishedOn: "2019-01-01",
      observed: "Review: the signature espresso-blend coffee is very good too.",
      summary: "The signature espresso blend is very good.",
      rating: inferred(7.5, "'Very good' coffee."), coffee5: 4, vibe5: 4, evidence: { corroboration: 1 }, notes: PH,
    }),

    // ── Papercup ────────────────────────────────────────────────────────────
    review({
      key: "to-papercup", sourceId: "time-out", venueSlug: "papercup-glasgow", venueLabel: "Papercup Coffee Company, Great Western Road",
      url: "https://www.timeout.com/glasgow/restaurants-and-cafes/papercup", publishedOn: "2016-01-01",
      observed: "4/5 stars. 'A coffee shop for die-hard java addicts', selling its own-roasted beans by the bag and running coffee masterclasses.",
      summary: "A shop for die-hard coffee fans: own-roasted beans by the bag, and masterclasses too.",
      rating: explicit("4/5", 8), coffee5: 5, vibe5: 3, evidence: { roasterCheck: "match", corroboration: 2 }, notes: PH,
    }),
    review({
      key: "bcs-papercup-2014", sourceId: "brians-coffee-spot", venueSlug: "papercup-glasgow", venueLabel: "Papercup Coffee Company, Great Western Road",
      url: "https://www.brian-coffee-spot.com/2014/07/31/papercup-coffee-co", publishedOn: "2014-07-31",
      observed: "Post: a couple of tables do battle with the heavy traffic outside; limited seating.",
      summary: "Tiny, with a couple of pavement tables facing the traffic, but worth the stop.",
      rating: inferred(7.5, "Featured positively; the blog writes up places it recommends."), coffee5: 4, vibe5: 3,
      evidence: { corroboration: 2 },
    }),
    review({
      key: "civ-papercup", sourceId: "civilian-glasgow", venueSlug: "papercup-glasgow", venueLabel: "Papercup Coffee Company, Great Western Road",
      url: "https://civilianglobal.com/food-and-drink/what-we-like-about-papercup-coffee-company-glasgow/", publishedOn: "2019-01-01",
      observed: "Feature 'What we like about Papercup Coffee Company, Glasgow': sells beans from Workshop and Square Mile alongside its own blends.",
      summary: "Plenty to like, including a shelf of Workshop and Square Mile beans beside the house blends.",
      rating: inferred(7.5, "Positive feature."), coffee5: 4, vibe5: 4, evidence: { corroboration: 2 }, notes: PH,
    }),

    // ── Laboratorio Espresso ────────────────────────────────────────────────
    review({
      key: "vs-laboratorio-espresso", sourceId: "visitscotland", venueSlug: "laboratorio-espresso-glasgow", venueLabel: "Laboratorio Espresso, Glasgow",
      url: "https://www.visitscotland.com/places-to-go/glasgow/things-to-do/best-coffee-shops", publishedOn: "2024-01-01",
      observed: "Best coffee shops in Glasgow guide: frequently cited as one of the best places for a good brew in Glasgow.",
      summary: "Frequently cited as one of Glasgow's best places for a good brew.",
      rating: inferred(8, "Best-of-city inclusion."), coffee5: 5, vibe5: 4, evidence: { specificity: "low" }, notes: PH,
    }),
    review({
      key: "to-brew-lab", sourceId: "time-out", venueSlug: "brew-lab-edinburgh", venueLabel: "Brew Lab, South College Street",
      url: "https://www.timeout.com/edinburgh/restaurants-and-cafes/brew-lab", publishedOn: "2014-01-01",
      observed: "Listing: a likely candidate for cracking the science of a great cup; praises the filter coffees and espresso blends.",
      summary: "Serious about the science of brewing, with strong filter and espresso.",
      rating: inferred(8, "Strong critic praise of the coffee."), coffee5: 4, vibe5: 4, notes: PH,
    }),
    review({
      key: "bcg-brew-lab", sourceId: "best-coffee-guide", venueSlug: "brew-lab-edinburgh", venueLabel: "Brew Lab, South College Street",
      url: "https://bestcoffee.guide/cafe/brew-lab-coffee-gb-4390", publishedOn: "2018-01-01",
      observed: "Editor's listing: bright spot forever experimenting with how much can be extracted from coffee.",
      summary: "Bright, experimental brew bar always pushing extraction further.",
      rating: inferred(7.5, "Positive editorial listing."), coffee5: 4, vibe5: 4, evidence: { corroboration: 2 }, notes: PH,
    }),
    review({
      key: "batch100-2026-lowdown", sourceId: "batch-coffee-club", venueSlug: "lowdown-george-street", venueLabel: "Lowdown, Edinburgh",
      url: "https://batchcoffee.co.uk/stories/best-coffee-shop-uk/", publishedOn: "2026-01-01",
      observed: "2026 top-100 UK coffee shops (the retailer's opinion): Lowdown, Edinburgh at #18.",
      summary: "Number 18 on a 2026 top-100 of UK coffee shops.",
      rating: inferred(8.5, "Top-20 placing in a national top-100."), coffee5: 5, vibe5: 4, evidence: { specificity: "low", corroboration: 3 }, notes: "Publication date approximate.",
    }),
    review({
      key: "to-cottonrake", sourceId: "time-out", venueSlug: "cottonrake-bakery-glasgow", venueLabel: "Cottonrake, Glasgow",
      url: "https://www.timeout.com/glasgow/restaurants-and-cafes/cottonrake", publishedOn: "2018-01-01",
      observed: "Review rated 4/5: small, but great pastries and coffee make it a popular takeaway.",
      summary: "Tiny, but the great pastries and coffee keep the takeaway queue going.",
      rating: explicit("4/5", 8), coffee5: 4, vibe5: 3, notes: PH,
    }),
    review({
      key: "list-milkman", sourceId: "the-list", venueSlug: "milkman-cockburn-street", venueLabel: "The Milkman, Cockburn Street",
      url: "https://list.co.uk/eat-drink/the-milkman-coffee-125", publishedOn: "2019-01-01",
      observed: "Listing: stripped-back walls, knowledgeable friendly baristas; rotating roasts, commonly Obadiah and Dear Green.",
      summary: "Knowledgeable baristas pouring rotating Scottish roasts in a stripped-back Old Town room.",
      rating: inferred(7.5, "Positive editorial listing."), coffee5: 4, vibe5: 4, evidence: { corroboration: 1 }, notes: PH,
    }),
    review({
      key: "skinny-2026-cairngorm-melville", sourceId: "the-skinny", venueSlug: "cairngorm-melville-place", venueLabel: "Cairngorm Coffee, Melville Place",
      url: "https://www.theskinny.co.uk/travel/features/edinburgh-coffee-guide-2026", publishedOn: "2026-07-16",
      observed: "Guide to Edinburgh's coffee shops (2026): bright West End corner café serving sweet treats, toasties and coffee from its own roastery.",
      summary: "Picked for The Skinny's 2026 Edinburgh coffee guide: house-roasted coffee in a bright corner café.",
      rating: inferred(8, "Included in a curated best-of list."), coffee5: 4, vibe5: 4, evidence: { roasterCheck: "match", corroboration: 2 },
    }),
    review({
      key: "bcg-cairngorm-melville", sourceId: "best-coffee-guide", venueSlug: "cairngorm-melville-place", venueLabel: "Cairngorm Coffee, Melville Place",
      url: "https://www.bestcoffee.guide/cafe/cairngorm-coffee-co-gb-4093", publishedOn: "2019-01-01",
      observed: "Editor's review: the Melville Place site is bright, open and spacious next to the cosy original; good for working.",
      summary: "Bright, spacious sibling to the original, and a good place to work over a coffee.",
      rating: inferred(7.5, "Positive editorial review."), coffee5: 4, vibe5: 4, evidence: { corroboration: 1 }, notes: PH,
    }),
    review({
      key: "ect-machina", sourceId: "european-coffee-trip", venueSlug: "machina-edinburgh", venueLabel: "Machina Coffee, Edinburgh",
      url: "https://europeancoffeetrip.com/edinburgh/", publishedOn: "2026-01-01",
      observed: "Machina Coffee, Edinburgh listed in the site's city specialty coffee guide.",
      summary: "Listed among the city's best specialty cafés.",
      rating: inferred(8, "Included in a curated specialty guide."), coffee5: 4, vibe5: 4, evidence: { specificity: "low", corroboration: 2, venueMatch: "branch_unverified" }, notes: PH,
    }),
    review({
      key: "ect-milkman", sourceId: "european-coffee-trip", venueSlug: "milkman-cockburn-street", venueLabel: "The Milkman, Edinburgh",
      url: "https://europeancoffeetrip.com/edinburgh/", publishedOn: "2026-01-01",
      observed: "The Milkman, Edinburgh listed in the site's city specialty coffee guide.",
      summary: "Listed among the city's best specialty cafés.",
      rating: inferred(8, "Included in a curated specialty guide."), coffee5: 4, vibe5: 4, evidence: { specificity: "low", corroboration: 2, venueMatch: "branch_unverified" }, notes: PH,
    }),
    review({
      key: "bcs-laboratorio-2014", sourceId: "brians-coffee-spot", venueSlug: "laboratorio-espresso-glasgow", venueLabel: "Laboratorio Espresso, Glasgow",
      url: "https://www.brian-coffee-spot.com/2014/08/04/laboratorio-espresso", publishedOn: "2014-08-04",
      observed: "Post: a Honduran single-origin double espresso, carefully made; rotating guest roasters alongside the house blend (later switched from Dear Green to Has Bean).",
      summary: "Carefully made single-origin espresso, with guest roasters rotating through.",
      rating: inferred(7.5, "Featured positively; the blog writes up places it recommends."), coffee5: 4, vibe5: 4, evidence: { corroboration: 1 },
    }),
  ],
};
