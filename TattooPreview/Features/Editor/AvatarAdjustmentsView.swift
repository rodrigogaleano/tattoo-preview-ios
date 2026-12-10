import SwiftUI

struct AvatarAdjustmentsView: View {
    @Binding var avatar: AvatarConfiguration

    var body: some View {
        Form {
            Section("Corpo") {
                Slider(value: $avatar.weight, in: AvatarConfiguration.weightRange) {
                    Text("Corpo")
                } minimumValueLabel: {
                    Text("Magro")
                } maximumValueLabel: {
                    Text("Corpulento")
                }
            }

            Section {
                Slider(value: height, in: AvatarConfiguration.heightRange) {
                    Text("Altura")
                } minimumValueLabel: {
                    Text(Self.centimeters(AvatarConfiguration.heightRange.lowerBound))
                } maximumValueLabel: {
                    Text(Self.centimeters(AvatarConfiguration.heightRange.upperBound))
                }
            } header: {
                LabeledContent("Altura", value: "\(Self.centimeters(avatar.height)) cm")
            } footer: {
                Text("Usada para medir as tatuagens em cm.")
            }

            Section("Tom de pele") {
                HStack {
                    ForEach(SkinTone.allCases, id: \.self) { tone in
                        toneButton(tone)
                    }
                }
            }
        }
    }

    /// Arredondada ao cm. Sem `step` no slider, que desenharia uma marca por cm.
    private var height: Binding<Float> {
        Binding {
            avatar.height
        } set: {
            avatar.height = ($0 * 100).rounded() / 100
        }
    }

    private static func centimeters(_ meters: Float) -> String {
        (meters * 100).formatted(.number.precision(.fractionLength(0)))
    }

    private func toneButton(_ tone: SkinTone) -> some View {
        let isSelected = avatar.skinTone == tone
        return Button {
            avatar.skinTone = tone
        } label: {
            Circle()
                .fill(Color(uiColor: tone.color))
                .overlay {
                    Circle().strokeBorder(isSelected ? Color.accentColor : .secondary.opacity(0.3),
                                          lineWidth: isSelected ? 3 : 1)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 40)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Tom \(tone.romanNumeral)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview {
    @Previewable @State var avatar = AvatarConfiguration()
    AvatarAdjustmentsView(avatar: $avatar)
}
