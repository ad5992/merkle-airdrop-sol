# merkle-airdrop-sol

Merkle airdrop in a single Solidity file. Recipients claim ERC-20 tokens once by presenting `(index, amount, proof)` against an on-chain root. No imports, no framework, solc 0.8.20 or newer.

## Quick start

```bash
git clone https://github.com/ad5992/merkle-airdrop-sol.git
cd merkle-airdrop-sol
./scripts/compile.sh
```

Expected output:

```text
artifacts written to build
build/MerkleAirdrop.abi
build/MerkleAirdrop.bin
```

## How it works

- Leaves are `keccak256(abi.encodePacked(index, account, amount))`.
- Proofs use sorted pair hashing, so no off-chain ordering rules are needed.
- Each index can be claimed exactly once, tracked in a mapping.
- The admin sets the root and an inclusive start/end claim window.
- Tokens move on claim; a failed transfer reverts with `TransferFailed`.

## Contract API

| Member | Purpose |
| --- | --- |
| `claim(index, amount, proof)` | Claim one allocation |
| `claimMany(indexes, amounts, proofs)` | Claim several allocations at once |
| `isClaimed(index)` | Whether an index was consumed |
| `verifyClaim(index, account, amount, proof)` | Dry-run proof verification |
| `remaining()` | Token balance still held by the contract |
| `claimableNow()` | Whether the window is open and unpaused |
| `setMerkleRoot(root)` | Admin root rotation |
| `setClaimWindow(start, end)` | Admin window update |
| `setPaused(bool)` | Admin pause switch |
| `sweep(to)` | Recover leftovers after the window closes |

## Building and tests

`scripts/compile.sh` runs `solc --bin --abi` and writes artifacts to `build/`. There is no package manager and no test framework; CI compiles every `.sol` file standalone with solc.

## Allocation files

`scripts/leaves.py` validates an allocation file and prints the exact preimage fields for your keccak tooling:

```bash
python3 scripts/leaves.py allocations.json
```

```text
index,account,amount
0,0x1111111111111111111111111111111111111111,1000000000000000000
entries=1 total=1000000000000000000
leaf = keccak256(abi.encodePacked(index, account, amount))
```

## Limitations

- The token must be pre-funded; the contract never mints.
- Rotating the root invalidates unclaimed proofs from the previous root.
- Claim windows rely on block timestamps and remain admin-controlled.

## License

MIT. See `LICENSE`.
