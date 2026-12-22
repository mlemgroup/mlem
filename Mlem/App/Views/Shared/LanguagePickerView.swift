//
//  LanguagePickerView.swift
//  Mlem
//
//  Created by Sjmarf on 2026-09-04.
//

import MlemMiddleware
import SwiftUI
import Theming

struct LanguagePickerView: View {
    @Environment(AppState.self) var appState

    let api: ApiClient
    @Binding var selected: Locale.Language?

    var labelText: Text? {
        if let languageCode = selected?.languageCode {
            Text(languageCode.identifier.uppercased())
        } else {
            nil
        }
    }
    
    var body: some View {
        Menu {
            Picker("Language", selection: $selected) {
                Text("None")
                    .tag(nil as Locale.Language?)
                ForEach(languages, id: \.languageCode) { language in
                    Text(language.endonym)
                        .tag(language)
                }
            }
        } label: {
            Label("Language", systemImage: "globe.americas.fill")
                .labelStyle(.embeddedEditor(color: .themedAccent, textDisplay: labelText))
        }
    }

    var languages: [Locale.Language] {
        api.myInstance?.languages(withIds: api.myPerson?.discussionLanguageIds.value ?? []) ?? []
    }
}
