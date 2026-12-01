---
name: review-findings
description: Validate supplied code review findings against this checkout. Use when someone asks whether reported issues are real or which ones need a fix.
---

# Validate review findings

1. Read each supplied claim and identify the revision it refers to. If the checkout has moved, check whether the claimed behavior still exists.
2. Trace the relevant caller, inputs and code path. When code alone leaves the outcome uncertain, run the smallest test or reproduction that can distinguish the possibilities.
3. Give each finding one of three verdicts (**confirmed**, **refuted**, or **unverified**). Cite the file and line, and say what you observed. For an unverified claim, identify the missing evidence. A passing analyzer alone cannot settle a runtime claim.
4. For a confirmed finding, describe the impact and smallest appropriate fix. Apply fixes when the user requested them. Report which checks you actually ran.
