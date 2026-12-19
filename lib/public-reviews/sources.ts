// Registry of public review sources. Each source becomes one reviewer
// account (flagged `is_external_source`) so its imported reviews flow
// through the normal bucket/rank model and the scoring pipeline.
//
// Display names say where the review came from; the venue page adds an
// "Imported public review" badge and a link to the original. These accounts
// never sign in and are not added to `allowed_users`.

import type { AuthorKind, TrackRecord } from "./authenticity";

export type PublicSource = {
  id: string;
  displayName: string;
  platform: string;
  profileUrl: string;
  /** One-line description shown as the reviewer bio. Our words, not theirs. */
  bio: string;
  authorKind: AuthorKind;
  trackRecord: TrackRecord;
};

export const PUBLIC_SOURCES: readonly PublicSource[] = [
  {
    id: "flat-white-frank",
    displayName: "Flat White Frank",
    platform: "TikTok / Instagram",
    profileUrl: "https://www.tiktok.com/@flatwhitefrank",
    bio: "Pseudonymous UK creator reviewing flat whites since late 2024; ex-barista and roastery worker. 300+ flat whites reviewed per Jan 2026 press coverage.",
    authorKind: "pseudonymous_creator",
    trackRecord: "extensive",
  },
  {
    id: "brians-coffee-spot",
    displayName: "Brian's Coffee Spot",
    platform: "Blog",
    profileUrl: "https://www.brian-coffee-spot.com/",
    bio: "Long-running UK speciality coffee blog (since 2012) with detailed write-ups and periodic revisits.",
    authorKind: "named_blogger",
    trackRecord: "extensive",
  },
  {
    id: "time-out",
    displayName: "Time Out",
    platform: "Magazine",
    profileUrl: "https://www.timeout.com/london/restaurants",
    bio: "City listings and reviews magazine; star ratings out of 5 where published.",
    authorKind: "publication",
    trackRecord: "extensive",
  },
  {
    id: "the-infatuation",
    displayName: "The Infatuation",
    platform: "Restaurant guide",
    profileUrl: "https://www.theinfatuation.com/london",
    bio: "Restaurant and cafe guide; scores out of 10.",
    authorKind: "publication",
    trackRecord: "extensive",
  },
  {
    id: "best-coffee-guide",
    displayName: "Best Coffee Guide",
    platform: "Coffee guide",
    profileUrl: "https://www.bestcoffee.guide/",
    bio: "UK speciality coffee directory with editor's picks.",
    authorKind: "publication",
    trackRecord: "established",
  },
  {
    id: "bristol247",
    displayName: "Bristol247",
    platform: "Local magazine",
    profileUrl: "https://www.bristol247.com/food-and-drink/",
    bio: "Bristol city magazine covering cafes and food.",
    authorKind: "publication",
    trackRecord: "established",
  },
  {
    id: "the-list",
    displayName: "The List",
    platform: "Magazine",
    profileUrl: "https://list.co.uk/",
    bio: "Scottish listings magazine.",
    authorKind: "publication",
    trackRecord: "established",
  },
  {
    id: "the-nudge",
    displayName: "The Nudge",
    platform: "Magazine",
    profileUrl: "https://thenudge.com/",
    bio: "London food and going-out guide.",
    authorKind: "publication",
    trackRecord: "established",
  },
  {
    id: "which",
    displayName: "Which?",
    platform: "Consumer testing",
    profileUrl: "https://www.which.co.uk/",
    bio: "UK consumer organisation; ran blind expert taste tests of high-street coffee chains.",
    authorKind: "publication",
    trackRecord: "extensive",
  },
  {
    id: "hatton-garden-london",
    displayName: "Hatton Garden London",
    platform: "District guide",
    profileUrl: "https://hatton-garden.london/",
    bio: "Business-district marketing site listing local food and drink.",
    authorKind: "publication",
    trackRecord: "limited",
  },
  // Sources that appear only on rejected or held candidates. Listed so the
  // audit can name them; no reviewer account is created unless at least one
  // of their reviews is imported.
  {
    id: "double-skinny-macchiato",
    displayName: "Double Skinny Macchiato",
    platform: "Blog",
    profileUrl: "https://www.doubleskinnymacchiato.com/",
    bio: "London coffee and brunch blog.",
    authorKind: "named_blogger",
    trackRecord: "extensive",
  },
  {
    id: "the-coffee-vine",
    displayName: "The Coffee Vine",
    platform: "Blog",
    profileUrl: "https://thecoffeevine.com/",
    bio: "Travelling speciality coffee blog.",
    authorKind: "named_blogger",
    trackRecord: "extensive",
  },
  {
    id: "trustpilot-user",
    displayName: "Trustpilot user",
    platform: "User reviews",
    profileUrl: "https://www.trustpilot.com/",
    bio: "Anonymous consumer review.",
    authorKind: "anonymous",
    trackRecord: "unknown",
  },
  {
    id: "foursquare-user",
    displayName: "Foursquare user",
    platform: "User tips",
    profileUrl: "https://foursquare.com/",
    bio: "Anonymous user tip.",
    authorKind: "anonymous",
    trackRecord: "unknown",
  },
  {
    id: "wanderlog-aggregate",
    displayName: "Wanderlog summary",
    platform: "Aggregator",
    profileUrl: "https://wanderlog.com/",
    bio: "Machine-aggregated summary of user reviews.",
    authorKind: "anonymous",
    trackRecord: "unknown",
  },
  {
    id: "balance-journal",
    displayName: "Balance Journal",
    platform: "Roaster blog",
    profileUrl: "https://balancecoffee.co.uk/blogs/blog",
    bio: "Blog published by a competing coffee roaster.",
    authorKind: "publication",
    trackRecord: "limited",
  },
  {
    id: "batch-coffee-club",
    displayName: "Batch Coffee Club",
    platform: "Subscription retailer",
    profileUrl: "https://batchcoffee.co.uk/",
    bio: "Coffee subscription retailer reviewing roasters' beans.",
    authorKind: "publication",
    trackRecord: "established",
  },
  {
    id: "airial-travel",
    displayName: "airial.travel",
    platform: "Travel aggregator",
    profileUrl: "https://www.airial.travel/",
    bio: "Travel site that quotes third-party reviews.",
    authorKind: "anonymous",
    trackRecord: "unknown",
  },
] as const;

export function sourceById(id: string): PublicSource {
  const s = PUBLIC_SOURCES.find((x) => x.id === id);
  if (!s) throw new Error(`Unknown public review source: ${id}`);
  return s;
}
