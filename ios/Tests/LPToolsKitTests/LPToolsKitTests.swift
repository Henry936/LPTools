import XCTest
import LPToolsKit

final class LPToolsKitTests: XCTestCase {
    func testMockSummaryDecodes() {
        let s = MockData.base
        XCTAssertEqual(s.positions.count, 10)
        XCTAssertEqual(s.inRangeCount, 3)
        XCTAssertEqual(s.outOfRangeCount, 1)
        XCTAssertEqual(s.positions.first { $0.id == "mock:aero-usdg" }?.protocolName, "Aero Slipstream")
        XCTAssertTrue(s.positions.contains { $0.isOutOfRange })
    }

    /// The exact shape LP Tools 1.2.0 sends (copied from a live response, values changed)
    func testLiveShapeDecodes() throws {
        let json = """
        {"updatedAt":"2026-11-01T23:05:54.084Z","totalTvlUsd":282761.26,"combinedApr":0.0254,"yearlyUsd":7185.2,"inRangeCount":2,"outOfRangeCount":0,
         "split":{"lpUsd":1,"loopsUsd":2,"pendleUsd":0,"curveUsd":0,"walletUsd":3,"unclaimedUsd":4},
         "wallets":[{"address":"0xabc","label":"Saul3","totalUsd":282761.26}],"range":"24h",
         "history":[{"t":"2026-11-01T12:00:00.000Z","tvlUsd":282761.26,"apr":0.0254},{"t":"2026-11-01T23:05:54Z","tvlUsd":282800,"apr":null}],
         "positions":[{"id":"aave:ethereum:0x8787:0xabc","type":"loop","protocol":"Aave","chain":"Ethereum","name":"Aave Core","wallet":"0xabc",
           "valueUsd":156592.17,"apr":-0.0278,"inRange":null,"rangeLower":null,"rangeUpper":null,"currentPrice":null,
           "collateralUsd":250558.98,"debtUsd":93966.81,"healthFactor":2.2665,"leverage":1.6,"netApr":-0.0278,"unclaimedUsd":null},
          {"id":"x","type":"perp","protocol":"Hyperliquid","chain":"Hyperliquid","name":"Perps","valueUsd":10,"apr":null}]}
        """
        let s = try JSONDecoder.lpTools.decode(Summary.self, from: Data(json.utf8))
        XCTAssertEqual(s.history.count, 2)
        XCTAssertNil(s.history[1].apr)
        XCTAssertEqual(s.positions[0].type, .loop)
        XCTAssertEqual(s.positions[0].leverage, 1.6)
        XCTAssertEqual(s.positions[1].type, .other, "unknown types shouldn't break decoding")
    }

    func testCacheRoundTrip() throws {
        let s = MockData.summary(range: .day)
        let data = try JSONEncoder.lpTools.encode(s)
        let back = try JSONDecoder.lpTools.decode(Summary.self, from: data)
        XCTAssertEqual(back.positions, s.positions)
        XCTAssertEqual(back.updatedAt.timeIntervalSince1970, s.updatedAt.timeIntervalSince1970, accuracy: 0.001)
    }

    func testAddressNormalizing() {
        XCTAssertEqual(APIClient.normalize("192.168.0.11:8787")?.absoluteString, "http://192.168.0.11:8787")
        XCTAssertEqual(APIClient.normalize(" http://100.64.1.2:8787/ ")?.absoluteString, "http://100.64.1.2:8787")
        XCTAssertEqual(APIClient.normalize("https://pc.tailnet.ts.net:8787")?.absoluteString, "https://pc.tailnet.ts.net:8787")
        XCTAssertNil(APIClient.normalize(""))
        XCTAssertNil(APIClient.normalize("ftp://x"))
    }

    func testFormatting() {
        XCTAssertEqual(Fmt.pct(0.0641), "6.41%")
        XCTAssertEqual(Fmt.pct(-0.0278), "−2.78%")
        XCTAssertEqual(Fmt.pct(0.393), "39.3%")
        XCTAssertEqual(Fmt.usd(nil), "—")
        XCTAssertTrue(Fmt.usd(296377.42, compact: true).hasPrefix("$296"))
    }

    func testAttentionOrder() {
        let s = MockData.summary()
        let first = s.positionsByAttention.first!
        XCTAssertTrue(first.needsAttention)
    }

    /// Widget links carry ids with ':' and '/'; the app decodes them the same way Router does
    func testPositionDeepLinkRoundTrip() {
        let id = "aave:ethereum:0x8787/abc:0x9dbc"
        let url = DeepLink.position(id)
        XCTAssertEqual(url.scheme, "lptools")
        XCTAssertEqual(url.host(), "position")
        XCTAssertEqual(url.path().dropFirst().removingPercentEncoding, id)
    }

    func testHistoryRanges() {
        for r in HistoryRange.allCases {
            let h = MockData.summary(range: r).history
            XCTAssertGreaterThan(h.count, 10)
            XCTAssertEqual(h, h.sorted { $0.t < $1.t })
        }
    }
}
