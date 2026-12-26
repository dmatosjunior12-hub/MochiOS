# MochiOS — roteiro de fatias de desenvolvimento

Roteiro para codificar o MochiOS por partes, tomando a **v0.4-alpha** como ponto de partida. Cada fatia deve resultar em algo pequeno, executável e testável antes de passar à próxima.

A ordem é uma recomendação, não uma exigência: algumas fatias poderão ser divididas ou ajustadas conforme os resultados da auditoria.

## Ponto de partida

Na v0.4-alpha há um protótipo para **QEMU `virt` RV32, com um único hart**, contendo:

- Núcleo Ada compartilhado entre firmware e testes host.
- Três tarefas estáticas.
- IPC síncrono experimental.
- Política fixa de acesso.
- Tratamento básico de falhas e eventos de encerramento.
- Um timer compartilhado e um cenário de preempção.
- Testes e registros de execução.

Isso **não significa que as funcionalidades estejam completas ou livres de erros**. A primeira etapa deve ser revisar e confirmar o comportamento existente.

---

## Status atual (atualizado em 2026-12-20)

Legenda: **Concluída** = critério de conclusão cumprido e evidência registrada; **Parcial** = há trabalho no repositório, sem critério cumprido; **Não iniciada**.

| Fatia | Tema | Status | Evidência / observação |
|---|---|---|---|
| 1 | Reproduzir e auditar a v0.4-alpha | Parcial | Makefile portátil e alvos `host-test`, `host-mutations`, `test`, `mutations`, `audit` (`230b341`). Reprodução completa no QEMU foi feita antes de um reset do ambiente e **não foi repetida** depois. Falta: revisão documentada de traps, PMP, timer e limites; lista de testes da v0.3 que deixaram de existir. |
| 2 | Estados e invariantes do núcleo | Parcial | Invariantes no `mochi_core`; GNATprove 16.2.0 provou o núcleo (`e910f63`). Documento de estados, eventos, transições e invariantes em `docs/ESTADOS.md`; especificação de 60+ casos de transição, invalidade, morte e mutação em `docs/ESTADOS_TESTES.md` (não executados: sem compilador Ada). Contratos e testes ainda não implementados. |
| 3 | Separar núcleo, arquitetura e plataforma | Parcial | Núcleo em `kernel/`, código RISC-V em `arch/riscv32/`. Não existe `platform/`; MMIO e detalhes do QEMU ainda não foram movidos. |
| 4 | Inicialização e memória das tarefas | Parcial | Scrub de páginas de usuário (`230b341`) cobre zeragem. Faltam regras de dados inicializados, verificações de sobreposição no linker e limites de pilha registrados. |
| 5 | Configuração declarativa de tarefas | Não iniciada | — |
| 6 | Ciclo de vida das tarefas | Não iniciada | — |
| 7 | Escalonador com prioridades configuráveis | Não iniciada | — |
| 8 | Quantum e preempção periódica | Não iniciada | — |
| 9 | Especificação da ABI | Parcial | `docs/ABI.md` descreve as chamadas atuais. Falta biblioteca de chamadas para aplicações e testes de argumentos inválidos. |
| 10 | IPC síncrono robusto | Não iniciada | — |
| 11 | Capacidades e permissões | Não iniciada | ACL fixa atual não é um sistema de capabilities. |
| 12 | Falhas, supervisão e recuperação | Parcial | Evento de falha carrega `a3=mcause` e `a4=mtval`, persistidos por tarefa no momento do kill (`6125bbb`). Faltam política de falha do supervisor e testes de falha com IPC em andamento. |
| 13 | Subsistema de tempo | Não iniciada | — |
| 14 | Interrupções e notificações | Não iniciada | — |
| 15 | Medições e propriedades de tempo real | Não iniciada | — |
| 16 | Contratos SPARK e provas selecionadas | Parcial | Provas restritas a `mochi_core`; adaptador, assembly e concorrência não provados. |
| 17 | Automação de build e regressões | Parcial | Alvos do Makefile e `artifacts/`. Sem build a partir de cópia limpa verificado. |
| 18 | Perfis de plataforma | Não iniciada | — |
| 19 | Primeira placa física | Não iniciada | — |
| 20 | Segunda família de arquitetura | Não iniciada | — |
| 21 | Drivers e serviços mínimos | Não iniciada | — |
| 22 | Memória compartilhada controlada | Não iniciada | — |
| 23 | Compatibilidade opcional | Não iniciada | — |

**Próxima fatia recomendada:** concluir a **Fatia 1** (reproduzir em ambiente limpo e registrar o que foi e o que não foi verificado), depois a **Fatia 4** (memória inicializada), seguindo a Fase 1.

## Definição de MVP

**MVP = nível 1: MVP no QEMU `virt` RV32, single-hart.** Um sistema que compila, roda sem intervenção, tem tarefas isoladas, IPC, tratamento de falhas e testes reproduzíveis por terceiros.

**Fatias obrigatórias:** 1, 4, 5, 6 e 9, mais o fechamento de 2 (estados e invariantes documentados) e 12 (política de falha do supervisor).

**Fora do MVP nível 1**, podendo ser substituídas por documentação explícita das limitações:

- 7 (escalonador): a prioridade por ID permanece, desde que documentada.
- 10 (IPC robusto): o IPC atual permanece, com as limitações escritas.
- 11 (capabilities): a ACL fixa permanece, sem ser apresentada como capabilities.
- 3, 8, 13–15, 18–23.

**MVP nível 2 (placa física)** = nível 1 + fatias 3, 18 e 19. Não é objetivo imediato.

---

## Fase 1 — Consolidar a base

### Fatia 1 — Reproduzir e auditar a v0.4-alpha

**O que fará:** estabelecer uma base confiável antes de acrescentar funcionalidades.

**O que codificar ou ajustar**

- Organizar os comandos de compilação e testes.
- Confirmar que o firmware usa o mesmo `Mochi_Core` testado no host.
- Revisar: inicialização; traps; troca de contexto; PMP; timer; IPC; tratamento de falhas; limites dos arrays e identificadores.
- Corrigir erros confirmados.
- Criar um teste para cada erro corrigido.
- Identificar testes antigos que deixaram de existir na transição da v0.3 para a v0.4.

**Testes mínimos**

- Compilação limpa.
- Testes host.
- Boot e execução no QEMU.
- Falta de acesso à memória.
- Preempção por timer.
- Chamadas inválidas.
- Testes de falha deliberada, como timer mascarado e traps no kernel.

**Critério de conclusão:** outra pessoa consegue reproduzir os resultados e entender exatamente o que foi ou não verificado.

### Fatia 2 — Formalizar os estados e invariantes do núcleo

**O que fará:** definir com precisão quais estados são válidos e quais transições cada evento pode provocar.

**O que codificar**

- Documentar os estados das tarefas: pronta; executando; aguardando mensagem; aguardando resposta; dormindo; encerrada.
- Definir quais eventos podem ocorrer em cada estado.
- Criar funções ou contratos para verificar invariantes.
- Separar erros de entrada de erros internos do kernel.
- Reduzir a possibilidade de representar estados contraditórios.

**Exemplos de invariantes**

- Uma tarefa encerrada não pode voltar a executar sem uma operação explícita de reinício.
- Uma tarefa aguardando resposta precisa estar vinculada a um destinatário válido.
- O escalonador só pode escolher uma tarefa pronta.
- Uma tarefa dormindo deve ter uma condição válida de despertar.

**Testes mínimos:** cada transição permitida; transições inválidas; estados extremos; testes de mutação que violem um invariante.

**Critério de conclusão:** os estados e regras deixam de depender apenas da interpretação do código e passam a ter contratos e testes identificáveis.

### Fatia 3 — Separar núcleo, arquitetura e plataforma

**O que fará:** reduzir a dependência do núcleo em relação ao RISC-V e ao QEMU.

**Organização desejada** (a estrutura exata pode mudar; o importante é preservar as responsabilidades):

```text
kernel/
    tarefas/
    escalonamento/
    ipc/
    tempo/
    falhas/

arch/
    riscv32/
        contexto/
        traps/
        protecao/

platform/
    qemu_riscv_virt/
        boot/
        timer/
        console/
        mapa_de_memoria/
```

**O que codificar**

- Interfaces explícitas entre núcleo e troca de contexto; interrupções; timer; proteção de memória; plataforma.
- Mover endereços de MMIO e detalhes do QEMU para a plataforma.
- Manter registradores e instruções específicas na arquitetura correspondente.
- Evitar abstrações que não tenham uso ou teste concreto.

**Testes mínimos:** o QEMU continua funcionando após a separação; o núcleo comum compila e testa no host; verificação de que o núcleo comum não acessa diretamente os endereços de MMIO do QEMU.

**Critério de conclusão:** detalhes do QEMU não precisam ser alterados dentro da lógica genérica de IPC ou escalonamento.

### Fatia 4 — Inicialização e memória das tarefas

**O que fará:** definir como as regiões de memória do kernel e das tarefas são criadas e inicializadas.

**O que codificar**

- Inicialização explícita das regiões que precisam começar zeradas.
- Regras para copiar dados inicializados quando necessário.
- Limites e alinhamento das pilhas.
- Verificações do mapa de memória no linker.
- Registro das regiões de código, dados e pilha de cada tarefa.
- Tratamento seguro de configurações incompatíveis com o mecanismo de proteção.

**Ponto importante:** na v0.4-alpha, a inicialização das páginas de dados de usuário ainda precisa de atenção antes de uso em hardware ou reinício de tarefas.

**Testes mínimos:** dados inicialmente zerados; dados inicializados com valores esperados, quando aplicável; endereços fora dos limites; sobreposição entre regiões; tarefa tentando acessar memória de outra tarefa; excesso de tamanho de código ou dados detectado no build.

**Critério de conclusão:** o conteúdo inicial da memória não depende de suposições implícitas sobre o ambiente de execução.

---

## Fase 2 — Tarefas e escalonamento

### Fatia 5 — Configuração declarativa de tarefas estáticas

**O que fará:** substituir os identificadores e regras fixas da demo por uma configuração explícita.

**O que codificar**

- Uma tabela de configuração contendo, para cada tarefa: identificador; ponto de entrada; prioridade; tamanho e endereço de pilha; regiões de memória; permissões iniciais; política de tratamento de falhas.
- Limites máximos conhecidos em tempo de compilação.
- Validação da configuração.
- Separação entre configuração e estado operacional.

**Testes mínimos:** configuração válida; identificadores duplicados; prioridade inválida; tarefa sem memória necessária; regiões sobrepostas; quantidade de tarefas acima do limite.

**Critério de conclusão:** adicionar uma tarefa estática não exige editar diretamente a lógica central do escalonador.

### Fatia 6 — Ciclo de vida das tarefas

**O que fará:** definir e implementar a criação estática, execução, bloqueio e término das tarefas.

**O que codificar**

- Inicialização de tarefas configuradas.
- Transições entre pronta, bloqueada, dormindo e encerrada.
- Encerramento voluntário e encerramento por falha.
- Limpeza dos vínculos de IPC e timer.
- Notificação ao supervisor.
- Política explícita para reinício, inicialmente podendo ser **não suportado**.

**Testes mínimos:** saída normal; falha durante execução; falha enquanto outra tarefa espera resposta; encerramento com timer pendente; tentativa de operar sobre tarefa encerrada; falha do supervisor.

**Critério de conclusão:** uma tarefa pode terminar sem deixar referências inconsistentes em outras partes do núcleo.

### Fatia 7 — Escalonador com prioridades configuráveis

**O que fará:** substituir a prioridade implícita pelo número da tarefa por uma política documentada.

**O que codificar**

- Prioridade configurável.
- Seleção da tarefa pronta de maior prioridade.
- Política para tarefas de mesma prioridade.
- Operação de `yield` com semântica definida.
- Tratamento de ausência de tarefas prontas.
- Regras de preempção.

**Decisões necessárias**

- Prioridade menor ou maior representa precedência?
- Tarefas de mesma prioridade terão *round-robin*?
- `yield` cede apenas para tarefas da mesma prioridade?
- O que acontece quando uma tarefa de prioridade maior desperta?

**Testes mínimos:** ordem entre prioridades diferentes; empate entre tarefas; despertar de tarefa mais prioritária; tarefa que permanece sempre pronta; nenhuma tarefa pronta; cenários de *starvation* conhecidos.

**Critério de conclusão:** a política de escalonamento pode ser descrita sem depender dos IDs específicos da demo.

---

## Fase 3 — IPC e controle de acesso

### Fatia 8 — Quantum e preempção periódica

**O que fará:** adicionar divisão de tempo quando isso fizer parte do perfil do sistema.

**O que codificar**

- Quantum configurável para tarefas elegíveis.
- Despertar periódico ou programação do próximo prazo.
- Contabilização do quantum usado.
- Troca entre tarefas de mesma prioridade.
- Interação com bloqueio, despertar e `yield`.
- Regras para interrupções desabilitadas e atrasos de atendimento.

**Testes mínimos:** duas tarefas de mesma prioridade progridem; uma tarefa de maior prioridade preempta outra; tarefa bloqueada não consome quantum de execução; timer atrasado não deixa o escalonador inconsistente; preservação de registradores durante múltiplas trocas.

**Critério de conclusão:** a preempção por quantum é observada e verificada no alvo de teste, não apenas simulada no host.

> Esta fatia é diferente da v0.4-alpha: nela, a preempção demonstrada ocorre quando um timer acorda uma tarefa prioritária; não há quantum periódico geral.

### Fatia 9 — Especificação da ABI de chamadas

**O que fará:** estabelecer um contrato claro entre aplicações e kernel.

**O que codificar**

- Números e versões das chamadas.
- Tipos dos argumentos e resultados.
- Códigos de erro.
- Regras para chamadas bloqueantes.
- Tratamento de argumentos inválidos.
- Convenções de registradores por arquitetura.
- Uma pequena biblioteca de chamadas para aplicações.

**Testes mínimos:** cada chamada válida; número de chamada desconhecido; argumentos fora dos limites; resultado de erro correto; preservação dos registradores exigidos pela ABI.

**Critério de conclusão:** uma aplicação pode usar a interface documentada sem depender diretamente dos detalhes internos do kernel.

### Fatia 10 — IPC síncrono robusto

**O que fará:** evoluir o `call`, `receive` e `reply` experimental para uma implementação mais geral e previsível.

**O que codificar**

- Identificação de remetente e destinatário.
- Envio e recepção de mensagens com tamanho definido.
- Vínculo entre requisição e resposta.
- Tratamento de destinatário ocupado ou inexistente.
- Cancelamento ou liberação quando uma das tarefas terminar.
- Política para múltiplos clientes.

**Decisões necessárias:** haverá fila de remetentes? Qual será seu tamanho máximo? Mensagens serão copiadas ou usarão memória compartilhada? Como uma chamada será cancelada? Haverá prazo de espera?

**Testes mínimos:** comunicação normal; múltiplos clientes; servidor ocupado; resposta forjada; falha do cliente; falha do servidor; fila cheia, se houver fila; cancelamento durante espera.

**Critério de conclusão:** o comportamento do IPC é definido também para falhas, concorrência e esgotamento de recursos.

### Fatia 11 — Capacidades e permissões

**O que fará:** substituir ou complementar a ACL fixa por um modelo explícito de autoridade.

**O que codificar**

- Tipos de recursos protegidos.
- Direitos por recurso: enviar; receber; responder; configurar timer; administrar determinada tarefa.
- Referências de capacidade com validade verificável.
- Regras de criação, transferência e revogação, conforme o modelo escolhido.
- Limites estáticos de armazenamento.

**Cuidado:** a ACL fixa da v0.4-alpha **não é um sistema completo de capabilities**. A semântica de delegação e revogação precisa ser definida antes de ser implementada.

**Testes mínimos:** acesso permitido; acesso negado; capacidade inválida; referência antiga depois de revogação, se houver revogação; tentativa de usar autoridade pertencente a outra tarefa; esgotamento da tabela de capacidades.

**Critério de conclusão:** as permissões são verificadas de forma consistente e não dependem de condições espalhadas pela demo.

### Fatia 12 — Falhas, supervisão e recuperação

**O que fará:** dar ao supervisor informações suficientes para tomar decisões sobre tarefas que falharam.

**O que codificar**

- Registro estruturado de falhas.
- Identificação da tarefa.
- Tipo de evento.
- Informações disponíveis da arquitetura, quando for seguro expô-las.
- Entrega de eventos pendentes.
- Política para falha do supervisor.
- Política opcional de reinício, somente depois de definir limpeza de memória e recursos.

**Testes mínimos:** falha de leitura e escrita; instrução inválida; término voluntário; múltiplos eventos pendentes; falha enquanto há IPC em andamento; reinício sem dados antigos, caso seja implementado.

**Critério de conclusão:** o supervisor consegue distinguir os eventos documentados e o kernel não deixa recursos inconsistentes após uma falha.

---

## Fase 4 — Tempo e interrupções

### Fatia 13 — Subsistema de tempo

**O que fará:** substituir o timer único experimental por uma interface de tempo com limites e semântica definidos.

**O que codificar**

- Relógio monotônico por plataforma, quando disponível.
- Conversão entre unidades públicas e ticks.
- Múltiplos prazos ou uma fila estática de timers.
- `sleep` e despertar.
- Cancelamento de timer.
- Tratamento de vencimento simultâneo.
- Tratamento de overflow e valores fora do intervalo.

**Testes mínimos:** um e vários timers; timers que vencem juntos; cancelamento antes do vencimento; prazo zero ou inválido; overflow de contadores; despertar quando não há nenhuma tarefa pronta; limite máximo de timers.

**Critério de conclusão:** o tempo deixa de depender de um único timer ocupado globalmente para todo o sistema.

### Fatia 14 — Interrupções e notificações

**O que fará:** definir como eventos de hardware chegam aos componentes autorizados.

**O que codificar**

- Interface para registrar e identificar IRQs.
- Mascaramento e reconhecimento adequados por plataforma.
- Entrega de notificações a uma tarefa autorizada.
- Política para interrupções inesperadas.
- Tratamento de repetição, perda ou acúmulo de eventos.
- Separação entre timer e outras fontes de interrupção.

**Testes mínimos:** IRQ esperada; IRQ inesperada; IRQ mascarada; várias ocorrências antes do atendimento; tarefa destinatária encerrada; falhas no reconhecimento de interrupção, quando puderem ser simuladas.

**Critério de conclusão:** a entrega de interrupções tem uma política explícita e não depende de tratar qualquer IRQ como timer.

### Fatia 15 — Medições e propriedades de tempo real

**O que fará:** medir o comportamento temporal do sistema configurado.

**O que codificar**

- Instrumentação opcional para: latência de interrupção; tempo de troca de contexto; tempo de chamada IPC; atraso de despertar; uso de pilha.
- Cenários de carga reproduzíveis.
- Formato de resultados por plataforma e versão.

**Testes mínimos:** medições repetidas; cenários sem carga e com carga; identificação de limites do próprio método de medição; comparação entre configurações.

**Critério de conclusão:** existem números acompanhados de ambiente, metodologia e limitações.

> Executar no QEMU não comprova os tempos de uma placa física.

---

## Fase 5 — Ferramentas e verificação

### Fatia 16 — Contratos SPARK e provas selecionadas

**O que fará:** verificar formalmente propriedades específicas das unidades Ada escolhidas.

**O que codificar**

- Projeto GNATprove reproduzível.
- Contratos de pré-condição e pós-condição.
- Invariantes para estados e tabelas.
- Provas progressivas de propriedades selecionadas: acesso dentro dos limites; seleção de tarefa válida; consistência de determinadas transições; ausência de certos erros de execução.

**Relatório necessário:** versão do GNATprove; comandos usados; unidades analisadas; hipóteses; obrigações provadas e não provadas; código excluído da análise.

**Critério de conclusão:** as afirmações de prova correspondem exatamente ao relatório produzido.

> Assembly, BSP, linker e hardware não passam a estar provados apenas porque uma unidade Ada foi analisada.

### Fatia 17 — Automação de build e regressões

**O que fará:** facilitar a reprodução dos resultados em ambientes limpos.

**O que codificar**

- Comandos padronizados para: build; testes host; testes QEMU; testes de mutação; análise de símbolos; prova, quando disponível.
- Identificação de ferramentas e versões.
- Falha explícita quando uma ferramenta obrigatória estiver ausente.
- Geração de relatórios e hashes.
- Integração contínua, se houver repositório e infraestrutura apropriados.

**Testes mínimos:** build a partir de uma cópia limpa; execução após descompactar o pacote de entrega; detecção de ferramenta ausente; detecção de falha real sem reportar sucesso.

**Critério de conclusão:** outra pessoa consegue repetir os passos sem depender do ambiente original de desenvolvimento.

---

## Fase 6 — Portabilidade real

### Fatia 18 — Definir perfis de plataforma

**O que fará:** descrever quais recursos cada alvo oferece, sem fingir que todos os hardwares são equivalentes.

**O que codificar**

- Manifesto por plataforma: arquitetura; largura de palavra; endianness; mecanismo de proteção; timer; controlador de interrupções; quantidade de núcleos suportada; limites de memória; recursos opcionais.
- Verificações de compatibilidade da configuração.
- Mensagens claras para recursos não disponíveis.

**Exemplos de perfis:** com proteção de memória; sem proteção de memória; um único núcleo; com ou sem timer adequado à preempção.

**Critério de conclusão:** o sistema não anuncia isolamento ou capacidade de tempo que a plataforma selecionada não oferece.

### Fatia 19 — Primeira placa física

**O que fará:** levar uma versão controlada do MochiOS a **uma placa concreta**.

**Antes de codificar, escolher:** fabricante e modelo; revisão da placa ou chip; toolchain disponível; método de gravação e depuração; requisitos de isolamento e memória; quem terá acesso ao hardware para executar os testes.

Uma candidata pode ser uma placa baseada em **ESP32-C3 ou ESP32-C6**, mas a escolha de uma não implica suporte automático à outra.

**O que codificar:** boot específico; linker e mapa de memória; inicialização de dados e BSS; console mínimo; timer; interrupções; proteção de memória compatível com o chip; procedimento de gravação e recuperação.

**Testes mínimos:** boot repetido; saída de diagnóstico; troca de contexto; IPC; falta de acesso; timer e preempção; comportamento após reinicialização; limitações relacionadas a cache, DMA e periféricos.

**Critério de conclusão:** a placa escolhida executa os testes aplicáveis em hardware, com procedimento e resultados registrados.

### Fatia 20 — Segunda família de arquitetura

**O que fará:** verificar se a separação do núcleo realmente permite uma porta para outra família.

**Candidata:** **ARM Cortex-M**, escolhendo uma variante e uma plataforma concretas, físicas ou emuladas.

**O que codificar:** boot da nova arquitetura; salvamento e restauração de contexto; exceções e chamadas de sistema; timer; proteção por MPU, se disponível; ABI específica; BSP da plataforma escolhida.

**Testes mínimos:** mesmo núcleo comum compilado para as duas famílias; testes de tarefas, IPC e falhas aplicáveis; validação da proteção disponível; comparação documentada das diferenças entre os perfis.

**Critério de conclusão:** o núcleo comum funciona em **duas famílias de arquitetura**, com portas e testes próprios.

> Uma interface genérica ou uma pasta `arm/` vazia não caracteriza suporte a ARM.

---

## Fase 7 — Serviços e ecossistema

### Fatia 21 — Drivers e serviços mínimos

**O que fará:** criar componentes externos ao núcleo para recursos básicos.

**Possíveis componentes:** console; timer de aplicação; entrada e saída de dispositivos; gerenciador simples de configuração; supervisor de tarefas.

**O que codificar:** interfaces de serviço via IPC; permissões necessárias; tratamento de falha do serviço; separação entre código privilegiado e não privilegiado quando a plataforma permitir.

**Critério de conclusão:** o kernel não precisa incorporar todo novo driver como lógica interna.

### Fatia 22 — Memória compartilhada controlada

**O que fará:** permitir troca eficiente de dados maiores quando a cópia por IPC não for suficiente.

**O que codificar:** regiões compartilhadas explicitamente autorizadas; permissões de leitura e escrita; validação de limites e alinhamento; política de criação e encerramento; tratamento quando uma tarefa participante falhar.

**Testes mínimos:** acesso autorizado; acesso não autorizado; limites de região; encerramento de participante; diferenças entre plataformas com e sem proteção adequada.

**Critério de conclusão:** a memória compartilhada é um recurso explícito, e não um endereço arbitrário aceito pelo kernel.

### Fatia 23 — Compatibilidade opcional

**O que fará:** avaliar adaptadores para aplicações e bibliotecas existentes.

**Possibilidades:** API C; um subconjunto documentado de FreeRTOS; componentes específicos do ESP-IDF; bibliotecas de rede ou armazenamento; interfaces de sistema de arquivos.

**O que codificar:** um perfil de compatibilidade com lista de APIs; adaptadores fora do núcleo sempre que possível; testes comportamentais para cada API implementada; exemplos reais que utilizem o perfil.

**Critério de conclusão:** cada alegação de compatibilidade identifica se é compatibilidade de **código-fonte**, **binária** ou de **comportamento**. Uma dessas propriedades não implica automaticamente as outras.

---

## Ordem prática recomendada

| Ordem | Fatias | Resultado esperado |
|---|---|---|
| **1** | 1 a 4 | Base auditada, estados claros, separação inicial e memória inicializada corretamente |
| **2** | 5 a 7 | Tarefas configuráveis e escalonamento com política explícita |
| **3** | 9 a 12 | ABI, IPC, permissões e supervisão mais completos |
| **4** | 13 e 14 | Timers e interrupções além do caso da demo |
| **5** | 8 e 15 | Quantum, preempção e medições, se necessários ao perfil |
| **6** | 16 e 17 | Provas selecionadas e automação, desenvolvidas em paralelo com as demais |
| **7** | 18 a 20 | Perfis de plataforma, primeira placa física e segunda arquitetura |
| **8** | 21 a 23 | Serviços, memória compartilhada e compatibilidade opcional |

**Regra para cada fatia:** entregar código + documentação + testes positivos e negativos + limitações conhecidas. Assim, cada etapa deixa o MochiOS em um estado revisável, em vez de acumular várias mudanças difíceis de auditar.

**Nota sobre a numeração:** as referências anteriores a "F0–F3" nos commits e em `docs/RELEASE.md` usam a numeração de trabalho da sessão e **não** correspondem diretamente às fatias deste roteiro. Use a tabela de status acima como referência oficial.
