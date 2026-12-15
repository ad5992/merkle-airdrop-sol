// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title Minimal ERC-20 surface used by the airdrop
interface IERC20 {
    function transfer(address to, uint256 amount) external returns (bool);
    function balanceOf(address account) external view returns (uint256);
}

/// @notice Sorted-pair Merkle helpers
library MerkleProof {
    /// @dev Hashes a leaf binding the index, recipient and amount
    function leafFor(uint256 index, address account, uint256 amount) internal pure returns (bytes32) {
        return keccak256(abi.encodePacked(index, account, amount));
    }

    /// @dev Walks a proof and compares the result against the stored root
    function verify(bytes32[] memory proof, bytes32 root, bytes32 leaf) internal pure returns (bool) {
        bytes32 computed = leaf;
        for (uint256 i = 0; i < proof.length; i++) {
            bytes32 node = proof[i];
            if (computed <= node) {
                computed = keccak256(abi.encodePacked(computed, node));
            } else {
                computed = keccak256(abi.encodePacked(node, computed));
            }
        }
        return computed == root;
    }
}

/// @title MerkleAirdrop
/// @notice Distributes an ERC-20 allocation once per Merkle leaf
/// @dev Single-file deployment target for solc 0.8.20 and newer
contract MerkleAirdrop {
    /// @notice Token distributed by this airdrop
    IERC20 public immutable token;

    /// @notice Account allowed to rotate roots, windows and sweep funds
    address public immutable admin;

    /// @notice Current Merkle root over (index, account, amount) leaves
    bytes32 public merkleRoot;

    /// @notice Unix timestamp when claiming opens
    uint64 public claimStart;

    /// @notice Unix timestamp when claiming closes
    uint64 public claimEnd;

    /// @notice When true, claims are rejected but admin actions still work
    bool public paused;

    /// @notice Total tokens claimed so far
    uint256 public totalClaimed;

    mapping(uint256 => bool) private _claimed;

    /// @notice Emitted when a recipient claims an allocation
    event Claimed(uint256 indexed index, address indexed account, uint256 amount);

    /// @notice Emitted when the admin rotates the Merkle root
    event RootUpdated(bytes32 indexed oldRoot, bytes32 indexed newRoot);

    /// @notice Emitted when the claim window changes
    event ClaimWindowUpdated(uint64 start, uint64 end);

    /// @notice Emitted when the pause flag flips
    event PausedChanged(bool paused);

    /// @notice Emitted when unclaimed tokens leave the contract
    event Swept(address indexed to, uint256 amount);

    error ZeroAddress();
    error ZeroAmount();
    error InvalidWindow();
    error InvalidRoot();
    error NotAdmin();
    error ContractPaused();
    error ClaimNotStarted();
    error ClaimWindowClosed();
    error ClaimWindowOpen();
    error AlreadyClaimed();
    error InvalidProof();
    error LengthMismatch();
    error RootUnchanged();
    error TransferFailed();
    error NothingToSweep();

    modifier onlyAdmin() {
        if (msg.sender != admin) revert NotAdmin();
        _;
    }

    modifier whenNotPaused() {
        if (paused) revert ContractPaused();
        _;
    }

    /// @notice Sets the token, admin, root and claim window
    constructor(address token_, address admin_, bytes32 root_, uint64 start_, uint64 end_) {
        if (token_ == address(0) || admin_ == address(0)) revert ZeroAddress();
        if (root_ == bytes32(0)) revert InvalidRoot();
        if (start_ >= end_) revert InvalidWindow();
        token = IERC20(token_);
        admin = admin_;
        merkleRoot = root_;
        claimStart = start_;
        claimEnd = end_;
        emit RootUpdated(bytes32(0), root_);
        emit ClaimWindowUpdated(start_, end_);
    }

    /// @notice Claims one allocation for the caller
    function claim(uint256 index, uint256 amount, bytes32[] calldata proof) external whenNotPaused {
        _claim(index, amount, proof);
    }

    /// @notice Claims several allocations for the caller in one transaction
    function claimMany(
        uint256[] calldata indexes,
        uint256[] calldata amounts,
        bytes32[][] calldata proofs
    ) external whenNotPaused {
        if (indexes.length != amounts.length || indexes.length != proofs.length) revert LengthMismatch();
        for (uint256 i = 0; i < indexes.length; i++) {
            _claim(indexes[i], amounts[i], proofs[i]);
        }
    }

    /// @notice Rotates the Merkle root, invalidating unclaimed proofs
    function setMerkleRoot(bytes32 newRoot) external onlyAdmin {
        if (newRoot == bytes32(0)) revert InvalidRoot();
        if (newRoot == merkleRoot) revert RootUnchanged();
        bytes32 oldRoot = merkleRoot;
        merkleRoot = newRoot;
        emit RootUpdated(oldRoot, newRoot);
    }

    /// @notice Replaces the claim window
    function setClaimWindow(uint64 start_, uint64 end_) external onlyAdmin {
        if (start_ >= end_) revert InvalidWindow();
        claimStart = start_;
        claimEnd = end_;
        emit ClaimWindowUpdated(start_, end_);
    }

    /// @notice Flips the pause switch
    function setPaused(bool value) external onlyAdmin {
        paused = value;
        emit PausedChanged(value);
    }

    /// @notice Moves leftover tokens out after the claim window closes
    function sweep(address to) external onlyAdmin returns (uint256 amount) {
        if (to == address(0)) revert ZeroAddress();
        if (block.timestamp <= claimEnd) revert ClaimWindowOpen();
        amount = token.balanceOf(address(this));
        if (amount == 0) revert NothingToSweep();
        if (!token.transfer(to, amount)) revert TransferFailed();
        emit Swept(to, amount);
    }

    /// @notice Returns whether an index has been consumed
    function isClaimed(uint256 index) external view returns (bool) {
        return _claimed[index];
    }

    /// @notice Dry-runs proof verification for an account
    function verifyClaim(
        uint256 index,
        address account,
        uint256 amount,
        bytes32[] memory proof
    ) public view returns (bool) {
        return MerkleProof.verify(proof, merkleRoot, MerkleProof.leafFor(index, account, amount));
    }

    /// @notice Token balance still held for claims
    function remaining() external view returns (uint256) {
        return token.balanceOf(address(this));
    }

    /// @notice Whether claims are open right now
    function claimableNow() external view returns (bool) {
        return !paused && block.timestamp >= claimStart && block.timestamp <= claimEnd;
    }

    function _claim(uint256 index, uint256 amount, bytes32[] calldata proof) private {
        if (_claimed[index]) revert AlreadyClaimed();
        if (amount == 0) revert ZeroAmount();
        if (block.timestamp < claimStart) revert ClaimNotStarted();
        if (block.timestamp > claimEnd) revert ClaimWindowClosed();
        if (!verifyClaim(index, msg.sender, amount, proof)) revert InvalidProof();
        _claimed[index] = true;
        totalClaimed += amount;
        emit Claimed(index, msg.sender, amount);
        if (!token.transfer(msg.sender, amount)) revert TransferFailed();
    }
}
