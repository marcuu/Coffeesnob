// Bristol candidates (December 2026 expansion).

import { bcsUk2026, explicit, inferred, review, venue, type CityData } from "./helpers";

const PH = "Publication date not visible; placeholder date.";

export const BRISTOL: CityData = {
  venues: [
    venue({ slug: "little-victories-bristol", name: "Little Victories", address_line1: "7 Gaol Ferry Steps, Wapping Wharf", city: "Bristol", postcode: "BS1 6WE", roasters: ["Clifton"], brew_methods: ["espresso", "filter"], notes: "Wapping Wharf sister café to Small Street Espresso." }),
    venue({ slug: "sweven-north-street", name: "Sweven Coffee", address_line1: "12 North Street", city: "Bristol", postcode: "BS3 1HT", roasters: [], brew_methods: ["espresso", "filter"], notes: "Bedminster specialty café with rotating roasts and home-baked cakes." }),
    venue({ slug: "wogan-clement-street", name: "Wogan Coffee Roastery & Brew Bar", address_line1: "2-11 Clement Street", city: "Bristol", postcode: "BS2 9EQ", roasters: ["Wogan"], brew_methods: ["espresso", "filter"], notes: "Family roaster founded 1970, brew bar at the roastery." }),
    venue({ slug: "dareshack-wine-street", name: "Dareshack", address_line1: "Vintry Building, Wine Street", city: "Bristol", postcode: "BS1 2BD", roasters: ["Triple Co"], brew_methods: ["espresso"], notes: "Large coffee bar and concept space; Triple Dare house blend." }),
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
    bcsUk2026("greytone-bristol", "Greytone (Bristol)", "One of four Bristol shops on the 2026 national top-44 list."),
    bcsUk2026("sweven-north-street", "Sweven (Bristol)", "One of four Bristol shops on the 2026 national top-44 list."),
    bcsUk2026("wogan-clement-street", "Wogan Coffee (Bristol)", "Its roastery brew bar is one of four Bristol entries on the 2026 national top-44 list."),
    bcsUk2026("dareshack-wine-street", "Dareshack (Bristol)", "One of four Bristol shops on the 2026 national top-44 list."),
    review({
      key: "bp-sweven", sourceId: "bristol-post", venueSlug: "sweven-north-street", venueLabel: "Sweven, North Street",
      url: "https://www.inkl.com/news/the-new-north-street-cafe-serving-possibly-the-best-coffee-anywhere-in-bristol", publishedOn: "2024-01-01",
      observed: "Headline and article: the new North Street café serving possibly the best coffee anywhere in Bristol.",
      summary: "Hailed on opening as possibly the best coffee anywhere in Bristol.",
      rating: inferred(8.5, "Headline verdict ranks it at the top of the city."), coffee5: 5, vibe5: 4, evidence: { corroboration: 2 }, notes: PH,
    }),
    review({
      key: "ect-sweven", sourceId: "european-coffee-trip", venueSlug: "sweven-north-street", venueLabel: "Sweven, Bristol",
      url: "https://europeancoffeetrip.com/cafe/sweven/", publishedOn: "2024-01-01",
      observed: "Guide listing for Sweven among recommended specialty cafés.",
      summary: "Listed among recommended specialty cafés in Bristol.",
      rating: inferred(8, "Included in a curated specialty guide."), coffee5: 4, vibe5: 4, evidence: { specificity: "low", corroboration: 2 }, notes: PH,
    }),
    review({
      key: "ect-wogan", sourceId: "european-coffee-trip", venueSlug: "wogan-clement-street", venueLabel: "Wogan Coffee, Bristol",
      url: "https://europeancoffeetrip.com/?p=33923", publishedOn: "2024-01-01",
      observed: "Guide listing for Wogan Coffee's brew bar among recommended specialty cafés.",
      summary: "Listed among recommended specialty cafés, serving its own long-established roasts.",
      rating: inferred(8, "Included in a curated specialty guide."), coffee5: 4, vibe5: 3, evidence: { specificity: "low", corroboration: 1, roasterCheck: "match" }, notes: PH,
    }),
    review({
      key: "ect-dareshack", sourceId: "european-coffee-trip", venueSlug: "dareshack-wine-street", venueLabel: "Dareshack, Bristol",
      url: "https://europeancoffeetrip.com/?p=32148", publishedOn: "2024-01-01",
      observed: "Guide listing for Dareshack among recommended specialty cafés.",
      summary: "Listed among recommended specialty cafés in central Bristol.",
      rating: inferred(8, "Included in a curated specialty guide."), coffee5: 4, vibe5: 4, evidence: { specificity: "low", corroboration: 1 }, notes: PH,
    }),
    review({
      key: "ect-small-street", sourceId: "european-coffee-trip", venueSlug: "small-street-bristol", venueLabel: "Small Street Espresso, Bristol",
      url: "https://europeancoffeetrip.com/bristol/", publishedOn: "2026-01-01",
      observed: "Small Street Espresso, Bristol listed in the site's city specialty coffee guide.",
      summary: "Listed among the city's best specialty cafés.",
      rating: inferred(8, "Included in a curated specialty guide."), coffee5: 4, vibe5: 4, evidence: { specificity: "low", corroboration: 2 }, notes: PH,
    }),
    review({
      key: "ect-greytone", sourceId: "european-coffee-trip", venueSlug: "greytone-bristol", venueLabel: "Greytone Coffee, Bristol",
      url: "https://europeancoffeetrip.com/bristol/", publishedOn: "2026-01-01",
      observed: "Greytone Coffee, Bristol listed in the site's city specialty coffee guide.",
      summary: "Listed among the city's best specialty cafés.",
      rating: inferred(8, "Included in a curated specialty guide."), coffee5: 4, vibe5: 4, evidence: { specificity: "low", corroboration: 2 }, notes: PH,
    }),
  ],
};
