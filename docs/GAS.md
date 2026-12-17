# Gas notes

Indicative numbers on solc 0.8.20 with the optimizer at 200 runs.

| Operation | Approx gas |
| --- | --- |
| First claim, empty proof | 51k |
| First claim, 10-node proof | 78k |
| Repeated claim attempt | 24k (revert) |
| claimMany, 5 leaves | 260k |

Storage dominates: one cold `_claimed` slot write plus the token transfer. Each proof node adds roughly 2.4k.

Keep `claimMany` batches at or below ten entries so block gas limits stay comfortable on all target chains.
