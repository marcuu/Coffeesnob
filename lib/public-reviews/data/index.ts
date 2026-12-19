// Per-city candidate files from the December 2026 expansion. Order matters
// only for the audit's listing order.

import type { CityData } from "./helpers";
import { LONDON } from "./london";
import { MANCHESTER } from "./manchester";

export const CITY_DATA: readonly CityData[] = [LONDON, MANCHESTER];
