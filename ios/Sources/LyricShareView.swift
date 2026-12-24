import SwiftUI
import UIKit

/// 卡片背景风格
enum LyricCardTheme: String, CaseIterable, Identifiable {
    case artworkBlur = "封面模糊"
    case dark = "暗夜黑"
    case light = "简约白"

    var id: String { rawValue }
}

/// 歌词多选与分享主视图
struct LyricShareView: View {
    let trackTitle: String
    let artistName: String
    let artworkImage: UIImage? // 注意：必须传入已加载好的 UIImage，ImageRenderer 无法渲染 AsyncImage
    let lyrics: [String]

    @Environment(\.dismiss) private var dismiss
    @State private var selectedIndices: Set<Int> = []
    @State private var selectedTheme: LyricCardTheme = .artworkBlur
    @State private var renderedImage: UIImage?
    @State private var showShareSheet = false

    private let maxSelection = 5

    /// 按歌词原顺序排列的已选行
    private var selectedLines: [String] {
        selectedIndices.sorted().compactMap { index in
            lyrics.indices.contains(index) ? lyrics[index] : nil
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // 顶部：实时预览区域（有选中歌词时展开）
                if !selectedLines.isEmpty {
                    ScrollView(.vertical, showsIndicators: false) {
                        LyricCardView(
                            trackTitle: trackTitle,
                            artistName: artistName,
                            artworkImage: artworkImage,
                            lines: selectedLines,
                            theme: selectedTheme
                        )
                        .scaleEffect(0.85)
                        .padding(.vertical, -12)
                    }
                    .frame(maxHeight: 260)
                    .background(Color(.systemGroupedBackground))

                    // 风格切换栏
                    Picker("卡片风格", selection: $selectedTheme) {
                        ForEach(LyricCardTheme.allCases) { theme in
                            Text(theme.rawValue).tag(theme)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal)
                    .padding(.vertical, 8)
                    .background(Color(.systemGroupedBackground))

                    Divider()
                }

                // 中部：歌词多选列表
                List {
                    ForEach(Array(lyrics.enumerated()), id: \.offset) { index, line in
                        let isSelected = selectedIndices.contains(index)
                        Button {
                            toggleSelection(index)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(isSelected ? Color.accentColor : .secondary)
                                    .font(.title3)

                                Text(line)
                                    .font(.body)
                                    .foregroundStyle(isSelected ? .primary : .secondary)
                                    .fontWeight(isSelected ? .semibold : .regular)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .listStyle(.plain)
            }
            .navigationTitle("选择歌词 (\(selectedIndices.count)/\(maxSelection))")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("分享图片") {
                        renderAndShare()
                    }
                    .bold()
                    .disabled(selectedLines.isEmpty)
                }
            }
            .sheet(isPresented: $showShareSheet) {
                if let image = renderedImage {
                    ActivityShareSheet(items: [image])
                        .presentationDetents([.medium, .large])
                }
            }
        }
    }

    private func toggleSelection(_ index: Int) {
        if selectedIndices.contains(index) {
            selectedIndices.remove(index)
        } else if selectedIndices.count < maxSelection {
            selectedIndices.insert(index)
        }
    }

    /// 使用 ImageRenderer 将 SwiftUI 视图渲染为高清 UIImage
    @MainActor
    private func renderAndShare() {
        let card = LyricCardView(
            trackTitle: trackTitle,
            artistName: artistName,
            artworkImage: artworkImage,
            lines: selectedLines,
            theme: selectedTheme
        )

        let renderer = ImageRenderer(content: card)
        renderer.scale = 3.0 // 3x 导出，保证文字和封面在朋友圈/微信里依然锐利

        if let uiImage = renderer.uiImage {
            self.renderedImage = uiImage
            self.showShareSheet = true
        }
    }
}

/// 实际用于导出的歌词海报卡片视图
struct LyricCardView: View {
    let trackTitle: String
    let artistName: String
    let artworkImage: UIImage?
    let lines: [String]
    let theme: LyricCardTheme

    private var textColor: Color {
        theme == .light ? .black : .white
    }

    private var secondaryTextColor: Color {
        theme == .light ? .black.opacity(0.6) : .white.opacity(0.75)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            // 顶部：封面 + 歌名歌手
            HStack(spacing: 14) {
                if let artworkImage {
                    Image(uiImage: artworkImage)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 56, height: 56)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .shadow(color: .black.opacity(0.25), radius: 6, y: 3)
                } else {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.gray.opacity(0.3))
                        .frame(width: 56, height: 56)
                        .overlay {
                            Image(systemName: "music.note")
                                .foregroundStyle(secondaryTextColor)
                        }
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(trackTitle)
                        .font(.headline)
                        .foregroundStyle(textColor)
                        .lineLimit(2)
                    Text(artistName)
                        .font(.subheadline)
                        .foregroundStyle(secondaryTextColor)
                        .lineLimit(1)
                }
            }

            // 中部：选中的歌词正文
            VStack(alignment: .leading, spacing: 12) {
                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                    Text(line)
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundStyle(textColor)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.vertical, 4)

            // 底部：轻量水印
            HStack {
                Image(systemName: "waveform")
                Text("YouTube Music")
                    .font(.caption.weight(.medium))
            }
            .foregroundStyle(secondaryTextColor.opacity(0.8))
        }
        .padding(28)
        .frame(width: 360, alignment: .leading)
        .background(cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    @ViewBuilder
    private var cardBackground: some View {
        switch theme {
        case .artworkBlur:
            ZStack {
                if let artworkImage {
                    Image(uiImage: artworkImage)
                        .resizable()
                        .scaledToFill()
                        .blur(radius: 35)
                        .scaleEffect(1.3)
                        .overlay(Color.black.opacity(0.45))
                } else {
                    LinearGradient(
                        colors: [Color(white: 0.18), Color(white: 0.08)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                }
            }
        case .dark:
            LinearGradient(
                colors: [Color(red: 0.12, green: 0.12, blue: 0.14), Color(red: 0.05, green: 0.05, blue: 0.07)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .light:
            Color(red: 0.96, green: 0.96, blue: 0.97)
        }
    }
}

/// 封装系统分享面板（支持直接存相册、发微信/朋友圈）
struct ActivityShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
