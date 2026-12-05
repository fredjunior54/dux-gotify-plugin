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

## 4. Serviço de comunicação

Implementar um serviço assíncrono residente dentro do próprio Dux Shell.

O serviço deve:

- Estabelecer uma conexão WebSocket com o endpoint `/stream` do Gotify.
- Derivar automaticamente o endereço WebSocket a partir de GOTIFY_URL.
- Utilizar o Client Token para autenticação.
- Receber mensagens em tempo real.
- Compartilhar seu estado com os componentes visuais do plugin.
- Manter somente uma conexão WebSocket, independentemente da quantidade de monitores ou instâncias do widget. para fins de monitorar a chegada de novas mensagens.
- Implementar reconexão automática com exponential backoff.
- Recuperar mensagens eventualmente perdidas durante desconexões através da API REST.
- Tratar erros de autenticação, indisponibilidade do servidor e configurações inválidas.

Não criar uma thread dedicada caso o event loop do Qt seja suficiente.

## 5. Bar widget

Adicionar um widget à bar do Dux Shell utilizando o logotipo oficial do Gotify, preferencialmente em SVG monocromático, permitindo sua coloração dinâmica pelo tema. Há um em ./assets/dux-gotify-plugin-logo.png se quiser aproveitar é de boa!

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

Não carregar a interface web oficial através de WebView, porém a interface deve ser semelhante à interface web ou a do app gotify android, entende?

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
- Rolagem vertical.
- Paginação ou carregamento incremental do histórico.
- Você pode acessar a interface do servidor e você verá exatamente o que quero, eu coloco o token e vc acessa ok?

A central deve refletir novas mensagens em tempo real enquanto estiver aberta.
A central deve emitir um som (de notificação) quando chegar uma notificação
A central deve ser uma camada quickshell vertical acima das outras janelas e deve possível configurá-la à direita ou à esquerda.
A central deve aparecer no momento que chegar novas notificações, e deve desaparecer com o timeout padrão de notificações do dux shell entende? Mas se o usuário estiver navegando nela (focus) aí ela não desaparece entende?

Utilizar o sistema visual nativo do Dux Shell, incluindo tipografia, espaçamento, cores, bordas e componentes.

Não criar uma identidade visual independente da shell.

## 7. Ícones das aplicações

Obter os ícones personalizados diretamente do servidor Gotify e associá-los ao appid das mensagens.

Requisitos:

- Preservar cores e transparência.
- Utilizar cache quando apropriado.
- Atualizar os ícones quando forem modificados no servidor.
- Preservar imagens válidas em cache durante falhas temporárias de comunicação.
- Utilizar o logotipo padrão do Gotify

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

## 11. Qualidade e tratamento de erros

- Manter o código modular, legível e idiomático.
- Evitar abstrações prematuras e overengineering.
- Não bloquear a interface gráfica durante operações de rede.
- Tratar respostas HTTP inválidas e falhas de conexão.
- Validar configurações antes de estabelecer conexões.
- Garantir que múltiplos monitores não gerem conexões duplicadas.
- Garantir que alterações de configuração encerrem corretamente conexões anteriores.
- Respeitar a validação TLS.
