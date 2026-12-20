// Per-city candidate files from the December 2026 expansion. Order matters
// only for the audit's listing order.

import type { CityData } from "./helpers";
import { BRISTOL } from "./bristol";
import { COVERAGE } from "./coverage";
import { FLAT_WHITE_FRANK } from "./flat-white-frank";
import { FLAT_WHITE_FRANK_BOARDS } from "./flat-white-frank-boards";
import { LONDON } from "./london";
import { MANCHESTER } from "./manchester";
import { NORTH_MIDLANDS } from "./north-midlands";
import { REGIONS } from "./regions";
import { SCOTLAND } from "./scotland";

export const CITY_DATA: readonly CityData[] = [LONDON, MANCHESTER, BRISTOL, SCOTLAND, NORTH_MIDLANDS, REGIONS, COVERAGE, FLAT_WHITE_FRANK, FLAT_WHITE_FRANK_BOARDS];
