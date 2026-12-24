//
//  UTType+Extensions.swift
//  MlemMiddleware
//
//  Created by Sjmarf on 2026-12-20.
//

import UniformTypeIdentifiers

extension UTType {
    static let supportedMediaTypes: [UTType] = [
        .jpeg,
        .png,
        .webP,
        .gif,
        .init(mimeType: "image/avif"),
        .mpeg4Movie
    ].compactMap { $0 }

    var isSupportedMedia: Bool {
        Self.supportedMediaTypes.contains { conforms(to: $0) }
    }
}
