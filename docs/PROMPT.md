# Informações do prompt original (MochiOS)

Este arquivo resume as instruções do `prompt.txt` (entrega original) para ficar registrado no repositório git/GitHub.

## Objetivo

Desenvolver um microkernel limpo, enxuto, auditável e portável para diferentes arquiteturas e placas. O MochiOS não deve ficar limitado ao ESP32 nem ao RISC-V: o objetivo é separar o núcleo genérico das camadas específicas de arquitetura e plataforma.

Licença: MIT (já incluída). O aviso de titularidade é provisório; não inventar um nome de titular.

## Estado da versão recebida (v0.4-alpha)

Protótipo para QEMU `virt` RV32, um único hart, incluindo:

- Três tarefas estáticas em U-mode e proteção de memória por PMP no ambiente emulado.
- Núcleo Ada compartilhado entre firmware e testes host.
- IPC síncrono experimental com política fixa de acesso.
- Notificações de falha e encerramento de tarefas.
- Timer one-shot compartilhado, com teste em que o despertar de uma tarefa prioritária preempta outra no QEMU.
- Testes host, cenários QEMU, algumas mutações e evidências em `artifacts/`.

Ainda não oferece: escalonamento por quantum, suporte comprovado a placas físicas ou a uma segunda arquitetura, compatibilidade com Linux/FreeRTOS/ESP-IDF, nem prova formal executada com GNATprove.

## Como trabalhar (do prompt)

- Descompactar e inspecionar o projeto: `README.md`, `docs/AUDITORIA.md`, `docs/ARQUITETURA.md`, `docs/ABI.md`, testes e registros em `artifacts/`.
- Tentar reproduzir a compilação e os testes existentes; registrar versões das ferramentas, comandos, resultados e dependências indisponíveis.
- Revisar criticamente interfaces, escalonador, timer, IPC, transições de estado, tratamento de falhas e separação entre núcleo e plataforma.
- Corrigir problemas identificados e confirmados; acrescentar testes de regressão sensíveis às correções.
- Continuar implementando as próximas fatias viáveis, priorizando funcionamento integrado, qualidade e validação, em vez de estruturas vazias ou suporte não testado.
- Avançar na portabilidade do núcleo sem presumir características do QEMU (CLINT, PMP, instruções específicas) em outras placas.
- Preservar a versão recebida e trabalhar em uma nova versão; documentar mudanças, decisões, riscos, limitações e tarefas pendentes.

## Critérios de honestidade e entrega

- Não afirmar que algo foi testado, provado ou implementado se não tiver sido.
- Não tratar `SPARK_Mode`, contratos ou testes como prova formal.
- Não declarar isolamento ou segurança em hardware real com base apenas no QEMU.
- Se uma ferramenta ou teste não estiver disponível, informar isso e continuar com o que puder ser validado.
- Manter o código minimalista e auditável.
- Responder em português.
- Ao terminar, entregar a nova versão em arquivo `.zip`, com código, instruções de reprodução, resultados dos testes e um relatório para revisão por outros agentes de IA.

## Repositório

- Git local: `/home/dan/MochiOS`
- GitHub: https://github.com/dmatosjunior12-hub/MochiOS
- Branch: `master` (tracking `origin/master`)
- Versão inicial commitada: `v0.4-alpha` (recebida via `MochiOS-v0.4-alpha.zip`)
