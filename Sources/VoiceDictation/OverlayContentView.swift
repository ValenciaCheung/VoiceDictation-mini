import SwiftUI
import Combine

/// Renders the HUD pill differently for each DictationState.
struct OverlayContentView: View {
    @ObservedObject var stateStore: DictationStateStore
    @ObservedObject var audioRecorder: AudioRecorder

    var body: some View {
        HStack(spacing: 12) {
            iconView
                .frame(width: 30, height: 24)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.primary)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
        )
        .padding(4)
        .animation(.easeInOut(duration: 0.15), value: title)
    }

    @ViewBuilder private var iconView: some View {
        switch stateStore.state {
        case .recording:
            WaveformView(level: CGFloat(audioRecorder.audioLevel))
        case .transcribing:
            ProgressView().controlSize(.small)
        case .injecting:
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 18))
                .foregroundStyle(.green)
        case .done:
            Image(systemName: "doc.on.clipboard.fill")
                .font(.system(size: 16))
                .foregroundStyle(.blue)
        case .error:
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 16))
                .foregroundStyle(.orange)
        case .idle:
            EmptyView()
        }
    }

    private var title: String {
        switch stateStore.state {
        case .idle:         return ""
        case .recording:    return "Recording…"
        case .transcribing: return "Transcribing…"
        case .injecting:    return "Inserting text"
        case .done:         return "Copied to clipboard"
        case .error:        return "Error"
        }
    }

    private var subtitle: String? {
        switch stateStore.state {
        case .injecting(let text): return text
        case .done(let text):      return "\(text)  ·  ⌥Space to dismiss"
        case .error(let message):  return message
        default:                   return nil
        }
    }
}

/// Five bars whose heights are independent sine waves modulated by the live mic
/// level, animated at 30fps with a small baseline pulse at rest.
struct WaveformView: View {
    var level: CGFloat

    @State private var phase: Double = 0
    private let bars = 5
    private let timer = Timer.publish(every: 1.0 / 30.0, on: .main, in: .common).autoconnect()

    var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<bars, id: \.self) { i in
                Capsule()
                    .fill(Color.red)
                    .frame(width: 3, height: barHeight(i))
            }
        }
        .frame(height: 24)
        .onReceive(timer) { _ in phase += 0.22 }
    }

    private func barHeight(_ index: Int) -> CGFloat {
        let frequency = 1.0 + Double(index) * 0.35
        let phaseOffset = Double(index) * 0.7
        let sine = (sin(phase * frequency + phaseOffset) + 1) / 2
        let amplitude = max(0.1, Double(level))
        return CGFloat(5 + sine * amplitude * 24)
    }
}
