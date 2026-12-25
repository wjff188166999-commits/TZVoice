import AVFoundation
import Foundation
import Speech

@MainActor
final class DictationController: ObservableObject {
    @Published var isListening = false
    @Published var transcript = ""
    @Published var status = "点一下开始说话，说完再点一下上屏"
    @Published var busy = false

    private let recognizer: SFSpeechRecognizer? = SFSpeechRecognizer(locale: Locale(identifier: "zh-CN"))
    private let audioEngine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var didFinish = false

    func toggle(pairId: String, password: String) {
        if isListening {
            finishAndSend(pairId: pairId, password: password)
        } else {
            start()
        }
    }

    private func start() {
        guard !busy else { return }
        transcript = ""
        didFinish = false
        SFSpeechRecognizer.requestAuthorization { speechStatus in
            DispatchQueue.main.async {
                guard speechStatus == .authorized else {
                    self.status = "没有语音识别权限：设置 → TZ语音 → 打开「语音识别」"
                    return
                }
                AVAudioApplication.requestRecordPermission { micOk in
                    DispatchQueue.main.async {
                        guard micOk else {
                            self.status = "没有麦克风权限：设置 → TZ语音 → 打开「麦克风」"
                            return
                        }
                        self.beginListening()
                    }
                }
            }
        }
    }

    private func beginListening() {
        guard let recognizer, recognizer.isAvailable else {
            status = "语音识别暂不可用，请稍后再试"
            return
        }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setActive(true, options: .notifyOthersOnDeactivation)

            let req = SFSpeechAudioBufferRecognitionRequest()
            req.shouldReportPartialResults = true
            if recognizer.supportsOnDeviceRecognition {
                req.requiresOnDeviceRecognition = false
            }
            request = req

            let input = audioEngine.inputNode
            let format = input.outputFormat(forBus: 0)
            input.removeTap(onBus: 0)
            input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
                req.append(buffer)
            }

            audioEngine.prepare()
            try audioEngine.start()

            isListening = true
            status = "正在听…说完再点一下"

            task = recognizer.recognitionTask(with: req) { [weak self] result, error in
                DispatchQueue.main.async {
                    guard let self, !self.didFinish else { return }
                    if let result {
                        self.transcript = result.bestTranscription.formattedString
                    }
                    if error != nil {
                        // 系统在长时间无语音或音频会话中断时会回调错误，这里只做收尾
                        if self.isListening { self.stopAudio() }
                    }
                }
            }
        } catch {
            status = "启动录音失败：\(error.localizedDescription)"
            stopAudio()
        }
    }

    private func stopAudio() {
        if audioEngine.isRunning { audioEngine.stop() }
        audioEngine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        task?.cancel()
        request = nil
        task = nil
        isListening = false
    }

    private func finishAndSend(pairId: String, password: String) {
        stopAudio()
        let text = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            status = "没听清，再说一次试试"
            return
        }
        let pid = pairId.trimmingCharacters(in: .whitespacesAndNewlines)
        let pw = password.trimmingCharacters(in: .whitespacesAndNewlines)
        guard pid.count == 6 else {
            status = "请先填电脑端 6 位用户 ID"
            return
        }
        busy = true
        status = "发送中…"
        DictationApi.send(pairId: pid, password: pw, text: text) { [weak self] ok, msg in
            guard let self else { return }
            self.busy = false
            self.status = ok ? "已上屏：\(msg)" : msg
            if ok { self.transcript = "" }
        }
    }
}

enum DictationApi {
    static let endpoint = "http://119.91.228.250:47830/api/ios/dictate"

    static func send(pairId: String, password: String, text: String,
                     completion: @escaping (Bool, String) -> Void) {
        guard let url = URL(string: endpoint) else {
            completion(false, "接口地址无效")
            return
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 10
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: String] = ["pair_id": pairId, "pair_password": password, "text": text]
        req.httpBody = try? JSONSerialization.data(withJSONObject: body, options: [])

        URLSession.shared.dataTask(with: req) { data, _, err in
            DispatchQueue.main.async {
                if let err {
                    completion(false, "网络错误：\(err.localizedDescription)")
                    return
                }
                if let data,
                   let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                    if let ok = obj["ok"] as? Bool, ok {
                        let chars = obj["chars"] as? Int ?? 0
                        let pc = obj["pc"] as? String ?? ""
                        completion(true, "\(chars) 字 → \(pc)")
                        return
                    }
                    if let detail = obj["detail"] as? String {
                        completion(false, detail)
                        return
                    }
                }
                completion(false, "电脑端不在线，或服务器返回异常")
            }
        }.resume()
    }
}
