// Candidates from smaller UK cities and towns (December 2026 expansion).

import { bcsUk2026, explicit, inferred, review, venue, type CityData } from "./helpers";

const PH = "Publication date not visible; placeholder date.";
const W100 = "https://www.timeout.com/uk/news/two-uk-coffee-shops-best-cafes-in-the-world-2026-021726";

export const REGIONS: CityData = {
  venues: [
    venue({ slug: "waylands-yard-worcester", name: "Wayland's Yard", address_line1: "6 Foregate Street", city: "Worcester", postcode: "WR1 1DB", roasters: [], brew_methods: ["espresso", "filter"], notes: "Worcester brunch and specialty coffee café; a sister site is in Birmingham." }),
    venue({ slug: "lagom-newcastle", name: "Lagom Coffee Bar", address_line1: "8 Taylors Court, Monk Street", city: "Newcastle upon Tyne", postcode: "NE1 5XD", roasters: [], brew_methods: ["espresso", "filter"], notes: "Scandinavian-leaning coffee bar near Newcastle's Stephenson Quarter." }),
    venue({ slug: "mec-coffee-cardiff", name: "Mec Coffee", address_line1: "130 Crwys Road", city: "Cardiff", postcode: "CF24 4NR", roasters: [], brew_methods: ["espresso", "filter"], notes: "Cathays coffee and natural-wine shop; moved from Castle Arcade." }),
    venue({ slug: "titch-kilmarnock", name: "Titch Coffee House", address_line1: "57 Titchfield Street", city: "Kilmarnock", postcode: "KA1 1QS", roasters: [], brew_methods: ["espresso"], notes: "Small Kilmarnock coffee house." }),
    venue({ slug: "ottoman-coffeehouse-glasgow", name: "Ottoman Coffeehouse", address_line1: "73 Berkeley Street", city: "Glasgow", postcode: "G3 7DX", roasters: [], brew_methods: ["espresso", "filter", "turkish"], notes: "West End coffeehouse inspired by Istanbul's coffee houses, founded by two brothers." }),
    venue({ slug: "birch-portree", name: "Birch", address_line1: "Bayfield Road", city: "Portree", postcode: "IV51 9EL", roasters: ["Birch"], brew_methods: ["espresso", "filter"], notes: "Isle of Skye café roasting its own beans since 2021." }),
  ],
  candidates: [
    bcsUk2026("waylands-yard-worcester", "Wayland's Yard (Worcester)", "Worcester's entry on the 2026 national top-44 list, picked out by Time Out as proof the list reaches beyond the big cities."),
    bcsUk2026("lagom-newcastle", "Lagom Coffee Bar (Newcastle)", "Newcastle's entry on the 2026 national top-44 list."),
    bcsUk2026("mec-coffee-cardiff", "Mec Coffee (Cardiff)", "Cardiff's entry on the 2026 national top-44 list."),
    bcsUk2026("titch-kilmarnock", "Titch Coffee (Kilmarnock)", "On the 2026 national top-44 list; Time Out singles it out as a small-town pick."),

    review({
      key: "w100-2026-ottoman", sourceId: "worlds-100-best", venueSlug: "ottoman-coffeehouse-glasgow", venueLabel: "Ottoman Coffeehouse, Glasgow",
      url: W100, publishedOn: "2026-02-17",
      observed: "Time Out (Feb 2026): Ottoman Coffeehouse ranked 38th in the World's 100 Best Coffee Shops 2026, one of two UK entries; started by two brothers and inspired by Istanbul coffee shops.",
      summary: "Ranked 38th in the world for 2026, the higher of only two UK entries.",
      rating: explicit("#38, World's 100 Best Coffee Shops 2026", 9.5), coffee5: 5, vibe5: 5, evidence: { corroboration: 2 },
    }),
    review({
      key: "inf-ottoman-glasgow", sourceId: "the-infatuation", venueSlug: "ottoman-coffeehouse-glasgow", venueLabel: "Ottoman Coffeehouse, Glasgow",
      url: "https://www.theinfatuation.com/glasgow/reviews/ottoman-coffeehouse", publishedOn: "2024-01-01",
      observed: "Review praises the filter coffee and calls it one of the most unusual spots in Glasgow for black coffee.",
      summary: "One of Glasgow's most distinctive places for black coffee, with a standout filter.",
      rating: inferred(8.5, "Glowing write-up."), coffee5: 5, vibe5: 5, evidence: { corroboration: 1 }, notes: PH,
    }),
    review({
      key: "w100-2026-birch", sourceId: "worlds-100-best", venueSlug: "birch-portree", venueLabel: "Birch, Portree",
      url: W100, publishedOn: "2026-02-17",
      observed: "Time Out (Feb 2026): Birch, launched in Portree in 2020, ranked 50th in the World's 100 Best Coffee Shops 2026; Yahoo News UK reports the same.",
      summary: "Ranked 50th in the world for 2026, one of only two UK coffee shops on the list.",
      rating: explicit("#50, World's 100 Best Coffee Shops 2026", 9), coffee5: 5, vibe5: 5, evidence: { corroboration: 2 },
    }),
    review({
      key: "fe-birch-portree", sourceId: "foodie-explorers", venueSlug: "birch-portree", venueLabel: "Birch, Portree",
      url: "https://foodieexplorers.co.uk/?p=121769", publishedOn: "2023-01-01",
      observed: "Post title: 'A haven for coffee lovers in Portree on the Isle of Skye'.",
      summary: "A haven for coffee lovers on Skye.",
      rating: inferred(8, "Enthusiastic headline."), coffee5: 5, vibe5: 4,
      evidence: { provenance: "verbatim_caption", specificity: "low", corroboration: 1 }, notes: PH,
    }),
    review({
      key: "mapstr-user-birch", sourceId: "mapstr-user", venueSlug: "birch-portree", venueLabel: "Birch, Portree",
      url: "https://mapstr.com/place/E3QOkrxYf7", publishedOn: "2025-01-01",
      observed: "Public map note: 'Sleek modern aesthetic, but overpriced and meh coffee'.",
      summary: "Anonymous note finding the coffee overpriced and unremarkable.",
      rating: inferred(4, "Negative one-liner."), coffee5: 2, vibe5: 4, evidence: { specificity: "low" }, notes: PH,
    }),
    review({
      key: "sprudge-mec-coffee", sourceId: "sprudge", venueSlug: "mec-coffee-cardiff", venueLabel: "Mec Coffee, Cardiff",
      url: "https://sprudge.com/in-cardiff-mec-coffee-offers-accessibly-beautiful-coffee-with-a-splash-of-wine-on-the-side-175522.html", publishedOn: "2022-01-01",
      observed: "Feature headline: 'In Cardiff, Mec Coffee Offers Accessibly Beautiful Coffee With A Splash Of Wine On The Side'.",
      summary: "Beautiful coffee made approachable, with natural wine on the side.",
      rating: inferred(8, "'Accessibly beautiful coffee'."), coffee5: 5, vibe5: 4,
      evidence: { provenance: "verbatim_caption", specificity: "low", corroboration: 1 }, notes: PH,
    }),
    review({
      key: "ln-lagom-newcastle", sourceId: "living-north", venueSlug: "lagom-newcastle", venueLabel: "Lagom Coffee Bar, Newcastle",
      url: "https://www.livingnorth.com/article/newest-destination-coffee-lovers-newcastle", publishedOn: "2023-01-01",
      observed: "Article titled 'Newest destination for coffee lovers in Newcastle' (about Lagom, which took over the former Canny Goat site).",
      summary: "Introduced as Newcastle's newest destination for coffee lovers.",
      rating: inferred(7.5, "Positive opening feature."), coffee5: 4, vibe5: 4,
      evidence: { provenance: "verbatim_caption", specificity: "low", corroboration: 1 }, notes: PH,
    }),
    review({
      key: "ct-tamper-sellers-wheel", sourceId: "creative-tourist", venueSlug: "tamper-sellers-wheel", venueLabel: "Tamper Sellers Wheel, Sheffield",
      url: "https://creativetourist.com/venue/sellers-wheel", publishedOn: "2018-01-01",
      observed: "Review: 'all the right ingredients – great coffee, good food'; 'where Sellers Wheel falls down is in its setting' - the reviewer felt cold in the space.",
      summary: "Great coffee and good food; let down by a chilly, uncomfortable room.",
      rating: inferred(7, "Strong coffee verdict, setting criticised."), coffee5: 5, vibe5: 2, evidence: { specificity: "high", corroboration: 1 }, notes: PH,
    }),
    review({
      key: "skinny-machina-brougham", sourceId: "the-skinny", venueSlug: "machina-edinburgh", venueLabel: "Machina Espresso, Brougham Place",
      url: "https://www.theskinny.co.uk/whats-on/edinburgh/restaurants/machina-espresso", publishedOn: "2019-01-01",
      observed: "Listing: since opening in 2013, Machina Espresso's reputation as one of Edinburgh's finest purveyors of coffee has continued to grow, enough to open a second branch on Nicolson Street.",
      summary: "One of Edinburgh's finest coffee bars, with a reputation that has grown since 2013 and earned it a second site.",
      rating: inferred(8.5, "'One of Edinburgh's finest'."), coffee5: 5, vibe5: 4, evidence: { corroboration: 2 }, notes: PH,
    }),
  ],
};
