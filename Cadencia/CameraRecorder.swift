import Foundation
import AVFoundation
import Photos

/// Câmera frontal 1080p vertical + áudio. O mesmo áudio alimenta o reconhecimento de fala.
final class CameraRecorder: NSObject, ObservableObject {
    let session = AVCaptureSession()
    @Published var isRecording = false
    @Published var message = ""

    /// Chamado na fila de áudio com cada buffer do microfone.
    var onAudioBuffer: ((CMSampleBuffer) -> Void)?

    private let movieOutput = AVCaptureMovieFileOutput()
    private let audioOutput = AVCaptureAudioDataOutput()
    private let sessionQueue = DispatchQueue(label: "cadencia.session")
    private let audioQueue = DispatchQueue(label: "cadencia.audio")
    private var configured = false

    func start() async {
        let cam = await AVCaptureDevice.requestAccess(for: .video)
        let mic = await AVCaptureDevice.requestAccess(for: .audio)
        guard cam, mic else {
            await MainActor.run { message = "Libere câmera e microfone em Ajustes." }
            return
        }
        sessionQueue.async {
            self.configureIfNeeded()
            if !self.session.isRunning { self.session.startRunning() }
        }
    }

    private func configureIfNeeded() {
        guard !configured else { return }
        session.beginConfiguration()
        session.sessionPreset = .hd1920x1080
        guard let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front),
              let vin = try? AVCaptureDeviceInput(device: camera), session.canAddInput(vin) else {
            session.commitConfiguration()
            DispatchQueue.main.async { self.message = "Câmera frontal indisponível." }
            return
        }
        session.addInput(vin)
        if let mic = AVCaptureDevice.default(for: .audio),
           let ain = try? AVCaptureDeviceInput(device: mic), session.canAddInput(ain) {
            session.addInput(ain)
        }
        if session.canAddOutput(movieOutput) { session.addOutput(movieOutput) }
        audioOutput.setSampleBufferDelegate(self, queue: audioQueue)
        if session.canAddOutput(audioOutput) { session.addOutput(audioOutput) }
        session.commitConfiguration()

        if let c = movieOutput.connection(with: .video) {
            if c.isVideoRotationAngleSupported(90) { c.videoRotationAngle = 90 }   // vertical
            c.automaticallyAdjustsVideoMirroring = false
            c.isVideoMirrored = false          // vídeo salvo sem espelhar (letras no certo)
        }
        configured = true
    }

    func toggleRecording() {
        sessionQueue.async {
            if self.movieOutput.isRecording {
                self.movieOutput.stopRecording()
            } else {
                let url = FileManager.default.temporaryDirectory
                    .appendingPathComponent(UUID().uuidString).appendingPathExtension("mov")
                self.movieOutput.startRecording(to: url, recordingDelegate: self)
            }
        }
    }

    private func saveToPhotos(_ url: URL) {
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                DispatchQueue.main.async { self.message = "Sem permissão para salvar em Fotos." }
                return
            }
            PHPhotoLibrary.shared().performChanges({
                PHAssetCreationRequest.creationRequestForAssetFromVideo(atFileURL: url)
            }) { ok, error in
                try? FileManager.default.removeItem(at: url)
                DispatchQueue.main.async {
                    self.message = ok ? "Vídeo salvo em Fotos ✓" : "Erro ao salvar: \(error?.localizedDescription ?? "?")"
                }
            }
        }
    }
}

extension CameraRecorder: AVCaptureFileOutputRecordingDelegate {
    func fileOutput(_ output: AVCaptureFileOutput, didStartRecordingTo fileURL: URL, from connections: [AVCaptureConnection]) {
        DispatchQueue.main.async { self.isRecording = true; self.message = "" }
    }

    func fileOutput(_ output: AVCaptureFileOutput, didFinishRecordingTo outputFileURL: URL,
                    from connections: [AVCaptureConnection], error: Error?) {
        DispatchQueue.main.async { self.isRecording = false }
        // erro com "RecordedSuccessfully" = true ainda gera arquivo válido (ex.: limite de disco)
        let ok = (error as NSError?)?.userInfo[AVErrorRecordingSuccessfullyFinishedKey] as? Bool ?? (error == nil)
        if ok { saveToPhotos(outputFileURL) }
        else { DispatchQueue.main.async { self.message = "Falha na gravação." } }
    }
}

extension CameraRecorder: AVCaptureAudioDataOutputSampleBufferDelegate {
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        onAudioBuffer?(sampleBuffer)
    }
}
