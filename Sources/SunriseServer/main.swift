//
//  main.swift
//  SunriseServer
//
//  Sunrise-Server のエントリポイント。
//

import Foundation
import SunriseServerCore

do {
    try await SunriseServerApp.run()
} catch {
    FileHandle.standardError.write(Data("error: \(error)\n".utf8))
    exit(1)
}
