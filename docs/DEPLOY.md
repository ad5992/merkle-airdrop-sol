# Deployment checklist

1. Deploy the ERC-20 token and record its address.
2. Build the allocation list as `index, address, amount` rows.
3. Hash leaves with `keccak256(abi.encodePacked(index, account, amount))`.
4. Build the tree with sorted pair hashing and keep the proof file.
5. Pick `claimStart` and `claimEnd` as unix timestamps.
6. Deploy `MerkleAirdrop(token, admin, root, start, end)`.
7. Transfer the allocated token amount to the contract.
8. Confirm `remaining()` equals the allocation total.
9. Publish the root, the window and the proof file together.

Rotating the root later invalidates every unclaimed proof, so announce the change before it happens.
