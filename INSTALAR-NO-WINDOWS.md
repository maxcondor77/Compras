# Instalar Compras de Casa no iPhone a partir do Windows

Não precisas de possuir um Mac. Usa o GitHub Actions apenas para compilar a aplicação num ambiente macOS temporário e instala o IPA no iPhone pelo Windows usando uma ferramenta de assinatura local como o Sideloadly.

**A aplicação em si não usa Internet nem servidor.** A compilação precisa de Internet, e a instalação/renovação precisa dos serviços de assinatura Apple. Não há servidor permanente a manter.

## O que precisas

- Windows 10/11 de 64 bits.
- iPhone com iOS 16 ou superior.
- Cabo USB/Lightning/USB-C adequado.
- Conta GitHub (pode ser gratuita, respeitando a quota de Actions).
- Conta Apple (gratuita é suficiente para teste pessoal, sujeita à validade de 7 dias).
- Git para Windows, se ainda não o tens: https://git-scm.com/download/win
- Sideloadly para Windows: https://sideloadly.io/

## 1. Compilar no GitHub (uma vez)

1. Extrai este ZIP para uma pasta no Windows. Abre a pasta **ComprasDeCasa-Windows** no VS Code.
2. Entra em https://github.com/new, cria um repositório **privado**, por exemplo `compras-de-casa-ios`. Não marques README, .gitignore ou licença. Copia o URL HTTPS do novo repositório.
3. No VS Code, abre **Terminal > New Terminal** e confirma que estás na pasta que contém `ComprasDeCasa.xcodeproj`. Executa estes comandos, substituindo o URL fictício pelo teu:

   ```powershell
   git init
   git add .
   git commit -m "Versão iOS offline"
   git branch -M main
   git remote add origin https://github.com/O-TEU-UTILIZADOR/compras-de-casa-ios.git
   git push -u origin main
   ```

   Se o Git solicitar o teu nome/email, define os teus dados com `git config user.name "O teu nome"` e `git config user.email "o-teu-email"`. Se pedir autenticação, usa a janela de início de sessão GitHub. Não coloques palavras-passe, tokens nem certificados no repositório.

4. No site do GitHub, abre o repositório. Clica em **Actions**. Se os workflows estiverem desativados, ativa-os. Seleciona o workflow **Compilar app iOS (IPA)**.
5. Clica em **Run workflow**, seleciona a branch `main` e confirma. O GitHub disponibiliza um computador macOS com Xcode. O workflow executa os testes lógicos, compila e prepara o ficheiro IPA.
6. Quando a execução mostrar um visto verde, abre-a. Na secção **Artifacts**, descarrega `ComprasDeCasa-IPA`.
7. Extrai o ZIP do artifact. O ficheiro que vais usar é `ComprasDeCasa.ipa`.

A compilação macOS pode consumir a quota de utilização gratuita do GitHub Actions. Consulta **Settings > Billing and licensing** da tua conta antes de ativar pagamentos. O workflow é manual, limitado a 20 minutos, e mantém o ficheiro durante 7 dias. Não precisa de segredos Apple nem publica a aplicação.

Se o trabalho falhar, abre o passo a vermelho, copia as últimas mensagens de erro e envia-as para que possamos corrigir. O projeto foi criado e revisto em Linux, mas esta primeira execução macOS ainda não foi realizada. O IPA produzido pelo workflow fica **sem assinatura**, propositadamente.

## 2. Instalar o IPA no iPhone a partir de Windows

1. Descarrega o instalador de Windows exclusivamente do site oficial do Sideloadly: https://sideloadly.io/.
2. Faz a instalação. Segue os requisitos oficiais para iTunes/iCloud para Windows, se a ferramenta os solicitar ou se não reconhecer o iPhone.
3. Liga o iPhone ao PC por USB, desbloqueia-o e aceita confiar no teu PC.
4. Abre o Sideloadly, confirma que o teu iPhone aparece como dispositivo e arrasta `ComprasDeCasa.ipa` para a aplicação.
5. Introduz a tua conta Apple na ferramenta e clica em **Start**. Completa a autenticação de dois fatores, se pedida. Não envies credenciais ou códigos pelo chat. Mantém o mesmo Apple ID e identificador em futuras renovações para conservar a instalação.
6. Se o iPhone pedir, ativa **Definições > Privacidade e segurança > Modo de programador** e segue as instruções de reinício. Em **Definições > Geral > VPN e gestão de dispositivos**, confia no teu perfil de programador quando for apresentado e solicitado.
7. Abre **Compras de Casa** no ecrã principal. Ativa o modo de avião e testa criar, guardar e voltar a abrir uma lista.

## 3. Validade e privacidade

- Uma assinatura de teste com conta Apple gratuita expira ao fim de **7 dias**. Antes de expirar, volta a ligar o iPhone ao Windows e renova a assinatura com a mesma conta. O Sideloadly tem uma opção de renovação automática, que precisa de PC disponível, ligação e acesso aos serviços Apple.
- Isto é uma limitação da assinatura Apple, não uma ligação da aplicação a um servidor de dados. Uma conta de programador paga permite perfis mais duradouros; nenhuma destas opções torna a assinatura permanente.
- Não apagues a aplicação para renovar: desinstalar elimina os dados locais. Exporta regularmente a cópia JSON para **No meu iPhone**.
- A aplicação não tem conta própria, anúncios, base de dados externa ou sincronização entre dispositivos. A partilha da lista usa a folha de partilha do iOS, se a escolheres.
- A aplicação não foi submetida à App Store.

## Referências oficiais

- GitHub Actions: https://docs.github.com/en/actions/concepts/runners/github-hosted-runners
- Quotas e custos: https://docs.github.com/en/billing/concepts/product-billing/github-actions
- Descarregar artifacts: https://docs.github.com/en/actions/how-tos/manage-workflow-runs/download-workflow-artifacts
- Sideloadly: https://sideloadly.io/faq
- Apple, conta pessoal e validade dos perfis: https://developer.apple.com/help/account/basics/about-your-developer-account/
