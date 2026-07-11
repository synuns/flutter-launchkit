import XCTest

final class RunnerTests: XCTestCase {

  func testAdMobConfiguration() throws {
    let infoDictionary = try XCTUnwrap(Bundle.main.infoDictionary)
    let appID = try XCTUnwrap(infoDictionary["GADApplicationIdentifier"] as? String)
    let networkItems = try XCTUnwrap(
      infoDictionary["SKAdNetworkItems"] as? [[String: String]]
    )
    let identifiers = try networkItems.map { item in
      try XCTUnwrap(item["SKAdNetworkIdentifier"])
    }
    let identifierSet = Set(identifiers)

    XCTAssertNotEqual(appID, "$(ADMOB_APP_ID)")
    XCTAssertNotNil(
      appID.range(
        of: #"^ca-app-pub-[0-9]{16}~[0-9]{10}$"#,
        options: .regularExpression
      )
    )
    XCTAssertFalse(identifiers.isEmpty)
    XCTAssertEqual(identifierSet.count, identifiers.count)
    XCTAssertTrue(identifierSet.contains("cstr6suwn9.skadnetwork"))

    for identifier in identifiers {
      XCTAssertNotNil(
        identifier.range(
          of: #"^[a-z0-9]{10}\.skadnetwork$"#,
          options: .regularExpression
        )
      )
    }
  }

}
