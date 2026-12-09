//
//  SocialAuthURLHandler.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import Foundation
import GoogleSignIn
import KakaoSDKAuth

public enum SocialAuthURLHandler {
    /// Returns `true` if the URL belongs to a social login SDK.
    @MainActor
    public static func handle(_ url: URL) -> Bool {
        if AuthApi.isKakaoTalkLoginUrl(url) {
            _ = AuthController.handleOpenUrl(url: url)
            return true
        }
        if url.scheme?.contains("google") == true {
            GIDSignIn.sharedInstance.handle(url)
            return true
        }
        return false
    }
}
