//
//  RichTextView.swift
//  把富文本装配好，交给 Text 渲染。
//

import SwiftUI

struct RichTextView: View {
    let raw: String
    var size: CGFloat = 14

    var body: some View {
        Text(RichText.attributed(raw))
            .font(.system(size: size))
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
