# CertiChain Architecture

This document describes the architecture of CertiChain, a blockchain-based
academic credential verification demo for BU CAS CS595. It explains the system
components, smart contract model, role permissions, data flow, frontend
integration, local deployment topology, and security assumptions.

For the original project proposal, see
[CS595_CertiChain_Proposal.pdf](CS595_CertiChain_Proposal.pdf).

## System Overview

CertiChain verifies academic credentials through Ethereum smart contracts while
keeping credential documents off-chain. The blockchain stores only the document
hash, issuer address, holder address, limited metadata, revocation status, and
access-control state.

The system has three user roles:

- **Issuer**: an authorized institution, such as a university, that issues and
  revokes credentials.
- **Holder**: a graduate or credential owner who can grant or revoke verifier
  access to full credential details.
- **Verifier**: an employer or third party that checks whether a credential
  exists, whether it has been revoked, and, with holder permission, reads the
  full record.

The default public verification path is intentionally lightweight. Anyone can
query whether a credential exists, whether it is revoked, and which document
hash is anchored on-chain. Full records are gated to the issuer, holder, or a
verifier explicitly approved by the holder.

## High-Level Components

```text
Browser + MetaMask
        |
        | ethers.js v6
        v
frontend/index.html + frontend/app.js
        |
        | JSON-RPC
        v
Ethereum network
        |
        +-- IssuerRegistry.sol
        |
        +-- CertiChain.sol

Off-chain credential files
        |
        +-- hashed by certichain-hash
        |
        +-- keccak256 stored as CertiChain.docHash
```

### Smart Contracts

- [IssuerRegistry.sol](../src/IssuerRegistry.sol) stores the allowlist of
  authorized issuer accounts.
- [CertiChain.sol](../src/CertiChain.sol) stores credential lifecycle state:
  issuance, revocation, holder-managed verifier access, public verification,
  and gated full-record reads.

### Frontend

- [frontend/index.html](../frontend/index.html) provides a three-tab demo UI:
  Issuer, Holder, and Verifier.
- [frontend/app.js](../frontend/app.js) loads ethers.js from a CDN, connects to
  MetaMask, fetches ABI JSON files, and calls contract functions.
- [frontend/config.js](../frontend/config.js) selects the chain ID and contract
  addresses for the current deployment.
- [frontend/abi/](../frontend/abi/) contains ABI JSON extracted from Foundry
  build artifacts.

### Tooling

- [tools/hash_document.py](../tools/hash_document.py) prints SHA-256 and
  keccak256 for a credential document.
- [tools/run_slither.py](../tools/run_slither.py) wraps Slither and writes local
  security reports.
- [tools/gas_report.py](../tools/gas_report.py) parses Foundry gas reports and
  estimates USD cost.

## Repository Layout

```text
src/          Solidity contracts
test/         Foundry tests
script/       Deployment scripts
frontend/     HTML + ethers.js v6 + MetaMask demo UI
frontend/abi/ ABI JSON files generated from forge build artifacts
tools/        Python CLIs: hash, Slither report, gas report
tests_py/     pytest suite for Python tools
storage/      off-chain credential documents, gitignored except .gitkeep
reports/      generated analysis output, gitignored except .gitkeep
docs/         proposal PDF and architecture notes
```

## Technology Stack

| Layer | Tool |
| --- | --- |
| Contracts | Solidity `0.8.24` |
| Contract tooling | Foundry: `forge`, `cast`, `anvil` |
| Contract library | OpenZeppelin Contracts v5 |
| Tests | forge-std |
| Static analysis | Slither |
| Frontend | HTML, CSS, JavaScript, ethers.js v6 |
| Wallet | MetaMask |
| Python tooling | Python 3.12 via `uv` |
| Local chain | Anvil, chain ID `31337` |
| Optional public testnet | Sepolia, chain ID `11155111` |

## Smart Contract Architecture

### `IssuerRegistry`

`IssuerRegistry` is an `Ownable` allowlist contract. The owner is the deployer
provided to the constructor by [script/Deploy.s.sol](../script/Deploy.s.sol).

State:

```solidity
mapping(address => bool) private _isIssuer;
```

Public interface:

- `addIssuer(address issuer)` adds an authorized issuer. Only the owner can call
  it.
- `removeIssuer(address issuer)` removes an issuer from future issuance
  authority. Only the owner can call it.
- `isIssuer(address account)` returns whether an account is currently
  authorized.

Events:

- `IssuerAdded(address indexed issuer)`
- `IssuerRemoved(address indexed issuer)`

Design notes:

- Zero addresses are rejected.
- Duplicate issuers are rejected.
- Removing an issuer prevents future issuance, but credentials already issued
  by that address remain part of the historical record.

### `CertiChain`

`CertiChain` is the main credential lifecycle contract. It stores an immutable
reference to `IssuerRegistry` and checks issuer authorization during issuance.

Credential data model:

```solidity
struct Credential {
    bytes32 docHash;
    address issuer;
    address holder;
    uint64 issuedAt;
    string degreeType;
    string field;
    bool revoked;
}
```

State:

```solidity
mapping(bytes32 => Credential) private _credentials;
mapping(bytes32 => mapping(address => bool)) private _access;
mapping(address => uint256) private _issuerNonce;
```

Credential IDs are derived as:

```solidity
keccak256(abi.encode(msg.sender, holder, docHash, nonce))
```

The per-issuer nonce ensures that issuing the same document hash to the same
holder more than once still produces distinct credential IDs.

Public interface:

- `issueCredential(holder, docHash, degreeType, field)` creates a credential.
  The caller must be an authorized issuer.
- `revokeCredential(credentialId)` marks a credential as revoked. The caller
  must be the original issuer.
- `grantAccess(credentialId, verifier)` allows a verifier to read the full
  credential record. The caller must be the holder.
- `revokeAccess(credentialId, verifier)` removes verifier access. The caller
  must be the holder.
- `verifyCredential(credentialId)` returns public status:
  `(exists, revoked, docHash)`.
- `getCredential(credentialId)` returns the full record only to the issuer,
  holder, or a verifier approved by the holder.
- `hasAccess(credentialId, verifier)` returns whether verifier access is
  currently granted.

Events:

- `CredentialIssued(bytes32 indexed credentialId, address indexed issuer, address indexed holder, bytes32 docHash)`
- `CredentialRevoked(bytes32 indexed credentialId, address indexed issuer)`
- `AccessGranted(bytes32 indexed credentialId, address indexed verifier)`
- `AccessRevoked(bytes32 indexed credentialId, address indexed verifier)`

## Access Control Model

| Operation | Required caller |
| --- | --- |
| Add issuer | `IssuerRegistry` owner |
| Remove issuer | `IssuerRegistry` owner |
| Issue credential | Currently authorized issuer |
| Revoke credential | Original issuer of that credential |
| Grant verifier access | Credential holder |
| Revoke verifier access | Credential holder |
| Public verification | Anyone |
| Full record read | Issuer, holder, or holder-approved verifier |

The contract deliberately separates public verification from full-record reads.
This lets verifiers check basic credential validity without exposing all
metadata to every caller.

## Credential Lifecycle

### Issuance

1. An off-chain document is prepared by the issuer.
2. The document hash is generated with `certichain-hash` or an equivalent
   keccak256 workflow.
3. The issuer calls `issueCredential`.
4. `CertiChain` checks `IssuerRegistry.isIssuer(msg.sender)`.
5. A credential ID is derived from issuer, holder, document hash, and nonce.
6. The credential record is stored and `CredentialIssued` is emitted.

### Verification

Anyone can call `verifyCredential(credentialId)`.

The function returns:

- `exists`: whether the credential is known.
- `revoked`: whether it has been revoked.
- `docHash`: the on-chain keccak256 document hash.

This path does not reveal the full `degreeType` and `field` metadata beyond the
document hash and status.

### Holder-Managed Disclosure

1. The holder receives a credential ID from the issuer or the UI.
2. The holder calls `grantAccess(credentialId, verifier)`.
3. The verifier calls `getCredential(credentialId)`.
4. If access exists, the verifier receives the full record.
5. The holder can later call `revokeAccess`.

### Revocation

Only the original issuer can revoke a credential. Removing the issuer from the
registry blocks future issuance but does not remove the issuer's authority over
historical credentials it already issued.

## Frontend Architecture

The frontend is intentionally minimal and static. It can be served by any local
HTTP server and does not require a build step.

Runtime flow:

1. `index.html` loads `app.js` as an ES module.
2. `app.js` imports `CONFIG` from `config.js`.
3. `app.js` dynamically imports ethers.js from jsDelivr.
4. ABI JSON files are fetched from `frontend/abi/`.
5. The user connects MetaMask.
6. Contract instances are created with the connected signer.
7. Button handlers call the appropriate contract functions and render JSON
   results in the page.

The app must be served over HTTP. Opening it with `file://` prevents ABI JSON
fetches from working in most browsers.

## Deployment Topologies

### Local Anvil

The default development and demo topology uses:

- RPC URL: `http://127.0.0.1:8545`
- Chain ID: `31337`
- Deployer: Anvil account 0
- Issuer: Anvil account 1
- Holders: Anvil accounts 2-4
- Verifier: Anvil account 5

On a fresh Anvil chain, deterministic deployment commonly produces:

| Contract | Address |
| --- | --- |
| `IssuerRegistry` | `0x5FbDB2315678afecb367f032d93F642f64180aa3` |
| `CertiChain` | `0xe7f1725E7734CE288F8367e1Bb143E90bb3F0512` |

If a deployment produces different addresses, update
[frontend/config.js](../frontend/config.js).

### Sepolia

Sepolia uses the same contracts and frontend but requires:

- `SEPOLIA_RPC_URL`
- `PRIVATE_KEY` for a funded test wallet
- `ETHERSCAN_API_KEY` if contract verification is enabled
- `frontend/config.js` updated with chain ID `11155111` and Sepolia contract
  addresses

Secrets are stored in `.env`, which is gitignored.

## Off-Chain Storage And Hashing

Credential documents are not stored on-chain. They can be placed locally under
`storage/`, but that directory is gitignored except for `.gitkeep`.

The contract expects a `bytes32` keccak256 hash:

```bash
uv run certichain-hash path/to/credential.pdf
```

The helper prints both SHA-256 and keccak256. The keccak256 value is the one
used as `docHash`.

## Testing And Validation

The Solidity tests cover:

- issuer add/remove flows
- ownership transfer
- credential issuance
- duplicate document issuance with nonce-separated IDs
- revocation
- public verification
- holder-granted access
- access revocation
- nonexistent credential behavior
- issuer removal lifecycle
- fuzzed issuer and credential inputs

The expected validation commands are:

```bash
forge build
forge test -vv
forge coverage --no-match-coverage 'script/.*'
env UV_CACHE_DIR=.uv-cache uv run pytest
env UV_CACHE_DIR=.uv-cache uv run ruff check .
```

Current expected results:

- `forge test -vv`: 31 Solidity tests pass.
- `forge coverage --no-match-coverage 'script/.*'`: `src/` reaches 100% line,
  statement, branch, and function coverage.
- `pytest`: 2 Python tests pass.
- `ruff`: all checks pass.

## Security And Privacy Considerations

- The project is an academic prototype and has not been audited.
- No ETH is held by either contract.
- No external calls are made after state writes, so the current design has no
  reentrancy-sensitive transfer flow.
- `tx.origin` is not used.
- Solidity `0.8.24` provides checked arithmetic.
- `issuedAt == 0` is used as the intentional nonexistent-credential sentinel.
  Tests cover nonexistent behavior for public verification, gated reads,
  revocation, and holder-only access functions.
- Revocation transactions can race with off-chain verification timing. A
  production system could add stronger timestamping, checkpointing, or
  revocation-status caching rules.
- On-chain records are public. CertiChain stores hashes and limited metadata,
  but address linkability remains a privacy consideration.
- Anvil private keys are public development keys and must never be used on
  public networks.

## Gas And Analysis Outputs

Generated Slither and gas reports are written under `reports/`. The directory is
gitignored except for `.gitkeep`, so reports can be regenerated locally without
changing version-controlled files.

Useful commands:

```bash
uv run certichain-slither
uv run certichain-gas --gas-price 30 --eth-usd 3000
```

The gas report estimates USD cost with:

```text
usd = gas * gas_price_gwei * 1e-9 * eth_usd
```

## Comparative Context

CertiChain is positioned between public anchoring systems such as Blockcerts and
more comprehensive verifiable credential ecosystems such as EBSI:

| Dimension | Blockcerts | EBSI Verifiable Credentials | CertiChain |
| --- | --- | --- | --- |
| Chain model | Bitcoin anchoring | Permissioned DLT | Ethereum smart contracts |
| Issuance model | Mostly document-centric | W3C VC / DID | Contract-governed issuer allowlist |
| Revocation | Off-chain or registry-based | Status list model | On-chain revocation state |
| Access control | Limited | DID / VC disclosure patterns | Holder-controlled verifier grant |
| Programmability | Minimal | Moderate | Full Solidity lifecycle logic |
| Privacy posture | Public artifacts may link identity | Selective disclosure possible | Hash-only documents, limited metadata |

## References

- Foundry Book: https://book.getfoundry.sh/
- OpenZeppelin Contracts: https://docs.openzeppelin.com/contracts/5.x/
- ethers.js v6: https://docs.ethers.org/v6/
- Slither: https://github.com/crytic/slither
- Solidity 0.8.24: https://docs.soliditylang.org/en/v0.8.24/
