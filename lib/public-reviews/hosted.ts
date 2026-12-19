// Mapping between the dataset's venue slugs and the hosted (production)
// database, whose venues were created independently and use their own slugs.
// The generated seed prefers the hosted slug when that venue exists, so
// imported reviews attach to the existing venue instead of creating a
// duplicate. Locally (supabase/seed.sql) the hosted slugs don't exist and
// the dataset slug is used. See docs/public-reviews.md.

import type { NewVenue } from "./dataset";

/**
 * Dataset slug → hosted slug for the same café (same branch, checked by
 * address). Only list exact matches: a different branch of the same brand
 * stays a separate venue.
 */
export const HOSTED_VENUE_ALIASES: Readonly<Record<string, string>> = {
  // Base seed (supabase/seed.sql) venues
  "allpress-shoreditch": "allpress-espresso-shoreditch",
  "caravan-kings-cross": "caravan-coffee-kings-cross",
  "climpsons-broadway": "climpson-and-sons-broadway-market",
  "department-leather-lane": "department-of-coffee-leather-lane",
  "monmouth-borough": "monmouth-coffee-borough",
  "north-star-leeds": "north-star-coffee-shop",
  "nude-spitalfields": "nude-espresso-spitalfields",
  // The base seed's Charlotte Street address is wrong; the reviews and the
  // hosted venue are both Origin's 65 Charlotte Road café.
  "origin-charlotte-street": "origin-coffee-shoreditch",
  "ozone-shoreditch": "ozone-coffee-roasters-shoreditch",
  "prufrock-coffee": "prufrock-coffee-leather-lane",
  "takk-northern-quarter": "takk-tariff-street-manchester",
  // Venues added by the import
  "attendant-fitzrovia": "attendant-coffee-fitzrovia",
  "bould-brothers-round-church-street": "bould-brothers-coffee-cambridge",
  "brickwood-clapham": "brickwood-coffee-clapham",
  // Hosted record says 1 Melville Street; same EH3 7PR café.
  "cairngorm-melville-place": "cairngorm-coffee-melville-street",
  "catalyst-grays-inn-road": "catalyst-coffee-holborn",
  "colonna-smalls-bath": "colonna-and-smalls-bath",
  "faculty-birmingham": "faculty-coffee-birmingham",
  "federation-brixton": "federation-coffee-brixton",
  "greytone-bristol": "greytone-coffee-bristol",
  "just-between-friends-tib-street": "just-between-friends-manchester",
  "laynes-espresso-leeds": "laynes-espresso",
  "lowdown-george-street": "lowdown-edinburgh",
  "monmouth-covent-garden": "monmouth-coffee-covent-garden",
  "rosslyn-queen-victoria-street": "rosslyn-coffee-queen-victoria",
  "sibling-roath": "sibling-cardiff",
  "store-street-espresso": "store-street-espresso-bloomsbury",
  "sweven-north-street": "sweven-bristol",
};

/**
 * Base-seed venues that imported reviews reference but the hosted database
 * lacks. The seed inserts them only where neither the slug nor an alias
 * exists, so locally they are no-ops. Closed venues, chains and records with
 * known problems (see docs/public-reviews.md) are deliberately left out:
 * their reviews are skipped on the hosted database.
 */
export const HOSTED_FALLBACK_VENUES: readonly NewVenue[] = [
  { slug: "small-street-bristol", name: "Small Street Espresso", address_line1: "23 Small Street", city: "Bristol", postcode: "BS1 1DW", roasters: ["Round Hill", "Workshop"], brew_methods: ["espresso", "filter"], notes: "Tiny Bristol bar. Espresso-focused." },
  { slug: "machina-edinburgh", name: "Machina Espresso", address_line1: "6 Brougham Place", city: "Edinburgh", postcode: "EH3 9HW", roasters: ["Machina"], brew_methods: ["espresso", "filter"], notes: "Edinburgh roaster + bar. Tight espresso programme." },
  { slug: "tamper-sellers-wheel", name: "Tamper Sellers Wheel", address_line1: "149 Arundel Street", city: "Sheffield", postcode: "S1 2NU", roasters: ["Workshop"], brew_methods: ["espresso", "filter", "pour_over"], notes: "Kiwi-run Sheffield landmark. Brunch + pour-over." },
  { slug: "curators-fenchurch", name: "Curators Coffee Studio", address_line1: "9A Cullum Street", city: "London", postcode: "EC3M 7JJ", roasters: ["Nude", "Workshop"], brew_methods: ["espresso", "filter"], notes: "Tucked-away City studio with rotating roasters." },
];
