// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import SwiftUI

/// Code capsules that wrap onto new lines.
struct CodeChips: View {
    let codes: [String]
    let isNew: (String) -> Bool
    let open: (String) -> Void

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: 8)], alignment: .leading, spacing: 8) {
            ForEach(codes, id: \.self) { code in
                Button { open(code) } label: {
                    HStack(spacing: 6) {
                        if isNew(code) { Circle().fill(.orange).frame(width: 7, height: 7) }
                        Text(verbatim: code).font(.callout.monospaced()).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .padding(.horizontal, 10)
                    .frame(maxWidth: .infinity, minHeight: 28)
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: .capsule)
                .help(code)
            }
        }
    }
}
