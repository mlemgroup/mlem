//
//  View+ToolbarVerticalEdge.swift
//  Mlem
//
//  Created by Sjmarf on 2026-12-26.
//

import SwiftUI

public extension EnvironmentValues {
    var toolbarVerticalEdge_: HorizontalEdge? {
        if #available(iOS 27.1, *) {
            toolbarVerticalEdge
        } else {
            nil
        }
    }
}
