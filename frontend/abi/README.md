# Frontend ABIs

These JSON files are generated from `forge build` output. After building the
contracts, extract the `abi` array from each artifact and save it here:

```bash
jq '.abi' ../../out/IssuerRegistry.sol/IssuerRegistry.json > IssuerRegistry.json
jq '.abi' ../../out/CertiChain.sol/CertiChain.json > CertiChain.json
```

Both files must exist before opening `index.html`, or `app.js` will fail to
load ABIs via `fetch()`.
