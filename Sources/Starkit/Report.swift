import Foundation

/// Written to stderr, because stdout carries only the **Effects**.
func report(_ line: String) {
    FileHandle.standardError.write(Data((line + "\n").utf8))
}
