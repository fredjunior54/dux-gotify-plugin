# dux-gotify-plugin

## Objetivo

Desenvolver um plugin nativo para o Dux Shell que integre o Gotify ao ambiente desktop, funcionando como uma central de notificações em tempo real.

O projeto deve priorizar simplicidade arquitetural, baixo consumo de recursos, integração visual nativa e facilidade de manutenção.

Toda a interface, documentação, comentários e código-fonte devem utilizar inglês americano (en-US).

## 1. Pesquisa e arquitetura

Antes de iniciar a implementação:

- Estude a documentação oficial, o código-fonte e os exemplos de plugins do Dux Shell.
- Investigue a arquitetura de Composite Plugins, daemon plugins, bar widgets, settings, sidebars e IPC.
- Consulte a documentação oficial da API do Gotify: https://gotify.net/docs/
- Verifique os recursos disponíveis no Quickshell e nos módulos Qt instalados no ambiente.
- Reutilize os componentes, serviços e mecanismos nativos do Dux Shell sempre que possível.

Não invente APIs, componentes ou mecanismos de integração inexistentes.

## 2. Stack e princípios arquiteturais

- QML / Quickshell.
- JavaScript nativo do QML quando necessário.
- WebSocket assíncrono para recebimento de mensagens.
- API REST do Gotify para aplicações, ícones e histórico.
- Event loop nativo do Qt.
- Arquitetura Composite Plugin, caso suportada pela versão instalada do Dux Shell.

Não utilizar:

- Electron.
- WebView ou navegador embarcado.
- Daemon externo.
- Serviços systemd adicionais.
- Polling periódico para recebimento de mensagens.
- Threads dedicadas desnecessárias.
- Banco de dados local.
- Frameworks ou dependências desnecessárias.

O Gotify deve permanecer como a única fonte de verdade para aplicações e mensagens.

## 3. Configurações

O plugin deve disponibilizar sua própria interface de configuração dentro do Dux Settings.

Existirão somente dois parâmetros:

| Parameter           | Description                        |
| ------------------- | ---------------------------------- |
| GOTIFY_URL          | Gotify server base URL             |
| GOTIFY_CLIENT_TOKEN | Gotify client authentication token |

Servidor utilizado durante o desenvolvimento:

https://gotify.pvtlab.online

Requisitos:

- Campo de texto para a URL.
- Campo protegido para o Client Token, com opção de mostrar/ocultar.
- Utilizar o mecanismo nativo de persistência de configurações do Dux Shell.
- Aplicar alterações sem exigir reinicialização completa da shell, quando possível.
- Não exigir edição manual de arquivos pelo usuário.
- Não registrar o token em logs.
- Não incluir credenciais reais no repositório.

## 4. Serviço de comunicação

Implementar um serviço assíncrono residente dentro do próprio Dux Shell.

O serviço deve:

- Estabelecer uma conexão WebSocket com o endpoint `/stream` do Gotify.
- Derivar automaticamente o endereço WebSocket a partir de GOTIFY_URL.
- Utilizar o Client Token para autenticação.
- Receber mensagens em tempo real.
- Compartilhar seu estado com os componentes visuais do plugin.
- Manter somente uma conexão WebSocket, independentemente da quantidade de monitores ou instâncias do widget.
- Implementar reconexão automática com exponential backoff.
- Recuperar mensagens eventualmente perdidas durante desconexões através da API REST.
- Evitar mensagens duplicadas utilizando o ID fornecido pelo servidor.
- Tratar erros de autenticação, indisponibilidade do servidor e configurações inválidas.

Não criar uma thread dedicada caso o event loop do Qt seja suficiente.

## 5. Bar widget

Adicionar um widget à bar do Dux Shell utilizando o logotipo oficial do Gotify, preferencialmente em SVG monocromático, permitindo sua coloração dinâmica pelo tema.

O ícone deve possuir três estados:

| State                | Theme color        | Behavior                         |
| -------------------- | ------------------ | -------------------------------- |
| Connected            | Default foreground | Connected, no new messages       |
| New messages         | Success / Green    | New messages received            |
| Disconnected / Error | Error / Red        | Connection unavailable or failed |

Utilizar exclusivamente as cores semânticas disponibilizadas pelo tema ativo do Dux Shell.

Não utilizar cores hardcoded.

O estado de erro deve possuir precedência sobre os demais estados.

Ao receber uma nova mensagem, o ícone deve mudar imediatamente para a cor Success.

O clique direito sobre o ícone deve abrir ou fechar a central de notificações.

Não implementar animações de expansão do widget nesta primeira versão.

## 6. Central de notificações

Implementar uma central de notificações utilizando um painel lateral vertical nativo do Dux Shell.

A central deve funcionar como um frontend nativo para o servidor Gotify, consumindo diretamente sua API REST.

Não carregar a interface web oficial através de WebView.

A central deve apresentar:

- Todas as mensagens.
- Lista dinâmica de aplicações cadastradas no servidor.
- Ícones personalizados das aplicações.
- Nome da aplicação.
- Título da mensagem.
- Conteúdo da mensagem.
- Data e horário.
- Prioridade, quando relevante.
- Renderização Markdown.
- Suporte a emojis.
- Mensagens ordenadas da mais recente para a mais antiga.
- Filtragem de mensagens por aplicação.
- Mensagens expansíveis e recolhíveis em formato accordion.
- Rolagem vertical.
- Paginação ou carregamento incremental do histórico.

A central deve refletir novas mensagens em tempo real enquanto estiver aberta.

Utilizar o sistema visual nativo do Dux Shell, incluindo tipografia, espaçamento, cores, bordas e componentes.

Não criar uma identidade visual independente da shell.

## 7. Ícones das aplicações

Obter os ícones personalizados diretamente do servidor Gotify e associá-los ao appid das mensagens.

Requisitos:

- Preservar cores e transparência.
- Utilizar cache quando apropriado.
- Atualizar os ícones quando forem modificados no servidor.
- Preservar imagens válidas em cache durante falhas temporárias de comunicação.
- Utilizar o logotipo padrão do Gotify somente como fallback.
- Atualizar os metadados ao encontrar uma aplicação desconhecida.

Evitar que uma falha temporária de rede substitua permanentemente um ícone personalizado por um ícone genérico.

## 8. Gerenciamento de mensagens

Disponibilizar as seguintes ações:

- Delete Message: excluir uma mensagem individual.
- Clear Application Messages: excluir todas as mensagens da aplicação selecionada.
- Clear All: excluir todas as mensagens.

Utilizar os endpoints oficiais do Gotify.

Solicitar confirmação para operações de exclusão em massa.

Atualizar a interface após a confirmação de sucesso da operação pelo servidor.

## 9. Indicador de novas mensagens

Não implementar um sistema individual de mensagens lidas e não lidas.

Não implementar persistência de estados de leitura ou sincronização entre dispositivos.

Utilizar apenas um estado booleano em memória:

`hasNewMessages`

Comportamento:

- Ao receber uma nova mensagem pelo WebSocket, definir o estado como true.
- Quando o usuário abrir a central e o conteúdo estiver disponível, definir o estado como false.
- Enquanto a central estiver aberta e recebendo mensagens normalmente, manter o indicador no estado default.
- Ao fechar a central, novas mensagens recebidas devem voltar a ativar o indicador.

O indicador pode ser reinicializado quando o Dux Shell for reiniciado.

O histórico das mensagens deve permanecer exclusivamente no servidor Gotify.

## 10. Atalho de teclado

Disponibilizar uma ação IPC ou mecanismo nativo equivalente para abrir e fechar a central de notificações.

Integrar essa ação ao sistema de atalhos do Dux Shell, caso suportado.

Atalho sugerido:

`Alt+G`

Verificar possíveis conflitos antes de registrar o atalho.

O clique direito no widget e o atalho devem acionar a mesma operação.

## 11. Qualidade e tratamento de erros

- Manter o código modular, legível e idiomático.
- Evitar abstrações prematuras e overengineering.
- Não bloquear a interface gráfica durante operações de rede.
- Tratar respostas HTTP inválidas e falhas de conexão.
- Validar configurações antes de estabelecer conexões.
- Garantir que múltiplos monitores não gerem conexões duplicadas.
- Garantir que alterações de configuração encerrem corretamente conexões anteriores.
- Respeitar a validação TLS.
- Não executar HTML ou JavaScript arbitrário recebido nas mensagens.

## 12. Funcionalidades futuras (fora do MVP)

Registrar no README, em uma seção Roadmap, sem implementar nesta etapa:

### Animated Bar Notification

Quando uma nova mensagem chegar:

- Expandir suavemente o widget na bar.
- Exibir o ícone da aplicação, seu nome e o título da mensagem.
- Manter a expansão por aproximadamente oito segundos.
- Recolher suavemente o widget.
- Preservar o indicador verde até que o usuário abra a central.

Essa funcionalidade deverá ser implementada posteriormente, sem exigir parâmetros adicionais de configuração.

## 13. Entregáveis

- Plugin funcional e integrado ao Dux Shell.
- Estrutura de arquivos compatível com a arquitetura oficial de plugins.
- Manifesto e metadados do plugin.
- Interface de configuração no Dux Settings.
- Bar widget funcional.
- Serviço WebSocket assíncrono.
- Central lateral de notificações.
- Logotipo SVG do Gotify.
- README.md em inglês americano.
- Instruções de instalação, configuração e utilização.
- Documentação do atalho de teclado.
- Roadmap.

## 14. Critérios de aceitação

O MVP será considerado funcional quando:

- O usuário conseguir configurar o servidor e o token exclusivamente pelo Dux Settings.
- O plugin estabelecer uma conexão com o servidor Gotify.
- Uma nova mensagem alterar imediatamente a cor do ícone na bar.
- O clique direito ou atalho abrir a central de notificações.
- A central apresentar aplicações, ícones personalizados e mensagens reais do servidor.
- O conteúdo Markdown for apresentado corretamente.
- O indicador de novas mensagens retornar ao estado default ao abrir a central.
- A perda de conexão alterar o ícone para a cor Error.
- A conexão for restabelecida automaticamente quando o servidor voltar.
- As operações de exclusão funcionarem corretamente.
- Nenhum processo externo ou banco de dados adicional for necessário.

## Diretriz final

A filosofia deste projeto é:

**Gotify is the backend. Dux Shell is the frontend.**

Integração, não reinvenção.

Comece inspecionando o ambiente local e a arquitetura oficial do Dux Shell. Em seguida, elabore um plano de implementação objetivo e execute-o.

Caso alguma funcionalidade não seja suportada pela arquitetura atual do Dux Shell, documente a limitação e proponha a alternativa nativa mais simples antes de introduzir dependências ou processos externos.

Não implemente funcionalidades fora do escopo definido para o MVP.
