// Flat White Frank scores relayed by the project owner (December 2026),
// in two batches.
//
// The scores come from Flat White Frank's TikTok/Instagram posts, which are
// not indexed by search, so we have not seen the posts ourselves: provenance
// is `secondhand_summary` and the URL is the creator's profile. Venue details
// come from search results (listings, hygiene register, local press).

import type { CandidateReview } from "../dataset";
import { explicit, review, venue, type CityData } from "./helpers";

const PROFILE = "https://www.tiktok.com/@flatwhitefrank";
const RELAYED_ON = "2026-12-20";
const RELAY_NOTE =
  "Score relayed by the project owner from Flat White Frank's posts; post URL and date not located, so the relay date is used. Vibe not assessed by the source; neutral 3 recorded.";

function fwf(
  slug: string,
  label: string,
  score: number,
  summary: string,
  opts: {
    observed?: string;
    coffee5?: number;
    specificity?: "high" | "medium" | "low";
    roasterCheck?: "match" | "mismatch" | "not_stated";
    venueMatch?: "exact" | "branch_unverified";
  } = {},
): CandidateReview {
  return review({
    key: `fwf-relay-${slug}`,
    sourceId: "flat-white-frank",
    venueSlug: slug,
    venueLabel: label,
    url: PROFILE,
    publishedOn: RELAYED_ON,
    observed: opts.observed ?? `Project owner relayed Flat White Frank's score for ${label}: ${score}/10.`,
    summary,
    rating: explicit(`${score}/10`, score),
    coffee5: opts.coffee5 ?? (score >= 8.5 ? 5 : score >= 7.5 ? 4 : 3),
    vibe5: 3,
    evidence: {
      provenance: "secondhand_summary",
      specificity: opts.specificity ?? "low",
      roasterCheck: opts.roasterCheck ?? "not_stated",
      venueMatch: opts.venueMatch ?? "exact",
    },
    notes: RELAY_NOTE,
  });
}

export const FLAT_WHITE_FRANK: CityData = {
  venues: [
    venue({
      slug: "society-cafe-cardiff",
      name: "Society Café",
      address_line1: "35 St Mary Street",
      city: "Cardiff",
      postcode: "CF10 1AD",
      roasters: ["Origin"],
      brew_methods: ["espresso", "filter"],
      notes: "First Welsh site of the Bath/Oxford Society Café group; Origin house blend plus a rotating guest.",
    }),
    venue({
      slug: "donalds-cardiff-quay-street",
      name: "Donald's",
      address_line1: "18-19 Quay Street",
      city: "Cardiff",
      postcode: "CF10",
      roasters: ["Allpress"],
      brew_methods: ["espresso", "filter"],
      notes: "Coffee-and-pies shop in Castle Quarter; a second Cardiff site is on Trade Street.",
    }),
    venue({
      slug: "sofu-coffee-compton-street",
      name: "Sofu Coffee",
      address_line1: "68 Compton Street",
      city: "London",
      postcode: "EC1V 0BN",
      roasters: [],
      brew_methods: ["espresso", "filter"],
      notes: "Clerkenwell/Farringdon cafe with a focus on Chinese roasters.",
    }),
    venue({
      slug: "lift-coffee-shoreditch",
      name: "Lift Coffee Shoreditch",
      address_line1: "Shoreditch",
      city: "London",
      postcode: "TBC",
      roasters: ["Kiss the Hippo"],
      brew_methods: ["espresso", "filter"],
      notes: "Shoreditch site of Lift Coffee (Kensington Church Street); exact address not yet confirmed.",
    }),
    venue({
      slug: "ithaka-coffee-digbeth",
      name: "Ithaka Coffee",
      address_line1: "Custard Factory, Gibb Street",
      city: "Birmingham",
      postcode: "B9 4AA",
      roasters: ["Ithaka"],
      brew_methods: ["espresso", "filter"],
      notes: "Roastery and coffee shop in Digbeth.",
    }),
    venue({
      slug: "hey-brew-espresso-selly-oak",
      name: "Hey Brew Espresso",
      address_line1: "552-554 Bristol Road",
      city: "Birmingham",
      postcode: "B29 6BD",
      roasters: [],
      brew_methods: ["espresso"],
      notes: "Selly Oak cafe near the university, opened 2022.",
    }),
    venue({
      slug: "arcade-coffee-herne-hill",
      name: "Arcade Coffee",
      address_line1: "Arch 276, Milkwood Road",
      city: "London",
      postcode: "SE24 0EZ",
      roasters: [],
      brew_methods: ["espresso"],
      notes: "Railway-arch cafe at Herne Hill station.",
    }),
    venue({
      slug: "pause-kings-heath",
      name: "Pause",
      address_line1: "Unit 2 Kings Court, 90 High Street",
      city: "Birmingham",
      postcode: "B14 7JZ",
      roasters: [],
      brew_methods: ["espresso", "filter"],
      notes: "Kings Heath coffee shop and bakery that grew out of a pop-up.",
    }),
    venue({
      slug: "common-origin-birmingham",
      name: "Common Origin",
      address_line1: "35-37 Hurst Street",
      city: "Birmingham",
      postcode: "B5",
      roasters: [],
      brew_methods: ["espresso"],
      notes: "Southside coffee shop on Hurst Street.",
    }),
    venue({
      slug: "coffee-bar-collective-temple-row",
      name: "The Coffee Bar Collective",
      address_line1: "10 Temple Row",
      city: "Birmingham",
      postcode: "B2 5HG",
      roasters: [],
      brew_methods: ["espresso", "filter"],
      notes: "City-centre speciality bar by the Great Western Arcade, formerly The Coffee Bar.",
    }),
    venue({
      slug: "watchhouse-northcote-road",
      name: "WatchHouse Northcote Road",
      address_line1: "28 Northcote Road",
      city: "London",
      postcode: "SW11 1NZ",
      roasters: ["WatchHouse"],
      brew_methods: ["espresso", "filter"],
      notes: "WatchHouse's Battersea/Clapham Junction branch.",
    }),
    venue({
      slug: "spread-lavender-hill",
      name: "Spread",
      address_line1: "170A Lavender Hill",
      city: "London",
      postcode: "SW11 5TG",
      roasters: [],
      brew_methods: ["espresso"],
      notes: "Small early-opening cafe known for its simit.",
    }),
    venue({
      slug: "cloud-coffee-crookes",
      name: "Cloud Coffee",
      address_line1: "227 Crookes",
      city: "Sheffield",
      postcode: "S10 1TE",
      roasters: [],
      brew_methods: ["espresso", "filter"],
      notes: "Crookes cafe that also sells beans and brewing kit.",
    }),
    venue({
      slug: "mows-coffee-sheffield",
      name: "Mow's Coffee",
      address_line1: "Sellers Wheel, 151 Arundel Street",
      city: "Sheffield",
      postcode: "S1 2NU",
      roasters: [],
      brew_methods: ["espresso", "filter"],
      notes: "Small city-centre coffee bar at Sellers Wheel.",
    }),
    venue({
      slug: "2323-coffee-sheffield",
      name: "2323 Coffee",
      address_line1: "20 Norfolk Row",
      city: "Sheffield",
      postcode: "S1 2PA",
      roasters: [],
      brew_methods: ["espresso", "filter"],
      notes: "Multi-roaster shop rotating three or four roasts every few weeks.",
    }),
    venue({
      slug: "foundry-coffee-roasters-neepsend",
      name: "Foundry Coffee Roasters",
      address_line1: "Cutlery Works, 73-101 Neepsend Lane",
      city: "Sheffield",
      postcode: "S3 8AT",
      roasters: ["Foundry"],
      brew_methods: ["espresso", "filter"],
      notes: "Roastery cafe at Cutlery Works.",
    }),
    venue({
      slug: "ta-coffee-crookesmoor",
      name: "TA",
      address_line1: "313 Crookesmoor Road",
      city: "Sheffield",
      postcode: "S10 1BD",
      roasters: [],
      brew_methods: ["espresso"],
      notes: "Crookesmoor speciality cafe listed by European Coffee Trip.",
    }),
    venue({
      slug: "asap-coffee-tariff-street",
      name: "ASAP Coffee",
      address_line1: "6 Tariff Street",
      city: "Manchester",
      postcode: "M1 2FF",
      roasters: [],
      brew_methods: ["espresso", "filter"],
      notes: "Northern Quarter cafe on the former Takk site.",
    }),
  ],
  candidates: [
    fwf(
      "society-cafe-cardiff",
      "Society Café, Cardiff",
      8.4,
      "Scored 8.4/10. Flat white on Origin beans with a Prosecco-like note; he rated it the best in Cardiff.",
      {
        observed:
          "Project owner relayed Flat White Frank's verdict: Origin coffee, notes of Prosecco, best in Cardiff, 8.4/10.",
        coffee5: 5,
        specificity: "medium",
        roasterCheck: "match",
      },
    ),
    fwf(
      "donalds-cardiff-quay-street",
      "Donald's, Cardiff",
      7,
      "Scored the flat white 7/10: decent, below his Cardiff favourite Society.",
      { venueMatch: "branch_unverified" },
    ),
    fwf("sofu-coffee-compton-street", "Sofu Coffee, Farringdon", 8.5, "Scored the flat white 8.5/10."),
    fwf("lift-coffee-shoreditch", "Lift Coffee, Shoreditch", 8.6, "Scored the flat white 8.6/10."),
    fwf("ithaka-coffee-digbeth", "Ithaka Coffee, Birmingham", 8.7, "Scored the flat white 8.7/10."),
    fwf("hey-brew-espresso-selly-oak", "Hey Brew Espresso, Selly Oak", 8.4, "Scored the flat white 8.4/10."),
    fwf("arcade-coffee-herne-hill", "Arcade Coffee, London", 7.6, "Scored the flat white 7.6/10."),
    fwf("pause-kings-heath", "Pause, Kings Heath", 9.1, "Scored the flat white 9.1/10, a standout mark."),
    fwf("common-origin-birmingham", "Common Origin, Birmingham", 8.7, "Scored the flat white 8.7/10."),
      fwf("faculty-birmingham", "Faculty, Birmingham", 8.6, "Scored the flat white 8.6/10."),
    review({
      key: "fwf-relay-coffee-bar-collective-temple-row",
      sourceId: "flat-white-frank",
      venueSlug: "coffee-bar-collective-temple-row",
      venueLabel: "The Coffee Bar Collective, Birmingham",
      url: PROFILE,
      publishedOn: RELAYED_ON,
      observed: "Project owner relayed two Flat White Frank scores for The Coffee Bar Collective, Birmingham: 8.5/10 and 8.7/10.",
      summary: "Scored the flat white twice, 8.5/10 and 8.7/10: consistently strong.",
      rating: explicit("8.5/10 and 8.7/10 (two scores)", 8.6),
      coffee5: 5,
      vibe5: 3,
      evidence: { provenance: "secondhand_summary", specificity: "low" },
      notes: `${RELAY_NOTE} Two scores relayed; recorded once at their mean.`,
    }),
    fwf("watchhouse-northcote-road", "WatchHouse, Clapham", 6.8, "Scored the flat white 6.8/10.", {
      venueMatch: "branch_unverified",
    }),
    fwf("spread-lavender-hill", "Spread, on the Common", 7.5, "Scored the flat white 7.5/10.", {
      venueMatch: "branch_unverified",
    }),
    fwf("rosslyn-queen-victoria-street", "Rosslyn, London", 8.8, "Scored the flat white 8.8/10.", {
      venueMatch: "branch_unverified",
    }),
    fwf("federal-nicholas-croft", "Federal, Manchester", 7.4, "Scored the flat white 7.4/10.", {
      venueMatch: "branch_unverified",
    }),
    fwf("workshop-coffee-belgravia", "Workshop Coffee, London", 6.8, "Scored the flat white 6.8/10.", {
      venueMatch: "branch_unverified",
    }),
    fwf("kilnfolk-coffee-sheffield", "Kilnfolk, Sheffield", 8.2, "Scored the flat white 8.2/10."),
    fwf("cloud-coffee-crookes", "Cloud Coffee Co, Sheffield", 8.4, "Scored the flat white 8.4/10."),
    fwf("mows-coffee-sheffield", "Mow's, Sheffield", 8.5, "Scored the flat white 8.5/10."),
    fwf("2323-coffee-sheffield", "2323, Sheffield", 8.4, "Scored the flat white 8.4/10."),
    fwf("foundry-coffee-roasters-neepsend", "Foundry, Sheffield", 8.4, "Scored the flat white 8.4/10."),
    fwf("ta-coffee-crookesmoor", "TA, Sheffield", 8.4, "Scored the flat white 8.4/10."),
    fwf("asap-coffee-tariff-street", "ASAP Coffee, Manchester", 6.9, "Scored the flat white 6.9/10."),
  ],
};
