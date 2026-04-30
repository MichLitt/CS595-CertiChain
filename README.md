# CertiChain

CertiChain is a blockchain-based academic credential verification demo for
BU CAS CS595, Spring 2026. It uses Solidity smart contracts to issue, revoke,
and verify academic credentials while keeping credential documents off-chain.

The local demo runs on Anvil and shows the complete workflow across three roles:

- **Issuer**: a university account authorized by the contract owner.
- **Holder**: a graduate who owns a credential and controls verifier access.
- **Verifier**: an employer or third party that verifies credential status.

See [docs/CS595_CertiChain_Proposal.pdf](docs/CS595_CertiChain_Proposal.pdf)
for the original proposal and [docs/Architecture.md](docs/Architecture.md) for
the system architecture.

## Features

- Authorized issuer registry with OpenZeppelin `Ownable`.
- Credential issuance with deterministic `bytes32` credential IDs.
- Public lightweight verification: existence, revocation status, document hash.
- Holder-controlled access to full credential records.
- Credential revocation by the original issuer.
- Foundry tests with full coverage on `src/`.
- Python helper tools for document hashing, Slither reporting, and gas reports.
- Minimal frontend demo using ethers.js v6 and MetaMask.

## Tech Stack

- Solidity `0.8.24`
- Foundry: `forge`, `cast`, `anvil`
- OpenZeppelin Contracts v5
- Python `3.12` managed by `uv`
- ethers.js v6 in the browser
- MetaMask for frontend signing

## Prerequisites

Install these before running the project:

- `git`
- [uv](https://github.com/astral-sh/uv) `>= 0.4`
- [Foundry](https://book.getfoundry.sh/getting-started/installation)
- `jq`
- Python 3.12, or let `uv` manage it
- A browser with MetaMask for the frontend demo
- Internet access when opening the frontend, because ethers.js is loaded from a
  CDN

Foundry installs `forge`, `cast`, and `anvil` together:

```bash
curl -L https://foundry.paradigm.xyz | bash
foundryup
```

## Fresh Clone Setup

```bash
git clone https://github.com/MichLitt/CS595-CertiChain.git
cd CS595-CertiChain

# Install Python tooling: hashing CLI, Slither wrapper, gas report parser, tests.
uv sync

# Install Solidity dependencies into lib/.
# lib/ is intentionally gitignored, so this is required after a fresh clone.
forge install OpenZeppelin/openzeppelin-contracts foundry-rs/forge-std --no-git --shallow
```

## Build And Test

```bash
forge build
forge test -vv
forge coverage --no-match-coverage 'script/.*'

env UV_CACHE_DIR=.uv-cache uv run pytest
env UV_CACHE_DIR=.uv-cache uv run ruff check .
```

Expected status:

- Solidity tests: `31 passed`
- Coverage for `src/CertiChain.sol` and `src/IssuerRegistry.sol`: `100%`
- Python tests: `2 passed`
- Ruff: `All checks passed`

Foundry may print non-blocking lint notes about immutable naming or modifier
wrapping. They do not affect build or test success.

## Local Anvil Demo

This is the recommended demo path. It does not require Sepolia ETH, an RPC
provider, or Etherscan keys.

### 1. Start Anvil

Open terminal 1:

```bash
anvil --host 127.0.0.1 --port 8545
```

Keep this terminal running. Anvil prints local accounts and private keys. Use
those accounts only for local testing.

Suggested local roles:

| Role | Anvil account |
| --- | --- |
| Deployer / registry owner | Account 0 |
| Issuer / demo university | Account 1 |
| Holder 1 | Account 2 |
| Holder 2 | Account 3 |
| Holder 3 | Account 4 |
| Verifier | Account 5 |

### 2. Deploy Contracts

Open terminal 2. Use the private key for Anvil account 0 from the Anvil output:

```bash
PRIVATE_KEY=<ANVIL_ACCOUNT_0_PRIVATE_KEY> \
  forge script script/Deploy.s.sol --rpc-url http://127.0.0.1:8545 --broadcast
```

On a fresh Anvil chain, the deployment addresses are usually:

| Contract | Address |
| --- | --- |
| `IssuerRegistry` | `0x5FbDB2315678afecb367f032d93F642f64180aa3` |
| `CertiChain` | `0xe7f1725E7734CE288F8367e1Bb143E90bb3F0512` |

If your output shows different addresses, copy those addresses into
[frontend/config.js](frontend/config.js).

### 3. Authorize The Demo Issuer

Use the issuer address from Anvil account 1:

```bash
cast call <ISSUER_REGISTRY_ADDRESS> \
  'isIssuer(address)(bool)' \
  <ANVIL_ACCOUNT_1_ADDRESS> \
  --rpc-url http://127.0.0.1:8545

cast send <ISSUER_REGISTRY_ADDRESS> \
  'addIssuer(address)' \
  <ANVIL_ACCOUNT_1_ADDRESS> \
  --private-key <ANVIL_ACCOUNT_0_PRIVATE_KEY> \
  --rpc-url http://127.0.0.1:8545

cast call <ISSUER_REGISTRY_ADDRESS> \
  'isIssuer(address)(bool)' \
  <ANVIL_ACCOUNT_1_ADDRESS> \
  --rpc-url http://127.0.0.1:8545
```

The first call should return `false`; the final call should return `true`.

### 4. Configure The Frontend

[frontend/config.js](frontend/config.js) is currently configured for the
standard fresh Anvil deployment:

```js
export const CONFIG = {
  chainId: 31337,
  issuerRegistryAddress: "0x5FbDB2315678afecb367f032d93F642f64180aa3",
  certiChainAddress: "0xe7f1725E7734CE288F8367e1Bb143E90bb3F0512",
};
```

If your deployment output differs, update `issuerRegistryAddress` and
`certiChainAddress`.

### 5. Generate Or Refresh Frontend ABIs

The repo already includes ABI JSON files under `frontend/abi/`. Regenerate them
after changing Solidity contracts:

```bash
jq '.abi' out/IssuerRegistry.sol/IssuerRegistry.json > frontend/abi/IssuerRegistry.json
jq '.abi' out/CertiChain.sol/CertiChain.json > frontend/abi/CertiChain.json
```

### 6. Serve The Frontend

Do not open `frontend/index.html` with `file://`; the app fetches ABI JSON and
needs HTTP.

```bash
python3 -m http.server 8000 --directory frontend
```

Open:

```text
http://127.0.0.1:8000
```

### 7. MetaMask Setup

Add a local network:

| Field | Value |
| --- | --- |
| RPC URL | `http://127.0.0.1:8545` |
| Chain ID | `31337` |
| Currency symbol | `ETH` |

Import the Anvil local accounts you need for the demo. Switch accounts in
MetaMask when moving between Issuer, Holder, and Verifier tabs.

### 8. Demo Walkthrough

1. Connect MetaMask to `http://127.0.0.1:8000`.
2. Switch to Anvil account 1 and open the **Issuer** tab.
3. Issue three credentials to holder accounts 2, 3, and 4.
4. Copy the emitted credential IDs from the UI result.
5. Revoke one credential from the **Issuer** tab.
6. Switch to the matching holder account and open the **Holder** tab.
7. Grant verifier account 5 access to one still-valid credential.
8. Switch to verifier account 5 and open the **Verifier** tab.
9. Verify these cases:
   - valid credential
   - revoked credential
   - nonexistent credential
   - full record with granted access
   - full record without granted access

Frontend input reference:

| Tab | Action | Inputs |
| --- | --- | --- |
| Issuer | Issue | holder address, `bytes32` document hash, degree type, field of study |
| Issuer | Revoke | credential ID emitted by `issueCredential` |
| Holder | Grant / revoke access | credential ID and verifier address |
| Verifier | Verify public status | credential ID |
| Verifier | Fetch full record | credential ID; caller must be issuer, holder, or granted verifier |

You can generate deterministic demo document hashes with `cast`:

```bash
cast keccak "CertiChain demo Alice BS Computer Science 2026"
cast keccak "CertiChain demo Bob MS Cybersecurity 2026"
cast keccak "CertiChain demo Carol PhD Data Science 2026"
```

Previously validated local demo credential IDs:

| Case | Credential ID | Expected public verification |
| --- | --- | --- |
| Valid + granted | `0x090c0dc0766e114a9d81ebfd4304363daaafaabdaacc19bba54c96624f8c6cb0` | `exists=true`, `revoked=false` |
| Revoked | `0x4e80264aab1cb25766dcadf2ad179ffa4b90766320d4386407657bbcb44a4b5e` | `exists=true`, `revoked=true` |
| Valid, no full-record access | `0x87649b5fc19f07a2237c3c76298de5e3de9cf396a4bce70c3ba38361a986b046` | `exists=true`, `revoked=false` |
| Nonexistent | `0x1111111111111111111111111111111111111111111111111111111111111111` | `exists=false`, `revoked=false` |

These IDs only exist on the local Anvil chain used during validation. If you
restart Anvil, issue new credentials and use the new IDs.

## Python Tools

### Hash A Credential Document

```bash
uv run certichain-hash docs/CS595_CertiChain_Proposal.pdf
```

The contract stores `keccak256` as `docHash`. The helper also prints SHA-256 for
comparison with traditional credential verification workflows.

### Run Slither

```bash
uv run certichain-slither
```

This writes local report files under `reports/`. Report outputs are gitignored
so they can be regenerated without changing the repository.

### Generate Gas Report

```bash
uv run certichain-gas --gas-price 30 --eth-usd 3000
```

This parses Foundry gas output and writes a local markdown report under
`reports/`.

## Optional Sepolia Deployment

Sepolia deployment is optional for the public demo. Use a dedicated test wallet;
never use a main wallet or commit secrets.

### 1. Configure Environment

```bash
cp .env.example .env
```

Fill `.env`:

```bash
SEPOLIA_RPC_URL=https://sepolia.infura.io/v3/YOUR_PROJECT_ID
PRIVATE_KEY=0xYOUR_TEST_ACCOUNT_PRIVATE_KEY
ETHERSCAN_API_KEY=YOUR_ETHERSCAN_API_KEY
```

`.env` is gitignored.

### 2. Deploy And Verify

```bash
forge script script/Deploy.s.sol --rpc-url sepolia --broadcast --verify
```

Capture the deployed `IssuerRegistry` and `CertiChain` addresses from the
output.

### 3. Authorize A Sepolia Issuer

```bash
cast send <SEPOLIA_ISSUER_REGISTRY_ADDRESS> \
  'addIssuer(address)' \
  <SEPOLIA_ISSUER_ADDRESS> \
  --private-key <SEPOLIA_DEPLOYER_PRIVATE_KEY> \
  --rpc-url sepolia
```

### 4. Point The Frontend At Sepolia

Update [frontend/config.js](frontend/config.js):

```js
export const CONFIG = {
  chainId: 11155111,
  issuerRegistryAddress: "<SEPOLIA_ISSUER_REGISTRY_ADDRESS>",
  certiChainAddress: "<SEPOLIA_CERTICHAIN_ADDRESS>",
};
```

Then serve the frontend over HTTP:

```bash
python3 -m http.server 8000 --directory frontend
```

## Troubleshooting

| Problem | Likely cause | Fix |
| --- | --- | --- |
| `forge build` cannot resolve imports | Solidity dependencies are missing | Run `forge install OpenZeppelin/openzeppelin-contracts foundry-rs/forge-std --no-git --shallow` |
| Frontend shows ABI fetch errors | Opened via `file://` | Serve with `python3 -m http.server 8000 --directory frontend` |
| MetaMask says wrong network | Wallet is not on Anvil | Switch to chain ID `31337` |
| Issuer transaction reverts | Issuer was not whitelisted | Call `IssuerRegistry.addIssuer(<issuer>)` from owner account |
| `getCredential` reverts for verifier | Holder did not grant access | Switch to holder account and call `grantAccess` |
| Local demo IDs no longer work | Anvil was restarted | Redeploy and issue credentials again |

## Security Notes

- This is an academic project and has not been audited.
- Credential documents are stored off-chain; only hashes and minimal metadata are
  stored on-chain.
- The current Slither Medium finding for strict equality on `issuedAt == 0` is
  an intentional sentinel for nonexistent credentials. Tests cover nonexistent
  behavior for public verification, gated reads, revocation, and holder-only
  access functions.
- Anvil private keys are public development keys. Use them only on local chains.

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

## License

MIT. See [LICENSE](LICENSE).
