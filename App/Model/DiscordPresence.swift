// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation

/// Discord Rich Presence over Discord's local IPC socket (`$TMPDIR/discord-ipc-N`): shows the
/// game being played and for how long. Opt-in; nothing is sent anywhere but the local Discord app.
final class DiscordPresence: @unchecked Sendable {
    /// The Discord application's ID, entered in Settings (Discord Developer Portal → Applications).
    static var clientID: String { UserDefaults.standard.string(forKey: "discordApplicationID")?.trimmingCharacters(in: .whitespaces) ?? "" }
    static var enabled: Bool { UserDefaults.standard.bool(forKey: "discordPresence") && clientID.allSatisfy(\.isNumber) && !clientID.isEmpty }
    private let queue = DispatchQueue(label: "gachapon.discord-presence")
    private var socket: Int32 = -1
    /// The game being played (main thread), so turning the setting on mid-game shows it right away.
    private var playing: (game: String, start: Date)?

    func started(game: String) { playing = (game, .now); refresh() }
    func ended() { playing = nil; clear() }
    /// Applies the current setting: shows the running game when enabled, clears it otherwise.
    func refresh() {
        if let playing, Self.enabled { show(game: playing.game, since: playing.start) } else { clear() }
    }

    /// Frame: little-endian opcode and length, then UTF-8 JSON.
    static func frame(op: UInt32, json: [String: Any]) -> Data? {
        guard let body = try? JSONSerialization.data(withJSONObject: json) else { return nil }
        var data = Data()
        withUnsafeBytes(of: op.littleEndian) { data.append(contentsOf: $0) }
        withUnsafeBytes(of: UInt32(body.count).littleEndian) { data.append(contentsOf: $0) }
        return data + body
    }

    static func activity(game: String, since start: Date, pid: Int32) -> [String: Any] {
        ["cmd": "SET_ACTIVITY", "nonce": UUID().uuidString, "args": ["pid": Int(pid), "activity": [
            "details": game, "state": "Playing on Mac with Gachapon",
            "timestamps": ["start": Int(start.timeIntervalSince1970)],
        ] as [String: Any]] as [String: Any]]
    }

    func show(game: String, since start: Date) {
        guard Self.enabled else { return }
        queue.async { [self] in
            guard connect(), let data = Self.frame(op: 1, json: Self.activity(game: game, since: start, pid: getpid())) else { return }
            if !send(data) { disconnect() }
        }
    }

    func clear() {
        queue.async { [self] in
            guard socket >= 0 else { return }
            let json: [String: Any] = ["cmd": "SET_ACTIVITY", "nonce": UUID().uuidString, "args": ["pid": Int(getpid())]]
            if let data = Self.frame(op: 1, json: json) { _ = send(data) }
            disconnect()
        }
    }

    private func connect() -> Bool {
        if socket >= 0 { return true }
        let base = ProcessInfo.processInfo.environment["TMPDIR"] ?? NSTemporaryDirectory()
        for index in 0..<10 {
            let path = (base as NSString).appendingPathComponent("discord-ipc-\(index)")
            let fd = Darwin.socket(AF_UNIX, SOCK_STREAM, 0)
            guard fd >= 0 else { return false }
            var address = sockaddr_un(); address.sun_family = sa_family_t(AF_UNIX)
            let bytes = Array(path.utf8)
            guard bytes.count < MemoryLayout.size(ofValue: address.sun_path) else { Darwin.close(fd); continue }
            withUnsafeMutableBytes(of: &address.sun_path) { buffer in
                buffer.copyBytes(from: bytes); buffer[bytes.count] = 0
            }
            let connected = withUnsafePointer(to: &address) {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { Darwin.connect(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
            }
            guard connected == 0 else { Darwin.close(fd); continue }
            var noSigPipe: Int32 = 1
            setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &noSigPipe, socklen_t(MemoryLayout<Int32>.size))
            socket = fd
            guard let hello = Self.frame(op: 0, json: ["v": 1, "client_id": Self.clientID]), send(hello), receive() else {
                disconnect(); return false
            }
            return true
        }
        return false
    }

    private func send(_ data: Data) -> Bool {
        data.withUnsafeBytes { buffer in
            var offset = 0
            while offset < buffer.count {
                let written = Darwin.write(socket, buffer.baseAddress! + offset, buffer.count - offset)
                if written <= 0 { return false }
                offset += written
            }
            return true
        }
    }

    /// Reads one reply frame (the READY event after the handshake).
    private func receive() -> Bool {
        var header = [UInt8](repeating: 0, count: 8)
        guard Darwin.read(socket, &header, 8) == 8 else { return false }
        let length = Int(UInt32(header[4]) | UInt32(header[5]) << 8 | UInt32(header[6]) << 16 | UInt32(header[7]) << 24)
        guard length < 1 << 20 else { return false }
        var body = [UInt8](repeating: 0, count: length), got = 0
        while got < length {
            let n = body.withUnsafeMutableBytes { Darwin.read(socket, $0.baseAddress! + got, length - got) }
            if n <= 0 { return false }
            got += n
        }
        let opcode = UInt32(header[0]) | UInt32(header[1]) << 8
        return opcode == 1
    }

    private func disconnect() {
        if socket >= 0 { Darwin.close(socket) }
        socket = -1
    }
}
