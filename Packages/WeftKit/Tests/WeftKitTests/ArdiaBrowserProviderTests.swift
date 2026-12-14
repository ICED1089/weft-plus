import Foundation
import Testing
@testable import WeftKit

struct ArdiaBrowserProviderTests {
    @Test func selectsActiveTabFromFocusedWindowAndKeepsNestedGroupPath() throws {
        let data = Data(#"""
        {
          "windows": [
            {
              "id": "w-background",
              "focused": false,
              "spaces": [{
                "profile": "p1", "shown": true,
                "tabs": [{"type": "tab", "id": "wrong", "active": true, "title": "Wrong", "url": "https://wrong.example"}]
              }]
            },
            {
              "id": "w-focused",
              "focused": true,
              "spaces": [{
                "profile": "work-profile", "shown": true,
                "pinned": [{
                  "type": "group", "id": "g-work", "label": "Work",
                  "items": [{
                    "type": "folder", "id": "f-research", "name": "Research",
                    "items": [{
                      "type": "tab", "id": "tab-chatgpt", "active": true,
                      "title": "Archis market research", "url": "https://chatgpt.com/c/123"
                    }]
                  }]
                }],
                "tabs": []
              }]
            }
          ]
        }
        """#.utf8)
        let result = try #require(ArdiaTabSnapshotParser.activeTab(from: data))
        #expect(result.tabID == "tab-chatgpt")
        #expect(result.windowID == "w-focused")
        #expect(result.profileID == "work-profile")
        #expect(result.title == "Archis market research")
        #expect(result.url == "https://chatgpt.com/c/123")
        #expect(result.groupPath == "Work / Research")
        #expect(result.section == "Pinned")
    }

    @Test func prefersTheShownProfileWithinTheFocusedWindow() throws {
        let data = Data(#"""
        {
          "windows": [{
            "id": "w1", "focused": true,
            "spaces": [
              {"profile": "hidden", "shown": false, "tabs": [
                {"type": "tab", "id": "hidden-tab", "active": true, "title": "Hidden"}
              ]},
              {"profile": "shown", "shown": true, "tabs": [
                {"type": "tab", "id": "shown-tab", "active": true, "title": "Shown"}
              ]}
            ]
          }]
        }
        """#.utf8)
        let result = try #require(ArdiaTabSnapshotParser.activeTab(from: data))
        #expect(result.tabID == "shown-tab")
        #expect(result.profileID == "shown")
    }

    @Test func doesNotGuessWhenNoFocusedNormalWindowExists() {
        let data = Data(#"{"windows":[{"id":"w1","focused":false,"spaces":[]}]}"#.utf8)
        #expect(ArdiaTabSnapshotParser.activeTab(from: data) == nil)
    }

    @Test func recognisesArdiaByBundleIdentifierOrDisplayName() {
        #expect(ArdiaBrowserProvider.isArdia(bundleID: "dev.ardia.browser", appName: "Ardia"))
        #expect(ArdiaBrowserProvider.isArdia(bundleID: "unknown.bundle", appName: "Ardia"))
        #expect(!ArdiaBrowserProvider.isArdia(bundleID: "com.google.Chrome", appName: "Google Chrome"))
    }
}
