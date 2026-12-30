# Compras de Casa — iOS nativa e offline

Projeto SwiftUI para iPhone, em português de Portugal. Não utiliza um servidor, API, conta da aplicação, biblioteca externa, anúncios, analytics ou Internet. O projeto é fornecido como código-fonte, e não como IPA assinada. É uma aplicação nova, independente da versão web.

## Instalar usando apenas Windows

Consulta [INSTALAR-NO-WINDOWS.md](INSTALAR-NO-WINDOWS.md). O workflow do GitHub Actions deste projeto compila o IPA num macOS temporário, sem que precises de possuir um Mac.

## Instalar no iPhone pelo Xcode

**Requisitos:** Mac com Xcode e suporte ao iOS do teu iPhone; iPhone com iOS 16 ou superior; cabo USB; uma conta Apple para assinatura inicial. Não precisas de contratar alojamento nem criar uma base de dados externa.

1. Descompacta o ZIP num Mac.
2. Abre o ficheiro `ComprasDeCasa.xcodeproj` no Xcode.
3. No navegador da esquerda, escolhe o projeto **ComprasDeCasa** e o target com o mesmo nome.
4. Abre **Signing & Capabilities**. Ativa **Automatically manage signing**. Escolhe a tua equipa (Personal Team ou Apple Developer Program). Se o identificador já existir, muda-o para um identificador único.
5. Liga o iPhone ao Mac e desbloqueia-o. Aceita confiar no computador, se solicitado. Ativa o Modo de programador se o Xcode/iPhone o solicitar; segue as indicações do dispositivo.
6. Seleciona o iPhone na barra superior do Xcode (junto de ComprasDeCasa).
7. Carrega em **Run (▶)** ou Cmd+R. O Xcode compila, assina e instala a aplicação.

A instalação inicial depende dos serviços de assinatura Apple; o funcionamento normal da aplicação não precisa de servidor nem Internet. Com conta pessoal gratuita o perfil de desenvolvimento precisa de ser renovado periodicamente. Para distribuição, é necessário escolher um método de assinatura/distribuição adequado.

Guia oficial: https://developer.apple.com/documentation/xcode/running-your-app-on-simulated-or-physical-devices

## O que podes fazer

- **Início:** ver o gasto do mês, produtos por comprar e alertas de stock.
- **Compras:** criar, editar, eliminar e marcar artigos; indicar quantidades, unidades, categorias e preços estimados; enviar a lista através da folha de partilha do iOS.
- **Finalizar compra:** marca os produtos comprados, indica a loja e o total real pago. Só os marcados saem da lista e entram na despensa. O talão fica registado uma vez nas despesas.
- **Despensa:** adicionar produtos, consumir/repor stock, definir mínimos e adicionar à lista produtos com stock baixo.
- **Despesas:** limitar orçamento mensal, registar gastos avulsos, consultar meses anteriores, ver categorias e exportar CSV para Excel.
- **Preços:** registar o preço e a quantidade de cada embalagem, por produto e loja. A app converte g/kg e ml/L e calcula os custos para a quantidade da lista em embalagens inteiras. Os preços são introduzidos manualmente.
- **Cópias de segurança:** em Início, exporta um JSON e guarda-o em “No meu iPhone”. Podes restaurar essa cópia depois de confirmar a substituição dos dados.

Os dados são guardados num ficheiro JSON na área privada da aplicação. Essa pasta é excluída dos backups automáticos da aplicação. Uma cópia exportada é controlada por ti; se escolheres iCloud Drive ou partilhares por outra app, esse serviço pode usar Internet. Desinstalar apaga os dados locais. Não existe sincronização automática entre dispositivos nem edição em simultâneo pela família.

## Testar

Na pasta do projeto, no Terminal de um Mac com as ferramentas Xcode:

```bash
bash Tests/run-tests.sh
```

O teste do modelo cobre finalizar uma compra, impedir duplicação, orçamento, stock, comparação de embalagens, reposição, conversão de unidades, validação de números, JSON e CSV.

### Teste funcional no iPhone ou simulador

| Caso | Passos | Resultado esperado |
|---|---|---|
| Offline | Ativar modo de avião após instalar; abrir a app | As cinco áreas funcionam sem rede |
| Persistência | Criar produto; fechar e reabrir a app | O produto continua na lista |
| Compra | Adicionar Arroz 1 500 g e Leite 2 L; marcar apenas Arroz; definir orçamento 50 €; finalizar com 3,60 € | Arroz entra na despensa; Leite permanece; orçamento disponível 46,40 € |
| Comparação | Registar Arroz 750 g a 1,80 € e 1 kg a 2,20 €; adicionar Arroz 1,5 kg à lista | Segunda loja: menor preço por kg; primeira: menor custo real (3,60 € vs 4,40 €) |
| Stock | Definir stock mínimo e reduzir quantidade | Aviso e opção de adicionar à lista |
| Cópia | Exportar JSON para “No meu iPhone”, criar novo produto, restaurar a cópia | O produto posterior desaparece após confirmação |
| CSV | Exportar as despesas do mês | Ficheiro CSV com despesas, data, loja, categoria e montante |

## Estado da verificação

Este projeto foi preparado e revisto em Linux. O Xcode e o SDK do iOS não estavam disponíveis neste ambiente; a compilação, a assinatura e os testes no dispositivo ainda precisam de ser executados num Mac. Os testes incluídos são para correr nesse ambiente; não são apresentados como executados.

## Estrutura

- `ComprasDeCasa.xcodeproj` — projeto e esquema de compilação.
- `ComprasDeCasa/ComprasDeCasaApp.swift` — arranque da app.
- `ComprasDeCasa/Models.swift` — modelos e cálculos.
- `ComprasDeCasa/LocalStore.swift` — armazenamento local e cópias.
- `ComprasDeCasa/ContentView.swift` — cinco ecrãs e navegação.
- `ComprasDeCasa/EditorView.swift` — formulários.
- `Tests/` — testes lógicos, independentes do SwiftUI.
