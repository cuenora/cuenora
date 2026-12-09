import UIKit
import XCTest

final class StartupAssetsTests: XCTestCase {
    func testInstalledAppPackagesMatchingLaunchAssets() throws {
        let bundle = Bundle.main
        let launch = try XCTUnwrap(bundle.object(forInfoDictionaryKey: "UILaunchScreen") as? [String: Any])
        XCTAssertEqual(launch["UIColorName"] as? String, "LaunchBackground")
        XCTAssertEqual(launch["UIImageName"] as? String, "LaunchMark")
        XCTAssertEqual(launch["UIImageRespectsSafeAreaInsets"] as? Bool, false)

        let background = try XCTUnwrap(UIColor(named: "LaunchBackground", in: bundle, compatibleWith: nil))
        let light = background.resolvedColor(with: UITraitCollection(userInterfaceStyle: .light))
        let dark = background.resolvedColor(with: UITraitCollection(userInterfaceStyle: .dark))
        XCTAssertNotEqual(light, dark)
        XCTAssertEqual(
            UIImage(named: "LaunchMark", in: bundle, compatibleWith: nil)?.size,
            CGSize(width: 96, height: 96)
        )
        XCTAssertEqual(bundle.object(forInfoDictionaryKey: "LSApplicationCategoryType") as? String, "public.app-category.finance")
    }
}
