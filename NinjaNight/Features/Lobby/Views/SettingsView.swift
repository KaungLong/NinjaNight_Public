//
//  SettingsView.swift
//  NinjaNight
//
//  個人設定頁面 — 單螢幕顯示，無需滑動
//

import SwiftUI

// MARK: - SettingsView

struct SettingsView: View {
    
    // MARK: - Constants
    
    private enum Constants {
        static let avatarSize: CGFloat = 72
        static let avatarFontSize: CGFloat = 36
        static let editBadgeSize: CGFloat = 26
        static let achievementIconSize: CGFloat = 28
    }
    
    // MARK: - Properties
    
    @StateObject private var viewModel: SettingsViewModel
    @Environment(\.dismiss) private var dismiss
    
    // MARK: - Local State
    
    @State private var isEditingName = false
    @State private var editedName = ""
    @State private var showDeleteConfirmation = false
    @State private var showDeleteFinalConfirmation = false
    @State private var showAvatarPicker = false
    
    // MARK: - Callbacks
    
    var onSignOut: (() -> Void)?
    var onAccountDeleted: (() -> Void)?
    
    // MARK: - Initialization
    
    init(
        viewModel: SettingsViewModel,
        onSignOut: (() -> Void)? = nil,
        onAccountDeleted: (() -> Void)? = nil
    ) {
        self._viewModel = StateObject(wrappedValue: viewModel)
        self.onSignOut = onSignOut
        self.onAccountDeleted = onAccountDeleted
    }
    
    // MARK: - Body
    
    var body: some View {
        NavigationStack {
            ZStack {
                NNBackground()
                
                VStack(spacing: Spacing.sm) {
                    // — 頭像 + 暱稱區塊 —
                    profileHeader
                    
                    // — 戰績統計 —
                    statsRow
                    
                    // — 成就系統 —
                    achievementsRow
                    
                    Spacer()
                    
                    // — 底部按鈕 —
                    bottomActions
                }
                .padding(.horizontal, Spacing.screenPadding)
                .padding(.top, Spacing.sm)
                .padding(.bottom, Spacing.md)
            }
            .navigationTitle("個人設定")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
            }
        }
        .alert("確認刪除帳號？", isPresented: $showDeleteConfirmation) {
            Button("取消", role: .cancel) { }
            Button("我確定要刪除", role: .destructive) {
                showDeleteFinalConfirmation = true
            }
        } message: {
            Text("刪除帳號後，您的所有遊戲記錄、榮譽點數與個人資料將永久移除，無法恢復。")
        }
        .alert("最後確認", isPresented: $showDeleteFinalConfirmation) {
            Button("取消", role: .cancel) { }
            Button("永久刪除帳號", role: .destructive) {
                Task {
                    await viewModel.deleteAccount()
                    if viewModel.deleteError == nil {
                        dismiss()
                        onAccountDeleted?()
                    }
                }
            }
        } message: {
            Text("此操作不可撤銷。確定要永久刪除帳號嗎？")
        }
        .alert("錯誤", isPresented: .init(
            get: { viewModel.deleteError != nil },
            set: { if !$0 { viewModel.deleteError = nil } }
        )) {
            Button("確定", role: .cancel) { }
        } message: {
            Text(viewModel.deleteError ?? "")
        }
    }
    
    // MARK: - Profile Header (Avatar + Name)
    
    private var profileHeader: some View {
        VStack(spacing: Spacing.xs) {
            // 大頭貼
            ZStack(alignment: .bottomTrailing) {
                Circle()
                    .fill(Theme.backgroundTertiary)
                    .frame(width: Constants.avatarSize, height: Constants.avatarSize)
                    .overlay {
                        if let avatarEmoji = viewModel.user?.avatarEmoji, !avatarEmoji.isEmpty {
                            Text(avatarEmoji)
                                .font(.system(size: Constants.avatarFontSize))
                        } else {
                            Image(systemName: "person.fill")
                                .font(.system(size: Constants.avatarFontSize))
                                .foregroundStyle(Theme.textTertiary)
                        }
                    }
                    .overlay {
                        Circle()
                            .stroke(Theme.craneColor.opacity(0.4), lineWidth: 2)
                    }
                
                Button {
                    showAvatarPicker = true
                } label: {
                    Circle()
                        .fill(Theme.lotusColor)
                        .frame(width: Constants.editBadgeSize, height: Constants.editBadgeSize)
                        .overlay {
                            Image(systemName: "pencil")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(.white)
                        }
                }
            }
            
            // 暱稱（行內編輯）
            if isEditingName {
                HStack(spacing: Spacing.xs) {
                    TextField("輸入暱稱", text: $editedName)
                        .font(Typography.bodyMedium)
                        .foregroundStyle(Theme.textPrimary)
                        .padding(.horizontal, Spacing.sm)
                        .padding(.vertical, Spacing.xxs)
                        .background(Theme.backgroundTertiary)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .frame(maxWidth: 180)
                        .submitLabel(.done)
                        .onSubmit { saveName() }
                    
                    Button { saveName() } label: {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 22))
                            .foregroundStyle(Theme.success)
                    }
                    .disabled(editedName.trimmingCharacters(in: .whitespaces).isEmpty)
                    
                    Button { isEditingName = false } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 22))
                            .foregroundStyle(Theme.textTertiary)
                    }
                }
                
                if viewModel.isSavingName {
                    HStack(spacing: Spacing.xxs) {
                        ProgressView()
                            .tint(Theme.craneColor)
                            .scaleEffect(0.8)
                        Text("儲存中⋯")
                            .font(Typography.labelSmall)
                            .foregroundStyle(Theme.textTertiary)
                    }
                }
            } else {
                Button {
                    editedName = viewModel.user?.displayName ?? ""
                    isEditingName = true
                } label: {
                    HStack(spacing: Spacing.xxs) {
                        Text(viewModel.user?.displayName ?? "—")
                            .font(Typography.titleSmall)
                            .foregroundStyle(Theme.textPrimary)
                        Image(systemName: "pencil.circle")
                            .font(.system(size: 16))
                            .foregroundStyle(Theme.craneColor)
                    }
                }
                
                if let email = viewModel.user?.email, !email.isEmpty {
                    Text(email)
                        .font(Typography.labelSmall)
                        .foregroundStyle(Theme.textTertiary)
                }
            }
        }
        .sheet(isPresented: $showAvatarPicker) {
            AvatarPickerSheet(
                selectedEmoji: viewModel.user?.avatarEmoji ?? GameEmoji.ninja,
                onSelect: { emoji in
                    Task { await viewModel.updateAvatar(emoji: emoji) }
                }
            )
            .presentationDetents([.medium])
        }
    }
    
    // MARK: - Stats Row
    
    private var statsRow: some View {
        NNCard {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Label("戰績統計", systemImage: "chart.bar.fill")
                    .font(Typography.labelMedium)
                    .foregroundStyle(Theme.textSecondary)
                
                if let user = viewModel.user {
                    HStack(spacing: 0) {
                        StatCell(value: "\(user.totalGames)", label: "總場次", color: Theme.craneColor)
                        StatCell(value: "\(user.wins)", label: "勝場", color: Theme.success)
                        StatCell(value: user.winRateFormatted, label: "勝率", color: Theme.lotusColor)
                        StatCell(value: "\(user.honorPoints)", label: "榮譽", color: Theme.honorTokenColor)
                    }
                } else {
                    Text("尚無戰績")
                        .font(Typography.bodySmall)
                        .foregroundStyle(Theme.textTertiary)
                }
            }
        }
    }
    
    // MARK: - Achievements Row
    
    private var achievementsRow: some View {
        NNCard {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                HStack {
                    Label("成就系統", systemImage: "trophy.fill")
                        .font(Typography.labelMedium)
                        .foregroundStyle(Theme.textSecondary)
                    
                    Spacer()
                    
                    Text("開發中")
                        .font(Typography.labelSmall)
                        .foregroundStyle(Theme.textTertiary)
                        .padding(.horizontal, Spacing.xs)
                        .padding(.vertical, 2)
                        .background(Theme.backgroundTertiary)
                        .clipShape(Capsule())
                }
                
                HStack(spacing: Spacing.xs) {
                    achievementBadge(icon: GameEmoji.trophy, title: "初心者")
                    achievementBadge(icon: GameEmoji.swords, title: "百戰")
                    achievementBadge(icon: GameEmoji.ninja, title: "大師")
                    achievementBadge(icon: "👑", title: "傳說")
                }
            }
        }
    }
    
    // MARK: - Bottom Actions
    
    private var bottomActions: some View {
        VStack(spacing: Spacing.xs) {
            NNButton("登出", style: .ghost, icon: "rectangle.portrait.and.arrow.right") {
                dismiss()
                onSignOut?()
            }
            
            Button {
                showDeleteConfirmation = true
            } label: {
                HStack(spacing: Spacing.xxs) {
                    if viewModel.isDeletingAccount {
                        ProgressView()
                            .tint(Theme.error.opacity(0.6))
                            .scaleEffect(0.8)
                    } else {
                        Image(systemName: "trash")
                            .font(.system(size: 13))
                    }
                    Text("刪除帳號")
                        .font(Typography.labelSmall)
                }
                .foregroundStyle(Theme.error.opacity(0.6))
            }
            .disabled(viewModel.isDeletingAccount)
            .padding(.top, Spacing.xxs)
        }
    }
    
    // MARK: - Helper Views
    
    private func achievementBadge(icon: String, title: String) -> some View {
        VStack(spacing: 2) {
            Text(icon)
                .font(.system(size: Constants.achievementIconSize))
                .grayscale(1.0)
                .opacity(0.4)
            
            Text(title)
                .font(.system(size: 10))
                .foregroundStyle(Theme.textTertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Spacing.xxs)
        .background(Theme.backgroundTertiary.opacity(0.5))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
    
    // MARK: - Actions
    
    private func saveName() {
        let trimmed = editedName.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        Task {
            await viewModel.updateDisplayName(trimmed)
            isEditingName = false
        }
    }
}

// MARK: - StatCell

private struct StatCell: View {
    let value: String
    let label: String
    let color: Color
    
    var body: some View {
        VStack(spacing: 2) {
            Text(value)
                .font(Typography.titleSmall)
                .foregroundStyle(color)
            Text(label)
                .font(.system(size: 10))
                .foregroundStyle(Theme.textTertiary)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - AvatarPickerSheet

private struct AvatarPickerSheet: View {
    
    let selectedEmoji: String
    let onSelect: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    
    private let avatarOptions = [
        GameEmoji.ninja, "🧙‍♂️", "🧝‍♀️", "🧛", "🧟", "🦸",
        "🦹", "🧜‍♀️", "🧚", "🧞", "🧝", "🧙‍♀️",
        "👸", "🤴", "👩‍🚀", "👨‍🎤", "🤺", "💂",
        "👻", "👹", "👺", "🤖", "👽", "🥸"
    ]
    
    var body: some View {
        NavigationStack {
            ZStack {
                NNBackground()
                
                LazyVGrid(
                    columns: Array(repeating: GridItem(.flexible(), spacing: Spacing.sm), count: 6),
                    spacing: Spacing.sm
                ) {
                    ForEach(avatarOptions, id: \.self) { emoji in
                        Button {
                            onSelect(emoji)
                            dismiss()
                        } label: {
                            Text(emoji)
                                .font(.system(size: 32))
                                .frame(width: 52, height: 52)
                                .background(
                                    emoji == selectedEmoji
                                    ? Theme.craneColor.opacity(0.3)
                                    : Theme.backgroundTertiary
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                                .overlay {
                                    if emoji == selectedEmoji {
                                        RoundedRectangle(cornerRadius: 12)
                                            .stroke(Theme.craneColor, lineWidth: 2)
                                    }
                                }
                        }
                    }
                }
                .padding(.horizontal, Spacing.screenPadding)
            }
            .navigationTitle("選擇頭像")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("關閉") { dismiss() }
                        .foregroundStyle(Theme.textSecondary)
                }
            }
        }
    }
}
