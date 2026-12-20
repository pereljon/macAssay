# macAssay product DNA

This document defines the purpose and principles of macAssay. The [product design](../dev/features/product-design.md) describes the experience and the [requirements](PRD.md) define how to evaluate it.

**macAssay helps people make their Macs more secure, responsive and reliable while preserving the work they depend on.**

Our goal is a personalized assessment that connects diagnostics, prevention, AI-first reporting and user-approved remediation. A profile describes the user's work, the services they rely on and the tradeoffs they accept. The same observation can lead to different advice on a travel laptop and a Mac hosting a service.

A compliance review measures a Mac against a chosen set of requirements. We judge success by whether people can identify a problem, choose a practical response and verify the result. The [roadmap](ROADMAP.md) separates the current read-only audit from planned capabilities.

## The promise

A person should be able to answer four questions after a review.

- What is affecting my Mac today, and how sure are we?
- What trouble can I prevent while I still have options?
- Which settings give me the strongest protection that fits how I use this Mac?
- What can I safely change, what might I lose, and how will I know it worked?

Success means the Mac serves its owner better. Keeping a necessary service, investigating a symptom or leaving a working setting alone can each be the right outcome.

## Who comes first

Start with Mac owners, operators and security experts comfortable in Terminal. Keep results understandable to the people whose Macs they assess. The [design](../dev/features/product-design.md#first-audience) shows an example.

| Person | What macAssay owes them |
| --- | --- |
| Someone who wants help with a slow or unreliable Mac | A short explanation of what matters, a safe first step and a way to check the result. |
| Someone who knows their system well | Inspectable evidence, precise settings, repeatable assessments and control over every exception. |
| Someone responsible for several Macs, including a client's | Reusable preferences, clear limits on what each audit could see and separate decisions for each Mac. |

Expertise and desired protection are independent. A first-time user can want strict security. An expert can reasonably prioritize continuity of remote access.

## Principles

1. **Start with the person's work.** Ask what must keep working and what the user wants to improve. Make the cost of stronger protection visible.
2. **Show the evidence.** Distinguish observations, possible explanations and confirmed causes. Name missing information and explain how to obtain it safely.
3. **Prevent problems early.** Help people recognize deteriorating conditions while they can still recover. Reserve claims about trends for comparable observations over time.
4. **Keep independent judgment.** Learn from Apple, researchers, practitioners, security standards and our own investigations. macAssay owns its checks, severity judgments, recommendations and presets.
5. **Protect privacy.** Keep analysis local by default. Collect the minimum useful evidence and show what an export reveals before it leaves the user's control.
6. **Keep decisions with the user.** A preference describes a goal. Only the user's informed selection of a specific change on this Mac permits that change.
7. **Prove the outcome.** Favor reversible actions. Explain recovery before a change and check the result afterward. Show remaining uncertainty.
8. **Design the primary report for AI-assisted remediation.** Give the user's chosen agent the evidence, goals and limits it needs to help them select and verify fixes. Deliver a separate advisory instruction file alongside the first report. Users choose which changes to pursue. Offer an optional plain-language report from the same assessment. Preserve manual review without a model.
9. **Design for the long term and build in stages.** Start with the simplest solution that meets a real user need. Add complexity or dependencies only when they deliver a clear benefit to users.
10. **Minimize impact on the Mac.** Prefer agentless operation. Limit temporary work, network traffic and resource use. Reserve lasting configuration changes for actions the user explicitly approves.

## How we choose a check

A check is a test macAssay runs. A finding is a judged result with a severity. A measurement can be useful even when it warrants no finding.

Before adopting a check or recommending a setting, answer these questions.

- What failure, harm or missed opportunity could the person recognize?
- What reliable evidence can we obtain on their Mac? What else could explain it?
- Whose circumstances change the advice? What would the change cost in functionality, privacy, speed, battery life or convenience?
- Is there a safer alternative? Can the person verify the benefit and recover from a mistake?

Use a standard to discover a candidate. Require a practical benefit to include it. Apply the same test to an idea no standard covers.

For example, a remote administrator may depend on Remote Login. The useful question is who needs access and how to preserve it safely. Rewarding a disabled service would miss the user's goal.

## Boundaries

The audit stays read-only. The [audit invariants](../dev/SKELETON.md) govern what it may do. Any future ability to change settings needs a separate permission boundary.

macAssay assumes an uncompromised Mac. It offers preventive assessment and guidance. It makes no promise of continuous protection, compliance certification or guaranteed performance gains.

A passing score, a longer checklist and a larger number of changes are poor measures of success. Judge the product by decisions people understand and outcomes they can verify.
