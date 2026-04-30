# CertiChain — Implementation Plan

> Detailed engineering plan for the CS595 CertiChain project. This document is
> the operational companion to `CS595_CertiChain_Proposal.pdf` and focuses on
> **how** each piece will be built, tested, and delivered.

## 1. Project Overview

CertiChain is a decentralized academic credential verification system deployed
as Solidity smart contracts on Ethereum Sepolia. It supports the full credential
lifecycle — issuance, storage, verification, revocation, and privacy-preserving
access control — across three roles: **Issuer** (university), **Holder**
(graduate), and **Verifier** (employer). Credential documents remain off-chain;
their `keccak256` hashes and minimal metadata are anchored on-chain. The system
is developed with Foundry, analyzed with Slither, and demonstrated through a
minimal `ethers.js` + MetaMask web UI. See the proposal for background, ethics,
and comparative context.

Current implementation status: Phases 1 and 2 are complete for the local demo.
The contract implementation compiles, the Foundry suite covers the core
positive, negative, edge, and fuzz cases with full coverage on `src/`, frontend
ABIs are generated, and the Anvil Issuer → Holder → Verifier demo has been
validated locally. Remaining work is Sepolia deployment, Etherscan verification,
final screenshots/video, and final write-up.

## 2. Repository Layout

```
CertiChain/
├── src/                      Solidity contracts
│   ├── IssuerRegistry.sol    Ownable whitelist of authorized issuers
│   └── CertiChain.sol        Credential lifecycle contract
├── test/                     Foundry tests (.t.sol)
├── script/                   Deployment scripts (.s.sol)
├── frontend/                 HTML + ethers.js v6 + MetaMask demo
│   ├── index.html            Three-tab UI (Issuer/Holder/Verifier)
│   ├── app.js                ethers.js integration
│   ├── config.js             Deployed contract addresses
│   └── abi/                  ABIs extracted from forge build output
├── tools/                    Python CLIs (uv-managed)
│   ├── hash_document.py      SHA-256 + keccak256 of a file
│   ├── run_slither.py        Wrapper around Slither, emits markdown
│   └── gas_report.py         Parses `forge test --gas-report` + USD estimate
├── tests_py/                 pytest suite for Python tools
├── storage/                  Off-chain credential documents (gitignored)
├── reports/                  slither.md, gas.md (gitignored)
├── docs/                     Proposal PDF + this file
├── lib/                      Foundry dependencies (git submodule, gitignored)
├── foundry.toml              Foundry config
├── remappings.txt            @openzeppelin/contracts/ → lib/...
├── pyproject.toml            uv project, Python 3.12
└── README.md                 Quickstart
```

## 3. Tech Stack & Versions

| Layer | Tool | Version |
| --- | --- | --- |
| Contracts | Solidity | 0.8.24 |
| Contract toolchain | Foundry (`forge`, `cast`, `anvil`) | latest stable |
| Standard library | OpenZeppelin Contracts | ^5.0 |
| Test framework | forge-std | latest |
| Static analysis | Slither | ≥0.10.4 |
| Frontend | ethers.js | v6.13.x (CDN) |
| Wallet | MetaMask | browser extension |
| Scripting | Python | 3.12 (via uv) |
| Python deps | `eth-utils`, `click`, `slither-analyzer`, `pytest`, `ruff` | see `pyproject.toml` |
| Network | Ethereum Sepolia | chain ID 11155111 |

## 4. Development Phases

### Phase 1 — Requirements & Architecture (Week 1)
- **Owner:** Contracts A
- **Tasks:** finalize `Credential` data model, role hierarchy, credential ID
  derivation (`keccak256(abi.encode(issuer, holder, docHash, nonce))`).
- **DoD:** data model diagram in `docs/`, contract interfaces frozen.

### Phase 2 — Contract Development & Testing (Weeks 2–4)
- **Owner:** Contracts A + B, Testing.
- **Tasks:** implement `IssuerRegistry` and `CertiChain`, write Foundry test
  suite (positive/negative/edge + fuzz), achieve ≥95% branch coverage.
- **DoD:** `forge test -vv` green; `forge coverage` ≥95%.

### Phase 3 — Deployment & Demo (Week 5)
- **Owner:** Frontend & Deployment.
- **Tasks:** write `Deploy.s.sol`, deploy to Sepolia, verify on Etherscan,
  generate ABIs, wire up `frontend/`, run the 3-graduate demo scenario.
- **DoD:** verified contracts on Sepolia Etherscan; end-to-end demo video.

### Phase 4 — Analysis & Evaluation (Week 6)
- **Owner:** Testing & Security, Report & Evaluation.
- **Tasks:** run Slither, triage findings; measure gas per function with USD
  estimates; write Blockcerts/EBSI comparison; produce final report + slides.
- **DoD:** `reports/slither.md`, `reports/gas.md`, final PDF report,
  presentation deck, all committed.

## 5. Smart Contract Specification

### 5.1 `IssuerRegistry`
- Inherits `Ownable(initialOwner)` from OpenZeppelin v5.
- **State:** `mapping(address => bool) private _isIssuer`.
- **Functions:**
  - `addIssuer(address)` — `onlyOwner`, reverts `ZeroAddress` / `AlreadyIssuer`.
  - `removeIssuer(address)` — `onlyOwner`, reverts `NotIssuer`.
  - `isIssuer(address) view returns (bool)`.
- **Events:** `IssuerAdded(address indexed)`, `IssuerRemoved(address indexed)`.

### 5.2 `CertiChain`
- Immutable reference to `IssuerRegistry`.
- **Struct:**
  ```solidity
  struct Credential {
      bytes32 docHash;
      address issuer;
      address holder;
      uint64  issuedAt;
      string  degreeType;
      string  field;
      bool    revoked;
  }
  ```
- **State:**
  - `mapping(bytes32 => Credential) _credentials`
  - `mapping(bytes32 => mapping(address => bool)) _access`
  - `mapping(address => uint256) _issuerNonce`
- **Functions:**
  - `issueCredential(holder, docHash, degreeType, field) → bytes32` — `onlyIssuer`.
  - `revokeCredential(credentialId)` — only original issuer.
  - `grantAccess(credentialId, verifier)` — `onlyHolder`.
  - `revokeAccess(credentialId, verifier)` — `onlyHolder`.
  - `verifyCredential(credentialId) view → (exists, revoked, docHash)` — public.
  - `getCredential(credentialId) view → Credential` — gated to
    issuer/holder/granted verifier.
  - `hasAccess(credentialId, verifier) view → bool`.
- **Events:** `CredentialIssued`, `CredentialRevoked`, `AccessGranted`,
  `AccessRevoked`.
- **Credential ID:** `keccak256(abi.encode(msg.sender, holder, docHash, nonce))`
  with a per-issuer nonce to disambiguate identical `(issuer, holder, docHash)`
  triples.

## 6. Testing Strategy

Target: **≥95% branch coverage** via `forge coverage`.

### IssuerRegistry
1. `test_AddIssuer_Success`
2. `test_RemoveIssuer_Success`
3. `test_RevertWhen_NonOwnerAddsIssuer`
4. `test_RevertWhen_AddingZeroAddress`
5. `test_RevertWhen_AddingExistingIssuer`
6. `test_RevertWhen_RemovingUnknownIssuer`
7. Fuzz: `testFuzz_AddIssuer_RandomAddress`
8. Ownership transfer round-trip.

### CertiChain
1. `test_IssueCredential_Success`
2. `test_RevokeCredential_Success`
3. `test_GrantAccess_AllowsVerifierRead`
4. `test_RevokeAccess_BlocksVerifier`
5. `test_RevertWhen_UnauthorizedIssue`
6. `test_RevertWhen_NonIssuerRevokes`
7. `test_RevertWhen_DoubleRevocation`
8. `test_RevertWhen_NonHolderGrantsAccess`
9. `test_IssuingSameDocTwice_YieldsDistinctIds` (nonce edge case)
10. Behavior when issuer is removed from the registry post-issuance.
11. Fuzz: `testFuzz_IssueAndVerify(holder, docHash)`.

Run with `forge test -vv` locally and `forge test -vvv` in CI. Use
`forge coverage --report lcov` for coverage artifacts.

## 7. Deployment Runbook

### 7.1 Local Anvil Demo

The local demo is the first complete end-to-end target. It avoids Sepolia RPC
and faucet friction while preserving the same contract and frontend workflow.

1. Start Anvil:
   ```bash
   anvil --host 127.0.0.1 --port 8545
   ```
2. Deploy:
   ```bash
   PRIVATE_KEY=<ANVIL_DEPLOYER_PRIVATE_KEY> \
     forge script script/Deploy.s.sol --rpc-url http://127.0.0.1:8545 --broadcast
   ```
3. Authorize the demo issuer:
   ```bash
   cast call <REGISTRY> 'isIssuer(address)(bool)' <ISSUER> --rpc-url http://127.0.0.1:8545
   cast send <REGISTRY> 'addIssuer(address)' <ISSUER> \
     --private-key <ANVIL_DEPLOYER_PRIVATE_KEY> \
     --rpc-url http://127.0.0.1:8545
   cast call <REGISTRY> 'isIssuer(address)(bool)' <ISSUER> --rpc-url http://127.0.0.1:8545
   ```
4. Configure `frontend/config.js` with `chainId: 31337` plus the deployed
   `IssuerRegistry` and `CertiChain` addresses.
5. Serve the frontend over HTTP:
   ```bash
   python3 -m http.server 8000 --directory frontend
   ```
6. In MetaMask, add `http://127.0.0.1:8545` with chain ID `31337`, then import
   Anvil accounts for local-only roles: account 0 deployer, account 1 issuer,
   accounts 2-4 holders, account 5 verifier.
7. Demo sequence: issue 3 credentials, revoke 1, holder grants verifier access
   to 1 valid credential, then verify valid, revoked, no-full-record-access, and
   nonexistent cases.

Current local deployment values:

| Contract | Address |
| --- | --- |
| `IssuerRegistry` | `0x5FbDB2315678afecb367f032d93F642f64180aa3` |
| `CertiChain` | `0xe7f1725E7734CE288F8367e1Bb143E90bb3F0512` |

### 7.2 Sepolia Deployment

1. Populate `.env` (copy from `.env.example`):
   - `SEPOLIA_RPC_URL`, `PRIVATE_KEY`, `ETHERSCAN_API_KEY`.
2. Fund the deployer account from a [Sepolia faucet](https://sepoliafaucet.com).
3. Deploy:
   ```bash
   forge script script/Deploy.s.sol --rpc-url sepolia --broadcast --verify
   ```
4. Capture logged addresses for `frontend/config.js`.
5. Authorize at least one test "university" via
   `cast send <REGISTRY> 'addIssuer(address)' <BU_ADDR> --rpc-url sepolia ...`.
6. Export ABIs to the frontend:
   ```bash
   jq '.abi' out/IssuerRegistry.sol/IssuerRegistry.json > frontend/abi/IssuerRegistry.json
   jq '.abi' out/CertiChain.sol/CertiChain.json > frontend/abi/CertiChain.json
   ```

## 8. Frontend Workflow

`frontend/index.html` exposes three tabs:

- **Issuer** — call `issueCredential(holder, docHash, degreeType, field)` and
  `revokeCredential(credentialId)`.
- **Holder** — call `grantAccess` / `revokeAccess` for a given credential and
  verifier.
- **Verifier** — call `verifyCredential` (public, lightweight) and
  `getCredential` (requires granted access).

`app.js` dynamically imports `ethers` v6 from a CDN, loads ABIs from
`./abi/*.json`, connects via `window.ethereum`, and binds each button to the
corresponding contract call. All responses are rendered in-page as JSON.

## 9. Python Tooling

### `certichain-hash <PATH>`
Prints the file's SHA-256 and keccak256. The contract `docHash` uses
keccak256 because it matches Solidity's native hashing primitive; SHA-256 is
reported for traditional credential-verification comparison and the final
write-up.

### `certichain-slither [--target src]`
Runs `slither src/ --json reports/slither.json` and post-processes into
`reports/slither.md` grouped by severity.

### `certichain-gas [--gas-price 30] [--eth-usd 3000]`
Runs `forge test --gas-report`, parses the table, and emits `reports/gas.md`
with per-function USD estimates via `gas × gwei × 1e-9 × eth_usd`.

### Development commands
```bash
uv sync                 # install runtime + dev deps
uv run pytest           # run Python unit tests
uv run ruff check .     # lint
```

## 10. Security Analysis Plan

### Automated
- **Slither** — run on every PR via `uv run certichain-slither`.
  - Target: **zero High-severity** findings in the final version; all Medium
    findings documented with mitigations in the final report.
  - Current documented Medium: `issuedAt == 0` strict equality is an
    intentional sentinel for nonexistent credentials. Tests cover nonexistent
    behavior for public verification, gated reads, revocation, and holder-only
    access functions.

### Manual Review Checklist
- **Access control:** every state-changing function has the correct modifier
  (`onlyIssuer`, `onlyHolder`, `onlyOwner`).
- **Reentrancy:** no external calls with subsequent state writes
  (current design has none).
- **Front-running:** revocation transactions could race verification —
  document as a known limitation; suggest commit-reveal or batched revocation
  as future work.
- **`tx.origin`:** never used.
- **Integer overflow:** Solidity 0.8+ checked arithmetic; only `uint64
  issuedAt` needs attention (safe until year 2554).
- **Unchecked external sends:** contract does not hold ETH — N/A.
- **Storage layout:** verify struct packing (`docHash`, `issuer`, `holder`,
  `issuedAt`, `revoked` — strings are separate slots).
- **Event coverage:** every state change emits an event.
- **Issuer removal lifecycle:** removing an Issuer from `IssuerRegistry`
  prevents future issuance, but the original issuer may still revoke credentials
  it issued before removal.

## 11. Gas Analysis Plan

### Measured Functions
| Contract | Function | Expected Budget |
| --- | --- | --- |
| IssuerRegistry | `addIssuer` | < 50k |
| IssuerRegistry | `removeIssuer` | < 30k |
| CertiChain | `issueCredential` | **< 200k** (proposal target) |
| CertiChain | `revokeCredential` | < 40k |
| CertiChain | `grantAccess` / `revokeAccess` | < 50k |
| CertiChain | `verifyCredential` (view) | 0 |

### Method
`forge test --gas-report` → `gas_report.py` parses averages → USD at
representative price points (30 gwei × $3,000 ETH as default; also report at
10 gwei and 100 gwei).

### Formula
`usd = gas × gas_price_gwei × 1e-9 × eth_usd`

## 12. Comparative Evaluation Matrix

| Dimension | Blockcerts | EBSI Verifiable Credentials | CertiChain |
| --- | --- | --- | --- |
| Chain | Bitcoin (anchor) | Permissioned DLT | Ethereum (Sepolia → mainnet-capable) |
| Issuance model | Unidirectional, PDF-centric | W3C VC / DID | Smart contract, role-gated |
| Revocation | Not on-chain | Status list | On-chain `revokeCredential` event |
| Access control | None (public JSON) | DID-based | Holder-controlled per-verifier grant |
| Programmability | Minimal | Moderate (VC verifiers) | Full Solidity logic |
| Cost profile | ~1 BTC tx per anchor | Free (permissioned) | ~$0.50–$2 per issuance (mainnet) |
| Privacy posture | Public JSON blob | Selective disclosure w/ ZKP | Hash-only on-chain, no PII |

Populate cells with concrete numbers from Phase 4 measurement.

## 13. Team Roles & Milestones

| Week | Milestone | Owner |
| --- | --- | --- |
| 1 | Architecture + data model frozen | Contracts A |
| 2 | `IssuerRegistry` + tests merged | Contracts A / Testing |
| 3 | `CertiChain` core + tests merged | Contracts B / Testing |
| 4 | Coverage ≥95%, Slither clean | Testing & Security |
| 5 | Sepolia deploy + frontend demo | Frontend & Deployment |
| 6 | Gas + comparative analysis, final report | Report & Evaluation |

## 14. Risks & Mitigations

- **On-chain storage cost** — keep strings short, store only metadata; future
  work could push metadata into event logs and reconstruct off-chain.
- **Privacy on a public ledger** — hash-only anchoring; note linkability risk
  in the ethics section; suggest W3C DIDs / ZKP for production.
- **Solidity learning curve** — rely on OpenZeppelin `Ownable`; pair-program on
  first contract; CryptoZombies + Ethernaut for ramp-up.
- **Front-running of revocation** — documented limitation; note commit-reveal
  or mempool protections as future work.
- **Sepolia instability** — keep a local Anvil workflow for development; treat
  Sepolia as the demonstration target only.

## 15. References

Proposal references \[1\]–\[15\] apply. Additional engineering references:

- Foundry Book — https://book.getfoundry.sh/
- OpenZeppelin Contracts v5 — https://docs.openzeppelin.com/contracts/5.x/
- ethers.js v6 — https://docs.ethers.org/v6/
- Slither — https://github.com/crytic/slither
- Solidity 0.8.24 docs — https://docs.soliditylang.org/en/v0.8.24/
- OWASP Smart Contract Top 10 — https://owasp.org/www-project-smart-contract-top-10/
