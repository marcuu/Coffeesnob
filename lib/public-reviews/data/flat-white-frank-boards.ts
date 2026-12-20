// Flat White Frank's own city leaderboards ("FWF Top Flat Whites Leeds",
// "FWF Top 10 London" pages 1-2, "FWF Top 10 Manchester"), as of August 2026.
//
// Source: screenshots of his Instagram story highlights, supplied by the
// project owner. We read the exact boards, but the stories have no linkable
// URL, so provenance is `owner_screenshot` and the URL is his profile. Each
// board shows his most recent score where a shop was reviewed more than once.
//
// Six entries reuse keys of earlier Flat White Frank imports for the same
// venue (Nostos Battersea, Riffs, Grapefruit, Prufrock, and the relayed
// Rosslyn and Federal scores) so the live review is updated, not duplicated.

import type { CandidateReview } from "../dataset";
import { explicit, review, venue, type CityData } from "./helpers";

const PROFILE = "https://www.tiktok.com/@flatwhitefrank";

type Board = { title: string; postedOn: string };
const LEEDS: Board = { title: "FWF Top Flat Whites Leeds", postedOn: "2026-08-21" };
const LONDON_1: Board = { title: "FWF Top 10 London (page 1)", postedOn: "2026-08-28" };
const LONDON_2: Board = { title: "FWF Top 10 London (page 2)", postedOn: "2026-08-28" };
const MANCHESTER: Board = { title: "FWF Top 10 Manchester", postedOn: "2026-08-20" };

const BOARD_NOTE =
  "From an owner-supplied screenshot of Flat White Frank's Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.";

function board(
  b: Board,
  rank: number,
  slug: string,
  label: string,
  area: string,
  score: number,
  opts: { key?: string; decaf?: boolean; venueMatch?: "exact" | "branch_unverified"; note?: string } = {},
): CandidateReview {
  const drink = opts.decaf ? "decaf flat white" : "flat white";
  return review({
    key: opts.key ?? `fwf-board-${slug}`,
    sourceId: "flat-white-frank",
    venueSlug: slug,
    venueLabel: label,
    url: PROFILE,
    publishedOn: b.postedOn,
    observed: `${b.title}, as of August 2026: rank ${rank}, ${label.split(",")[0]}${opts.decaf ? " (decaf)" : ""} (${area}), ${score}/10.`,
    summary: `Ranked #${rank} on his ${b.title.replace(/ \(page \d\)/, "")} board with ${score}/10 for the ${drink}.`,
    rating: explicit(`${score}/10`, score),
    coffee5: score >= 8.5 ? 5 : score >= 7.5 ? 4 : 3,
    vibe5: 3,
    evidence: {
      provenance: "owner_screenshot",
      specificity: "low",
      venueMatch: opts.venueMatch ?? "exact",
    },
    notes: opts.note ? `${BOARD_NOTE} ${opts.note}` : BOARD_NOTE,
  });
}

export const FLAT_WHITE_FRANK_BOARDS: CityData = {
  venues: [
    // Leeds
    venue({ slug: "raw-coffee-mill-hill", name: "Raw Coffee", address_line1: "10 Mill Hill", city: "Leeds", postcode: "LS1 5DQ", roasters: ["Raw"], brew_methods: ["espresso", "filter"], notes: "Speciality shop and roastery near Leeds station." }),
    venue({ slug: "livetts-coffee-leeds", name: "Livett's Coffee Shop", address_line1: "6 St Peter's Square", city: "Leeds", postcode: "LS9 8AH", roasters: [], brew_methods: ["espresso"], notes: "Cultural Quarter coffee shop." }),
    venue({ slug: "miles-and-co-coffee-kirkgate", name: "Miles & Co Coffee", address_line1: "94 Kirkgate", city: "Leeds", postcode: "LS2 7DJ", roasters: [], brew_methods: ["espresso", "filter"], notes: "Moved from Kirkgate Market to Kirkgate." }),
    venue({ slug: "sonder-grand-arcade", name: "Sonder", address_line1: "27-28 Grand Arcade", city: "Leeds", postcode: "LS1 6PG", roasters: [], brew_methods: ["espresso"], notes: "Japanese-retro lifestyle store and cafe." }),
    // London
    venue({ slug: "colonna-smalls-leather-lane", name: "Colonna & Small's", address_line1: "96a Leather Lane", city: "London", postcode: "EC1N 7TX", roasters: ["Colonna"], brew_methods: ["espresso", "filter"], notes: "Colonna's London shop, near Farringdon." }),
    venue({ slug: "lodestar-coffee-clapton", name: "Lodestar Coffee", address_line1: "163 Clarence Road", city: "London", postcode: "E5 8EE", roasters: [], brew_methods: ["espresso", "filter"], notes: "Lower Clapton coffee shop." }),
    venue({ slug: "arabica-spitalfields", name: "% Arabica Spitalfields Market", address_line1: "2 Market Street", city: "London", postcode: "E1 6DT", roasters: ["% Arabica"], brew_methods: ["espresso", "filter"], notes: "Spitalfields Market branch." }),
    venue({ slug: "arabica-broadway-market", name: "% Arabica Broadway Market", address_line1: "33 Broadway Market", city: "London", postcode: "E8 4PH", roasters: ["% Arabica"], brew_methods: ["espresso", "filter"], notes: "UK flagship of % Arabica." }),
    venue({ slug: "nagare-carnaby", name: "Nagare Coffee Carnaby", address_line1: "2 Newburgh Street", city: "London", postcode: "W1F 7RD", roasters: [], brew_methods: ["espresso", "filter"], notes: "Nagare's second site, off Carnaby Street." }),
    venue({ slug: "door-coffee-bar-brixton", name: "Door Coffee Bar", address_line1: "244 Ferndale Road", city: "London", postcode: "SW9 8FR", roasters: ["Volcano", "Assembly"], brew_methods: ["espresso", "filter"], notes: "Brixton bar from Volcano Coffee Works and Assembly." }),
    venue({ slug: "allpress-dalston", name: "Allpress Espresso Roastery & Cafe", address_line1: "55 Dalston Lane", city: "London", postcode: "E8 2NG", roasters: ["Allpress"], brew_methods: ["espresso", "filter"], notes: "Allpress's London roastery cafe." }),
    venue({ slug: "running-late-coffee-mare-street", name: "Running Late Coffee", address_line1: "249b Mare Street", city: "London", postcode: "E8 3NS", roasters: [], brew_methods: ["espresso"], notes: "Takeaway hatch near London Fields, opened 2024." }),
    venue({ slug: "paradox-netil-market", name: "Paradox Design + Coffee", address_line1: "Unit A, Netil Market, 13-23 Westgate Street", city: "London", postcode: "E8 3RL", roasters: [], brew_methods: ["espresso", "filter"], notes: "Netil Market kiosk by London Fields." }),
    venue({ slug: "leighs-de-beauvoir", name: "Leigh's", address_line1: "One and a Half, Ardleigh Road", city: "London", postcode: "N1 4HS", roasters: [], brew_methods: ["espresso"], notes: "De Beauvoir cafe, opened January 2025." }),
    venue({ slug: "grind-spitalfields-market", name: "Grind Spitalfields Market", address_line1: "Old Spitalfields Market, Commercial Street", city: "London", postcode: "E1 6EW", roasters: ["Grind"], brew_methods: ["espresso"], notes: "Takeaway truck inside Old Spitalfields Market." }),
    venue({ slug: "colombian-coffee-company-soho", name: "The Colombian Coffee Company", address_line1: "22 Greek Street", city: "London", postcode: "W1D 4DY", roasters: ["The Colombian Coffee Company"], brew_methods: ["espresso", "filter"], notes: "Soho cafe of the Colombian-owned roaster." }),
    venue({ slug: "fuckoffee-bermondsey", name: "Fuckoffee", address_line1: "163-167 Bermondsey Street", city: "London", postcode: "SE1 3UW", roasters: [], brew_methods: ["espresso"], notes: "Long-running Bermondsey Street cafe." }),
    venue({ slug: "milk-run-tooting", name: "Milk Run", address_line1: "16-18 Ritherdon Road", city: "London", postcode: "SW17 8QD", roasters: [], brew_methods: ["espresso"], notes: "Bakery and coffee spin-off of Milk, Balham." }),
    venue({ slug: "wolfox-covent-garden", name: "Wolfox Speciality Coffee", address_line1: "19 Monmouth Street", city: "London", postcode: "WC2H 9DD", roasters: [], brew_methods: ["espresso", "filter"], notes: "Covent Garden branch." }),
    venue({ slug: "kiss-the-hippo-old-street", name: "Kiss the Hippo", address_line1: "145 City Road", city: "London", postcode: "EC1V 1AW", roasters: ["Kiss the Hippo"], brew_methods: ["espresso", "filter"], notes: "Old Street/Shoreditch branch." }),
    // Manchester
    venue({ slug: "artista-perfetto-ancoats", name: "Artista Perfetto", address_line1: "130 Oldham Road", city: "Manchester", postcode: "M4 6BG", roasters: [], brew_methods: ["espresso"], notes: "Small Ancoats coffee shop." }),
    venue({ slug: "fort-coffee-deansgate", name: "Fort Coffee", address_line1: "255 Deansgate", city: "Manchester", postcode: "M3 4EN", roasters: ["Fort"], brew_methods: ["espresso", "filter"], notes: "Roastery cafe in Deansgate Mews." }),
    venue({ slug: "pulp-coffee-noma", name: "Pulp Coffee", address_line1: "Sadler's Yard, Hanover Street", city: "Manchester", postcode: "M4 4AH", roasters: [], brew_methods: ["espresso", "filter"], notes: "Pop-up unit in NOMA." }),
    venue({ slug: "hikari-koffee-didsbury", name: "Hikari Koffee", address_line1: "2 Albert Hill Street", city: "Manchester", postcode: "M20 6RF", roasters: [], brew_methods: ["espresso"], notes: "Japanese-inspired kiosk in Didsbury Village." }),
    venue({ slug: "allpress-manchester-noma", name: "Allpress Espresso", address_line1: "Unit 3, Redfern Building, Dantzic Street", city: "Manchester", postcode: "M4 4AH", roasters: ["Allpress"], brew_methods: ["espresso", "filter"], notes: "Allpress's Manchester cafe and training hub." }),
    venue({ slug: "boxx2boxx-northenden", name: "Boxx2Boxx Coffee", address_line1: "399 Palatine Road", city: "Manchester", postcode: "M22 4JS", roasters: [], brew_methods: ["espresso"], notes: "Northenden cafe." }),
    venue({ slug: "pollen-bakery-ancoats", name: "Pollen Bakery", address_line1: "Cotton Field Wharf, 8 New Union Street", city: "Manchester", postcode: "M4 6FQ", roasters: ["Hasbean"], brew_methods: ["espresso", "filter"], notes: "Bakery and cafe by New Islington Marina." }),
    venue({ slug: "mancoco-hewitt-street", name: "ManCoCo", address_line1: "Arch 85, Hewitt Street", city: "Manchester", postcode: "M15 4GB", roasters: ["ManCoCo"], brew_methods: ["espresso", "filter"], notes: "Roastery and coffee bar in a railway arch behind Deansgate." }),
  ],
  candidates: [
    // Leeds
    board(LEEDS, 1, "raw-coffee-mill-hill", "Raw, Leeds", "City Centre", 9.1),
    board(LEEDS, 2, "livetts-coffee-leeds", "Livett's, Leeds", "Cultural Quarter", 8.4),
    board(LEEDS, 3, "north-star-leeds", "North Star, Leeds", "Leeds Docks", 8.3),
    board(LEEDS, 3, "kapow-thorntons-arcade", "Kapow, Leeds", "Thornton's Arcade", 8.3, { decaf: true }),
    board(LEEDS, 4, "laynes-espresso-leeds", "Laynes, Leeds", "City Centre", 8.1),
    board(LEEDS, 5, "miles-and-co-coffee-kirkgate", "Miles & Co, Leeds", "Kirkgate", 7.8),
    board(LEEDS, 6, "sonder-grand-arcade", "Sonder, Leeds", "Grand Arcade", 7, { decaf: true }),
    // London, page 1
    board(LONDON_1, 1, "nostos-battersea", "Nostos, Battersea", "Battersea", 9.6, {
      key: "fwf-nostos-battersea",
      note: "Earlier import: Jan 2026 press interviews (1News, RNZ/ODT) naming Nostos his best flat white so far.",
    }),
    board(LONDON_1, 2, "scenery-southwark", "Scenery, Southwark", "Southwark", 9.1),
    board(LONDON_1, 2, "colonna-smalls-leather-lane", "Colonna & Small's, Farringdon", "Farringdon", 9.1),
    board(LONDON_1, 3, "riffs-fulham", "Riffs, Fulham", "Fulham", 9, {
      key: "fwf-riffs-fulham",
      note: "Earlier import: TikTok caption calling it a good spot with good coffee; the board's later score replaces that inferred 6.5.",
    }),
    board(LONDON_1, 3, "lodestar-coffee-clapton", "Lodestar, Clapton", "Clapton", 9),
    board(LONDON_1, 3, "arabica-spitalfields", "Arabica, Spitalfields Market", "Spitalfields Market", 9),
    board(LONDON_1, 4, "rosslyn-queen-victoria-street", "Rosslyn, Mansion House", "Mansion House", 8.8, {
      key: "fwf-relay-rosslyn-queen-victoria-street",
      note: "Matches the 8.8 the project owner relayed earlier; the board confirms the Mansion House branch.",
    }),
    board(LONDON_1, 4, "nagare-carnaby", "Nagare, Carnaby Street", "Carnaby Street", 8.8),
    board(LONDON_1, 4, "nostos-st-james", "Nostos, Westminster", "Westminster", 8.8, {
      venueMatch: "branch_unverified",
      note: "Board says Westminster; mapped to the St James's branch.",
    }),
    board(LONDON_1, 5, "rua-holloway-road", "Rua, Holloway Road", "Holloway Road", 8.7),
    board(LONDON_1, 5, "door-coffee-bar-brixton", "Door, Brixton", "Brixton", 8.7),
    board(LONDON_1, 6, "allpress-dalston", "Allpress, Dalston", "Dalston", 8.6),
    board(LONDON_1, 6, "special-guests-marylebone", "Special Guests, Marylebone", "Marylebone", 8.6),
    board(LONDON_1, 6, "running-late-coffee-mare-street", "Running Late, London Fields", "London Fields", 8.6),
    // London, page 2
    board(LONDON_2, 7, "rosslyn-coffee-london-wall", "Rosslyn, Moorgate", "Moorgate", 8.5),
    board(LONDON_2, 8, "paradox-netil-market", "Paradox, London Fields", "London Fields", 8.4),
    board(LONDON_2, 8, "leighs-de-beauvoir", "Leigh's, De Beauvoir", "De Beauvoir", 8.4),
    board(LONDON_2, 8, "grind-spitalfields-market", "Grind, Spitalfields Market", "Spitalfields Market", 8.4),
    board(LONDON_2, 8, "colombian-coffee-company-soho", "Colombian Coffee Company, Soho", "Soho", 8.4),
    board(LONDON_2, 8, "fuckoffee-bermondsey", "Fuckoffee, Bermondsey", "Bermondsey", 8.4),
    board(LONDON_2, 8, "prufrock-coffee", "Prufrock, Farringdon", "Farringdon", 8.4, {
      key: "fwf-prufrock",
      note: "Earlier held import: TikTok caption (Nov 2024, guest roast from Kawa) with the verdict only in the video.",
    }),
    board(LONDON_2, 9, "milk-run-tooting", "Milk Run, Tooting", "Tooting", 8.3),
    board(LONDON_2, 9, "arabica-broadway-market", "Arabica, Broadway Market", "Broadway Market", 8.3),
    board(LONDON_2, 9, "lane-eight-clapham", "Lane Eight, Clapham Common", "Clapham Common", 8.3),
    board(LONDON_2, 9, "wolfox-covent-garden", "Wolfox Coffee, Covent Garden", "Covent Garden", 8.3),
    board(LONDON_2, 9, "moonstruck-stockwell", "Moonstruck, Stockwell", "Stockwell", 8.3),
    board(LONDON_2, 10, "batch-baby-de-beauvoir", "Batch Baby, De Beauvoir", "De Beauvoir", 8.2),
    board(LONDON_2, 10, "nola-peckham", "Nola, Peckham", "Peckham", 8.2),
    board(LONDON_2, 10, "kiss-the-hippo-old-street", "Kiss the Hippo, Old Street", "Old Street", 8.2),
    // Manchester
    board(MANCHESTER, 1, "artista-perfetto-ancoats", "Artista Perfetto, Ancoats", "Ancoats", 9.3),
    board(MANCHESTER, 2, "grapefruit-sale", "Grapefruit, Sale", "Sale", 9.2, {
      key: "fwf-grapefruit-sale",
      note: "Earlier import: TikTok caption calling it very good (inferred 8); the board's score replaces it.",
    }),
    board(MANCHESTER, 3, "fort-coffee-deansgate", "Fort, Deansgate", "Deansgate", 8.6),
    board(MANCHESTER, 3, "pulp-coffee-noma", "Pulp, Manchester", "Central", 8.6),
    board(MANCHESTER, 4, "hikari-koffee-didsbury", "Hikari, Didsbury", "Didsbury", 8.4),
    board(MANCHESTER, 5, "idle-hands-manchester", "Idle Hands, Northern Quarter", "Northern Quarter", 8.3),
    board(MANCHESTER, 6, "allpress-manchester-noma", "Allpress, Manchester", "Central", 8.2),
    board(MANCHESTER, 7, "boxx2boxx-northenden", "Boxx2Boxx, Northenden", "Northenden", 8.1),
    board(MANCHESTER, 8, "pollen-bakery-ancoats", "Pollen, Ancoats", "Ancoats", 8),
    board(MANCHESTER, 8, "mancoco-hewitt-street", "ManCoCo, Deansgate", "Deansgate", 8),
    board(MANCHESTER, 9, "just-between-friends-tib-street", "Just Between Friends, Northern Quarter", "Northern Quarter", 7.9),
    board(MANCHESTER, 9, "siop-shop-manchester", "Siop Shop, Northern Quarter", "Northern Quarter", 7.9),
    board(MANCHESTER, 10, "federal-nicholas-croft", "Federal, Northern Quarter", "Northern Quarter", 7.4, {
      key: "fwf-relay-federal-nicholas-croft",
      note: "Matches the 7.4 the project owner relayed earlier; the board confirms the Northern Quarter branch.",
    }),
    board(MANCHESTER, 10, "ancoats-coffee-co", "Ancoats Coffee, Ancoats", "Ancoats", 7.4),
  ],
};
