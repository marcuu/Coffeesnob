// Flat White Frank scores relayed by the project owner (December 2026).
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
  ],
};
