//
//  AttributedString+InlineViewReplacements.swift
//  RichText
//

import Foundation

extension AttributedString {
    /// Returns a copy in which each inline view's attachment character is replaced by the view's
    /// replacement text, the way copying from a ``TextView`` does. Views without a replacement are removed.
    ///
    /// Use this to build the replacement of a view that itself shows text with inline views, so
    /// copying it doesn't leave attachment characters (U+FFFC) for the nested views.
    public func replacingInlineViewsWithReplacements() -> AttributedString {
        runs.reduce(into: AttributedString()) { result, run in
            if let attachment = run[keyPath: \.inlineHostingAttachment] {
                result += attachment.replacement ?? AttributedString()
            } else {
                result += self[run.range]
            }
        }
    }
}
