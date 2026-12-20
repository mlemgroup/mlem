//
//  PostType+Extensions.swift
//  Mlem
//
//  Created by Eric Andrews on 2024-06-03.
//

import Foundation
import MlemMiddleware

extension PostType {
    var lineLimit: Int {
        switch self {
        case .text, .titleOnly: 4
        case .media, .embedded, .link, .poll: 2
        }
    }

    var label: LocalizedStringResource {
        switch self {
        case .titleOnly: "Title Only"
        case .text: "Text"
        case .media: "Media"
        case .link: "Link"
        case .embedded: "Embedded"
        case .poll: "Poll"
        }
    }
}
