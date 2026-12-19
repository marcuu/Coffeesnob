// Candidate public reviews, researched December 2026.
//
// Research method and its limits (see docs/public-reviews.md):
// - The research environment could run web searches but could not open
//   pages on most hosts (TikTok, Instagram and news sites were unreachable).
//   Every entry therefore records in `observed` exactly what we saw: a
//   verbatim caption/headline from the search index, or a short excerpt the
//   index returned for that URL.
// - `summary` is our own paraphrase and becomes the review body. We do not
//   republish source text beyond a few quoted words.
// - Where a source gives no visible verdict, `rating.basis` is "none" and the
//   candidate is held (recorded in the audit, not imported) until someone
//   watches/reads the original and fills the verdict in.
// - TikTok post dates are derived from the video ID (see `tiktokPostedOn`).
//
// Every candidate passes through `assessAuthenticity`; rejected candidates
// stay in this file on purpose so the audit shows what was turned away and
// why.

import type { BrewMethod } from "@/lib/types";
import type { AuthenticityEvidence } from "./authenticity";
import { tiktokPostedOn } from "./authenticity";
import { CITY_DATA } from "./data";

export type CandidateRating =
  | { basis: "explicit"; sourceRating: string; implied10: number }
  | { basis: "inferred"; implied10: number; rationale: string }
  | { basis: "none"; reason: string };

export type CandidateEvidence = Omit<AuthenticityEvidence, "authorKind" | "trackRecord"> &
  Partial<Pick<AuthenticityEvidence, "authorKind" | "trackRecord">>;

export type CandidateReview = {
  key: string;
  sourceId: string;
  /** Venue slug in our DB, or null when the venue is not (yet) listed. */
  venueSlug: string | null;
  venueLabel: string;
  url: string;
  /** YYYY-MM-DD. First of the month when only the month is known. */
  publishedOn: string;
  /** What we actually observed: verbatim caption/headline or index excerpt. */
  observed: string;
  /** Our paraphrase, used as the imported review body. */
  summary: string;
  rating: CandidateRating;
  coffee5?: number;
  vibe5?: number;
  evidence: CandidateEvidence;
  notes?: string;
};

/** Venues referenced by imported reviews that are not in supabase/seed.sql. */
export type NewVenue = {
  slug: string;
  name: string;
  address_line1: string;
  city: string;
  postcode: string;
  roasters: string[];
  brew_methods: BrewMethod[];
  notes: string;
};

const BASE_VENUES: readonly NewVenue[] = [
  {
    slug: "nostos-battersea",
    name: "Nostos Coffee",
    address_line1: "10a Battersea Park Road",
    city: "London",
    postcode: "SW8 4FF",
    roasters: [],
    brew_methods: ["espresso", "filter"],
    notes:
      "Small bar beside Battersea Park station, known for its freeze-distilled milk flat white. Added by the public-review import.",
  },
  {
    slug: "riffs-fulham",
    name: "Riffs",
    address_line1: "5A Normand Road",
    city: "London",
    postcode: "W14 9PT",
    roasters: ["Tanat"],
    brew_methods: ["espresso"],
    notes: "Brothers-run neighbourhood coffee spot in Fulham. Added by the public-review import.",
  },
  {
    slug: "grapefruit-sale",
    name: "Grapefruit Coffee",
    address_line1: "2 School Road",
    city: "Sale",
    postcode: "M33 7XY",
    roasters: ["The Native Coffee Company"],
    brew_methods: ["espresso"],
    notes:
      "Canal-side coffee shop by Sale Metrolink with rotating guest roasters. Added by the public-review import.",
  },
  {
    slug: "greytone-bristol",
    name: "Greytone Coffee",
    address_line1: "Unit A, Dean Street",
    city: "Bristol",
    postcode: "BS2 8SF",
    roasters: ["Standout"],
    brew_methods: ["espresso", "filter"],
    notes: "St Pauls cafe from the Greytone roastery team. Added by the public-review import.",
  },
];

const tt = (id: string) => `https://www.tiktok.com/@flatwhitefrank/video/${id}`;

const BASE_CANDIDATES: readonly CandidateReview[] = [
  // ──────────────────────────────────────────────────────────────────────────
  // Flat White Frank (TikTok / Instagram)
  // ──────────────────────────────────────────────────────────────────────────
  {
    key: "fwf-nostos-battersea",
    sourceId: "flat-white-frank",
    venueSlug: "nostos-battersea",
    venueLabel: "Nostos Coffee, Battersea",
    url: "https://www.1news.co.nz/2026/01/31/hunt-for-the-worlds-best-flat-white-leads-to-new-zealand/",
    publishedOn: "2026-01-31",
    observed:
      "Press interviews (1News, RNZ/ODT, That's Life) report his best flat white so far is at Nostos in Battersea; he called the bean very boozy and fruity and said the milk blew his socks off. Price reported at £8.",
    summary:
      "Named Nostos his best flat white anywhere so far, ahead of everything he had tried across the UK and New Zealand. Praised a boozy, fruity bean and singled out the milk (Nostos' freeze-distilled milk) as the standout. Expensive at around £8, and a small space better suited to takeaway.",
    rating: {
      basis: "explicit",
      sourceRating: "Best flat white so far (stated in Jan 2026 interviews)",
      implied10: 10,
    },
    coffee5: 5,
    vibe5: 3,
    evidence: {
      provenance: "indexed_page",
      corroboration: 2,
      specificity: "high",
      roasterCheck: "not_stated",
      venueMatch: "exact",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
    notes: "Vibe not assessed by the source; neutral 3 recorded. Seating note comes from other guides.",
  },
  {
    key: "fwf-riffs-fulham",
    sourceId: "flat-white-frank",
    venueSlug: "riffs-fulham",
    venueLabel: "Riffs, Fulham",
    url: tt("7592195211850190102"),
    publishedOn: tiktokPostedOn("7592195211850190102"),
    observed:
      "Caption: \"Good spot, good lads, good coffee 📍 Riffs (Fulham, London 🇬🇧) ☕️ Tanat (Paris 🇫🇷)\"",
    summary:
      "Flat white on Tanat (Paris) beans. Short verdict: a good spot run by good people, with good coffee. Positive without the superlatives he saves for his favourites.",
    rating: {
      basis: "inferred",
      implied10: 6.5,
      rationale: "Plain 'good' across the board; below the 'very good' and 'best' tiers he uses elsewhere.",
    },
    coffee5: 4,
    vibe5: 4,
    evidence: {
      provenance: "verbatim_caption",
      corroboration: 0,
      specificity: "medium",
      roasterCheck: "match",
      venueMatch: "exact",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
  },
  {
    key: "fwf-grapefruit-sale",
    sourceId: "flat-white-frank",
    venueSlug: "grapefruit-sale",
    venueLabel: "Grapefruit, Sale (Greater Manchester)",
    url: tt("7502110726836735254"),
    publishedOn: tiktokPostedOn("7502110726836735254"),
    observed:
      "Caption: \"MAN DOWNS VERY GOOD FLAT WHITE ON BRIDGE NEXT TO WEDDING 📍 Grapefruit (Sale, MCR 🇬🇧) ☕️ The Native Coffee Company (Texas, USA 🇺🇸)\"",
    summary:
      "Flat white on a guest roast from The Native Coffee Company (Texas), drunk on the canal bridge outside. Called it very good, one of his stronger verdicts outside London.",
    rating: {
      basis: "inferred",
      implied10: 8,
      rationale: "'Very good' is his second tier, below 'best so far'.",
    },
    coffee5: 5,
    vibe5: 3,
    evidence: {
      provenance: "verbatim_caption",
      corroboration: 0,
      specificity: "medium",
      roasterCheck: "match",
      venueMatch: "exact",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
    notes: "Vibe not assessed by the source; neutral 3 recorded.",
  },
  {
    key: "fwf-greytone-bristol",
    sourceId: "flat-white-frank",
    venueSlug: "greytone-bristol",
    venueLabel: "Greytone Coffee, Bristol",
    url: tt("7449108874189212960"),
    publishedOn: tiktokPostedOn("7449108874189212960"),
    observed:
      "Caption: \"Oh I could do this forever 📍 Greytone Coffee (Bristol) ☕️ @Standout Coffee\"",
    summary:
      "Flat white on Standout Coffee beans. Enthusiastic: the kind of cup he says he could keep drinking forever.",
    rating: {
      basis: "inferred",
      implied10: 7.5,
      rationale: "Clearly enthusiastic caption, but no explicit score.",
    },
    coffee5: 4,
    vibe5: 3,
    evidence: {
      provenance: "verbatim_caption",
      corroboration: 0,
      specificity: "low",
      roasterCheck: "match",
      venueMatch: "exact",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
    notes: "Vibe not assessed by the source; neutral 3 recorded.",
  },
  // Held: caption confirms the visit and roaster but not the verdict.
  {
    key: "fwf-prufrock",
    sourceId: "flat-white-frank",
    venueSlug: "prufrock-coffee",
    venueLabel: "Prufrock Coffee, Leather Lane",
    url: tt("7441674926311918881"),
    publishedOn: tiktokPostedOn("7441674926311918881"),
    observed:
      "Caption: \"Another Toilet sign pointing at the wall, but how's the Flat White @James Hoffmann? 🤔 📍Prufrock Coffee ☕️ Kawa\"",
    summary: "",
    rating: { basis: "none", reason: "Verdict is in the video, not the caption." },
    evidence: {
      provenance: "verbatim_caption",
      corroboration: 0,
      specificity: "low",
      roasterCheck: "mismatch",
      venueMatch: "exact",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
    notes: "Roaster on the day was Kawa (guest); venue record lists only Square Mile.",
  },
  {
    key: "fwf-watchhouse-bermondsey",
    sourceId: "flat-white-frank",
    venueSlug: null,
    venueLabel: "WatchHouse, Bermondsey",
    url: tt("7440529438363700512"),
    publishedOn: tiktokPostedOn("7440529438363700512"),
    observed: "Caption: \"I just downed a Flat White in a Graveyard. 📍& ☕️ @WatchHouse\"",
    summary: "",
    rating: { basis: "none", reason: "Verdict is in the video; venue not yet listed." },
    evidence: {
      provenance: "verbatim_caption",
      corroboration: 0,
      specificity: "low",
      roasterCheck: "not_stated",
      venueMatch: "exact",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
  },
  {
    key: "fwf-rosslyn",
    sourceId: "flat-white-frank",
    venueSlug: null,
    venueLabel: "Rosslyn Coffee, City of London",
    url: tt("7437937299196857633"),
    publishedOn: tiktokPostedOn("7437937299196857633"),
    observed:
      "Caption: \"We are back in the capital in search of that special Flat White 💂‍♀️🌍🔎 📍& ☕️ @rosslyncoffee\"",
    summary: "",
    rating: { basis: "none", reason: "Verdict is in the video; venue not yet listed." },
    evidence: {
      provenance: "verbatim_caption",
      corroboration: 0,
      specificity: "low",
      roasterCheck: "not_stated",
      venueMatch: "exact",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
  },
  {
    key: "fwf-formative",
    sourceId: "flat-white-frank",
    venueSlug: null,
    venueLabel: "Formative Coffee, London",
    url: tt("7518499173340106006"),
    publishedOn: tiktokPostedOn("7518499173340106006"),
    observed:
      "Caption: \"Hi guys, I'm Frank. I'm trying to find the worlds best Flat White. Join me.. 📍& ☕️ Formative Coffee (London 🇬🇧)\"",
    summary: "",
    rating: { basis: "none", reason: "Intro video; verdict not in caption. Venue not yet listed." },
    evidence: {
      provenance: "verbatim_caption",
      corroboration: 0,
      specificity: "low",
      roasterCheck: "not_stated",
      venueMatch: "exact",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
  },
  {
    key: "fwf-effy-nottingham",
    sourceId: "flat-white-frank",
    venueSlug: null,
    venueLabel: "Effy, Nottingham",
    url: tt("7439797760796249376"),
    publishedOn: tiktokPostedOn("7439797760796249376"),
    observed:
      "Caption: \"Notting Ham or Notting Cheese? 🤔 SOMEONE GIMME A FLAT WHITE TO DOWN ☕️😎 📍 Effy (Nottingham) ☕️ Kawa\"",
    summary: "",
    rating: { basis: "none", reason: "Verdict is in the video; venue not yet listed." },
    evidence: {
      provenance: "verbatim_caption",
      corroboration: 0,
      specificity: "low",
      roasterCheck: "not_stated",
      venueMatch: "exact",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
  },
  {
    key: "fwf-colombian-company-bath",
    sourceId: "flat-white-frank",
    venueSlug: null,
    venueLabel: "The Colombian Company, Bath",
    url: tt("7455398841945197856"),
    publishedOn: tiktokPostedOn("7455398841945197856"),
    observed: "Caption: \"🇨🇴 Another VAR Goal Check 📍& ☕️ @The Colombian Company (Bath)\"",
    summary: "",
    rating: { basis: "none", reason: "Caption is ambiguous; venue not yet listed." },
    evidence: {
      provenance: "verbatim_caption",
      corroboration: 0,
      specificity: "low",
      roasterCheck: "not_stated",
      venueMatch: "exact",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
  },
  {
    key: "fwf-costa",
    sourceId: "flat-white-frank",
    venueSlug: "costa-coffee-paddington",
    venueLabel: "Costa Coffee (branch unknown)",
    url: tt("7451329123001077025"),
    publishedOn: tiktokPostedOn("7451329123001077025"),
    observed: "Caption: \"Didnt even Costa arm and a leg 📍& ☕️ @Costa Coffee\"",
    summary: "",
    rating: { basis: "none", reason: "Caption comments on price only." },
    evidence: {
      provenance: "verbatim_caption",
      corroboration: 0,
      specificity: "low",
      roasterCheck: "not_stated",
      venueMatch: "branch_unverified",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
  },
  {
    key: "fwf-starbucks",
    sourceId: "flat-white-frank",
    venueSlug: null,
    venueLabel: "Starbucks (branch unknown)",
    url: tt("7452043873041255713"),
    publishedOn: tiktokPostedOn("7452043873041255713"),
    observed: "Caption: \"It was christmas eve babe 📍& ☕️ @Starbucks\"",
    summary: "",
    rating: { basis: "none", reason: "No verdict in caption; no Starbucks venue listed." },
    evidence: {
      provenance: "verbatim_caption",
      corroboration: 0,
      specificity: "low",
      roasterCheck: "not_stated",
      venueMatch: "branch_unverified",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
    notes: "Video ID decodes to 2024-12-24, matching the caption; used to validate the ID-to-date method.",
  },
  {
    key: "fwf-greggs",
    sourceId: "flat-white-frank",
    venueSlug: null,
    venueLabel: "Greggs (branch unknown)",
    url: tt("7445730314523069729"),
    publishedOn: tiktokPostedOn("7445730314523069729"),
    observed: "Caption: \"Greg, please can i down one of your flat whites? 📍& ☕️ @Greggs\"",
    summary: "",
    rating: { basis: "none", reason: "No verdict in caption; no Greggs venue listed." },
    evidence: {
      provenance: "verbatim_caption",
      corroboration: 0,
      specificity: "low",
      roasterCheck: "not_stated",
      venueMatch: "branch_unverified",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
  },
  {
    key: "fwf-pause-birmingham-score",
    sourceId: "flat-white-frank",
    venueSlug: null,
    venueLabel: "Pause, Birmingham (Dak Coffee Roasters)",
    url: "https://www.tiktok.com/@flatwhitefrank",
    publishedOn: "2025-01-01",
    observed:
      "A search engine's summary claimed a Birmingham caption tagging @pausebirmingham and @Dak Coffee Roasters contained a '9'. No caption or video URL was visible.",
    summary: "",
    rating: { basis: "none", reason: "Score only seen in a third-party summary, attached to no URL." },
    evidence: {
      provenance: "secondhand_summary",
      corroboration: 0,
      specificity: "low",
      roasterCheck: "not_stated",
      venueMatch: "branch_unverified",
      conflictOfInterest: "none",
      consistency: "conflicting",
    },
  },
  {
    key: "airial-faculty-birmingham",
    sourceId: "airial-travel",
    venueSlug: null,
    venueLabel: "Faculty Coffee, Birmingham",
    url: "https://www.airial.travel/restaurants/united-kingdom/birmingham/faculty-coffee-SZQ6C5cP",
    publishedOn: "2025-01-01",
    observed:
      "Travel aggregator page quoting an unattributed line that the flat white was 'decent', which a search summary linked to Flat White Frank.",
    summary: "",
    rating: { basis: "none", reason: "Attribution to Frank is unconfirmed." },
    evidence: {
      provenance: "secondhand_summary",
      corroboration: 0,
      specificity: "low",
      roasterCheck: "not_stated",
      venueMatch: "branch_unverified",
      conflictOfInterest: "none",
      consistency: "conflicting",
    },
  },

  // ──────────────────────────────────────────────────────────────────────────
  // Brian's Coffee Spot
  // ──────────────────────────────────────────────────────────────────────────
  {
    key: "bcs-prufrock-2014",
    sourceId: "brians-coffee-spot",
    venueSlug: "prufrock-coffee",
    venueLabel: "Prufrock Coffee, Leather Lane",
    url: "https://www.brian-coffee-spot.com/2014/03/27/prufrock-coffee",
    publishedOn: "2014-03-27",
    observed:
      "Write-up describing a large, simply laid-out space on Leather Lane; a 2022 follow-up notes Square Mile, long closely linked, took over the business.",
    summary:
      "A big, uncluttered room on Leather Lane built around a serious coffee bar, closely tied to Square Mile (which later took the business over). A London reference point for speciality coffee.",
    rating: {
      basis: "inferred",
      implied10: 7.5,
      rationale: "Featured positively; the blog writes up places it recommends.",
    },
    coffee5: 4,
    vibe5: 4,
    evidence: {
      provenance: "indexed_page",
      corroboration: 3,
      specificity: "medium",
      roasterCheck: "match",
      venueMatch: "exact",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
  },
  {
    key: "bcs-workshop-marylebone-2017",
    sourceId: "brians-coffee-spot",
    venueSlug: "workshop-marylebone",
    venueLabel: "Workshop Coffee, Marylebone",
    url: "https://www.brian-coffee-spot.com/2017/03/30/workshop-coffee-marylebone",
    publishedOn: "2017-03-30",
    observed:
      "Review of Workshop's Marylebone branch after it moved from Wigmore Street to the St Christopher's Place / Barrett Street area.",
    summary:
      "Workshop's relocated Marylebone coffee bar, a short walk from the original Wigmore Street site. House-roasted coffee in a smaller, more polished room.",
    rating: {
      basis: "inferred",
      implied10: 7.5,
      rationale: "Positive feature; no score.",
    },
    coffee5: 4,
    vibe5: 4,
    evidence: {
      provenance: "indexed_page",
      corroboration: 1,
      specificity: "medium",
      roasterCheck: "match",
      venueMatch: "branch_unverified",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
    notes:
      "Venue record still gives 75 Wigmore Street; Workshop's own blog says that site moved to 1 Barrett Street, and Time Out marks a Workshop Co listing closed in 2019. Venue address needs checking.",
  },
  {
    key: "bcs-north-star-2017",
    sourceId: "brians-coffee-spot",
    venueSlug: "north-star-leeds",
    venueLabel: "North Star Coffee Shop, Leeds Dock",
    url: "https://www.brian-coffee-spot.com/2017/08/31/north-star-coffee-shop/",
    publishedOn: "2017-08-31",
    observed:
      "Describes a bright, high-ceilinged, glass-fronted shop that opened after the roastery moved to Leeds Dock, doubling as a general store (eggs, sourdough); outdoor benches but no table service outside.",
    summary:
      "North Star's own shop at Leeds Dock: bright, tall and glass-fronted, with the roastery's coffee on the bar and a small general store (eggs, sourdough). Benches outside, though no table service out there.",
    rating: {
      basis: "inferred",
      implied10: 8,
      rationale: "Warm, detailed write-up of a roaster's flagship.",
    },
    coffee5: 4,
    vibe5: 4,
    evidence: {
      provenance: "indexed_page",
      corroboration: 1,
      specificity: "high",
      roasterCheck: "match",
      venueMatch: "exact",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
  },
  {
    key: "bcs-curators-2016",
    sourceId: "brians-coffee-spot",
    venueSlug: "curators-fenchurch",
    venueLabel: "Curators Coffee Studio, Cullum Street",
    url: "https://www.brian-coffee-spot.com/2016/02/17/curators-coffee-studio",
    publishedOn: "2016-02-17",
    observed:
      "Small corner cafe on Cullum Street opened March 2012; mostly office takeaway trade, closed weekends, outdoor tables by a covered passage toward Leadenhall Market.",
    summary:
      "Compact City corner cafe on Cullum Street serving mainly takeaway to office workers. A few tables outside by the passage to Leadenhall Market; weekdays only.",
    rating: {
      basis: "inferred",
      implied10: 7,
      rationale: "Recommended, but framed as a takeaway stop.",
    },
    coffee5: 4,
    vibe5: 3,
    evidence: {
      provenance: "indexed_page",
      corroboration: 1,
      specificity: "high",
      roasterCheck: "not_stated",
      venueMatch: "exact",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
    notes: "A newer guide says Curators now serves SEND Coffee; venue record lists Nude and Workshop.",
  },
  {
    key: "bcs-origin-charlotte-road-2016",
    sourceId: "brians-coffee-spot",
    venueSlug: "origin-charlotte-street",
    venueLabel: "Origin Coffee (Charlotte Road, Shoreditch)",
    url: "https://www.brian-coffee-spot.com/2016/01/07/origin-charlotte-road",
    publishedOn: "2016-01-07",
    observed:
      "Calls the Charlotte Road cafe very much a flagship built to showcase Origin's range; mentions a 300ml, roughly five-minute filter recipe.",
    summary:
      "Origin's flagship cafe, designed to show off the roaster's full range, with carefully specified filter recipes alongside espresso.",
    rating: {
      basis: "inferred",
      implied10: 7.5,
      rationale: "Flagship praised for range and brewing care.",
    },
    coffee5: 4,
    vibe5: 4,
    evidence: {
      provenance: "indexed_page",
      corroboration: 1,
      specificity: "high",
      roasterCheck: "match",
      venueMatch: "branch_unverified",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
    notes:
      "Review is of 65 Charlotte Road, Shoreditch (EC2A). Venue record says 65 Charlotte Street, Fitzrovia (W1T); Origin's flagship is Charlotte Road, so the record likely conflates the two.",
  },
  {
    key: "bcs-tamper-sellers-wheel-2015",
    sourceId: "brians-coffee-spot",
    venueSlug: "tamper-sellers-wheel",
    venueLabel: "Tamper Sellers Wheel, Sheffield",
    url: "https://www.brian-coffee-spot.com/2015/08/20/tamper-coffee-sellers-wheel/",
    publishedOn: "2015-08-20",
    observed:
      "Breakfast visit to Sellers Wheel on Arundel Street the day after the original Westfield Terrace shop; Tamper was runner-up for the blog's 2015 Best Breakfast award.",
    summary:
      "Tamper's larger Sheffield site in a former silversmiths' works on Arundel Street. Strong on breakfast (runner-up for the blog's 2015 best breakfast award) with good coffee to match.",
    rating: {
      basis: "inferred",
      implied10: 7.5,
      rationale: "Award shortlisting signals a strong recommendation.",
    },
    coffee5: 4,
    vibe5: 4,
    evidence: {
      provenance: "indexed_page",
      corroboration: 1,
      specificity: "high",
      roasterCheck: "not_stated",
      venueMatch: "exact",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
  },
  {
    key: "bcs-brew-lab-2019",
    sourceId: "brians-coffee-spot",
    venueSlug: "brew-lab-edinburgh",
    venueLabel: "Brew Lab, South College Street",
    url: "https://www.brian-coffee-spot.com/2019/07/03/brew-lab-update-2",
    publishedOn: "2019-07-03",
    observed:
      "Third visit since 2012; 2018 revisit covered the takeover by Union Hand-roasted; 2019 update says the shop was as lovely as ever.",
    summary:
      "Revisited several times since 2012. After Union Hand-roasted took over, the blog found the South College Street shop just as lovely as before, still heavy on filter.",
    rating: {
      basis: "inferred",
      implied10: 7.5,
      rationale: "Repeated positive revisits.",
    },
    coffee5: 4,
    vibe5: 4,
    evidence: {
      provenance: "indexed_page",
      corroboration: 1,
      specificity: "medium",
      roasterCheck: "mismatch",
      venueMatch: "exact",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
    notes:
      "Venue record lists Has Bean; review era is Union Hand-roasted. A 2024 Edinburgh Evening News piece says Origin has since taken the site over.",
  },
  {
    key: "bcs-machina-2014",
    sourceId: "brians-coffee-spot",
    venueSlug: "machina-edinburgh",
    venueLabel: "Machina Espresso, Brougham Place",
    url: "https://www.brian-coffee-spot.com/2014/07/14/machina-espresso",
    publishedOn: "2014-07-14",
    observed:
      "Small shop set back on a wide pavement on Brougham Place, a few tables, counter and equipment displays; business began as an equipment supplier and started roasting in 2017.",
    summary:
      "Small Brougham Place shop that doubles as an equipment showroom: a handful of tables, a counter and shelves of brewing kit. Serious about espresso.",
    rating: {
      basis: "inferred",
      implied10: 7,
      rationale: "Positive, kit-focused write-up.",
    },
    coffee5: 4,
    vibe5: 3,
    evidence: {
      provenance: "indexed_page",
      corroboration: 1,
      specificity: "high",
      roasterCheck: "not_stated",
      venueMatch: "exact",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
    notes: "Postcode differs across sources (EH3 9JU vs EH3 9HW).",
  },
  {
    key: "bcs-north-tea-power-2013",
    sourceId: "brians-coffee-spot",
    venueSlug: "north-tea-power-mcr",
    venueLabel: "North Tea Power, Tib Street",
    url: "https://www.brian-coffee-spot.com/2013/02/14/north-tea-power",
    publishedOn: "2013-02-14",
    observed:
      "Locates the cafe on an elevated colonnade on Tib Street; rates both the coffee and the 20+ loose-leaf teas highly.",
    summary:
      "Northern Quarter cafe on a raised colonnade off Tib Street, equally serious about coffee and loose-leaf tea (20-plus teas). Both rated highly.",
    rating: {
      basis: "inferred",
      implied10: 7,
      rationale: "Rated coffee and tea highly; no score.",
    },
    coffee5: 4,
    vibe5: 4,
    evidence: {
      provenance: "indexed_page",
      corroboration: 0,
      specificity: "high",
      roasterCheck: "not_stated",
      venueMatch: "exact",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
    notes: "Creative Tourist lists the venue as permanently closed.",
  },
  {
    key: "bcs-takk-2015",
    sourceId: "brians-coffee-spot",
    venueSlug: "takk-northern-quarter",
    venueLabel: "Takk, Tariff Street",
    url: "https://www.brian-coffee-spot.com/2015/01/12/takk",
    publishedOn: "2015-01-12",
    observed:
      "Visits in August and November 2014; unassuming storefront up three stone steps; Clifton Coffee Roasters espresso; tables, window bar and benches; cinnamon Danish.",
    summary:
      "Unassuming Northern Quarter shop up a few stone steps, with Clifton Coffee on espresso, a window bar and benches. Visited twice in 2014; the pastries got a mention too.",
    rating: {
      basis: "inferred",
      implied10: 7.5,
      rationale: "Return visits and warm detail.",
    },
    coffee5: 4,
    vibe5: 4,
    evidence: {
      provenance: "indexed_page",
      corroboration: 0,
      specificity: "high",
      roasterCheck: "mismatch",
      venueMatch: "exact",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
    notes:
      "Venue record lists Coffee Collective and Workshop; review era was Clifton. Creative Tourist lists 6 Tariff Street as closed, with ASAP Coffee now on the site.",
  },
  {
    key: "bcs-small-st-2017",
    sourceId: "brians-coffee-spot",
    venueSlug: "small-street-bristol",
    venueLabel: "Small St Espresso, Bristol",
    url: "https://www.brian-coffee-spot.com/2017/04/05/small-st-espresso-update-2",
    publishedOn: "2017-04-05",
    observed:
      "Update after changes to the cafe; runner-up for the blog's 2017 Best Physical Space award; roaster listed as Clifton Coffee plus guests.",
    summary:
      "Tiny espresso bar that punches well above its size: Clifton Coffee plus guests, and a room good enough to be shortlisted for the blog's best physical space award in 2017.",
    rating: {
      basis: "inferred",
      implied10: 8,
      rationale: "Award shortlist plus repeated updates.",
    },
    coffee5: 4,
    vibe5: 5,
    evidence: {
      provenance: "indexed_page",
      corroboration: 2,
      specificity: "high",
      roasterCheck: "mismatch",
      venueMatch: "exact",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
    notes: "Venue record lists Round Hill and Workshop; review lists Clifton plus guests.",
  },
  {
    key: "bcs-full-court-press-2015",
    sourceId: "brians-coffee-spot",
    venueSlug: "full-court-press-bristol",
    venueLabel: "Full Court Press, Broad Street",
    url: "https://www.brian-coffee-spot.com/2015/10/07/full-court-press-update",
    publishedOn: "2015-10-07",
    observed:
      "2013 original called it the latest addition to Broad Street's coffee scene; 2015 update revisits with a refreshed gallery.",
    summary:
      "One of the cafes that made Broad Street a Bristol coffee strip, revisited two years after opening and still worth the trip.",
    rating: {
      basis: "inferred",
      implied10: 7,
      rationale: "Revisited and re-featured; little detail visible.",
    },
    coffee5: 4,
    vibe5: 3,
    evidence: {
      provenance: "indexed_page",
      corroboration: 0,
      specificity: "low",
      roasterCheck: "not_stated",
      venueMatch: "exact",
      conflictOfInterest: "none",
      consistency: "conflicting",
    },
    notes: "Opening year conflicts between sources (2012 per Time Out, 2013 per Bristol247).",
  },
  {
    key: "bcs-ozone-2019",
    sourceId: "brians-coffee-spot",
    venueSlug: "ozone-shoreditch",
    venueLabel: "Ozone Coffee Roasters, Leonard Street",
    url: "https://www.brian-coffee-spot.com/2019/08/01/ozone-coffee-roasters",
    publishedOn: "2019-08-01",
    observed: "URL and title only.",
    summary: "",
    rating: { basis: "none", reason: "Content not visible." },
    evidence: {
      provenance: "indexed_page",
      corroboration: 0,
      specificity: "low",
      roasterCheck: "not_stated",
      venueMatch: "exact",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
  },
  {
    key: "bcs-climpson-2015",
    sourceId: "brians-coffee-spot",
    venueSlug: "climpsons-broadway",
    venueLabel: "Climpson & Sons, Broadway Market",
    url: "https://www.brian-coffee-spot.com/2015/03/26/climpson-and-sons-cafe",
    publishedOn: "2015-03-26",
    observed: "URL and title only.",
    summary: "",
    rating: { basis: "none", reason: "Content not visible." },
    evidence: {
      provenance: "indexed_page",
      corroboration: 0,
      specificity: "low",
      roasterCheck: "not_stated",
      venueMatch: "exact",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
  },
  {
    key: "bcs-nostos-2021",
    sourceId: "brians-coffee-spot",
    venueSlug: "nostos-battersea",
    venueLabel: "Nostos Coffee, Battersea",
    url: "https://www.brian-coffee-spot.com/2021/08/26/nostos-coffee",
    publishedOn: "2021-08-26",
    observed: "URL and title only.",
    summary: "",
    rating: { basis: "none", reason: "Content not visible." },
    evidence: {
      provenance: "indexed_page",
      corroboration: 0,
      specificity: "low",
      roasterCheck: "not_stated",
      venueMatch: "exact",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
  },
  {
    key: "bcs-allpress-dalston-2017",
    sourceId: "brians-coffee-spot",
    venueSlug: "allpress-shoreditch",
    venueLabel: "Allpress (Dalston roastery, not Redchurch Street)",
    url: "https://www.brian-coffee-spot.com/2017/03/06/allpress-dalston",
    publishedOn: "2017-03-06",
    observed:
      "Review of the Dalston roastery cafe; notes Redchurch Street continues only as an espresso bar since the roastery moved in 2015.",
    summary: "",
    rating: { basis: "inferred", implied10: 7.5, rationale: "Positive, but about a different branch." },
    coffee5: 4,
    vibe5: 4,
    evidence: {
      provenance: "indexed_page",
      corroboration: 0,
      specificity: "high",
      roasterCheck: "match",
      venueMatch: "mismatch",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
    notes: "Wrong branch for our venue; recorded to show the venue gate.",
  },
  {
    key: "bcs-outpost-hard-lines-2017",
    sourceId: "brians-coffee-spot",
    venueSlug: "hatch-cardiff",
    venueLabel: "Hard Lines (Castle Emporium counter, not Castle Arcade)",
    url: "https://www.brian-coffee-spot.com/2017/09/14/outpost-coffee-vinyl",
    publishedOn: "2017-09-14",
    observed:
      "Review of the counter inside Castle Emporium on Womanby Street. The Castle Arcade unit in our venue record is Coffee Barker, which serves Hard Lines beans.",
    summary: "",
    rating: { basis: "inferred", implied10: 7.5, rationale: "Positive, but about a different site." },
    coffee5: 4,
    vibe5: 4,
    evidence: {
      provenance: "indexed_page",
      corroboration: 1,
      specificity: "high",
      roasterCheck: "match",
      venueMatch: "mismatch",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
    notes:
      "Venue record (slug hatch-cardiff, 57 Castle Arcade) appears to mix up Hard Lines with Coffee Barker. Venue data needs checking.",
  },

  // ──────────────────────────────────────────────────────────────────────────
  // Time Out
  // ──────────────────────────────────────────────────────────────────────────
  {
    key: "to-monmouth-borough",
    sourceId: "time-out",
    venueSlug: "monmouth-borough",
    venueLabel: "Monmouth Coffee, Borough",
    url: "https://www.timeout.com/london/restaurants/monmouth-coffee-company",
    publishedOn: "2016-01-01",
    observed:
      "4/5 stars, Recommended. Rates the coffee among London's best; seating simple but comfortable.",
    summary:
      "Four stars. Coffee ranked among the best in London; the Borough room is simple, with comfortable enough seating and a queue that comes with the territory.",
    rating: { basis: "explicit", sourceRating: "4/5 stars", implied10: 8 },
    coffee5: 5,
    vibe5: 3,
    evidence: {
      provenance: "indexed_page",
      corroboration: 2,
      specificity: "medium",
      roasterCheck: "not_stated",
      venueMatch: "exact",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
    notes: "Publication date not visible; 2016-01-01 is a placeholder for an undated listing.",
  },
  {
    key: "to-prufrock",
    sourceId: "time-out",
    venueSlug: "prufrock-coffee",
    venueLabel: "Prufrock Coffee, Leather Lane",
    url: "https://www.timeout.com/london/restaurants/prufrock-coffee-1",
    publishedOn: "2016-01-01",
    observed:
      "4/5 stars; spacious, light and bright cafe that serves brunch but specialises in coffee.",
    summary:
      "Four stars. A spacious, bright room; there is brunch, but coffee is the point.",
    rating: { basis: "explicit", sourceRating: "4/5 stars", implied10: 8 },
    coffee5: 4,
    vibe5: 4,
    evidence: {
      provenance: "indexed_page",
      corroboration: 3,
      specificity: "medium",
      roasterCheck: "not_stated",
      venueMatch: "exact",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
    notes: "Publication date not visible; placeholder date.",
  },
  {
    key: "to-caravan-kings-cross",
    sourceId: "time-out",
    venueSlug: "caravan-kings-cross",
    venueLabel: "Caravan, King's Cross",
    url: "https://timeout.com/london/restaurants/caravan-kings-cross",
    publishedOn: "2016-01-01",
    observed:
      "Excerpt: the fruity Caravan blend is perfectly brewed, whether as a textbook espresso or an expertly feathered flat white; setting over Granary Square's fountains is a further plus.",
    summary:
      "The house Caravan blend is handled well, from a textbook espresso to a neatly poured flat white, and the terrace over Granary Square's fountains adds to it.",
    rating: {
      basis: "inferred",
      implied10: 8,
      rationale: "Unqualified praise for the coffee; star rating not visible.",
    },
    coffee5: 5,
    vibe5: 4,
    evidence: {
      provenance: "indexed_page",
      corroboration: 1,
      specificity: "high",
      roasterCheck: "match",
      venueMatch: "exact",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
    notes: "Publication date not visible; placeholder date.",
  },
  {
    key: "to-ozone-leonard-street",
    sourceId: "time-out",
    venueSlug: "ozone-shoreditch",
    venueLabel: "Ozone Coffee Roasters, Leonard Street",
    url: "https://www.timeout.com/london/restaurants/ozone-coffee",
    publishedOn: "2016-01-01",
    observed:
      "Short listing: a big hit with Silicon Roundabout office workers; drinks from the basement roastery can cool on the way down; otherwise little to complain about.",
    summary:
      "Popular with the Old Street office crowd. Only real gripe: coffee can lose heat between bar and table in the split-level room. Otherwise hard to fault.",
    rating: {
      basis: "inferred",
      implied10: 7,
      rationale: "One minor complaint, otherwise positive; stars not visible.",
    },
    coffee5: 4,
    vibe5: 4,
    evidence: {
      provenance: "indexed_page",
      corroboration: 2,
      specificity: "medium",
      roasterCheck: "not_stated",
      venueMatch: "exact",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
    notes: "Publication date not visible; placeholder date.",
  },
  {
    key: "to-nude-hanbury",
    sourceId: "time-out",
    venueSlug: "nude-spitalfields",
    venueLabel: "Nude Espresso, Hanbury Street",
    url: "https://www.timeout.com/london/restaurants/nude-espresso",
    publishedOn: "2016-01-01",
    observed:
      "Espresso blend is dark-roasted and short on sweetness, so milk drinks are the order; long narrow ground-floor room gets crowded at weekends, but good-natured and well run.",
    summary:
      "House espresso runs dark and not especially sweet, so milk drinks are the better order. The long, narrow room is attractive and gets packed at weekends, but stays good-humoured and well run.",
    rating: {
      basis: "inferred",
      implied10: 6,
      rationale: "Reservations about the espresso, praise for the room.",
    },
    coffee5: 3,
    vibe5: 4,
    evidence: {
      provenance: "indexed_page",
      corroboration: 1,
      specificity: "high",
      roasterCheck: "match",
      venueMatch: "exact",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
    notes: "Publication date not visible; placeholder date.",
  },
  {
    key: "to-small-st-bristol",
    sourceId: "time-out",
    venueSlug: "small-street-bristol",
    venueLabel: "Small St Espresso, Bristol",
    url: "https://www.timeout.com/bristol/restaurants/small-st-espresso",
    publishedOn: "2016-01-01",
    observed: "Included in Time Out's best Bristol coffee shops; described as the epitome of cosy.",
    summary: "On Time Out's list of Bristol's best coffee shops; a tiny, very cosy room.",
    rating: {
      basis: "inferred",
      implied10: 7.5,
      rationale: "Best-of list inclusion; coffee quality implied by the list, not described.",
    },
    coffee5: 4,
    vibe5: 5,
    evidence: {
      provenance: "indexed_page",
      corroboration: 2,
      specificity: "low",
      roasterCheck: "not_stated",
      venueMatch: "exact",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
    notes: "Publication date not visible; placeholder date.",
  },
  {
    key: "to-high-street-flat-whites-pret",
    sourceId: "time-out",
    venueSlug: "pret-a-manger-victoria",
    venueLabel: "Pret A Manger (chain test)",
    url: "https://www.timeout.com/london/news/strong-weak-bitter-sweet-time-outs-ultimate-guide-to-londons-high-street-flat-whites-020425",
    publishedOn: "2025-02-04",
    observed:
      "Time Out's coffee lead tasted London high-street flat whites on strong-weak and bitter-sweet axes; Pret and Greggs tied for bitterest.",
    summary:
      "In Time Out's side-by-side tasting of high-street flat whites, Pret's tied for the most bitter cup on test.",
    rating: {
      basis: "inferred",
      implied10: 3,
      rationale: "Bottom of the bitter-sweet axis in a chain comparison.",
    },
    coffee5: 2,
    vibe5: 2,
    evidence: {
      provenance: "indexed_page",
      corroboration: 0,
      specificity: "medium",
      roasterCheck: "not_stated",
      venueMatch: "branch_unverified",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
    notes: "Chain-level test, branch not stated. Vibe not assessed; set low to match the anchor role.",
  },
  {
    key: "to-kaffeine-eastcastle",
    sourceId: "time-out",
    venueSlug: "kaffeine-fitzrovia",
    venueLabel: "Kaffeine (Eastcastle Street branch, not Great Titchfield Street)",
    url: "https://www.timeout.com/london/restaurants/kaffeine-eastcastle-street",
    publishedOn: "2016-01-01",
    observed: "3/5 stars (James French) for the Eastcastle Street branch; high stools uncomfortable.",
    summary: "",
    rating: { basis: "explicit", sourceRating: "3/5 stars", implied10: 6 },
    coffee5: 4,
    vibe5: 2,
    evidence: {
      provenance: "indexed_page",
      corroboration: 0,
      specificity: "medium",
      roasterCheck: "not_stated",
      venueMatch: "mismatch",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
    notes: "Different branch; rejected by the venue gate.",
  },
  {
    key: "to-dcsa-leather-lane",
    sourceId: "time-out",
    venueSlug: "department-leather-lane",
    venueLabel: "Department of Coffee and Social Affairs, Leather Lane",
    url: "https://timeout.com/london/restaurants/department-of-coffee-social-affairs",
    publishedOn: "2016-01-01",
    observed:
      "Very busy on weekdays, relaxed at weekends. A later search excerpt adds that staff sometimes fail to warm the cups, though that does not keep the reviewer away.",
    summary:
      "Packed on weekdays, relaxed at weekends. Cups are not always warmed, a small lapse that does not stop the reviewer coming back.",
    rating: { basis: "inferred", implied10: 7, rationale: "One complaint, but a returning customer." },
    coffee5: 4,
    vibe5: 4,
    evidence: {
      provenance: "indexed_page",
      corroboration: 0,
      specificity: "low",
      roasterCheck: "not_stated",
      venueMatch: "exact",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
    notes: "Several listings mark the Leather Lane site permanently closed.",
  },

  // ──────────────────────────────────────────────────────────────────────────
  // The Infatuation
  // ──────────────────────────────────────────────────────────────────────────
  {
    key: "inf-prufrock",
    sourceId: "the-infatuation",
    venueSlug: "prufrock-coffee",
    venueLabel: "Prufrock Coffee, Leather Lane",
    url: "https://theinfatuation.com/london/reviews/prufrock-coffee",
    publishedOn: "2018-01-01",
    observed:
      "Says Prufrock has long been one of London's best, for the coffee and for the room you drink it in.",
    summary:
      "One of London's best for a long time, on both counts: the coffee and the space you drink it in.",
    rating: {
      basis: "inferred",
      implied10: 8.5,
      rationale: "Strong praise on both axes; numeric score not visible.",
    },
    coffee5: 5,
    vibe5: 4,
    evidence: {
      provenance: "indexed_page",
      corroboration: 3,
      specificity: "low",
      roasterCheck: "not_stated",
      venueMatch: "exact",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
    notes: "Publication date not visible; placeholder date.",
  },
  {
    key: "inf-caravan-kings-cross",
    sourceId: "the-infatuation",
    venueSlug: "caravan-kings-cross",
    venueLabel: "Caravan, King's Cross",
    url: "https://theinfatuation.com/london/reviews/caravan-kings-cross",
    publishedOn: "2018-01-01",
    observed: "Score 7.8 shown; review text not visible.",
    summary: "Scored 7.8 out of 10 by The Infatuation.",
    rating: { basis: "explicit", sourceRating: "7.8/10", implied10: 7.8 },
    coffee5: 4,
    vibe5: 4,
    evidence: {
      provenance: "indexed_page",
      corroboration: 1,
      specificity: "low",
      roasterCheck: "not_stated",
      venueMatch: "exact",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
    notes: "Axis split not visible; both set to 4 from the overall score. Placeholder date.",
  },

  // ──────────────────────────────────────────────────────────────────────────
  // Best Coffee Guide
  // ──────────────────────────────────────────────────────────────────────────
  {
    key: "bcg-prufrock",
    sourceId: "best-coffee-guide",
    venueSlug: "prufrock-coffee",
    venueLabel: "Prufrock Coffee, Leather Lane",
    url: "https://www.bestcoffee.guide/cafe/prufrock-coffee-on-leather-lane",
    publishedOn: "2020-01-01",
    observed:
      "Editor's Pick; calls the talent and skill behind the Leather Lane bar extraordinary.",
    summary: "An editor's pick. The skill behind the Leather Lane bar is singled out as exceptional.",
    rating: { basis: "explicit", sourceRating: "Editor's Pick", implied10: 9 },
    coffee5: 5,
    vibe5: 4,
    evidence: {
      provenance: "indexed_page",
      corroboration: 3,
      specificity: "medium",
      roasterCheck: "not_stated",
      venueMatch: "exact",
      conflictOfInterest: "none",
      consistency: "conflicting",
    },
    notes: "Page carries a 'Temporarily Closed' label that other sources do not. Placeholder date.",
  },
  {
    key: "bcg-kaffeine",
    sourceId: "best-coffee-guide",
    venueSlug: "kaffeine-fitzrovia",
    venueLabel: "Kaffeine, Great Titchfield Street",
    url: "https://bestcoffee.guide/cafe/kaffeine",
    publishedOn: "2020-01-01",
    observed: "Notes a range of seating and great coffee at 66 Great Titchfield Street.",
    summary: "Great coffee and more seating options than the size suggests.",
    rating: { basis: "inferred", implied10: 7, rationale: "Brief positive listing." },
    coffee5: 4,
    vibe5: 4,
    evidence: {
      provenance: "indexed_page",
      corroboration: 1,
      specificity: "low",
      roasterCheck: "not_stated",
      venueMatch: "exact",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
    notes: "Placeholder date.",
  },

  // ──────────────────────────────────────────────────────────────────────────
  // Other publications
  // ──────────────────────────────────────────────────────────────────────────
  {
    key: "b247-small-st-2014",
    sourceId: "bristol247",
    venueSlug: "small-street-bristol",
    venueLabel: "Small St Espresso, Bristol",
    url: "https://www.bristol247.com/food-and-drink/cafes/small-street-espresso/",
    publishedOn: "2014-01-01",
    observed: "2014 review saying it now serves some of the best coffee in the city.",
    summary: "Reviewed in 2014 as serving some of the best coffee in Bristol.",
    rating: { basis: "inferred", implied10: 8, rationale: "'Some of the best in the city'." },
    coffee5: 5,
    vibe5: 4,
    evidence: {
      provenance: "indexed_page",
      corroboration: 2,
      specificity: "low",
      roasterCheck: "not_stated",
      venueMatch: "exact",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
    notes: "Month not visible; 2014-01-01 placeholder.",
  },
  {
    key: "list-machina-brougham",
    sourceId: "the-list",
    venueSlug: "machina-edinburgh",
    venueLabel: "Machina Espresso, Brougham Place",
    url: "https://list.co.uk/news/5-specialist-coffee-shops-in-edinburgh-46676",
    publishedOn: "2016-01-01",
    observed: "Calls the Brougham Place shop a haven for serious coffee drinkers and gear enthusiasts.",
    summary: "Picked as one of Edinburgh's specialist coffee shops: a haven for serious coffee drinkers and kit obsessives.",
    rating: { basis: "inferred", implied10: 7.5, rationale: "Specialist pick." },
    coffee5: 4,
    vibe5: 3,
    evidence: {
      provenance: "indexed_page",
      corroboration: 1,
      specificity: "low",
      roasterCheck: "not_stated",
      venueMatch: "exact",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
    notes: "Placeholder date.",
  },
  {
    key: "nudge-ozone",
    sourceId: "the-nudge",
    venueSlug: "ozone-shoreditch",
    venueLabel: "Ozone Coffee Roasters, Leonard Street",
    url: "https://thenudge.com/london-restaurants/ozone-coffee-roasters-cafe/",
    publishedOn: "2019-01-01",
    observed: "Places the cafe at the vanguard of London's third-wave coffee shops.",
    summary: "Credited as one of the cafes that started London's third-wave scene, with its own roastery on site.",
    rating: { basis: "inferred", implied10: 7, rationale: "Reputational praise." },
    coffee5: 4,
    vibe5: 4,
    evidence: {
      provenance: "indexed_page",
      corroboration: 2,
      specificity: "low",
      roasterCheck: "match",
      venueMatch: "exact",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
    notes: "Placeholder date.",
  },
  {
    key: "which-nero-taste-test",
    sourceId: "which",
    venueSlug: "caffe-nero-bond-street",
    venueLabel: "Caffè Nero (chain taste test)",
    url: "https://bakeryinfo.co.uk/news/caffe-nero-comes-out-top-for-coffee/617926.article",
    publishedOn: "2013-01-01",
    observed:
      "Which? expert taste test: Caffè Nero topped both the Americano and cappuccino categories; its Americano was the only one where bean origin could be identified.",
    summary:
      "Came top among high-street chains in a Which? expert taste test, winning on both Americano and cappuccino; the only Americano where the taster could place the bean's origin.",
    rating: {
      basis: "inferred",
      implied10: 3.5,
      rationale:
        "Best of the chains tested, but still a convenience stop next to speciality shops; ranked above Pret within the same test.",
    },
    coffee5: 3,
    vibe5: 3,
    evidence: {
      provenance: "indexed_page",
      corroboration: 1,
      specificity: "medium",
      roasterCheck: "not_stated",
      venueMatch: "branch_unverified",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
    notes: "Reported via trade press; chain-level test. Vibe not assessed; neutral 3.",
  },
  {
    key: "which-pret-taste-test",
    sourceId: "which",
    venueSlug: "pret-a-manger-victoria",
    venueLabel: "Pret A Manger (chain taste test)",
    url: "https://craftguildofchefs.org/news/pret-manger-named-worst-coffee-shop-high-street-according-expert",
    publishedOn: "2013-01-01",
    observed:
      "Same Which? test: Pret's Americano scored 3 and its cappuccino 4, both failing; Pret replied that it was a single test.",
    summary:
      "Finished bottom of the same Which? chain taste test: both its Americano and cappuccino were marked as fails. Pret called it a one-off test.",
    rating: { basis: "explicit", sourceRating: "Americano 3, cappuccino 4 (fail)", implied10: 3 },
    coffee5: 2,
    vibe5: 2,
    evidence: {
      provenance: "indexed_page",
      corroboration: 1,
      specificity: "medium",
      roasterCheck: "not_stated",
      venueMatch: "branch_unverified",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
    notes: "Reported via trade press; chain-level test. Vibe not assessed; set low to match the anchor role.",
  },
  {
    key: "hgl-prufrock",
    sourceId: "hatton-garden-london",
    venueSlug: "prufrock-coffee",
    venueLabel: "Prufrock Coffee, Leather Lane",
    url: "https://hatton-garden.london/eat/prufrock",
    publishedOn: "2020-01-01",
    observed:
      "Busy cafe full of Leather Lane's weekday bustle and a very relaxed space at weekends.",
    summary: "Buzzing with Leather Lane's weekday market crowd, calm at weekends.",
    rating: { basis: "inferred", implied10: 7, rationale: "Atmosphere only; promotional context." },
    coffee5: 4,
    vibe5: 4,
    evidence: {
      provenance: "indexed_page",
      corroboration: 1,
      specificity: "low",
      roasterCheck: "not_stated",
      venueMatch: "exact",
      conflictOfInterest: "disclosed",
      consistency: "consistent",
    },
    notes: "District marketing site promoting local businesses.",
  },

  // Held: page exists, verdict not visible.
  {
    key: "dsm-kaffeine-2016",
    sourceId: "double-skinny-macchiato",
    venueSlug: "kaffeine-fitzrovia",
    venueLabel: "Kaffeine, Great Titchfield Street",
    url: "https://www.doubleskinnymacchiato.com/2016/08/kaffeine-great-titchfield-street-fitzrovia-review.html",
    publishedOn: "2016-08-01",
    observed: "URL and title only.",
    summary: "",
    rating: { basis: "none", reason: "Content not visible." },
    evidence: {
      provenance: "indexed_page",
      corroboration: 0,
      specificity: "low",
      roasterCheck: "not_stated",
      venueMatch: "exact",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
  },
  {
    key: "dsm-curators-2021",
    sourceId: "double-skinny-macchiato",
    venueSlug: "curators-fenchurch",
    venueLabel: "Curators Coffee Studio, Cullum Street",
    url: "https://www.doubleskinnymacchiato.com/2021/07/curators-coffee-studio-london.html",
    publishedOn: "2021-07-01",
    observed: "URL and title only.",
    summary: "",
    rating: { basis: "none", reason: "Content not visible." },
    evidence: {
      provenance: "indexed_page",
      corroboration: 0,
      specificity: "low",
      roasterCheck: "not_stated",
      venueMatch: "exact",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
  },
  {
    key: "cv-climpson",
    sourceId: "the-coffee-vine",
    venueSlug: "climpsons-broadway",
    venueLabel: "Climpson & Sons, Broadway Market",
    url: "https://thecoffeevine.com/reviews/cafes/unitedkingdom/london/climpson-sons-cafe-london-uk/",
    publishedOn: "2020-01-01",
    observed:
      "Index excerpt (seen in a later search): a cosy spot where the team serves some of the world's finest coffees.",
    summary: "A cosy Broadway Market fixture whose team serves some of the finest coffee around.",
    rating: { basis: "inferred", implied10: 8, rationale: "'Some of the world's finest coffees'." },
    coffee5: 5,
    vibe5: 4,
    evidence: {
      provenance: "indexed_page",
      corroboration: 0,
      specificity: "low",
      roasterCheck: "not_stated",
      venueMatch: "exact",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
  },
  {
    key: "cv-greytone",
    sourceId: "the-coffee-vine",
    venueSlug: "greytone-bristol",
    venueLabel: "Greytone Coffee, Bristol",
    url: "https://thecoffeevine.com/reviews/cafes/unitedkingdom/bristol/greytone-coffee-in-bristol/",
    publishedOn: "2024-01-01",
    observed: "URL and title only.",
    summary: "",
    rating: { basis: "none", reason: "Content not visible." },
    evidence: {
      provenance: "indexed_page",
      corroboration: 0,
      specificity: "low",
      roasterCheck: "not_stated",
      venueMatch: "exact",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
  },

  // ──────────────────────────────────────────────────────────────────────────
  // Rejected on authenticity grounds (kept for the audit)
  // ──────────────────────────────────────────────────────────────────────────
  {
    key: "trustpilot-kaffeine",
    sourceId: "trustpilot-user",
    venueSlug: "kaffeine-fitzrovia",
    venueLabel: "Kaffeine",
    url: "https://www.trustpilot.com/review/kaffeine.co.uk",
    publishedOn: "2024-01-01",
    observed: "2/5: coffee good, staff not very pleasant. Branch not stated.",
    summary: "Coffee fine, service unfriendly.",
    rating: { basis: "explicit", sourceRating: "2/5", implied10: 4 },
    coffee5: 4,
    vibe5: 2,
    evidence: {
      provenance: "secondhand_summary",
      corroboration: 0,
      specificity: "low",
      roasterCheck: "not_stated",
      venueMatch: "branch_unverified",
      conflictOfInterest: "none",
      consistency: "conflicting",
    },
    notes: "Anonymous, branch unknown, and contradicted by another blog's report of excellent service.",
  },
  {
    key: "foursquare-nude",
    sourceId: "foursquare-user",
    venueSlug: "nude-spitalfields",
    venueLabel: "Nude Espresso, Hanbury Street",
    url: "https://foursquare.com/venue/4acd7f02f964a52034cc20e3",
    publishedOn: "2012-01-01",
    observed: "Tip: the house espresso is the reason they haven't moved out of East London.",
    summary: "Loves the house espresso.",
    rating: { basis: "inferred", implied10: 8, rationale: "Enthusiastic one-liner." },
    coffee5: 5,
    vibe5: 3,
    evidence: {
      provenance: "secondhand_summary",
      corroboration: 0,
      specificity: "low",
      roasterCheck: "not_stated",
      venueMatch: "exact",
      conflictOfInterest: "none",
      consistency: "conflicting",
    },
    notes: "Anonymous one-liner; contradicts Time Out's view of the same espresso.",
  },
  {
    key: "wanderlog-climpson",
    sourceId: "wanderlog-aggregate",
    venueSlug: "climpsons-broadway",
    venueLabel: "Climpson & Sons, Broadway Market",
    url: "https://wanderlog.com/place/details/1478239",
    publishedOn: "2025-01-01",
    observed: "Machine summary of user reviews: nutty Colombian batch brew, grab-and-go, few seats.",
    summary: "Aggregated user impressions: good batch brew, little seating.",
    rating: { basis: "inferred", implied10: 7, rationale: "Aggregate sentiment." },
    coffee5: 4,
    vibe5: 3,
    evidence: {
      provenance: "secondhand_summary",
      corroboration: 1,
      specificity: "medium",
      roasterCheck: "not_stated",
      venueMatch: "exact",
      conflictOfInterest: "none",
      consistency: "consistent",
    },
    notes: "Not a single reviewer's first-hand account.",
  },
  {
    key: "balance-climpson",
    sourceId: "balance-journal",
    venueSlug: "climpsons-broadway",
    venueLabel: "Climpson & Sons",
    url: "https://balancejournal.co/food-drink/climpson-and-sons-review",
    publishedOn: "2026-01-01",
    observed:
      "Review published by a competing roaster's blog; dates Climpson's opening to about 2002, against 2005 elsewhere.",
    summary: "Competitor-published review of the roaster and cafe.",
    rating: { basis: "inferred", implied10: 7, rationale: "Generally positive." },
    coffee5: 4,
    vibe5: 3,
    evidence: {
      provenance: "indexed_page",
      corroboration: 0,
      specificity: "low",
      roasterCheck: "match",
      venueMatch: "exact",
      conflictOfInterest: "undisclosed",
      consistency: "conflicting",
    },
    notes: "Commercial competitor reviewing a rival, with factual errors.",
  },
  {
    key: "batch-square-mile-beans",
    sourceId: "batch-coffee-club",
    venueSlug: "square-mile-bethnal-green",
    venueLabel: "Square Mile (beans, not the cafe)",
    url: "https://batchcoffee.co.uk/coffeereviews/square-mile-coffee-roasters",
    publishedOn: "2024-01-01",
    observed: "Retailer review of Square Mile's roasted coffee as a subscription product.",
    summary: "Bean review, not a venue visit.",
    rating: { basis: "inferred", implied10: 8, rationale: "Positive bean review." },
    coffee5: 4,
    vibe5: 3,
    evidence: {
      provenance: "indexed_page",
      corroboration: 0,
      specificity: "medium",
      roasterCheck: "match",
      venueMatch: "mismatch",
      conflictOfInterest: "disclosed",
      consistency: "consistent",
    },
    notes:
      "Reviews beans, not a cafe. Also note: other sources say Square Mile has no cafe of its own; the seed venue's address (Pratt Mews, NW1) needs checking.",
  },
];

/** All venues added by the import: the original batch plus the per-city files. */
export const NEW_VENUES: readonly NewVenue[] = [...BASE_VENUES, ...CITY_DATA.flatMap((c) => c.venues)];

/** All candidates: the original batch plus the per-city files in lib/public-reviews/data/. */
export const CANDIDATE_REVIEWS: readonly CandidateReview[] = [
  ...BASE_CANDIDATES,
  ...CITY_DATA.flatMap((c) => c.candidates),
];
