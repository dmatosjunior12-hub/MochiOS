# v0.4-alpha: mudanças em relação à v0.3

A v0.3 permanece separada e inalterada. Esta versão amplia de 2 para 3 tarefas estáticas, substitui decisões específicas do teste por operações de IPC e estados explícitos, incorpora ACL fixa, retorno de status, notificação terminal por tarefa, timer one-shot e uma experiência de preempção por despertar de tarefa prioritária no QEMU. Não foram concluídas as demais plataformas do roteiro, nem quantum periódico, nem as partes de produção.

O conjunto de regressões foi refeito para as novas interfaces; não representa um superset completo de todos os testes v0.3. Mantém testes específicos de fail-stop early/late, hooks GNAT, canário, limites e pós-condição, além de novos testes de timer, idle, IPC e PMP. Consulte os scripts antes de interpretar a cobertura. A documentação da v0.3 foi substituída para evitar atribuir invariantes antigos ao novo código; o pacote v0.3 continua disponível separadamente.
