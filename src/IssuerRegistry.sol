// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

/// @title IssuerRegistry
/// @notice Maintains the set of institutional addresses authorized to issue credentials.
///         Governed by the contract owner (deployer / university consortium admin).
contract IssuerRegistry is Ownable {
    mapping(address => bool) private _isIssuer;

    event IssuerAdded(address indexed issuer);
    event IssuerRemoved(address indexed issuer);

    error ZeroAddress();
    error AlreadyIssuer(address issuer);
    error NotIssuer(address issuer);

    constructor(address initialOwner) Ownable(initialOwner) {}

    function addIssuer(address issuer) external onlyOwner {
        if (issuer == address(0)) revert ZeroAddress();
        if (_isIssuer[issuer]) revert AlreadyIssuer(issuer);
        _isIssuer[issuer] = true;
        emit IssuerAdded(issuer);
    }

    function removeIssuer(address issuer) external onlyOwner {
        if (!_isIssuer[issuer]) revert NotIssuer(issuer);
        _isIssuer[issuer] = false;
        emit IssuerRemoved(issuer);
    }

    function isIssuer(address account) external view returns (bool) {
        return _isIssuer[account];
    }
}
