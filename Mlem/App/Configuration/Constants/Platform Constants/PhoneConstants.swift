//
//  PhoneConstants.swift
//  Mlem
//
//  Created by Eric Andrews on 2024-08-07.
//

import Foundation
import UIKit

// iPhone-specific constants
extension PlatformConstants {
    static let phone: PlatformConstants = .init(
        standardSpacing: 10,
        halfSpacing: 5,
        doubleSpacing: 20,
        compactSpacing: 6,
        thumbnailSize: 60,
        listRowAvatarSize: 46,
        largeAvatarSize: 32,
        mediumAvatarSize: 22,
        smallAvatarSize: 16,
        feedHeaderSize: 44,
        largeItemCornerRadius: 16,
        mediumItemCornerRadius: 8,
        smallItemCornerRadius: 6,
        appIconSize: 60,
        appIconCornerRadius: 16,
        settingsIconSize: 28,
        barIconSize: 15.5,
        barIconCornerRadius: 4,
        barIconHitbox: 44,
        toolbarButtonSize: 48
    )
}
