import Foundation
import StarkitCore

struct Toolchain {
    let bun: URL
    let gleam: URL
}

extension Toolchain {
    private static let tools = ["bun", "gleam"]

    private static let keys = tools + ["editor"]

    static var home: URL {
        if let set = ProcessInfo.processInfo.environment["STARKIT_HOME"], !set.isEmpty {
            return URL(fileURLWithPath: set)
        }
        return FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".starkit")
    }

    static var overriddenHome: URL? {
        let usual = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".starkit")
        // Compared as standardized paths: `install.sh` exports `STARKIT_HOME=$HOME/.starkit`, the
        // usual home written the long way.
        return home.standardizedFileURL.path == usual.standardizedFileURL.path ? nil : home
    }

    static func resolve(home: URL = Toolchain.home) throws(Refusal) -> Toolchain {
        let overridden = overrides(in: home)
        let missing = tools.filter { overridden[$0] == nil }
        let reported = missing.isEmpty ? [:] : loginShellReport(for: missing)

        func locate(_ tool: String) throws(Refusal) -> URL {
            if let path = overridden[tool] {
                // Checked at launch instead of at first use: DESIGN.md §8 rank 5.
                guard FileManager.default.isExecutableFile(atPath: path) else {
                    throw Refusal(
                        "The Toolchain is misconfigured: starkit.toml points \(tool) at \(path), "
                            + "which is not an executable. Correct the path, or delete the line to "
                            + "let your login shell answer."
                    )
                }
                return URL(fileURLWithPath: path)
            }
            guard let path = reported[tool], !path.isEmpty else {
                throw Refusal(
                    "The Toolchain is incomplete: your login shell cannot find \(tool). Install "
                        + "it, or name its path in \(home.appendingPathComponent("starkit.toml").path)."
                )
            }
            return URL(fileURLWithPath: path)
        }

        return Toolchain(bun: try locate("bun"), gleam: try locate("gleam"))
    }

    private static func overrides(in home: URL) -> [String: String] {
        let file = home.appendingPathComponent("starkit.toml")
        guard let text = try? String(contentsOf: file, encoding: .utf8) else { return [:] }
        return Overrides.read(text, keys: keys)
    }

    static func editor(in home: URL) -> String? { overrides(in: home)["editor"] }

    /// `command -v` follows shims, functions and aliases, which a `PATH` search would miss.
    /// `|| true` so an absent tool still prints its name with an empty path.
    ///
    /// `-ilc`, because under `-lc` the login shell is not interactive and never reads `~/.zshrc`,
    /// where `~/.bun/bin` is added, and under `SMAppService` the app starts from a clean
    /// environment.
    ///
    /// The shell comes from the password database, because a login-launched app may have no
    /// `$SHELL`.
    private static func loginShellReport(for tools: [String]) -> [String: String] {
        // Not escaped, because the names are compile-time constants from `tools`, never user input.
        let script = tools
            .map { #"printf '%s\t%s\n' \#($0) "$(command -v \#($0) || true)""# }
            .joined(separator: "; ")

        let process = Process()
        process.executableURL = URL(fileURLWithPath: loginShell)
        process.arguments = ["-ilc", script]
        let output = Pipe()
        process.standardOutput = output
        // A noisy profile must not reach Starkit's own stderr.
        process.standardError = FileHandle.nullDevice

        do {
            try process.run()
        } catch {
            return [:]
        }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()

        var report: [String: String] = [:]
        for line in String(decoding: data, as: UTF8.self).split(separator: "\n") {
            let parts = line.split(separator: "\t", maxSplits: 1, omittingEmptySubsequences: false)
            guard parts.count == 2 else { continue }
            report[String(parts[0])] = String(parts[1]).trimmingCharacters(in: .whitespaces)
        }
        return report
    }

    private static var loginShell: String {
        guard let entry = getpwuid(getuid())?.pointee else { return "/bin/zsh" }
        let shell = String(cString: entry.pw_shell)
        return shell.isEmpty ? "/bin/zsh" : shell
    }
}
