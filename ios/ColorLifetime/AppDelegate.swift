internal import Expo
import React
import ReactAppDependencyProvider

@main
class AppDelegate: ExpoAppDelegate, ExpoReactNativeFactoryProvider {
  var window: UIWindow?

  var reactNativeDelegate: ExpoReactNativeFactoryDelegate?
  var reactNativeFactory: RCTReactNativeFactory?

  public override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
  ) -> Bool {
    SlowPNG.start()
    let delegate = ReactNativeDelegate()
    let factory = ExpoReactNativeFactory(delegate: delegate)
    delegate.dependencyProvider = RCTAppDependencyProvider()

    reactNativeDelegate = delegate
    reactNativeFactory = factory

    // The window is created and React Native is started by `SceneDelegate` under the
    // scene-based life cycle (required by the iOS 27 SDK).
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}

class ReactNativeDelegate: ExpoReactNativeFactoryDelegate {
  // Extension point for config-plugins

  override func sourceURL(for bridge: RCTBridge) -> URL? {
    // needed to return the correct URL for expo-dev-client.
    bridge.bundleURL ?? bundleURL()
  }

  override func bundleURL() -> URL? {
#if DEBUG
    return RCTBundleURLProvider.sharedSettings().jsBundleURL(forBundleRoot: ".expo/.virtual-metro-entry")
#else
    return Bundle.main.url(forResource: "main", withExtension: "jsbundle")
#endif
  }
}

import Network
import UIKit

// A loopback-only test fixture. It does not trigger a reload or access any RN module.
private enum SlowPNG {
  private static var listener: NWListener?
  private static var boots = 0
  private static let zero = ProcessInfo.processInfo.systemUptime
  private static let mode = ProcessInfo.processInfo.environment["PNG_TEST"] ?? "manual"
  private static func note(_ event: String) {
    let elapsed = Int((ProcessInfo.processInfo.systemUptime - zero) * 1000)
    FileHandle.standardOutput.write(Data("PNG_TEST +\(elapsed)ms \(event)\n".utf8))
  }

  static func start() {
    _ = zero
    let parameters = NWParameters.tcp
    parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: 48763)
    parameters.allowLocalEndpointReuse = true
    do {
      let server = try NWListener(using: parameters)
      listener = server
      server.newConnectionHandler = { connection in
        connection.start(queue: .main)
        receive(connection, Data())
      }
      server.stateUpdateHandler = { state in
        if case .ready = state { note("ready os=\(UIDevice.current.systemVersion) mode=\(mode)") }
        if case .failed = state { note("listen failed") }
      }
      server.start(queue: .main)
    } catch { note("listen failed") }
  }

  private static func receive(_ conn: NWConnection, _ prior: Data) {
    conn.receive(minimumIncompleteLength: 1, maximumLength: 16384) { data,_,done,err in
      guard let data, err == nil else { conn.cancel(); return }
      let all = prior + data
      let request = String(decoding: all, as: UTF8.self)
      if !request.contains("\r\n\r\n") {
        if done || all.count > 16384 { conn.cancel() } else { receive(conn, all) }
        return
      }
      let fields = request.split(separator:" ")
      guard fields.count > 1, fields[0] == "GET" else { conn.cancel(); return }
      switch fields[1] {
      case "/boot":
        boots += 1
        note("js boot=\(boots)")
        let command = boots == 1 ? (mode == "control" ? "control" : (["reload", "bad", "early"].contains(mode) ? "test" : "manual")) : "manual"
        send(conn, Data(command.utf8), "text/plain")
      case "/red":
        note("js resolved red")
        send(conn, Data("ok".utf8), "text/plain")
      case "/slow.png":
        note("png requested")
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let png = UIGraphicsImageRenderer(size: CGSize(width:48, height:48),format: format).pngData { c in
          UIColor.red.setFill()
          c.fill(CGRect(x:0, y:0, width:48, height:48))
        }
        let bytes = mode == "bad" ? Data("invalid".utf8) : png
        DispatchQueue.main.asyncAfter(deadline:.now() + (mode == "early" ? 0.0 : 3.0)) {
          note("response bytes=\(bytes.count) boot=\(boots)")
          send(conn,bytes,"image/png")
          DispatchQueue.main.asyncAfter(deadline:.now()+2.0) { note("survived boot=\(boots)") }
        }
      default: conn.cancel()
      }
    }
  }

  private static func send(_ conn: NWConnection, _ payload: Data, _ mime: String) {
    let header = "HTTP/1.1 200 OK\r\nContent-Type: \(mime)\r\nCache-Control: no-store\r\nContent-Length: \(payload.count)\r\nConnection: close\r\n\r\n"
    conn.send(content: Data(header.utf8)+payload,completion:.contentProcessed { err in
      if mime=="image/png" { note(err == nil ? "image sent" : "image send failed") }
      conn.cancel()
    })
  }
}
