// Bristol candidates (December 2026 expansion).

import { explicit, inferred, review, venue, type CityData } from "./helpers";

const PH = "Publication date not visible; placeholder date.";

export const BRISTOL: CityData = {
  venues: [
    venue({ slug: "little-victories-bristol", name: "Little Victories", address_line1: "7 Gaol Ferry Steps, Wapping Wharf", city: "Bristol", postcode: "BS1 6WE", roasters: ["Clifton"], brew_methods: ["espresso", "filter"], notes: "Wapping Wharf sister café to Small Street Espresso." }),
  ],
  candidates: [
    // ── Full Court Press (seed) ─────────────────────────────────────────────
    review({
      key: "to-full-court-press", sourceId: "time-out", venueSlug: "full-court-press-bristol", venueLabel: "Full Court Press, Broad Street",
      url: "https://www.timeout.com/bristol/restaurants/full-court-press", publishedOn: "2016-01-01",
      observed: "5/5 stars. A rotating menu of complex coffees aimed at serious coffee drinkers; opened in 2012 and, with Small St. Espresso, helped usher in Bristol's coffee revolution.",
      summary: "Top marks: a rotating list of complex coffees for serious drinkers, from one of the cafés that started Bristol's coffee revolution.",
      rating: explicit("5/5", 9.5), coffee5: 5, vibe5: 4, evidence: { specificity: "high", corroboration: 3 }, notes: PH,
    }),
    review({
      key: "b247-full-court-press-2014", sourceId: "bristol247", venueSlug: "full-court-press-bristol", venueLabel: "Full Court Press, Broad Street",
      url: "https://www.bristol247.com/food-and-drink/cafes/full-court-press/", publishedOn: "2014-01-01",
      observed: "Review: the flat white a near-perfect balance of technique and craft; a marvellous addition to Bristol's increasingly sophisticated coffee options.",
      summary: "A near-perfect flat white, technique and craft in balance. A marvellous addition to the city.",
      rating: inferred(9, "'Near-perfect' flat white."), coffee5: 5, vibe5: 4, evidence: { specificity: "high", corroboration: 3 },
    }),
    review({
      key: "bb-full-court-press-2015", sourceId: "bristol-bites", venueSlug: "full-court-press-bristol", venueLabel: "Full Court Press, Broad Street",
      url: "https://www.bristolbites.co.uk/2015/05/06/full-court-press-broad-street-review/", publishedOn: "2015-05-06",
      observed: "Review (Will Pearce): praises the coffee and the service; among the area's coffee houses it 'might just be the daddy of them all'.",
      summary: "Excellent coffee and service; possibly the best of the city's coffee houses.",
      rating: inferred(9, "'The daddy of them all'."), coffee5: 5, vibe5: 4, evidence: { corroboration: 3 },
      notes: "Dates the Broad Street site to 2013, against Time Out's 2012; minor.",
    }),
    review({
      key: "bcg-full-court-press", sourceId: "best-coffee-guide", venueSlug: "full-court-press-bristol", venueLabel: "Full Court Press, Broad Street",
      url: "https://www.bestcoffee.guide/pages/cafe-full-court-press-gb-4271", publishedOn: "2023-01-01",
      observed: "Listing: a staple of Bristol's coffee scene; coffee changed regularly using speciality roasters such as Roundhill and Square Mile.",
      summary: "A staple of the Bristol scene, rotating roasters such as Round Hill and Square Mile.",
      rating: inferred(8, "Guide calls it a staple."), coffee5: 5, vibe5: 4,
      evidence: { roasterCheck: "match", corroboration: 3 }, notes: PH,
    }),

    // ── Little Victories ────────────────────────────────────────────────────
    review({
      key: "bcs-little-victories-2017", sourceId: "brians-coffee-spot", venueSlug: "little-victories-bristol", venueLabel: "Little Victories, Wapping Wharf",
      url: "https://www.brian-coffee-spot.com/2017/01/05/little-victories", publishedOn: "2017-01-05",
      observed: "Post: all the coffee is from local roaster Clifton Coffee; sister café to Small Street Espresso.",
      summary: "Small Street Espresso's harbourside sibling, pouring Clifton Coffee throughout.",
      rating: inferred(7.5, "Featured positively; the blog writes up places it recommends."), coffee5: 4, vibe5: 4,
      evidence: { roasterCheck: "match" },
    }),
    review({
      key: "pg-user-little-victories", sourceId: "pubs-galore-user", venueSlug: "little-victories-bristol", venueLabel: "Little Victories, Wapping Wharf",
      url: "https://www.pubsgalore.co.uk/pubreviews/84842/", publishedOn: "2017-01-01",
      observed: "User review: the coffee is nice but 'not up to the professional artisans level'; site average 6/10.",
      summary: "Single user review: decent coffee, not at artisan level.",
      rating: inferred(6, "Site average 6/10."), coffee5: 3, vibe5: 3, evidence: { specificity: "low" }, notes: PH,
    }),
  ],
};
