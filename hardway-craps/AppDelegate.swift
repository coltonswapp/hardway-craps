//
//  AppDelegate.swift
//  hardway-craps
//
//  Created by Colton Swapp on 12/22/25.
//

import UIKit
import FirebaseCore
import FirebaseFunctions

@main
class AppDelegate: UIResponder, UIApplicationDelegate {

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        FirebaseApp.configure()
        // To use local Functions emulator for debugging, uncomment below:
        // #if DEBUG
        // let emulatorHost = ProcessInfo.processInfo.environment["EMULATOR_HOST"] ?? "localhost"
        // Functions.functions().useEmulator(withHost: emulatorHost, port: 5001)
        // #endif
        return true
    }

    // Keep phone rotation scoped to the craps table; iPad retains all orientations.
    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        if window?.traitCollection.userInterfaceIdiom == .pad { return .all }
        let navigation = window?.rootViewController as? UINavigationController
        return navigation?.topViewController is CrapsGameplayViewController ? .allButUpsideDown : .portrait
    }

    // MARK: UISceneSession Lifecycle

    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        // Called when a new scene session is being created.
        // Use this method to select a configuration to create the new scene with.
        return UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
    }

    func application(_ application: UIApplication, didDiscardSceneSessions sceneSessions: Set<UISceneSession>) {
        // Called when the user discards a scene session.
        // If any sessions were discarded while the application was not running, this will be called shortly after application:didFinishLaunchingWithOptions.
        // Use this method to release any resources that were specific to the discarded scenes, as they will not return.
    }


}

