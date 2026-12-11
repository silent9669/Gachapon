// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation

/// Publisher domains redirected in /etc/hosts. A leftover block (often from another launcher)
/// stops the anti-cheat from starting, which looks like a crash. Gachapon only reads the file.
enum HostsCheck {
    static let domains = ["hoyoverse.com", "mihoyo.com", "hoyolab.com", "zenlesszonezero.com", "starrails.com",
        "yuanshen.com", "juequling.com", "bhsr.com", "genshinimpact.com", "hoyoverse-cdn.com"]

    /// Log-upload and crash-report hosts: blocking them is a common privacy choice and doesn't stop games.
    static let telemetry = ["log-upload", "uspider.", "overseauspider."]

    static func redirectedHosts(in text: String) -> [String] {
        var hosts: [String] = []
        for line in text.split(whereSeparator: \.isNewline) {
            let content = line.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false).first ?? ""
            let fields = content.split(whereSeparator: \.isWhitespace).map { $0.lowercased() }
            guard fields.count >= 2 else { continue }
            for host in fields.dropFirst() where domains.contains(where: { host == $0 || host.hasSuffix("." + $0) })
                && !telemetry.contains(where: { host.hasPrefix($0) }) {
                if !hosts.contains(host) { hosts.append(host) }
            }
        }
        return hosts
    }

    static func current() -> [String] {
        (try? String(contentsOfFile: "/etc/hosts", encoding: .utf8)).map(redirectedHosts) ?? []
    }
}
