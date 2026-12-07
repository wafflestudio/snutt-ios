//
//  SocialAuthURLHandler.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import FacebookCore
import GoogleSignIn
import KakaoSDKAuth
import UIKit

public enum SocialAuthURLHandler {
    /// Returns `true` if the URL belongs to a social login SDK.
    @MainActor
    public static func handle(_ url: URL) -> Bool {
        if AuthApi.isKakaoTalkLoginUrl(url) {
            _ = AuthController.handleOpenUrl(url: url)
            return true
        }
        if url.scheme?.hasPrefix("fb") == true {
            ApplicationDelegate.shared.application(
                UIApplication.shared,
                open: url,
                sourceApplication: nil,
                annotation: [UIApplication.OpenURLOptionsKey.annotation]
            )
            return true
        }
        if url.scheme?.contains("google") == true {
            GIDSignIn.sharedInstance.handle(url)
            return true
        }
        return false
    }
}
