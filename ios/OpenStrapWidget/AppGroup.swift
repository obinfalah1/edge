import Foundation

enum AppGroup {
  static let identifier: String = {
    signedAppGroup(fallback: Bundle.main.object(forInfoDictionaryKey: "OpenStrapAppGroupIdentifier") as? String
      ?? "group.com.example.openstrap")
  }()
}

/// The App Group this build is really signed with. A sideloading tool
/// (Sideloadly, AltStore) re-signs under the owner's own team and must rename
/// the group (group names are unique across Apple), while Info.plist still
/// carries the original. The signing profile embedded in the bundle lists the
/// real one; fall back to Info.plist when there is no profile.
fileprivate func signedAppGroup(fallback: String) -> String {
  if let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
     let data = try? Data(contentsOf: url),
     let start = data.range(of: Data("<?xml".utf8)),
     let end = data.range(of: Data("</plist>".utf8), in: start.lowerBound..<data.endIndex),
     let plist = try? PropertyListSerialization.propertyList(
       from: data.subdata(in: start.lowerBound..<end.upperBound), options: [], format: nil) as? [String: Any],
     let ent = plist["Entitlements"] as? [String: Any],
     let groups = ent["com.apple.security.application-groups"] as? [String], !groups.isEmpty {
    if groups.contains(fallback) { return fallback }
    return groups.first { $0.lowercased().contains("openstrap") } ?? groups[0]
  }
  return fallback
}
