# CertiChain

Blockchain-based academic credential verification on Ethereum (Sepolia).
Course project for BU CAS CS595 — *Blockchains and their Applications*, Spring 2026.

See [`docs/CS595_CertiChain_Proposal.pdf`](docs/CS595_CertiChain_Proposal.pdf) for the full proposal
and [`docs/PLAN.md`](docs/PLAN.md) for the detailed implementation plan.

## Architecture

- **`IssuerRegistry.sol`** — `Ownable`, maintains the whitelist of authorized institutional addresses.
- **`CertiChain.sol`** — credential lifecycle: issue, revoke, holder-controlled per-verifier access, public verification.
- Credential documents live in `storage/` off-chain; only their `keccak256` hash plus metadata go on-chain.
  The helper CLI also prints SHA-256 for report/comparison purposes, but the contract `docHash` is `keccak256`.

## Prerequisites

- [uv](https://github.com/astral-sh/uv) ≥ 0.4 (Python 3.12 project manager)
- [Foundry](https://book.getfoundry.sh/) (`curl -L https://foundry.paradigm.xyz | bash && foundryup`)
- A MetaMask wallet and a Sepolia RPC endpoint (Infura / Alchemy / public)

## Quickstart

```bash
# 1. Install Python tooling (Slither, hashing CLI, etc.)
uv sync

# 2. Install Solidity dependencies
forge install OpenZeppelin/openzeppelin-contracts foundry-rs/forge-std --no-git --shallow

# 3. Build and test
forge build
forge test -vv

# 4. Static analysis + gas report
uv run certichain-slither
uv run certichain-gas --gas-price 30 --eth-usd 3000

# 5. Hash a credential document
uv run certichain-hash docs/CS595_CertiChain_Proposal.pdf

# 6. Deploy to Sepolia (after populating .env)
cp .env.example .env
forge script script/Deploy.s.sol --rpc-url sepolia --broadcast --verify

# 7. Copy ABIs to frontend and open the demo
jq '.abi' out/IssuerRegistry.sol/IssuerRegistry.json > frontend/abi/IssuerRegistry.json
jq '.abi' out/CertiChain.sol/CertiChain.json > frontend/abi/CertiChain.json
# Fill frontend/config.js with deployed addresses, then serve frontend/ over HTTP.
python3 -m http.server 8000 --directory frontend
```

## Local Demo Runbook

Use this flow for the complete local Issuer → Holder → Verifier demo. The
addresses in `frontend/config.js` currently point at a fresh Anvil deployment
with `IssuerRegistry = 0x5FbDB2315678afecb367f032d93F642f64180aa3` and
`CertiChain = 0xe7f1725E7734CE288F8367e1Bb143E90bb3F0512`.

```bash
# Terminal 1: start the local chain
anvil --host 127.0.0.1 --port 8545

# Terminal 2: deploy with Anvil account 0
PRIVATE_KEY=<ANVIL_DEPLOYER_PRIVATE_KEY> \
  forge script script/Deploy.s.sol --rpc-url http://127.0.0.1:8545 --broadcast

# Authorize Anvil account 1 as the demo university issuer
cast call <REGISTRY> 'isIssuer(address)(bool)' <ISSUER> --rpc-url http://127.0.0.1:8545
cast send <REGISTRY> 'addIssuer(address)' <ISSUER> \
  --private-key <ANVIL_DEPLOYER_PRIVATE_KEY> \
  --rpc-url http://127.0.0.1:8545
cast call <REGISTRY> 'isIssuer(address)(bool)' <ISSUER> --rpc-url http://127.0.0.1:8545

# Serve the frontend over HTTP; file:// will not work because app.js fetches ABI JSON.
python3 -m http.server 8000 --directory frontend
```

MetaMask setup:

- Add network: `http://127.0.0.1:8545`, chain ID `31337`, currency `ETH`.
- Import Anvil accounts only for local testing.
- Suggested roles: account 0 deployer/owner, account 1 issuer, accounts 2-4
  holders, account 5 verifier.

Demo script:

1. Issuer issues three credentials with deterministic `bytes32` document hashes.
2. Issuer revokes one credential.
3. Holder grants verifier access to one still-valid credential.
4. Verifier tests public verification for valid, revoked, and nonexistent IDs.
5. Verifier fetches the full record for the granted credential, then attempts
   to fetch a non-granted credential and should see an access-control revert.

Current local demo values used during validation:

| Case | Credential ID | Expected public verification |
| --- | --- | --- |
| Valid + granted | `0x090c0dc0766e114a9d81ebfd4304363daaafaabdaacc19bba54c96624f8c6cb0` | `exists=true`, `revoked=false` |
| Revoked | `0x4e80264aab1cb25766dcadf2ad179ffa4b90766320d4386407657bbcb44a4b5e` | `exists=true`, `revoked=true` |
| Valid, no full-record access | `0x87649b5fc19f07a2237c3c76298de5e3de9cf396a4bce70c3ba38361a986b046` | `exists=true`, `revoked=false` |
| Nonexistent | `0x1111111111111111111111111111111111111111111111111111111111111111` | `exists=false`, `revoked=false` |

## Security Notes

The current Slither Medium finding for strict equality on `issuedAt == 0` is an
intentional sentinel for nonexistent credentials. Tests cover nonexistent
behavior for `verifyCredential`, `getCredential`, `revokeCredential`, and
holder-only access functions, so this is documented rather than changed for the
local demo.

## Repository Layout

```
src/          Solidity contracts
test/         Foundry tests
script/       Deployment scripts
frontend/     HTML + ethers.js v6 + MetaMask demo UI
tools/        Python CLIs (hash, slither, gas)
tests_py/     pytest for Python tools
storage/      off-chain credential documents (gitignored)
reports/      analysis output: slither.md, gas.md (gitignored)
docs/         proposal PDF + English implementation plan
```

## Team Roles (suggested)

| Role | Owner | Scope |
| --- | --- | --- |
| Contracts A | TBD | `IssuerRegistry`, access control, OpenZeppelin integration |
| Contracts B | TBD | `CertiChain`, credential lifecycle, events |
| Testing & Security | TBD | Foundry suite ≥95% coverage, Slither triage |
| Frontend & Deployment | TBD | ethers.js demo, Sepolia deploy, Etherscan verify |
| Report & Evaluation | TBD | Gas/USD analysis, Blockcerts/EBSI comparison, final write-up |

## License

MIT. Academic project — not audited, not for production use.
