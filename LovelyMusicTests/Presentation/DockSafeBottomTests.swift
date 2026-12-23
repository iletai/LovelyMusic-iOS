import SwiftUI
import XCTest

@testable import LovelyMusic

/// Tests covering the `.dockSafeBottom()` modifier.
@MainActor
final class DockSafeBottomTests: XCTestCase {

    // MARK: - polish-A2 / A3 — DockSafeBottom modifier

    /// The modifier must compose cleanly onto a SwiftUI `ScrollView` without
    /// crashing during view-tree construction.
    func test_dockSafeBottom_appliedToScrollView_doesNotCrash() {
        let view = ScrollView {
            VStack {
                ForEach(0..<10, id: \.self) { Text("Row \($0)") }
            }
        }
        .dockSafeBottom()

        // Construct the underlying body. If the modifier produces an invalid
        // tree the call below traps; reaching the assertion proves the tree
        // was built successfully.
        _ = UIHostingController(rootView: view)
        XCTAssertNotNil(view)
    }
}
