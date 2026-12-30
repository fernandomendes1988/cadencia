import Foundation
import Speech
import AVFoundation

/// Ouve o áudio da câmera, reconhece pt-BR (no aparelho quando possível) e atualiza a posição no roteiro.
final class SpeechTracker: ObservableObject {
    @Published var position = -1          // última palavra falada
    @Published var heard = ""
    @Published var status = "parado"
    @Published var onDevice = false
    @Published var listening = false

    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "pt-BR"))
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var timer: Timer?
    private let lock = NSLock()
    private var active = false
    private var matcher = ScriptMatcher(words: [])
    private var contextual: [String] = []

    func load(_ doc: ScriptDoc) {
        matcher = ScriptMatcher(words: doc.words.map(\.norm))
        position = -1
        let ns = doc.text as NSString
        var seen = Set<String>(); var list: [String] = []
        for w in doc.words {
            let raw = ns.substring(with: w.range).trimmingCharacters(in: .punctuationCharacters)
            if raw.count > 5, seen.insert(raw.lowercased()).inserted { list.append(raw) }
            if list.count >= 100 { break }
        }
        contextual = list
    }

    func setPosition(_ i: Int) {
        matcher.reset(to: i)
        position = i
    }

    func start() {
        SFSpeechRecognizer.requestAuthorization { auth in
            DispatchQueue.main.async {
                guard auth == .authorized else { self.status = "sem permissão de fala"; return }
                self.active = true
                self.listening = true
                self.beginTask()
            }
        }
    }

    func stop() {
        active = false
        listening = false
        timer?.invalidate()
        lock.lock(); request?.endAudio(); request = nil; lock.unlock()
        task?.cancel(); task = nil
        status = "parado"
    }

    /// Chamado pela thread de áudio da câmera.
    func append(_ buffer: CMSampleBuffer) {
        lock.lock(); request?.appendAudioSampleBuffer(buffer); lock.unlock()
    }

    private func beginTask() {
        guard active, let recognizer, recognizer.isAvailable else { status = "reconhecimento indisponível"; return }
        let req = SFSpeechAudioBufferRecognitionRequest()
        req.shouldReportPartialResults = true
        req.taskHint = .dictation
        if recognizer.supportsOnDeviceRecognition { req.requiresOnDeviceRecognition = true }
        req.contextualStrings = contextual
        onDevice = req.requiresOnDeviceRecognition
        status = onDevice ? "ouvindo (no aparelho)" : "ouvindo (online)"
        lock.lock(); request = req; lock.unlock()
        task = recognizer.recognitionTask(with: req) { [weak self] result, error in
            DispatchQueue.main.async { self?.handle(result, error, req) }
        }
        timer?.invalidate()
        // o reconhecimento tem limite de ~1 min: renova antes
        timer = Timer.scheduledTimer(withTimeInterval: 50, repeats: false) { [weak self] _ in self?.restart(req) }
    }

    private func restart(_ old: SFSpeechAudioBufferRecognitionRequest) {
        guard active, old === request else { return }
        lock.lock(); request?.endAudio(); request = nil; lock.unlock()
        task?.cancel()
        beginTask()
    }

    private func handle(_ result: SFSpeechRecognitionResult?, _ error: Error?, _ req: SFSpeechAudioBufferRecognitionRequest) {
        guard req === request else { return }          // resultado de tarefa antiga
        if let result {
            let text = result.bestTranscription.formattedString
            heard = text
            let q = text.split(whereSeparator: \.isWhitespace)
                .map { TextNorm.normalize(String($0)) }
                .filter { !$0.isEmpty }
            if matcher.update(query: Array(q.suffix(8))) { position = matcher.position }
        }
        if active, error != nil || result?.isFinal == true {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in self?.restart(req) }
        }
    }
}
