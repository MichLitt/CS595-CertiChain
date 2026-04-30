// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {IssuerRegistry} from "./IssuerRegistry.sol";

/// @title CertiChain
/// @notice Core credential lifecycle contract: issuance, revocation, per-verifier access,
///         and public verification of academic credentials anchored by off-chain document hashes.
contract CertiChain {
    struct Credential {
        bytes32 docHash;       // keccak256 of the off-chain credential document
        address issuer;        // institutional address that issued this credential
        address holder;        // graduate address
        uint64 issuedAt;       // block timestamp at issuance
        string degreeType;     // e.g., "BSc", "MSc", "PhD"
        string field;          // e.g., "Computer Science"
        bool revoked;
    }

    IssuerRegistry public immutable registry;

    /// @dev credentialId => Credential
    mapping(bytes32 => Credential) private _credentials;

    /// @dev credentialId => verifier => access granted by holder
    mapping(bytes32 => mapping(address => bool)) private _access;

    /// @dev issuer => monotonically increasing nonce used in ID derivation
    mapping(address => uint256) private _issuerNonce;

    event CredentialIssued(
        bytes32 indexed credentialId,
        address indexed issuer,
        address indexed holder,
        bytes32 docHash
    );
    event CredentialRevoked(bytes32 indexed credentialId, address indexed issuer);
    event AccessGranted(bytes32 indexed credentialId, address indexed verifier);
    event AccessRevoked(bytes32 indexed credentialId, address indexed verifier);

    error UnauthorizedIssuer(address caller);
    error UnauthorizedHolder(address caller);
    error UnauthorizedVerifier(address caller);
    error CredentialNotFound(bytes32 credentialId);
    error AlreadyRevoked(bytes32 credentialId);
    error ZeroAddress();
    error ZeroHash();

    modifier onlyIssuer() {
        if (!registry.isIssuer(msg.sender)) revert UnauthorizedIssuer(msg.sender);
        _;
    }

    modifier onlyHolder(bytes32 credentialId) {
        if (_credentials[credentialId].issuedAt == 0) revert CredentialNotFound(credentialId);
        if (_credentials[credentialId].holder != msg.sender) revert UnauthorizedHolder(msg.sender);
        _;
    }

    constructor(address registryAddress) {
        if (registryAddress == address(0)) revert ZeroAddress();
        registry = IssuerRegistry(registryAddress);
    }

    /// @notice Issue a new credential. Returns the deterministic credential ID.
    function issueCredential(
        address holder,
        bytes32 docHash,
        string calldata degreeType,
        string calldata field
    ) external onlyIssuer returns (bytes32 credentialId) {
        if (holder == address(0)) revert ZeroAddress();
        if (docHash == bytes32(0)) revert ZeroHash();

        uint256 nonce = _issuerNonce[msg.sender]++;
        credentialId = keccak256(abi.encode(msg.sender, holder, docHash, nonce));

        _credentials[credentialId] = Credential({
            docHash: docHash,
            issuer: msg.sender,
            holder: holder,
            issuedAt: uint64(block.timestamp),
            degreeType: degreeType,
            field: field,
            revoked: false
        });

        emit CredentialIssued(credentialId, msg.sender, holder, docHash);
    }

    /// @notice Revoke an existing credential. Only the original issuer may call.
    function revokeCredential(bytes32 credentialId) external {
        Credential storage c = _credentials[credentialId];
        if (c.issuedAt == 0) revert CredentialNotFound(credentialId);
        if (c.issuer != msg.sender) revert UnauthorizedIssuer(msg.sender);
        if (c.revoked) revert AlreadyRevoked(credentialId);
        c.revoked = true;
        emit CredentialRevoked(credentialId, msg.sender);
    }

    /// @notice Holder grants a verifier the right to read full credential details.
    function grantAccess(bytes32 credentialId, address verifier) external onlyHolder(credentialId) {
        if (verifier == address(0)) revert ZeroAddress();
        _access[credentialId][verifier] = true;
        emit AccessGranted(credentialId, verifier);
    }

    /// @notice Holder revokes a previously-granted verifier access.
    function revokeAccess(bytes32 credentialId, address verifier) external onlyHolder(credentialId) {
        _access[credentialId][verifier] = false;
        emit AccessRevoked(credentialId, verifier);
    }

    /// @notice Public lightweight verification: returns (exists, revoked, docHash).
    function verifyCredential(bytes32 credentialId)
        external
        view
        returns (bool exists, bool revoked, bytes32 docHash)
    {
        Credential storage c = _credentials[credentialId];
        exists = c.issuedAt != 0;
        revoked = c.revoked;
        docHash = c.docHash;
    }

    /// @notice Gated full record. Caller must be issuer, holder, or granted verifier.
    function getCredential(bytes32 credentialId) external view returns (Credential memory) {
        Credential storage c = _credentials[credentialId];
        if (c.issuedAt == 0) revert CredentialNotFound(credentialId);
        if (
            msg.sender != c.issuer &&
            msg.sender != c.holder &&
            !_access[credentialId][msg.sender]
        ) {
            revert UnauthorizedVerifier(msg.sender);
        }
        return c;
    }

    function hasAccess(bytes32 credentialId, address verifier) external view returns (bool) {
        return _access[credentialId][verifier];
    }
}
