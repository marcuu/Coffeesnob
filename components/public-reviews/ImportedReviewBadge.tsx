import {
  provenanceTooltip,
  verdictLabel,
  type ReviewProvenanceSummary,
} from "@/lib/public-reviews/display";

export function ImportedReviewBadge({ provenance }: { provenance: ReviewProvenanceSummary }) {
  return (
    <span
      className="inline-flex items-center gap-1 rounded-full border px-2.5 py-0.5 text-xs font-medium"
      style={{
        borderColor: "var(--color-border)",
        color: "var(--color-muted-foreground)",
      }}
      title={provenanceTooltip(provenance)}
    >
      Public review · {verdictLabel(provenance.authenticity_verdict)}
    </span>
  );
}

export function ImportedReviewSource({ provenance }: { provenance: ReviewProvenanceSummary }) {
  return (
    <a
      href={provenance.source_url}
      target="_blank"
      rel="noopener noreferrer nofollow"
      style={{
        fontFamily: "var(--font-mono)",
        fontSize: 11,
        letterSpacing: "0.1em",
        textTransform: "uppercase",
        color: "var(--color-muted-foreground)",
        textDecoration: "underline",
        textUnderlineOffset: 3,
      }}
    >
      Original at {provenance.source_name}
      {provenance.source_rating ? ` · ${provenance.source_rating}` : ""} ↗
    </a>
  );
}
