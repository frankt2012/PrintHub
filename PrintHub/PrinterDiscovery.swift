import Darwin
import Foundation
import PrintHubKit

/// A Creality printer found on the local network.
struct DiscoveredPrinter: Identifiable, Hashable {
    let id: String
    let hostname: String
    let modelName: String
    let suffix: String?
    let host: String

    var suggestedName: String {
        if let suffix, !suffix.isEmpty {
            return "\(modelName) (\(suffix))"
        }
        return modelName
    }

    var subtitle: String {
        "\(modelName) · \(host)"
    }
}

/// Finds Creality printers by looking for Moonraker on port 4408 on the local
/// network, then reading the printer's hostname from `/printer/info`.
///
/// This deliberately does not use Bonjour: the K2 advertises a dynamic
/// `_Creality-<id>._udp` service type, which macOS blocks from a normal app
/// meta-query when the type is not declared in `NSBonjourServices`.
@MainActor
final class PrinterDiscovery: ObservableObject {
    @Published private(set) var printers: [DiscoveredPrinter] = []
    @Published private(set) var isSearching = false
    @Published private(set) var errorText: String?

    private var scanTask: Task<Void, Never>?

    func start() {
        guard !isSearching else { return }
        refresh()
    }

    func refresh() {
        scanTask?.cancel()
        isSearching = true
        errorText = nil
        printers = []

        scanTask = Task { [weak self] in
            await self?.scan()
        }
    }

    func stop() {
        scanTask?.cancel()
        scanTask = nil
        isSearching = false
    }

    private func scan() async {
        let hosts = Self.candidateHosts()
        guard !hosts.isEmpty else {
            errorText = "Couldn’t determine the local network. Enter the printer’s address below."
            isSearching = false
            return
        }

        let results = await withTaskGroup(of: DiscoveredPrinter?.self) { group in
            var found: [DiscoveredPrinter] = []
            var iterator = hosts.makeIterator()
            let maxConcurrent = 48
            var active = 0

            while active < maxConcurrent, let host = iterator.next() {
                group.addTask { await Self.probe(host: host) }
                active += 1
            }

            while active > 0 {
                guard let result = await group.next() else { break }
                active -= 1
                if let printer = result {
                    found.append(printer)
                }
                if !Task.isCancelled, let host = iterator.next() {
                    group.addTask { await Self.probe(host: host) }
                    active += 1
                }
            }

            return found
        }

        guard !Task.isCancelled else { return }

        printers = results.sorted {
            $0.suggestedName.localizedCaseInsensitiveCompare($1.suggestedName) == .orderedAscending
        }
        if printers.isEmpty {
            errorText = "No printers found. Make sure the printer is on the same network, or enter its address below."
        }
        isSearching = false
    }

    private nonisolated static let probeSession: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 0.5
        configuration.timeoutIntervalForResource = 0.8
        configuration.waitsForConnectivity = false
        configuration.httpMaximumConnectionsPerHost = 1
        return URLSession(configuration: configuration)
    }()

    private nonisolated static func probe(host: String) async -> DiscoveredPrinter? {
        guard let url = URL(string: "http://\(host):4408/printer/info") else {
            return nil
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 0.5
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData

        do {
            let (data, response) = try await probeSession.data(for: request)
            guard let http = response as? HTTPURLResponse,
                  http.statusCode == 200 else {
                return nil
            }

            let root = try JSONValue.decode(data)
            guard let hostname = root["result"]?["hostname"]?.stringValue,
                  !hostname.isEmpty else {
                return nil
            }

            let model = modelInfo(for: hostname)
            return DiscoveredPrinter(
                id: host,
                hostname: hostname,
                modelName: model.name,
                suffix: model.suffix,
                host: host
            )
        } catch {
            return nil
        }
    }

    private nonisolated static func modelInfo(for hostname: String) -> (name: String, suffix: String?) {
        let parts = hostname.split(separator: "-", maxSplits: 1).map(String.init)
        let raw = parts.first ?? hostname
        let suffix = parts.count > 1 ? parts[1] : nil

        let known: [String: String] = [
            "k2plus": "K2 Plus",
            "k2pro": "K2 Pro",
            "k2": "K2",
            "k1max": "K1 Max",
            "k1se": "K1 SE",
            "k1c": "K1C",
            "k1": "K1",
            "hi": "Creality Hi",
            "crealityhi": "Creality Hi",
            "ender3v3": "Ender 3 V3"
        ]

        return (known[raw.lowercased()] ?? "Creality Printer", suffix)
    }

    /// The local IPv4 /24s on physical/Wi-Fi interfaces, excluding loopback,
    /// link-local, VPN, and our own addresses.
    private nonisolated static func candidateHosts() -> [String] {
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let first = ifaddr else {
            return []
        }
        defer { freeifaddrs(ifaddr) }

        var ownAddresses = Set<String>()
        var subnets = Set<String>()

        for pointer in sequence(first: first, next: { $0.pointee.ifa_next }) {
            let flags = Int32(pointer.pointee.ifa_flags)
            guard flags & IFF_UP != 0,
                  flags & IFF_LOOPBACK == 0,
                  let namePointer = pointer.pointee.ifa_name else {
                continue
            }

            let name = String(cString: namePointer)
            guard name.hasPrefix("en") else { continue }

            guard let address = pointer.pointee.ifa_addr,
                  address.pointee.sa_family == UInt8(AF_INET) else {
                continue
            }

            var buffer = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            guard getnameinfo(
                address,
                socklen_t(address.pointee.sa_len),
                &buffer,
                socklen_t(buffer.count),
                nil,
                0,
                NI_NUMERICHOST
            ) == 0 else {
                continue
            }

            let ip = String(cString: buffer)
            let octets = ip.split(separator: ".")
            guard octets.count == 4 else { continue }
            guard !(octets[0] == "169" && octets[1] == "254") else { continue }

            ownAddresses.insert(ip)
            subnets.insert("\(octets[0]).\(octets[1]).\(octets[2])")
        }

        var hosts: [String] = []
        for subnet in subnets.sorted() {
            for lastOctet in 1...254 {
                let ip = "\(subnet).\(lastOctet)"
                if !ownAddresses.contains(ip) {
                    hosts.append(ip)
                }
            }
        }
        return hosts
    }
}
