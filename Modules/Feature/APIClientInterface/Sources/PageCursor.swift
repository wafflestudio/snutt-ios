//
//  PageCursor.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import Tagged

public enum PageCursorTag {}

/// Where a page of a list ended. The server issues it, and takes it back to return the next page.
public typealias PageCursor = Tagged<PageCursorTag, String>
