//
//  ApiClientError+PieFed.swift
//  Mlem
//
//  Created by Sjmarf on 2026-06-01.
//

import Foundation

extension ApiClientError {
    init(piefedMessage: String, statusCode: Int, hasToken: Bool) {
        if statusCode == 401 || piefedMessage.hasPrefix("incorrect_login") {
            self = hasToken ? .invalidSession : .notLoggedIn
        } else if piefedMessage == "No object found." {
            self = .noEntityFound
        } else {
            self = .response(piefedMessage, statusCode)
        }
    }
}
