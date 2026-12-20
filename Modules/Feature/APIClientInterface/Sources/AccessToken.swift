//
//  AccessToken.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import Tagged

public enum AccessTokenTag {}

/// The token sent as the `x-access-token` header.
public typealias AccessToken = Tagged<AccessTokenTag, String>
