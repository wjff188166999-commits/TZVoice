import SwiftUI

struct ContentView: View {
    @AppStorage("pairId") private var pairId = "196015"
    @AppStorage("pairPassword") private var password = "557345"
    @StateObject private var dict = DictationController()

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("TZ语音")
                .font(.largeTitle.bold())
            Text("电脑端保持打开，说话后文字自动打到电脑光标处")
                .font(.footnote)
                .foregroundStyle(.secondary)

            GroupBox("电脑配对") {
                VStack(alignment: .leading, spacing: 10) {
                    TextField("6 位用户 ID", text: $pairId)
                        .keyboardType(.numberPad)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField("6 位配对密码", text: $password)
                        .keyboardType(.numberPad)
                }
                .padding(.top, 4)
            }

            Button {
                dict.toggle(pairId: pairId, password: password)
            } label: {
                HStack {
                    Spacer()
                    Image(systemName: dict.isListening ? "stop.circle.fill" : "mic.circle.fill")
                        .font(.system(size: 44))
                    Spacer()
                }
                .padding(.vertical, 18)
                .background(
                    RoundedRectangle(cornerRadius: 18)
                        .fill(dict.isListening ? Color.red : Color.accentColor)
                )
                .foregroundStyle(.white)
            }
            .disabled(dict.busy)
            .accessibilityLabel(dict.isListening ? "停止并上屏" : "开始说话")

            GroupBox("听到的内容") {
                Text(dict.transcript.isEmpty ? "…" : dict.transcript)
                    .frame(maxWidth: .infinity, minHeight: 72, alignment: .topLeading)
                    .padding(.top, 4)
            }

            Text(dict.status)
                .font(.footnote)
                .foregroundStyle(dict.status.hasPrefix("已上屏") ? Color.green : Color.secondary)

            Spacer()
        }
        .padding(20)
    }
}

#Preview {
    ContentView()
}
