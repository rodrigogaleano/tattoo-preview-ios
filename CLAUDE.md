# Tattoo Preview — contexto de arquitetura

App iOS nativo (Swift/SwiftUI) em que o usuário monta um avatar 3D estilo "criador de personagem de jogo", ajusta o corpo com sliders e posiciona uma tatuagem (PNG) sobre ele para ver como fica. Ferramenta pessoal de validação; decisões de produto, nome e monetização vêm depois.

"Tattoo Preview" é nome de trabalho e pode mudar. Módulos e classes usam nomes neutros (`Editor`, `Avatar`, `Tattoo`), sem derivar do nome do app.

## Escopo do MVP

- Avatar 3D com slider de peso/corpulência e presets de tom de pele
- Câmera orbital com zoom
- Importar PNG (Fotos e Arquivos)
- Posicionar a tatuagem tocando no corpo; arrastar, escala (pinça), rotação, opacidade e remover
- Persistir localmente o avatar e a tatuagem (restaurar ao reabrir o app)

## Depois do MVP (decidido)

Prioridade em funcionalidades, não em identidade visual. Em ordem:

1. Várias tatuagens no corpo: tocar numa tatuagem a seleciona para edição.
2. Marcar tatuagens que o usuário já tem: travadas e presentes em qualquer plano.
3. Planos (A, B…): conjuntos de tatuagens novas para comparar, trocados por um menu na mesma tela.
4. Biblioteca de artes: importar várias de uma vez (Fotos ou Arquivos) sem posicionar; posicionar depois tocando numa arte. A tatuagem posicionada leva cópia própria da arte. Na importação, foto sem transparência tem o fundo recortado pelo Vision no aparelho (não roda no simulador; lá a arte fica como veio). Quando houver monetização, a ideia é limitar uploads na biblioteca (plano grátis com limite, pro com mais); não implementar limite antes disso.
5. Tamanho real em cm: o usuário informa a altura (ajustes do avatar) e a tatuagem mostra largura × altura em cm, com opção de digitar a largura. A altura é escala uniforme do corpo sobre o modelo de 1,73 m (`AvatarConfiguration.modelHeight`), não blend shapes do MPFB: como não há referência na cena, ela não muda o que se vê, só a conversão para cm. Mudar a altura mantém a tatuagem no mesmo lugar do corpo (como o peso) e recalcula os cm. Proporções por altura (via blend shapes do MPFB, nunca escala só no eixo Y) ficam para quando fizerem falta.
6. Exportar para divulgação (foco no tatuador): tela "Divulgar", aberta do menu do plano ou de uma tatuagem, com vistas prontas (frente, costas, frente e costas, lados, peito, braços, pernas, esta tatuagem, vista atual), formato do Instagram (Stories 9:16, feed 4:5, quadrado), fundo (cor, degradê, foto ou transparente) e @ do estúdio. A renderização fora da tela gira o corpo, não a câmera, para as luzes acompanharem; sai com fundo transparente e o fundo é composto depois, então trocar fundo ou @ não renderiza de novo. Próximos passos discutidos: iluminação e grade de tons de pele, vídeo 360° e, por último, poses (o esqueleto existe no `.usdz`; pose só na exportação, porque o raycast usa a pose padrão).

Fora do MVP: nome final, monetização, conta de usuário, nuvem, identidade visual. Não implementar nem adicionar abstração especulativa para isso. Sem identidade visual ainda: só componentes/cores padrão do sistema.

## Arquitetura

- **MVVM**. ViewModel é `@Observable final class`, view segura via `@State private var viewModel = ...`.
- **Sem Coordinator**: o MVP é uma tela só (`Features/Editor`), com sheets para picker e ajustes. Introduzir `AppCoordinator` + `NavigationPath` só quando existir uma segunda tela de verdade.
- **Cena 3D fora do ViewModel**: o ViewModel guarda estado em value types (`AvatarConfiguration`, `TattooPlacement`). Um `AvatarSceneController` em `Core/Rendering/` é dono das entities do RealityKit e aplica esse estado na cena. ViewModel não importa RealityKit, para continuar testável.

## 3D

- RealityKit (`RealityView`), não SceneKit (soft-deprecated desde a WWDC25).
- Avatar em `.usdz` (`TattooPreview/Resources/Avatar/avatar.usdz`, gerado no Blender com MPFB/MakeHuman, CC0) com UV e blend shapes para peso/corpulência.
- Tom de pele por presets (escala Fitzpatrick I–VI), aplicados como `baseColor.tint` de um `PhysicallyBasedMaterial` sobre a textura de pele neutra/clara. Uma textura só, sem variação por tom.
- Câmera: órbita própria (`CameraOrbit` em `Core/Rendering/`), não `.realityViewCameraControls`: com tatuagem selecionada, o arraste decide pelo ponto inicial se move a tatuagem ou gira o corpo, o que a órbita nativa não permite. Duplo toque no corpo foca aquele ponto (a órbita passa a girar em volta dele); fora do corpo, volta ao corpo inteiro.
- Tatuagem pintada no espaço de textura: raycast contra os triângulos do mesh (cópia na CPU), cálculo do UV por coordenadas baricêntricas e composição do PNG na textura de pele em multiply (não alpha simples), com escala/rotação/opacidade; assim a mesma tinta perde contraste em pele escura, como na pele real. Assim a tatuagem acompanha o corpo quando os sliders mudam. Validada no spike (PR #3).

## Persistência

- Codable em JSON no Application Support + um PNG por tatuagem. Sem SwiftData/Core Data: é um registro só.

## Dependency Injection

- Manual: protocolo + injeção via `init`. Sem lib terceira.
- `@Environment(\.appDependencies)` é a única exceção, só para acesso cross-cutting a `AppDependencies` sem precisar de init-injection em toda view intermediária.
- Composition root é `AppDependencies` (`TattooPreview/Core/DI/AppDependencies.swift`). Novo serviço entra ali com um par protocolo+implementação em `TattooPreview/Core/Services/<Serviço>/`.

## Módulos

- Target único, pastas por feature (`TattooPreview/Features/<Feature>/`) e infraestrutura em `TattooPreview/Core/`. Não usar Swift Package local; não propor modularização por SPM sem pedido.

## Plataforma

- iPhone only, só retrato, iOS 27.0. Não reintroduzir iPad/macOS/visionOS nem paisagem sem decisão explícita.
- Bundle ID `com.rodrigogaleano.TattooPreview` fica fixo até o app ir para o App Store Connect.

## Teste

Swift Testing (`@Test`, `#expect`), não XCTest, para lógica nova. `TattooPreviewUITests` fica em XCTest (gerado pelo template, fora de escopo mudar).

## Lint

SwiftLint, config em `.swiftlint.yml`, gate obrigatório no CI (`.github/workflows/lint.yml`) antes de merge em `main`. Corrigir violação real no código, não silenciar ajustando a config, a menos que a regra não se aplique ao caso (ex: override de API do sistema).

## Git e PRs

- Commits e descrições de PR sem trailer `Co-Authored-By` e sem linha "Generated with Claude Code".
- PR no formato `## Summary` (1–2 linhas) + `## What's Included` (bullets curtos); título conventional commit; merge por squash.
