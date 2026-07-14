# Recommendation scoring

Security is evaluated before scoring. A security rejection cannot be
offset by any other category.

Score candidates from 0 to 100:

- Goal fit: 0–35
- Expected reduction in mistakes or rework: 0–20
- Token efficiency: 0–15
- Maintenance quality: 0–10
- Source trust: 0–10
- Minimalism and lack of duplication: 0–10

Apply penalties:

- Duplicates a built-in capability: minus 20
- Broad or vague activation scope: minus 10
- Large instructions for a narrow benefit: minus 10
- Unnecessary dependencies: minus 10
- Stale or abandoned repository: minus 15
- No meaningful evidence of usefulness: minus 20

Interpretation:

- 80–100: strong audit candidate
- 65–79: possible audit candidate
- 50–64: weak candidate
- below 50: skip

Token-effect rules:

- Never claim a percentage without measured benchmarks.
- Estimate the mechanism, not just the result.
- Count reduced retries, repeated prompting, duplicated context, and
  deterministic automation as potential benefits.
- Count the skill description, invoked body, dependencies, false
  activations, and maintenance as costs.
- Skipping validation is not token efficiency.
- “Install nothing” is a successful recommendation when appropriate.
