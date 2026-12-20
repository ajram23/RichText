//
//  _TextView_AppKit.swift
//  RichText
//
//  Created by Yanan Li on 2025/8/24.
//

#if canImport(AppKit)
import SwiftUI

struct _TextView_AppKit: NSViewRepresentable {
    var content: TextContent
    
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    
    func makeNSView(context: Context) -> InlineAttachmentTextView {
        let textView = InlineAttachmentTextView(
            usingTextLayoutManager: context.environment.usesTextLayoutManager
        )
        textView.drawsBackground = false
        textView.delegate = context.coordinator.self
        
        // Behavior
        textView.isEditable = false
        textView.usesAdaptiveColorMappingForDarkAppearance = true
        // Link text keeps the color and underline from its own attributes; only the link cursor applies on top.
        textView.linkTextAttributes = textView.linkTextAttributes?.filter { $0.key == .cursor }
        
        // Sizing
        textView.textContainerInset = .zero
        textView.setContentHuggingPriority(.required, for: .vertical)
        textView.isVerticallyResizable = false
        textView.isHorizontallyResizable = false
        if let textContainer = textView.textContainer {
            textContainer.widthTracksTextView = true
            textContainer.heightTracksTextView = false
            textContainer.lineFragmentPadding = .zero
        }
        
        return textView
    }
    
    func updateNSView(_ textView: InlineAttachmentTextView, context: Context) {
        context.coordinator.parent = self

        let configuration = TextViewRenderConfiguration(context: context)
        TextAttributeConverter.mergeRenderConfigurationIntoTextView(
            textView,
            configuration: configuration
        )
        textView.applyAttributedStringPreservingAttachments(
            content.attributedString(configuration: configuration)
        )
    }
    
    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: _TextView_AppKit

        init(_ parent: _TextView_AppKit) {
            self.parent = parent
        }

        // The text view is read-only, so it offers no menu of its own; the right-click goes up the
        // responder chain and a `.contextMenu` on an enclosing SwiftUI view shows, as it does for `Text`.
        func textView(_ view: NSTextView, menu: NSMenu, for event: NSEvent, at charIndex: Int) -> NSMenu? {
            nil
        }
    }
}
#endif
