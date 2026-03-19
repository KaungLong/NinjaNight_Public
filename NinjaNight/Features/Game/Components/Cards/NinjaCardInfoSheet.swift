//
//  NinjaCardInfoSheet.swift
//  NinjaNight
//
//  共用忍者牌資訊 Sheet（行動/效果彈窗使用）
//

import SwiftUI

struct NinjaCardInfoSheet: View {
    let card: NinjaCard
    let onClose: () -> Void

    var body: some View {
        NavigationView {
            VStack(spacing: Spacing.lg) {
                VStack(spacing: Spacing.sm) {
                    Text(card.type.emoji)
                        .font(.system(size: 56))

                    Text(card.type.displayName)
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(card.type.themeColor)

                    if card.number > 0 {
                        Text("編號 #\(card.number)")
                            .font(.subheadline)
                            .foregroundColor(Theme.textSecondary)
                    }
                }

                VStack(alignment: .leading, spacing: Spacing.sm) {
                    Text("效果說明")
                        .font(.headline)
                        .foregroundColor(Theme.textPrimary)

                    Text(card.effectDescription)
                        .font(.body)
                        .foregroundColor(Theme.textSecondary)
                        .multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal)

                Spacer()
            }
            .padding(.top, Spacing.lg)
            .background(Theme.backgroundPrimary)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("關閉", action: onClose)
                }
            }
        }
        .presentationDetents([.medium])
    }
}
