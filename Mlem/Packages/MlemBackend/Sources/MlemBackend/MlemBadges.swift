//
//  MlemBadges.swift
//  MlemMiddleware
//
//  Created by Eric Andrews on 2025-06-05.
//

public enum MlemBadgeType: String, Codable {
    case activeDev, inactiveDev
}

struct MlemBadge: Codable {
    let apId: String
    let badgeType: MlemBadgeType
    let badgeEnabled: Bool

    enum CodingKeys: String, CodingKey {
        case apId
        case badgeType = "flairType"
        case badgeEnabled = "flairEnabled"
    }
}

public struct MlemBadges {
    /// apIds of users who should have the Developer badge
    public let developers: Set<String>
}
