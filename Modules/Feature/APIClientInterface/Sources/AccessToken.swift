//
//  AccessToken.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import Tagged

public enum AccessTokenTag {}

/// The JWT sent as the `Authorization: Bearer` header. The server accepts it for a limited time (2 hours as of
/// writing). After that, the app trades the refresh token for a new one.
public typealias AccessToken = Tagged<AccessTokenTag, String>
