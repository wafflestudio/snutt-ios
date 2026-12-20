//
//  AuthToken.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import Tagged

public enum RefreshTokenTag {}

/// Issues a new token pair. The server accepts each refresh token only once.
public typealias RefreshToken = Tagged<RefreshTokenTag, String>

public enum FCMTokenTag {}

/// The Firebase Cloud Messaging registration token that the server sends push notifications to.
public typealias FCMToken = Tagged<FCMTokenTag, String>
