// Leeds, Birmingham and other Northern/Midlands candidates (December 2026 expansion).

import { explicit, inferred, review, venue, type CityData } from "./helpers";

const PH = "Publication date not visible; placeholder date.";

export const NORTH_MIDLANDS: CityData = {
  venues: [
    venue({ slug: "laynes-espresso-leeds", name: "Laynes Espresso", address_line1: "16 New Station Street", city: "Leeds", postcode: "LS1 5DL", roasters: ["Square Mile"], brew_methods: ["espresso", "filter"], notes: "A minute from Leeds station; serving speciality coffee since 2011." }),
    venue({ slug: "mrs-athas-leeds", name: "Mrs Atha's", address_line1: "18 Central Road", city: "Leeds", postcode: "LS1 6DE", roasters: [], brew_methods: ["espresso"], notes: "Independent coffee shop off Briggate known for all-day breakfasts." }),
    venue({ slug: "six-eight-kafe-millennium-point", name: "6/8 Kafé", address_line1: "Millennium Point, Curzon Street", city: "Birmingham", postcode: "B4 7XG", roasters: ["Has Bean"], brew_methods: ["espresso", "filter"], notes: "The surviving 6/8 Kafé; the original Temple Row shop closed in 2017." }),
  ],
  candidates: [
    // ── Laynes Espresso ─────────────────────────────────────────────────────
    review({
      key: "to-laynes-espresso", sourceId: "time-out", venueSlug: "laynes-espresso-leeds", venueLabel: "Laynes Espresso, Leeds",
      url: "https://www.timeout.com/leeds/restaurants-and-cafes/laynes-espresso", publishedOn: "2017-01-01",
      observed: "5/5 stars. 'The decor may be minimal and the space small, but the coffee is excellent'; house espresso roasted in London.",
      summary: "Top marks: a small, minimal room, but excellent coffee.",
      rating: explicit("5/5", 9.5), coffee5: 5, vibe5: 3, evidence: { corroboration: 2 }, notes: PH,
    }),
    review({
      key: "bcg-laynes-espresso", sourceId: "best-coffee-guide", venueSlug: "laynes-espresso-leeds", venueLabel: "Laynes Espresso, Leeds",
      url: "https://www.bestcoffee.guide/cafe/laynes-espresso-gb-4451", publishedOn: "2023-01-01",
      observed: "Listing: a destination café for visitors; no more than a minute's walk from Leeds' mainline station, so it can get very busy.",
      summary: "A destination for visiting coffee drinkers, a minute from the station, and busy because of it.",
      rating: inferred(8, "Called a destination café."), coffee5: 5, vibe5: 3, evidence: { corroboration: 2 }, notes: PH,
    }),
    review({
      key: "bcs-laynes-2014", sourceId: "brians-coffee-spot", venueSlug: "laynes-espresso-leeds", venueLabel: "Laynes Espresso, Leeds",
      url: "https://www.brian-coffee-spot.com/2014/10/27/laynes-espresso-new-station-street", publishedOn: "2014-10-27",
      observed: "Post: has been serving fine Square Mile coffee to the folks of Leeds since 2011.",
      summary: "Serving fine Square Mile coffee to Leeds since 2011.",
      rating: inferred(8, "'Fine' coffee; positive feature."), coffee5: 5, vibe5: 4,
      evidence: { roasterCheck: "match", corroboration: 2 },
    }),

    // ── Mrs Atha's ──────────────────────────────────────────────────────────
    review({
      key: "to-mrs-athas", sourceId: "time-out", venueSlug: "mrs-athas-leeds", venueLabel: "Mrs Atha's, Leeds",
      url: "https://www.timeout.com/leeds/restaurants-and-cafes/mrs-athas", publishedOn: "2017-01-01",
      observed: "'It may be primarily known as an independent coffee haunt, but Mrs Atha's dishes up some of the finest breakfasts in the city'; behind House of Fraser off Briggate.",
      summary: "Best known as an independent coffee haunt, with some of the city's finest breakfasts too.",
      rating: inferred(7.5, "Positive; coffee reputation implied."), coffee5: 4, vibe5: 4, evidence: { corroboration: 1 }, notes: PH,
    }),
    review({
      key: "lbu-mrs-athas-2019", sourceId: "leeds-beckett-student-blog", venueSlug: "mrs-athas-leeds", venueLabel: "Mrs Atha's, Leeds",
      url: "https://www.leedsbeckett.ac.uk/blogs/student-blog-squad/2019/04/the-best-independent-coffee-shops-in-leeds/", publishedOn: "2019-04-01",
      observed: "Student blog 'The best independent coffee shops in Leeds' lists Mrs Atha's, Central Road, LS1 6DE.",
      summary: "Picked as one of Leeds' best independent coffee shops.",
      rating: inferred(7.5, "Best-of list inclusion."), coffee5: 4, vibe5: 4, evidence: { specificity: "low", corroboration: 1 },
    }),

    // ── 6/8 Kafé ────────────────────────────────────────────────────────────
    review({
      key: "bcs-six-eight-millennium-2015", sourceId: "brians-coffee-spot", venueSlug: "six-eight-kafe-millennium-point", venueLabel: "6/8 Kafé, Millennium Point",
      url: "https://www.brian-coffee-spot.com/2015/09/17/68-kafe-millennium-point", publishedOn: "2015-09-17",
      observed: "Post: a speciality coffee shop in a mass-market setting; Has Bean-based.",
      summary: "Proper speciality coffee (Has Bean) in an unlikely, mass-market setting.",
      rating: inferred(7.5, "Featured positively; the blog writes up places it recommends."), coffee5: 4, vibe5: 3,
      evidence: { roasterCheck: "match" },
    }),
  ],
};
