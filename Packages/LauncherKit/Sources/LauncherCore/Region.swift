// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation

/// Public launcher endpoints and trust boundaries for one edition of the games.
public enum Region: String, Sendable, Codable, CaseIterable {
    case global, mainlandChina

    public var hypAPIHost: String {
        switch self {
        case .global: "sg-hyp-api.hoyoverse.com"
        case .mainlandChina: "hyp-api.mihoyo.com"
        }
    }
    public var launcherID: String {
        switch self {
        case .global: "VYTpXlbWo8"
        case .mainlandChina: "jGHBHlcOq1"
        }
    }
    public var sophonBuildHost: String {
        switch self {
        case .global: "sg-public-api.hoyoverse.com"
        case .mainlandChina: "downloader-api.mihoyo.com"
        }
    }
    /// Exact domains and their subdomains. yuanshen.com serves both editions.
    public var deliveryDomains: [String] {
        switch self {
        // Petit Planet's official builds deliver from autopatchos/autopatchcn.hygxbgd.com, Honkai Impact
        // 3rd's from autopatchglb.honkaiimpact3.com and autopatchcn.bh3.com.
        case .global: ["hoyoverse.com", "yuanshen.com", "starrails.com", "zenlesszonezero.com", "hygxbgd.com", "honkaiimpact3.com"]
        case .mainlandChina: ["mihoyo.com", "yuanshen.com", "bhsr.com", "juequling.com", "hygxbgd.com", "bh3.com"]
        }
    }
    /// Global art uses *.hoyoverse.com; CN art uses these two exact CDN hosts.
    public var artDomains: [String] {
        switch self {
        case .global: ["hoyoverse.com"]
        case .mainlandChina: ["launcher-webstatic.mihoyo.com", "fastcdn.mihoyo.com"]
        }
    }
    public func hypAPIURL(_ endpoint: String) -> URL {
        var components = URLComponents(string: "https://\(hypAPIHost)/hyp/hyp-connect/api/")!
        components.path += endpoint
        components.queryItems = [URLQueryItem(name: "launcher_id", value: launcherID)]
        return components.url!
    }
    public var sophonBuildURL: URL { URL(string: "https://\(sophonBuildHost)/downloader/sophon_chunk/api/getBuild")! }
}
