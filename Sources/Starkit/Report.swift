import Foundation

/// stderr, never stdout: stdout carries the **Effects** and nothing else.
func report(_ line: String) {
    FileHandle.standardError.write(Data((line + "\n").utf8))
}
