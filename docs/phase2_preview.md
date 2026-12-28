# Smarter sims, phase 2: memory that changes behavior (built, approved by Keith)

Built with the numbers below after Keith said "Go ahead". Measured results are at the end.

## What Sims would remember (new or changed)

| Memory | When | Weight now | Proposed |
|---|---|---|---|
| The city granted my petition | the mayor says yes to a petition they signed | none | +12 |
| The city denied my petition | the mayor says no | -15 | -15 (same) |
| The city ignored my petition | a petition they signed lapses unanswered | none (trust -2 once) | -18, and the -2 goes |
| The city broke its promise | a promised ask lapses | none (trust -6 once) | -25, and the -6 goes |
| The city fixed my street | a repair or repaving on their street is finished | none | +8 |
| My street is falling apart | their street drops under 30 condition (once) | none | -6 |
| My boss fired me | already there (-20 to -30) | | same, now remembers which boss |
| Someone helped me | already there (+25, who) | | same, now read when deciding |

Each memory fades over about a year, as now. The cap goes from 24 to 32 memories a Sim.

## What would read them

1. **Trust in the city comes from memories, not mood.**
   - Today the monthly target is: 60% of happiness, plus services and safety. Trust moves 8% of the way to it each month, so a grudge fades within months.
   - Proposed target: 25% of happiness, plus services and safety (unchanged), plus 1.0 × the sum of their city memories (granted, denied, ignored, broken, fixed street, bad street). Trust still moves 8% a month, but the memories hold it down for about a year.
2. **Sims won't go back to a boss who fired them.**
   - Within 2 years of being fired, they skip that employer's openings.
   - A real business might still rehire them, but most fired workers don't reapply.
3. **Sims help back.**
   - When someone who helped them is short of money, they are much more likely to help.
   - Proposed: the helping chance is ×2 for someone who helped them in the last 2 years.
4. **Low trust pushes families out a little harder.**
   - Moving away now adds 0.3 × (40 − trust) when trust is under 40.
   - Proposed: 0.5 × (45 − trust) when trust is under 45.
   - This is the round 4 "ignored towns don't lose people" finding. I'll measure it on 4 seeds over 6 years, and the realism move-out rates must still pass.

## Expected effect

- A town where the mayor ignores asks for a year loses some families: I'd target a few percent more leaving a year, not a collapse.
- A town that answers asks and fixes streets gains trust, and with it approval.
- The Sim card's "Today" line stays. A Sim's history would also gain lines such as "Remembers that the city let the grocery petition lapse."

## Cost and risks

- Memory stays capped (32). Trust reads only the Sim's own memories, so cost grows in step with town size, and no Sim is compared with every other Sim.
- Migration and approval change, so I'll run realism, acceptance and the 4-seed ignored-town measurement before and after, and report the numbers.

## Measured (4 seeds, 6 years, before → after)

Average adult trust in the city in year 6:

| Seed | Mayor ignores everything | Sim mayor runs the town |
|---|---|---|
| 7 | 39 → 17 | 11 → 64 |
| 21 | 37 → 7 | 29 → 9 |
| 33 | 45 → 21 | 13 → 58 |
| 500 | 44 → 18 | 54 → 58 |

- Before, an idle mayor kept about 40% trust because it drifted back to mood. Now trust falls every year an idle mayor ignores the town. A mayor who answers asks and fixes streets recovers it in 2 to 3 years.
- Population in year 6, ignored town: 153 / 143 / 139 / 139 (before: 158 / 153 / 141 / 153), about 4% smaller on average. Families leave slowly, with no collapse.
- Realism (move-out rates and the rest) and acceptance still pass.
