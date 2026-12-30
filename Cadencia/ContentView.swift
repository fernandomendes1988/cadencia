import SwiftUI

private let sampleScript = """
Olá, pessoal! Hoje eu quero falar de um assunto simples, mas que muita gente deixa passar. \
Quando você grava um vídeo olhando direto para a câmera, a conversa fica mais próxima e mais confiável. \
Por isso eu uso um teleprompter: o texto fica perto da lente, e eu consigo manter o olhar no lugar certo. \
Se eu errar uma palavra, pular uma frase ou fizer uma pausa para respirar, o texto espera por mim. \
Quando eu volto a falar, ele encontra onde eu estou e continua a rolar sozinho. \
Se alguma coisa der errado, eu posso arrastar o texto com o dedo ou tocar na palavra onde quero continuar. \
É isso. Teste concluído, obrigado por assistir!
"""

struct ContentView: View {
    @StateObject private var recorder = CameraRecorder()
    @StateObject private var tracker = SpeechTracker()
    @AppStorage("script") private var scriptText = sampleScript
    @AppStorage("fontSize") private var fontSize = 34.0
    @State private var showEditor = false

    private var doc: ScriptDoc { ScriptDoc(scriptText) }

    var body: some View {
        ZStack {
            CameraPreview(session: recorder.session).ignoresSafeArea()

            VStack(spacing: 0) {
                // Texto no topo: fica perto da lente da câmera frontal
                ZStack(alignment: .bottomLeading) {
                    Color(red: 0.05, green: 0.07, blue: 0.12).opacity(0.62)
                    TeleprompterText(doc: doc, position: tracker.position, fontSize: fontSize) { tracker.setPosition($0) }
                    Text(tracker.listening ? "\(tracker.status): \(tracker.heard.suffix(60))" : tracker.status)
                        .font(.caption2).foregroundStyle(.white.opacity(0.55))
                        .lineLimit(1).padding(.horizontal, 12).padding(.bottom, 4)
                }
                .frame(height: UIScreen.main.bounds.height * 0.42)
                .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 22, bottomTrailingRadius: 22))
                .ignoresSafeArea(edges: .top)

                Spacer()

                if !recorder.message.isEmpty {
                    Text(recorder.message).font(.footnote).padding(8)
                        .background(.black.opacity(0.6), in: Capsule()).foregroundStyle(.white)
                }
                controls
            }
        }
        .background(Color.black)
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showEditor) { editor }
        .onAppear {
            tracker.load(doc)
            recorder.onAudioBuffer = { [tracker] buf in tracker.append(buf) }
            UIApplication.shared.isIdleTimerDisabled = true
            Task { await recorder.start() }
        }
        .onChange(of: scriptText) { tracker.load(doc) }
    }

    private var controls: some View {
        VStack(spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "textformat.size.smaller")
                Slider(value: $fontSize, in: 22...60)
                Image(systemName: "textformat.size.larger")
            }
            .foregroundStyle(.white)

            HStack(spacing: 28) {
                button("pencil", "Roteiro") { showEditor = true }
                    .disabled(recorder.isRecording)
                button("arrow.counterclockwise", "Início") { tracker.setPosition(-1) }
                recordButton
                button(tracker.listening ? "mic.fill" : "mic", tracker.listening ? "Ouvindo" : "Ensaiar") {
                    tracker.listening ? tracker.stop() : tracker.start()
                }
                .disabled(recorder.isRecording)
                Color.clear.frame(width: 52, height: 1)
            }
        }
        .padding(.horizontal, 20).padding(.bottom, 12).padding(.top, 10)
        .background(.black.opacity(0.45))
    }

    private var recordButton: some View {
        Button {
            if recorder.isRecording {
                recorder.toggleRecording()
                tracker.stop()
            } else {
                tracker.setPosition(-1)
                tracker.start()
                recorder.toggleRecording()
            }
        } label: {
            ZStack {
                Circle().stroke(.white, lineWidth: 4).frame(width: 72, height: 72)
                RoundedRectangle(cornerRadius: recorder.isRecording ? 6 : 30)
                    .fill(Color.red).frame(width: recorder.isRecording ? 30 : 58, height: recorder.isRecording ? 30 : 58)
            }
            .animation(.easeInOut(duration: 0.2), value: recorder.isRecording)
        }
    }

    private func button(_ icon: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: icon).font(.title3)
                Text(label).font(.caption2)
            }
            .foregroundStyle(.white).frame(width: 52)
        }
    }

    private var editor: some View {
        NavigationStack {
            TextEditor(text: $scriptText)
                .font(.body).padding(8)
                .navigationTitle("Roteiro")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Exemplo") { scriptText = sampleScript }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("OK") { showEditor = false }
                    }
                }
        }
    }
}
