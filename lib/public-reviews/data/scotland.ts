// Edinburgh and Glasgow candidates (December 2026 expansion).

import { inferred, review, venue, type CityData } from "./helpers";

const PH = "Publication date not visible; placeholder date.";

export const SCOTLAND: CityData = {
  venues: [
    venue({ slug: "fortitude-york-place", name: "Fortitude Coffee", address_line1: "3C York Place", city: "Edinburgh", postcode: "EH1 3EB", roasters: ["Fortitude"], brew_methods: ["espresso", "filter"], notes: "Up a short flight of steps on York Place; branches in Stockbridge and Newington." }),
    venue({ slug: "lowdown-george-street", name: "Lowdown Coffee", address_line1: "40 George Street", city: "Edinburgh", postcode: "EH2 2LE", roasters: [], brew_methods: ["espresso", "filter"], notes: "Basement café reached via a narrow courtyard off George Street." }),
    venue({ slug: "artisan-roast-broughton", name: "Artisan Roast", address_line1: "57 Broughton Street", city: "Edinburgh", postcode: "EH1 3RJ", roasters: ["Artisan Roast"], brew_methods: ["espresso", "filter"], notes: "One of Edinburgh's first speciality roaster-cafés." }),
    venue({ slug: "laboratorio-espresso-glasgow", name: "Laboratorio Espresso", address_line1: "93 West Nile Street", city: "Glasgow", postcode: "G1 2SH", roasters: [], brew_methods: ["espresso", "filter"], notes: "City-centre espresso bar on West Nile Street." }),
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

    // ── Laboratorio Espresso ────────────────────────────────────────────────
    review({
      key: "vs-laboratorio-espresso", sourceId: "visitscotland", venueSlug: "laboratorio-espresso-glasgow", venueLabel: "Laboratorio Espresso, Glasgow",
      url: "https://www.visitscotland.com/places-to-go/glasgow/things-to-do/best-coffee-shops", publishedOn: "2024-01-01",
      observed: "Best coffee shops in Glasgow guide: frequently cited as one of the best places for a good brew in Glasgow.",
      summary: "Frequently cited as one of Glasgow's best places for a good brew.",
      rating: inferred(8, "Best-of-city inclusion."), coffee5: 5, vibe5: 4, evidence: { specificity: "low" }, notes: PH,
    }),
  ],
};
