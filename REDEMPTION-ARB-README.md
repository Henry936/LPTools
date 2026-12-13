# Redemption Arb: audit notes

Checked on 3 December 2026. The tab lives in `LPTool.html`: the token list is `RA_TOKENS`, the maths is the block between `RA-MATH-START` and `RA-MATH-END`. Run the maths test with `node tests\redemption-arb.test.js`.

**How addresses were checked.** "Verified" means the contract's source code is published and matches (Sourcify or Blockscout), it answered the call listed, and it is linked to the token by another contract or the issuer's docs. "Simulated" means the exit was run as a read-only call from a real holder's address. Nothing was sent.

## Where reality differs from the brief

| Brief | What I found |
|---|---|
| sUSDe cooldown ~7 days | `cooldownDuration()` is **0**: redeeming is instant (simulated). The tab reads it live. |
| reUSDe: requests open on the 1st, NAV locks on the 15th | True for the second window: 1–14 Oct 2026, closed 15 Oct, **100% filled** ($762k asked). The first ran **8–22 Jul 2026** and was **28.1% filled** ($5.35M asked). **No January 2027 window exists on-chain or in Re's posts yet**, so 15 January is the usual pattern, not a date Re has given. |
| reUSDe has no fee listed | The window contract charges **0.06%** (`feeBps` = 6). Included. |
| NAV grows during the wait, for every token | Only for reUSDe, syrupUSDC/USDT and osETH. Lido, ether.fi, Renzo, Kelp and Puffer pay the **lower** of the value at the request and at the payout. mETH fixes the ETH at the request. savUSD earns nothing in its cooldown. No growth is added for those. |
| reUSD: windowed once the buffer is used | In instant mode now, with daily limits read from the contract. KYC applies here too. |
| sUSDf, stkGHO | Both cooldowns are 0 now. stkGHO needs two transactions (cooldown, then redeem). |
| savUSD on Ethereum | Issued and redeemed on **Avalanche**. The address has no code on Ethereum. Cooldown 1 day. |
| USD0++ → USD0 | Now called bUSD0. Two routes, shown as two rows: the **0.92** floor today, or 1:1 on 11 June 2028. |
| rETH | Burns for ETH only while Rocket Pool holds ETH. It holds about 0.00001, and there is no queue. Not ranked. |
| osETH | StakeWise added an open redemption queue, but about 1,010 osETH was waiting and about 3 had been paid in 2 days. Not ranked unless you enter a wait. |
| wstUSR / stUSR | Removed at your request. |
| 0x, 1inch, Odos | 0x and 1inch need a key; Odos's API was down. KyberSwap and ParaSwap are used, with LI.FI if one fails. |

## Dollar tokens

Paid for with USDC on Ethereum (`0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48`), except savUSD.

| Token | Address | NAV source | Wait | Pays |
|---|---|---|---|---|
| reUSDe | `0xdDC0f880ff6e4e22E4B74632fBb43Ce4DF6cCC5a` | Chainlink NAV oracle `0x7844441f13C61CBD3d297F5d2D7fcaBf17f0b843`, `latestRoundData()`. $1.454204, matching the app's $1.4542 | Your date | sUSDe |
| reUSD | `0x5086bf358635B81D8C47C66d1C8b9E567Db70c72` | Re's price router `0xFe76Cf5ED606593fb7764f33627B8d7E0f9fAb66`, `getPrice(reUSD)`: the price the contract pays at | Instant, on-chain mode | sUSDe |
| sUSDe | `0x9D39A5DE30e57443bfF2A8307A4256c8797A3497` | `convertToAssets` | On-chain | USDe `0x4c9EDD5852cd905f086C759E8383e09bff1E68B3` |
| sUSDf | `0xc8CF6D7991f15525488b2A83Df53468D682Ba4B0` | `convertToAssets` | On-chain | USDf `0xFa2B947eEc368f42195f24F36d2aF29f7c24CeC2` |
| savUSD (Avalanche) | `0x06d47F3fb376649c3A9Dafe069B3D6E35572219E` | `convertToAssets` | On-chain | avUSD `0x24dE8771bC5DdB3362Db529Fc3358F2df3A0E346` |
| syrupUSDC | `0x80ac24aA929eaF5013f6436cdA2a7ba190f5Cc0b` | `convertToAssets` (6 decimals); n/a if `unrealizedLosses()` > 0 | Docs: usually instant, rarely 24h, at most 30 days. Counted as 1 day | USDC |
| syrupUSDT | `0x356B8d89c1e1239Cbbb9dE4815c39A1474d5BA7D` | As above | As above | USDT `0xdAC17F958D2ee523a2206206994597C13D831ec7` |
| USD0++ (bUSD0) | `0x35D8949372D46B7a3D5A56006AE77B215fc69bC0` | `getFloorPrice()`, or 1:1 at `getEndTime()` | Instant, or on-chain end date | USD0 `0x73A15FeD60Bf67631dC6cd7Bc5B6e8da8190aCF5` |
| stkGHO | `0x1a88Df1cFe15Af22B3c4c783D4e6F7F9e0C1885d` | `getExchangeRate()` (shares per GHO, so inverted) | On-chain | GHO `0x40D16FC0246aD3160Ccc09B8D0D3A2cD28aE6C2f` |

Other Re contracts read: reUSDe gateway `0x38ec1212fe87253943aBb0F904F457Dad59c5996` (found in app.re.xyz's code) and its window contract `0xd2e077d945ec77b45fbe4622e01f4c79e4ba389a`; reUSD gateway `0x8aEb9453EF22Cb38abC7a3Af9c208F65C1BfE31e` and its instant contract `0xa31deebb3680a3007120e74bcbdf4df36f042a40`. Maple queues: `0x1bc47a0dd0fdab96e9ef982fdf1f34dc6207cfe3` (USDC), `0x86ebdf902d800f2a82038290b6dbb2a5ee29eb8c` (USDT).

## ETH tokens

Paid for with WETH (`0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2`). They pay ETH (pufETH pays WETH).

| Token | Address | NAV source | Wait |
|---|---|---|---|
| stETH | `0xae7ab96520DE3A18E5e111B5EaAb095312D7fE84` | Fixed 1:1 (the balance grows instead) | Lido's queue API. Queue contract `0x889edC2eDab5f40e902b864aD4d7AdE8E412F9B1` |
| wstETH | `0x7f39C581F595B53c5cb19bD0b3f8dA6c935E2Ca0` | `stEthPerToken()` | As above |
| weETH | `0xCd5fE23C85820F7B72D0926FC9b05b43E359b7ee` | `getRate()` | Measured: 2.2 days. Requests `0x7d5706f6ef3F89B3951E23e557CDFBC3239D4E2c` |
| ezETH | `0xbf5495Efe5DB9ce00f80364C8B423567e58d2110` | `0x387dBc0fB00b26fb085aa658527D5BE98302c84C`, `getRate()` | On-chain: 14 days. Queue `0x5efc9D10E42FB517456f4ac41EB5e2eBe42C8918`, risk oracle `0x08921f17a32110f8df44a3d5007f2acd09cfae6d` |
| rsETH | `0xA1290d69c65A6Fe4DF752f95823fae25cB99e5A7` | LRTOracle `0x349A73444b1a310BAe67ef67973022020d70020d`, `rsETHPrice()` (address from Kelp's own config contract) | Docs: 15–21 days, counted as 21; past requests agree. Withdrawals `0x62De59c08eB5dAE4b7E6F7a8cAd3006d6965ec16` |
| pufETH | `0xD9A442856C234a39a81a089C06451EBAa4306a72` | `convertToAssets` | Measured: 21 days. Withdrawals `0xDdA0483184E75a5579ef9635ED14BacCf9d50283` (same access manager as pufETH; not listed on Puffer's docs site) |
| rETH | `0xae78736Cd615f374D3085123A210448E74Fc6393` | `getExchangeRate()` | Instant, only if `getTotalCollateral()` covers it |
| cbETH | `0xBe9895146f7AF43049ca1c1AE358B0541Ea49704` | `exchangeRate()` | None published. Coinbase account only |
| mETH | `0xd5F7838F5C461fefF7FE49ea5ebaF7728bB0ADfa` | Staking `0xe3cBd06D7dadB3F4e6557bAb7EdD924CD1489E8f`, `mETHToETH` | Measured: 4 days. Requests `0x38fdf7b489316e03ed8754ad339cb5c4483fdcf9` |
| osETH | `0xf1C9acDc66974dFB6dEcB12aA385b9cD01190E38` | Controller `0x2A261e60FB14586B474C208b1B7AC6D0f5000306`, `convertToAssets` | None reliable. Redeemer `0x9Fc8C7F3C1ff6d0DF39EcB5870884d59777Ea2Bb` |

**Measured waits** are from the contracts' own events in the 60 days to 3 December 2026, and 9 in 10 requests took no longer. They are fixed numbers in the code and don't update.

| Token | Requests | Median | 9 in 10 within | Longest | Measured to |
|---|---|---|---|---|---|
| weETH | 1,679 | 0.6 days | 2.2 | 3.9 | The claim |
| mETH | 228 | 1.1 | 4.0 | 36 | The claim |
| pufETH | 194 | 10.9 | 20.6 | 23 | Ready to claim |
| rsETH (ETH only) | 55 | 17.4 | 21.1 | 23.5 | Ready to claim |

## Data sources

- **Swap quotes:** KyberSwap and ParaSwap at your size, best of the two. LI.FI is asked only if one fails; it wants a wallet address, so a burn address is sent instead of yours. Your wallets are never sent to a quote service.
- **Price impact:** against a quote for $1,000 or 0.5 WETH.
- **Market prices** of USDC, WETH, USDe, USDf, USD0, GHO, USDT, avUSD and AVAX: DefiLlama, with DexScreener as backup. They only turn one payout unit into USDC. They are never used as a NAV.
- **NAV history** (26 hours, 7 and 30 days ago): old-block reads of the same rate call, through MEV Blocker and Avalanche's public node.
- **Pendle:** its market list (implied APY, turned into an APR to maturity).
- **Refresh:** quotes every 60s while the tab is showing; NAVs are kept 5 minutes, history 1 hour. The Refresh button re-reads everything except the history.

## Assumptions

- **reUSDe's dollar value.** Re pays sUSDe valued as if USDe were exactly $1, so the payout is marked at USDe's market price in USDC.
- **reUSDe days** are calendar days to the date you set, with no extra claim delay (in October claims opened on the 15th).
- **Unfilled reUSDe, sold back:** at a live quote for that amount today. **Held:** redeemed in full at the next quarter's window at the projected NAV. The APR then uses the average time, weighted by tokens.
- **Instant exits** have no APR. Their one-off return is shown; gains sort above every APR, losses below.
- **Gas:** the swap uses the aggregator's figure. Approval, request and claim use my estimates of gas units at the current gas price.
- **Exit swap** is quoted today, not on the redemption date.
- **Slippage** is not taken off the main result. The expanded row shows the result if all of it is used.
- **Break-even** is the first day the APR drops under the hurdle (sUSDe's 7-day growth unless you set one).
- **Over 50% price impact** counts as no market: n/a, not ranked.
- **Stale oracle:** for reUSDe, the oracle's own timestamp is over 26 hours old. For the others, the rate hasn't moved in 26 hours.
- **Depeg notes** (stETH 2022, ezETH 2024, USD0++ and USDf 2025, USDe on Binance 2025) are from general knowledge, not re-checked. rsETH's April 2026 event was checked in news reports.
- **Not modelled:** taxes, Puffer's 1% instant exit, the rt-bUSD0 early exit, Kelp's and ether.fi's paid instant exits, and turning USDf or avUSD into USDC with the issuer.

## Issuer pages used

- Re: https://re.xyz/insights/reusde-how-to-redeem and https://re.xyz/insights/reusde-redemptions (docs.re.xyz was down)
- Falcon: https://docs.falcon.finance/mechanism/redemptions/
- Avant: https://docs.avantprotocol.com/security/contract-addresses
- Maple: https://docs.maple.finance/syrupusdc-usdt-usdg-for-lenders/faq
- Usual: https://docs.usual.money/start-here/faq (read through search results only)
- Kelp: https://kerneldao.gitbook.io/kernel/getting-started/kelp/restaking-guide/instant-withdrawals
- Puffer: https://docs.puffer.fi/yield/stakers/withdraw
- mETH: https://docs.mantle.xyz/meth
- StakeWise: https://docs.stakewise.io/docs/ostoken/ostoken-redemptions and https://docs.stakewise.io/contracts/networks/Mainnet
- Coinbase: https://help.coinbase.com/en/coinbase/coinbase-staking/staking/cbeth-intro (read through search results only)

The remaining links in the rows (Ethena, Aave, Renzo, Rocket Pool, Lido) are for reference; those rules were taken from the contracts.
