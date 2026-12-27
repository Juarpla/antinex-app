// Identical validation at the service boundary and immediately before rendering.
export type Summary = { category: string; signal: string; quality: string };
export type Opinion = {
  assessment: "caution" | "uncertain" | "insufficient";
  action: "official" | "sender" | "call" | "resend";
};

export function optionsFor(summary: Summary) {
  const limited = summary.quality === "limited";
  const weak = [
    "no_warning",
    "weak_pattern",
    "weak_synthesis_pattern",
    "mixed_pattern",
  ].includes(summary.signal);
  const assessments = limited
    ? ["insufficient"]
    : weak
      ? ["uncertain"]
      : ["caution", "uncertain"];
  const actions =
    summary.category === "voice" ? ["call", "sender"] : ["official", "sender"];
  if (limited) actions.push("resend");
  return { assessments, actions };
}

export function opinion(value: unknown, summary: Summary): Opinion | null {
  if (
    !value ||
    typeof value !== "object" ||
    Array.isArray(value) ||
    Object.keys(value).sort().join(",") !== "action,assessment"
  )
    return null;
  const { assessment, action } = value as Opinion;
  const allowed = optionsFor(summary);
  return allowed.assessments.includes(assessment) &&
    allowed.actions.includes(action)
    ? { assessment, action }
    : null;
}
