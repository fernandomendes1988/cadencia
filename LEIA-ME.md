# Cadência (teleprompter por voz) — versão 1

Nesta versão: rolagem por voz + gravação 1080p vertical em Fotos. Ainda sem lista de roteiros salvos (só um roteiro editável).

## Sem Mac: compilar na nuvem e instalar pelo Windows
1. Crie um repositório **privado** no GitHub e envie esta pasta (inclui `.github/workflows/build.yml`).
2. Aba **Actions → Compilar Cadencia** roda sozinha a cada push (macOS grátis nos repos públicos; nos privados há cota mensal). Se der erro de código, copie o log vermelho para mim.
3. Ao terminar, baixe o artefato **Cadencia-ipa** (zip com `Cadencia.ipa`, sem assinatura).
4. No Windows: instale o **iTunes** e o **iCloud** (versões do site da Apple, não da Microsoft Store) e o **Sideloadly**. Conecte o iPhone, abra o `.ipa` no Sideloadly, entre com seu Apple ID e instale.
5. No iPhone: Ajustes → Geral → VPN e Gerenciamento de Dispositivo → confiar. Ative o Modo Desenvolvedor se pedir.
O app assinado com Apple ID gratuito expira em 7 dias: repita o passo 4 (não precisa recompilar).

## Precisa de (se tiver Mac)
- Um Mac com Xcode 15+ (não dá para compilar no Windows).
- iPhone com iOS 17+ e cabo. Conta Apple gratuita serve (o app expira em 7 dias; é só instalar de novo).

## Montar o projeto (opção A, mais rápida)
```
brew install xcodegen
cd Telepromt
xcodegen
open Cadencia.xcodeproj
```
No Xcode: alvo **Cadencia → Signing & Capabilities → Team** = seu Apple ID. Escolha o iPhone e aperte ▶.

## Opção B (sem xcodegen)
Xcode → New Project → iOS App (SwiftUI) → apague `ContentView.swift` padrão → arraste os 6 arquivos de `Cadencia/` → em *Info* do alvo, adicione:
`Privacy - Camera / Microphone / Speech Recognition / Photo Library Additions Usage Description`.

## No iPhone (1ª vez)
Confie no desenvolvedor: Ajustes → Geral → VPN e Gerenciamento de Dispositivo. Para reconhecimento no aparelho: Ajustes → Geral → Teclado → Ditado ligado e idioma Português (Brasil) baixado.

## Roteiro de teste
1. **Ensaiar** (mic) sem gravar: leia o texto de exemplo. A linha de baixo do texto mostra o que o iPhone ouviu e se está "no aparelho" ou "online".
2. Erre uma palavra, pule uma frase, faça pausa de 5 s, retome: deve esperar e continuar.
3. Perdeu o fio? Arraste o texto (pausa 3 s) ou toque numa palavra.
4. Teste o **A− / A+** e depois a gravação (●). Pare e veja em Fotos: 1080×1920, áudio ok, vídeo sem espelhar.
5. Cole um roteiro seu em **Roteiro** e repita.

Me diga o que falhou (e a linha "ouvindo: …") que eu ajusto.

## Limites conhecidos
- Números: o iPhone escreve "10", o roteiro pode ter "dez" — vira palavra "errada" (tolerada).
- O reconhecimento é renovado a cada ~50 s (limite da Apple); pode perder 1 palavra na troca.
