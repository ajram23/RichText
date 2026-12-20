//
//  TextAttributeTests.swift
//  RichText
//

#if canImport(AppKit)

import AppKit
import SwiftUI
import Testing

import RichText

@Suite("Text attributes on AppKit")
struct TextAttributeTests {
    /// Resolves content the way a ``TextView`` does, then bridges it so AppKit attributes can be read.
    @MainActor
    private func resolved(_ attributedString: AttributedString, lineSpacing: CGFloat = 0) throws -> NSAttributedString {
        var environment = EnvironmentValues()
        environment.lineSpacing = lineSpacing
        let result = TextContent(.attributedString(attributedString)).attributedString(environmentValues: environment)
        return try NSAttributedString(result, including: \.appKit)
    }

    private func string(_ text: String, _ attributes: [NSAttributedString.Key: Any]) -> AttributedString {
        AttributedString(text, attributes: AttributeContainer(attributes))
    }

    @Test("Applies the environment line spacing to text that has its own paragraph style")
    @MainActor
    func lineSpacingFillsContentParagraphStyle() throws {
        let contentStyle = NSMutableParagraphStyle()
        contentStyle.paragraphSpacing = 8
        let output = try resolved(string("Line one", [.paragraphStyle: contentStyle]), lineSpacing: 12)

        let style = try #require(output.attribute(.paragraphStyle, at: 0, effectiveRange: nil) as? NSParagraphStyle)
        #expect(style.lineSpacing == 12)
        #expect(style.paragraphSpacing == 8)
    }

    @Test("Keeps a line spacing the content sets itself")
    @MainActor
    func contentLineSpacingWins() throws {
        let contentStyle = NSMutableParagraphStyle()
        contentStyle.lineSpacing = 2
        let output = try resolved(string("Line one", [.paragraphStyle: contentStyle]), lineSpacing: 12)

        let style = try #require(output.attribute(.paragraphStyle, at: 0, effectiveRange: nil) as? NSParagraphStyle)
        #expect(style.lineSpacing == 2)
    }

    @Test("Renders strong emphasis in the bold weight for every system font weight", arguments: [
        NSFont.Weight.ultraLight, .thin, .light, .regular, .medium,
    ])
    @MainActor
    func strongEmphasisIsBold(weight: NSFont.Weight) throws {
        var text = string("bold", [.font: NSFont.systemFont(ofSize: 13, weight: weight)])
        text.inlinePresentationIntent = .stronglyEmphasized
        let output = try resolved(text)

        let font = try #require(output.attribute(.font, at: 0, effectiveRange: nil) as? NSFont)
        let fontWeight = try #require((CTFontCopyTraits(font) as NSDictionary)[kCTFontWeightTrait] as? CGFloat)
        #expect(font.fontDescriptor.symbolicTraits.contains(.bold))
        #expect(fontWeight >= NSFont.Weight.bold.rawValue)
        #expect(font.pointSize == 13)
    }

    @Test("Keeps italic when strong emphasis changes a light face's weight")
    @MainActor
    func strongEmphasisKeepsItalic() throws {
        var text = string("both", [.font: NSFont.systemFont(ofSize: 13, weight: .light)])
        text.inlinePresentationIntent = [.stronglyEmphasized, .emphasized]
        let output = try resolved(text)

        let traits = try #require(output.attribute(.font, at: 0, effectiveRange: nil) as? NSFont).fontDescriptor.symbolicTraits
        #expect(traits.contains(.bold))
        #expect(traits.contains(.italic))
    }

    @Test("Draws links with their own color and underline instead of AppKit's link attributes")
    @MainActor
    func textViewKeepsLinkAttributes() throws {
        let hosting = NSHostingView(rootView: TextView { "A link" }.frame(width: 200))
        let window = NSWindow(contentRect: NSRect(x: -9000, y: -9000, width: 200, height: 100), styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = hosting
        hosting.layoutSubtreeIfNeeded()

        func textViews(in view: NSView) -> [NSTextView] {
            (view as? NSTextView).map { [$0] } ?? view.subviews.flatMap(textViews)
        }
        let textView = try #require(textViews(in: hosting).first)
        let linkAttributes = textView.linkTextAttributes ?? [:]
        #expect(linkAttributes[.underlineStyle] == nil)
        #expect(linkAttributes[.foregroundColor] == nil)
        #expect(linkAttributes[.cursor] != nil)
    }

    @Test("Copies inline views as their replacement text, without word joiners")
    @MainActor
    func copiedTextDropsWordJoiners() throws {
        let hosting = NSHostingView(rootView: TextView {
            "Read "
            InlineView(id: "icon", replacement: AttributedString()) { Image(systemName: "globe") }
            "\u{2060}the docs"
        }.frame(width: 300))
        let window = NSWindow(contentRect: NSRect(x: -9000, y: -9000, width: 300, height: 100), styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = hosting
        hosting.layoutSubtreeIfNeeded()

        func textViews(in view: NSView) -> [NSTextView] {
            (view as? NSTextView).map { [$0] } ?? view.subviews.flatMap(textViews)
        }
        let textView = try #require(textViews(in: hosting).first)
        textView.selectAll(nil)
        let copied = textView.attributedSubstring(forProposedRange: textView.selectedRange(), actualRange: nil)?.string

        #expect(copied == "Read the docs")
    }

    @Test("Leaves right-clicks to an enclosing SwiftUI context menu")
    @MainActor
    func rightClickShowsEnclosingContextMenu() throws {
        let hosting = NSHostingView(rootView: TextView { "Some message text" }
            .contextMenu { Button("Copy message") {} }
            .frame(width: 300))
        let window = NSWindow(contentRect: NSRect(x: 200, y: 200, width: 300, height: 80), styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = hosting
        hosting.layoutSubtreeIfNeeded()

        func textViews(in view: NSView) -> [NSTextView] {
            (view as? NSTextView).map { [$0] } ?? view.subviews.flatMap(textViews)
        }
        let textView = try #require(textViews(in: hosting).first)
        // Resolve the menu the way a right-click does: the hit view first, then up the responder chain.
        let point = hosting.convert(NSPoint(x: textView.bounds.midX, y: textView.bounds.midY), from: textView)
        let event = try #require(NSEvent.mouseEvent(
            with: .rightMouseDown, location: hosting.convert(point, to: nil), modifierFlags: [], timestamp: 0,
            windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1
        ))
        var responder: NSResponder? = hosting.hitTest(point)
        var menu: NSMenu?
        while let current = responder, menu == nil {
            menu = (current as? NSView)?.menu(for: event)
            responder = current.nextResponder
        }

        #expect(menu?.items.map(\.title) == ["Copy message"])
    }

    @Test("Replaces inline views with their replacement text")
    @MainActor
    func replacesInlineViews() throws {
        let content = TextContent {
            "Before "
            InlineView(id: "icon", replacement: AttributedString("[icon]")) { Image(systemName: "globe") }
            InlineView(id: "empty", replacement: nil) { Image(systemName: "globe") }
            " after"
        }
        let combined = content.fragments.reduce(into: AttributedString()) { $0 += $1.asAttributedString() }

        #expect(String(combined.replacingInlineViewsWithReplacements().characters) == "Before [icon] after")
    }
}

#endif
